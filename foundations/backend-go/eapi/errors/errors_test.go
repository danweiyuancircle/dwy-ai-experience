package errors_test

import (
	"encoding/json"
	stderrors "errors"
	"fmt"
	"net/http"
	"strings"
	"testing"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

func TestErrorConstants(t *testing.T) {
	tests := []struct {
		name string
		got  string
		want string
	}{
		{"CodeUnknown", eapierrors.CodeUnknown, "UNKNOWN_ERROR"},
		{"CodeNotFound", eapierrors.CodeNotFound, "NOT_FOUND"},
		{"CodeBusiness", eapierrors.CodeBusiness, "BUSINESS_ERROR"},
		{"CodeValidation", eapierrors.CodeValidation, "VALIDATION_ERROR"},
		{"CodeAuthFailed", eapierrors.CodeAuthFailed, "AUTHENTICATION_FAILED"},
		{"CodePermission", eapierrors.CodePermission, "PERMISSION_DENIED"},
		{"CodeInternal", eapierrors.CodeInternal, "INTERNAL_ERROR"},
	}

	for _, tt := range tests {
		if tt.got != tt.want {
			t.Errorf("%s = %q, want %q", tt.name, tt.got, tt.want)
		}
	}
}

func TestNewAndErrorFormatting(t *testing.T) {
	err := eapierrors.New(http.StatusConflict, "DUPLICATE_EMAIL", "邮箱已被占用")
	if err.HTTPStatus != http.StatusConflict {
		t.Fatalf("HTTPStatus = %d, want %d", err.HTTPStatus, http.StatusConflict)
	}
	if err.Code != "DUPLICATE_EMAIL" {
		t.Fatalf("Code = %q, want %q", err.Code, "DUPLICATE_EMAIL")
	}
	if err.Message != "邮箱已被占用" {
		t.Fatalf("Message = %q, want %q", err.Message, "邮箱已被占用")
	}
	if got := err.Error(); got != "[DUPLICATE_EMAIL] 邮箱已被占用" {
		t.Fatalf("Error() = %q, want %q", got, "[DUPLICATE_EMAIL] 邮箱已被占用")
	}

	cause := stderrors.New("unique constraint violated")
	wrapped := err.WithCause(cause)
	if wrapped == err {
		t.Fatalf("WithCause should return a new copy without mutating original")
	}
	if err.Err != nil {
		t.Fatalf("original Err mutated: %v", err.Err)
	}
	if !strings.Contains(wrapped.Error(), "[DUPLICATE_EMAIL] 邮箱已被占用") || !strings.Contains(wrapped.Error(), cause.Error()) {
		t.Fatalf("wrapped Error() = %q, want code, message and cause", wrapped.Error())
	}
}

func TestWithDetails(t *testing.T) {
	base := eapierrors.Business("QUOTA_EXCEEDED", "超出配额")
	details := map[string]any{"limit": 100}
	withDetails := base.WithDetails(details)

	if withDetails == base {
		t.Fatalf("WithDetails should return a new copy")
	}
	if base.Details != nil {
		t.Fatalf("original Details mutated: %v", base.Details)
	}
	got, ok := withDetails.Details.(map[string]any)
	if !ok || got["limit"] != 100 {
		t.Fatalf("Details = %#v, want map with limit=100", withDetails.Details)
	}
}

func TestConstructors(t *testing.T) {
	t.Run("NotFound with resource", func(t *testing.T) {
		err := eapierrors.NotFound("订单")
		if err.HTTPStatus != http.StatusNotFound || err.Code != eapierrors.CodeNotFound || err.Message != "订单不存在" {
			t.Fatalf("unexpected NotFound: %+v", err)
		}
	})

	t.Run("NotFound with empty resource", func(t *testing.T) {
		err := eapierrors.NotFound("")
		if err.HTTPStatus != http.StatusNotFound || err.Code != eapierrors.CodeNotFound || err.Message != "资源不存在" {
			t.Fatalf("unexpected NotFound empty: %+v", err)
		}
	})

	t.Run("Business with custom code", func(t *testing.T) {
		err := eapierrors.Business("INSUFFICIENT_BALANCE", "余额不足")
		if err.HTTPStatus != http.StatusUnprocessableEntity || err.Code != "INSUFFICIENT_BALANCE" || err.Message != "余额不足" {
			t.Fatalf("unexpected Business: %+v", err)
		}
	})

	t.Run("Business with empty code", func(t *testing.T) {
		err := eapierrors.Business("", "业务处理失败")
		if err.HTTPStatus != http.StatusUnprocessableEntity || err.Code != eapierrors.CodeBusiness || err.Message != "业务处理失败" {
			t.Fatalf("unexpected Business default code: %+v", err)
		}
	})

	t.Run("Unauthorized default and custom", func(t *testing.T) {
		def := eapierrors.Unauthorized("")
		if def.HTTPStatus != http.StatusUnauthorized || def.Code != eapierrors.CodeAuthFailed || def.Message != "认证失败" {
			t.Fatalf("unexpected Unauthorized default: %+v", def)
		}
		custom := eapierrors.Unauthorized("令牌已过期")
		if custom.HTTPStatus != http.StatusUnauthorized || custom.Code != eapierrors.CodeAuthFailed || custom.Message != "令牌已过期" {
			t.Fatalf("unexpected Unauthorized custom: %+v", custom)
		}
	})

	t.Run("Forbidden default and custom", func(t *testing.T) {
		def := eapierrors.Forbidden("")
		if def.HTTPStatus != http.StatusForbidden || def.Code != eapierrors.CodePermission || def.Message != "权限不足" {
			t.Fatalf("unexpected Forbidden default: %+v", def)
		}
		custom := eapierrors.Forbidden("仅管理员可操作")
		if custom.HTTPStatus != http.StatusForbidden || custom.Code != eapierrors.CodePermission || custom.Message != "仅管理员可操作" {
			t.Fatalf("unexpected Forbidden custom: %+v", custom)
		}
	})

	t.Run("Internal", func(t *testing.T) {
		cause := stderrors.New("db connection refused")
		err := eapierrors.Internal(cause)
		if err.HTTPStatus != http.StatusInternalServerError || err.Code != eapierrors.CodeInternal || err.Message != "服务器内部错误" {
			t.Fatalf("unexpected Internal: %+v", err)
		}
		if !stderrors.Is(err, cause) {
			t.Fatalf("Internal error should unwrap to cause")
		}
	})
}

func TestValidationAndJSONSerialization(t *testing.T) {
	t.Run("with field errors", func(t *testing.T) {
		err := eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "email", Message: "格式不正确"},
			{Field: "age", Message: "必须大于0"},
		})
		if err.HTTPStatus != http.StatusUnprocessableEntity {
			t.Fatalf("HTTPStatus = %d, want 422", err.HTTPStatus)
		}
		if err.Code != eapierrors.CodeValidation {
			t.Fatalf("Code = %q, want %q", err.Code, eapierrors.CodeValidation)
		}
		if err.Message != "请求参数校验失败" {
			t.Fatalf("Message = %q, want 请求参数校验失败", err.Message)
		}

		raw, marshalErr := json.Marshal(err.Details)
		if marshalErr != nil {
			t.Fatalf("json.Marshal(Details) failed: %v", marshalErr)
		}
		want := `{"errors":[{"field":"email","message":"格式不正确"},{"field":"age","message":"必须大于0"}]}`
		if string(raw) != want {
			t.Fatalf("JSON = %s, want %s", string(raw), want)
		}
	})

	t.Run("nil fields normalized to empty JSON array", func(t *testing.T) {
		err := eapierrors.Validation(nil)
		raw, marshalErr := json.Marshal(err.Details)
		if marshalErr != nil {
			t.Fatalf("json.Marshal(Details) failed: %v", marshalErr)
		}
		want := `{"errors":[]}`
		if string(raw) != want {
			t.Fatalf("JSON = %s, want %s", string(raw), want)
		}
	})
}

func TestUnwrapErrorsIsAndAs(t *testing.T) {
	sentinel := stderrors.New("record not found")
	inner := eapierrors.NotFound("用户").WithCause(sentinel)
	outer := fmt.Errorf("query user failed: %w", inner)

	if !stderrors.Is(outer, sentinel) {
		t.Fatalf("errors.Is(outer, sentinel) = false, want true")
	}

	var stdTarget *eapierrors.EError
	if !stderrors.As(outer, &stdTarget) {
		t.Fatalf("std errors.As(outer) = false, want true")
	}
	if stdTarget != inner {
		t.Fatalf("stdTarget = %p, want %p", stdTarget, inner)
	}

	got, ok := eapierrors.As(outer)
	if !ok || got != inner {
		t.Fatalf("eapierrors.As(outer) = (%v, %v), want (%v, true)", got, ok, inner)
	}

	if gotNil, okNil := eapierrors.As(stderrors.New("plain error")); okNil || gotNil != nil {
		t.Fatalf("eapierrors.As(plain) = (%v, %v), want (nil, false)", gotNil, okNil)
	}

	if gotNil, okNil := eapierrors.As(nil); okNil || gotNil != nil {
		t.Fatalf("eapierrors.As(nil) = (%v, %v), want (nil, false)", gotNil, okNil)
	}
}
