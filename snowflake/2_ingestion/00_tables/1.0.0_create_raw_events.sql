-- =============================================================================
-- Table   : RAW_EVENTS
-- Purpose : Raw landing table for Snowplow enriched TSV events (Snowpipe target).
-- Contract: SNOWPLOW_COLUMNS.md - 131 positional fields, no header, tab-delimited.
--
-- Design notes
--   * Every source field is VARCHAR. Typing, parsing and validation happen
--     downstream, so a bad value never rejects a whole file at load time.
--   * contexts (pos 53), unstruct_event (pos 59) and derived_contexts (pos 123)
--     hold JSON (arrays of objects / an object). They are stored as raw strings
--     here and parsed downstream, e.g. TRY_PARSE_JSON(contexts) + LATERAL FLATTEN.
--   * Column order matches TSV position order exactly (1-based positions are in
--     the column comments). Do not reorder columns; the COPY INTO projection
--     must map $1..$131 explicitly.
--   * _LOAD_* columns are operational metadata and are NOT part of the TSV
--     contract. Populate them from METADATA$ pseudo-columns in COPY INTO.
--   * CREATE TABLE IF NOT EXISTS keeps redeploys from dropping loaded data.
--     Schema changes must go through explicit ALTER TABLE migrations.
--   * Templated with Jinja. Required variables: database
-- =============================================================================

USE ROLE CDP_ADMIN;

CREATE TABLE IF NOT EXISTS {{ database }}.RAW.raw_events (
    -- Application and platform
    app_id                      VARCHAR COMMENT 'Pos 1: Application identifier configured in the tracker',
    platform                    VARCHAR COMMENT 'Pos 2: Platform identifier (web, mob, app, ...)',
    etl_tstamp                  VARCHAR COMMENT 'Pos 3: Timestamp the event was processed by Enrich',
    collector_tstamp            VARCHAR COMMENT 'Pos 4: Timestamp the Collector received the event',
    dvce_created_tstamp         VARCHAR COMMENT 'Pos 5: Timestamp the event was created on the device',
    event                       VARCHAR COMMENT 'Pos 6: Snowplow event type (page_view, page_ping, struct, ...)',
    event_id                    VARCHAR COMMENT 'Pos 7: Event UUID; event-level deduplication key',
    txn_id                      VARCHAR COMMENT 'Pos 8: Transaction identifier',
    name_tracker                VARCHAR COMMENT 'Pos 9: Tracker namespace',
    v_tracker                   VARCHAR COMMENT 'Pos 10: Tracker version',
    v_collector                 VARCHAR COMMENT 'Pos 11: Collector version',
    v_etl                       VARCHAR COMMENT 'Pos 12: Enrich version',

    -- User
    user_id                     VARCHAR COMMENT 'Pos 13: Custom business user identifier',
    user_ipaddress              VARCHAR COMMENT 'Pos 14: IP address seen by the Collector (PII)',
    user_fingerprint            VARCHAR COMMENT 'Pos 15: Legacy fingerprint; not a durable identity key',
    domain_userid               VARCHAR COMMENT 'Pos 16: Tracker-generated anonymous domain user ID',
    domain_sessionidx           VARCHAR COMMENT 'Pos 17: Session index for the domain user',
    network_userid              VARCHAR COMMENT 'Pos 18: Collector-generated network user ID',

    -- Geo / IP
    geo_country                 VARCHAR COMMENT 'Pos 19: Derived country code',
    geo_region                  VARCHAR COMMENT 'Pos 20: Derived region',
    geo_city                    VARCHAR COMMENT 'Pos 21: Derived city',
    geo_zipcode                 VARCHAR COMMENT 'Pos 22: Derived postal code',
    geo_latitude                VARCHAR COMMENT 'Pos 23: Derived latitude',
    geo_longitude               VARCHAR COMMENT 'Pos 24: Derived longitude',
    geo_region_name             VARCHAR COMMENT 'Pos 25: Derived region name',
    ip_isp                      VARCHAR COMMENT 'Pos 26: ISP derived from IP',
    ip_organization             VARCHAR COMMENT 'Pos 27: Organisation derived from IP',
    ip_domain                   VARCHAR COMMENT 'Pos 28: Domain derived from IP',
    ip_netspeed                 VARCHAR COMMENT 'Pos 29: Network speed classification',

    -- Page
    page_url                    VARCHAR COMMENT 'Pos 30: Page URL',
    page_title                  VARCHAR COMMENT 'Pos 31: Page title',
    page_referrer               VARCHAR COMMENT 'Pos 32: Referring page URL',
    page_urlscheme              VARCHAR COMMENT 'Pos 33: Page URL scheme',
    page_urlhost                VARCHAR COMMENT 'Pos 34: Page URL host',
    page_urlport                VARCHAR COMMENT 'Pos 35: Page URL port',
    page_urlpath                VARCHAR COMMENT 'Pos 36: Page URL path',
    page_urlquery               VARCHAR COMMENT 'Pos 37: Page URL query string (may contain sensitive values)',
    page_urlfragment            VARCHAR COMMENT 'Pos 38: Page URL fragment',

    -- Referrer
    refr_urlscheme              VARCHAR COMMENT 'Pos 39: Referrer URL scheme',
    refr_urlhost                VARCHAR COMMENT 'Pos 40: Referrer URL host',
    refr_urlport                VARCHAR COMMENT 'Pos 41: Referrer URL port',
    refr_urlpath                VARCHAR COMMENT 'Pos 42: Referrer URL path',
    refr_urlquery               VARCHAR COMMENT 'Pos 43: Referrer URL query string',
    refr_urlfragment            VARCHAR COMMENT 'Pos 44: Referrer URL fragment',
    refr_medium                 VARCHAR COMMENT 'Pos 45: Referrer medium',
    refr_source                 VARCHAR COMMENT 'Pos 46: Referrer source',
    refr_term                   VARCHAR COMMENT 'Pos 47: Referrer search term',

    -- Marketing
    mkt_medium                  VARCHAR COMMENT 'Pos 48: Marketing medium',
    mkt_source                  VARCHAR COMMENT 'Pos 49: Marketing source',
    mkt_term                    VARCHAR COMMENT 'Pos 50: Marketing term',
    mkt_content                 VARCHAR COMMENT 'Pos 51: Marketing content',
    mkt_campaign                VARCHAR COMMENT 'Pos 52: Marketing campaign',

    -- Custom contexts (JSON array of self-describing entities, raw string)
    contexts                    VARCHAR COMMENT 'Pos 53 (0-based 52): JSON array of context entities, stored as raw string',

    -- Structured event
    se_category                 VARCHAR COMMENT 'Pos 54: Structured event category',
    se_action                   VARCHAR COMMENT 'Pos 55: Structured event action',
    se_label                    VARCHAR COMMENT 'Pos 56: Structured event label',
    se_property                 VARCHAR COMMENT 'Pos 57: Structured event property',
    se_value                    VARCHAR COMMENT 'Pos 58: Structured event value',

    -- Self-describing event (JSON object, raw string)
    unstruct_event              VARCHAR COMMENT 'Pos 59 (0-based 58): Self-describing event JSON object, stored as raw string',

    -- Ecommerce transaction
    tr_orderid                  VARCHAR COMMENT 'Pos 60: Transaction order ID',
    tr_affiliation              VARCHAR COMMENT 'Pos 61: Transaction affiliation',
    tr_total                    VARCHAR COMMENT 'Pos 62: Transaction total',
    tr_tax                      VARCHAR COMMENT 'Pos 63: Transaction tax',
    tr_shipping                 VARCHAR COMMENT 'Pos 64: Transaction shipping',
    tr_city                     VARCHAR COMMENT 'Pos 65: Transaction city',
    tr_state                    VARCHAR COMMENT 'Pos 66: Transaction state',
    tr_country                  VARCHAR COMMENT 'Pos 67: Transaction country',

    -- Ecommerce transaction item
    ti_orderid                  VARCHAR COMMENT 'Pos 68: Transaction item order ID',
    ti_sku                      VARCHAR COMMENT 'Pos 69: Transaction item SKU',
    ti_name                     VARCHAR COMMENT 'Pos 70: Transaction item name',
    ti_category                 VARCHAR COMMENT 'Pos 71: Transaction item category',
    ti_price                    VARCHAR COMMENT 'Pos 72: Transaction item price',
    ti_quantity                 VARCHAR COMMENT 'Pos 73: Transaction item quantity',

    -- Page pings
    pp_xoffset_min              VARCHAR COMMENT 'Pos 74: Minimum horizontal page-ping offset',
    pp_xoffset_max              VARCHAR COMMENT 'Pos 75: Maximum horizontal page-ping offset',
    pp_yoffset_min              VARCHAR COMMENT 'Pos 76: Minimum vertical page-ping offset',
    pp_yoffset_max              VARCHAR COMMENT 'Pos 77: Maximum vertical page-ping offset',

    -- Browser
    useragent                   VARCHAR COMMENT 'Pos 78: Raw user-agent string (potentially identifying)',
    br_name                     VARCHAR COMMENT 'Pos 79: Browser name',
    br_family                   VARCHAR COMMENT 'Pos 80: Browser family',
    br_version                  VARCHAR COMMENT 'Pos 81: Browser version',
    br_type                     VARCHAR COMMENT 'Pos 82: Browser type',
    br_renderengine             VARCHAR COMMENT 'Pos 83: Browser rendering engine',
    br_lang                     VARCHAR COMMENT 'Pos 84: Browser language',
    br_features_pdf             VARCHAR COMMENT 'Pos 85: Browser PDF capability',
    br_features_flash           VARCHAR COMMENT 'Pos 86: Browser Flash capability (legacy)',
    br_features_java            VARCHAR COMMENT 'Pos 87: Browser Java capability (legacy)',
    br_features_director        VARCHAR COMMENT 'Pos 88: Browser Director capability (legacy)',
    br_features_quicktime       VARCHAR COMMENT 'Pos 89: Browser QuickTime capability (legacy)',
    br_features_realplayer      VARCHAR COMMENT 'Pos 90: Browser RealPlayer capability (legacy)',
    br_features_windowsmedia    VARCHAR COMMENT 'Pos 91: Browser Windows Media capability (legacy)',
    br_features_gears           VARCHAR COMMENT 'Pos 92: Browser Gears capability (legacy)',
    br_features_silverlight     VARCHAR COMMENT 'Pos 93: Browser Silverlight capability (legacy)',
    br_cookies                  VARCHAR COMMENT 'Pos 94: Browser cookies enabled',
    br_colordepth               VARCHAR COMMENT 'Pos 95: Browser colour depth',
    br_viewwidth                VARCHAR COMMENT 'Pos 96: Browser viewport width',
    br_viewheight               VARCHAR COMMENT 'Pos 97: Browser viewport height',

    -- Operating system
    os_name                     VARCHAR COMMENT 'Pos 98: Operating system name',
    os_family                   VARCHAR COMMENT 'Pos 99: Operating system family',
    os_manufacturer             VARCHAR COMMENT 'Pos 100: Operating system manufacturer',
    os_timezone                 VARCHAR COMMENT 'Pos 101: Operating system timezone',

    -- Device
    dvce_type                   VARCHAR COMMENT 'Pos 102: Device type',
    dvce_ismobile               VARCHAR COMMENT 'Pos 103: Device is mobile',
    dvce_screenwidth            VARCHAR COMMENT 'Pos 104: Device screen width',
    dvce_screenheight           VARCHAR COMMENT 'Pos 105: Device screen height',

    -- Document
    doc_charset                 VARCHAR COMMENT 'Pos 106: Document character encoding',
    doc_width                   VARCHAR COMMENT 'Pos 107: Document width',
    doc_height                  VARCHAR COMMENT 'Pos 108: Document height',

    -- Currency
    tr_currency                 VARCHAR COMMENT 'Pos 109: Transaction currency',
    tr_total_base               VARCHAR COMMENT 'Pos 110: Transaction total in base currency',
    tr_tax_base                 VARCHAR COMMENT 'Pos 111: Transaction tax in base currency',
    tr_shipping_base            VARCHAR COMMENT 'Pos 112: Transaction shipping in base currency',
    ti_currency                 VARCHAR COMMENT 'Pos 113: Transaction item currency',
    ti_price_base               VARCHAR COMMENT 'Pos 114: Transaction item price in base currency',
    base_currency               VARCHAR COMMENT 'Pos 115: Base currency used for conversion',

    -- Misc
    geo_timezone                VARCHAR COMMENT 'Pos 116: Derived timezone',
    mkt_clickid                 VARCHAR COMMENT 'Pos 117: Marketing click ID',
    mkt_network                 VARCHAR COMMENT 'Pos 118: Marketing network',
    etl_tags                    VARCHAR COMMENT 'Pos 119: Enrichment/ETL tags',
    dvce_sent_tstamp            VARCHAR COMMENT 'Pos 120: Timestamp the event was sent from the device',
    refr_domain_userid          VARCHAR COMMENT 'Pos 121: Referring domain user ID',
    refr_device_tstamp          VARCHAR COMMENT 'Pos 122: Referring device timestamp',

    -- Derived contexts (JSON array of self-describing entities, raw string)
    derived_contexts            VARCHAR COMMENT 'Pos 123 (0-based 122): JSON array of enrichment-derived entities, stored as raw string',

    -- Session and event metadata
    domain_sessionid            VARCHAR COMMENT 'Pos 124: Session UUID',
    derived_tstamp              VARCHAR COMMENT 'Pos 125: Best-available derived event timestamp',
    event_vendor                VARCHAR COMMENT 'Pos 126: Event schema vendor',
    event_name                  VARCHAR COMMENT 'Pos 127: Event schema name',
    event_format                VARCHAR COMMENT 'Pos 128: Event schema format',
    event_version               VARCHAR COMMENT 'Pos 129: Event schema version',
    event_fingerprint           VARCHAR COMMENT 'Pos 130: Event payload fingerprint',
    true_tstamp                 VARCHAR COMMENT 'Pos 131: True event timestamp',

    -- Operational load metadata (not part of the TSV contract)
    _load_file_name             VARCHAR       COMMENT 'Source file path (METADATA$FILENAME)',
    _load_file_row_number       NUMBER(38, 0) COMMENT 'Row number within the source file (METADATA$FILE_ROW_NUMBER)',
    _load_file_last_modified    TIMESTAMP_LTZ COMMENT 'Source file last-modified time (METADATA$FILE_LAST_MODIFIED)',
    _loaded_at                  TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP() COMMENT 'Time the row was loaded into Snowflake'
)
CHANGE_TRACKING = TRUE
COMMENT = 'Raw Snowplow enriched events (131-field TSV contract, all source fields as VARCHAR). Source: S3 via Snowpipe. Contract: SNOWPLOW_COLUMNS.md';
