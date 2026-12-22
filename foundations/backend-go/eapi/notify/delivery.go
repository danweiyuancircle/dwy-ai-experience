package notify

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"math"
	"regexp"
	"sort"
	"strings"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/periodic"
)

const (
	// DefaultDeliveryTableName 是持久投递队列的默认表名。
	DefaultDeliveryTableName = "webhook_deliveries"

	DeliveryStatusPending    = "pending"
	DeliveryStatusProcessing = "processing"
	DeliveryStatusRetry      = "retry"
	DeliveryStatusSent       = "sent"
	DeliveryStatusDead       = "dead"
	DeliveryStatusSuppressed = "suppressed"
)

var (
	deliveryTableNameRe = regexp.MustCompile(`^[A-Za-z_][A-Za-z0-9_]{0,62}$`)
	deliverySourceRe    = regexp.MustCompile(`^[a-z][a-z0-9_.-]{0,63}$`)
	safeErrorCodeRe     = regexp.MustCompile(`^[a-z][a-z0-9_.-]{0,63}$`)
)

// EDeliveryRecord 是持久化通知投递队列的 GORM 模型，联合主键为 (app_id, id)。
type EDeliveryRecord struct {
	AppID         string  `gorm:"column:app_id;type:varchar(128);primaryKey" json:"app_id"`
	ID            string  `gorm:"column:id;type:varchar(128);primaryKey" json:"id"`
	EventType     string  `gorm:"column:event_type;type:varchar(128);not null" json:"event_type"`
	PayloadJSON   string  `gorm:"column:payload;type:text;not null" json:"payload"`
	Status        string  `gorm:"column:status;type:varchar(20);not null;index" json:"status"`
	Attempts      int     `gorm:"column:attempts;not null;default:0" json:"attempts"`
	NextAttemptAt int64   `gorm:"column:next_attempt_at;not null;default:0;index" json:"next_attempt_at"`
	LeaseUntil    int64   `gorm:"column:lease_until;not null;default:0" json:"lease_until"`
	LeaseToken    *string `gorm:"column:lease_token;type:varchar(36)" json:"lease_token,omitempty"`
	ErrorCode     *string `gorm:"column:error_code;type:varchar(64)" json:"error_code,omitempty"`
	MessageID     *string `gorm:"column:message_id;type:varchar(128)" json:"message_id,omitempty"`
}

// TableName 返回默认表名 webhook_deliveries；自定义表名时通过 EGORMDeliveryQueue.Table 指定。
func (EDeliveryRecord) TableName() string {
	return DefaultDeliveryTableName
}

// EDeliveryPolicy 定义队列批量领取、租约、轮询与指数退避重试预算。
type EDeliveryPolicy struct {
	MaxAttempts             int
	BatchSize               int
	LeaseSeconds            int64
	PollInterval            time.Duration
	RetryCapSeconds         int64
	ProviderRetryCapSeconds int64
}

// DefaultDeliveryPolicy 返回与 Python DeliveryPolicy 一致的默认投递预算。
func DefaultDeliveryPolicy() EDeliveryPolicy {
	return EDeliveryPolicy{
		MaxAttempts:             8,
		BatchSize:               25,
		LeaseSeconds:            60,
		PollInterval:            2 * time.Second,
		RetryCapSeconds:         3600,
		ProviderRetryCapSeconds: 86400,
	}
}

func (p EDeliveryPolicy) normalized() EDeliveryPolicy {
	def := DefaultDeliveryPolicy()
	if p.MaxAttempts <= 0 {
		p.MaxAttempts = def.MaxAttempts
	}
	if p.BatchSize <= 0 {
		p.BatchSize = def.BatchSize
	}
	if p.LeaseSeconds <= 0 {
		p.LeaseSeconds = def.LeaseSeconds
	}
	if p.PollInterval <= 0 {
		p.PollInterval = def.PollInterval
	}
	if p.RetryCapSeconds <= 0 {
		p.RetryCapSeconds = def.RetryCapSeconds
	}
	if p.ProviderRetryCapSeconds <= 0 {
		p.ProviderRetryCapSeconds = def.ProviderRetryCapSeconds
	}
	return p
}

type targetDeliveryState struct {
	Fingerprint   string  `json:"fingerprint"`
	Status        string  `json:"status"`
	Attempts      int     `json:"attempts"`
	NextAttemptAt int64   `json:"next_attempt_at"`
	ErrorCode     *string `json:"error_code"`
	MessageID     *string `json:"message_id"`
}

type deliveryPayload struct {
	Content       string                          `json:"content"`
	Appearance    *ENotificationAppearance        `json:"appearance,omitempty"`
	Notifications map[string]*targetDeliveryState `json:"notifications,omitempty"`
}

// EGORMDeliveryQueueOptions 配置持久化通知投递队列的依赖项。
type EGORMDeliveryQueueOptions struct {
	DB            *gorm.DB
	TableName     string
	Source        string
	Notifier      *ENotifier
	Policy        EDeliveryPolicy
	Appearance    *ENotificationAppearance
	AllowedScopes []string
	Clock         func() time.Time
	Logger        *slog.Logger
}

// EGORMDeliveryQueue 基于 GORM 实现事务去重入队、租约领取、事务外发送、目标指纹校验与指数退避重试。
type EGORMDeliveryQueue struct {
	db            *gorm.DB
	tableName     string
	source        string
	notifier      *ENotifier
	policy        EDeliveryPolicy
	appearance    *ENotificationAppearance
	allowedScopes map[string]struct{}
	clock         func() time.Time
	logger        *slog.Logger
}

// NewGORMDeliveryQueue 构造 EGORMDeliveryQueue；DB、Source、Notifier 为必填项。
func NewGORMDeliveryQueue(opts EGORMDeliveryQueueOptions) (*EGORMDeliveryQueue, error) {
	if opts.DB == nil {
		return nil, errors.New("notify: db must not be nil")
	}
	if opts.Notifier == nil {
		return nil, errors.New("notify: notifier must not be nil")
	}
	if !deliverySourceRe.MatchString(opts.Source) {
		return nil, errors.New("invalid_webhook_source")
	}
	tableName := opts.TableName
	if tableName == "" {
		tableName = DefaultDeliveryTableName
	}
	if !deliveryTableNameRe.MatchString(tableName) {
		return nil, errors.New("invalid_delivery_table_name")
	}
	if opts.Appearance != nil {
		if err := opts.Appearance.Validate(); err != nil {
			return nil, err
		}
	}
	var scopes map[string]struct{}
	if opts.AllowedScopes != nil {
		scopes = make(map[string]struct{}, len(opts.AllowedScopes))
		for _, s := range opts.AllowedScopes {
			scopes[s] = struct{}{}
		}
	}
	clock := opts.Clock
	if clock == nil {
		clock = time.Now
	}
	logger := opts.Logger
	if logger == nil {
		logger = slog.Default()
	}

	return &EGORMDeliveryQueue{
		db:            opts.DB,
		tableName:     tableName,
		source:        opts.Source,
		notifier:      opts.Notifier,
		policy:        opts.Policy.normalized(),
		appearance:    opts.Appearance,
		allowedScopes: scopes,
		clock:         clock,
		logger:        logger,
	}, nil
}

// AutoMigrate 为当前队列绑定的数据表执行结构迁移。
func (q *EGORMDeliveryQueue) AutoMigrate() error {
	return q.db.Table(q.tableName).AutoMigrate(&EDeliveryRecord{})
}

// Sink 返回可直接挂载到 Webhook 路由的 EventSink；会校验事件来源与队列 source 一致。
func (q *EGORMDeliveryQueue) Sink() EventSink {
	return func(ctx context.Context, event ENotificationEvent) (bool, error) {
		if event.Source != q.source {
			return false, errors.New("webhook source does not match delivery queue")
		}
		return q.Enqueue(ctx, event.Scope, event.EventID, event.EventType, event.Content, event.Appearance)
	}
}

// Enqueue 原子去重并入队；联合主键 (app_id, id) 冲突时静默忽略并返回 (false, nil)。
func (q *EGORMDeliveryQueue) Enqueue(
	ctx context.Context, appID, eventID, eventType, content string, appearance *ENotificationAppearance,
) (bool, error) {
	return q.EnqueueTx(ctx, q.db, appID, eventID, eventType, content, appearance)
}

// EnqueueTx 在调用方事务 tx 内执行原子去重入队，便于与业务状态同事务提交。
func (q *EGORMDeliveryQueue) EnqueueTx(
	ctx context.Context, tx *gorm.DB, appID, eventID, eventType, content string, appearance *ENotificationAppearance,
) (bool, error) {
	if err := validateNonEmptyBounded(appID, 128, "invalid_notification_scope"); err != nil {
		return false, err
	}
	if err := validateNonEmptyBounded(eventID, 128, "invalid_notification_event_id"); err != nil {
		return false, err
	}
	if err := validateNonEmptyBounded(eventType, 128, "invalid_notification_event_type"); err != nil {
		return false, err
	}
	if err := validateNonEmptyBounded(content, 65536, "invalid_notification_content"); err != nil {
		return false, err
	}
	if appearance != nil {
		if err := appearance.Validate(); err != nil {
			return false, err
		}
	}

	rawPayload, err := json.Marshal(deliveryPayload{
		Content:    content,
		Appearance: appearance,
	})
	if err != nil {
		return false, err
	}

	rec := EDeliveryRecord{
		AppID:       appID,
		ID:          eventID,
		EventType:   eventType,
		PayloadJSON: string(rawPayload),
		Status:      DeliveryStatusPending,
	}
	res := tx.WithContext(ctx).Table(q.tableName).
		Clauses(clause.OnConflict{
			Columns:   []clause.Column{{Name: "app_id"}, {Name: "id"}},
			DoNothing: true,
		}).
		Create(&rec)
	if res.Error != nil {
		return false, res.Error
	}
	return res.RowsAffected > 0, nil
}

// ProcessPending 批量按条件原子领取待发记录并在事务外发送，返回本轮最终进入 sent 状态的记录数。
func (q *EGORMDeliveryQueue) ProcessPending(ctx context.Context) (int, error) {
	sentCount := 0
	for range q.policy.BatchSize {
		if err := ctx.Err(); err != nil {
			return sentCount, err
		}
		now := q.clock().Unix()
		token := uuid.NewString()

		var rec EDeliveryRecord
		query := q.db.WithContext(ctx).Table(q.tableName).
			Where("status IN ? AND next_attempt_at <= ? AND lease_until <= ?",
				[]string{DeliveryStatusPending, DeliveryStatusRetry, DeliveryStatusProcessing}, now, now)
		if q.allowedScopes != nil {
			scopes := make([]string, 0, len(q.allowedScopes))
			for s := range q.allowedScopes {
				scopes = append(scopes, s)
			}
			if len(scopes) == 0 {
				break
			}
			query = query.Where("app_id IN ?", scopes)
		}

		err := query.Order("next_attempt_at ASC, app_id ASC, id ASC").First(&rec).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			break
		}
		if err != nil {
			return sentCount, err
		}

		// 条件更新领取租约，防止多消费者并发重复领取。
		claimRes := q.db.WithContext(ctx).Table(q.tableName).
			Where("app_id = ? AND id = ? AND status IN ? AND next_attempt_at <= ? AND lease_until <= ?",
				rec.AppID, rec.ID,
				[]string{DeliveryStatusPending, DeliveryStatusRetry, DeliveryStatusProcessing}, now, now).
			Updates(map[string]any{
				"status":      DeliveryStatusProcessing,
				"lease_token": token,
				"lease_until": now + q.policy.LeaseSeconds,
			})
		if claimRes.Error != nil {
			return sentCount, claimRes.Error
		}
		if claimRes.RowsAffected == 0 {
			continue
		}
		rec.LeaseToken = &token

		updates, stillOwned, err := q.deliverRecord(ctx, &rec, token)
		if err != nil {
			return sentCount, err
		}
		if !stillOwned {
			continue
		}

		updates["lease_token"] = nil
		updates["lease_until"] = int64(0)
		finRes := q.db.WithContext(ctx).Table(q.tableName).
			Where("app_id = ? AND id = ? AND lease_token = ?", rec.AppID, rec.ID, token).
			Updates(updates)
		if finRes.Error != nil {
			return sentCount, finRes.Error
		}
		if finRes.RowsAffected > 0 && updates["status"] == DeliveryStatusSent {
			sentCount++
		}
	}
	return sentCount, nil
}

// RequeueFailed 重置指定记录下处于 dead/retry 状态的目标，重新进入待发队列；
// 拒绝活跃租约、已成功目标、不在快照中的目标、缺失目标以及 URL 指纹已变更的目标。
func (q *EGORMDeliveryQueue) RequeueFailed(ctx context.Context, appID, eventID string, targets []string) (bool, error) {
	if err := validateNonEmptyBounded(appID, 128, "invalid_notification_scope"); err != nil {
		return false, err
	}
	if err := validateNonEmptyBounded(eventID, 128, "invalid_notification_event_id"); err != nil {
		return false, err
	}
	if len(targets) == 0 {
		return false, errors.New("invalid_notification_targets")
	}
	seen := make(map[string]struct{}, len(targets))
	for _, name := range targets {
		if strings.TrimSpace(name) == "" {
			return false, errors.New("invalid_notification_targets")
		}
		if _, dup := seen[name]; dup {
			return false, errors.New("invalid_notification_targets")
		}
		seen[name] = struct{}{}
	}

	var requeued bool
	err := q.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		now := q.clock().Unix()
		var rec EDeliveryRecord
		err := tx.Table(q.tableName).Where("app_id = ? AND id = ?", appID, eventID).First(&rec).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil
		}
		if err != nil {
			return err
		}
		if rec.LeaseUntil > now {
			return errors.New("notification_active_lease")
		}

		var payload deliveryPayload
		if err := json.Unmarshal([]byte(rec.PayloadJSON), &payload); err != nil {
			return err
		}
		if len(payload.Notifications) == 0 {
			return nil
		}

		failedStates := make([]*targetDeliveryState, 0, len(targets))
		for _, name := range targets {
			st, ok := payload.Notifications[name]
			if !ok {
				return errors.New("notification_target_not_in_snapshot")
			}
			if st.Status == DeliveryStatusSent {
				return errors.New("notification_target_sent")
			}
			fp, exists := q.notifier.TargetFingerprint(name)
			if !exists {
				return errors.New("notification_target_missing")
			}
			if fp != st.Fingerprint {
				return errors.New("notification_target_changed")
			}
			if st.Status == DeliveryStatusDead || st.Status == DeliveryStatusRetry {
				failedStates = append(failedStates, st)
			}
		}
		if len(failedStates) == 0 {
			return nil
		}

		for _, st := range failedStates {
			st.Status = DeliveryStatusPending
			st.Attempts = 0
			st.NextAttemptAt = now
			st.ErrorCode = nil
			st.MessageID = nil
		}

		raw, err := json.Marshal(payload)
		if err != nil {
			return err
		}
		agg := aggregateTargetStates(payload.Notifications)
		agg["payload"] = string(raw)
		agg["lease_until"] = int64(0)
		agg["lease_token"] = nil

		where := tx.Table(q.tableName).Where("app_id = ? AND id = ? AND lease_until <= ? AND status = ?",
			appID, eventID, now, rec.Status)
		if rec.LeaseToken == nil {
			where = where.Where("lease_token IS NULL")
		} else {
			where = where.Where("lease_token = ?", *rec.LeaseToken)
		}
		res := where.Updates(agg)
		if res.Error != nil {
			return res.Error
		}
		requeued = res.RowsAffected > 0
		return nil
	})
	return requeued, err
}

// Run 周期性轮询并投递待发通知，直至 ctx 取消。单轮未知错误仅记录固定错误码，不中止循环。
func (q *EGORMDeliveryQueue) Run(ctx context.Context) error {
	return periodic.Run(ctx, periodic.EPeriodicOptions{
		Interval:       q.policy.PollInterval,
		RunImmediately: true,
	}, func(runCtx context.Context) error {
		if _, err := q.ProcessPending(runCtx); err != nil && !errors.Is(err, context.Canceled) && !errors.Is(err, context.DeadlineExceeded) {
			q.logger.Error("webhook delivery processor failed", "code", "WEBHOOK_PROCESSOR_FAILED")
		}
		return nil
	})
}

func (q *EGORMDeliveryQueue) deliverRecord(ctx context.Context, rec *EDeliveryRecord, token string) (map[string]any, bool, error) {
	if q.allowedScopes != nil {
		if _, allowed := q.allowedScopes[rec.AppID]; !allowed {
			return map[string]any{
				"status":     DeliveryStatusSuppressed,
				"payload":    "{}",
				"error_code": nil,
			}, true, nil
		}
	}

	var payload deliveryPayload
	if err := json.Unmarshal([]byte(rec.PayloadJSON), &payload); err != nil {
		code := "invalid_payload"
		return map[string]any{
			"status":     DeliveryStatusDead,
			"error_code": &code,
		}, true, nil
	}

	changed := false
	if payload.Appearance == nil && q.appearance != nil {
		cp := *q.appearance
		payload.Appearance = &cp
		changed = true
	}
	if payload.Notifications == nil {
		payload.Notifications = make(map[string]*targetDeliveryState, len(q.notifier.Targets()))
		for _, name := range q.notifier.Targets() {
			fp, _ := q.notifier.TargetFingerprint(name)
			payload.Notifications[name] = &targetDeliveryState{
				Fingerprint: fp,
				Status:      DeliveryStatusPending,
			}
		}
		changed = true
	}
	if changed {
		ok, err := q.checkpointPayload(ctx, rec.AppID, rec.ID, token, &payload)
		if err != nil || !ok {
			return nil, false, err
		}
	}

	targetNames := make([]string, 0, len(payload.Notifications))
	for name := range payload.Notifications {
		targetNames = append(targetNames, name)
	}
	sort.Strings(targetNames)

	for _, name := range targetNames {
		st := payload.Notifications[name]
		if st.Status == DeliveryStatusSent || st.Status == DeliveryStatusDead {
			continue
		}
		fp, exists := q.notifier.TargetFingerprint(name)
		if !exists {
			code := "notification_target_missing"
			st.Status = DeliveryStatusDead
			st.ErrorCode = &code
		} else if fp != st.Fingerprint {
			// 目标 URL 指纹变化即终止投递，避免配置变更后向错误群组补发历史消息。
			code := "notification_target_changed"
			st.Status = DeliveryStatusDead
			st.ErrorCode = &code
		} else if st.NextAttemptAt <= q.clock().Unix() {
			ok, err := q.checkpointLease(ctx, rec.AppID, rec.ID, token, q.clock().Unix()+q.policy.LeaseSeconds)
			if err != nil || !ok {
				return nil, false, err
			}
			res, sendErr := q.notifier.Send(ctx, payload.Content, ESendOptions{
				Targets:           []string{name},
				DefaultAppearance: payload.Appearance,
			})
			if sendErr != nil {
				q.applyFailure(st, &EDeliveryError{Code: sendErr.Error(), Permanent: true})
			} else if len(res.Deliveries) != 1 || res.Deliveries[0].Target != name {
				q.applyFailure(st, &EDeliveryError{Code: "webhook_invalid_response"})
			} else {
				d := res.Deliveries[0]
				if !d.Success {
					q.applyFailure(st, NewDeliveryErrorFromResult(d))
				} else if d.MessageID != "" && len(d.MessageID) > 128 {
					q.applyFailure(st, &EDeliveryError{Code: "webhook_invalid_response"})
				} else {
					st.Status = DeliveryStatusSent
					st.Attempts++
					st.ErrorCode = nil
					if d.MessageID != "" {
						mid := d.MessageID
						st.MessageID = &mid
					}
				}
			}
		}

		ok, err := q.checkpointPayload(ctx, rec.AppID, rec.ID, token, &payload)
		if err != nil || !ok {
			return nil, false, err
		}
	}

	raw, err := json.Marshal(payload)
	if err != nil {
		return nil, false, err
	}
	agg := aggregateTargetStates(payload.Notifications)
	agg["payload"] = string(raw)
	return agg, true, nil
}

func (q *EGORMDeliveryQueue) applyFailure(st *targetDeliveryState, failure *EDeliveryError) {
	code := failure.Code
	if !safeErrorCodeRe.MatchString(code) {
		code = "webhook_delivery_error"
	}
	var providerDelay int64
	if failure.RetryAfter != nil && !math.IsNaN(*failure.RetryAfter) && !math.IsInf(*failure.RetryAfter, 0) && *failure.RetryAfter >= 0 {
		ceilSec := int64(math.Ceil(*failure.RetryAfter))
		if ceilSec > q.policy.ProviderRetryCapSeconds {
			ceilSec = q.policy.ProviderRetryCapSeconds
		}
		providerDelay = ceilSec
	}

	st.Attempts++
	backoff := computeBackoffSeconds(st.Attempts, q.policy.RetryCapSeconds)
	delay := max(providerDelay, backoff)
	st.NextAttemptAt = q.clock().Unix() + delay
	st.ErrorCode = &code
	if failure.Permanent || st.Attempts >= q.policy.MaxAttempts {
		st.Status = DeliveryStatusDead
	} else {
		st.Status = DeliveryStatusRetry
	}
}

func computeBackoffSeconds(attempts int, capSeconds int64) int64 {
	if attempts <= 0 {
		return 1
	}
	if attempts >= 30 {
		return capSeconds
	}
	delay := int64(1) << attempts
	if delay > capSeconds {
		return capSeconds
	}
	return delay
}

func aggregateTargetStates(states map[string]*targetDeliveryState) map[string]any {
	hasRetrying := false
	hasDead := false
	maxAttempts := 0
	var minNextAttempt int64
	var firstErr *string
	var firstMsgID *string

	names := make([]string, 0, len(states))
	for name := range states {
		names = append(names, name)
	}
	sort.Strings(names)

	for _, name := range names {
		st := states[name]
		if st.Attempts > maxAttempts {
			maxAttempts = st.Attempts
		}
		if st.ErrorCode != nil && firstErr == nil {
			c := *st.ErrorCode
			firstErr = &c
		}
		if st.MessageID != nil && firstMsgID == nil {
			m := *st.MessageID
			firstMsgID = &m
		}
		if st.Status != DeliveryStatusSent && st.Status != DeliveryStatusDead {
			if !hasRetrying || st.NextAttemptAt < minNextAttempt {
				minNextAttempt = st.NextAttemptAt
			}
			hasRetrying = true
		}
		if st.Status == DeliveryStatusDead {
			hasDead = true
		}
	}

	status := DeliveryStatusSent
	if hasRetrying {
		status = DeliveryStatusRetry
	} else if hasDead {
		status = DeliveryStatusDead
	}
	return map[string]any{
		"status":          status,
		"attempts":        maxAttempts,
		"next_attempt_at": minNextAttempt,
		"error_code":      firstErr,
		"message_id":      firstMsgID,
	}
}

func (q *EGORMDeliveryQueue) checkpointPayload(ctx context.Context, appID, eventID, token string, payload *deliveryPayload) (bool, error) {
	raw, err := json.Marshal(payload)
	if err != nil {
		return false, err
	}
	res := q.db.WithContext(ctx).Table(q.tableName).
		Where("app_id = ? AND id = ? AND lease_token = ?", appID, eventID, token).
		Update("payload", string(raw))
	return res.RowsAffected > 0, res.Error
}

func (q *EGORMDeliveryQueue) checkpointLease(ctx context.Context, appID, eventID, token string, leaseUntil int64) (bool, error) {
	res := q.db.WithContext(ctx).Table(q.tableName).
		Where("app_id = ? AND id = ? AND lease_token = ?", appID, eventID, token).
		Update("lease_until", leaseUntil)
	return res.RowsAffected > 0, res.Error
}

// GetRecord 按联合主键查询队列投递记录（主要用于运维排查与测试断言）。
func (q *EGORMDeliveryQueue) GetRecord(ctx context.Context, appID, eventID string) (*EDeliveryRecord, error) {
	var rec EDeliveryRecord
	if err := q.db.WithContext(ctx).Table(q.tableName).Where("app_id = ? AND id = ?", appID, eventID).First(&rec).Error; err != nil {
		return nil, err
	}
	return &rec, nil
}
