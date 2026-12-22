package tasks

import (
	"context"
	"errors"
	"sync"

	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"
)

const cancelKeyPrefix = "task_cancel:"

// ETaskContext 注入到任务处理函数中的执行上下文，统一封装日志、进度、取消检查与数据库访问。
type ETaskContext struct {
	TaskID   string
	TaskType string
	Params   map[string]any

	svc *ETaskService
	db  *gorm.DB
	rdb redis.Cmdable

	mu        sync.RWMutex
	cancelled bool
}

// DB 返回绑定到应用数据库的 *gorm.DB 实例。
func (tc *ETaskContext) DB() *gorm.DB {
	return tc.db
}

// Log 向当前任务追加一条带时间戳的执行日志。
func (tc *ETaskContext) Log(ctx context.Context, msg string) error {
	return tc.svc.appendLog(ctx, tc.TaskID, msg)
}

// UpdateProgress 更新任务进度（自动裁剪到 0..100），msg 非空时同时追加一条日志。
func (tc *ETaskContext) UpdateProgress(ctx context.Context, value int, msg string) error {
	if err := tc.svc.updateProgress(ctx, tc.TaskID, value); err != nil {
		return err
	}
	if msg != "" {
		return tc.svc.appendLog(ctx, tc.TaskID, msg)
	}
	return nil
}

// IsCancelled 检查当前任务是否收到取消请求。
// 首次从 Redis 读取到 task_cancel:{task_id} 后缓存到内存，避免循环内反复查询 Redis。
func (tc *ETaskContext) IsCancelled(ctx context.Context) (bool, error) {
	tc.mu.RLock()
	if tc.cancelled {
		tc.mu.RUnlock()
		return true, nil
	}
	tc.mu.RUnlock()

	if tc.rdb == nil {
		return false, nil
	}

	_, err := tc.rdb.Get(ctx, cancelKey(tc.TaskID)).Result()
	if errors.Is(err, redis.Nil) {
		return false, nil
	}
	if err != nil {
		return false, err
	}

	tc.mu.Lock()
	tc.cancelled = true
	tc.mu.Unlock()
	return true, nil
}

func (tc *ETaskContext) wasCancelled() bool {
	tc.mu.RLock()
	defer tc.mu.RUnlock()
	return tc.cancelled
}

func cancelKey(taskID string) string {
	return cancelKeyPrefix + taskID
}
