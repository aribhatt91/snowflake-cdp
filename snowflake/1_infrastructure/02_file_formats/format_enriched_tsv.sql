-- File format for Snowplow enriched TSV (contract: SNOWPLOW_COLUMNS.md section 5.1).
-- Templated with Jinja. Required variables: database
--
-- Why each option:
--   FIELD_OPTIONALLY_ENCLOSED_BY = NONE  Snowplow TSV is not quoted. The JSON fields
--                                         (contexts, unstruct_event, derived_contexts)
--                                         contain '"', which must be read literally.
--   ESCAPE_UNENCLOSED_FIELD = NONE        Keep backslashes inside JSON as-is.
--   EMPTY_FIELD_AS_NULL = TRUE            Empty positions load as NULL, not ''.
--   ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE A row that isn't exactly 131 fields fails its
--                                         file instead of silently shifting columns.
--   COMPRESSION = GZIP                    Enrich writes gzip-compressed files.
--   MULTI_LINE = FALSE                    One event per line; lets Snowflake parse in parallel.
--
-- IF NOT EXISTS (not OR REPLACE): RAW_EVENTS_PIPE uses this format by name. Replacing it
-- on every deploy would change parsing for the pipe and reset any option left out.
-- To change an option later, use ALTER FILE FORMAT ... SET ... in a reviewed change.
USE ROLE CDP_ADMIN;

CREATE FILE FORMAT IF NOT EXISTS {{ database }}.RAW.SNOWPLOW_TSV_FORMAT
    TYPE = CSV
    FIELD_DELIMITER = '\t'
    RECORD_DELIMITER = '\n'
    SKIP_HEADER = 0
    FIELD_OPTIONALLY_ENCLOSED_BY = NONE
    ESCAPE_UNENCLOSED_FIELD = NONE
    EMPTY_FIELD_AS_NULL = TRUE
    ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE
    MULTI_LINE = FALSE
    COMPRESSION = GZIP
    ENCODING = 'UTF8'
    COMMENT = 'Snowplow enriched TSV (131 fields, gzip, unquoted). Contract: SNOWPLOW_COLUMNS.md';
