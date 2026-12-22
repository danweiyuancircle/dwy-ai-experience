package identity

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

func init() {
	gin.SetMode(gin.TestMode)
}

type stubVerifier struct {
	fn func(ctx context.Context, token string) (*EPrincipal, error)
}

func (s stubVerifier) Verify(ctx context.Context, token string) (*EPrincipal, error) {
	return s.fn(ctx, token)
}

func validPrincipal(appID string) *EPrincipal {
	return &EPrincipal{
		AppID:     appID,
		UserID:    uuid.New(),
		SessionID: uuid.New(),
		DeviceID:  uuid.New(),
		Scopes:    []string{"read", "write"},
	}
}

func TestEPrincipal_ValidateAndHasScope(t *testing.T) {
	p := validPrincipal("adbox-1")
	if err := p.Validate(); err != nil {
		t.Fatalf("expected valid principal, got %v", err)
	}
	if !p.HasScope("read") || p.HasScope("admin") {
		t.Fatalf("unexpected HasScope result")
	}

	tooManyScopes := make([]string, 65)
	for i := range tooManyScopes {
		tooManyScopes[i] = "s"
	}

	cases := []struct {
		name      string
		principal *EPrincipal
	}{
		{name: "nil principal", principal: nil},
		{name: "empty app_id", principal: &EPrincipal{AppID: "", UserID: uuid.New(), SessionID: uuid.New(), DeviceID: uuid.New()}},
		{name: "uppercase app_id", principal: &EPrincipal{AppID: "Adbox", UserID: uuid.New(), SessionID: uuid.New(), DeviceID: uuid.New()}},
		{name: "digit prefix app_id", principal: &EPrincipal{AppID: "1adbox", UserID: uuid.New(), SessionID: uuid.New(), DeviceID: uuid.New()}},
		{name: "too long app_id", principal: &EPrincipal{AppID: "a" + strings.Repeat("b", 32), UserID: uuid.New(), SessionID: uuid.New(), DeviceID: uuid.New()}},
		{name: "nil user_id", principal: &EPrincipal{AppID: "adbox", SessionID: uuid.New(), DeviceID: uuid.New()}},
		{name: "nil session_id", principal: &EPrincipal{AppID: "adbox", UserID: uuid.New(), DeviceID: uuid.New()}},
		{name: "nil device_id", principal: &EPrincipal{AppID: "adbox", UserID: uuid.New(), SessionID: uuid.New()}},
		{name: "too many scopes", principal: &EPrincipal{AppID: "adbox", UserID: uuid.New(), SessionID: uuid.New(), DeviceID: uuid.New(), Scopes: tooManyScopes}},
		{name: "empty scope", principal: &EPrincipal{AppID: "adbox", UserID: uuid.New(), SessionID: uuid.New(), DeviceID: uuid.New(), Scopes: []string{""}}},
		{name: "too long scope", principal: &EPrincipal{AppID: "adbox", UserID: uuid.New(), SessionID: uuid.New(), DeviceID: uuid.New(), Scopes: []string{strings.Repeat("x", 65)}}},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if err := tc.principal.Validate(); err == nil {
				t.Fatalf("expected validation error for %s", tc.name)
			}
		})
	}
}

func TestEDenyIdentityVerifier(t *testing.T) {
	verifier := EDenyIdentityVerifier{}
	p, err := verifier.Verify(context.Background(), "any-token")
	if p != nil {
		t.Fatalf("expected nil principal, got %v", p)
	}
	e, ok := eapierrors.As(err)
	if !ok {
		t.Fatalf("expected *eapierrors.EError, got %v", err)
	}
	if e.HTTPStatus != http.StatusUnauthorized || e.Code != CodeIdentityNotConfigured || e.Message != "身份验证尚未配置" {
		t.Fatalf("unexpected error: %+v", e)
	}
}

func TestNewMiddleware_ConstructorValidation(t *testing.T) {
	v := EDenyIdentityVerifier{}
	if _, err := NewMiddleware("", v); err == nil {
		t.Fatal("expected error for empty appID")
	}
	if _, err := NewMiddleware("InvalidApp", v); err == nil {
		t.Fatal("expected error for invalid appID")
	}
	if _, err := NewMiddleware("adbox", nil); err == nil {
		t.Fatal("expected error for nil verifier")
	}
	if _, err := NewMiddleware("adbox", v, 0); err == nil {
		t.Fatal("expected error for authLimit <= 0")
	}
	if _, err := NewMiddleware("adbox", v, -5); err == nil {
		t.Fatal("expected error for negative authLimit")
	}
}

func TestMiddleware_RejectsInvalidAndAcceptsValid(t *testing.T) {
	expected := validPrincipal("adbox")
	verifier := stubVerifier{
		fn: func(_ context.Context, token string) (*EPrincipal, error) {
			switch token {
			case "adbox":
				return expected, nil
			case "rightflow":
				return validPrincipal("rightflow"), nil
			case "invalid-principal":
				return &EPrincipal{AppID: "adbox"}, nil
			case "not-configured":
				return nil, ErrIdentityNotConfigured()
			default:
				return nil, errors.New("verify boom")
			}
		},
	}

	mw, err := NewMiddleware("adbox", verifier, 64)
	if err != nil {
		t.Fatalf("NewMiddleware failed: %v", err)
	}

	r := gin.New()
	r.GET("/owned", mw, func(c *gin.Context) {
		p, ok := FromContext(c)
		if !ok {
			t.Error("expected principal in context")
			c.Status(http.StatusInternalServerError)
			return
		}
		c.JSON(http.StatusOK, gin.H{"app_id": p.AppID, "user_id": p.UserID.String()})
	})

	rejectCases := []struct {
		name     string
		auth     string
		wantCode string
	}{
		{name: "missing header", auth: "", wantCode: eapierrors.CodeAuthFailed},
		{name: "wrong scheme", auth: "Basic adbox", wantCode: eapierrors.CodeAuthFailed},
		{name: "empty token", auth: "Bearer ", wantCode: eapierrors.CodeAuthFailed},
		{name: "whitespace in token", auth: "Bearer adbox more", wantCode: eapierrors.CodeAuthFailed},
		{name: "tab in token", auth: "Bearer adbox\tmore", wantCode: eapierrors.CodeAuthFailed},
		{name: "exceeds limit", auth: "Bearer " + strings.Repeat("a", 65), wantCode: eapierrors.CodeAuthFailed},
		{name: "wrong app_id", auth: "Bearer rightflow", wantCode: eapierrors.CodeAuthFailed},
		{name: "invalid principal returned", auth: "Bearer invalid-principal", wantCode: eapierrors.CodeAuthFailed},
		{name: "generic verify error", auth: "Bearer bad", wantCode: eapierrors.CodeAuthFailed},
		{name: "not configured error preserved", auth: "Bearer not-configured", wantCode: CodeIdentityNotConfigured},
	}

	for _, tc := range rejectCases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodGet, "/owned", nil)
			if tc.auth != "" {
				req.Header.Set("Authorization", tc.auth)
			}
			w := httptest.NewRecorder()
			r.ServeHTTP(w, req)

			if w.Code != http.StatusUnauthorized {
				t.Fatalf("expected 401, got %d body=%s", w.Code, w.Body.String())
			}
			var env response.EResponse[any]
			if err := json.Unmarshal(w.Body.Bytes(), &env); err != nil {
				t.Fatalf("unmarshal envelope failed: %v", err)
			}
			if env.Code != tc.wantCode {
				t.Fatalf("expected code %q, got %q", tc.wantCode, env.Code)
			}
		})
	}

	t.Run("valid bearer lowercase scheme", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/owned", nil)
		req.Header.Set("Authorization", "bearer adbox")
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d body=%s", w.Code, w.Body.String())
		}
		var body map[string]string
		if err := json.Unmarshal(w.Body.Bytes(), &body); err != nil {
			t.Fatalf("unmarshal body failed: %v", err)
		}
		if body["app_id"] != "adbox" || body["user_id"] != expected.UserID.String() {
			t.Fatalf("unexpected body: %+v", body)
		}
	})
}

func TestFromContext_Missing(t *testing.T) {
	c, _ := gin.CreateTestContext(httptest.NewRecorder())
	if p, ok := FromContext(c); ok || p != nil {
		t.Fatalf("expected nil, false; got %v, %v", p, ok)
	}
	if p, ok := FromContext(nil); ok || p != nil {
		t.Fatalf("expected nil, false for nil context; got %v, %v", p, ok)
	}
}
