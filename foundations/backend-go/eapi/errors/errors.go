package errors

import (
	stderrors "errors"
	"fmt"
	"net/http"
)

// 标准业务与协议错误码常量。
const (
	CodeUnknown    = "UNKNOWN_ERROR"
	CodeNotFound   = "NOT_FOUND"
	CodeBusiness   = "BUSINESS_ERROR"
	CodeValidation = "VALIDATION_ERROR"
	CodeAuthFailed = "AUTHENTICATION_FAILED"
	CodePermission = "PERMISSION_DENIED"
	CodeInternal   = "INTERNAL_ERROR"
)

// EFieldError 表示单个请求字段的参数校验错误。
type EFieldError struct {
	Field   string `json:"field"`
	Message string `json:"message"`
}

// EError 表示携带 HTTP 状态码、业务错误码与可选内部根因的统一错误。
// Err 仅用于服务端日志与 errors.Is/As 链式排查，不应直接暴露给客户端。
type EError struct {
	HTTPStatus int
	Code       string
	Message    string
	Details    any
	Err        error
}

// Error 返回用于日志记录的错误文本；包含内部根因时会一并输出。
func (e *EError) Error() string {
	if e.Err != nil {
		return fmt.Sprintf("[%s] %s: %v", e.Code, e.Message, e.Err)
	}
	return fmt.Sprintf("[%s] %s", e.Code, e.Message)
}

// Unwrap 返回内部根因错误，支持标准库 errors.Is 与 errors.As。
func (e *EError) Unwrap() error {
	return e.Err
}

// WithCause 返回附加内部根因的新错误副本，不修改原对象的公开错误字段。
func (e *EError) WithCause(err error) *EError {
	clone := *e
	clone.Err = err
	return &clone
}

// WithDetails 返回附加结构化详情的新错误副本，不修改原对象。
func (e *EError) WithDetails(details any) *EError {
	clone := *e
	clone.Details = details
	return &clone
}

// New 构造指定 HTTP 状态码、错误码与提示信息的 EError。
func New(httpStatus int, code, message string) *EError {
	return &EError{
		HTTPStatus: httpStatus,
		Code:       code,
		Message:    message,
	}
}

// NotFound 构造 404 资源不存在错误；resource 为空时默认提示“资源不存在”。
func NotFound(resource string) *EError {
	msg := "资源不存在"
	if resource != "" {
		msg = fmt.Sprintf("%s不存在", resource)
	}
	return New(http.StatusNotFound, CodeNotFound, msg)
}

// Business 构造 422 业务规则错误；code 为空时使用 CodeBusiness。
func Business(code, message string) *EError {
	if code == "" {
		code = CodeBusiness
	}
	return New(http.StatusUnprocessableEntity, code, message)
}

// Validation 构造 422 请求参数校验错误，并将 nil 字段切片规范化为空切片。
func Validation(fields []EFieldError) *EError {
	if fields == nil {
		fields = []EFieldError{}
	}
	return &EError{
		HTTPStatus: http.StatusUnprocessableEntity,
		Code:       CodeValidation,
		Message:    "请求参数校验失败",
		Details:    map[string]any{"errors": fields},
	}
}

// Unauthorized 构造 401 认证失败错误；message 为空时默认提示“认证失败”。
func Unauthorized(message string) *EError {
	if message == "" {
		message = "认证失败"
	}
	return New(http.StatusUnauthorized, CodeAuthFailed, message)
}

// Forbidden 构造 403 权限不足错误；message 为空时默认提示“权限不足”。
func Forbidden(message string) *EError {
	if message == "" {
		message = "权限不足"
	}
	return New(http.StatusForbidden, CodePermission, message)
}

// Internal 构造 500 内部服务器错误，保留 err 作为内部根因而不暴露给客户端。
func Internal(err error) *EError {
	return &EError{
		HTTPStatus: http.StatusInternalServerError,
		Code:       CodeInternal,
		Message:    "服务器内部错误",
		Err:        err,
	}
}

// As 从错误链中提取 *EError。
func As(err error) (*EError, bool) {
	var target *EError
	if stderrors.As(err, &target) {
		return target, true
	}
	return nil, false
}
