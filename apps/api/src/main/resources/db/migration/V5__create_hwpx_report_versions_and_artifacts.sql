-- A report is a stable user resource. Each generation creates an immutable version and HWPX artifact.
CREATE TABLE reports (
    report_id UUID PRIMARY KEY,
    owner_user_id UUID NOT NULL REFERENCES users (user_id) ON DELETE RESTRICT,
    analysis_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    purge_after TIMESTAMPTZ,
    CONSTRAINT fk_reports_analysis_owner FOREIGN KEY (analysis_id, owner_user_id)
        REFERENCES analyses (analysis_id, owner_user_id) ON DELETE RESTRICT,
    CONSTRAINT uq_reports_owner_analysis UNIQUE (report_id, owner_user_id, analysis_id)
);

CREATE INDEX ix_reports_owner_created ON reports (owner_user_id, created_at DESC);
CREATE INDEX ix_reports_purge_due ON reports (purge_after) WHERE purge_after IS NOT NULL;

CREATE TABLE report_versions (
    report_version_id UUID PRIMARY KEY,
    report_id UUID NOT NULL,
    owner_user_id UUID NOT NULL,
    analysis_id UUID NOT NULL,
    snapshot_id UUID NOT NULL,
    draft_id UUID NOT NULL,
    generation_job_id UUID NOT NULL,
    version_no INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_report_versions_report_owner_analysis FOREIGN KEY (report_id, owner_user_id, analysis_id)
        REFERENCES reports (report_id, owner_user_id, analysis_id) ON DELETE RESTRICT,
    CONSTRAINT fk_report_versions_snapshot_context FOREIGN KEY (snapshot_id, owner_user_id, analysis_id)
        REFERENCES analysis_snapshots (snapshot_id, owner_user_id, analysis_id) ON DELETE RESTRICT,
    CONSTRAINT fk_report_versions_draft_context FOREIGN KEY (draft_id, owner_user_id, analysis_id, snapshot_id)
        REFERENCES drafts (draft_id, owner_user_id, analysis_id, snapshot_id) ON DELETE RESTRICT,
    CONSTRAINT fk_report_versions_job_context FOREIGN KEY (generation_job_id, owner_user_id, analysis_id, snapshot_id)
        REFERENCES jobs (job_id, owner_user_id, analysis_id, snapshot_id) ON DELETE RESTRICT,
    CONSTRAINT ck_report_versions_version_no CHECK (version_no > 0),
    CONSTRAINT uq_report_versions_number UNIQUE (report_id, version_no),
    CONSTRAINT uq_report_versions_generation_job UNIQUE (generation_job_id),
    CONSTRAINT uq_report_versions_id_report UNIQUE (report_version_id, report_id)
);

CREATE INDEX ix_report_versions_report_created ON report_versions (report_id, created_at DESC);

CREATE TRIGGER trg_report_versions_immutable
    BEFORE UPDATE ON report_versions
    FOR EACH ROW EXECUTE FUNCTION corplens_reject_mutation();

-- Metric IDs are retained as a normalized selection list until the finance module adds metric-result FKs.
CREATE TABLE report_version_metric_selections (
    report_version_id UUID NOT NULL REFERENCES report_versions (report_version_id) ON DELETE RESTRICT,
    metric_id VARCHAR(80) NOT NULL,
    display_order SMALLINT NOT NULL,
    PRIMARY KEY (report_version_id, metric_id),
    CONSTRAINT uq_report_version_metric_order UNIQUE (report_version_id, display_order),
    CONSTRAINT ck_report_version_metric_order CHECK (display_order >= 0)
);

-- A report version's selected metrics must not drift after the artifact is generated.
-- Retention cleanup may delete these rows immediately before deleting the version.
CREATE TRIGGER trg_report_version_metric_selections_immutable
    BEFORE UPDATE ON report_version_metric_selections
    FOR EACH ROW EXECUTE FUNCTION corplens_reject_mutation();

CREATE TABLE report_artifacts (
    artifact_id UUID PRIMARY KEY,
    report_version_id UUID NOT NULL REFERENCES report_versions (report_version_id) ON DELETE RESTRICT,
    artifact_format VARCHAR(12) NOT NULL DEFAULT 'HWPX',
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    storage_provider VARCHAR(40),
    storage_key TEXT,
    file_name VARCHAR(255),
    mime_type VARCHAR(120) NOT NULL DEFAULT 'application/vnd.hancom.hwpx',
    byte_size BIGINT,
    sha256 CHAR(64),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    available_at TIMESTAMPTZ,
    delete_attempt_count INTEGER NOT NULL DEFAULT 0,
    last_delete_attempt_at TIMESTAMPTZ,
    next_delete_attempt_at TIMESTAMPTZ,
    safe_error_code VARCHAR(80),
    CONSTRAINT ck_report_artifact_format CHECK (artifact_format = 'HWPX'),
    CONSTRAINT ck_report_artifact_status CHECK (status IN ('PENDING', 'AVAILABLE', 'DELETE_PENDING', 'FAILED')),
    CONSTRAINT ck_report_artifact_mime CHECK (mime_type = 'application/vnd.hancom.hwpx'),
    CONSTRAINT ck_report_artifact_size CHECK (byte_size IS NULL OR byte_size >= 0),
    CONSTRAINT ck_report_artifact_hash CHECK (sha256 IS NULL OR sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_report_artifact_delete_attempts CHECK (delete_attempt_count >= 0),
    CONSTRAINT ck_report_artifact_available CHECK (status <> 'AVAILABLE' OR (storage_provider IS NOT NULL AND storage_key IS NOT NULL AND sha256 IS NOT NULL AND byte_size IS NOT NULL AND available_at IS NOT NULL)),
    CONSTRAINT ck_report_artifact_delete_pending CHECK (status <> 'DELETE_PENDING' OR (storage_provider IS NOT NULL AND storage_key IS NOT NULL)),
    CONSTRAINT uq_report_artifact_version_format UNIQUE (report_version_id, artifact_format)
);

CREATE INDEX ix_report_artifacts_status_created ON report_artifacts (status, created_at);
CREATE INDEX ix_report_artifacts_delete_retry ON report_artifacts (next_delete_attempt_at)
    WHERE status = 'DELETE_PENDING';
