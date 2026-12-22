package announcements

import (
	"context"
	"errors"
	"fmt"
	"time"
	"unicode/utf8"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

// EAnnouncementService 提供公告的公开生效查询与管理端 CRUD 服务。
type EAnnouncementService struct {
	db      *gorm.DB
	nowFunc func() time.Time
}

// NewService 创建 EAnnouncementService 实例。
func NewService(db *gorm.DB) *EAnnouncementService {
	return &EAnnouncementService{
		db:      db,
		nowFunc: dt.Now,
	}
}

// ListActive 查询当前生效且未过期的公告：is_active=true 且 published_at <= now < expired_at。
// 结果按 cfg.LevelPriority 升序、同级按 published_at 倒序，并受 MaxActiveReturned 截断。
func (s *EAnnouncementService) ListActive(ctx context.Context, cfg EAnnouncementConfig) ([]EAnnouncement, error) {
	resolved := cfg.WithDefaults()
	if err := resolved.Validate(); err != nil {
		return nil, err
	}

	now := normalizeTime(s.nowFunc())
	p := resolved.LevelPriority
	var rows []EAnnouncement
	err := s.db.WithContext(ctx).
		Where("is_active = ? AND published_at <= ? AND expired_at > ?", true, now, now).
		Clauses(clause.OrderBy{
			Expression: clause.Expr{
				SQL:  "CASE level WHEN ? THEN 0 WHEN ? THEN 1 WHEN ? THEN 2 ELSE 3 END ASC, published_at DESC",
				Vars: []any{p[0], p[1], p[2]},
			},
		}).
		Limit(resolved.MaxActiveReturned).
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	return rows, nil
}

// ListAll 分页查询全部公告（含未生效、已过期与已停用），按 published_at 倒序排列。
func (s *EAnnouncementService) ListAll(ctx context.Context, page, pageSize int) ([]EAnnouncement, int64, error) {
	if pageSize < 1 {
		pageSize = DefaultAdminPageSize
	}
	pag := response.NewPagination(page, pageSize, response.DefaultMaxPageSize)

	var total int64
	if err := s.db.WithContext(ctx).Model(&EAnnouncement{}).Count(&total).Error; err != nil {
		return nil, 0, err
	}

	var rows []EAnnouncement
	if err := s.db.WithContext(ctx).
		Order("published_at DESC").
		Offset(pag.Offset()).
		Limit(pag.Limit()).
		Find(&rows).Error; err != nil {
		return nil, 0, err
	}
	return rows, total, nil
}

// Create 新建并立即启用公告；若 expired_at 不晚于 published_at 返回 422 INVALID_TIME_WINDOW。
func (s *EAnnouncementService) Create(ctx context.Context, input EAnnouncementCreateInput) (*EAnnouncement, error) {
	level := input.Level
	if level == "" {
		level = LevelInfo
	}
	if err := validateAnnouncementFields(input.Title, input.Content, level); err != nil {
		return nil, err
	}
	publishedAt := normalizeTime(input.PublishedAt)
	expiredAt := normalizeTime(input.ExpiredAt)
	if !expiredAt.After(publishedAt) {
		return nil, eapierrors.Business(CodeInvalidTimeWindow, "过期时间必须晚于生效时间")
	}

	now := normalizeTime(s.nowFunc())
	ann := &EAnnouncement{
		Title:       input.Title,
		Content:     input.Content,
		Level:       level,
		PublishedAt: publishedAt,
		ExpiredAt:   expiredAt,
		IsActive:    true,
		CreatedAt:   now,
		UpdatedAt:   now,
	}
	if err := s.db.WithContext(ctx).Create(ann).Error; err != nil {
		return nil, err
	}
	return ann, nil
}

// Get 按对外 UUID 查询单条公告；不存在时返回 404 NotFound("公告")。
func (s *EAnnouncementService) Get(ctx context.Context, announcementUUID string) (*EAnnouncement, error) {
	var ann EAnnouncement
	err := s.db.WithContext(ctx).Where("uuid = ?", announcementUUID).First(&ann).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, eapierrors.NotFound("公告")
	}
	if err != nil {
		return nil, err
	}
	return &ann, nil
}

// Update 合并更新公告的非 nil 字段，并校验合并后的时间窗口（expired_at > published_at）。
// 公告不存在返回 404；时间窗口不合法返回 422 INVALID_TIME_WINDOW。
func (s *EAnnouncementService) Update(
	ctx context.Context,
	announcementUUID string,
	input EAnnouncementUpdateInput,
) (*EAnnouncement, error) {
	ann, err := s.Get(ctx, announcementUUID)
	if err != nil {
		return nil, err
	}

	if input.Title != nil {
		ann.Title = *input.Title
	}
	if input.Content != nil {
		ann.Content = *input.Content
	}
	if input.Level != nil {
		ann.Level = *input.Level
	}
	if input.PublishedAt != nil {
		ann.PublishedAt = *input.PublishedAt
	}
	if input.ExpiredAt != nil {
		ann.ExpiredAt = *input.ExpiredAt
	}
	if input.IsActive != nil {
		ann.IsActive = *input.IsActive
	}

	ann.PublishedAt = normalizeTime(ann.PublishedAt)
	ann.ExpiredAt = normalizeTime(ann.ExpiredAt)
	ann.CreatedAt = normalizeTime(ann.CreatedAt)

	if err := validateAnnouncementFields(ann.Title, ann.Content, ann.Level); err != nil {
		return nil, err
	}
	if !ann.ExpiredAt.After(ann.PublishedAt) {
		return nil, eapierrors.Business(CodeInvalidTimeWindow, "过期时间必须晚于生效时间")
	}

	ann.UpdatedAt = normalizeTime(s.nowFunc())
	if err := s.db.WithContext(ctx).Save(ann).Error; err != nil {
		return nil, err
	}
	return ann, nil
}

func normalizeTime(t time.Time) time.Time {
	return t.In(dt.ShanghaiTZ)
}

// Delete 硬删除指定公告；不存在时返回 404 NotFound("公告")。
func (s *EAnnouncementService) Delete(ctx context.Context, announcementUUID string) error {
	ann, err := s.Get(ctx, announcementUUID)
	if err != nil {
		return err
	}
	return s.db.WithContext(ctx).Delete(ann).Error
}

func validateAnnouncementFields(title, content, level string) error {
	var errs []eapierrors.EFieldError
	titleLen := utf8.RuneCountInString(title)
	if titleLen < 1 || titleLen > maxTitleLength {
		errs = append(errs, eapierrors.EFieldError{
			Field:   "title",
			Message: fmt.Sprintf("长度必须在 1 到 %d 之间", maxTitleLength),
		})
	}
	contentLen := utf8.RuneCountInString(content)
	if contentLen < 1 || contentLen > maxContentLength {
		errs = append(errs, eapierrors.EFieldError{
			Field:   "content",
			Message: fmt.Sprintf("长度必须在 1 到 %d 之间", maxContentLength),
		})
	}
	if _, ok := validLevels[level]; !ok {
		errs = append(errs, eapierrors.EFieldError{
			Field:   "level",
			Message: "必须为 info、warning 或 maintenance 之一",
		})
	}
	if len(errs) > 0 {
		return eapierrors.Validation(errs)
	}
	return nil
}
