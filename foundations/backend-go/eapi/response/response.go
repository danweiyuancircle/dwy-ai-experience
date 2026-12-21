package response

import (
	"math"
	"time"
)

// 统一响应信封与分页默认常量。
const (
	CodeSuccess        = "SUCCESS"
	DefaultMessage     = "success"
	DefaultPageSize    = 20
	DefaultMaxPageSize = 100
)

// EPageData 表示统一分页数据结构，字段与前端 unwrapPlugin 及 dwyeapi 对齐。
type EPageData[T any] struct {
	Items    []T   `json:"items"`
	Total    int64 `json:"total"`
	Page     int   `json:"page"`
	PageSize int   `json:"page_size"`
}

// EResponse 表示统一 API 响应信封。
type EResponse[T any] struct {
	Code      string `json:"code"`
	Message   string `json:"message"`
	Data      T      `json:"data"`
	Timestamp int64  `json:"timestamp"`
}

// EPagination 表示规范化后的分页查询参数。
type EPagination struct {
	Page     int `form:"page" json:"page"`
	PageSize int `form:"page_size" json:"page_size"`
}

// OK 构造成功响应信封；未传 message 或为空时默认使用 DefaultMessage。
func OK[T any](data T, message ...string) EResponse[T] {
	return EResponse[T]{
		Code:      CodeSuccess,
		Message:   resolveMessage(message...),
		Data:      data,
		Timestamp: time.Now().Unix(),
	}
}

// Page 构造分页成功响应信封；items 为 nil 时规范化为空切片，避免序列化为 null。
func Page[T any](items []T, total int64, page, pageSize int, message ...string) EResponse[EPageData[T]] {
	if items == nil {
		items = []T{}
	}
	return OK(EPageData[T]{
		Items:    items,
		Total:    total,
		Page:     page,
		PageSize: pageSize,
	}, message...)
}

// Error 构造错误响应信封，data 可承载校验详情等附加信息。
func Error(code, message string, data any) EResponse[any] {
	return EResponse[any]{
		Code:      code,
		Message:   message,
		Data:      data,
		Timestamp: time.Now().Unix(),
	}
}

// NewPagination 规范化分页参数：page<1 归为 1，maxPageSize<=0 取默认值，
// pageSize<1 取默认值且不超过 maxPageSize。
func NewPagination(page, pageSize, maxPageSize int) EPagination {
	if page < 1 {
		page = 1
	}
	if maxPageSize <= 0 {
		maxPageSize = DefaultMaxPageSize
	}
	if pageSize < 1 {
		pageSize = DefaultPageSize
	}
	if pageSize > maxPageSize {
		pageSize = maxPageSize
	}
	return EPagination{
		Page:     page,
		PageSize: pageSize,
	}
}

// Offset 返回数据库查询偏移量，对非法分页值返回 0，防止超大页码乘法溢出为负数。
func (p EPagination) Offset() int {
	if p.Page <= 1 || p.PageSize <= 0 {
		return 0
	}
	if p.Page-1 > math.MaxInt/p.PageSize {
		return math.MaxInt
	}
	return (p.Page - 1) * p.PageSize
}

// Limit 返回单页条数限制，对非正值防御性返回 0。
func (p EPagination) Limit() int {
	if p.PageSize < 0 {
		return 0
	}
	return p.PageSize
}

func resolveMessage(message ...string) string {
	if len(message) > 0 && message[0] != "" {
		return message[0]
	}
	return DefaultMessage
}
