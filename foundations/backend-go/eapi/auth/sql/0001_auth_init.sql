-- +goose Up
-- 认证核心与 Apple Sign-In 全部 13 张表，兼容 PostgreSQL 与 SQLite。

CREATE TABLE IF NOT EXISTS auth_runtime_identifiers (
    app_id VARCHAR(32) NOT NULL,
    kind VARCHAR(16) NOT NULL,
    value VARCHAR(254) NOT NULL,
    subject VARCHAR(255) NOT NULL,
    verified BOOLEAN NOT NULL,
    PRIMARY KEY (app_id, kind, value),
    UNIQUE (app_id, subject, kind)
);
CREATE INDEX IF NOT EXISTS ix_auth_identifiers_subject ON auth_runtime_identifiers (subject);

CREATE TABLE IF NOT EXISTS auth_runtime_password_credentials (
    app_id VARCHAR(32) NOT NULL,
    subject VARCHAR(255) NOT NULL,
    password_hash VARCHAR(128) NOT NULL,
    updated_at BIGINT NOT NULL,
    PRIMARY KEY (app_id, subject)
);

CREATE TABLE IF NOT EXISTS auth_runtime_external_identities (
    app_id VARCHAR(32) NOT NULL,
    provider VARCHAR(64) NOT NULL,
    issuer VARCHAR(512) NOT NULL,
    external_subject VARCHAR(255) NOT NULL,
    subject VARCHAR(255) NOT NULL,
    generation VARCHAR(36) NOT NULL,
    PRIMARY KEY (app_id, provider, issuer, external_subject)
);
CREATE INDEX IF NOT EXISTS ix_auth_external_subject ON auth_runtime_external_identities (subject);

CREATE TABLE IF NOT EXISTS auth_runtime_email_challenges (
    app_id VARCHAR(32) NOT NULL,
    id VARCHAR(36) NOT NULL,
    email VARCHAR(254) NOT NULL,
    purpose VARCHAR(32) NOT NULL,
    subject VARCHAR(255),
    credential_version VARCHAR(64),
    code_hash VARCHAR(64) NOT NULL,
    expires_at BIGINT NOT NULL,
    attempts BIGINT NOT NULL DEFAULT 0,
    delivered_at BIGINT,
    consumed_at BIGINT,
    PRIMARY KEY (app_id, id)
);
CREATE INDEX IF NOT EXISTS ix_auth_email_challenges_email ON auth_runtime_email_challenges (email);
CREATE INDEX IF NOT EXISTS ix_auth_email_challenges_expires ON auth_runtime_email_challenges (expires_at);

CREATE TABLE IF NOT EXISTS auth_runtime_rate_limits (
    app_id VARCHAR(32) NOT NULL,
    key VARCHAR(64) NOT NULL,
    count BIGINT NOT NULL,
    expires_at BIGINT NOT NULL,
    PRIMARY KEY (app_id, key)
);
CREATE INDEX IF NOT EXISTS ix_auth_rate_limits_expires ON auth_runtime_rate_limits (expires_at);

CREATE TABLE IF NOT EXISTS auth_runtime_authentication_proofs (
    app_id VARCHAR(32) NOT NULL,
    id VARCHAR(36) NOT NULL,
    subject VARCHAR(255) NOT NULL,
    method VARCHAR(64) NOT NULL,
    purpose VARCHAR(16) NOT NULL,
    credential_value VARCHAR(255) NOT NULL,
    issuer VARCHAR(512),
    credential_version VARCHAR(64) NOT NULL,
    created_at BIGINT NOT NULL,
    expires_at BIGINT NOT NULL,
    consumed_at BIGINT,
    PRIMARY KEY (app_id, id)
);
CREATE INDEX IF NOT EXISTS ix_auth_proofs_subject ON auth_runtime_authentication_proofs (subject);
CREATE INDEX IF NOT EXISTS ix_auth_proofs_expires ON auth_runtime_authentication_proofs (expires_at);

CREATE TABLE IF NOT EXISTS auth_runtime_credential_versions (
    app_id VARCHAR(32) NOT NULL,
    subject VARCHAR(255) NOT NULL,
    generation VARCHAR(36) NOT NULL,
    PRIMARY KEY (app_id, subject)
);

CREATE TABLE IF NOT EXISTS auth_runtime_sessions (
    app_id VARCHAR(32) NOT NULL,
    id VARCHAR(36) NOT NULL,
    subject VARCHAR(255) NOT NULL,
    method VARCHAR(64) NOT NULL,
    device_id VARCHAR(36),
    access_jti VARCHAR(36) NOT NULL,
    refresh_hash VARCHAR(64) NOT NULL,
    created_at BIGINT NOT NULL,
    expires_at BIGINT NOT NULL,
    revoked_at BIGINT,
    PRIMARY KEY (app_id, id),
    UNIQUE (app_id, refresh_hash)
);
CREATE INDEX IF NOT EXISTS ix_auth_sessions_subject ON auth_runtime_sessions (subject);

CREATE TABLE IF NOT EXISTS auth_runtime_refresh_history (
    app_id VARCHAR(32) NOT NULL,
    refresh_hash VARCHAR(64) NOT NULL,
    session_id VARCHAR(36) NOT NULL,
    expires_at BIGINT NOT NULL,
    PRIMARY KEY (app_id, refresh_hash)
);
CREATE INDEX IF NOT EXISTS ix_auth_refresh_history_session ON auth_runtime_refresh_history (session_id);

CREATE TABLE IF NOT EXISTS auth_apple_challenges (
    app_id VARCHAR(32) NOT NULL,
    id VARCHAR(36) NOT NULL,
    nonce_hash VARCHAR(64) NOT NULL,
    nonce_ciphertext TEXT NOT NULL,
    purpose VARCHAR(32) NOT NULL,
    subject VARCHAR(255),
    created_at BIGINT NOT NULL,
    expires_at BIGINT NOT NULL,
    claimed_at BIGINT,
    PRIMARY KEY (app_id, id)
);
CREATE INDEX IF NOT EXISTS ix_apple_challenges_expires ON auth_apple_challenges (expires_at);

CREATE TABLE IF NOT EXISTS auth_apple_grants (
    app_id VARCHAR(32) NOT NULL,
    issuer VARCHAR(512) NOT NULL,
    external_subject VARCHAR(255) NOT NULL,
    subject VARCHAR(255) NOT NULL,
    client_id VARCHAR(255) NOT NULL,
    refresh_ciphertext TEXT NOT NULL,
    created_at BIGINT NOT NULL,
    PRIMARY KEY (app_id, issuer, external_subject)
);
CREATE INDEX IF NOT EXISTS ix_apple_grants_subject ON auth_apple_grants (subject);

CREATE TABLE IF NOT EXISTS auth_apple_revocations (
    app_id VARCHAR(32) NOT NULL,
    id VARCHAR(36) NOT NULL,
    client_id VARCHAR(255) NOT NULL,
    refresh_ciphertext TEXT NOT NULL,
    attempts BIGINT NOT NULL DEFAULT 0,
    next_attempt_at BIGINT NOT NULL,
    lease_id VARCHAR(36),
    lease_until BIGINT NOT NULL DEFAULT 0,
    PRIMARY KEY (app_id, id)
);
CREATE INDEX IF NOT EXISTS ix_apple_revocations_next ON auth_apple_revocations (next_attempt_at);

CREATE TABLE IF NOT EXISTS auth_apple_notifications (
    app_id VARCHAR(32) NOT NULL,
    id VARCHAR(255) NOT NULL,
    issuer VARCHAR(512) NOT NULL,
    external_subject VARCHAR(255) NOT NULL,
    event VARCHAR(32) NOT NULL,
    received_at BIGINT NOT NULL,
    expires_at BIGINT NOT NULL,
    PRIMARY KEY (app_id, id)
);
CREATE INDEX IF NOT EXISTS ix_apple_notifications_ext_sub ON auth_apple_notifications (external_subject);
CREATE INDEX IF NOT EXISTS ix_apple_notifications_expires ON auth_apple_notifications (expires_at);

-- +goose Down
DROP TABLE IF EXISTS auth_apple_notifications;
DROP TABLE IF EXISTS auth_apple_revocations;
DROP TABLE IF EXISTS auth_apple_grants;
DROP TABLE IF EXISTS auth_apple_challenges;
DROP TABLE IF EXISTS auth_runtime_refresh_history;
DROP TABLE IF EXISTS auth_runtime_sessions;
DROP TABLE IF EXISTS auth_runtime_credential_versions;
DROP TABLE IF EXISTS auth_runtime_authentication_proofs;
DROP TABLE IF EXISTS auth_runtime_rate_limits;
DROP TABLE IF EXISTS auth_runtime_email_challenges;
DROP TABLE IF EXISTS auth_runtime_external_identities;
DROP TABLE IF EXISTS auth_runtime_password_credentials;
DROP TABLE IF EXISTS auth_runtime_identifiers;
