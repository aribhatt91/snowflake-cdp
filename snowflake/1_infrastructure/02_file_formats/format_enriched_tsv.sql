-- File format for Snowplow enriched TSV.
-- Templated with Jinja. Required variables: database
USE ROLE CDP_ADMIN;

CREATE OR REPLACE FILE FORMAT {{ database }}.RAW.SNOWPLOW_TSV_FORMAT
    TYPE = CSV
    FIELD_DELIMITER = '\t'
    SKIP_HEADER = 0
    EMPTY_FIELD_AS_NULL = FALSE
    FIELD_OPTIONALLY_ENCLOSED_BY = '"';
