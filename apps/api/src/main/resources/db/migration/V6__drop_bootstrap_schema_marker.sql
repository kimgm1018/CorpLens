-- V1 is already shared and remains immutable. Remove its non-domain marker in a forward migration.
DROP TABLE corplens_schema_marker;
