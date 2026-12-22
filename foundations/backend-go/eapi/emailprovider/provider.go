// Package emailprovider 提供邮箱验证码生成、Redis 原子核销与多通道邮件投递能力。
//
// Redis 拓扑约束：为与 Python dwyeapi 互通，本包沿用 dwyeapi:email:code:<canonical> 与
// dwyeapi:email:code:<canonical>:attempts 双键格式并在 SendCode/VerifyCode 中执行双键原子事务，
// 因此仅支持单节点或哨兵（Sentinel）模式，不支持 Redis Cluster 跨槽事务。
package emailprovider

import (
	"context"
	"crypto/rand"
	"errors"
	"fmt"
	"html"
	"log/slog"
	"math/big"
	"net/url"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/redis/go-redis/v9"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/email"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

const (
	codeKeyPrefix        = "dwyeapi:email:code:"
	maxVerifyTxRetries   = 8
	verifyLockedErrorMsg = "验证码错误次数过多已作废,请重新获取"
)

// EmailProvider 定义邮箱验证码服务抽象接口。
type EmailProvider interface {
	SendCode(ctx context.Context, target, language string) (bool, error)
	SendVerificationCode(ctx context.Context, target, code, language string) (bool, error)
	VerifyCode(ctx context.Context, target, code string, maxAttempts int) (bool, error)
}

// SendFunc 是具体邮件通道实现的底层发送回调。
type SendFunc func(ctx context.Context, target, code, language string) (bool, error)

// EEmailProviderBase 封装域名白名单校验、安全随机码生成、Redis 原子核销与双语 HTML/文本模板渲染。
type EEmailProviderBase struct {
	ttl                 time.Duration
	codeLength          int
	brandName           string
	brandTagline        string
	brandTaglineEN      string
	brandURL            string
	brandSlogan         string
	brandSloganEN       string
	supportEmail        string
	requireCommonDomain bool
	domainPolicy        email.EDomainPolicy
	rdb                 redis.UniversalClient
	sendFn              SendFunc
}

// NewEmailProviderBase 构造 EEmailProviderBase；sendFn 为实际发信回调。
func NewEmailProviderBase(settings EEmailSettings, sendFn SendFunc) (*EEmailProviderBase, error) {
	if sendFn == nil {
		return nil, errors.New("emailprovider: sendFn must not be nil")
	}
	cfg, err := settings.normalized()
	if err != nil {
		return nil, err
	}
	return &EEmailProviderBase{
		ttl:                 time.Duration(cfg.CodeTTL) * time.Second,
		codeLength:          cfg.CodeLength,
		brandName:           cfg.BrandName,
		brandTagline:        cfg.BrandTagline,
		brandTaglineEN:      cfg.BrandTaglineEN,
		brandURL:            cfg.BrandURL,
		brandSlogan:         cfg.BrandSlogan,
		brandSloganEN:       cfg.BrandSloganEN,
		supportEmail:        cfg.SupportEmail,
		requireCommonDomain: *cfg.RequireCommonDomain,
		domainPolicy:        cfg.DomainPolicy,
		rdb:                 cfg.Redis,
		sendFn:              sendFn,
	}, nil
}

// SendVerificationCode 仅校验域名并投递外部已生成的验证码，不访问 Redis。
func (b *EEmailProviderBase) SendVerificationCode(ctx context.Context, target, code, language string) (bool, error) {
	if err := b.validateDomain(target); err != nil {
		return false, err
	}
	return b.sendFn(ctx, strings.TrimSpace(target), code, normalizeLanguage(language))
}

// SendCode 先校验域名并生成数字验证码，邮件发送成功后再通过 Redis 事务写入验证码并清除失败计数。
func (b *EEmailProviderBase) SendCode(ctx context.Context, target, language string) (bool, error) {
	if err := b.validateDomain(target); err != nil {
		return false, err
	}
	if b.rdb == nil {
		return false, errors.New("emailprovider: redis client is required for SendCode")
	}
	code, err := generateNumericCode(b.codeLength)
	if err != nil {
		return false, err
	}
	ok, err := b.sendFn(ctx, strings.TrimSpace(target), code, normalizeLanguage(language))
	if err != nil || !ok {
		return false, err
	}

	key := codeKey(target)
	attemptsKey := key + ":attempts"
	_, err = b.rdb.TxPipelined(ctx, func(pipe redis.Pipeliner) error {
		pipe.Set(ctx, key, code, b.ttl)
		pipe.Del(ctx, attemptsKey)
		return nil
	})
	if err != nil {
		return false, err
	}
	return true, nil
}

// VerifyCode 使用 Redis Watch + TxPipelined 原子校验验证码。
// maxAttempts > 0 时启用失败上限：连续错误达到 maxAttempts 立即删除验证码并保留 :attempts 至原 PTTL，
// 后续再验证返回 422 CODE_LOCKED；校验成功删除验证码和尝试计数。maxAttempts < 0 返回错误。
func (b *EEmailProviderBase) VerifyCode(ctx context.Context, target, code string, maxAttempts int) (bool, error) {
	if maxAttempts < 0 {
		return false, errors.New("emailprovider: maxAttempts must not be negative")
	}
	if b.rdb == nil {
		return false, errors.New("emailprovider: redis client is required for VerifyCode")
	}

	key := codeKey(target)
	attemptsKey := key + ":attempts"

	var (
		hasOriginal bool
		original    string
		matched     bool
	)

	for range maxVerifyTxRetries {
		err := b.rdb.Watch(ctx, func(tx *redis.Tx) error {
			vals, err := tx.MGet(ctx, key, attemptsKey).Result()
			if err != nil {
				return err
			}

			stored, hasStored := redisStringVal(vals[0])
			attemptsRaw, hasAttempts := redisStringVal(vals[1])

			// Watch 冲突后重放时若验证码已被重发替换，旧请求不再消耗新验证码的尝试次数。
			if hasOriginal && (!hasStored || stored != original) {
				matched = false
				return nil
			}
			if hasStored {
				original = stored
				hasOriginal = true
			}

			if !hasStored {
				if maxAttempts > 0 && hasAttempts {
					if attempts, parseErr := strconv.Atoi(attemptsRaw); parseErr == nil && attempts >= maxAttempts {
						return eapierrors.Business(CodeCodeLocked, verifyLockedErrorMsg)
					}
				}
				matched = false
				return nil
			}

			if stored == code {
				_, err = tx.TxPipelined(ctx, func(pipe redis.Pipeliner) error {
					pipe.Del(ctx, key, attemptsKey)
					return nil
				})
				if err != nil {
					return err
				}
				matched = true
				return nil
			}

			if maxAttempts > 0 {
				prevAttempts, _ := strconv.Atoi(attemptsRaw)
				failures := prevAttempts + 1
				pttl, err := tx.PTTL(ctx, key).Result()
				if err != nil {
					return err
				}
				if pttl > 0 {
					_, err = tx.TxPipelined(ctx, func(pipe redis.Pipeliner) error {
						pipe.Set(ctx, attemptsKey, strconv.Itoa(failures), pttl)
						if failures >= maxAttempts {
							pipe.Del(ctx, key)
						}
						return nil
					})
					if err != nil {
						return err
					}
				}
			}
			matched = false
			return nil
		}, key, attemptsKey)

		if err == nil {
			return matched, nil
		}
		if errors.Is(err, redis.TxFailedErr) {
			continue
		}
		return false, err
	}
	return false, redis.TxFailedErr
}

// RenderCodeHTML 渲染兼容主流邮箱客户端的品牌化双语（zh/en，默认 en）HTML 验证码模板；
// 全部动态字段经 html.EscapeString 转义。
func (b *EEmailProviderBase) RenderCodeHTML(code, language string) string {
	minutes := max(int(b.ttl.Seconds())/60, 1)
	chinese := normalizeLanguage(language) == "zh"

	htmlLang := "en"
	title := "Verification code"
	heading := "Verify your identity"
	brandFallback := "Account security"
	introduction := fmt.Sprintf(
		`Use the verification code below to complete your request. It is valid for <strong style="color:#0f172a;">%d minutes</strong>. Do not share it with anyone.`,
		minutes,
	)
	ignoreNotice := "If you did not request this code, you can safely ignore this email. Your account is still secure."
	replyNotice := "This email was sent automatically. Please do not reply."
	supportNotice := "If you need help, contact support: "
	taglineRaw := b.brandTaglineEN
	sloganRaw := b.brandSloganEN

	if chinese {
		htmlLang = "zh-CN"
		title = "验证码"
		heading = "您正在进行身份验证"
		brandFallback = "验证码"
		introduction = fmt.Sprintf(
			`您好,请使用以下验证码完成本次操作。该验证码 <strong style="color:#0f172a;">%d 分钟内有效</strong>,请勿向任何人泄露。`,
			minutes,
		)
		ignoreNotice = "若非本人操作,请忽略此邮件,您的账户依然安全。"
		replyNotice = "本邮件由系统自动发送,请勿直接回复。"
		supportNotice = "如有疑问,请联系客服:"
		taglineRaw = b.brandTagline
		sloganRaw = b.brandSlogan
	}

	brand := html.EscapeString(b.brandName)
	if brand == "" {
		brand = brandFallback
	}
	tagline := html.EscapeString(taglineRaw)
	slogan := html.EscapeString(sloganRaw)
	support := html.EscapeString(b.supportEmail)
	codeSafe := html.EscapeString(code)

	headerRight := ""
	if tagline != "" {
		headerRight = fmt.Sprintf(`<td align="right" style="color:#94a3b8;font-size:13px;letter-spacing:1px;">%s</td>`, tagline)
	}
	supportBlock := ""
	if support != "" {
		supportBlock = fmt.Sprintf(
			`<p style="margin:0 0 8px 0;color:#475569;font-size:13px;line-height:1.7;">%s<a href="mailto:%s" style="color:#1e3a8a;text-decoration:none;">%s</a></p>`,
			supportNotice, support, support,
		)
	}
	sloganBlock := ""
	if slogan != "" {
		sloganBlock = "<br/>" + slogan
	}
	footerLink := ""
	if safeURL, ok := safeBrandURL(b.brandURL); ok {
		escapedURL := html.EscapeString(safeURL)
		displayURL := strings.TrimPrefix(strings.TrimPrefix(escapedURL, "https://"), "http://")
		footerLink = fmt.Sprintf(`<a href="%s" style="color:#1e3a8a;text-decoration:none;font-weight:500;">%s →</a>`, escapedURL, displayURL)
	}

	return fmt.Sprintf(`<!DOCTYPE html>
<html lang="%s">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>%s %s</title>
</head>
<body style="margin:0;padding:0;background-color:#f4f6fa;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI','PingFang SC','Hiragino Sans GB','Microsoft YaHei',sans-serif;-webkit-font-smoothing:antialiased;">
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%%" style="background-color:#f4f6fa;padding:40px 16px;">
  <tr><td align="center">
    <table role="presentation" cellpadding="0" cellspacing="0" border="0" width="560" style="max-width:560px;width:100%%;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(15,23,42,0.06);">
      <tr>
        <td style="background:linear-gradient(135deg,#0f172a 0%%,#1e3a8a 100%%);padding:32px 40px;">
          <table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%%">
            <tr>
              <td style="color:#ffffff;font-size:20px;font-weight:600;letter-spacing:1px;">%s</td>
              %s
            </tr>
          </table>
        </td>
      </tr>
      <tr>
        <td style="padding:40px 40px 8px 40px;">
          <h1 style="margin:0 0 12px 0;color:#0f172a;font-size:22px;font-weight:600;line-height:1.4;">%s</h1>
          <p style="margin:0 0 28px 0;color:#475569;font-size:14px;line-height:1.7;">
            %s
          </p>
          <div style="margin:0 0 28px 0;background:#f8fafc;border:1px solid #e2e8f0;border-radius:12px;padding:24px;text-align:center;">
            <div style="color:#64748b;font-size:12px;letter-spacing:2px;margin-bottom:12px;">VERIFICATION CODE</div>
            <div style="color:#0f172a;font-size:36px;font-weight:700;letter-spacing:10px;font-family:'SF Mono','Menlo','Consolas',monospace;">%s</div>
          </div>
          <p style="margin:0 0 8px 0;color:#475569;font-size:13px;line-height:1.7;">%s</p>
          %s
          <p style="margin:0;color:#94a3b8;font-size:12px;line-height:1.7;">%s</p>
        </td>
      </tr>
      <tr>
        <td style="padding:24px 40px 32px 40px;border-top:1px solid #f1f5f9;">
          <table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%%">
            <tr>
              <td style="color:#94a3b8;font-size:12px;line-height:1.6;">© %s%s</td>
              <td align="right" style="color:#94a3b8;font-size:12px;">%s</td>
            </tr>
          </table>
        </td>
      </tr>
    </table>
  </td></tr>
</table>
</body>
</html>`,
		htmlLang, brand, title, brand, headerRight, heading, introduction, codeSafe, ignoreNotice, supportBlock, replyNotice, brand, sloganBlock, footerLink,
	)
}

// RenderCodeText 渲染纯文本备份验证码模板（zh/en，默认 en）。
func (b *EEmailProviderBase) RenderCodeText(code, language string) string {
	minutes := max(int(b.ttl.Seconds())/60, 1)
	chinese := normalizeLanguage(language) == "zh"

	brand := b.brandName
	var lines []string
	if chinese {
		if brand == "" {
			brand = "验证码"
		}
		lines = []string{
			fmt.Sprintf("【%s】您正在进行身份验证。", brand),
			"",
			fmt.Sprintf("您的验证码是:%s,%d 分钟内有效,请勿向任何人泄露。", code, minutes),
			"",
			"若非本人操作,请忽略此邮件。",
		}
	} else {
		if brand == "" {
			brand = "Account security"
		}
		lines = []string{
			fmt.Sprintf("[%s] Verify your identity.", brand),
			"",
			fmt.Sprintf("Your verification code is: %s. It is valid for %d minutes. Do not share it with anyone.", code, minutes),
			"",
			"If you did not request this code, you can safely ignore this email.",
		}
	}

	if b.supportEmail != "" {
		notice := "If you need help, contact support: "
		if chinese {
			notice = "如有疑问,请联系客服:"
		}
		lines = append(lines, notice+b.supportEmail)
	}
	if b.brandURL != "" {
		lines = append(lines, strings.TrimSpace(fmt.Sprintf("— %s %s", b.brandName, b.brandURL)))
	}
	return strings.Join(lines, "\n")
}

func safeBrandURL(raw string) (string, bool) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return "", false
	}
	u, err := url.Parse(trimmed)
	if err != nil {
		return "", false
	}
	if (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" {
		return "", false
	}
	return trimmed, true
}

func (b *EEmailProviderBase) validateDomain(target string) error {
	if !b.requireCommonDomain {
		return nil
	}
	_, err := email.RequireCommonDomain(target, b.domainPolicy)
	return err
}

func codeKey(target string) string {
	return codeKeyPrefix + email.Canonicalize(target)
}

func normalizeLanguage(language string) string {
	if strings.EqualFold(strings.TrimSpace(language), "zh") {
		return "zh"
	}
	return "en"
}

func generateNumericCode(length int) (string, error) {
	var sb strings.Builder
	sb.Grow(length)
	ten := big.NewInt(10)
	for range length {
		n, err := rand.Int(rand.Reader, ten)
		if err != nil {
			return "", fmt.Errorf("emailprovider: generate random code failed: %w", err)
		}
		sb.WriteByte('0' + byte(n.Int64()))
	}
	return sb.String(), nil
}

func redisStringVal(v any) (string, bool) {
	if v == nil {
		return "", false
	}
	switch s := v.(type) {
	case string:
		return s, true
	case []byte:
		return string(s), true
	default:
		return fmt.Sprint(s), true
	}
}

// ProviderFactory 根据配置构造 EmailProvider 实例。
type ProviderFactory func(settings EEmailSettings) (EmailProvider, error)

var (
	registryMu      sync.RWMutex
	builtinNames    = map[string]struct{}{"resend": {}}
	providerFactory = map[string]ProviderFactory{
		"resend": buildResendProvider,
	}
)

// RegisterProvider 注册自定义 EmailProvider 工厂；不允许空名或覆盖内置通道（resend）。
func RegisterProvider(name string, factory ProviderFactory) error {
	key := strings.TrimSpace(name)
	if key == "" {
		return errors.New("emailprovider: provider name must not be empty")
	}
	if factory == nil {
		return errors.New("emailprovider: provider factory must not be nil")
	}
	if _, isBuiltin := builtinNames[key]; isBuiltin {
		return fmt.Errorf("emailprovider: builtin provider %q cannot be overwritten", key)
	}

	registryMu.Lock()
	defer registryMu.Unlock()
	if _, exists := providerFactory[key]; exists {
		slog.Warn("email provider factory overwritten", "provider", key)
	}
	providerFactory[key] = factory
	return nil
}

// NewEmailProvider 按 settings.Provider 查找工厂并构造 EmailProvider 实例。
func NewEmailProvider(settings EEmailSettings) (EmailProvider, error) {
	cfg, err := settings.normalized()
	if err != nil {
		return nil, err
	}
	registryMu.RLock()
	factory, ok := providerFactory[cfg.Provider]
	registryMu.RUnlock()
	if !ok {
		builtins := make([]string, 0, len(builtinNames))
		for k := range builtinNames {
			builtins = append(builtins, k)
		}
		sort.Strings(builtins)
		return nil, fmt.Errorf("emailprovider: unknown provider %q (builtins: %s)", cfg.Provider, strings.Join(builtins, ", "))
	}
	return factory(cfg)
}
