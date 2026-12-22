package auth

// EAuthIdentifier 对应 auth_runtime_identifiers 表，存储邮箱与用户名登录标识。
// 同一 (app_id, subject, kind) 唯一，同一 (app_id, kind, value) 为联合主键。
type EAuthIdentifier struct {
	AppID    string `gorm:"column:app_id;type:varchar(32);primaryKey;uniqueIndex:ux_auth_identifiers_subject_kind,priority:1"`
	Kind     string `gorm:"column:kind;type:varchar(16);primaryKey;uniqueIndex:ux_auth_identifiers_subject_kind,priority:3"`
	Value    string `gorm:"column:value;type:varchar(254);primaryKey"`
	Subject  string `gorm:"column:subject;type:varchar(255);not null;index:ix_auth_identifiers_subject;uniqueIndex:ux_auth_identifiers_subject_kind,priority:2"`
	Verified bool   `gorm:"column:verified;not null"`
}

// TableName 指定表名为 auth_runtime_identifiers。
func (EAuthIdentifier) TableName() string { return "auth_runtime_identifiers" }

// EAuthPasswordCredential 对应 auth_runtime_password_credentials 表，存储主体共享密码哈希。
type EAuthPasswordCredential struct {
	AppID        string `gorm:"column:app_id;type:varchar(32);primaryKey"`
	Subject      string `gorm:"column:subject;type:varchar(255);primaryKey"`
	PasswordHash string `gorm:"column:password_hash;type:varchar(128);not null"`
	UpdatedAt    int64  `gorm:"column:updated_at;not null"`
}

// TableName 指定表名为 auth_runtime_password_credentials。
func (EAuthPasswordCredential) TableName() string { return "auth_runtime_password_credentials" }

// EAuthExternalIdentity 对应 auth_runtime_external_identities 表，存储第三方 OIDC 绑定。
type EAuthExternalIdentity struct {
	AppID           string `gorm:"column:app_id;type:varchar(32);primaryKey"`
	Provider        string `gorm:"column:provider;type:varchar(64);primaryKey"`
	Issuer          string `gorm:"column:issuer;type:varchar(512);primaryKey"`
	ExternalSubject string `gorm:"column:external_subject;type:varchar(255);primaryKey"`
	Subject         string `gorm:"column:subject;type:varchar(255);not null;index:ix_auth_external_subject"`
	Generation      string `gorm:"column:generation;type:varchar(36);not null"`
}

// TableName 指定表名为 auth_runtime_external_identities。
func (EAuthExternalIdentity) TableName() string { return "auth_runtime_external_identities" }

// EAuthEmailChallenge 对应 auth_runtime_email_challenges 表，存储一次性邮箱验证码挑战。
type EAuthEmailChallenge struct {
	AppID             string  `gorm:"column:app_id;type:varchar(32);primaryKey"`
	ID                string  `gorm:"column:id;type:varchar(36);primaryKey"`
	Email             string  `gorm:"column:email;type:varchar(254);not null;index:ix_auth_email_challenges_email"`
	Purpose           string  `gorm:"column:purpose;type:varchar(32);not null"`
	Subject           *string `gorm:"column:subject;type:varchar(255)"`
	CredentialVersion *string `gorm:"column:credential_version;type:varchar(64)"`
	CodeHash          string  `gorm:"column:code_hash;type:varchar(64);not null"`
	ExpiresAt         int64   `gorm:"column:expires_at;not null;index:ix_auth_email_challenges_expires"`
	Attempts          int64   `gorm:"column:attempts;not null;default:0"`
	DeliveredAt       *int64  `gorm:"column:delivered_at"`
	ConsumedAt        *int64  `gorm:"column:consumed_at"`
}

// TableName 指定表名为 auth_runtime_email_challenges。
func (EAuthEmailChallenge) TableName() string { return "auth_runtime_email_challenges" }

// EAuthRateLimit 对应 auth_runtime_rate_limits 表，存储数据库级固定窗口频控计数。
type EAuthRateLimit struct {
	AppID     string `gorm:"column:app_id;type:varchar(32);primaryKey"`
	Key       string `gorm:"column:key;type:varchar(64);primaryKey"`
	Count     int64  `gorm:"column:count;not null"`
	ExpiresAt int64  `gorm:"column:expires_at;not null;index:ix_auth_rate_limits_expires"`
}

// TableName 指定表名为 auth_runtime_rate_limits。
func (EAuthRateLimit) TableName() string { return "auth_runtime_rate_limits" }

// EAuthProof 对应 auth_runtime_authentication_proofs 表，存储 5 分钟一次性重认证证明。
type EAuthProof struct {
	AppID             string  `gorm:"column:app_id;type:varchar(32);primaryKey"`
	ID                string  `gorm:"column:id;type:varchar(36);primaryKey"`
	Subject           string  `gorm:"column:subject;type:varchar(255);not null;index:ix_auth_proofs_subject"`
	Method            string  `gorm:"column:method;type:varchar(64);not null"`
	Purpose           string  `gorm:"column:purpose;type:varchar(16);not null"`
	CredentialValue   string  `gorm:"column:credential_value;type:varchar(255);not null"`
	Issuer            *string `gorm:"column:issuer;type:varchar(512)"`
	CredentialVersion string  `gorm:"column:credential_version;type:varchar(64);not null"`
	CreatedAt         int64   `gorm:"column:created_at;not null"`
	ExpiresAt         int64   `gorm:"column:expires_at;not null;index:ix_auth_proofs_expires"`
	ConsumedAt        *int64  `gorm:"column:consumed_at"`
}

// TableName 指定表名为 auth_runtime_authentication_proofs。
func (EAuthProof) TableName() string { return "auth_runtime_authentication_proofs" }

// EAuthCredentialVersion 对应 auth_runtime_credential_versions 表，记录主体凭据代次。
// 每次改密、重置密码、换绑或解绑都会更新 generation，使未消费的旧挑战和旧证明失效。
type EAuthCredentialVersion struct {
	AppID      string `gorm:"column:app_id;type:varchar(32);primaryKey"`
	Subject    string `gorm:"column:subject;type:varchar(255);primaryKey"`
	Generation string `gorm:"column:generation;type:varchar(36);not null"`
}

// TableName 指定表名为 auth_runtime_credential_versions。
func (EAuthCredentialVersion) TableName() string { return "auth_runtime_credential_versions" }

// EAuthSession 对应 auth_runtime_sessions 表，一行对应一个 refresh family。
type EAuthSession struct {
	AppID       string  `gorm:"column:app_id;type:varchar(32);primaryKey;uniqueIndex:ux_auth_sessions_refresh_hash,priority:1"`
	ID          string  `gorm:"column:id;type:varchar(36);primaryKey"`
	Subject     string  `gorm:"column:subject;type:varchar(255);not null;index:ix_auth_sessions_subject"`
	Method      string  `gorm:"column:method;type:varchar(64);not null"`
	DeviceID    *string `gorm:"column:device_id;type:varchar(36)"`
	AccessJTI   string  `gorm:"column:access_jti;type:varchar(36);not null"`
	RefreshHash string  `gorm:"column:refresh_hash;type:varchar(64);not null;uniqueIndex:ux_auth_sessions_refresh_hash,priority:2"`
	CreatedAt   int64   `gorm:"column:created_at;not null"`
	ExpiresAt   int64   `gorm:"column:expires_at;not null"`
	RevokedAt   *int64  `gorm:"column:revoked_at"`
}

// TableName 指定表名为 auth_runtime_sessions。
func (EAuthSession) TableName() string { return "auth_runtime_sessions" }

// EAuthRefreshHistory 对应 auth_runtime_refresh_history 表，保留已轮换 refresh token 摘要用于检测重放攻击。
type EAuthRefreshHistory struct {
	AppID       string `gorm:"column:app_id;type:varchar(32);primaryKey"`
	RefreshHash string `gorm:"column:refresh_hash;type:varchar(64);primaryKey"`
	SessionID   string `gorm:"column:session_id;type:varchar(36);not null;index:ix_auth_refresh_history_session"`
	ExpiresAt   int64  `gorm:"column:expires_at;not null"`
}

// TableName 指定表名为 auth_runtime_refresh_history。
func (EAuthRefreshHistory) TableName() string { return "auth_runtime_refresh_history" }

// EAppleChallenge 对应 auth_apple_challenges 表，存储 Apple Sign-In 一次性 nonce 挑战。
type EAppleChallenge struct {
	AppID           string  `gorm:"column:app_id;type:varchar(32);primaryKey"`
	ID              string  `gorm:"column:id;type:varchar(36);primaryKey"`
	NonceHash       string  `gorm:"column:nonce_hash;type:varchar(64);not null"`
	NonceCiphertext string  `gorm:"column:nonce_ciphertext;type:text;not null"`
	Purpose         string  `gorm:"column:purpose;type:varchar(32);not null"`
	Subject         *string `gorm:"column:subject;type:varchar(255)"`
	CreatedAt       int64   `gorm:"column:created_at;not null"`
	ExpiresAt       int64   `gorm:"column:expires_at;not null;index:ix_apple_challenges_expires"`
	ClaimedAt       *int64  `gorm:"column:claimed_at"`
}

// TableName 指定表名为 auth_apple_challenges。
func (EAppleChallenge) TableName() string { return "auth_apple_challenges" }

// EAppleGrant 对应 auth_apple_grants 表，存储 AES-256-GCM 加密的 Apple refresh token。
type EAppleGrant struct {
	AppID             string `gorm:"column:app_id;type:varchar(32);primaryKey"`
	Issuer            string `gorm:"column:issuer;type:varchar(512);primaryKey"`
	ExternalSubject   string `gorm:"column:external_subject;type:varchar(255);primaryKey"`
	Subject           string `gorm:"column:subject;type:varchar(255);not null;index:ix_apple_grants_subject"`
	ClientID          string `gorm:"column:client_id;type:varchar(255);not null"`
	RefreshCiphertext string `gorm:"column:refresh_ciphertext;type:text;not null"`
	CreatedAt         int64  `gorm:"column:created_at;not null"`
}

// TableName 指定表名为 auth_apple_grants。
func (EAppleGrant) TableName() string { return "auth_apple_grants" }

// EAppleRevocation 对应 auth_apple_revocations 表，作为可靠注销撤销 Apple token 的 outbox 队列。
type EAppleRevocation struct {
	AppID             string  `gorm:"column:app_id;type:varchar(32);primaryKey"`
	ID                string  `gorm:"column:id;type:varchar(36);primaryKey"`
	ClientID          string  `gorm:"column:client_id;type:varchar(255);not null"`
	RefreshCiphertext string  `gorm:"column:refresh_ciphertext;type:text;not null"`
	Attempts          int64   `gorm:"column:attempts;not null;default:0"`
	NextAttemptAt     int64   `gorm:"column:next_attempt_at;not null;index:ix_apple_revocations_next"`
	LeaseID           *string `gorm:"column:lease_id;type:varchar(36)"`
	LeaseUntil        int64   `gorm:"column:lease_until;not null;default:0"`
}

// TableName 指定表名为 auth_apple_revocations。
func (EAppleRevocation) TableName() string { return "auth_apple_revocations" }

// EAppleNotification 对应 auth_apple_notifications 表，按 jti 去重存储 Apple S2S 通知。
type EAppleNotification struct {
	AppID           string `gorm:"column:app_id;type:varchar(32);primaryKey"`
	ID              string `gorm:"column:id;type:varchar(255);primaryKey"`
	Issuer          string `gorm:"column:issuer;type:varchar(512);not null"`
	ExternalSubject string `gorm:"column:external_subject;type:varchar(255);not null;index:ix_apple_notifications_ext_sub"`
	Event           string `gorm:"column:event;type:varchar(32);not null"`
	ReceivedAt      int64  `gorm:"column:received_at;not null"`
	ExpiresAt       int64  `gorm:"column:expires_at;not null;index:ix_apple_notifications_expires"`
}

// TableName 指定表名为 auth_apple_notifications。
func (EAppleNotification) TableName() string { return "auth_apple_notifications" }

// AllModels 返回认证模块的全部 13 张 GORM 模型，供 AutoMigrate 使用。
func AllModels() []any {
	return []any{
		&EAuthIdentifier{},
		&EAuthPasswordCredential{},
		&EAuthExternalIdentity{},
		&EAuthEmailChallenge{},
		&EAuthRateLimit{},
		&EAuthProof{},
		&EAuthCredentialVersion{},
		&EAuthSession{},
		&EAuthRefreshHistory{},
		&EAppleChallenge{},
		&EAppleGrant{},
		&EAppleRevocation{},
		&EAppleNotification{},
	}
}
