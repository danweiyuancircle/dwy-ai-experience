package tasks

import (
	"context"
	"fmt"
	"sort"
	"strings"
	"sync"
)

// TaskHandler 是已注册任务处理函数的统一签名；返回值将序列化并写入任务 result 字段。
type TaskHandler func(ctx context.Context, tc *ETaskContext) (any, error)

// ETaskRegistry 维护 task_type 到 TaskHandler 的并发安全注册表，禁止同名覆盖。
type ETaskRegistry struct {
	mu       sync.RWMutex
	handlers map[string]TaskHandler
}

// NewRegistry 创建空的任务注册表。
func NewRegistry() *ETaskRegistry {
	return &ETaskRegistry{
		handlers: make(map[string]TaskHandler),
	}
}

// Register 注册指定 taskType 的处理函数；taskType 为空、超长、handler 为 nil 或重复注册时返回错误。
func (r *ETaskRegistry) Register(taskType string, handler TaskHandler) error {
	name := strings.TrimSpace(taskType)
	if name == "" || len(name) > MaxTaskTypeLen {
		return fmt.Errorf("tasks: invalid task type %q", taskType)
	}
	if handler == nil {
		return fmt.Errorf("tasks: handler for task type %q must not be nil", name)
	}

	r.mu.Lock()
	defer r.mu.Unlock()
	if _, exists := r.handlers[name]; exists {
		return fmt.Errorf("tasks: task type %q is already registered", name)
	}
	r.handlers[name] = handler
	return nil
}

// Get 查找已注册的任务处理函数。
func (r *ETaskRegistry) Get(taskType string) (TaskHandler, bool) {
	r.mu.RLock()
	defer r.mu.RUnlock()
	h, ok := r.handlers[taskType]
	return h, ok
}

// Has 判断任务类型是否已注册。
func (r *ETaskRegistry) Has(taskType string) bool {
	r.mu.RLock()
	defer r.mu.RUnlock()
	_, ok := r.handlers[taskType]
	return ok
}

// Types 返回按字典序排列的全部已注册任务类型列表。
func (r *ETaskRegistry) Types() []string {
	r.mu.RLock()
	defer r.mu.RUnlock()
	out := make([]string, 0, len(r.handlers))
	for k := range r.handlers {
		out = append(out, k)
	}
	sort.Strings(out)
	return out
}
