-- Thin user-owned bridge for the current analysis/job/draft API flow.
CREATE TABLE analyses (
    analysis_id UUID PRIMARY KEY,
    owner_user_id UUID NOT NULL REFERENCES users (user_id) ON DELETE RESTRICT,
    corp_code VARCHAR(8) NOT NULL REFERENCES companies (corp_code) ON DELETE RESTRICT,
    fiscal_year SMALLINT NOT NULL,
    reprt_code VARCHAR(5) NOT NULL DEFAULT '11011',
    fs_scope VARCHAR(3) NOT NULL,
    financial_data_status VARCHAR(24) NOT NULL DEFAULT 'NOT_INGESTED',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    archived_at TIMESTAMPTZ,
    CONSTRAINT ck_analyses_year CHECK (fiscal_year BETWEEN 1900 AND 2200),
    CONSTRAINT ck_analyses_scope CHECK (fs_scope IN ('CFS', 'OFS')),
    CONSTRAINT ck_analyses_financial_data_status CHECK (
        financial_data_status IN ('NOT_INGESTED', 'AVAILABLE', 'PARTIAL', 'NOT_AVAILABLE')
    ),
    CONSTRAINT uq_analyses_owner UNIQUE (analysis_id, owner_user_id),
    CONSTRAINT uq_analyses_context UNIQUE (analysis_id, owner_user_id, corp_code, fiscal_year, reprt_code, fs_scope)
);

CREATE INDEX ix_analyses_owner_created ON analyses (owner_user_id, created_at DESC);
CREATE INDEX ix_analyses_company_period ON analyses (corp_code, fiscal_year, fs_scope);

CREATE TABLE analysis_snapshots (
    snapshot_id UUID PRIMARY KEY,
    analysis_id UUID NOT NULL,
    owner_user_id UUID NOT NULL,
    corp_code VARCHAR(8) NOT NULL,
    fiscal_year SMALLINT NOT NULL,
    reprt_code VARCHAR(5) NOT NULL DEFAULT '11011',
    fs_scope VARCHAR(3) NOT NULL,
    selection_id UUID NOT NULL,
    snapshot_seq INTEGER NOT NULL,
    formula_bundle_version VARCHAR(80) NOT NULL,
    mapping_version_key VARCHAR(120),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_analysis_snapshot_analysis_context FOREIGN KEY
        (analysis_id, owner_user_id, corp_code, fiscal_year, reprt_code, fs_scope)
        REFERENCES analyses (analysis_id, owner_user_id, corp_code, fiscal_year, reprt_code, fs_scope) ON DELETE RESTRICT,
    CONSTRAINT fk_analysis_snapshot_selection_context FOREIGN KEY
        (selection_id, corp_code, fiscal_year, reprt_code, fs_scope)
        REFERENCES report_selections (selection_id, corp_code, fiscal_year, reprt_code, fs_scope) ON DELETE RESTRICT,
    CONSTRAINT ck_analysis_snapshot_year CHECK (fiscal_year BETWEEN 1900 AND 2200),
    CONSTRAINT ck_analysis_snapshot_scope CHECK (fs_scope IN ('CFS', 'OFS')),
    CONSTRAINT ck_analysis_snapshot_seq CHECK (snapshot_seq > 0),
    CONSTRAINT uq_analysis_snapshot_seq UNIQUE (analysis_id, snapshot_seq),
    CONSTRAINT uq_analysis_snapshot_context UNIQUE (snapshot_id, owner_user_id, analysis_id)
);

CREATE INDEX ix_analysis_snapshots_analysis_created ON analysis_snapshots (analysis_id, created_at DESC);

CREATE TRIGGER trg_analysis_snapshots_immutable
    BEFORE UPDATE ON analysis_snapshots
    FOR EACH ROW EXECUTE FUNCTION corplens_reject_mutation();

CREATE TABLE jobs (
    job_id UUID PRIMARY KEY,
    owner_user_id UUID NOT NULL REFERENCES users (user_id) ON DELETE RESTRICT,
    job_type VARCHAR(60) NOT NULL,
    analysis_id UUID,
    snapshot_id UUID,
    status VARCHAR(16) NOT NULL,
    attempt_count INTEGER NOT NULL DEFAULT 0,
    lease_expires_at TIMESTAMPTZ,
    heartbeat_at TIMESTAMPTZ,
    result_ref JSONB,
    safe_error_code VARCHAR(80),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMPTZ,
    CONSTRAINT fk_jobs_analysis_owner FOREIGN KEY (analysis_id, owner_user_id)
        REFERENCES analyses (analysis_id, owner_user_id) ON DELETE RESTRICT,
    CONSTRAINT fk_jobs_snapshot_context FOREIGN KEY (snapshot_id, owner_user_id, analysis_id)
        REFERENCES analysis_snapshots (snapshot_id, owner_user_id, analysis_id) ON DELETE RESTRICT,
    CONSTRAINT ck_jobs_status CHECK (status IN ('QUEUED', 'RUNNING', 'SUCCEEDED', 'FAILED')),
    CONSTRAINT ck_jobs_snapshot_requires_analysis CHECK (snapshot_id IS NULL OR analysis_id IS NOT NULL),
    CONSTRAINT ck_jobs_attempt_count CHECK (attempt_count >= 0),
    CONSTRAINT ck_jobs_timestamps CHECK (updated_at >= created_at AND (finished_at IS NULL OR finished_at >= created_at)),
    CONSTRAINT uq_jobs_owner_analysis UNIQUE (job_id, owner_user_id, analysis_id, snapshot_id)
);

CREATE INDEX ix_jobs_owner_created ON jobs (owner_user_id, created_at DESC);
CREATE INDEX ix_jobs_status_lease ON jobs (status, lease_expires_at);
CREATE INDEX ix_jobs_analysis ON jobs (analysis_id) WHERE analysis_id IS NOT NULL;
CREATE INDEX ix_jobs_snapshot ON jobs (snapshot_id) WHERE snapshot_id IS NOT NULL;

CREATE TABLE drafts (
    draft_id UUID PRIMARY KEY,
    owner_user_id UUID NOT NULL REFERENCES users (user_id) ON DELETE RESTRICT,
    analysis_id UUID NOT NULL,
    snapshot_id UUID NOT NULL,
    draft_content JSONB NOT NULL,
    model_id VARCHAR(120),
    prompt_version VARCHAR(120),
    verification_status VARCHAR(32) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    purge_after TIMESTAMPTZ,
    CONSTRAINT fk_drafts_analysis_owner FOREIGN KEY (analysis_id, owner_user_id)
        REFERENCES analyses (analysis_id, owner_user_id) ON DELETE RESTRICT,
    CONSTRAINT fk_drafts_snapshot_context FOREIGN KEY (snapshot_id, owner_user_id, analysis_id)
        REFERENCES analysis_snapshots (snapshot_id, owner_user_id, analysis_id) ON DELETE RESTRICT,
    CONSTRAINT ck_drafts_content_object CHECK (jsonb_typeof(draft_content) = 'object'),
    CONSTRAINT ck_drafts_verification_status CHECK (
        verification_status IN ('PENDING', 'PASSED', 'PASSED_WITH_UNCONFIRMED', 'FAILED')
    ),
    CONSTRAINT uq_drafts_owner_analysis UNIQUE (draft_id, owner_user_id, analysis_id, snapshot_id)
);

CREATE INDEX ix_drafts_owner_created ON drafts (owner_user_id, created_at DESC);
CREATE INDEX ix_drafts_purge_due ON drafts (purge_after) WHERE purge_after IS NOT NULL;

CREATE TABLE idempotency_records (
    idempotency_record_id UUID PRIMARY KEY,
    scope_key_hash CHAR(64) NOT NULL,
    owner_user_id UUID REFERENCES users (user_id) ON DELETE RESTRICT,
    route_template VARCHAR(240) NOT NULL,
    idempotency_key_hash CHAR(64) NOT NULL,
    request_body_hash CHAR(64) NOT NULL,
    response_status SMALLINT,
    response_ref JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMPTZ NOT NULL,
    CONSTRAINT ck_idempotency_hashes CHECK (
        scope_key_hash ~ '^[0-9a-f]{64}$'
        AND idempotency_key_hash ~ '^[0-9a-f]{64}$'
        AND request_body_hash ~ '^[0-9a-f]{64}$'
    ),
    CONSTRAINT ck_idempotency_response_status CHECK (response_status IS NULL OR response_status BETWEEN 200 AND 599),
    CONSTRAINT ck_idempotency_expiry CHECK (expires_at > created_at),
    CONSTRAINT uq_idempotency_scope_route_key UNIQUE (scope_key_hash, route_template, idempotency_key_hash)
);

CREATE INDEX ix_idempotency_expiry ON idempotency_records (expires_at);
