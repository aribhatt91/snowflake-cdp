-- File format for gzip-compressed Snowplow enriched JSON.
-- Templated with Jinja. Required variables: database
USE ROLE CDP_ADMIN;

CREATE OR REPLACE FILE FORMAT {{ database }}.RAW.ENRICHED_JSON_FORMAT
    TYPE = JSON
    COMPRESSION = GZIP;
