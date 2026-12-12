-- External stage over the Snowplow enriched-TSV landing prefix in S3.
-- Templated with Jinja. Required variables: database, env, s3_bucket
-- Optional variables: s3_prefix (default: snowplow/)
--
-- Notes:
--   * The URL must sit inside the storage integration's STORAGE_ALLOWED_LOCATIONS
--     (1_infrastructure/03_integrations/storage_integration.sql), which uses the same
--     bucket and prefix variables.
--   * No FILE_FORMAT on the stage: the pipe names its format explicitly, so the
--     parsing rules live in one place.
--   * IF NOT EXISTS: the pipe references this stage by name; replacing it on every
--     deploy is unnecessary. Change it deliberately with ALTER STAGE if needed.
USE ROLE CDP_ADMIN;

CREATE STAGE IF NOT EXISTS {{ database }}.RAW.SNOWPLOW_ENRICHED_S3_STAGE
    URL = 's3://{{ s3_bucket }}/{{ s3_prefix | default("snowplow/") }}'
    STORAGE_INTEGRATION = {{ env | upper }}_SNOWPLOW_S3_INTEGRATION
    COMMENT = 'Snowplow enriched TSV landing files in S3 ({{ env }}). Created by automated Snowpipe setup with Snowflake CoCo';
