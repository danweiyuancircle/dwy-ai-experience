package server

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"reflect"
	"strconv"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/go-playground/validator/v10"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

const defaultInternalErrorMessage = "服务器内部错误"

// WriteOK 写入 HTTP 200 成功响应信封。
func WriteOK[T any](c *gin.Context, data T, message ...string) {
	c.JSON(http.StatusOK, response.OK(data, message...))
}

// WriteCreated 写入 HTTP 201 创建成功响应信封。
func WriteCreated[T any](c *gin.Context, data T, message ...string) {
	c.JSON(http.StatusCreated, response.OK(data, message...))
}

// WritePage 写入 HTTP 200 分页响应信封。
func WritePage[T any](c *gin.Context, items []T, total int64, page, pageSize int, message ...string) {
	c.JSON(http.StatusOK, response.Page(items, total, page, pageSize, message...))
}

// WriteError 将任意 error 映射为统一 EResponse 错误信封。
// 对 5xx 或未知内部错误记录错误日志，生产环境严格脱敏，开发环境附带底层错误摘要。
func WriteError(c *gin.Context, err error, isDev bool) {
	if err == nil {
		return
	}

	if e, ok := eapierrors.As(err); ok {
		status := e.HTTPStatus
		if status <= 0 {
			status = http.StatusInternalServerError
		}
		code := e.Code
		if code == "" {
			code = eapierrors.CodeInternal
		}
		if status >= http.StatusInternalServerError {
			loggerFromContext(c).Error("http internal error",
				"code", code,
				"error", e.Error(),
				"request_id", RequestID(c),
				"method", c.Request.Method,
				"path", c.Request.URL.Path,
			)
			msg := e.Message
			if msg == "" {
				msg = defaultInternalErrorMessage
			}
			if isDev && e.Err != nil {
				msg = fmt.Sprintf("%s: %s", msg, e.Err.Error())
			}
			c.JSON(status, response.Error(code, msg, nil))
			return
		}
		c.JSON(status, response.Error(code, e.Message, e.Details))
		return
	}

	loggerFromContext(c).Error("http unhandled error",
		"error", err.Error(),
		"request_id", RequestID(c),
		"method", c.Request.Method,
		"path", c.Request.URL.Path,
	)
	msg := defaultInternalErrorMessage
	if isDev {
		msg = fmt.Sprintf("%s: %s", defaultInternalErrorMessage, err.Error())
	}
	c.JSON(http.StatusInternalServerError, response.Error(eapierrors.CodeInternal, msg, nil))
}

// BindJSON 解析并校验 JSON 请求体，失败时返回 422 *eapierrors.EError（不泄露 Go 结构体名称）。
func BindJSON[T any](c *gin.Context) (T, error) {
	var target T
	if err := c.ShouldBindJSON(&target); err != nil {
		return target, adaptBindError(err, reflect.TypeOf(target), "json", "body")
	}
	return target, nil
}

// BindQuery 解析并校验 URL 查询参数，失败时返回 422 *eapierrors.EError（不泄露 Go 结构体名称）。
func BindQuery[T any](c *gin.Context) (T, error) {
	var target T
	if err := c.ShouldBindQuery(&target); err != nil {
		return target, adaptBindError(err, reflect.TypeOf(target), "form", "query")
	}
	return target, nil
}

func adaptBindError(err error, targetType reflect.Type, tagKey, defaultField string) error {
	var maxBytesErr *http.MaxBytesError
	if errors.As(err, &maxBytesErr) {
		return eapierrors.New(http.StatusRequestEntityTooLarge, "REQUEST_TOO_LARGE", "请求体过大")
	}

	var valErrs validator.ValidationErrors
	if errors.As(err, &valErrs) {
		fields := make([]eapierrors.EFieldError, 0, len(valErrs))
		for _, fe := range valErrs {
			fieldName := resolveFieldName(targetType, fe.StructNamespace(), fe.StructField(), tagKey)
			fields = append(fields, eapierrors.EFieldError{
				Field:   fieldName,
				Message: formatFieldErrorMessage(fe),
			})
		}
		return eapierrors.Validation(fields)
	}

	if errors.Is(err, io.EOF) || errors.Is(err, io.ErrUnexpectedEOF) {
		return eapierrors.Validation([]eapierrors.EFieldError{
			{Field: defaultField, Message: "请求体不能为空或不完整"},
		})
	}

	var syntaxErr *json.SyntaxError
	if errors.As(err, &syntaxErr) {
		return eapierrors.Validation([]eapierrors.EFieldError{
			{Field: defaultField, Message: "JSON 语法格式不正确"},
		})
	}

	var typeErr *json.UnmarshalTypeError
	if errors.As(err, &typeErr) {
		field := typeErr.Field
		if field == "" {
			field = defaultField
		}
		return eapierrors.Validation([]eapierrors.EFieldError{
			{Field: field, Message: "字段数据类型不正确"},
		})
	}

	var numErr *strconv.NumError
	if errors.As(err, &numErr) {
		return eapierrors.Validation([]eapierrors.EFieldError{
			{Field: defaultField, Message: "数值格式不正确"},
		})
	}

	return eapierrors.Validation([]eapierrors.EFieldError{
		{Field: defaultField, Message: "请求参数格式不正确"},
	})
}

func resolveFieldName(t reflect.Type, structNamespace, structField, tagKey string) string {
	for t != nil && t.Kind() == reflect.Ptr {
		t = t.Elem()
	}
	if t == nil || t.Kind() != reflect.Struct {
		return strings.ToLower(structField)
	}

	// StructNamespace 形如 "RootStruct.Profile.Email" 或 "RootStruct.Items[0].Name"。
	// 跳过首段根类型名后逐层解析 tag，保留嵌套点分路径且不暴露 Go 类型名。
	if _, rest, ok := strings.Cut(structNamespace, "."); ok && rest != "" {
		segments := strings.Split(rest, ".")
		curr := t
		out := make([]string, 0, len(segments))
		for _, seg := range segments {
			namePart, idxSuffix, hasIdx := strings.Cut(seg, "[")
			if curr == nil {
				out = append(out, strings.ToLower(seg))
				continue
			}
			sf, found := curr.FieldByName(namePart)
			if !found {
				out = append(out, strings.ToLower(seg))
				curr = nil
				continue
			}
			ft := sf.Type
			for ft.Kind() == reflect.Ptr || ft.Kind() == reflect.Slice || ft.Kind() == reflect.Array {
				ft = ft.Elem()
			}
			// 匿名内嵌结构体无显式 tag 时在 JSON/Form 中是扁平提升的，跳过该段避免暴露 Go 类型名。
			if sf.Anonymous && sf.Tag.Get(tagKey) == "" && ft.Kind() == reflect.Struct {
				curr = ft
				continue
			}

			label := extractTagName(sf, tagKey)
			if hasIdx {
				label += "[" + idxSuffix
			}
			out = append(out, label)

			if ft.Kind() == reflect.Struct {
				curr = ft
			} else {
				curr = nil
			}
		}
		if len(out) > 0 {
			return strings.Join(out, ".")
		}
	}

	if sf, ok := t.FieldByName(structField); ok {
		return extractTagName(sf, tagKey)
	}
	return strings.ToLower(structField)
}

func extractTagName(sf reflect.StructField, tagKey string) string {
	if tag := sf.Tag.Get(tagKey); tag != "" && tag != "-" {
		name, _, _ := strings.Cut(tag, ",")
		if name != "" {
			return name
		}
	}
	return strings.ToLower(sf.Name)
}

func formatFieldErrorMessage(fe validator.FieldError) string {
	switch fe.Tag() {
	case "required":
		return "为必填项"
	case "email":
		return "邮箱格式不正确"
	case "min":
		return fmt.Sprintf("不能小于 %s", fe.Param())
	case "max":
		return fmt.Sprintf("不能大于 %s", fe.Param())
	case "gte":
		return fmt.Sprintf("必须大于或等于 %s", fe.Param())
	case "gt":
		return fmt.Sprintf("必须大于 %s", fe.Param())
	case "lte":
		return fmt.Sprintf("必须小于或等于 %s", fe.Param())
	case "lt":
		return fmt.Sprintf("必须小于 %s", fe.Param())
	case "len":
		return fmt.Sprintf("长度必须为 %s", fe.Param())
	case "oneof":
		return fmt.Sprintf("必须为以下值之一: %s", fe.Param())
	case "url":
		return "URL 格式不正确"
	case "uuid":
		return "UUID 格式不正确"
	default:
		if fe.Param() != "" {
			return fmt.Sprintf("不满足校验规则 %s=%s", fe.Tag(), fe.Param())
		}
		return fmt.Sprintf("不满足校验规则 %s", fe.Tag())
	}
}
