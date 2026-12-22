package downloads

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"reflect"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/periodic"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/storage"
)

// AuthorizationProvider 根据已认证用户与业务资源标识返回允许下载的对象键，拒绝时返回错误。
type AuthorizationProvider interface {
	Authorize(ctx context.Context, userID int64, resource, resourceID string) (string, error)
}

// StorageProvider 绑定单一存储桶，提供对象元信息查询与覆盖 qid 的 GET 预签名能力。
// *storage.ES3Storage 自动满足此接口。
type StorageProvider interface {
	Bucket() string
	Stat(ctx context.Context, key string) (storage.EObjectInfo, error)
	PresignDownload(ctx context.Context, key, qid string, ttl time.Duration) (storage.ESignedLink, error)
}

// 编译期断言，确保 *storage.ES3Storage 始终满足 StorageProvider。
var _ StorageProvider = (*storage.ES3Storage)(nil)

// AccessLogProvider 读取服务端可信、不可变的访问日志。
// 任意读取失败必须返回错误，严禁静默返回部分成功，否则会导致误释放未到达日志的冻结。
type AccessLogProvider interface {
	ListLogs(ctx context.Context) ([]string, error)
	ReadEvents(ctx context.Context, key string) ([]EDownloadEvent, error)
}

// EIssueRequest 描述一次下载链接签发请求。UserID 必须来源于认证上下文。
type EIssueRequest struct {
	UserID     int64
	Resource   string
	ResourceID string
	Channel    string
}

// EDownloadManagerOptions 聚合构造 EDownloadManager 所需的全部注入依赖。
type EDownloadManagerOptions struct {
	Storage       StorageProvider
	AccessLogs    AccessLogProvider
	Authorization AuthorizationProvider
	Quota         QuotaProvider
	Repository    DownloadRepository
	Config        EDownloadConfig
	// Logger 可选；未提供时使用 slog.Default()。对账异常日志仅记录错误类型名，不输出原文。
	Logger *slog.Logger
}

// EDownloadManager 管理单一存储桶的短期下载凭证签发与实际流量对账。
// 宿主负责启动并通过 ctx 取消 Run。
type EDownloadManager struct {
	storage       StorageProvider
	accessLogs    AccessLogProvider
	authorization AuthorizationProvider
	quota         QuotaProvider
	repository    DownloadRepository
	config        EDownloadConfig
	logger        *slog.Logger
}

// NewDownloadManager 校验依赖与配置并创建 EDownloadManager。
// 未填写的配置字段将自动填充默认值（TTL=300s, ReconcileInterval=300s, SettlementGrace=3600s）。
func NewDownloadManager(opts EDownloadManagerOptions) (*EDownloadManager, error) {
	if opts.Storage == nil {
		return nil, errors.New("downloads: storage provider is required")
	}
	if opts.AccessLogs == nil {
		return nil, errors.New("downloads: access log provider is required")
	}
	if opts.Authorization == nil {
		return nil, errors.New("downloads: authorization provider is required")
	}
	if opts.Quota == nil {
		return nil, errors.New("downloads: quota provider is required")
	}
	if opts.Repository == nil {
		return nil, errors.New("downloads: repository is required")
	}

	cfg := opts.Config.withDefaults()
	if err := cfg.Validate(); err != nil {
		return nil, err
	}

	logger := opts.Logger
	if logger == nil {
		logger = slog.Default()
	}

	return &EDownloadManager{
		storage:       opts.Storage,
		accessLogs:    opts.AccessLogs,
		authorization: opts.Authorization,
		quota:         opts.Quota,
		repository:    opts.Repository,
		config:        cfg,
		logger:        logger,
	}, nil
}

// Config 返回生效的下载配置副本。
func (m *EDownloadManager) Config() EDownloadConfig {
	return m.config
}

// Issue 先鉴权再读取对象大小，生成预签名凭证并在配额冻结成功后返回下载链接。
func (m *EDownloadManager) Issue(ctx context.Context, req EIssueRequest) (storage.ESignedLink, error) {
	key, err := m.authorization.Authorize(ctx, req.UserID, req.Resource, req.ResourceID)
	if err != nil {
		return storage.ESignedLink{}, err
	}
	info, err := m.storage.Stat(ctx, key)
	if err != nil {
		return storage.ESignedLink{}, err
	}
	if info.SizeBytes <= 0 {
		return storage.ESignedLink{}, errors.New("downloads: cannot issue link for empty object")
	}

	qid := strings.ReplaceAll(uuid.NewString(), "-", "")
	link, err := m.storage.PresignDownload(ctx, key, qid, m.config.TTL)
	if err != nil {
		return storage.ESignedLink{}, err
	}
	if link.QID != qid || link.SignatureHash == "" || !link.ExpiresAt.After(dt.UTCNow()) {
		return storage.ESignedLink{}, errors.New("downloads: invalid signed link returned by storage")
	}

	row := &EDownload{
		QID:           qid,
		UserID:        req.UserID,
		Bucket:        m.storage.Bucket(),
		ObjectKey:     key,
		SignatureHash: link.SignatureHash,
		Channel:       req.Channel,
		Resource:      req.Resource,
		UsageDate:     dt.TodayStr(),
		ExpiresAt:     link.ExpiresAt.UTC(),
		FileSize:      info.SizeBytes,
	}
	if err := m.repository.Create(ctx, row, m.quota); err != nil {
		return storage.ESignedLink{}, err
	}
	return link, nil
}

// GetDownload 按申请人 UserID 和 QID 查询下载计量状态，无归属记录时返回 (nil, nil)。
func (m *EDownloadManager) GetDownload(ctx context.Context, userID int64, qid string) (*EDownload, error) {
	return m.repository.Get(ctx, userID, qid)
}

// Reconcile 执行一轮完整对账：消费所有未处理日志，再处理已过宽限期的冻结记录。
// 若日志列举或读取失败，直接返回错误且不执行过期释放，避免在日志滞后/故障时误释放冻结。
func (m *EDownloadManager) Reconcile(ctx context.Context) error {
	bucket := m.storage.Bucket()
	keys, err := m.accessLogs.ListLogs(ctx)
	if err != nil {
		return err
	}
	processed, err := m.repository.Processed(ctx, bucket)
	if err != nil {
		return err
	}

	for _, key := range keys {
		if _, done := processed[key]; done {
			continue
		}
		events, err := m.accessLogs.ReadEvents(ctx, key)
		if err != nil {
			return err
		}
		for _, event := range events {
			if event.Bucket != bucket || event.RequestID == "" || event.Sent <= 0 {
				return errors.New("downloads: invalid download event")
			}
			if err := m.repository.Record(ctx, event, m.quota); err != nil {
				return err
			}
		}
		if err := m.repository.Complete(ctx, bucket, key); err != nil {
			return err
		}
	}

	cutoff := dt.UTCNow().Add(-m.config.SettlementGrace)
	return m.repository.Expire(ctx, bucket, cutoff, m.quota)
}

// Run 按配置周期串行执行对账，直至 ctx 被取消。
// 为防止日志泄露可能包含预签名 URL 或凭据的异常原文，失败时仅记录错误类型名。
func (m *EDownloadManager) Run(ctx context.Context) error {
	return periodic.Run(ctx, periodic.EPeriodicOptions{
		Interval:       m.config.ReconcileInterval,
		RunImmediately: true,
	}, func(runCtx context.Context) error {
		if err := m.Reconcile(runCtx); err != nil {
			if runCtx.Err() != nil {
				return runCtx.Err()
			}
			m.logger.Error("download_reconciliation_failed", "error", errorTypeName(err))
		}
		return nil
	})
}

func errorTypeName(err error) string {
	if err == nil {
		return ""
	}
	t := reflect.TypeOf(err)
	if t == nil {
		return "error"
	}
	return fmt.Sprintf("%s", t)
}
