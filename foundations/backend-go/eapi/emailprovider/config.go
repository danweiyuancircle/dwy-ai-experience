package emailprovider

import (
	"fmt"
	"net/http"
	"strings"

	"github.com/redis/go-redis/v9"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/email"
)

const (
	// CodeCodeLocked 表示单次验证码连续核销错误次数达上限，已被作废并锁定直至重新发码。
	CodeCodeLocked = "CODE_LOCKED"

	// DefaultCodeTTL 是验证码默认有效期（秒）。
	DefaultCodeTTL = 300
	// DefaultCodeLength 是默认数字验证码位数。
	DefaultCodeLength = 6

	// DefaultSubjectZH 与 DefaultSubjectEN 为验证码邮件默认中英文主题。
	DefaultSubjectZH = "验证码"
	DefaultSubjectEN = "Verification code"
)

// EResendConfig 配置 Resend 邮件通道凭据、默认主题与可选自定义传输（便于测试）。
type EResendConfig struct {
	APIKey     string
	FromEmail  string
	Subject    string
	SubjectEN  string
	BaseURL    string
	HTTPClient *http.Client
}

// EEmailSettings 是邮件验证码模块的统一配置入口。
// RequireCommonDomain 为 nil 时默认启用常见个人邮箱白名单；传 &false 可关闭（如 B2B 场景）。
type EEmailSettings struct {
	Provider            string
	CodeTTL             int
	CodeLength          int
	BrandName           string
	BrandTagline        string
	BrandTaglineEN      string
	BrandURL            string
	BrandSlogan         string
	BrandSloganEN       string
	SupportEmail        string
	RequireCommonDomain *bool
	DomainPolicy        email.EDomainPolicy
	HasDomainPolicy     bool
	Resend              EResendConfig
	// Redis 为验证码存储客户端。
	// 拓扑约束：为与 Python dwyeapi 互通保留 dwyeapi:email:code:<canonical> 与 :attempts 键名，
	// SendCode/VerifyCode 对上述双键执行 WATCH + MULTI 原子事务，仅支持单节点或哨兵模式（不支持 Redis Cluster 跨槽事务）。
	Redis               redis.UniversalClient
}

// DefaultEmailSettings 返回与 Python EmailSettings 对齐的默认配置。
func DefaultEmailSettings() EEmailSettings {
	require := true
	return EEmailSettings{
		Provider:            "resend",
		CodeTTL:             DefaultCodeTTL,
		CodeLength:          DefaultCodeLength,
		RequireCommonDomain: &require,
		DomainPolicy:        email.DefaultDomainPolicy(),
		HasDomainPolicy:     true,
		Resend: EResendConfig{
			Subject:   DefaultSubjectZH,
			SubjectEN: DefaultSubjectEN,
		},
	}
}

func (s EEmailSettings) normalized() (EEmailSettings, error) {
	out := s
	if strings.TrimSpace(out.Provider) == "" {
		out.Provider = "resend"
	}
	if out.CodeTTL == 0 {
		out.CodeTTL = DefaultCodeTTL
	}
	if out.CodeTTL < 0 {
		return out, fmt.Errorf("emailprovider: code_ttl must be positive")
	}
	if out.CodeLength == 0 {
		out.CodeLength = DefaultCodeLength
	}
	if out.CodeLength < 1 || out.CodeLength > 32 {
		return out, fmt.Errorf("emailprovider: code_length must be between 1 and 32")
	}
	if out.RequireCommonDomain == nil {
		require := true
		out.RequireCommonDomain = &require
	}
	if !out.HasDomainPolicy && len(out.DomainPolicy.ExtraAllow) == 0 && !out.DomainPolicy.AllowEdu && !out.DomainPolicy.AllowEduCN {
		out.DomainPolicy = email.DefaultDomainPolicy()
	}
	for _, entry := range out.DomainPolicy.ExtraAllow {
		if len(strings.TrimSpace(entry)) > 253 {
			return out, fmt.Errorf("emailprovider: extra allow domain exceeds 253 characters")
		}
	}
	if strings.ContainsAny(out.BrandName, "\r\n") {
		return out, fmt.Errorf("emailprovider: brand_name must not contain CR or LF")
	}
	if strings.ContainsAny(out.Resend.FromEmail, "\r\n") {
		return out, fmt.Errorf("emailprovider: resend from_email must not contain CR or LF")
	}
	if strings.TrimSpace(out.Resend.Subject) == "" {
		out.Resend.Subject = DefaultSubjectZH
	}
	if strings.TrimSpace(out.Resend.SubjectEN) == "" {
		out.Resend.SubjectEN = DefaultSubjectEN
	}
	return out, nil
}
