package server_test

import (
	"bytes"
	"context"
	"encoding/json"
	stderrors "errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

const testJWTSecret = "0123456789abcdef0123456789abcdef"

type envelope struct {
	Code      string          `json:"code"`
	Message   string          `json:"message"`
	Data      json.RawMessage `json:"data"`
	Timestamp int64           `json:"timestamp"`
}

// syncBuffer 为并发请求日志测试提供并发安全的缓冲区，避免 -race 报警。
type syncBuffer struct {
	mu  sync.Mutex
	buf bytes.Buffer
}

func (b *syncBuffer) Write(p []byte) (int, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.Write(p)
}

func (b *syncBuffer) String() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.String()
}

func newTestLogger() (*slog.Logger, *syncBuffer) {
	buf := &syncBuffer{}
	return slog.New(slog.NewJSONHandler(buf, &slog.HandlerOptions{Level: slog.LevelDebug})), buf
}

func decodeEnvelope(t *testing.T, body []byte) envelope {
	t.Helper()
	var env envelope
	if err := json.Unmarshal(body, &env); err != nil {
		t.Fatalf("failed to decode envelope %q: %v", string(body), err)
	}
	if env.Timestamp <= 0 {
		t.Fatalf("expected positive timestamp, got %d", env.Timestamp)
	}
	return env
}

func TestHealthEndpoint(t *testing.T) {
	t.Run("default /healthz returns 200 envelope", func(t *testing.T) {
		log, _ := newTestLogger()
		srv := server.New(server.EServerOptions{
			Environment: "prod",
			Logger:      log,
		})

		req := httptest.NewRequest(http.MethodGet, "/healthz", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != response.CodeSuccess {
			t.Fatalf("code = %q, want %q", env.Code, response.CodeSuccess)
		}
		var data map[string]string
		if err := json.Unmarshal(env.Data, &data); err != nil {
			t.Fatalf("unmarshal data: %v", err)
		}
		if data["status"] != "ok" {
			t.Fatalf("status data = %#v, want status=ok", data)
		}
	})

	t.Run("custom HealthPath", func(t *testing.T) {
		log, _ := newTestLogger()
		srv := server.New(server.EServerOptions{
			Environment: "prod",
			Logger:      log,
			HealthPath:  "/livez",
		})

		req := httptest.NewRequest(http.MethodGet, "/livez", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200", rec.Code)
		}
	})

	t.Run("HealthPath '-' disables health route", func(t *testing.T) {
		log, _ := newTestLogger()
		srv := server.New(server.EServerOptions{
			Environment: "prod",
			Logger:      log,
			HealthPath:  "-",
		})

		req := httptest.NewRequest(http.MethodGet, "/healthz", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusNotFound {
			t.Fatalf("status = %d, want 404 when health route disabled", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeNotFound {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeNotFound)
		}
	})
}

func TestRequestIDMiddleware(t *testing.T) {
	log, _ := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
	})
	srv.Engine().GET("/rid", func(c *gin.Context) {
		server.WriteOK(c, map[string]string{"request_id": server.RequestID(c)})
	})

	t.Run("generates UUID when header missing", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/rid", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		headerID := rec.Header().Get(server.HeaderRequestID)
		if headerID == "" {
			t.Fatalf("expected non-empty %s response header", server.HeaderRequestID)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		var data map[string]string
		if err := json.Unmarshal(env.Data, &data); err != nil {
			t.Fatalf("unmarshal data: %v", err)
		}
		if data["request_id"] != headerID {
			t.Fatalf("context request_id = %q, header = %q", data["request_id"], headerID)
		}
	})

	t.Run("propagates valid incoming request id", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/rid", nil)
		req.Header.Set(server.HeaderRequestID, "client-trace-001_abc.xyz")
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if got := rec.Header().Get(server.HeaderRequestID); got != "client-trace-001_abc.xyz" {
			t.Fatalf("header = %q, want %q", got, "client-trace-001_abc.xyz")
		}
	})

	t.Run("regenerates when header invalid", func(t *testing.T) {
		invalidIDs := []string{
			strings.Repeat("a", 129),
			"bad\nid",
			"bad\rid",
			"中文id",
			"   ",
		}
		for _, bad := range invalidIDs {
			req := httptest.NewRequest(http.MethodGet, "/rid", nil)
			req.Header.Set(server.HeaderRequestID, bad)
			rec := httptest.NewRecorder()
			srv.Engine().ServeHTTP(rec, req)

			got := rec.Header().Get(server.HeaderRequestID)
			if got == "" || got == bad {
				t.Fatalf("invalid header %q was not replaced, got %q", bad, got)
			}
		}
	})
}

func TestWriteHelpers(t *testing.T) {
	log, _ := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
	})
	srv.Engine().POST("/items", func(c *gin.Context) {
		server.WriteCreated(c, map[string]int{"id": 42}, "创建成功")
	})
	srv.Engine().GET("/items", func(c *gin.Context) {
		var nilSlice []string
		server.WritePage(c, nilSlice, 0, 1, 20)
	})

	t.Run("WriteCreated returns 201 envelope", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/items", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusCreated {
			t.Fatalf("status = %d, want 201", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != response.CodeSuccess || env.Message != "创建成功" {
			t.Fatalf("unexpected envelope: %+v", env)
		}
	})

	t.Run("WritePage returns 200 with empty array", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/items", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if !strings.Contains(string(env.Data), `"items":[]`) {
			t.Fatalf("expected normalized empty items array, got %s", string(env.Data))
		}
	})
}

func TestHandleErrorsDevVsProd(t *testing.T) {
	cases := []struct {
		name           string
		env            string
		err            error
		wantStatus     int
		wantCode       string
		wantMsgContain string
		wantMsgExclude string
	}{
		{
			name:           "not found 404",
			env:            "prod",
			err:            eapierrors.NotFound("订单"),
			wantStatus:     http.StatusNotFound,
			wantCode:       eapierrors.CodeNotFound,
			wantMsgContain: "订单不存在",
		},
		{
			name:           "business 422",
			env:            "prod",
			err:            eapierrors.Business("INSUFFICIENT_FUNDS", "余额不足"),
			wantStatus:     http.StatusUnprocessableEntity,
			wantCode:       "INSUFFICIENT_FUNDS",
			wantMsgContain: "余额不足",
		},
		{
			name:           "unauthorized 401",
			env:            "prod",
			err:            eapierrors.Unauthorized("请先登录"),
			wantStatus:     http.StatusUnauthorized,
			wantCode:       eapierrors.CodeAuthFailed,
			wantMsgContain: "请先登录",
		},
		{
			name:           "forbidden 403",
			env:            "prod",
			err:            eapierrors.Forbidden("无权操作"),
			wantStatus:     http.StatusForbidden,
			wantCode:       eapierrors.CodePermission,
			wantMsgContain: "无权操作",
		},
		{
			name:           "internal EError masked in prod",
			env:            "prod",
			err:            eapierrors.Internal(stderrors.New("postgres password leaked")),
			wantStatus:     http.StatusInternalServerError,
			wantCode:       eapierrors.CodeInternal,
			wantMsgContain: "服务器内部错误",
			wantMsgExclude: "postgres password leaked",
		},
		{
			name:           "internal EError exposes cause in dev",
			env:            "dev",
			err:            eapierrors.Internal(stderrors.New("db connection refused")),
			wantStatus:     http.StatusInternalServerError,
			wantCode:       eapierrors.CodeInternal,
			wantMsgContain: "db connection refused",
		},
		{
			name:           "plain error masked in prod",
			env:            "prod",
			err:            stderrors.New("secret stack detail"),
			wantStatus:     http.StatusInternalServerError,
			wantCode:       eapierrors.CodeInternal,
			wantMsgContain: "服务器内部错误",
			wantMsgExclude: "secret stack detail",
		},
		{
			name:           "plain error exposes message in dev",
			env:            "dev",
			err:            stderrors.New("plain failure reason"),
			wantStatus:     http.StatusInternalServerError,
			wantCode:       eapierrors.CodeInternal,
			wantMsgContain: "plain failure reason",
		},
		{
			name:           "wrapped EError extracted via As",
			env:            "prod",
			err:            fmt.Errorf("service wrap: %w", eapierrors.NotFound("用户")),
			wantStatus:     http.StatusNotFound,
			wantCode:       eapierrors.CodeNotFound,
			wantMsgContain: "用户不存在",
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			log, logBuf := newTestLogger()
			srv := server.New(server.EServerOptions{
				Environment: tc.env,
				Logger:      log,
			})
			srv.Engine().GET("/err", srv.Handle(func(c *gin.Context) error {
				return tc.err
			}))

			req := httptest.NewRequest(http.MethodGet, "/err", nil)
			rec := httptest.NewRecorder()
			srv.Engine().ServeHTTP(rec, req)

			if rec.Code != tc.wantStatus {
				t.Fatalf("status = %d, want %d (body: %s)", rec.Code, tc.wantStatus, rec.Body.String())
			}
			env := decodeEnvelope(t, rec.Body.Bytes())
			if env.Code != tc.wantCode {
				t.Fatalf("code = %q, want %q", env.Code, tc.wantCode)
			}
			if !strings.Contains(env.Message, tc.wantMsgContain) {
				t.Fatalf("message = %q, want substring %q", env.Message, tc.wantMsgContain)
			}
			if tc.wantMsgExclude != "" && strings.Contains(env.Message, tc.wantMsgExclude) {
				t.Fatalf("message = %q, should not contain %q", env.Message, tc.wantMsgExclude)
			}
			if tc.wantStatus >= 500 && !strings.Contains(logBuf.String(), `"level":"ERROR"`) {
				t.Fatalf("expected ERROR log for 5xx, got: %s", logBuf.String())
			}
		})
	}
}

func TestHandleDoesNotOverwriteWrittenResponse(t *testing.T) {
	log, logBuf := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
	})
	srv.Engine().GET("/written", srv.Handle(func(c *gin.Context) error {
		server.WriteOK(c, "already-sent")
		return eapierrors.Internal(stderrors.New("late error"))
	}))

	req := httptest.NewRequest(http.MethodGet, "/written", nil)
	rec := httptest.NewRecorder()
	srv.Engine().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", rec.Code)
	}
	env := decodeEnvelope(t, rec.Body.Bytes())
	if env.Code != response.CodeSuccess {
		t.Fatalf("code = %q, want %q", env.Code, response.CodeSuccess)
	}
	if !strings.Contains(logBuf.String(), "late error") {
		t.Fatalf("expected late error to be logged, got: %s", logBuf.String())
	}
}

func TestRecoveryMiddleware(t *testing.T) {
	t.Run("prod masks panic and logs stack", func(t *testing.T) {
		log, logBuf := newTestLogger()
		srv := server.New(server.EServerOptions{
			Environment: "prod",
			Logger:      log,
		})
		srv.Engine().GET("/boom", func(c *gin.Context) {
			panic("unexpected nil pointer secret")
		})

		req := httptest.NewRequest(http.MethodGet, "/boom", nil)
		req.Header.Set(server.HeaderRequestID, "req-panic-prod")
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusInternalServerError {
			t.Fatalf("status = %d, want 500", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeInternal {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeInternal)
		}
		if env.Message != "服务器内部错误" {
			t.Fatalf("message = %q, want 服务器内部错误", env.Message)
		}
		if strings.Contains(rec.Body.String(), "unexpected nil pointer secret") {
			t.Fatalf("prod response leaked panic detail: %s", rec.Body.String())
		}
		logs := logBuf.String()
		for _, want := range []string{`"level":"ERROR"`, "req-panic-prod", "/boom", "unexpected nil pointer secret", "stack", "http request"} {
			if !strings.Contains(logs, want) {
				t.Fatalf("expected panic log to contain %q, got: %s", want, logs)
			}
		}
	})

	t.Run("re-panics http.ErrAbortHandler without logging ERROR", func(t *testing.T) {
		log, logBuf := newTestLogger()
		srv := server.New(server.EServerOptions{
			Environment: "prod",
			Logger:      log,
		})
		srv.Engine().GET("/abort", func(c *gin.Context) {
			panic(http.ErrAbortHandler)
		})

		defer func() {
			rec := recover()
			if rec != http.ErrAbortHandler {
				t.Fatalf("expected http.ErrAbortHandler panic, got %v", rec)
			}
			if strings.Contains(logBuf.String(), "panic recovered") {
				t.Fatalf("should not log panic recovered for http.ErrAbortHandler: %s", logBuf.String())
			}
		}()
		srv.Engine().ServeHTTP(httptest.NewRecorder(), httptest.NewRequest(http.MethodGet, "/abort", nil))
	})

	t.Run("dev includes panic summary", func(t *testing.T) {
		log, _ := newTestLogger()
		srv := server.New(server.EServerOptions{
			Environment: "dev",
			Logger:      log,
		})
		srv.Engine().GET("/boom", func(c *gin.Context) {
			panic("boom-dev-detail")
		})

		req := httptest.NewRequest(http.MethodGet, "/boom", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusInternalServerError {
			t.Fatalf("status = %d, want 500", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if !strings.Contains(env.Message, "boom-dev-detail") {
			t.Fatalf("dev panic message = %q, want substring boom-dev-detail", env.Message)
		}
	})
}

func TestNoRouteAndNoMethod(t *testing.T) {
	log, logBuf := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
	})
	srv.Engine().POST("/only-post", func(c *gin.Context) {
		server.WriteOK(c, "ok")
	})

	t.Run("NoRoute returns 404 envelope", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/does-not-exist", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusNotFound {
			t.Fatalf("status = %d, want 404", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeNotFound || env.Message != "接口不存在" {
			t.Fatalf("unexpected 404 envelope: %+v", env)
		}
	})

	t.Run("NoMethod returns 405 envelope", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/only-post", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusMethodNotAllowed {
			t.Fatalf("status = %d, want 405", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != "HTTP_405" || env.Message != "请求方法不支持" {
			t.Fatalf("unexpected 405 envelope: %+v", env)
		}
	})

	if !strings.Contains(logBuf.String(), `"level":"WARN"`) {
		t.Fatalf("expected WARN log for 4xx requests, got: %s", logBuf.String())
	}
}

func TestBindJSONAndBindQuery(t *testing.T) {
	type createReq struct {
		Email string `json:"email" binding:"required,email"`
		Age   int    `json:"age" binding:"gte=18"`
	}
	type listQuery struct {
		Page     int    `form:"page" binding:"required,gte=1"`
		Keyword  string `form:"keyword"`
		Category string `form:"category" binding:"omitempty,oneof=tech news"`
	}

	log, _ := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
	})
	srv.Engine().POST("/users", srv.Handle(func(c *gin.Context) error {
		req, err := server.BindJSON[createReq](c)
		if err != nil {
			return err
		}
		server.WriteCreated(c, req)
		return nil
	}))
	srv.Engine().GET("/users", srv.Handle(func(c *gin.Context) error {
		q, err := server.BindQuery[listQuery](c)
		if err != nil {
			return err
		}
		server.WriteOK(c, q)
		return nil
	}))

	t.Run("BindJSON valid", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/users", strings.NewReader(`{"email":"a@example.com","age":20}`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusCreated {
			t.Fatalf("status = %d, want 201 (body: %s)", rec.Code, rec.Body.String())
		}
	})

	t.Run("BindJSON validation failure returns 422 with data.errors", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/users", strings.NewReader(`{"email":"not-an-email","age":10}`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422 (body: %s)", rec.Code, rec.Body.String())
		}
		if strings.Contains(rec.Body.String(), "createReq") {
			t.Fatalf("response leaked internal Go struct name: %s", rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeValidation {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeValidation)
		}
		var detail struct {
			Errors []eapierrors.EFieldError `json:"errors"`
		}
		if err := json.Unmarshal(env.Data, &detail); err != nil {
			t.Fatalf("unmarshal validation data: %v", err)
		}
		if len(detail.Errors) != 2 {
			t.Fatalf("expected 2 field errors, got %+v", detail.Errors)
		}
		fields := map[string]bool{}
		for _, fe := range detail.Errors {
			fields[fe.Field] = true
			if fe.Message == "" {
				t.Fatalf("expected non-empty message for field %q", fe.Field)
			}
		}
		if !fields["email"] || !fields["age"] {
			t.Fatalf("expected json field names email and age, got %+v", detail.Errors)
		}
	})

	t.Run("BindJSON malformed JSON syntax returns 422 without leaking Go types", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/users", strings.NewReader(`{"email":`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422", rec.Code)
		}
		if strings.Contains(rec.Body.String(), "createReq") {
			t.Fatalf("response leaked struct name: %s", rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeValidation {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeValidation)
		}
	})

	t.Run("BindJSON empty body returns 422", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/users", nil)
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422", rec.Code)
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeValidation {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeValidation)
		}
	})

	t.Run("BindJSON wrong JSON type returns 422 without leaking Go struct", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/users", strings.NewReader(`{"email":"a@example.com","age":"twenty"}`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422", rec.Code)
		}
		if strings.Contains(rec.Body.String(), "createReq") {
			t.Fatalf("response leaked struct name: %s", rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeValidation {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeValidation)
		}
	})

	t.Run("BindJSON nested struct uses json tag path without leaking struct names", func(t *testing.T) {
		type nestedProfile struct {
			ContactEmail string `json:"contact_email" binding:"required,email"`
		}
		type nestedReq struct {
			Profile nestedProfile `json:"profile" binding:"required"`
		}
		s2 := server.New(server.EServerOptions{Environment: "prod", Logger: log})
		s2.Engine().POST("/nested", s2.Handle(func(c *gin.Context) error {
			req, err := server.BindJSON[nestedReq](c)
			if err != nil {
				return err
			}
			server.WriteOK(c, req)
			return nil
		}))

		req := httptest.NewRequest(http.MethodPost, "/nested", strings.NewReader(`{"profile":{"contact_email":"bad"}}`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		s2.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422", rec.Code)
		}
		if strings.Contains(rec.Body.String(), "nestedReq") || strings.Contains(rec.Body.String(), "nestedProfile") {
			t.Fatalf("leaked internal struct name: %s", rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		var detail struct {
			Errors []eapierrors.EFieldError `json:"errors"`
		}
		if err := json.Unmarshal(env.Data, &detail); err != nil {
			t.Fatalf("unmarshal data: %v", err)
		}
		if len(detail.Errors) != 1 || detail.Errors[0].Field != "profile.contact_email" {
			t.Fatalf("expected field profile.contact_email, got %+v", detail.Errors)
		}
	})

	t.Run("BindJSON anonymous embedded struct omits struct name", func(t *testing.T) {
		type baseFields struct {
			Email string `json:"email" binding:"required,email"`
		}
		type flatReq struct {
			baseFields
		}
		s3 := server.New(server.EServerOptions{Environment: "prod", Logger: log})
		s3.Engine().POST("/flat", s3.Handle(func(c *gin.Context) error {
			req, err := server.BindJSON[flatReq](c)
			if err != nil {
				return err
			}
			server.WriteOK(c, req)
			return nil
		}))

		req := httptest.NewRequest(http.MethodPost, "/flat", strings.NewReader(`{"email":"bad"}`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		s3.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422", rec.Code)
		}
		if strings.Contains(rec.Body.String(), "baseFields") || strings.Contains(rec.Body.String(), "basefields") {
			t.Fatalf("leaked anonymous embedded struct name: %s", rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		var detail struct {
			Errors []eapierrors.EFieldError `json:"errors"`
		}
		if err := json.Unmarshal(env.Data, &detail); err != nil {
			t.Fatalf("unmarshal data: %v", err)
		}
		if len(detail.Errors) != 1 || detail.Errors[0].Field != "email" {
			t.Fatalf("expected field email, got %+v", detail.Errors)
		}
	})

	t.Run("BindJSON exceeding http.MaxBytesReader returns 413", func(t *testing.T) {
		s4 := server.New(server.EServerOptions{Environment: "prod", Logger: log})
		s4.Engine().POST("/limited", func(c *gin.Context) {
			c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, 16)
			c.Next()
		}, s4.Handle(func(c *gin.Context) error {
			req, err := server.BindJSON[createReq](c)
			if err != nil {
				return err
			}
			server.WriteOK(c, req)
			return nil
		}))

		req := httptest.NewRequest(http.MethodPost, "/limited", strings.NewReader(`{"email":"very-long-address@example.com","age":25}`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		s4.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusRequestEntityTooLarge {
			t.Fatalf("status = %d, want 413 (body: %s)", rec.Code, rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != "REQUEST_TOO_LARGE" {
			t.Fatalf("code = %q, want REQUEST_TOO_LARGE", env.Code)
		}
	})

	t.Run("BindQuery valid", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/users?page=2&keyword=go&category=tech", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200 (body: %s)", rec.Code, rec.Body.String())
		}
	})

	t.Run("BindQuery validation failure returns 422", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/users?page=0&category=invalid", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422 (body: %s)", rec.Code, rec.Body.String())
		}
		if strings.Contains(rec.Body.String(), "listQuery") {
			t.Fatalf("response leaked struct name: %s", rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeValidation {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeValidation)
		}
	})

	t.Run("BindQuery invalid integer format returns 422", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/users?page=abc", nil)
		rec := httptest.NewRecorder()
		srv.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("status = %d, want 422 (body: %s)", rec.Code, rec.Body.String())
		}
		env := decodeEnvelope(t, rec.Body.Bytes())
		if env.Code != eapierrors.CodeValidation {
			t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeValidation)
		}
	})
}

func TestCORSPreflight(t *testing.T) {
	log, _ := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
		CORS: &server.ECORSOptions{
			AllowOrigins:     []string{"https://app.example.com"},
			AllowCredentials: true,
		},
	})
	srv.Engine().GET("/ping", func(c *gin.Context) {
		server.WriteOK(c, "pong")
	})

	req := httptest.NewRequest(http.MethodOptions, "/ping", nil)
	req.Header.Set("Origin", "https://app.example.com")
	req.Header.Set("Access-Control-Request-Method", http.MethodGet)
	req.Header.Set("Access-Control-Request-Headers", "Authorization, Content-Type, X-Request-ID")
	rec := httptest.NewRecorder()
	srv.Engine().ServeHTTP(rec, req)

	if rec.Code != http.StatusNoContent {
		t.Fatalf("preflight status = %d, want 204", rec.Code)
	}
	if got := rec.Header().Get("Access-Control-Allow-Origin"); got != "https://app.example.com" {
		t.Fatalf("Access-Control-Allow-Origin = %q, want https://app.example.com", got)
	}
	if got := rec.Header().Get("Access-Control-Allow-Credentials"); got != "true" {
		t.Fatalf("Access-Control-Allow-Credentials = %q, want true", got)
	}
	allowHeaders := strings.ToLower(rec.Header().Get("Access-Control-Allow-Headers"))
	for _, h := range []string{"authorization", "content-type", "x-request-id"} {
		if !strings.Contains(allowHeaders, h) {
			t.Fatalf("Access-Control-Allow-Headers = %q, missing %q", allowHeaders, h)
		}
	}

	// 空 AllowOrigins、单独 "*" 以及多来源混入 "*" 在 AllowCredentials=true 时均不得放行或 panic。
	deniedCases := []struct {
		name    string
		origins []string
	}{
		{name: "empty", origins: nil},
		{name: "blank", origins: []string{"  "}},
		{name: "wildcard_only", origins: []string{"*"}},
		{name: "mixed_wildcard", origins: []string{"https://app.example.com", " * "}},
	}
	for _, tc := range deniedCases {
		t.Run(tc.name, func(t *testing.T) {
			sDenied := server.New(server.EServerOptions{
				Environment: "prod",
				Logger:      log,
				CORS:        &server.ECORSOptions{AllowOrigins: tc.origins, AllowCredentials: true},
			})
			sDenied.Engine().GET("/ping", func(c *gin.Context) { server.WriteOK(c, "pong") })
			reqDenied := httptest.NewRequest(http.MethodOptions, "/ping", nil)
			reqDenied.Header.Set("Origin", "https://app.example.com")
			reqDenied.Header.Set("Access-Control-Request-Method", http.MethodGet)
			recDenied := httptest.NewRecorder()
			sDenied.Engine().ServeHTTP(recDenied, reqDenied)
			if got := recDenied.Header().Get("Access-Control-Allow-Origin"); got != "" {
				t.Fatalf("case %s expected denied origin, got Access-Control-Allow-Origin=%q", tc.name, got)
			}
		})
	}

	// 不携带凭据且显式包含 "*" 时允许全部来源。
	sWildcard := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
		CORS:        &server.ECORSOptions{AllowOrigins: []string{" * "}, AllowCredentials: false},
	})
	sWildcard.Engine().GET("/ping", func(c *gin.Context) { server.WriteOK(c, "pong") })
	reqWild := httptest.NewRequest(http.MethodOptions, "/ping", nil)
	reqWild.Header.Set("Origin", "https://any.example.com")
	reqWild.Header.Set("Access-Control-Request-Method", http.MethodGet)
	recWild := httptest.NewRecorder()
	sWildcard.Engine().ServeHTTP(recWild, reqWild)
	if got := recWild.Header().Get("Access-Control-Allow-Origin"); got != "*" {
		t.Fatalf("wildcard without credentials Access-Control-Allow-Origin = %q, want *", got)
	}
}

func TestAuthMiddleware(t *testing.T) {
	jwtMgr, err := security.NewJWTManager(security.EJWTConfig{
		Secret: testJWTSecret,
		Issuer: "test-issuer",
	})
	if err != nil {
		t.Fatalf("NewJWTManager: %v", err)
	}

	validAccess, err := jwtMgr.SignAccess("user-42", map[string]any{"role": "admin"})
	if err != nil {
		t.Fatalf("SignAccess: %v", err)
	}
	refreshToken, err := jwtMgr.SignRefresh("user-42")
	if err != nil {
		t.Fatalf("SignRefresh: %v", err)
	}

	past := time.Now().Add(-2 * time.Minute)
	expiredClaims := security.EClaims{
		TokenType: security.TokenTypeAccess,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   "user-42",
			Issuer:    "test-issuer",
			IssuedAt:  jwt.NewNumericDate(past.Add(-time.Minute)),
			ExpiresAt: jwt.NewNumericDate(past),
		},
	}
	expiredToken, err := jwt.NewWithClaims(jwt.SigningMethodHS256, expiredClaims).SignedString([]byte(testJWTSecret))
	if err != nil {
		t.Fatalf("sign expired token: %v", err)
	}

	log, _ := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment: "prod",
		Logger:      log,
	})
	protected := srv.Engine().Group("/api", server.AuthMiddleware(jwtMgr))
	protected.GET("/me", func(c *gin.Context) {
		claims, ok := server.ClaimsFromContext(c)
		if !ok {
			server.WriteError(c, eapierrors.Internal(stderrors.New("claims missing")), false)
			return
		}
		server.WriteOK(c, map[string]any{
			"sub":  claims.Subject,
			"role": claims.Extra["role"],
		})
	})

	cases := []struct {
		name       string
		authHeader string
		wantStatus int
		wantMsg    string
	}{
		{
			name:       "missing Authorization header",
			authHeader: "",
			wantStatus: http.StatusUnauthorized,
		},
		{
			name:       "malformed Authorization scheme",
			authHeader: "Basic dXNlcjpwYXNz",
			wantStatus: http.StatusUnauthorized,
		},
		{
			name:       "empty bearer token",
			authHeader: "Bearer   ",
			wantStatus: http.StatusUnauthorized,
		},
		{
			name:       "invalid token",
			authHeader: "Bearer invalid.jwt.token",
			wantStatus: http.StatusUnauthorized,
			wantMsg:    "认证失败",
		},
		{
			name:       "expired token",
			authHeader: "Bearer " + expiredToken,
			wantStatus: http.StatusUnauthorized,
			wantMsg:    "登录已过期，请重新登录",
		},
		{
			name:       "refresh token rejected on access endpoint",
			authHeader: "Bearer " + refreshToken,
			wantStatus: http.StatusUnauthorized,
			wantMsg:    "认证失败",
		},
		{
			name:       "valid access token with lowercase bearer",
			authHeader: "bearer " + validAccess,
			wantStatus: http.StatusOK,
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodGet, "/api/me", nil)
			if tc.authHeader != "" {
				req.Header.Set("Authorization", tc.authHeader)
			}
			rec := httptest.NewRecorder()
			srv.Engine().ServeHTTP(rec, req)

			if rec.Code != tc.wantStatus {
				t.Fatalf("status = %d, want %d (body: %s)", rec.Code, tc.wantStatus, rec.Body.String())
			}
			env := decodeEnvelope(t, rec.Body.Bytes())
			if tc.wantStatus == http.StatusUnauthorized {
				if env.Code != eapierrors.CodeAuthFailed {
					t.Fatalf("code = %q, want %q", env.Code, eapierrors.CodeAuthFailed)
				}
				if tc.wantMsg != "" && env.Message != tc.wantMsg {
					t.Fatalf("message = %q, want %q", env.Message, tc.wantMsg)
				}
				return
			}
			var data map[string]any
			if err := json.Unmarshal(env.Data, &data); err != nil {
				t.Fatalf("unmarshal data: %v", err)
			}
			if data["sub"] != "user-42" || data["role"] != "admin" {
				t.Fatalf("unexpected claims data: %+v", data)
			}
		})
	}

	t.Run("nil jwtMgr returns 401", func(t *testing.T) {
		s2 := server.New(server.EServerOptions{Environment: "prod", Logger: log})
		s2.Engine().GET("/nil-jwt", server.AuthMiddleware(nil), func(c *gin.Context) {
			server.WriteOK(c, "should-not-run")
		})

		req := httptest.NewRequest(http.MethodGet, "/nil-jwt", nil)
		req.Header.Set("Authorization", "Bearer "+validAccess)
		rec := httptest.NewRecorder()
		s2.Engine().ServeHTTP(rec, req)

		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("status = %d, want 401", rec.Code)
		}
	})
}

func TestRunGracefulShutdown(t *testing.T) {
	log, _ := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment:     "prod",
		Addr:            "127.0.0.1:0",
		Logger:          log,
		ShutdownTimeout: 5 * time.Second,
	})

	started := make(chan struct{})
	release := make(chan struct{})
	srv.Engine().GET("/slow", func(c *gin.Context) {
		close(started)
		<-release
		server.WriteOK(c, "completed")
	})

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("net.Listen: %v", err)
	}
	addr := ln.Addr().String()

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	runDone := make(chan error, 1)
	go func() {
		runDone <- srv.Serve(ctx, ln)
	}()

	respCh := make(chan *http.Response, 1)
	reqErrCh := make(chan error, 1)
	go func() {
		resp, err := http.Get("http://" + addr + "/slow")
		if err != nil {
			reqErrCh <- err
			return
		}
		respCh <- resp
	}()

	select {
	case <-started:
	case err := <-reqErrCh:
		t.Fatalf("in-flight request failed before reaching handler: %v", err)
	case <-time.After(3 * time.Second):
		t.Fatal("timed out waiting for slow handler to start")
	}

	// 取消 ctx 触发优雅停机，此时在途请求仍阻塞在 release。
	cancel()

	// 给停机流程一点时间进入等待在途请求状态，然后放行。
	time.Sleep(50 * time.Millisecond)
	close(release)

	select {
	case err := <-reqErrCh:
		t.Fatalf("in-flight request error: %v", err)
	case resp := <-respCh:
		defer resp.Body.Close()
		body, _ := io.ReadAll(resp.Body)
		if resp.StatusCode != http.StatusOK {
			t.Fatalf("in-flight status = %d, want 200 (body: %s)", resp.StatusCode, string(body))
		}
		env := decodeEnvelope(t, body)
		if env.Code != response.CodeSuccess {
			t.Fatalf("in-flight code = %q, want %q", env.Code, response.CodeSuccess)
		}
	case <-time.After(3 * time.Second):
		t.Fatal("timed out waiting for in-flight response")
	}

	select {
	case err := <-runDone:
		if err != nil {
			t.Fatalf("Serve returned error on graceful shutdown: %v", err)
		}
	case <-time.After(3 * time.Second):
		t.Fatal("timed out waiting for Serve to exit")
	}
}

func TestRunDirectWithRandomPort(t *testing.T) {
	log, _ := newTestLogger()
	srv := server.New(server.EServerOptions{
		Environment:     "prod",
		Addr:            "127.0.0.1:0",
		Logger:          log,
		ShutdownTimeout: 2 * time.Second,
	})

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	runDone := make(chan error, 1)
	go func() {
		runDone <- srv.Run(ctx)
	}()

	// 轮询等待真实绑定端口就绪
	deadline := time.Now().Add(3 * time.Second)
	var boundAddr string
	for time.Now().Before(deadline) {
		addr := srv.Addr()
		if addr != "" && addr != "127.0.0.1:0" {
			boundAddr = addr
			break
		}
		time.Sleep(10 * time.Millisecond)
	}
	if boundAddr == "" {
		t.Fatal("timed out waiting for Run to bind ephemeral port")
	}

	resp, err := http.Get("http://" + boundAddr + "/healthz")
	if err != nil {
		t.Fatalf("GET /healthz failed: %v", err)
	}
	resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("GET /healthz status = %d, want 200", resp.StatusCode)
	}

	cancel()
	select {
	case err := <-runDone:
		if err != nil {
			t.Fatalf("Run returned error: %v", err)
		}
	case <-time.After(3 * time.Second):
		t.Fatal("timed out waiting for Run to exit")
	}
}
