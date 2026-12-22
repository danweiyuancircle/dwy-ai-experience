package announcements

import (
	"encoding/json"
	"errors"
	"fmt"
	"slices"
	"strings"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
)

const (
	// 公告级别枚举值。
	LevelInfo        = "info"
	LevelWarning     = "warning"
	LevelMaintenance = "maintenance"

	// CodeInvalidTimeWindow 表示公告过期时间未晚于生效时间。
	CodeInvalidTimeWindow = "INVALID_TIME_WINDOW"

	// DefaultMaxActiveReturned 为公开列表默认返回条数上限。
	DefaultMaxActiveReturned = 20
	// DefaultAdminPageSize 为管理端分页默认每页条数。
	DefaultAdminPageSize = 50

	maxTitleLength   = 100
	maxContentLength = 5000
	maxUUIDLength    = 36
)

var validLevels = map[string]struct{}{
	LevelInfo:        {},
	LevelWarning:     {},
	LevelMaintenance: {},
}

// DefaultLevelPriority 返回默认的公告级别排序优先级。
func DefaultLevelPriority() []string {
	return []string{LevelMaintenance, LevelWarning, LevelInfo}
}

// EAnnouncementConfig 控制公开公告列表的展示上限与级别优先级，不影响管理端查询。
type EAnnouncementConfig struct {
	// MaxActiveReturned 为公开列表最大返回条数，默认 20，范围 1..100。
	MaxActiveReturned int
	// LevelPriority 为级别排序顺序，默认 ["maintenance", "warning", "info"]，严格 3 项且不得重复。
	LevelPriority []string
}

// DefaultConfig 返回默认公告展示配置。
func DefaultConfig() EAnnouncementConfig {
	return EAnnouncementConfig{
		MaxActiveReturned: DefaultMaxActiveReturned,
		LevelPriority:     DefaultLevelPriority(),
	}
}

// WithDefaults 返回填充默认 MaxActiveReturned 与 LevelPriority 后的配置副本。
func (c EAnnouncementConfig) WithDefaults() EAnnouncementConfig {
	out := EAnnouncementConfig{
		MaxActiveReturned: c.MaxActiveReturned,
		LevelPriority:     slices.Clone(c.LevelPriority),
	}
	if out.MaxActiveReturned == 0 {
		out.MaxActiveReturned = DefaultMaxActiveReturned
	}
	if len(out.LevelPriority) == 0 {
		out.LevelPriority = DefaultLevelPriority()
	}
	return out
}

// Validate 按契约校验配置合法性；建议先通过 DefaultConfig 或 WithDefaults 填充默认值。
func (c EAnnouncementConfig) Validate() error {
	if c.MaxActiveReturned < 1 || c.MaxActiveReturned > 100 {
		return fmt.Errorf("announcements: max_active_returned must be in 1..100, got %d", c.MaxActiveReturned)
	}
	if len(c.LevelPriority) != 3 {
		return fmt.Errorf("announcements: level_priority must contain exactly 3 items, got %d", len(c.LevelPriority))
	}
	seen := make(map[string]struct{}, 3)
	for _, lv := range c.LevelPriority {
		if _, ok := validLevels[lv]; !ok {
			return fmt.Errorf("announcements: invalid level %q", lv)
		}
		if _, dup := seen[lv]; dup {
			return errors.New("announcements: 公告等级不能重复")
		}
		seen[lv] = struct{}{}
	}
	return nil
}

// EAnnouncement 表示公告数据库模型（表名 announcements）。
// 展示窗口为左闭右开区间 [PublishedAt, ExpiredAt)。
type EAnnouncement struct {
	ID          int64     `gorm:"primaryKey;autoIncrement" json:"-"`
	UUID        string    `gorm:"type:varchar(36);uniqueIndex;not null" json:"uuid"`
	Title       string    `gorm:"type:varchar(100);not null" json:"title"`
	Content     string    `gorm:"type:text;not null" json:"content"`
	Level       string    `gorm:"type:varchar(16);not null;default:info" json:"level"`
	PublishedAt time.Time `gorm:"not null" json:"published_at"`
	ExpiredAt   time.Time `gorm:"not null" json:"expired_at"`
	IsActive    bool      `gorm:"not null" json:"is_active"`
	CreatedAt   time.Time `gorm:"not null" json:"created_at"`
	UpdatedAt   time.Time `gorm:"not null" json:"updated_at"`
}

// TableName 指定 GORM 表名为 announcements。
func (EAnnouncement) TableName() string {
	return "announcements"
}

// BeforeCreate 在写入前自动补齐对外 UUID。
func (a *EAnnouncement) BeforeCreate(_ *gorm.DB) error {
	if a.UUID == "" {
		a.UUID = uuid.NewString()
	}
	return nil
}

// AutoMigrate 自动迁移 announcements 表结构。
func AutoMigrate(db *gorm.DB) error {
	return db.AutoMigrate(&EAnnouncement{})
}

// EAnnouncementResponse 为公开公告列表的响应项（仅暴露对外 UUID）。
type EAnnouncementResponse struct {
	UUID        string    `json:"uuid"`
	Title       string    `json:"title"`
	Content     string    `json:"content"`
	Level       string    `json:"level"`
	PublishedAt time.Time `json:"published_at"`
	ExpiredAt   time.Time `json:"expired_at"`
}

// EAnnouncementAdminResponse 为管理端公告视图响应（含启停状态与创建时间）。
type EAnnouncementAdminResponse struct {
	UUID        string    `json:"uuid"`
	Title       string    `json:"title"`
	Content     string    `json:"content"`
	Level       string    `json:"level"`
	PublishedAt time.Time `json:"published_at"`
	ExpiredAt   time.Time `json:"expired_at"`
	IsActive    bool      `json:"is_active"`
	CreatedAt   time.Time `json:"created_at"`
}

// EAnnouncementCreateInput 表示创建公告的业务入参。
type EAnnouncementCreateInput struct {
	Title       string
	Content     string
	Level       string
	PublishedAt time.Time
	ExpiredAt   time.Time
}

// EAnnouncementUpdateInput 表示更新公告的业务入参（仅覆盖非 nil 字段）。
type EAnnouncementUpdateInput struct {
	Title       *string
	Content     *string
	Level       *string
	PublishedAt *time.Time
	ExpiredAt   *time.Time
	IsActive    *bool
}

// flexibleTime 兼容 RFC3339 与无时区 ISO8601（按上海时区解析），与 Python NaiveDatetime 请求体对齐。
type flexibleTime struct {
	time.Time
}

func (ft *flexibleTime) UnmarshalJSON(data []byte) error {
	var raw string
	if err := json.Unmarshal(data, &raw); err != nil {
		return err
	}
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return errors.New("empty datetime")
	}
	if t, err := time.Parse(time.RFC3339Nano, raw); err == nil {
		ft.Time = t.In(dt.ShanghaiTZ)
		return nil
	}
	for _, layout := range []string{
		"2006-01-02T15:04:05.999999999",
		"2006-01-02T15:04:05",
		"2006-01-02 15:04:05",
	} {
		if t, err := time.ParseInLocation(layout, raw, dt.ShanghaiTZ); err == nil {
			ft.Time = t
			return nil
		}
	}
	return fmt.Errorf("invalid datetime %q", raw)
}
