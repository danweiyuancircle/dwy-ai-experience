package email

import (
	"net/http"
	"strings"
	"testing"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

func TestCanonicalizeAndFoldedAlias(t *testing.T) {
	tests := []struct {
		in     string
		want   string
		folded bool
	}{
		{"  Alice.Bob+tag@GoogleMail.com ", "alicebob@gmail.com", true},
		{"Alice@Gmail.com", "alice@gmail.com", false},
		{"user.name+1@qq.com", "user.name+1@qq.com", false},
		{"no-at-sign", "no-at-sign", false},
	}
	for _, tc := range tests {
		if got := Canonicalize(tc.in); got != tc.want {
			t.Errorf("Canonicalize(%q) = %q, want %q", tc.in, got, tc.want)
		}
		if got := IsFoldedAlias(tc.in); got != tc.folded {
			t.Errorf("IsFoldedAlias(%q) = %v, want %v", tc.in, got, tc.folded)
		}
	}
}

func TestIsCommonDomainAndRequire(t *testing.T) {
	policy := DefaultDomainPolicy()

	allowed := []string{
		"a@qq.com",
		"a@googlemail.com",
		"a@mit.edu",
		"a@tsinghua.edu.cn",
		"a@edu.cn",
	}
	for _, addr := range allowed {
		if !IsCommonDomain(addr, policy) {
			t.Errorf("expected %q to be allowed", addr)
		}
	}

	denied := []string{
		"a@mail.qq.com", // 子域名不放行
		"a@foo.edu.kg",  // 国家二级教育域不放行
		"a@temp-mail.org",
		"invalid",
		"a@",
		"@qq.com",
		"+tag@gmail.com",
		"...@gmail.com",
		"a@evil.com@qq.com",
	}
	for _, addr := range denied {
		if IsCommonDomain(addr, policy) {
			t.Errorf("expected %q to be denied", addr)
		}
	}

	// extra_allow 支持裸域名和带 @ 的项
	custom := EDomainPolicy{
		ExtraAllow: []string{" Corp.Example.com ", "admin@partner.io", ""},
		AllowEdu:   false,
		AllowEduCN: false,
	}
	if !IsCommonDomain("u@corp.example.com", custom) || !IsCommonDomain("u@partner.io", custom) {
		t.Fatal("extra_allow should allow matching domains")
	}
	if IsCommonDomain("u@mit.edu", custom) || IsCommonDomain("u@pku.edu.cn", custom) {
		t.Fatal("disabled edu flags should reject edu domains")
	}

	canon, err := RequireCommonDomain("  Foo.Bar+x@Gmail.com ", policy)
	if err != nil || canon != "foobar@gmail.com" {
		t.Fatalf("RequireCommonDomain unexpected: canon=%q err=%v", canon, err)
	}

	_, err = RequireCommonDomain("secret@evil-disposable.xyz", policy)
	eerr, ok := eapierrors.As(err)
	if !ok || eerr.HTTPStatus != http.StatusUnprocessableEntity || eerr.Code != CodeEmailDomainNotAllowed {
		t.Fatalf("unexpected error: %v", err)
	}
	if strings.Contains(eerr.Message, "evil-disposable") || strings.Contains(eerr.Message, "secret") {
		t.Fatalf("error message must not echo input: %q", eerr.Message)
	}
}
