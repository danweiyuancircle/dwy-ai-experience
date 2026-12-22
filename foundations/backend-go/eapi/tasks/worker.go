package tasks

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"

	"github.com/hibiken/asynq"
	"github.com/redis/go-redis/v9"
)

// ETaskWorkerOptions 配置 ETaskWorker 的 Redis 连接、asynq 参数与任务服务。
type ETaskWorkerOptions struct {
	// RedisOpt 与 RedisClient 二选一；同时传入时优先使用 RedisClient。
	RedisOpt    asynq.RedisConnOpt
	RedisClient redis.UniversalClient
	Config      asynq.Config
	Service     *ETaskService
}

// ETaskWorker 封装 *asynq.Server 与 *asynq.ServeMux，启动前自动恢复未完成任务。
type ETaskWorker struct {
	server  *asynq.Server
	mux     *asynq.ServeMux
	service *ETaskService
}

// NewWorker 构造 ETaskWorker 并绑定任务执行处理器。
func NewWorker(opts ETaskWorkerOptions) (*ETaskWorker, error) {
	if opts.Service == nil {
		return nil, errors.New("tasks: service must not be nil")
	}

	var srv *asynq.Server
	switch {
	case opts.RedisClient != nil:
		srv = asynq.NewServerFromRedisClient(opts.RedisClient, opts.Config)
	case opts.RedisOpt != nil:
		srv = asynq.NewServer(opts.RedisOpt, opts.Config)
	default:
		return nil, errors.New("tasks: either RedisClient or RedisOpt must be provided")
	}

	mux := asynq.NewServeMux()
	w := &ETaskWorker{
		server:  srv,
		mux:     mux,
		service: opts.Service,
	}
	mux.HandleFunc(AsynqTaskType, w.handleTask)
	return w, nil
}

// ServeMux 返回内部 *asynq.ServeMux，便于在测试或宿主场景直接派发任务。
func (w *ETaskWorker) ServeMux() *asynq.ServeMux {
	return w.mux
}

// Start 在非阻塞模式下先调用 RecoverPending 恢复历史任务，再启动 asynq Server。
func (w *ETaskWorker) Start(ctx context.Context) error {
	if _, err := w.service.RecoverPending(ctx); err != nil {
		return fmt.Errorf("tasks: recover pending failed: %w", err)
	}
	return w.server.Start(w.mux)
}

// Run 阻塞运行 Worker，启动前自动调用 RecoverPending。
func (w *ETaskWorker) Run(ctx context.Context) error {
	if _, err := w.service.RecoverPending(ctx); err != nil {
		return fmt.Errorf("tasks: recover pending failed: %w", err)
	}
	return w.server.Run(w.mux)
}

// Shutdown 优雅停止 Worker，等待在途任务完成或超时。
func (w *ETaskWorker) Shutdown() {
	w.server.Shutdown()
}

func (w *ETaskWorker) handleTask(ctx context.Context, task *asynq.Task) error {
	var payload ETaskPayload
	if err := json.Unmarshal(task.Payload(), &payload); err != nil {
		return fmt.Errorf("%w: tasks: invalid asynq payload: %w", asynq.RevokeTask, err)
	}
	if payload.TaskID == "" {
		return fmt.Errorf("%w: tasks: empty task_id in payload", asynq.RevokeTask)
	}
	if err := w.service.ExecuteTask(ctx, payload.TaskID); err != nil {
		// 包装 asynq.RevokeTask 使 asynq 保留 ErrorHandler 通知的同时走 markAsDone，
		// 避免在 MaxRetry(0) 下把已由 DB 接管的失败任务长期滞留在 90 天 archived 集合中。
		return fmt.Errorf("%w: %w", asynq.RevokeTask, err)
	}
	return nil
}
