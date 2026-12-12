-- =============================================================================
-- Pipe    : RAW_EVENTS_PIPE
-- Purpose : Continuously load Snowplow enriched TSV files from S3 into RAW.RAW_EVENTS.
-- Trigger : AUTO_INGEST. S3 sends an event to Snowflake's SQS queue whenever a file
--           lands under the stage prefix; Snowpipe then loads that file (serverless,
--           no warehouse needed).
-- Templated with Jinja. Required variables: database
--
-- Depends on (created earlier by deploy.sh, in this order):
--   1_infrastructure/02_file_formats/format_enriched_tsv.sql  -> RAW.SNOWPLOW_TSV_FORMAT
--   1_infrastructure/03_integrations/storage_integration.sql  -> <ENV>_SNOWPLOW_S3_INTEGRATION
--   2_ingestion/00_tables/1.0.0_create_raw_events.sql         -> RAW.RAW_EVENTS
--   2_ingestion/01_stages/s3_raw_events_stage.sql             -> RAW.SNOWPLOW_ENRICHED_S3_STAGE
--
-- Design decisions
--   * Explicit positional mapping ($1..$131 -> named columns). The TSV has no header,
--     so MATCH_BY_COLUMN_NAME can't be used, and SELECT * would silently shift
--     columns if the layout ever changed. The order below was generated from the
--     table definition and must stay in sync with SNOWPLOW_COLUMNS.md.
--   * Load metadata (_load_file_*) comes from METADATA$ pseudo-columns; _loaded_at
--     is filled by its column DEFAULT.
--   * ON_ERROR is left unset, so the Snowpipe default SKIP_FILE applies: a file with
--     any bad row (e.g. wrong field count) is not loaded at all and shows as failed
--     in COPY_HISTORY. That avoids half-loaded files. Pipes reject ABORT_STATEMENT.
--   * IF NOT EXISTS (not OR REPLACE): recreating a pipe discards its load history,
--     which is what stops files from being loaded twice. See "Changing the pipe"
--     below for the safe procedure.
--   * Files are de-duplicated by Snowpipe by file name for 14 days. Don't rewrite a
--     file in S3 under the same name and expect it to reload.
--
-- Failure alerts (optional, not enabled yet)
--   Add  ERROR_INTEGRATION = <SNS_NOTIFICATION_INTEGRATION>  after AUTO_INGEST once an
--   outbound SNS notification integration exists, to get a message for every failed file.
-- =============================================================================

USE ROLE CDP_ADMIN;

CREATE PIPE IF NOT EXISTS {{ database }}.RAW.RAW_EVENTS_PIPE
    AUTO_INGEST = TRUE
    COMMENT = 'Auto-ingest Snowplow enriched TSV from S3 into RAW.RAW_EVENTS. Created by automated Snowpipe setup with Snowflake CoCo'
AS
    COPY INTO {{ database }}.RAW.RAW_EVENTS (
            app_id,
            platform,
            etl_tstamp,
            collector_tstamp,
            dvce_created_tstamp,
            event,
            event_id,
            txn_id,
            name_tracker,
            v_tracker,
            v_collector,
            v_etl,
            user_id,
            user_ipaddress,
            user_fingerprint,
            domain_userid,
            domain_sessionidx,
            network_userid,
            geo_country,
            geo_region,
            geo_city,
            geo_zipcode,
            geo_latitude,
            geo_longitude,
            geo_region_name,
            ip_isp,
            ip_organization,
            ip_domain,
            ip_netspeed,
            page_url,
            page_title,
            page_referrer,
            page_urlscheme,
            page_urlhost,
            page_urlport,
            page_urlpath,
            page_urlquery,
            page_urlfragment,
            refr_urlscheme,
            refr_urlhost,
            refr_urlport,
            refr_urlpath,
            refr_urlquery,
            refr_urlfragment,
            refr_medium,
            refr_source,
            refr_term,
            mkt_medium,
            mkt_source,
            mkt_term,
            mkt_content,
            mkt_campaign,
            contexts,
            se_category,
            se_action,
            se_label,
            se_property,
            se_value,
            unstruct_event,
            tr_orderid,
            tr_affiliation,
            tr_total,
            tr_tax,
            tr_shipping,
            tr_city,
            tr_state,
            tr_country,
            ti_orderid,
            ti_sku,
            ti_name,
            ti_category,
            ti_price,
            ti_quantity,
            pp_xoffset_min,
            pp_xoffset_max,
            pp_yoffset_min,
            pp_yoffset_max,
            useragent,
            br_name,
            br_family,
            br_version,
            br_type,
            br_renderengine,
            br_lang,
            br_features_pdf,
            br_features_flash,
            br_features_java,
            br_features_director,
            br_features_quicktime,
            br_features_realplayer,
            br_features_windowsmedia,
            br_features_gears,
            br_features_silverlight,
            br_cookies,
            br_colordepth,
            br_viewwidth,
            br_viewheight,
            os_name,
            os_family,
            os_manufacturer,
            os_timezone,
            dvce_type,
            dvce_ismobile,
            dvce_screenwidth,
            dvce_screenheight,
            doc_charset,
            doc_width,
            doc_height,
            tr_currency,
            tr_total_base,
            tr_tax_base,
            tr_shipping_base,
            ti_currency,
            ti_price_base,
            base_currency,
            geo_timezone,
            mkt_clickid,
            mkt_network,
            etl_tags,
            dvce_sent_tstamp,
            refr_domain_userid,
            refr_device_tstamp,
            derived_contexts,
            domain_sessionid,
            derived_tstamp,
            event_vendor,
            event_name,
            event_format,
            event_version,
            event_fingerprint,
            true_tstamp,
            _load_file_name,
            _load_file_row_number,
            _load_file_last_modified
    )
    FROM (
        SELECT
            $1,     -- app_id
            $2,     -- platform
            $3,     -- etl_tstamp
            $4,     -- collector_tstamp
            $5,     -- dvce_created_tstamp
            $6,     -- event
            $7,     -- event_id
            $8,     -- txn_id
            $9,     -- name_tracker
            $10,    -- v_tracker
            $11,    -- v_collector
            $12,    -- v_etl
            $13,    -- user_id
            $14,    -- user_ipaddress
            $15,    -- user_fingerprint
            $16,    -- domain_userid
            $17,    -- domain_sessionidx
            $18,    -- network_userid
            $19,    -- geo_country
            $20,    -- geo_region
            $21,    -- geo_city
            $22,    -- geo_zipcode
            $23,    -- geo_latitude
            $24,    -- geo_longitude
            $25,    -- geo_region_name
            $26,    -- ip_isp
            $27,    -- ip_organization
            $28,    -- ip_domain
            $29,    -- ip_netspeed
            $30,    -- page_url
            $31,    -- page_title
            $32,    -- page_referrer
            $33,    -- page_urlscheme
            $34,    -- page_urlhost
            $35,    -- page_urlport
            $36,    -- page_urlpath
            $37,    -- page_urlquery
            $38,    -- page_urlfragment
            $39,    -- refr_urlscheme
            $40,    -- refr_urlhost
            $41,    -- refr_urlport
            $42,    -- refr_urlpath
            $43,    -- refr_urlquery
            $44,    -- refr_urlfragment
            $45,    -- refr_medium
            $46,    -- refr_source
            $47,    -- refr_term
            $48,    -- mkt_medium
            $49,    -- mkt_source
            $50,    -- mkt_term
            $51,    -- mkt_content
            $52,    -- mkt_campaign
            $53,    -- contexts
            $54,    -- se_category
            $55,    -- se_action
            $56,    -- se_label
            $57,    -- se_property
            $58,    -- se_value
            $59,    -- unstruct_event
            $60,    -- tr_orderid
            $61,    -- tr_affiliation
            $62,    -- tr_total
            $63,    -- tr_tax
            $64,    -- tr_shipping
            $65,    -- tr_city
            $66,    -- tr_state
            $67,    -- tr_country
            $68,    -- ti_orderid
            $69,    -- ti_sku
            $70,    -- ti_name
            $71,    -- ti_category
            $72,    -- ti_price
            $73,    -- ti_quantity
            $74,    -- pp_xoffset_min
            $75,    -- pp_xoffset_max
            $76,    -- pp_yoffset_min
            $77,    -- pp_yoffset_max
            $78,    -- useragent
            $79,    -- br_name
            $80,    -- br_family
            $81,    -- br_version
            $82,    -- br_type
            $83,    -- br_renderengine
            $84,    -- br_lang
            $85,    -- br_features_pdf
            $86,    -- br_features_flash
            $87,    -- br_features_java
            $88,    -- br_features_director
            $89,    -- br_features_quicktime
            $90,    -- br_features_realplayer
            $91,    -- br_features_windowsmedia
            $92,    -- br_features_gears
            $93,    -- br_features_silverlight
            $94,    -- br_cookies
            $95,    -- br_colordepth
            $96,    -- br_viewwidth
            $97,    -- br_viewheight
            $98,    -- os_name
            $99,    -- os_family
            $100,   -- os_manufacturer
            $101,   -- os_timezone
            $102,   -- dvce_type
            $103,   -- dvce_ismobile
            $104,   -- dvce_screenwidth
            $105,   -- dvce_screenheight
            $106,   -- doc_charset
            $107,   -- doc_width
            $108,   -- doc_height
            $109,   -- tr_currency
            $110,   -- tr_total_base
            $111,   -- tr_tax_base
            $112,   -- tr_shipping_base
            $113,   -- ti_currency
            $114,   -- ti_price_base
            $115,   -- base_currency
            $116,   -- geo_timezone
            $117,   -- mkt_clickid
            $118,   -- mkt_network
            $119,   -- etl_tags
            $120,   -- dvce_sent_tstamp
            $121,   -- refr_domain_userid
            $122,   -- refr_device_tstamp
            $123,   -- derived_contexts
            $124,   -- domain_sessionid
            $125,   -- derived_tstamp
            $126,   -- event_vendor
            $127,   -- event_name
            $128,   -- event_format
            $129,   -- event_version
            $130,   -- event_fingerprint
            $131,   -- true_tstamp
            METADATA$FILENAME,
            METADATA$FILE_ROW_NUMBER,
            METADATA$FILE_LAST_MODIFIED
        FROM @{{ database }}.RAW.SNOWPLOW_ENRICHED_S3_STAGE/
    )
    FILE_FORMAT = (FORMAT_NAME = '{{ database }}.RAW.SNOWPLOW_TSV_FORMAT');

-- =============================================================================
-- Run book (reference only; nothing below is executed - it's all comments)
-- Replace <DB> with CDP_DEV / CDP_STAGE / CDP_PROD.
-- =============================================================================
--
-- 1. One-time AWS wiring after the first deploy (required, otherwise nothing loads)
--      DESC PIPE <DB>.RAW.RAW_EVENTS_PIPE;
--    Copy the value of notification_channel (an SQS queue ARN). In the S3 bucket:
--    Properties -> Event notifications -> Create event notification
--      Event types : All object create events (s3:ObjectCreated:*)
--      Prefix      : the same prefix as the stage URL (s3_prefix)
--      Destination : SQS queue -> paste the ARN
--    If the bucket already has a notification on that prefix, use SNS fan-out instead
--    (recreate the pipe with AWS_SNS_TOPIC = '<topic arn>').
--
-- 2. Health check
--      SELECT SYSTEM$PIPE_STATUS('<DB>.RAW.RAW_EVENTS_PIPE');
--    executionState should be RUNNING; pendingFileCount should drain to 0.
--
-- 3. What loaded / what failed (last 24 hours)
--      SELECT file_name, status, row_count, row_parsed, first_error_message, last_load_time
--      FROM TABLE(<DB>.INFORMATION_SCHEMA.COPY_HISTORY(
--          TABLE_NAME => '<DB>.RAW.RAW_EVENTS',
--          START_TIME => DATEADD('hour', -24, CURRENT_TIMESTAMP())))
--      ORDER BY last_load_time DESC;
--
-- 4. Pause / resume (e.g. during an incident or a schema change)
--      ALTER PIPE <DB>.RAW.RAW_EVENTS_PIPE SET PIPE_EXECUTION_PAUSED = TRUE;
--      ALTER PIPE <DB>.RAW.RAW_EVENTS_PIPE SET PIPE_EXECUTION_PAUSED = FALSE;
--
-- 5. Backfill files that landed before the S3 notification existed
--    Only files staged in the last 7 days are eligible. Keep it bounded to a prefix:
--      ALTER PIPE <DB>.RAW.RAW_EVENTS_PIPE REFRESH PREFIX = '<sub/folder/>';
--    Older files: run a one-off COPY INTO with the same SELECT as above on a warehouse.
--
-- 6. Changing the pipe definition (e.g. a column is added)
--    Editing this file does nothing once the pipe exists (IF NOT EXISTS). Instead:
--      a. Pause the pipe (step 4) and wait for pendingFileCount = 0 (step 2).
--      b. Note the time T, then CREATE OR REPLACE PIPE with the new definition.
--      c. Load files that arrived between T and now with a bounded REFRESH (step 5).
--    Recreating the pipe resets its load history, so an unbounded REFRESH could
--    load files a second time.
-- =============================================================================
