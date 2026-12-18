-- User-owned account/session data and the shared company index.
-- Secret values (passwords, session tokens and verification tokens) are never stored in plaintext.
CREATE TABLE users (
    user_id UUID PRIMARY KEY,
    email_canonical VARCHAR(320) NOT NULL,
    password_hash TEXT NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    email_verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    disabled_at TIMESTAMPTZ,
    deletion_requested_at TIMESTAMPTZ,
    email_released_at TIMESTAMPTZ,
    CONSTRAINT ck_users_email_canonical CHECK (email_canonical = lower(btrim(email_canonical))),
    CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE', 'DISABLED')),
    CONSTRAINT ck_users_deletion_disabled CHECK (deletion_requested_at IS NULL OR status = 'DISABLED'),
    CONSTRAINT ck_users_email_release_disabled CHECK (email_released_at IS NULL OR status = 'DISABLED')
);

-- `email_released_at` keeps a future re-registration policy possible without allowing
-- duplicate active/reserved email addresses. The release timing is intentionally not automated yet.
CREATE UNIQUE INDEX ux_users_email_canonical_reserved ON users (email_canonical)
    WHERE email_released_at IS NULL;

CREATE TABLE sessions (
    session_id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users (user_id) ON DELETE RESTRICT,
    token_hash CHAR(64) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,
    CONSTRAINT ck_sessions_token_hash CHECK (token_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_sessions_expiry CHECK (expires_at > created_at)
);

CREATE INDEX ix_sessions_user_expiry ON sessions (user_id, expires_at);
CREATE INDEX ix_sessions_active_user ON sessions (user_id) WHERE revoked_at IS NULL;

CREATE TABLE email_verification_tokens (
    token_id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users (user_id) ON DELETE RESTRICT,
    token_hash CHAR(64) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMPTZ NOT NULL,
    consumed_at TIMESTAMPTZ,
    CONSTRAINT ck_email_verification_hash CHECK (token_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_email_verification_expiry CHECK (expires_at > created_at)
);

CREATE INDEX ix_email_verification_user_expiry ON email_verification_tokens (user_id, expires_at);

CREATE TABLE password_reset_tokens (
    token_id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users (user_id) ON DELETE RESTRICT,
    token_hash CHAR(64) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMPTZ NOT NULL,
    consumed_at TIMESTAMPTZ,
    CONSTRAINT ck_password_reset_hash CHECK (token_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_password_reset_expiry CHECK (expires_at > created_at)
);

CREATE INDEX ix_password_reset_user_expiry ON password_reset_tokens (user_id, expires_at);

CREATE TABLE companies (
    corp_code VARCHAR(8) PRIMARY KEY,
    corp_name VARCHAR(300) NOT NULL,
    stock_code VARCHAR(6),
    fiscal_month SMALLINT,
    indexed_at TIMESTAMPTZ NOT NULL,
    CONSTRAINT ck_companies_corp_code CHECK (corp_code ~ '^[0-9]{8}$'),
    CONSTRAINT ck_companies_stock_code CHECK (stock_code IS NULL OR stock_code ~ '^[0-9]{6}$'),
    CONSTRAINT ck_companies_fiscal_month CHECK (fiscal_month IS NULL OR fiscal_month BETWEEN 1 AND 12)
);

CREATE INDEX ix_companies_name ON companies (corp_name);
CREATE INDEX ix_companies_stock_code ON companies (stock_code) WHERE stock_code IS NOT NULL;
