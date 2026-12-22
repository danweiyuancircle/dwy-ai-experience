package tasks

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"strings"
	"time"

	"github.com/hibiken/asynq"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

const (
	// AsynqTaskType 是推送到 asynq 队列的统一任务分发类型名。
	AsynqTaskType = "eapi:task:execute"

	cancelKeyTTL          = 2 * time.Hour
	terminalPersistTimeout = 5 * time.Second
)

// Enqueuer 抽象任务入队通道；默认使用 EAsynqEnqueuer，单测可注入轻量实现。
type Enqueuer interface {
	Enqueue(ctx context.Context, taskID string) error
}

// ETaskPayload 是推送到 asynq 队列的任务消息载荷。
type ETaskPayload struct {
	TaskID string `json:"task_id"`
}

// EAsynqEnqueuer 基于 *asynq.Client 实现 Enqueuer。
type EAsynqEnqueuer struct {
	client *asynq.Client
	opts   []asynq.Option
}

// NewAsynqEnqueuer 构造基于 *asynq.Client 的入队器；默认关闭 asynq 隐式重试以对齐显式 Retry 语义。
func NewAsynqEnqueuer(client *asynq.Client, opts ...asynq.Option) *EAsynqEnqueuer {
	return &EAsynqEnqueuer{
		client: client,
		opts:   opts,
	}
}

// Enqueue 将 taskID 编码并投递到 asynq 队列。
// 默认仅设置 asynq.MaxRetry(0) 以关闭隐式重试；执行幂等性由 ExecuteTask 的 DB 条件原子抢占
// （WHERE id = ? AND status = 'pending'）保证，不依赖队列唯一键去重，避免崩溃恢复、超时归档或
// ErrorHandler 执行窗口内触发 ErrDuplicateTask 导致 Retry / RecoverPending 静默丢单。
func (e *EAsynqEnqueuer) Enqueue(ctx context.Context, taskID string) error {
	payload, err := json.Marshal(ETaskPayload{TaskID: taskID})
	if err != nil {
		return err
	}
	opts := make([]asynq.Option, 0, len(e.opts)+1)
	opts = append(opts, asynq.MaxRetry(0))
	opts = append(opts, e.opts...)
	_, err = e.client.EnqueueContext(ctx, asynq.NewTask(AsynqTaskType, payload), opts...)
	return err
}

// EListTasksFilter 定义任务列表分页与过滤条件。
type EListTasksFilter struct {
	Page     int
	PageSize int
	Status   ETaskStatus
	TaskType string
}

// ETaskServiceOptions 配置 ETaskService 的依赖项。
type ETaskServiceOptions struct {
	DB       *gorm.DB
	Redis    redis.Cmdable
	Registry *ETaskRegistry
	Enqueuer Enqueuer
	Logger   *slog.Logger
}

// ETaskService 封装任务创建、查询、列表、取消、重试、恢复与完整执行生命周期。
type ETaskService struct {
	db       *gorm.DB
	rdb      redis.Cmdable
	registry *ETaskRegistry
	enqueuer Enqueuer
	logger   *slog.Logger
}

// NewService 构造 ETaskService；DB、Registry 和 Enqueuer 为必填依赖。
func NewService(opts ETaskServiceOptions) (*ETaskService, error) {
	if opts.DB == nil {
		return nil, errors.New("tasks: db must not be nil")
	}
	if opts.Registry == nil {
		return nil, errors.New("tasks: registry must not be nil")
	}
	if opts.Enqueuer == nil {
		return nil, errors.New("tasks: enqueuer must not be nil")
	}
	logger := opts.Logger
	if logger == nil {
		logger = slog.Default()
	}
	return &ETaskService{
		db:       opts.DB,
		rdb:      opts.Redis,
		registry: opts.Registry,
		enqueuer: opts.Enqueuer,
		logger:   logger,
	}, nil
}

// Create 校验任务类型白名单与参数键数上限，持久化记录后推入任务队列。
func (s *ETaskService) Create(ctx context.Context, taskType string, params map[string]any) (*ETask, error) {
	name := strings.TrimSpace(taskType)
	if name == "" || len(name) > MaxTaskTypeLen || !s.registry.Has(name) {
		return nil, eapierrors.Business(CodeInvalidTaskType, fmt.Sprintf("不支持的任务类型: %s", taskType))
	}
	if params == nil {
		params = map[string]any{}
	}
	if len(params) > MaxParamsKeys {
		return nil, eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "params", Message: fmt.Sprintf("参数键数量不能超过 %d", MaxParamsKeys)},
		})
	}

	rawParams, err := json.Marshal(params)
	if err != nil {
		return nil, eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "params", Message: "参数无法序列化为 JSON"},
		})
	}

	now := dt.Now()
	task := &ETask{
		ID:         generateTaskID(),
		TaskType:   name,
		Status:     StatusPending,
		ParamsJSON: string(rawParams),
		Progress:   0,
		Logs:       formatLogLine("任务已创建, 等待执行"),
		CreatedAt:  now,
		UpdatedAt:  now,
	}
	if err := s.db.WithContext(ctx).Create(task).Error; err != nil {
		return nil, eapierrors.Internal(err)
	}
	if err := s.enqueuer.Enqueue(ctx, task.ID); err != nil {
		_ = s.markFailed(ctx, task.ID, StatusPending, fmt.Errorf("任务入队失败: %w", err))
		return nil, eapierrors.Internal(err)
	}
	return task, nil
}

// Get 按 ID 查询任务；不存在时返回 404 EError。
func (s *ETaskService) Get(ctx context.Context, taskID string) (*ETask, error) {
	var task ETask
	err := s.db.WithContext(ctx).Where("id = ?", taskID).First(&task).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, eapierrors.NotFound("任务")
	}
	if err != nil {
		return nil, eapierrors.Internal(err)
	}
	return &task, nil
}

// List 按分页和可选状态/任务类型过滤查询任务列表（按创建时间倒序）。
func (s *ETaskService) List(ctx context.Context, filter EListTasksFilter) ([]ETask, int64, response.EPagination, error) {
	pag := response.NewPagination(filter.Page, filter.PageSize, response.DefaultMaxPageSize)

	query := s.db.WithContext(ctx).Model(&ETask{})
	if filter.Status != "" {
		if !filter.Status.IsValid() {
			return nil, 0, pag, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: "status", Message: "任务状态值无效"},
			})
		}
		query = query.Where("status = ?", filter.Status)
	}
	if filter.TaskType != "" {
		query = query.Where("task_type = ?", filter.TaskType)
	}

	var total int64
	if err := query.Count(&total).Error; err != nil {
		return nil, 0, pag, eapierrors.Internal(err)
	}

	var items []ETask
	if err := query.Order("created_at DESC, id DESC").Offset(pag.Offset()).Limit(pag.Limit()).Find(&items).Error; err != nil {
		return nil, 0, pag, eapierrors.Internal(err)
	}
	return items, total, pag, nil
}

// Cancel 请求取消处于 pending 或 running 状态的任务，写入 Redis 取消标记（TTL 2 小时）。
// 任务已处于终态时返回 422 TASK_ALREADY_FINISHED。
func (s *ETaskService) Cancel(ctx context.Context, taskID string) (*ETask, error) {
	task, err := s.Get(ctx, taskID)
	if err != nil {
		return nil, err
	}
	if task.Status.IsTerminal() {
		return nil, eapierrors.Business(
			CodeTaskAlreadyFinished,
			fmt.Sprintf("任务已结束, 状态为 %s", task.Status),
		)
	}
	if s.rdb == nil {
		return nil, eapierrors.Internal(errors.New("tasks: redis client is required for cancel"))
	}
	if err := s.rdb.Set(ctx, cancelKey(taskID), "1", cancelKeyTTL).Err(); err != nil {
		return nil, eapierrors.Internal(err)
	}
	return task, nil
}

// Retry 重试 failed 或 canceled 状态的任务：原子校验并重置状态与进度，随后清除取消标记并重新入队。
// 非可重试状态返回 422 TASK_NOT_RETRYABLE；入队失败时回写为 failed 避免残留 pending。
func (s *ETaskService) Retry(ctx context.Context, taskID string) (*ETask, error) {
	task, err := s.Get(ctx, taskID)
	if err != nil {
		return nil, err
	}

	now := dt.Now()
	res := s.db.WithContext(ctx).Model(&ETask{}).
		Where("id = ? AND status IN ?", taskID, []ETaskStatus{StatusFailed, StatusCanceled}).
		Updates(map[string]any{
			"status":     StatusPending,
			"progress":   0,
			"result":     "",
			"logs":       appendLogExpr("任务重试, 重新入队"),
			"updated_at": now,
		})
	if res.Error != nil {
		return nil, eapierrors.Internal(res.Error)
	}
	if res.RowsAffected == 0 {
		return nil, eapierrors.Business(
			CodeTaskNotRetryable,
			fmt.Sprintf("只有失败或已取消的任务可以重试, 当前状态为 %s", task.Status),
		)
	}

	if s.rdb != nil {
		if err := s.rdb.Del(ctx, cancelKey(taskID)).Err(); err != nil {
			_ = s.markFailed(ctx, taskID, StatusPending, fmt.Errorf("清除取消标记失败: %w", err))
			return nil, eapierrors.Internal(err)
		}
	}

	if err := s.enqueuer.Enqueue(ctx, taskID); err != nil {
		_ = s.markFailed(ctx, taskID, StatusPending, fmt.Errorf("任务重新入队失败: %w", err))
		return nil, eapierrors.Internal(err)
	}
	return s.Get(ctx, taskID)
}

// RecoverPending 在 Worker 启动时扫描 pending / running 状态任务，
// 将中断的 running 任务重置为 pending 并追加恢复日志后重新入队。
// 约束：重置 running 任务仅限单 Worker 重启恢复场景使用；重复入队消息的幂等消费由 ExecuteTask
// 的 pending 条件原子抢占（RowsAffected == 0 无副作用返回）保证。
func (s *ETaskService) RecoverPending(ctx context.Context) (int, error) {
	var stale []ETask
	err := s.db.WithContext(ctx).
		Where("status IN ?", []ETaskStatus{StatusPending, StatusRunning}).
		Order("created_at ASC").
		Find(&stale).Error
	if err != nil {
		return 0, err
	}
	if len(stale) == 0 {
		return 0, nil
	}

	recovered := 0
	for i := range stale {
		task := &stale[i]
		if task.Status == StatusRunning {
			res := s.db.WithContext(ctx).Model(&ETask{}).
				Where("id = ? AND status = ?", task.ID, StatusRunning).
				Updates(map[string]any{
					"status":     StatusPending,
					"logs":       appendLogExpr("Worker 重启, 任务重新入队"),
					"updated_at": dt.Now(),
				})
			if res.Error != nil {
				return recovered, res.Error
			}
			if res.RowsAffected == 0 {
				continue
			}
		}
		if err := s.enqueuer.Enqueue(ctx, task.ID); err != nil {
			return recovered, err
		}
		recovered++
	}
	s.logger.Info("recovered pending tasks", "count", recovered)
	return recovered, nil
}

// ExecuteTask 执行单个任务的完整生命周期：
// 前置取消检查（若 pending 且已取消则原子置 canceled）-> pending 条件原子抢占置 running ->
// 调用 handler -> 处理 panic/error（写 {"error":...} 置 failed）->
// 若任务已标记取消则置 canceled -> 否则写 result 并置 progress=100、status=success。
func (s *ETaskService) ExecuteTask(ctx context.Context, taskID string) error {
	task, err := s.Get(ctx, taskID)
	if err != nil {
		return err
	}
	if task.Status != StatusPending {
		return nil
	}

	tc := &ETaskContext{
		TaskID:   task.ID,
		TaskType: task.TaskType,
		Params:   map[string]any{},
		svc:      s,
		db:       s.db,
		rdb:      s.rdb,
	}

	cancelled, err := tc.IsCancelled(ctx)
	if err != nil {
		return err
	}
	if cancelled {
		return s.db.WithContext(ctx).Model(&ETask{}).
			Where("id = ? AND status = ?", taskID, StatusPending).
			Updates(map[string]any{
				"status":     StatusCanceled,
				"logs":       appendLogExpr("任务已取消"),
				"updated_at": dt.Now(),
			}).Error
	}

	claim := s.db.WithContext(ctx).Model(&ETask{}).
		Where("id = ? AND status = ?", taskID, StatusPending).
		Updates(map[string]any{
			"status":     StatusRunning,
			"logs":       appendLogExpr("任务开始执行"),
			"updated_at": dt.Now(),
		})
	if claim.Error != nil {
		return claim.Error
	}
	if claim.RowsAffected == 0 {
		return nil
	}

	handler, ok := s.registry.Get(task.TaskType)
	if !ok {
		execErr := fmt.Errorf("unknown task type: %s", task.TaskType)
		_ = s.markFailed(ctx, taskID, StatusRunning, execErr)
		return execErr
	}

	if task.ParamsJSON != "" {
		if err := json.Unmarshal([]byte(task.ParamsJSON), &tc.Params); err != nil {
			_ = s.markFailed(ctx, taskID, StatusRunning, err)
			return err
		}
	}

	result, execErr := invokeHandler(ctx, handler, tc)
	if execErr != nil {
		_ = s.markFailed(ctx, taskID, StatusRunning, execErr)
		return execErr
	}

	if tc.wasCancelled() {
		return s.updateStatusAndLog(ctx, taskID, StatusRunning, StatusCanceled, nil, "任务已取消")
	}

	resultData := normalizeResult(result)
	rawResult, err := json.Marshal(resultData)
	if err != nil {
		_ = s.markFailed(ctx, taskID, StatusRunning, err)
		return err
	}
	if err := s.markSuccess(ctx, taskID, string(rawResult)); err != nil {
		return err
	}
	return nil
}

func invokeHandler(ctx context.Context, handler TaskHandler, tc *ETaskContext) (res any, err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("task panic: %v", r)
		}
	}()
	return handler(ctx, tc)
}

func normalizeResult(result any) map[string]any {
	if m, ok := result.(map[string]any); ok {
		return m
	}
	return map[string]any{"result": result}
}

func detachedPersistContext(ctx context.Context) (context.Context, context.CancelFunc) {
	return context.WithTimeout(context.WithoutCancel(ctx), terminalPersistTimeout)
}

func (s *ETaskService) markFailed(ctx context.Context, taskID string, fromStatus ETaskStatus, execErr error) error {
	raw, _ := json.Marshal(map[string]any{"error": execErr.Error()})
	resStr := string(raw)
	return s.updateStatusAndLog(ctx, taskID, fromStatus, StatusFailed, &resStr, fmt.Sprintf("任务执行失败: %v", execErr))
}

func (s *ETaskService) markSuccess(ctx context.Context, taskID string, resultJSON string) error {
	persistCtx, cancel := detachedPersistContext(ctx)
	defer cancel()
	return s.db.WithContext(persistCtx).Model(&ETask{}).
		Where("id = ? AND status = ?", taskID, StatusRunning).
		Updates(map[string]any{
			"status":     StatusSuccess,
			"progress":   100,
			"result":     resultJSON,
			"logs":       appendLogExpr("任务执行成功"),
			"updated_at": dt.Now(),
		}).Error
}

func (s *ETaskService) updateStatusAndLog(ctx context.Context, taskID string, fromStatus, status ETaskStatus, resultJSON *string, msg string) error {
	persistCtx, cancel := detachedPersistContext(ctx)
	defer cancel()
	updates := map[string]any{
		"status":     status,
		"logs":       appendLogExpr(msg),
		"updated_at": dt.Now(),
	}
	if resultJSON != nil {
		updates["result"] = *resultJSON
	}
	return s.db.WithContext(persistCtx).Model(&ETask{}).
		Where("id = ? AND status = ?", taskID, fromStatus).
		Updates(updates).Error
}

func (s *ETaskService) updateProgress(ctx context.Context, taskID string, value int) error {
	if value < 0 {
		value = 0
	} else if value > 100 {
		value = 100
	}
	return s.db.WithContext(ctx).Model(&ETask{}).Where("id = ?", taskID).Updates(map[string]any{
		"progress":   value,
		"updated_at": dt.Now(),
	}).Error
}

func (s *ETaskService) appendLog(ctx context.Context, taskID string, msg string) error {
	return s.db.WithContext(ctx).Model(&ETask{}).Where("id = ?", taskID).Updates(map[string]any{
		"logs":       appendLogExpr(msg),
		"updated_at": dt.Now(),
	}).Error
}

func appendLogExpr(msg string) clause.Expr {
	return gorm.Expr("COALESCE(logs, '') || ?", formatLogLine(msg))
}

func formatLogLine(msg string) string {
	return fmt.Sprintf("[%s] %s\n", dt.NowStr(dt.DefaultLayout), msg)
}
