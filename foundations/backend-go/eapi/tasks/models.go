package tasks

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"time"

	"gorm.io/gorm"
)

// ETaskStatus 表示任务生命周期状态。
type ETaskStatus string

const (
	StatusPending  ETaskStatus = "pending"
	StatusRunning  ETaskStatus = "running"
	StatusSuccess  ETaskStatus = "success"
	StatusFailed   ETaskStatus = "failed"
	StatusCanceled ETaskStatus = "canceled"
)

// 任务模块业务错误码与输入边界常量。
const (
	CodeInvalidTaskType     = "INVALID_TASK_TYPE"
	CodeTaskAlreadyFinished = "TASK_ALREADY_FINISHED"
	CodeTaskNotRetryable    = "TASK_NOT_RETRYABLE"

	MaxTaskTypeLen = 50
	MaxParamsKeys  = 50
)

// IsValid 判断是否为已定义的任务状态。
func (s ETaskStatus) IsValid() bool {
	switch s {
	case StatusPending, StatusRunning, StatusSuccess, StatusFailed, StatusCanceled:
		return true
	default:
		return false
	}
}

// IsTerminal 判断任务是否处于终态（success / failed / canceled）。
func (s ETaskStatus) IsTerminal() bool {
	return s == StatusSuccess || s == StatusFailed || s == StatusCanceled
}

// IsRetryable 判断任务是否允许重试（仅 failed / canceled）。
func (s ETaskStatus) IsRetryable() bool {
	return s == StatusFailed || s == StatusCanceled
}

// ETask 是持久化的任务记录 ORM 模型，复用业务数据库表 tasks。
type ETask struct {
	ID         string      `gorm:"type:varchar(64);primaryKey" json:"id"`
	TaskType   string      `gorm:"type:varchar(50);index;not null" json:"task_type"`
	Status     ETaskStatus `gorm:"type:varchar(20);not null;default:pending;index" json:"status"`
	ParamsJSON string      `gorm:"column:params;type:text;not null" json:"-"`
	ResultJSON string      `gorm:"column:result;type:text" json:"-"`
	Progress   int         `gorm:"not null;default:0" json:"progress"`
	Logs       string      `gorm:"type:text;not null;default:''" json:"logs"`
	CreatedAt  time.Time   `gorm:"not null" json:"created_at"`
	UpdatedAt  time.Time   `gorm:"not null" json:"updated_at"`
}

// TableName 指定 GORM 映射的数据表名为 tasks。
func (ETask) TableName() string {
	return "tasks"
}

// ETaskView 是对外序列化展示的任务响应视图，将 JSON 字符串解码为结构化 map。
type ETaskView struct {
	ID        string         `json:"id"`
	TaskType  string         `json:"task_type"`
	Status    ETaskStatus    `json:"status"`
	Params    map[string]any `json:"params"`
	Result    map[string]any `json:"result"`
	Progress  int            `json:"progress"`
	Logs      string         `json:"logs"`
	CreatedAt time.Time      `json:"created_at"`
	UpdatedAt time.Time      `json:"updated_at"`
}

// ToView 将 ORM 模型转换为对外 JSON 视图；Params 始终非 nil，Result 未写入时保持 nil。
func (t *ETask) ToView() ETaskView {
	params := map[string]any{}
	if t.ParamsJSON != "" {
		_ = json.Unmarshal([]byte(t.ParamsJSON), &params)
	}
	var result map[string]any
	if t.ResultJSON != "" {
		_ = json.Unmarshal([]byte(t.ResultJSON), &result)
	}
	return ETaskView{
		ID:        t.ID,
		TaskType:  t.TaskType,
		Status:    t.Status,
		Params:    params,
		Result:    result,
		Progress:  t.Progress,
		Logs:      t.Logs,
		CreatedAt: t.CreatedAt,
		UpdatedAt: t.UpdatedAt,
	}
}

// AutoMigrate 迁移 tasks 数据表结构。
func AutoMigrate(db *gorm.DB) error {
	return db.AutoMigrate(&ETask{})
}

func generateTaskID() string {
	var buf [16]byte
	if _, err := rand.Read(buf[:]); err != nil {
		panic("tasks: crypto/rand read failed: " + err.Error())
	}
	return "task_" + hex.EncodeToString(buf[:])
}
