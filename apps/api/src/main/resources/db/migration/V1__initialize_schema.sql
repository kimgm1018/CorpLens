-- Technical marker only. Domain tables are introduced by their owning modules.
CREATE TABLE corplens_schema_marker (
    marker_key VARCHAR(100) PRIMARY KEY,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO corplens_schema_marker (marker_key) VALUES ('initial-schema');
