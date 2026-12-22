package auth

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"regexp"
	"sort"
	"strings"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	eapiemail "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/email"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
)

// dummyBcryptHash 用于账号不存在时执行等价耗时 bcrypt 校验，防止计时枚举用户。
const dummyBcryptHash = "$2a$10$N9qo8uLOickgx2ZMRZoMyeIjZAgcfl7p92ldGxad68LJZdL17lhWy"

var acceptLangZhRe = regexp.MustCompile(`^zh(?:-[a-z0-9]{1,8})*(?:\s*;\s*q=(0(?:\.[0-9]{0,3})?|1(?:\.0{0,3})?))?$`)

// EPasswordPolicy 定义新密码最小长度与字符类别约束；存量登录只受 bcrypt 72 字节上限约束。
type EPasswordPolicy struct {
	MinLength  int `json:"min_length"`
	MinClasses int `json:"min_classes"`
}

// DefaultPasswordPolicy 返回默认密码策略（至少 12 位，不强制类别数）。
func DefaultPasswordPolicy() EPasswordPolicy {
	return EPasswordPolicy{
		MinLength:  12,
		MinClasses: 0,
	}
}

// Validate 校验密码是否满足长度及新密码复杂度要求。
func (p EPasswordPolicy) Validate(password string, isNew bool) error {
	if password == "" || len(password) > security.MaxBcryptPassLen {
		return newAuthError(http.StatusUnprocessableEntity, CodePasswordInvalid, "密码不能为空且 UTF-8 编码不得超过 72 字节")
	}
	if !isNew {
		return nil
	}
	minLen := p.MinLength
	if minLen <= 0 {
		minLen = 8
	}
	if len([]rune(password)) < minLen {
		return newAuthError(http.StatusUnprocessableEntity, CodePasswordInvalid, fmt.Sprintf("密码需至少%d个字符", minLen))
	}
	if p.MinClasses > 0 {
		classes := 0
		var hasUpper, hasLower, hasDigit, hasOther bool
		for _, r := range password {
			switch {
			case r >= 'A' && r <= 'Z':
				hasUpper = true
			case r >= 'a' && r <= 'z':
				hasLower = true
			case r >= '0' && r <= '9':
				hasDigit = true
			default:
				hasOther = true
			}
		}
		if hasUpper {
			classes++
		}
		if hasLower {
			classes++
		}
		if hasDigit {
			classes++
		}
		if hasOther {
			classes++
		}
		if classes < p.MinClasses {
			return newAuthError(http.StatusUnprocessableEntity, CodePasswordInvalid, fmt.Sprintf("密码需包含至少 %d 类字符", p.MinClasses))
		}
	}
	return nil
}

// EEmailAuthConfig 配置邮箱验证码的 HMAC 密钥、有效期、冷却期、试错次数与域名白名单策略。
type EEmailAuthConfig struct {
	ChallengeSecret     string
	CodeTTLSeconds      int64
	ResendAfterSeconds  int64
	MaxAttempts         int64
	EnforceCommonDomain bool
	DomainPolicy        eapiemail.EDomainPolicy
}

// EAuthLimits 定义认证各操作的数据库固定窗口频控上限。
type EAuthLimits struct {
	SendIP            int64
	SendGlobal        int64
	SendEmail         int64
	WindowSeconds     int64
	VerifyIP          int64
	VerifyEmail       int64
	LoginIP           int64
	LoginIdentity     int64
	ExternalIP        int64
	SensitivePassword int64
}

// DefaultAuthLimits 返回默认认证限流阈值。
func DefaultAuthLimits() EAuthLimits {
	return EAuthLimits{
		SendIP:            50,
		SendGlobal:        1000,
		SendEmail:         10,
		WindowSeconds:     900,
		VerifyIP:          100,
		VerifyEmail:       20,
		LoginIP:           100,
		LoginIdentity:     20,
		ExternalIP:        100,
		SensitivePassword: 20,
	}
}

// EEmailCodeChallenge 返回给客户端的邮箱验证码挑战回执（永不含验证码明文）。
type EEmailCodeChallenge struct {
	ChallengeID string `json:"challenge_id"`
	ExpiresIn   int64  `json:"expires_in"`
	ResendAfter int64  `json:"resend_after"`
	CodeLength  int    `json:"code_length"`
}

// ERuntimeConfig 定义 EAuthRuntime 的装配参数。
type ERuntimeConfig struct {
	AppID          string
	DB             *gorm.DB
	Subjects       SubjectStore
	SessionBackend SessionBackend
	EmailSender    EmailCodeSender
	EmailConfig    *EEmailAuthConfig
	Limits         *EAuthLimits
	PasswordPolicy *EPasswordPolicy
	Providers      map[string]ExternalIdentityProvider
	// Methods 允许启用的认证方式集合，默认 {"email", "username", "external"}。
	Methods []string
	Now     func() time.Time
}

// EAuthRuntime 提供与应用主体和会话后端解耦的统一认证运行时。
// 覆盖邮箱发码/注册/登录/重置密码/换绑邮箱、用户名登录/绑定、第三方 OIDC 登录/绑定/解绑、
// 5 分钟一次性重认证证明（credential_version 绑定）以及注销账号全会话撤销。
type EAuthRuntime struct {
	appID          string
	db             *gorm.DB
	subjects       SubjectStore
	sessionBackend SessionBackend
	emailSender    EmailCodeSender
	emailConfig    *EEmailAuthConfig
	limits         EAuthLimits
	passwordPolicy EPasswordPolicy
	providers      map[string]ExternalIdentityProvider
	methods        map[string]struct{}
	now            func() time.Time
}

// NewAuthRuntime 校验配置并创建 EAuthRuntime 实例。
func NewAuthRuntime(cfg ERuntimeConfig) (*EAuthRuntime, error) {
	if !appIDPattern.MatchString(cfg.AppID) {
		return nil, errors.New("auth: invalid app id")
	}
	if cfg.DB == nil {
		return nil, errors.New("auth: gorm db is required")
	}
	if cfg.Subjects == nil {
		return nil, errors.New("auth: SubjectStore is required")
	}
	if cfg.SessionBackend == nil {
		return nil, errors.New("auth: SessionBackend is required")
	}

	methods := make(map[string]struct{}, 3)
	if len(cfg.Methods) == 0 {
		methods[MethodEmail] = struct{}{}
		methods[MethodUsername] = struct{}{}
		methods[MethodExternal] = struct{}{}
	} else {
		for _, m := range cfg.Methods {
			if m != MethodEmail && m != MethodUsername && m != MethodExternal {
				return nil, fmt.Errorf("auth: unknown authentication method %q", m)
			}
			methods[m] = struct{}{}
		}
	}

	providers := make(map[string]ExternalIdentityProvider, len(cfg.Providers))
	for name, p := range cfg.Providers {
		if name == MethodEmail || name == MethodUsername || name == MethodExternal || !methodPattern.MatchString(name) {
			return nil, fmt.Errorf("auth: invalid provider name %q", name)
		}
		if p == nil {
			return nil, fmt.Errorf("auth: provider %q must not be nil", name)
		}
		providers[name] = p
	}

	var emailCfg *EEmailAuthConfig
	if cfg.EmailConfig != nil {
		copied := *cfg.EmailConfig
		if len(copied.ChallengeSecret) < 32 {
			return nil, errors.New("auth: email challenge secret must be at least 32 bytes")
		}
		if copied.CodeTTLSeconds <= 0 {
			copied.CodeTTLSeconds = 300
		}
		if copied.ResendAfterSeconds <= 0 {
			copied.ResendAfterSeconds = 60
		}
		if copied.MaxAttempts <= 0 {
			copied.MaxAttempts = 5
		}
		emailCfg = &copied
	}

	limits := DefaultAuthLimits()
	if cfg.Limits != nil {
		limits = fillDefaultLimits(*cfg.Limits)
	}

	policy := DefaultPasswordPolicy()
	if cfg.PasswordPolicy != nil {
		policy = *cfg.PasswordPolicy
		if policy.MinLength < 8 || policy.MinLength > security.MaxBcryptPassLen {
			return nil, errors.New("auth: password min_length must be between 8 and 72")
		}
		if policy.MinClasses < 0 || policy.MinClasses > 4 {
			return nil, errors.New("auth: password min_classes must be between 0 and 4")
		}
	}

	nowFn := cfg.Now
	if nowFn == nil {
		nowFn = time.Now
	}

	return &EAuthRuntime{
		appID:          cfg.AppID,
		db:             cfg.DB,
		subjects:       cfg.Subjects,
		sessionBackend: cfg.SessionBackend,
		emailSender:    cfg.EmailSender,
		emailConfig:    emailCfg,
		limits:         limits,
		passwordPolicy: policy,
		providers:      providers,
		methods:        methods,
		now:            nowFn,
	}, nil
}

func fillDefaultLimits(l EAuthLimits) EAuthLimits {
	d := DefaultAuthLimits()
	if l.SendIP <= 0 {
		l.SendIP = d.SendIP
	}
	if l.SendGlobal <= 0 {
		l.SendGlobal = d.SendGlobal
	}
	if l.SendEmail <= 0 {
		l.SendEmail = d.SendEmail
	}
	if l.WindowSeconds <= 0 {
		l.WindowSeconds = d.WindowSeconds
	}
	if l.VerifyIP <= 0 {
		l.VerifyIP = d.VerifyIP
	}
	if l.VerifyEmail <= 0 {
		l.VerifyEmail = d.VerifyEmail
	}
	if l.LoginIP <= 0 {
		l.LoginIP = d.LoginIP
	}
	if l.LoginIdentity <= 0 {
		l.LoginIdentity = d.LoginIdentity
	}
	if l.ExternalIP <= 0 {
		l.ExternalIP = d.ExternalIP
	}
	if l.SensitivePassword <= 0 {
		l.SensitivePassword = d.SensitivePassword
	}
	return l
}

// AppID 返回当前运行时归属的应用标识。
func (r *EAuthRuntime) AppID() string { return r.appID }

// Capabilities 返回公开的能力声明，供前端动态渲染登录入口。
func (r *EAuthRuntime) Capabilities() map[string]any {
	methods := make([]string, 0, len(r.methods))
	for m := range r.methods {
		methods = append(methods, m)
	}
	sort.Strings(methods)

	providerNames := make([]string, 0, len(r.providers))
	if _, ok := r.methods[MethodExternal]; ok {
		for name := range r.providers {
			providerNames = append(providerNames, name)
		}
		sort.Strings(providerNames)
	}

	var resendAfter any
	if _, ok := r.methods[MethodEmail]; ok && r.emailConfig != nil {
		resendAfter = r.emailConfig.ResendAfterSeconds
	}

	return map[string]any{
		"methods":            methods,
		"password_policy":    r.passwordPolicy,
		"email_resend_after": resendAfter,
		"providers":          providerNames,
	}
}

// NormalizeEmail 裁剪空白并转小写校验邮箱格式；不折叠 Gmail 别名以保留用户显式输入的账号标识。
func NormalizeEmail(raw string) (string, error) {
	if len(raw) > 320 {
		return "", newAuthError(http.StatusUnprocessableEntity, CodeEmailInvalid, "邮箱格式无效")
	}
	v := strings.ToLower(strings.TrimSpace(raw))
	if len(v) == 0 || len(v) > 254 || !emailPattern.MatchString(v) {
		return "", newAuthError(http.StatusUnprocessableEntity, CodeEmailInvalid, "邮箱格式无效")
	}
	return v, nil
}

// NormalizeUsername 裁剪空白并转小写，强制 3..64 位 ASCII 登录名规则。
func NormalizeUsername(raw string) (string, error) {
	if len(raw) > 64 {
		return "", newAuthError(http.StatusUnprocessableEntity, CodeUsernameInvalid, "用户名格式无效")
	}
	v := strings.ToLower(strings.TrimSpace(raw))
	if !usernamePattern.MatchString(v) {
		return "", newAuthError(http.StatusUnprocessableEntity, CodeUsernameInvalid, "用户名需为3至64位字母、数字、点、横线或下划线")
	}
	return v, nil
}

// ResolveEmailLanguage 按 Accept-Language 解析邮件语言（中文返回 "zh"，其余一律 "en"）。
func ResolveEmailLanguage(acceptLanguage string) string {
	for _, part := range strings.Split(acceptLanguage, ",") {
		m := acceptLangZhRe.FindStringSubmatch(strings.ToLower(strings.TrimSpace(part)))
		if m == nil {
			continue
		}
		if m[1] == "" {
			return "zh"
		}
		var q float64
		if _, err := fmt.Sscanf(m[1], "%f", &q); err == nil && q > 0 {
			return "zh"
		}
	}
	return "en"
}

// SendEmailCode 发送注册或重置密码验证码。
// 发码前执行 IP/全局/冷却/单邮箱小时频控；开启常用邮箱白名单时注册强制校验 eapi/email.RequireCommonDomain。
// 重置密码挑战会绑定发码时的主体和完整凭据状态哈希，避免事后接管新账号或跨版本使用。
func (r *EAuthRuntime) SendEmailCode(ctx context.Context, rawEmail, purpose, remoteKey, language string) (*EEmailCodeChallenge, error) {
	if purpose != PurposeRegister && purpose != PurposePasswordReset {
		return nil, newAuthError(http.StatusUnprocessableEntity, CodeEmailPurposeInvalid, "验证码用途无效")
	}
	if err := r.requireEmailReady(); err != nil {
		return nil, err
	}
	email, err := NormalizeEmail(rawEmail)
	if err != nil {
		return nil, err
	}
	if purpose == PurposeRegister && r.emailConfig.EnforceCommonDomain {
		if _, err := eapiemail.RequireCommonDomain(email, r.emailConfig.DomainPolicy); err != nil {
			return nil, err
		}
	}
	if remoteKey, err = normalizeRemoteKey(remoteKey); err != nil {
		return nil, err
	}

	var subjectBinding *string
	var versionBinding *string
	if purpose == PurposePasswordReset {
		err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
			var ident EAuthIdentifier
			qErr := tx.Where("app_id = ? AND kind = ? AND value = ? AND verified = ?",
				r.appID, IdentityKindEmail, email, true).First(&ident).Error
			if errors.Is(qErr, gorm.ErrRecordNotFound) {
				return nil
			}
			if qErr != nil {
				return qErr
			}
			if err := r.subjects.AdmitSubject(ctx, tx, ident.Subject, ""); err != nil {
				return err
			}
			ver, err := r.credentialStateInTx(ctx, tx, ident.Subject)
			if err != nil {
				return err
			}
			s := ident.Subject
			subjectBinding = &s
			versionBinding = &ver
			return nil
		})
		if err != nil {
			return nil, err
		}
	}

	return r.sendEmailCodeInternal(ctx, email, purpose, remoteKey, normalizeLanguage(language), subjectBinding, versionBinding)
}

// SendEmailUpdateCode 验证当前会话主体与一次性重认证证明后，向目标新邮箱发送换绑验证码。
func (r *EAuthRuntime) SendEmailUpdateCode(
	ctx context.Context,
	principal EAuthPrincipal,
	newRawEmail string,
	reauth EVerifiedIdentity,
	remoteKey, language string,
) (*EEmailCodeChallenge, error) {
	if err := r.requireEmailReady(); err != nil {
		return nil, err
	}
	if _, ok := r.subjects.(EmailSubjectUpdater); !ok {
		return nil, newAuthError(http.StatusServiceUnavailable, CodeEmailUpdateNotConfig, "邮箱变更尚未配置")
	}
	email, err := NormalizeEmail(newRawEmail)
	if err != nil {
		return nil, err
	}
	if r.emailConfig.EnforceCommonDomain {
		if _, err := eapiemail.RequireCommonDomain(email, r.emailConfig.DomainPolicy); err != nil {
			return nil, err
		}
	}
	if remoteKey, err = normalizeRemoteKey(remoteKey); err != nil {
		return nil, err
	}

	var version string
	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}
		if err := r.consumeProofInTx(ctx, tx, reauth, AuthPurposeEmailUpdate, principal.Subject); err != nil {
			return err
		}
		v, err := r.credentialStateInTx(ctx, tx, principal.Subject)
		if err != nil {
			return err
		}
		version = v
		return nil
	})
	if err != nil {
		return nil, err
	}

	subj := principal.Subject
	return r.sendEmailCodeInternal(ctx, email, PurposeEmailUpdate, remoteKey, normalizeLanguage(language), &subj, &version)
}

// UpdateEmail 校验换绑邮箱验证码与凭据版本后，同事务更新邮箱标识、可选密码、业务主体邮箱、撤销全部旧会话并签发新会话。
func (r *EAuthRuntime) UpdateEmail(
	ctx context.Context,
	principal EAuthPrincipal,
	newRawEmail, code, challengeID string,
	newPassword *string,
	remoteKey, admissionProof string,
) (*ESessionTokens, error) {
	if err := r.requireEmailReady(); err != nil {
		return nil, err
	}
	updater, ok := r.subjects.(EmailSubjectUpdater)
	if !ok {
		return nil, newAuthError(http.StatusServiceUnavailable, CodeEmailUpdateNotConfig, "邮箱变更尚未配置")
	}
	email, err := NormalizeEmail(newRawEmail)
	if err != nil {
		return nil, err
	}
	if err := validateCodeAndChallengeID(code, challengeID); err != nil {
		return nil, err
	}
	if remoteKey, err = normalizeRemoteKey(remoteKey); err != nil {
		return nil, err
	}

	var hashed string
	if newPassword != nil {
		if err := r.passwordPolicy.Validate(*newPassword, true); err != nil {
			return nil, err
		}
		hashed, err = security.HashPassword(*newPassword)
		if err != nil {
			return nil, err
		}
	}

	if err := r.recordCodeAttempt(ctx, email, PurposeEmailUpdate, code, challengeID, remoteKey); err != nil {
		return nil, err
	}

	var tokens *ESessionTokens
	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}
		if err := r.subjects.AdmitSubject(ctx, tx, principal.Subject, admissionProof); err != nil {
			return err
		}

		var ch EAuthEmailChallenge
		if err := tx.Where("app_id = ? AND id = ? AND subject = ?", r.appID, challengeID, principal.Subject).
			First(&ch).Error; err != nil {
			return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
		}
		state, err := r.credentialStateInTx(ctx, tx, principal.Subject)
		if err != nil {
			return err
		}
		if ch.CredentialVersion == nil || *ch.CredentialVersion != state {
			return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
		}

		var existingPwd EAuthPasswordCredential
		hasPwd := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).First(&existingPwd).Error == nil
		if !hasPwd && hashed == "" {
			return newAuthError(http.StatusUnprocessableEntity, CodePasswordRequired, "首次添加邮箱登录必须设置密码")
		}

		if err := r.consumeCodeInTx(ctx, tx, email, PurposeEmailUpdate, code, challengeID); err != nil {
			return err
		}

		var prevIdent EAuthIdentifier
		var prevEmail string
		if err := tx.Where("app_id = ? AND subject = ? AND kind = ?", r.appID, principal.Subject, IdentityKindEmail).
			First(&prevIdent).Error; err == nil {
			prevEmail = prevIdent.Value
		}

		if err := tx.Where("app_id = ? AND subject = ? AND kind = ?", r.appID, principal.Subject, IdentityKindEmail).
			Delete(&EAuthIdentifier{}).Error; err != nil {
			return err
		}
		if err := tx.Create(&EAuthIdentifier{
			AppID:    r.appID,
			Kind:     IdentityKindEmail,
			Value:    email,
			Subject:  principal.Subject,
			Verified: true,
		}).Error; err != nil {
			if isUniqueConstraintError(err) {
				return newAuthError(http.StatusConflict, CodeIdentityAlreadyBound, "登录标识已绑定")
			}
			return err
		}

		now := r.now().Unix()
		if !hasPwd {
			if err := tx.Create(&EAuthPasswordCredential{
				AppID:        r.appID,
				Subject:      principal.Subject,
				PasswordHash: hashed,
				UpdatedAt:    now,
			}).Error; err != nil {
				return err
			}
		} else if hashed != "" {
			if err := tx.Model(&EAuthPasswordCredential{}).
				Where("app_id = ? AND subject = ?", r.appID, principal.Subject).
				Updates(map[string]any{"password_hash": hashed, "updated_at": now}).Error; err != nil {
				return err
			}
		}

		if err := updater.UpdateSubjectEmail(ctx, tx, principal.Subject, email); err != nil {
			return err
		}
		if err := r.bumpCredentialVersionInTx(ctx, tx, principal.Subject, prevEmail); err != nil {
			return err
		}
		if err := r.sessionBackend.RevokeSubject(ctx, tx, principal.Subject); err != nil {
			return err
		}

		identity := EVerifiedIdentity{
			AppID:   r.appID,
			Subject: principal.Subject,
			Method:  MethodEmail,
			Purpose: AuthPurposeLogin,
		}
		issued, err := r.sessionBackend.Issue(ctx, tx, identity, principal.DeviceID)
		if err != nil {
			return err
		}
		tokens = issued
		return nil
	})
	if err != nil {
		return nil, err
	}
	return tokens, nil
}

// RegisterEmail 核销注册验证码、调用 SubjectStore 建号、写入邮箱标识与密码哈希并在同事务签发首个会话。
func (r *EAuthRuntime) RegisterEmail(
	ctx context.Context,
	rawEmail, password, code, challengeID string,
	deviceID *string,
	remoteKey, admissionProof string,
) (*ESessionTokens, error) {
	if err := r.requireEmailReady(); err != nil {
		return nil, err
	}
	email, err := NormalizeEmail(rawEmail)
	if err != nil {
		return nil, err
	}
	if err := r.passwordPolicy.Validate(password, true); err != nil {
		return nil, err
	}
	if err := validateCodeAndChallengeID(code, challengeID); err != nil {
		return nil, err
	}
	if remoteKey, err = normalizeRemoteKey(remoteKey); err != nil {
		return nil, err
	}
	if err := r.recordCodeAttempt(ctx, email, PurposeRegister, code, challengeID, remoteKey); err != nil {
		return nil, err
	}

	hashed, err := security.HashPassword(password)
	if err != nil {
		return nil, err
	}

	var tokens *ESessionTokens
	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.consumeCodeInTx(ctx, tx, email, PurposeRegister, code, challengeID); err != nil {
			return err
		}
		subject, err := r.subjects.EnsureSubject(ctx, tx, ESubjectRegistration{
			Method: MethodEmail,
			Email:  email,
		})
		if err != nil {
			return err
		}
		if err := r.subjects.AdmitSubject(ctx, tx, subject, admissionProof); err != nil {
			return err
		}
		if err := tx.Create(&EAuthIdentifier{
			AppID:    r.appID,
			Kind:     IdentityKindEmail,
			Value:    email,
			Subject:  subject,
			Verified: true,
		}).Error; err != nil {
			if isUniqueConstraintError(err) {
				return newAuthError(http.StatusConflict, CodeIdentityAlreadyBound, "登录标识已绑定")
			}
			return err
		}
		if err := tx.Create(&EAuthPasswordCredential{
			AppID:        r.appID,
			Subject:      subject,
			PasswordHash: hashed,
			UpdatedAt:    r.now().Unix(),
		}).Error; err != nil {
			return err
		}

		verified, err := r.newProofInTx(ctx, tx, subject, MethodEmail, AuthPurposeLogin, email, hashed, nil)
		if err != nil {
			return err
		}
		if err := r.consumeProofInTx(ctx, tx, *verified, AuthPurposeLogin, subject); err != nil {
			return err
		}
		issued, err := r.sessionBackend.Issue(ctx, tx, *verified, deviceID)
		if err != nil {
			return err
		}
		tokens = issued
		return nil
	})
	if err != nil {
		return nil, err
	}
	return tokens, nil
}

// Authenticate 执行身份认证并生成 5 分钟一次性重认证证明（不签发会话）。
// method 支持 "email"、"username" 或已注册的第三方 provider 名称；purpose 支持 login/bind/unlink/email_update。
func (r *EAuthRuntime) Authenticate(
	ctx context.Context,
	method, identifier, password, credential, remoteKey, purpose string,
) (*EVerifiedIdentity, error) {
	if err := r.requireMethod(method); err != nil {
		return nil, err
	}
	if !isValidAuthPurpose(purpose) {
		return nil, newAuthError(http.StatusUnprocessableEntity, CodeAuthPurposeInvalid, "认证用途无效")
	}
	var err error
	if remoteKey, err = normalizeRemoteKey(remoteKey); err != nil {
		return nil, err
	}

	if method == MethodEmail || method == MethodUsername {
		return r.authenticatePassword(ctx, method, identifier, password, remoteKey, purpose, nil)
	}

	if err := r.checkRateLimit(ctx, "external-ip", remoteKey, r.limits.ExternalIP, r.limits.WindowSeconds); err != nil {
		return nil, err
	}
	ext, err := r.verifyExternal(ctx, method, credential)
	if err != nil {
		return nil, err
	}

	var verified *EVerifiedIdentity
	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		v, err := r.resolveExternalInTx(ctx, tx, method, *ext, purpose)
		if err != nil {
			return err
		}
		verified = v
		return nil
	})
	if err != nil {
		return nil, err
	}
	return verified, nil
}

// Login 统一登录入口（支持邮箱密码、用户名密码与第三方 OIDC），同事务核销登录证明、执行准入并签发会话。
func (r *EAuthRuntime) Login(
	ctx context.Context,
	method, identifier, password, credential string,
	deviceID *string,
	remoteKey, admissionProof string,
) (*ESessionTokens, error) {
	if err := r.requireMethod(method); err != nil {
		return nil, err
	}
	var err error
	if remoteKey, err = normalizeRemoteKey(remoteKey); err != nil {
		return nil, err
	}

	if method == MethodEmail || method == MethodUsername {
		var tokens *ESessionTokens
		_, err := r.authenticatePassword(ctx, method, identifier, password, remoteKey, AuthPurposeLogin, func(tx *gorm.DB, verified EVerifiedIdentity) error {
			if err := r.subjects.AdmitSubject(ctx, tx, verified.Subject, admissionProof); err != nil {
				return err
			}
			if err := r.consumeProofInTx(ctx, tx, verified, AuthPurposeLogin, verified.Subject); err != nil {
				return err
			}
			issued, err := r.sessionBackend.Issue(ctx, tx, verified, deviceID)
			if err != nil {
				return err
			}
			tokens = issued
			return nil
		})
		if err != nil {
			return nil, err
		}
		return tokens, nil
	}

	if err := r.checkRateLimit(ctx, "external-ip", remoteKey, r.limits.ExternalIP, r.limits.WindowSeconds); err != nil {
		return nil, err
	}
	ext, err := r.verifyExternal(ctx, method, credential)
	if err != nil {
		return nil, err
	}

	var tokens *ESessionTokens
	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		verified, err := r.resolveExternalInTx(ctx, tx, method, *ext, AuthPurposeLogin)
		if err != nil {
			return err
		}
		if err := r.subjects.AdmitSubject(ctx, tx, verified.Subject, admissionProof); err != nil {
			return err
		}
		if err := r.consumeProofInTx(ctx, tx, *verified, AuthPurposeLogin, verified.Subject); err != nil {
			return err
		}
		issued, err := r.sessionBackend.Issue(ctx, tx, *verified, deviceID)
		if err != nil {
			return err
		}
		tokens = issued
		return nil
	})
	if err != nil {
		return nil, err
	}
	return tokens, nil
}

// ResetPassword 核销重置密码验证码并校验发码时凭据版本，同事务更新密码、递增 credential_version、
// 销毁所有未消费证明与挑战并撤销该主体的全部旧会话。
func (r *EAuthRuntime) ResetPassword(ctx context.Context, rawEmail, newPassword, code, challengeID, remoteKey string) error {
	if err := r.requireEmailReady(); err != nil {
		return err
	}
	email, err := NormalizeEmail(rawEmail)
	if err != nil {
		return err
	}
	if err := r.passwordPolicy.Validate(newPassword, true); err != nil {
		return err
	}
	if err := validateCodeAndChallengeID(code, challengeID); err != nil {
		return err
	}
	if remoteKey, err = normalizeRemoteKey(remoteKey); err != nil {
		return err
	}
	if err := r.recordCodeAttempt(ctx, email, PurposePasswordReset, code, challengeID, remoteKey); err != nil {
		return err
	}

	hashed, err := security.HashPassword(newPassword)
	if err != nil {
		return err
	}

	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var ident EAuthIdentifier
		if err := tx.Where("app_id = ? AND kind = ? AND value = ? AND verified = ?",
			r.appID, IdentityKindEmail, email, true).First(&ident).Error; err != nil {
			return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
		}
		if err := r.subjects.AdmitSubject(ctx, tx, ident.Subject, ""); err != nil {
			return err
		}

		var ch EAuthEmailChallenge
		if err := tx.Where("app_id = ? AND id = ? AND subject = ?", r.appID, challengeID, ident.Subject).
			First(&ch).Error; err != nil {
			return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
		}
		state, err := r.credentialStateInTx(ctx, tx, ident.Subject)
		if err != nil {
			return err
		}
		if ch.CredentialVersion == nil || *ch.CredentialVersion != state {
			return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
		}

		if err := r.consumeCodeInTx(ctx, tx, email, PurposePasswordReset, code, challengeID); err != nil {
			return err
		}

		res := tx.Model(&EAuthPasswordCredential{}).
			Where("app_id = ? AND subject = ?", r.appID, ident.Subject).
			Updates(map[string]any{"password_hash": hashed, "updated_at": r.now().Unix()})
		if res.Error != nil {
			return res.Error
		}
		if res.RowsAffected != 1 {
			return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
		}

		if err := r.bumpCredentialVersionInTx(ctx, tx, ident.Subject, ""); err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, ident.Subject).Delete(&EAuthProof{}).Error; err != nil {
			return err
		}
		return r.sessionBackend.RevokeSubject(ctx, tx, ident.Subject)
	})
}

// ChangePassword 校验当前旧密码后原子更新密码哈希，递增 credential_version 并撤销全部旧会话。
func (r *EAuthRuntime) ChangePassword(ctx context.Context, principal EAuthPrincipal, oldPassword, newPassword string) error {
	_, emailOK := r.methods[MethodEmail]
	_, userOK := r.methods[MethodUsername]
	if !emailOK && !userOK {
		return newAuthError(http.StatusForbidden, CodeAuthMethodDisabled, "认证方式未启用")
	}
	if err := r.passwordPolicy.Validate(newPassword, true); err != nil {
		return err
	}
	oldHash, err := r.provePassword(ctx, principal.Subject, oldPassword)
	if err != nil {
		return err
	}
	newHash, err := security.HashPassword(newPassword)
	if err != nil {
		return err
	}

	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}
		res := tx.Model(&EAuthPasswordCredential{}).
			Where("app_id = ? AND subject = ? AND password_hash = ?", r.appID, principal.Subject, oldHash).
			Updates(map[string]any{"password_hash": newHash, "updated_at": r.now().Unix()})
		if res.Error != nil {
			return res.Error
		}
		if res.RowsAffected != 1 {
			return newAuthError(http.StatusUnauthorized, CodeCredentialsInvalid, "登录标识或密码错误")
		}
		if err := r.bumpCredentialVersionInTx(ctx, tx, principal.Subject, ""); err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Delete(&EAuthProof{}).Error; err != nil {
			return err
		}
		return r.sessionBackend.RevokeSubject(ctx, tx, principal.Subject)
	})
}

// BindUsername 证明当前密码后为当前主体绑定唯一登录名。
func (r *EAuthRuntime) BindUsername(ctx context.Context, principal EAuthPrincipal, rawUsername, password string) error {
	if err := r.requireMethod(MethodUsername); err != nil {
		return err
	}
	username, err := NormalizeUsername(rawUsername)
	if err != nil {
		return err
	}
	oldHash, err := r.provePassword(ctx, principal.Subject, password)
	if err != nil {
		return err
	}

	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}
		var pwd EAuthPasswordCredential
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).First(&pwd).Error; err != nil || pwd.PasswordHash != oldHash {
			return newAuthError(http.StatusUnauthorized, CodeCredentialsInvalid, "登录标识或密码错误")
		}
		if err := tx.Create(&EAuthIdentifier{
			AppID:    r.appID,
			Kind:     IdentityKindUsername,
			Value:    username,
			Subject:  principal.Subject,
			Verified: true,
		}).Error; err != nil {
			if isUniqueConstraintError(err) {
				return newAuthError(http.StatusConflict, CodeIdentityAlreadyBound, "登录标识已绑定")
			}
			return err
		}
		return r.bumpCredentialVersionInTx(ctx, tx, principal.Subject, "")
	})
}

// BindExternal 消费一次性 bind 重认证证明后，将已验签第三方 OIDC 身份绑定到当前主体。
func (r *EAuthRuntime) BindExternal(ctx context.Context, principal EAuthPrincipal, provider, credential string, reauth EVerifiedIdentity) error {
	ext, err := r.verifyExternal(ctx, provider, credential)
	if err != nil {
		return err
	}
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}
		if err := r.consumeProofInTx(ctx, tx, reauth, AuthPurposeBind, principal.Subject); err != nil {
			return err
		}
		row := EAuthExternalIdentity{
			AppID:           r.appID,
			Provider:        provider,
			Issuer:          ext.Issuer,
			ExternalSubject: ext.Subject,
			Subject:         principal.Subject,
			Generation:      uuid.NewString(),
		}
		if err := tx.Create(&row).Error; err != nil {
			if isUniqueConstraintError(err) {
				return newAuthError(http.StatusConflict, CodeIdentityAlreadyBound, "外部身份已绑定")
			}
			return err
		}
		return r.bumpCredentialVersionInTx(ctx, tx, principal.Subject, "")
	})
}

// UnlinkIdentity 校验剩余可用登录方式至少保留一种且消费 unlink 重认证证明后移除指定身份。
// kind 为 "email"、"username" 或第三方 provider 名（此时 issuer 必填）。
func (r *EAuthRuntime) UnlinkIdentity(ctx context.Context, principal EAuthPrincipal, kind, value, issuer string, reauth EVerifiedIdentity) error {
	if err := r.requireMethod(kind); err != nil {
		return err
	}

	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}

		var hasPwd int64
		if err := tx.Model(&EAuthPasswordCredential{}).
			Where("app_id = ? AND subject = ?", r.appID, principal.Subject).
			Count(&hasPwd).Error; err != nil {
			return err
		}
		var idents []EAuthIdentifier
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Find(&idents).Error; err != nil {
			return err
		}
		var externals []EAuthExternalIdentity
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Find(&externals).Error; err != nil {
			return err
		}

		if kind == IdentityKindEmail || kind == IdentityKindUsername {
			var norm string
			var err error
			if kind == IdentityKindEmail {
				norm, err = NormalizeEmail(value)
			} else {
				norm, err = NormalizeUsername(value)
			}
			if err != nil {
				return err
			}

			found := false
			usable := 0
			for _, id := range idents {
				if id.Kind == kind && id.Value == norm {
					found = true
					continue
				}
				if _, enabled := r.methods[id.Kind]; hasPwd > 0 && id.Verified && enabled {
					usable++
				}
			}
			if _, extEnabled := r.methods[MethodExternal]; extEnabled {
				for _, e := range externals {
					if _, ok := r.providers[e.Provider]; ok {
						usable++
					}
				}
			}
			if !found {
				return newAuthError(http.StatusNotFound, CodeIdentityNotFound, "登录标识不存在")
			}
			if usable == 0 {
				return newAuthError(http.StatusConflict, CodeLastCredential, "不能移除最后一种可用登录方式")
			}
			if err := r.consumeProofInTx(ctx, tx, reauth, AuthPurposeUnlink, principal.Subject); err != nil {
				return err
			}
			if err := tx.Where("app_id = ? AND subject = ? AND kind = ? AND value = ?",
				r.appID, principal.Subject, kind, norm).Delete(&EAuthIdentifier{}).Error; err != nil {
				return err
			}
			return r.bumpCredentialVersionInTx(ctx, tx, principal.Subject, "")
		}

		if len(value) == 0 || len(value) > 255 || len(issuer) == 0 || len(issuer) > 512 {
			return newAuthError(http.StatusUnprocessableEntity, CodeInputInvalid, "外部身份参数无效")
		}

		found := false
		usable := 0
		for _, id := range idents {
			if _, enabled := r.methods[id.Kind]; hasPwd > 0 && id.Verified && enabled {
				usable++
			}
		}
		if _, extEnabled := r.methods[MethodExternal]; extEnabled {
			for _, e := range externals {
				if e.Provider == kind && e.Issuer == issuer && e.ExternalSubject == value {
					found = true
					continue
				}
				if _, ok := r.providers[e.Provider]; ok {
					usable++
				}
			}
		}
		if !found {
			return newAuthError(http.StatusNotFound, CodeIdentityNotFound, "登录标识不存在")
		}
		if usable == 0 {
			return newAuthError(http.StatusConflict, CodeLastCredential, "不能移除最后一种可用登录方式")
		}
		if err := r.consumeProofInTx(ctx, tx, reauth, AuthPurposeUnlink, principal.Subject); err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ? AND provider = ? AND issuer = ? AND external_subject = ?",
			r.appID, principal.Subject, kind, issuer, value).Delete(&EAuthExternalIdentity{}).Error; err != nil {
			return err
		}
		return r.bumpCredentialVersionInTx(ctx, tx, principal.Subject, "")
	})
}

// ListIdentities 列出当前主体已绑定且当前启用的全部登录方式，按类型与值稳定排序。
func (r *EAuthRuntime) ListIdentities(ctx context.Context, principal EAuthPrincipal) ([]ELoginIdentity, error) {
	result := make([]ELoginIdentity, 0)
	err := r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}

		var hasPwd int64
		if err := tx.Model(&EAuthPasswordCredential{}).
			Where("app_id = ? AND subject = ?", r.appID, principal.Subject).
			Count(&hasPwd).Error; err != nil {
			return err
		}
		if hasPwd > 0 {
			var idents []EAuthIdentifier
			if err := tx.Where("app_id = ? AND subject = ? AND verified = ?", r.appID, principal.Subject, true).
				Find(&idents).Error; err != nil {
				return err
			}
			for _, id := range idents {
				if _, enabled := r.methods[id.Kind]; enabled {
					result = append(result, ELoginIdentity{Kind: id.Kind, Value: id.Value})
				}
			}
		}

		if _, extEnabled := r.methods[MethodExternal]; extEnabled {
			var externals []EAuthExternalIdentity
			if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Find(&externals).Error; err != nil {
				return err
			}
			for _, e := range externals {
				if _, ok := r.providers[e.Provider]; ok {
					result = append(result, ELoginIdentity{
						Kind:     IdentityKindExternal,
						Value:    e.ExternalSubject,
						Provider: e.Provider,
						Issuer:   e.Issuer,
					})
				}
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	sort.Slice(result, func(i, j int) bool {
		if result[i].Kind != result[j].Kind {
			return result[i].Kind < result[j].Kind
		}
		if result[i].Provider != result[j].Provider {
			return result[i].Provider < result[j].Provider
		}
		if result[i].Issuer != result[j].Issuer {
			return result[i].Issuer < result[j].Issuer
		}
		return result[i].Value < result[j].Value
	})
	return result, nil
}

// Verify 验证 Access Token 并检查认证方式是否启用以及业务主体是否仍处于准入活跃状态。
func (r *EAuthRuntime) Verify(ctx context.Context, accessToken string) (*EAuthPrincipal, error) {
	principal, err := r.sessionBackend.Verify(ctx, accessToken)
	if err != nil {
		return nil, err
	}
	if err := r.requireMethod(principal.Method); err != nil {
		return nil, err
	}
	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		return r.verifyPrincipalInTx(ctx, tx, *principal)
	})
	if err != nil {
		return nil, err
	}
	return principal, nil
}

// Refresh 刷新会话令牌；在轮换提交前同事务检查主体准入与方式启用，失败时回滚不消费旧 refresh。
func (r *EAuthRuntime) Refresh(ctx context.Context, refreshToken, admissionProof string) (*ESessionTokens, error) {
	return r.sessionBackend.Refresh(ctx, refreshToken, func(ctx context.Context, tx *gorm.DB, principal EAuthPrincipal) error {
		if err := r.requireMethod(principal.Method); err != nil {
			return err
		}
		if principal.AppID != r.appID {
			return newAuthError(http.StatusUnauthorized, CodeAuthAppMismatch, "认证应用不匹配")
		}
		return r.subjects.AdmitSubject(ctx, tx, principal.Subject, admissionProof)
	})
}

// Logout 撤销当前主体的单条会话。
func (r *EAuthRuntime) Logout(ctx context.Context, principal EAuthPrincipal) error {
	if principal.AppID != r.appID {
		return newAuthError(http.StatusUnauthorized, CodeAuthAppMismatch, "认证应用不匹配")
	}
	return r.sessionBackend.Revoke(ctx, principal)
}

// DeleteAccount 同事务撤销主体全部会话、删除全部认证凭据与挑战，并调用宿主 cleanup 回调清理业务数据。
func (r *EAuthRuntime) DeleteAccount(ctx context.Context, principal EAuthPrincipal, cleanup func(ctx context.Context, tx *gorm.DB, subject string) error) error {
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}
		var emails []string
		if err := tx.Model(&EAuthIdentifier{}).
			Where("app_id = ? AND subject = ? AND kind = ?", r.appID, principal.Subject, IdentityKindEmail).
			Pluck("value", &emails).Error; err != nil {
			return err
		}

		if err := r.sessionBackend.RevokeSubject(ctx, tx, principal.Subject); err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Delete(&EAuthIdentifier{}).Error; err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Delete(&EAuthPasswordCredential{}).Error; err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Delete(&EAuthExternalIdentity{}).Error; err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Delete(&EAuthProof{}).Error; err != nil {
			return err
		}
		if err := tx.Where("app_id = ? AND subject = ?", r.appID, principal.Subject).Delete(&EAuthCredentialVersion{}).Error; err != nil {
			return err
		}

		chQuery := tx.Where("app_id = ?", r.appID)
		if len(emails) > 0 {
			chQuery = chQuery.Where("subject = ? OR email IN ?", principal.Subject, emails)
		} else {
			chQuery = chQuery.Where("subject = ?", principal.Subject)
		}
		if err := chQuery.Delete(&EAuthEmailChallenge{}).Error; err != nil {
			return err
		}

		if cleanup != nil {
			return cleanup(ctx, tx, principal.Subject)
		}
		return nil
	})
}

// --- 内部核心辅助方法 ---

func (r *EAuthRuntime) requireMethod(method string) error {
	group := method
	if method != MethodEmail && method != MethodUsername {
		group = MethodExternal
	}
	if _, enabled := r.methods[group]; !enabled {
		return newAuthError(http.StatusForbidden, CodeAuthMethodDisabled, "认证方式未启用")
	}
	if group == MethodExternal {
		if _, ok := r.providers[method]; !ok {
			return newAuthError(http.StatusForbidden, CodeAuthMethodDisabled, "认证方式未启用")
		}
	}
	return nil
}

func (r *EAuthRuntime) requireEmailReady() error {
	if err := r.requireMethod(MethodEmail); err != nil {
		return err
	}
	if r.emailSender == nil || r.emailConfig == nil {
		return newAuthError(http.StatusServiceUnavailable, CodeEmailNotConfigured, "邮箱认证尚未配置")
	}
	return nil
}

func (r *EAuthRuntime) verifyPrincipalInTx(ctx context.Context, tx *gorm.DB, principal EAuthPrincipal) error {
	if principal.AppID != r.appID {
		return newAuthError(http.StatusUnauthorized, CodeAuthAppMismatch, "认证应用不匹配")
	}
	if !subjectPattern.MatchString(principal.Subject) {
		return newAuthError(http.StatusUnauthorized, CodeAccountUnavailable, "账户不可用")
	}
	return r.subjects.AdmitSubject(ctx, tx, principal.Subject, "")
}

func (r *EAuthRuntime) authenticatePassword(
	ctx context.Context,
	method, identifier, password, remoteKey, purpose string,
	afterVerify func(tx *gorm.DB, verified EVerifiedIdentity) error,
) (*EVerifiedIdentity, error) {
	var value string
	var err error
	if method == MethodEmail {
		value, err = NormalizeEmail(identifier)
	} else {
		value, err = NormalizeUsername(identifier)
	}
	if err != nil {
		return nil, err
	}
	if err := r.passwordPolicy.Validate(password, false); err != nil {
		return nil, err
	}

	if err := r.checkRateLimit(ctx, "login-ip", remoteKey, r.limits.LoginIP, r.limits.WindowSeconds); err != nil {
		return nil, err
	}
	if err := r.checkRateLimit(ctx, "login-identity:"+method, value, r.limits.LoginIdentity, r.limits.WindowSeconds); err != nil {
		return nil, err
	}

	type credRow struct {
		Subject      string
		PasswordHash string
	}
	var row credRow
	found := false
	err = r.db.WithContext(ctx).
		Table("auth_runtime_identifiers AS i").
		Select("i.subject, p.password_hash").
		Joins("JOIN auth_runtime_password_credentials AS p ON i.app_id = p.app_id AND i.subject = p.subject").
		Where("i.app_id = ? AND i.kind = ? AND i.value = ? AND i.verified = ?", r.appID, method, value, true).
		Take(&row).Error
	if err == nil {
		found = true
	} else if !errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, err
	}

	hashToCheck := dummyBcryptHash
	if found {
		hashToCheck = row.PasswordHash
	}
	if !security.VerifyPassword(password, hashToCheck) || !found {
		return nil, newAuthError(http.StatusUnauthorized, CodeCredentialsInvalid, "登录标识或密码错误")
	}

	var verified *EVerifiedIdentity
	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := r.subjects.AdmitSubject(ctx, tx, row.Subject, ""); err != nil {
			return err
		}
		// 事务内复核密码哈希未被并发修改。
		var current credRow
		if err := tx.Table("auth_runtime_identifiers AS i").
			Select("i.subject, p.password_hash").
			Joins("JOIN auth_runtime_password_credentials AS p ON i.app_id = p.app_id AND i.subject = p.subject").
			Where("i.app_id = ? AND i.kind = ? AND i.value = ? AND i.verified = ?", r.appID, method, value, true).
			Take(&current).Error; err != nil || current.Subject != row.Subject || current.PasswordHash != row.PasswordHash {
			return newAuthError(http.StatusUnauthorized, CodeCredentialsInvalid, "登录标识或密码错误")
		}
		v, err := r.newProofInTx(ctx, tx, row.Subject, method, purpose, value, row.PasswordHash, nil)
		if err != nil {
			return err
		}
		verified = v
		if afterVerify != nil {
			return afterVerify(tx, *v)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return verified, nil
}

func (r *EAuthRuntime) provePassword(ctx context.Context, subject, password string) (string, error) {
	if err := r.passwordPolicy.Validate(password, false); err != nil {
		return "", err
	}
	if err := r.checkRateLimit(ctx, "sensitive-password", subject, r.limits.SensitivePassword, r.limits.WindowSeconds); err != nil {
		return "", err
	}
	var pwd EAuthPasswordCredential
	err := r.db.WithContext(ctx).Where("app_id = ? AND subject = ?", r.appID, subject).First(&pwd).Error
	found := err == nil
	if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return "", err
	}
	hashToCheck := dummyBcryptHash
	if found {
		hashToCheck = pwd.PasswordHash
	}
	if !security.VerifyPassword(password, hashToCheck) || !found {
		return "", newAuthError(http.StatusUnauthorized, CodeCredentialsInvalid, "登录标识或密码错误")
	}
	return pwd.PasswordHash, nil
}

func (r *EAuthRuntime) verifyExternal(ctx context.Context, provider, credential string) (*EExternalIdentity, error) {
	if err := r.requireMethod(provider); err != nil {
		return nil, err
	}
	if len(credential) == 0 || len(credential) > 16384 {
		return nil, newAuthError(http.StatusUnauthorized, CodeExternalTokenInvalid, "外部凭据无效")
	}
	ext, err := r.providers[provider].Verify(ctx, credential)
	if err != nil {
		return nil, err
	}
	if ext == nil {
		return nil, newAuthError(http.StatusUnauthorized, CodeExternalIdentityInvalid, "外部身份无效")
	}
	if err := ext.Validate(); err != nil {
		return nil, err
	}
	return ext, nil
}

func (r *EAuthRuntime) resolveExternalInTx(ctx context.Context, tx *gorm.DB, provider string, ext EExternalIdentity, purpose string) (*EVerifiedIdentity, error) {
	var linked EAuthExternalIdentity
	err := tx.Where("app_id = ? AND provider = ? AND issuer = ? AND external_subject = ?",
		r.appID, provider, ext.Issuer, ext.Subject).First(&linked).Error

	var subject, generation string
	if errors.Is(err, gorm.ErrRecordNotFound) {
		if purpose != AuthPurposeLogin {
			return nil, newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "重新认证身份无效")
		}
		extCopy := ext
		subject, err = r.subjects.EnsureSubject(ctx, tx, ESubjectRegistration{
			Method:           provider,
			Email:            ext.Email,
			ExternalIdentity: &extCopy,
		})
		if err != nil {
			return nil, err
		}
		generation = uuid.NewString()
		if err := tx.Create(&EAuthExternalIdentity{
			AppID:           r.appID,
			Provider:        provider,
			Issuer:          ext.Issuer,
			ExternalSubject: ext.Subject,
			Subject:         subject,
			Generation:      generation,
		}).Error; err != nil {
			if isUniqueConstraintError(err) {
				return nil, newAuthError(http.StatusConflict, CodeIdentityConflict, "外部身份关联冲突")
			}
			return nil, err
		}
	} else if err != nil {
		return nil, err
	} else {
		subject = linked.Subject
		generation = linked.Generation
	}

	if err := r.subjects.AdmitSubject(ctx, tx, subject, ""); err != nil {
		return nil, err
	}
	issuer := ext.Issuer
	return r.newProofInTx(ctx, tx, subject, provider, purpose, ext.Subject, generation, &issuer)
}

func (r *EAuthRuntime) newProofInTx(
	ctx context.Context,
	tx *gorm.DB,
	subject, method, purpose, credValue, rawVersion string,
	issuer *string,
) (*EVerifiedIdentity, error) {
	now := r.now().Unix()
	if err := tx.WithContext(ctx).Where("app_id = ? AND expires_at <= ?", r.appID, now).Delete(&EAuthProof{}).Error; err != nil {
		return nil, err
	}
	var outstanding int64
	if err := tx.WithContext(ctx).Model(&EAuthProof{}).
		Where("app_id = ? AND subject = ? AND consumed_at IS NULL", r.appID, subject).
		Count(&outstanding).Error; err != nil {
		return nil, err
	}
	if outstanding >= 32 {
		return nil, newAuthError(http.StatusTooManyRequests, CodeAuthRateLimited, "操作过于频繁，请稍后重试")
	}

	credState, err := r.credentialVersionDigestInTx(ctx, tx, subject, rawVersion)
	if err != nil {
		return nil, err
	}
	proofID := uuid.NewString()
	proof := EAuthProof{
		AppID:             r.appID,
		ID:                proofID,
		Subject:           subject,
		Method:            method,
		Purpose:           purpose,
		CredentialValue:   credValue,
		Issuer:            issuer,
		CredentialVersion: credState,
		CreatedAt:         now,
		ExpiresAt:         now + 300,
	}
	if err := tx.WithContext(ctx).Create(&proof).Error; err != nil {
		return nil, err
	}
	return &EVerifiedIdentity{
		AppID:             r.appID,
		Subject:           subject,
		Method:            method,
		AuthenticatedAt:   now,
		CredentialVersion: credState,
		ProofID:           proofID,
		Purpose:           purpose,
	}, nil
}

func (r *EAuthRuntime) consumeProofInTx(ctx context.Context, tx *gorm.DB, identity EVerifiedIdentity, purpose, expectedSubject string) error {
	if err := r.requireMethod(identity.Method); err != nil {
		return err
	}
	if identity.AppID != r.appID ||
		identity.Purpose != purpose ||
		identity.ProofID == "" ||
		(expectedSubject != "" && identity.Subject != expectedSubject) {
		return newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "认证证明无效或已过期")
	}

	now := r.now().Unix()
	var proof EAuthProof
	err := tx.WithContext(ctx).Where(
		"app_id = ? AND id = ? AND subject = ? AND method = ? AND purpose = ? AND created_at = ? AND credential_version = ? AND expires_at > ? AND consumed_at IS NULL",
		r.appID, identity.ProofID, identity.Subject, identity.Method, purpose, identity.AuthenticatedAt, identity.CredentialVersion, now,
	).First(&proof).Error
	if err != nil {
		return newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "认证证明无效或已过期")
	}

	var rawVersion string
	if identity.Method == MethodEmail || identity.Method == MethodUsername {
		var row struct{ PasswordHash string }
		err = tx.WithContext(ctx).Table("auth_runtime_identifiers AS i").
			Select("p.password_hash").
			Joins("JOIN auth_runtime_password_credentials AS p ON i.app_id = p.app_id AND i.subject = p.subject").
			Where("i.app_id = ? AND i.subject = ? AND i.kind = ? AND i.value = ? AND i.verified = ?",
				r.appID, identity.Subject, identity.Method, proof.CredentialValue, true).
			Take(&row).Error
		if err != nil {
			return newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "认证证明无效或已过期")
		}
		rawVersion = row.PasswordHash
	} else {
		if proof.Issuer == nil {
			return newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "认证证明无效或已过期")
		}
		var ext EAuthExternalIdentity
		err = tx.WithContext(ctx).Where(
			"app_id = ? AND subject = ? AND provider = ? AND issuer = ? AND external_subject = ?",
			r.appID, identity.Subject, identity.Method, *proof.Issuer, proof.CredentialValue,
		).First(&ext).Error
		if err != nil {
			return newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "认证证明无效或已过期")
		}
		rawVersion = ext.Generation
	}

	expectedDigest, err := r.credentialVersionDigestInTx(ctx, tx, identity.Subject, rawVersion)
	if err != nil || expectedDigest != identity.CredentialVersion {
		return newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "认证证明无效或已过期")
	}

	res := tx.WithContext(ctx).Model(&EAuthProof{}).
		Where("app_id = ? AND id = ? AND consumed_at IS NULL AND expires_at > ?", r.appID, identity.ProofID, now).
		Update("consumed_at", now)
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected != 1 {
		return newAuthError(http.StatusUnauthorized, CodeReauthenticationInvalid, "认证证明无效或已过期")
	}
	return nil
}

// credentialVersionDigestInTx 将单个凭据版本与主体全局 credential_version 绑定。
// 任何改密、换绑、重置或解绑递增 generation 后，所有历史 proof 自动失效。
func (r *EAuthRuntime) credentialVersionDigestInTx(ctx context.Context, tx *gorm.DB, subject, rawVersion string) (string, error) {
	var ver EAuthCredentialVersion
	var gen string
	err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", r.appID, subject).First(&ver).Error
	if err == nil {
		gen = ver.Generation
	} else if !errors.Is(err, gorm.ErrRecordNotFound) {
		return "", err
	}
	return hashSHA256Hex(rawVersion, gen), nil
}

func (r *EAuthRuntime) credentialStateInTx(ctx context.Context, tx *gorm.DB, subject string) (string, error) {
	var idents []EAuthIdentifier
	if err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", r.appID, subject).Order("kind, value").Find(&idents).Error; err != nil {
		return "", err
	}
	var pwds []EAuthPasswordCredential
	if err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", r.appID, subject).Find(&pwds).Error; err != nil {
		return "", err
	}
	var exts []EAuthExternalIdentity
	if err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", r.appID, subject).Order("provider, issuer, external_subject").Find(&exts).Error; err != nil {
		return "", err
	}
	var vers []EAuthCredentialVersion
	if err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", r.appID, subject).Find(&vers).Error; err != nil {
		return "", err
	}
	payload, err := json.Marshal(struct {
		I []EAuthIdentifier         `json:"i"`
		P []EAuthPasswordCredential `json:"p"`
		E []EAuthExternalIdentity   `json:"e"`
		V []EAuthCredentialVersion  `json:"v"`
	}{I: idents, P: pwds, E: exts, V: vers})
	if err != nil {
		return "", err
	}
	sum := sha256.Sum256(payload)
	return hex.EncodeToString(sum[:]), nil
}

func (r *EAuthRuntime) bumpCredentialVersionInTx(ctx context.Context, tx *gorm.DB, subject, previousEmail string) error {
	gen := uuid.NewString()
	ver := EAuthCredentialVersion{
		AppID:      r.appID,
		Subject:    subject,
		Generation: gen,
	}
	if err := tx.WithContext(ctx).Clauses(clause.OnConflict{
		Columns:   []clause.Column{{Name: "app_id"}, {Name: "subject"}},
		DoUpdates: clause.AssignmentColumns([]string{"generation"}),
	}).Create(&ver).Error; err != nil {
		return err
	}

	var emails []string
	if err := tx.WithContext(ctx).Model(&EAuthIdentifier{}).
		Where("app_id = ? AND subject = ? AND kind = ?", r.appID, subject, IdentityKindEmail).
		Pluck("value", &emails).Error; err != nil {
		return err
	}
	if previousEmail != "" {
		emails = append(emails, previousEmail)
	}

	now := r.now().Unix()
	q := tx.WithContext(ctx).Model(&EAuthEmailChallenge{}).Where("app_id = ? AND consumed_at IS NULL", r.appID)
	if len(emails) > 0 {
		q = q.Where("subject = ? OR (subject IS NULL AND purpose = ? AND email IN ?)", subject, PurposePasswordReset, emails)
	} else {
		q = q.Where("subject = ?", subject)
	}
	return q.Update("consumed_at", now).Error
}

func (r *EAuthRuntime) sendEmailCodeInternal(
	ctx context.Context,
	email, purpose, remoteKey, language string,
	subjectBinding, versionBinding *string,
) (*EEmailCodeChallenge, error) {
	if err := r.checkRateLimit(ctx, "send-ip", remoteKey, r.limits.SendIP, 3600); err != nil {
		return nil, err
	}
	if err := r.checkRateLimit(ctx, "send-global", "app", r.limits.SendGlobal, 3600); err != nil {
		return nil, err
	}
	resendDeadline, err := r.checkRateLimitWithDeadline(ctx, "send-cooldown:"+purpose, email, 1, r.emailConfig.ResendAfterSeconds)
	if err != nil {
		return nil, err
	}
	if err := r.checkRateLimit(ctx, "send-hour:"+purpose, email, r.limits.SendEmail, 3600); err != nil {
		return nil, err
	}

	code, err := generateSixDigitCode()
	if err != nil {
		return nil, err
	}
	challengeID := uuid.NewString()
	now := r.now().Unix()
	expiresAt := now + r.emailConfig.CodeTTLSeconds

	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := tx.Where("app_id = ? AND expires_at <= ?", r.appID, now).Delete(&EAuthEmailChallenge{}).Error; err != nil {
			return err
		}
		return tx.Create(&EAuthEmailChallenge{
			AppID:             r.appID,
			ID:                challengeID,
			Email:             email,
			Purpose:           purpose,
			Subject:           subjectBinding,
			CredentialVersion: versionBinding,
			CodeHash:          r.codeDigest(challengeID, email, purpose, code),
			ExpiresAt:         expiresAt,
			Attempts:          0,
		}).Error
	})
	if err != nil {
		return nil, err
	}

	delivered := r.emailSender.SendVerificationCode(ctx, email, code, purpose, language) == nil
	deliveredAt := r.now().Unix()

	err = r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if delivered && deliveredAt < expiresAt {
			res := tx.Model(&EAuthEmailChallenge{}).
				Where("app_id = ? AND id = ? AND consumed_at IS NULL AND expires_at > ?", r.appID, challengeID, deliveredAt).
				Update("delivered_at", deliveredAt)
			if res.Error != nil {
				return res.Error
			}
			delivered = res.RowsAffected == 1
		} else {
			delivered = false
		}

		if delivered {
			q := tx.Model(&EAuthEmailChallenge{}).
				Where("app_id = ? AND email = ? AND purpose = ? AND id != ? AND consumed_at IS NULL",
					r.appID, email, purpose, challengeID)
			if subjectBinding != nil {
				q = q.Where("subject = ?", *subjectBinding)
			}
			return q.Update("consumed_at", deliveredAt).Error
		}
		return tx.Where("app_id = ? AND id = ?", r.appID, challengeID).Delete(&EAuthEmailChallenge{}).Error
	})
	if err != nil {
		return nil, err
	}

	respNow := r.now().Unix()
	if !delivered || respNow >= expiresAt {
		_ = r.db.WithContext(ctx).Where("app_id = ? AND id = ?", r.appID, challengeID).Delete(&EAuthEmailChallenge{}).Error
		return nil, newAuthError(http.StatusServiceUnavailable, CodeEmailDeliveryFailed, "验证码发送失败，请稍后重试")
	}

	resendAfter := resendDeadline - respNow
	if resendAfter < 0 {
		resendAfter = 0
	}
	return &EEmailCodeChallenge{
		ChallengeID: challengeID,
		ExpiresIn:   expiresAt - respNow,
		ResendAfter: resendAfter,
		CodeLength:  6,
	}, nil
}

func (r *EAuthRuntime) recordCodeAttempt(ctx context.Context, email, purpose, code, challengeID, remoteKey string) error {
	if err := r.checkRateLimit(ctx, "verify-ip", remoteKey, r.limits.VerifyIP, r.limits.WindowSeconds); err != nil {
		return err
	}
	if err := r.checkRateLimit(ctx, "verify-email:"+purpose, email, r.limits.VerifyEmail, r.limits.WindowSeconds); err != nil {
		return err
	}

	now := r.now().Unix()
	expected := r.codeDigest(challengeID, email, purpose, code)
	matched := false

	err := r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		q := tx.Where(
			"app_id = ? AND id = ? AND email = ? AND purpose = ? AND delivered_at IS NOT NULL AND consumed_at IS NULL AND expires_at > ?",
			r.appID, challengeID, email, purpose, now,
		)
		if tx.Dialector.Name() != "sqlite" {
			q = q.Clauses(clause.Locking{Strength: "UPDATE"})
		}

		// 先用原子条件递增验证错误码，保证并发猜码严格受 attempts < MaxAttempts 约束：
		// 若验证码不匹配，只有 attempts < MaxAttempts 时才会自增；若匹配则仍需检查 attempts < MaxAttempts。
		var ch EAuthEmailChallenge
		qErr := q.First(&ch).Error
		if errors.Is(qErr, gorm.ErrRecordNotFound) {
			return nil
		}
		if qErr != nil {
			return qErr
		}
		if ch.Attempts >= r.emailConfig.MaxAttempts {
			return nil
		}
		if hmac.Equal([]byte(ch.CodeHash), []byte(expected)) {
			// 在锁内二次确认 attempts 未越界；SQLite 串行事务外层亦配合条件过滤。
			matched = true
			return nil
		}
		return tx.Model(&EAuthEmailChallenge{}).
			Where("app_id = ? AND id = ? AND attempts < ? AND consumed_at IS NULL AND expires_at > ?",
				r.appID, challengeID, r.emailConfig.MaxAttempts, now).
			Update("attempts", gorm.Expr("attempts + 1")).Error
	})
	if err != nil {
		return err
	}
	if !matched {
		return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
	}
	return nil
}

func (r *EAuthRuntime) consumeCodeInTx(ctx context.Context, tx *gorm.DB, email, purpose, code, challengeID string) error {
	now := r.now().Unix()
	expected := r.codeDigest(challengeID, email, purpose, code)
	res := tx.WithContext(ctx).Model(&EAuthEmailChallenge{}).
		Where(
			"app_id = ? AND id = ? AND email = ? AND purpose = ? AND code_hash = ? AND delivered_at IS NOT NULL AND consumed_at IS NULL AND expires_at > ? AND attempts < ?",
			r.appID, challengeID, email, purpose, expected, now, r.emailConfig.MaxAttempts,
		).
		Update("consumed_at", now)
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected != 1 {
		return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
	}
	return nil
}

func (r *EAuthRuntime) codeDigest(challengeID, email, purpose, code string) string {
	mac := hmac.New(sha256.New, []byte(r.emailConfig.ChallengeSecret))
	_, _ = mac.Write([]byte(strings.Join([]string{r.appID, challengeID, email, purpose, code}, "\x00")))
	return hex.EncodeToString(mac.Sum(nil))
}

func (r *EAuthRuntime) checkRateLimit(ctx context.Context, action, key string, limit, windowSeconds int64) error {
	_, err := r.checkRateLimitWithDeadline(ctx, action, key, limit, windowSeconds)
	return err
}

func rateLimitErrorCode(action string) string {
	if strings.HasPrefix(action, "send-") || strings.HasPrefix(action, "verify-") {
		return CodeEmailRateLimited
	}
	return CodeAuthRateLimited
}

func (r *EAuthRuntime) checkRateLimitWithDeadline(ctx context.Context, action, key string, limit, windowSeconds int64) (int64, error) {
	now := r.now().Unix()
	digest := hashSHA256Hex(action, key)
	var allowed bool
	var deadline int64

	err := r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := tx.Where("app_id = ? AND expires_at <= ?", r.appID, now).Delete(&EAuthRateLimit{}).Error; err != nil {
			return err
		}

		// 使用 ON CONFLICT DO NOTHING 避免 PostgreSQL 事务内唯一键冲突导致 25P02（current transaction is aborted）。
		deadline = now + windowSeconds
		newRow := EAuthRateLimit{
			AppID:     r.appID,
			Key:       digest,
			Count:     1,
			ExpiresAt: deadline,
		}
		insertRes := tx.Clauses(clause.OnConflict{
			Columns:   []clause.Column{{Name: "app_id"}, {Name: "key"}},
			DoNothing: true,
		}).Create(&newRow)
		if insertRes.Error != nil {
			return insertRes.Error
		}
		if insertRes.RowsAffected == 1 {
			allowed = true
			return nil
		}

		res := tx.Model(&EAuthRateLimit{}).
			Where("app_id = ? AND key = ? AND count < ? AND expires_at > ?", r.appID, digest, limit, now).
			Update("count", gorm.Expr("count + 1"))
		if res.Error != nil {
			return res.Error
		}
		if res.RowsAffected == 1 {
			var row EAuthRateLimit
			if err := tx.Where("app_id = ? AND key = ?", r.appID, digest).First(&row).Error; err != nil {
				return err
			}
			allowed = true
			deadline = row.ExpiresAt
		}
		return nil
	})
	if err != nil {
		return 0, err
	}
	if !allowed {
		return 0, newAuthError(http.StatusTooManyRequests, rateLimitErrorCode(action), "操作过于频繁，请稍后重试")
	}
	return deadline, nil
}

func validateCodeAndChallengeID(code, challengeID string) error {
	if !sixDigitPattern.MatchString(code) {
		return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
	}
	if len(challengeID) != 36 {
		return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
	}
	if _, err := uuid.Parse(challengeID); err != nil {
		return newAuthError(http.StatusBadRequest, CodeEmailCodeInvalid, "验证码无效或已过期")
	}
	return nil
}

func normalizeRemoteKey(remoteKey string) (string, error) {
	if remoteKey == "" {
		return "local", nil
	}
	if len(remoteKey) > 255 {
		return "", newAuthError(http.StatusUnprocessableEntity, CodeInputInvalid, "请求来源无效")
	}
	return remoteKey, nil
}

func normalizeLanguage(lang string) string {
	if lang == "zh" {
		return "zh"
	}
	return "en"
}

func isValidAuthPurpose(purpose string) bool {
	return purpose == AuthPurposeLogin ||
		purpose == AuthPurposeBind ||
		purpose == AuthPurposeUnlink ||
		purpose == AuthPurposeEmailUpdate
}

func generateSixDigitCode() (string, error) {
	n, err := rand.Int(rand.Reader, big.NewInt(1_000_000))
	if err != nil {
		return "", err
	}
	return fmt.Sprintf("%06d", n.Int64()), nil
}

func isUniqueConstraintError(err error) bool {
	if err == nil {
		return false
	}
	if errors.Is(err, gorm.ErrDuplicatedKey) {
		return true
	}
	msg := strings.ToLower(err.Error())
	return strings.Contains(msg, "unique constraint") ||
		strings.Contains(msg, "duplicate key") ||
		strings.Contains(msg, "sqlstate 23505")
}
