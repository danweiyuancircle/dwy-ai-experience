package apikey

import (
	"errors"
	"fmt"
	"regexp"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
)

const (
	// DefaultClient 为未指定客户端类型时的默认值。
	DefaultClient = "sdk"
	// DefaultTimestampDriftSeconds 为默认允许的签名时间戳双向容差（秒）。
	DefaultTimestampDriftSeconds = 300
	// DefaultUsageUpdateSeconds 为默认最近使用时间写回节流间隔（秒）。
	DefaultUsageUpdateSeconds = 300
	// DefaultMaxBodyBytes 为 SDK 签名验签允许读取的默认最大请求体字节数（10 MiB）。
	DefaultMaxBodyBytes int64 = 10 << 20

	// CodeKeyExists 表示同一用户在同一客户端下已存在 API Key。
	CodeKeyExists = "KEY_EXISTS"
	// CodeKeyNotFound 表示目标用户在该客户端下尚未创建 API Key。
	CodeKeyNotFound = "KEY_NOT_FOUND"
	// CodeKeyRevoked 表示目标 API Key 已吊销，不允许自助重置。
	CodeKeyRevoked = "KEY_REVOKED"
	// CodeTooManyRequests 表示达到 API Key 每日调用次数上限。
	CodeTooManyRequests = "HTTP_429"
	// CodeRequestTooLarge 表示请求体超过允许读取的最大字节数上限。
	CodeRequestTooLarge = "REQUEST_TOO_LARGE"
)

var (
	namespacePattern = regexp.MustCompile(`^[A-Za-z0-9._-]+$`)
	clientPattern    = regexp.MustCompile(`^[A-Za-z0-9_-]+$`)
)

// EAPIKeyConfig 定义单个客户端的 SDK 密钥管理与验签策略。
// 一个实例对应一种客户端及独立的 Redis 命名空间。
type EAPIKeyConfig struct {
	// Namespace 为 Redis 键前缀，必填，匹配 ^[A-Za-z0-9._-]+$ 且长度 <= 128。
	Namespace string
	// Client 为客户端标识，默认 "sdk"，匹配 ^[A-Za-z0-9_-]+$ 且长度 <= 16。
	Client string
	// TimestampDriftSeconds 为请求时间戳双向容差（秒），默认 300，范围 1..3600。
	TimestampDriftSeconds int
	// DailyCallLimit 为默认每日调用次数上限；nil 表示不限，非 nil 时必须 >= 1。
	DailyCallLimit *int
	// UsageUpdateSeconds 为 last_used_at / last_used_ip 写回节流间隔（秒），默认 300，必须 >= 0。
	UsageUpdateSeconds int
	// MaxBodyBytes 为 SDK 验签中间件允许读取的最大请求体字节数，0 表示使用 DefaultMaxBodyBytes（10 MiB），不得为负数。
	MaxBodyBytes int64
}

// DefaultConfig 返回指定命名空间的默认 EAPIKeyConfig。
func DefaultConfig(namespace string) EAPIKeyConfig {
	return EAPIKeyConfig{
		Namespace:             namespace,
		Client:                DefaultClient,
		TimestampDriftSeconds: DefaultTimestampDriftSeconds,
		UsageUpdateSeconds:    DefaultUsageUpdateSeconds,
		MaxBodyBytes:          DefaultMaxBodyBytes,
	}
}

// WithDefaults 返回填充默认 Client、TimestampDriftSeconds 与 MaxBodyBytes 后的配置副本。
func (c EAPIKeyConfig) WithDefaults() EAPIKeyConfig {
	out := c
	if out.Client == "" {
		out.Client = DefaultClient
	}
	if out.TimestampDriftSeconds == 0 {
		out.TimestampDriftSeconds = DefaultTimestampDriftSeconds
	}
	if out.MaxBodyBytes == 0 {
		out.MaxBodyBytes = DefaultMaxBodyBytes
	}
	return out
}

// Validate 按契约严格校验配置项范围；建议先调用 DefaultConfig 或 WithDefaults 填充默认值。
func (c EAPIKeyConfig) Validate() error {
	if len(c.Namespace) == 0 || len(c.Namespace) > 128 || !namespacePattern.MatchString(c.Namespace) {
		return errors.New("apikey: namespace must match ^[A-Za-z0-9._-]+$ and have length 1..128")
	}
	if len(c.Client) == 0 || len(c.Client) > 16 || !clientPattern.MatchString(c.Client) {
		return errors.New("apikey: client must match ^[A-Za-z0-9_-]+$ and have length 1..16")
	}
	if c.TimestampDriftSeconds < 1 || c.TimestampDriftSeconds > 3600 {
		return fmt.Errorf("apikey: timestamp_drift_seconds must be in 1..3600, got %d", c.TimestampDriftSeconds)
	}
	if c.DailyCallLimit != nil && *c.DailyCallLimit < 1 {
		return fmt.Errorf("apikey: daily_call_limit must be >= 1, got %d", *c.DailyCallLimit)
	}
	if c.UsageUpdateSeconds < 0 {
		return fmt.Errorf("apikey: usage_update_seconds must be >= 0, got %d", c.UsageUpdateSeconds)
	}
	if c.MaxBodyBytes < 0 {
		return fmt.Errorf("apikey: max_body_bytes must be >= 0, got %d", c.MaxBodyBytes)
	}
	return nil
}

// EAPIKey 表示 SDK 密钥数据库模型（表名 api_keys）。
// 宿主负责用户归属与访问权限，禁止直接对外序列化本模型。
type EAPIKey struct {
	ID             int64      `gorm:"primaryKey;autoIncrement" json:"-"`
	UUID           string     `gorm:"type:varchar(36);uniqueIndex;not null" json:"uuid"`
	UserID         int64      `gorm:"not null;index;uniqueIndex:uq_api_keys_user_id_client" json:"-"`
	Client         string     `gorm:"type:varchar(16);not null;uniqueIndex:uq_api_keys_user_id_client" json:"-"`
	AccessKey      string     `gorm:"type:varchar(32);uniqueIndex;not null" json:"access_key"`
	SignSecret     string     `gorm:"type:varchar(64);not null" json:"-"`
	LastUsedAt     *time.Time `gorm:"" json:"last_used_at"`
	LastUsedIP     *string    `gorm:"type:varchar(45)" json:"-"`
	RevokedAt      *time.Time `gorm:"" json:"-"`
	RevokeReason   *string    `gorm:"type:varchar(200)" json:"-"`
	IPWhitelist    *string    `gorm:"type:varchar(500)" json:"-"`
	DailyCallLimit *int       `gorm:"" json:"-"`
	CreatedAt      time.Time  `gorm:"not null" json:"created_at"`
	UpdatedAt      time.Time  `gorm:"not null" json:"-"`
}

// TableName 指定 GORM 表名为 api_keys。
func (EAPIKey) TableName() string {
	return "api_keys"
}

// BeforeCreate 在写入前自动补齐对外 UUID。
func (k *EAPIKey) BeforeCreate(_ *gorm.DB) error {
	if k.UUID == "" {
		k.UUID = uuid.NewString()
	}
	return nil
}

// AutoMigrate 自动迁移 api_keys 表结构。
func AutoMigrate(db *gorm.DB) error {
	return db.AutoMigrate(&EAPIKey{})
}

// EAPIKeyResponse 为查看 API Key 的对外响应（SignSecret 仅返回掩码）。
type EAPIKeyResponse struct {
	UUID             string     `json:"uuid"`
	AccessKey        string     `json:"access_key"`
	SignSecretMasked string     `json:"sign_secret_masked"`
	CreatedAt        time.Time  `json:"created_at"`
	LastUsedAt       *time.Time `json:"last_used_at"`
}

// EAPIKeyCreatedResponse 为创建或重置 API Key 的一次性响应（含完整 SignSecret）。
type EAPIKeyCreatedResponse struct {
	UUID       string    `json:"uuid"`
	AccessKey  string    `json:"access_key"`
	SignSecret string    `json:"sign_secret"`
	CreatedAt  time.Time `json:"created_at"`
}
