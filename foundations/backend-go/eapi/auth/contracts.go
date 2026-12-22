package auth

import (
	"context"
	"fmt"
	"net/http"
	"regexp"

	"gorm.io/gorm"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

// 标准认证业务错误码常量，与 Python dwyeapi.auth 保持一致。
const (
	CodeSessionInvalid          = "SESSION_INVALID"
	CodeRefreshQuotaExceeded    = "REFRESH_QUOTA_EXCEEDED"
	CodeAuthAppMismatch         = "AUTH_APP_MISMATCH"
	CodeAuthMethodDisabled      = "AUTH_METHOD_DISABLED"
	CodeAuthPurposeInvalid      = "AUTH_PURPOSE_INVALID"
	CodeAuthAdmissionRequired   = "AUTH_ADMISSION_REQUIRED"
	CodeAuthAdmissionProof      = "AUTH_ADMISSION_PROOF_INVALID"
	CodeAuthRateLimited         = "AUTH_RATE_LIMITED"
	CodeInputInvalid            = "INPUT_INVALID"
	CodeEmailInvalid            = "EMAIL_INVALID"
	CodeEmailNotConfigured      = "EMAIL_NOT_CONFIGURED"
	CodeEmailPurposeInvalid     = "EMAIL_PURPOSE_INVALID"
	CodeEmailRateLimited        = "EMAIL_RATE_LIMITED"
	CodeEmailDeliveryFailed     = "EMAIL_DELIVERY_FAILED"
	CodeEmailCodeInvalid        = "EMAIL_CODE_INVALID"
	CodeEmailUpdateNotConfig    = "EMAIL_UPDATE_NOT_CONFIGURED"
	CodeUsernameInvalid         = "USERNAME_INVALID"
	CodePasswordInvalid         = "PASSWORD_INVALID"
	CodePasswordRequired        = "PASSWORD_REQUIRED"
	CodeCredentialsInvalid      = "CREDENTIALS_INVALID"
	CodeAccountUnavailable      = "ACCOUNT_UNAVAILABLE"
	CodeIdentityAlreadyBound    = "IDENTITY_ALREADY_BOUND"
	CodeIdentityNotFound        = "IDENTITY_NOT_FOUND"
	CodeIdentityConflict        = "IDENTITY_CONFLICT"
	CodeLastCredential          = "LAST_CREDENTIAL"
	CodeReauthenticationInvalid = "REAUTHENTICATION_INVALID"
	CodeExternalIdentityInvalid = "EXTERNAL_IDENTITY_INVALID"
	CodeExternalTokenInvalid    = "EXTERNAL_TOKEN_INVALID"
	CodeGoogleNotConfigured     = "GOOGLE_NOT_CONFIGURED"
	CodeGoogleTokenInvalid      = "GOOGLE_TOKEN_INVALID"
	CodeGoogleUnavailable       = "GOOGLE_UNAVAILABLE"
	CodeAppleNotConfigured      = "APPLE_NOT_CONFIGURED"
	CodeAppleTokenInvalid       = "APPLE_TOKEN_INVALID"
	CodeAppleUnavailable        = "APPLE_UNAVAILABLE"
	CodeAppleFlowRequired       = "AUTH_APPLE_FLOW_REQUIRED"
	CodeAppleChallengeInvalid   = "AUTH_APPLE_CHALLENGE_INVALID"
	CodeAppleAuthRevoked        = "AUTH_APPLE_AUTHORIZATION_REVOKED"
	CodeAppleRevocationRequired = "APPLE_REVOCATION_REQUIRED"
)

// 验证码用途与重认证用途常量。
const (
	PurposeRegister      = "register"
	PurposePasswordReset = "password_reset"
	PurposeEmailUpdate   = "email_update"

	AuthPurposeLogin       = "login"
	AuthPurposeBind        = "bind"
	AuthPurposeUnlink      = "unlink"
	AuthPurposeEmailUpdate = "email_update"

	MethodEmail    = "email"
	MethodUsername = "username"
	MethodExternal = "external"

	IdentityKindEmail    = "email"
	IdentityKindUsername = "username"
	IdentityKindExternal = "external"
)

var (
	appIDPattern    = regexp.MustCompile(`^[a-z][a-z0-9-]{0,31}$`)
	methodPattern   = regexp.MustCompile(`^[a-z][a-z0-9_-]{0,63}$`)
	subjectPattern  = regexp.MustCompile(`^[^\x00-\x1f\x7f]{1,255}$`)
	usernamePattern = regexp.MustCompile(`^[a-z0-9][a-z0-9_.-]{2,63}$`)
	emailPattern    = regexp.MustCompile(`^[^\s@<>]+@[^\s@<>.]+(?:\.[^\s@<>.]+)+$`)
	sixDigitPattern = regexp.MustCompile(`^[0-9]{6}$`)
)

// newAuthError 构造带指定 HTTP 状态码和错误码的 *eapierrors.EError。
func newAuthError(status int, code, message string) *eapierrors.EError {
	return eapierrors.New(status, code, message)
}

func errSessionInvalid() *eapierrors.EError {
	return newAuthError(http.StatusUnauthorized, CodeSessionInvalid, "会话凭据无效")
}

// EVerifiedIdentity 表示认证方式通过校验后生成的最小身份合同。
// ProofID 与 CredentialVersion 仅供 runtime 在 5 分钟内单次核销，不对外序列化。
type EVerifiedIdentity struct {
	AppID             string `json:"app_id"`
	Subject           string `json:"subject"`
	Method            string `json:"method"`
	AuthenticatedAt   int64  `json:"authenticated_at"`
	CredentialVersion string `json:"-"`
	ProofID           string `json:"-"`
	Purpose           string `json:"purpose"`
}

// String 返回脱敏文本，不包含 CredentialVersion 与 ProofID。
func (v EVerifiedIdentity) String() string {
	return fmt.Sprintf("EVerifiedIdentity{app_id=%q, subject=%q, method=%q, purpose=%q}",
		v.AppID, v.Subject, v.Method, v.Purpose)
}

// EAuthPrincipal 表示已通过会话校验的主体身份；DeviceID 可选（Web 端可为 nil）。
type EAuthPrincipal struct {
	AppID     string  `json:"app_id"`
	Subject   string  `json:"subject"`
	SessionID string  `json:"session_id"`
	Method    string  `json:"method"`
	DeviceID  *string `json:"device_id,omitempty"`
}

// ESessionTokens 表示签发或刷新后的令牌对与主体；String() 永不输出 token 明文。
type ESessionTokens struct {
	AccessToken  string         `json:"access_token"`
	RefreshToken string         `json:"refresh_token"`
	TokenType    string         `json:"token_type"`
	ExpiresIn    int64          `json:"expires_in"`
	Principal    EAuthPrincipal `json:"-"`
}

// String 返回脱敏表示，严格禁止泄露 AccessToken 与 RefreshToken。
func (t ESessionTokens) String() string {
	return fmt.Sprintf("ESessionTokens{app_id=%q, subject=%q, session_id=%q, expires_in=%d, access_token=[REDACTED], refresh_token=[REDACTED]}",
		t.Principal.AppID, t.Principal.Subject, t.Principal.SessionID, t.ExpiresIn)
}

// EExternalIdentity 表示已由第三方 OIDC/OAuth 适配器验签后的外部身份。
// 仅作为绑定材料与资料参考，绝不按邮箱自动合并账号。
type EExternalIdentity struct {
	Issuer      string `json:"issuer"`
	Subject     string `json:"subject"`
	Email       string `json:"email,omitempty"`
	DisplayName string `json:"display_name,omitempty"`
}

// Validate 检查外部身份字段边界，拒绝空值或超长异常数据。
func (e EExternalIdentity) Validate() error {
	if len(e.Issuer) == 0 || len(e.Issuer) > 512 {
		return newAuthError(http.StatusUnauthorized, CodeExternalIdentityInvalid, "外部身份无效")
	}
	if len(e.Subject) == 0 || len(e.Subject) > 255 || !subjectPattern.MatchString(e.Subject) {
		return newAuthError(http.StatusUnauthorized, CodeExternalIdentityInvalid, "外部身份无效")
	}
	if len(e.Email) > 254 {
		return newAuthError(http.StatusUnauthorized, CodeExternalIdentityInvalid, "外部身份无效")
	}
	if len(e.DisplayName) > 255 {
		return newAuthError(http.StatusUnauthorized, CodeExternalIdentityInvalid, "外部身份无效")
	}
	return nil
}

// ELoginIdentity 表示当前账号已绑定的可用登录方式（不含密码、版本或第三方令牌）。
type ELoginIdentity struct {
	Kind     string `json:"kind"`
	Value    string `json:"value"`
	Provider string `json:"provider,omitempty"`
	Issuer   string `json:"issuer,omitempty"`
}

// ESubjectRegistration 传递给宿主 SubjectStore 的首次建号资料。
type ESubjectRegistration struct {
	Method           string
	Email            string
	ExternalIdentity *EExternalIdentity
}

// RefreshHookFunc 在 refresh 事务中执行锁序检查或准入校验，返回错误将回滚轮换。
type RefreshHookFunc func(ctx context.Context, tx *gorm.DB, principal EAuthPrincipal) error

// SessionBackend 定义可替换会话后端契约。
// 接收 tx 的方法必须加入调用方事务，不得自行提交或关闭。
type SessionBackend interface {
	Issue(ctx context.Context, tx *gorm.DB, identity EVerifiedIdentity, deviceID *string) (*ESessionTokens, error)
	Verify(ctx context.Context, accessToken string) (*EAuthPrincipal, error)
	Refresh(ctx context.Context, refreshToken string, beforeRotate RefreshHookFunc) (*ESessionTokens, error)
	Revoke(ctx context.Context, principal EAuthPrincipal) error
	RevokeSubject(ctx context.Context, tx *gorm.DB, subject string) error
}

// SubjectStore 定义业务主体适配契约，解耦认证库与宿主 User 表。
// 所有方法接收认证事务 tx，不得自行提交、回滚或另开事务。
type SubjectStore interface {
	// EnsureSubject 创建并返回稳定、不透明的业务主体标识（长度 1..255）。
	EnsureSubject(ctx context.Context, tx *gorm.DB, reg ESubjectRegistration) (string, error)
	// AdmitSubject 检查主体存在且允许认证/准入；可选接收客户端提交的 admissionProof。
	AdmitSubject(ctx context.Context, tx *gorm.DB, subject string, admissionProof string) error
}

// EmailSubjectUpdater 为支持邮箱换绑的宿主 SubjectStore 可选实现的扩展接口。
type EmailSubjectUpdater interface {
	UpdateSubjectEmail(ctx context.Context, tx *gorm.DB, subject, newEmail string) error
}

// EmailCodeSender 定义邮件验证码传输边界，解耦具体发信服务（如 Resend/SMTP）。
// 返回 false 或 error 代表未成功投递，实现不得将 code 写入日志。
type EmailCodeSender interface {
	SendVerificationCode(ctx context.Context, email, code, purpose, language string) error
}

// ExternalIdentityProvider 定义第三方身份验证适配器契约。
// 实现必须完成密码学签名、issuer、audience 和过期时间校验。
type ExternalIdentityProvider interface {
	Verify(ctx context.Context, credential string) (*EExternalIdentity, error)
}
