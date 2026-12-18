-- Provider runs and source rows are shared by users. API keys and raw provider payloads are not stored.
CREATE TABLE ingest_runs (
    ingest_run_id UUID PRIMARY KEY,
    corp_code VARCHAR(8) NOT NULL REFERENCES companies (corp_code) ON DELETE RESTRICT,
    provider VARCHAR(40) NOT NULL,
    resource_type VARCHAR(60) NOT NULL,
    request_params JSONB NOT NULL DEFAULT '{}'::jsonb,
    status VARCHAR(16) NOT NULL,
    started_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMPTZ,
    response_hash CHAR(64),
    CONSTRAINT ck_ingest_runs_status CHECK (status IN ('RUNNING', 'SUCCEEDED', 'PARTIAL', 'FAILED')),
    CONSTRAINT ck_ingest_runs_hash CHECK (response_hash IS NULL OR response_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_ingest_runs_finished CHECK (finished_at IS NULL OR finished_at >= started_at),
    CONSTRAINT uq_ingest_runs_company_context UNIQUE (ingest_run_id, corp_code)
);

CREATE INDEX ix_ingest_runs_company_started ON ingest_runs (corp_code, started_at DESC);
CREATE INDEX ix_ingest_runs_status_started ON ingest_runs (status, started_at);

CREATE TABLE disclosures (
    rcept_no VARCHAR(14) PRIMARY KEY,
    corp_code VARCHAR(8) NOT NULL REFERENCES companies (corp_code) ON DELETE RESTRICT,
    report_nm VARCHAR(500) NOT NULL,
    rcept_dt DATE NOT NULL,
    report_type VARCHAR(40),
    rm VARCHAR(100),
    source_url TEXT NOT NULL,
    first_seen_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_disclosures_rcept_no CHECK (rcept_no ~ '^[0-9]{14}$'),
    CONSTRAINT ck_disclosures_seen_order CHECK (last_seen_at >= first_seen_at),
    CONSTRAINT uq_disclosures_company_context UNIQUE (rcept_no, corp_code)
);

CREATE INDEX ix_disclosures_company_date ON disclosures (corp_code, rcept_dt DESC);

CREATE TABLE ingest_run_items (
    item_id UUID PRIMARY KEY,
    ingest_run_id UUID NOT NULL REFERENCES ingest_runs (ingest_run_id) ON DELETE RESTRICT,
    corp_code VARCHAR(8) NOT NULL,
    rcept_no VARCHAR(14),
    fiscal_year SMALLINT,
    reprt_code VARCHAR(5),
    fs_scope VARCHAR(3),
    status VARCHAR(16) NOT NULL,
    row_count INTEGER,
    provider_status VARCHAR(40),
    safe_error_code VARCHAR(80),
    started_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMPTZ,
    CONSTRAINT fk_ingest_item_run_company FOREIGN KEY (ingest_run_id, corp_code)
        REFERENCES ingest_runs (ingest_run_id, corp_code) ON DELETE RESTRICT,
    CONSTRAINT fk_ingest_item_disclosure_company FOREIGN KEY (rcept_no, corp_code)
        REFERENCES disclosures (rcept_no, corp_code) ON DELETE RESTRICT,
    CONSTRAINT ck_ingest_items_status CHECK (status IN ('RUNNING', 'SUCCEEDED', 'PARTIAL', 'FAILED', 'SKIPPED')),
    CONSTRAINT ck_ingest_items_scope CHECK (fs_scope IS NULL OR fs_scope IN ('CFS', 'OFS')),
    CONSTRAINT ck_ingest_items_year CHECK (fiscal_year IS NULL OR fiscal_year BETWEEN 1900 AND 2200),
    CONSTRAINT ck_ingest_items_row_count CHECK (row_count IS NULL OR row_count >= 0),
    CONSTRAINT ck_ingest_items_finished CHECK (finished_at IS NULL OR finished_at >= started_at),
    CONSTRAINT ck_ingest_item_financial_context CHECK (
        status NOT IN ('SUCCEEDED', 'PARTIAL')
        OR fiscal_year IS NULL
        OR (reprt_code IS NOT NULL AND fs_scope IS NOT NULL)
    ),
    CONSTRAINT uq_ingest_item_source_context UNIQUE (item_id, corp_code, rcept_no),
    CONSTRAINT uq_ingest_item_raw_context UNIQUE
        (item_id, corp_code, rcept_no, fiscal_year, reprt_code, fs_scope)
);

CREATE INDEX ix_ingest_items_run_status ON ingest_run_items (ingest_run_id, status);
CREATE INDEX ix_ingest_items_rcept ON ingest_run_items (rcept_no) WHERE rcept_no IS NOT NULL;

CREATE TABLE report_selections (
    selection_id UUID PRIMARY KEY,
    corp_code VARCHAR(8) NOT NULL REFERENCES companies (corp_code) ON DELETE RESTRICT,
    fiscal_year SMALLINT NOT NULL,
    reprt_code VARCHAR(5) NOT NULL,
    fs_scope VARCHAR(3) NOT NULL,
    selected_rcept_no VARCHAR(14) NOT NULL,
    rule_version VARCHAR(80) NOT NULL,
    selection_seq INTEGER NOT NULL,
    supersedes_selection_id UUID,
    selected_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_report_selection_company_disclosure FOREIGN KEY (selected_rcept_no, corp_code)
        REFERENCES disclosures (rcept_no, corp_code) ON DELETE RESTRICT,
    CONSTRAINT fk_report_selection_supersedes_context FOREIGN KEY
        (supersedes_selection_id, corp_code, fiscal_year, reprt_code, fs_scope)
        REFERENCES report_selections (selection_id, corp_code, fiscal_year, reprt_code, fs_scope) ON DELETE RESTRICT,
    CONSTRAINT ck_report_selections_year CHECK (fiscal_year BETWEEN 1900 AND 2200),
    CONSTRAINT ck_report_selections_scope CHECK (fs_scope IN ('CFS', 'OFS')),
    CONSTRAINT ck_report_selections_seq CHECK (selection_seq > 0),
    CONSTRAINT uq_report_selection_sequence UNIQUE (corp_code, fiscal_year, reprt_code, fs_scope, selection_seq),
    CONSTRAINT uq_report_selection_superseded UNIQUE (supersedes_selection_id),
    CONSTRAINT uq_report_selection_context UNIQUE (selection_id, corp_code, fiscal_year, fs_scope),
    CONSTRAINT uq_report_selection_full_context UNIQUE (selection_id, corp_code, fiscal_year, reprt_code, fs_scope)
);

CREATE INDEX ix_report_selections_lookup ON report_selections
    (corp_code, fiscal_year, reprt_code, fs_scope, selection_seq DESC);

CREATE FUNCTION corplens_reject_mutation() RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '55000';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_report_selections_append_only
    BEFORE UPDATE OR DELETE ON report_selections
    FOR EACH ROW EXECUTE FUNCTION corplens_reject_mutation();

CREATE TABLE financial_raw_rows (
    raw_row_id UUID PRIMARY KEY,
    ingest_item_id UUID NOT NULL REFERENCES ingest_run_items (item_id) ON DELETE RESTRICT,
    corp_code VARCHAR(8) NOT NULL REFERENCES companies (corp_code) ON DELETE RESTRICT,
    rcept_no VARCHAR(14) NOT NULL,
    bsns_year SMALLINT NOT NULL,
    reprt_code VARCHAR(5) NOT NULL,
    fs_scope VARCHAR(3) NOT NULL,
    sj_div VARCHAR(10) NOT NULL,
    sj_nm VARCHAR(200),
    account_id VARCHAR(200),
    account_nm VARCHAR(500) NOT NULL,
    account_detail VARCHAR(500),
    thstrm_nm VARCHAR(200),
    thstrm_amount TEXT,
    thstrm_add_amount TEXT,
    frmtrm_nm VARCHAR(200),
    frmtrm_amount TEXT,
    frmtrm_add_amount TEXT,
    bfefrmtrm_nm VARCHAR(200),
    bfefrmtrm_amount TEXT,
    bfefrmtrm_add_amount TEXT,
    currency VARCHAR(12),
    provider_row_ordinal INTEGER NOT NULL,
    collected_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_financial_raw_item_source_context FOREIGN KEY
        (ingest_item_id, corp_code, rcept_no, bsns_year, reprt_code, fs_scope)
        REFERENCES ingest_run_items (item_id, corp_code, rcept_no, fiscal_year, reprt_code, fs_scope) ON DELETE RESTRICT,
    CONSTRAINT fk_financial_raw_disclosure_company FOREIGN KEY (rcept_no, corp_code)
        REFERENCES disclosures (rcept_no, corp_code) ON DELETE RESTRICT,
    CONSTRAINT ck_financial_raw_year CHECK (bsns_year BETWEEN 1900 AND 2200),
    CONSTRAINT ck_financial_raw_scope CHECK (fs_scope IN ('CFS', 'OFS')),
    CONSTRAINT ck_financial_raw_ordinal CHECK (provider_row_ordinal >= 0)
);

CREATE INDEX ix_financial_raw_lookup ON financial_raw_rows
    (corp_code, bsns_year, reprt_code, fs_scope, rcept_no);
CREATE INDEX ix_financial_raw_ingest_item ON financial_raw_rows (ingest_item_id);
