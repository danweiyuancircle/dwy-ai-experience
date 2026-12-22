package downloads

import (
	"database/sql/driver"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"gorm.io/gorm"
)

const (
	defaultTTL               = 300 * time.Second
	defaultReconcileInterval = 300 * time.Second
	defaultSettlementGrace   = 3600 * time.Second
	maxDownloadTTL           = 3600 * time.Second
)

// EDownloadEvent 表示可信云日志中单次对象响应的正文字节记录，不含原始 URL。
type EDownloadEvent struct {
	Bucket        string
	Key           string
	QID           string
	SignatureHash string
	RequestID     string
	Sent          int64
}

// EDownloadConfig 控制下载预签名有效期、对账周期与过期结算宽限期。
// 宽限期从签名过期时间起算，到期后释放或结算冻结，但仍继续接受迟到流量的补扣。
type EDownloadConfig struct {
	TTL               time.Duration
	ReconcileInterval time.Duration
	SettlementGrace   time.Duration
	// SettlementGraceSet 仅用于区分“未配置（采用默认 3600s）”与“显式设置为 0（无宽限期）”。
	SettlementGraceSet bool
}

// DefaultDownloadConfig 返回与 Python 对齐的默认配置（TTL 300s、对账间隔 300s、宽限期 3600s）。
func DefaultDownloadConfig() EDownloadConfig {
	return EDownloadConfig{
		TTL:                defaultTTL,
		ReconcileInterval:  defaultReconcileInterval,
		SettlementGrace:    defaultSettlementGrace,
		SettlementGraceSet: true,
	}
}

// Validate 校验签名有效期（1s..3600s 整秒）、对账间隔（>0）与宽限期（>=0）。
func (c EDownloadConfig) Validate() error {
	if c.TTL < time.Second || c.TTL > maxDownloadTTL || c.TTL%time.Second != 0 {
		return errors.New("downloads: ttl must be whole seconds in 1s..3600s")
	}
	if c.ReconcileInterval <= 0 {
		return errors.New("downloads: reconcile_interval must be positive")
	}
	if c.SettlementGrace < 0 {
		return errors.New("downloads: settlement_grace must be non-negative")
	}
	return nil
}

func (c EDownloadConfig) withDefaults() EDownloadConfig {
	if c.TTL == 0 {
		c.TTL = defaultTTL
	}
	if c.ReconcileInterval == 0 {
		c.ReconcileInterval = defaultReconcileInterval
	}
	if c.SettlementGrace == 0 && !c.SettlementGraceSet {
		c.SettlementGrace = defaultSettlementGrace
	}
	return c
}

// HoldMap 表示配额冻结来源的 JSON 可序列化键值映射，持久化为文本列以同时兼容 PostgreSQL 与 SQLite。
type HoldMap map[string]any

// Value 实现 driver.Valuer，将冻结来源序列化为 JSON 文本。
func (h HoldMap) Value() (driver.Value, error) {
	if h == nil {
		return "{}", nil
	}
	raw, err := json.Marshal(h)
	if err != nil {
		return nil, err
	}
	return string(raw), nil
}

// Scan 实现 sql.Scanner，将数据库 JSON 文本反序列化为 HoldMap。
func (h *HoldMap) Scan(src any) error {
	if src == nil {
		*h = nil
		return nil
	}
	var raw []byte
	switch v := src.(type) {
	case string:
		raw = []byte(v)
	case []byte:
		raw = v
	default:
		return fmt.Errorf("downloads: unsupported HoldMap scan type %T", src)
	}
	if len(raw) == 0 {
		*h = HoldMap{}
		return nil
	}
	var m map[string]any
	if err := json.Unmarshal(raw, &m); err != nil {
		return err
	}
	*h = HoldMap(m)
	return nil
}

// EDownload 记录单个用户一次下载签发与流量对账状态。
// 仅持久化签名摘要（SignatureHash），不保存原始预签名 URL；过期释放后仍接受迟到流量补扣。
type EDownload struct {
	QID           string    `gorm:"column:qid;type:varchar(32);primaryKey"`
	UserID        int64     `gorm:"column:user_id;not null;index"`
	Bucket        string    `gorm:"column:bucket;type:varchar(255);not null"`
	ObjectKey     string    `gorm:"column:object_key;not null"`
	SignatureHash string    `gorm:"column:signature_hash;type:varchar(64);not null"`
	Channel       string    `gorm:"column:channel;type:varchar(16);not null"`
	Resource      string    `gorm:"column:resource;type:varchar(32);not null"`
	UsageDate     string    `gorm:"column:usage_date;type:varchar(10);not null"`
	ExpiresAt     time.Time `gorm:"column:expires_at;not null;index"`
	FileSize      int64     `gorm:"column:file_size;not null"`
	Hold          HoldMap   `gorm:"column:hold;type:text;not null"`
	Released      bool      `gorm:"column:released;not null;default:false"`
	ActualBytes   int64     `gorm:"column:actual_bytes;not null;default:0"`
	RequestCount  int       `gorm:"column:request_count;not null;default:0"`
}

// TableName 指定 GORM 表名为 object_download。
func (EDownload) TableName() string {
	return "object_download"
}

// EDownloadReceipt 记录单次云端对象响应回执，按 (Bucket, RequestID) 保证幂等消费。
type EDownloadReceipt struct {
	Bucket    string `gorm:"column:bucket;type:varchar(255);primaryKey"`
	RequestID string `gorm:"column:request_id;type:varchar(255);primaryKey"`
	QID       string `gorm:"column:qid;type:varchar(32);not null;index"`
	Sent      int64  `gorm:"column:sent;not null"`
}

// TableName 指定 GORM 表名为 object_download_receipt。
func (EDownloadReceipt) TableName() string {
	return "object_download_receipt"
}

// EDownloadProcessedLog 记录已完整入账的不可变访问日志键，仅全文件入账成功后才写入。
type EDownloadProcessedLog struct {
	Bucket string `gorm:"column:bucket;type:varchar(255);primaryKey"`
	Key    string `gorm:"column:key;primaryKey"`
}

// TableName 指定 GORM 表名为 object_download_log。
func (EDownloadProcessedLog) TableName() string {
	return "object_download_log"
}

// AutoMigrate 自动迁移下载模块的三张核心表，便于测试和宿主集成。
func AutoMigrate(db *gorm.DB) error {
	return db.AutoMigrate(&EDownload{}, &EDownloadReceipt{}, &EDownloadProcessedLog{})
}
