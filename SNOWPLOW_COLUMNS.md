# Snowplow Enriched Event TSV and Snowflake Loader — Column Contract

> **Purpose:** This document defines the expected shape of Snowplow Enrich output and how that output is represented when loaded into Snowflake.
>
> **Scope:** Snowplow **Enrich is enabled**. The primary ingestion contract is the canonical enriched TSV written to S3 (typically gzip-compressed) and loaded with Snowpipe. A separate section describes the Snowplow Snowflake Loader's table representation.
>
> **Important:** The TSV is positional and has no header row. The column order below is the canonical enriched event format for the Enrich version pinned by this project. Treat the Enrich version and this manifest as a versioned interface. Before upgrading Enrich, compare its output schema and update this contract deliberately.

## 1. Key decisions and terminology

| Item | Contract |
|---|---|
| Source record | One enriched Snowplow event per TSV row |
| Delimiter | Tab (`\t`) |
| Header | None |
| Compression | Commonly GZIP; compression does not change the TSV schema |
| TSV field count | **131 fields** in the canonical enriched TSV layout documented below |
| TSV custom-data positions | `contexts` at position 53, `unstruct_event` at position 59, `derived_contexts` at position 123 (1-based positions; zero-based offsets 52, 58 and 122) |
| Snowflake Loader | A different representation: atomic event columns plus schema-specific columns for self-describing events and entities/contexts |
| Schema evolution | Pin Enrich and loader versions; do not silently reinterpret positional files after an upgrade |

The words *context* and *entity* are often used together. In Snowplow event data, an entity is an instance of a self-describing schema attached to an event as a context. An unstructured event is a self-describing event payload. These are not extra TSV columns appended at the end: the TSV has dedicated fields for the event's unstructured payload and context arrays.

## 2. Canonical enriched TSV columns

Positions below are **1-based**, matching the physical field position in a TSV row. Snowplow's official TSV reference labels these as zero-based indexes (0–130); add 1 to obtain the physical position. Empty values still occupy their position. The table lists the canonical 131-field enriched event layout. Some fields may be empty for a given event, platform, tracker, or enrichment configuration.

| Position | Column name | Description | Notes |
|---:|---|---|---|
| 1 | `app_id` | Application identifier configured in the tracker. | |
| 2 | `platform` | Platform identifier, e.g. `web`, `mob`, `app`. | |
| 3 | `etl_tstamp` | Timestamp when the event was processed by the Enrich pipeline. | Remove the leading space in this label when implementing: canonical name is `etl_tstamp`. |
| 4 | `collector_tstamp` | Timestamp when the Collector received the event. | |
| 5 | `dvce_created_tstamp` | Timestamp when the event was created on the device/browser. | |
| 6 | `event` | Snowplow event type, e.g. `page_view`, `page_ping`, `struct`. | |
| 7 | `event_id` | UUID identifying this event. | Useful event-level deduplication key. |
| 8 | `txn_id` | Transaction identifier, when supplied. | Often empty. |
| 9 | `name_tracker` | Tracker namespace/name. | |
| 10 | `v_tracker` | Tracker version. |
| 11 | `v_collector` | Collector version. | |
| 12 | `v_etl` | Enrich version. | Pin and record this in the ingestion contract. |
| 13 | `user_id` | Custom business/user identifier set by the implementation. | Not automatically the anonymous browser ID. |
| 14 | `user_ipaddress` | IP address observed by the Collector, subject to configuration/anonymisation. | Sensitive personal data; minimise, protect or suppress as required. |
| 15 | `user_fingerprint` | Legacy/optional fingerprint field. | Do not use as a durable identity key. |
| 16 | `domain_userid` | Tracker-generated anonymous domain/browser identifier. | Commonly persisted by the tracker in `_sp_id` when cookie storage is used. |
| 17 | `domain_sessionidx` | Session index for the domain user. | |
| 18 | `network_userid` | Collector-generated network visitor identifier, when enabled. | Depends on Collector cookie configuration and browser restrictions. |
| 19 | `geo_country` | Derived country code. |
| 20 | `geo_region` | Derived region. | |
| 21 | `geo_city` | Derived city. | |
| 22 | `geo_zipcode` | Derived postal/ZIP code. | |
| 23 | `geo_latitude` | Derived latitude. | |
| 24 | `geo_longitude` | Derived longitude. | |
| 25 | `geo_region_name` | Derived region name. | |
| 26 | `ip_isp` | ISP derived from IP. | |
| 27 | `ip_organization` | Organisation derived from IP. | |
| 28 | `ip_domain` | Domain derived from IP. | |
| 29 | `ip_netspeed` | Network speed classification. | |
| 30 | `page_url` | Page URL. | |
| 31 | `page_title` | Page title. | |
| 32 | `page_referrer` | Referring page URL. | |
| 33 | `page_urlscheme` | URL scheme. | |
| 34 | `page_urlhost` | URL host. | |
| 35 | `page_urlport` | URL port. | |
| 36 | `page_urlpath` | URL path. | |
| 37 | `page_urlquery` | URL query string. | May contain sensitive values; review collection policy. |
| 38 | `page_urlfragment` | URL fragment. | |
| 39 | `refr_urlscheme` | Referrer URL scheme. | |
| 40 | `refr_urlhost` | Referrer URL host. | |
| 41 | `refr_urlport` | Referrer URL port. | |
| 42 | `refr_urlpath` | Referrer URL path. | |
| 43 | `refr_urlquery` | Referrer URL query string. | |
| 44 | `refr_urlfragment` | Referrer URL fragment. | |
| 45 | `refr_medium` | Referrer classification/medium. | |
| 46 | `refr_source` | Referrer source. | |
| 47 | `refr_term` | Referrer search term. | |
| 48 | `mkt_medium` | Marketing medium. | |
| 49 | `mkt_source` | Marketing source. | |
| 50 | `mkt_term` | Marketing term. | |
| 51 | `mkt_content` | Marketing content. | |
| 52 | `mkt_campaign` | Marketing campaign. | |
| 53 | **`contexts`** | Array of attached context/entity JSON objects. | **TSV special field.** See Section 3. |
| 54 | `se_category` | Structured-event category. | Used for legacy structured events. |
| 55 | `se_action` | Structured-event action. | |
| 56 | `se_label` | Structured-event label. | |
| 57 | `se_property` | Structured-event property. | |
| 58 | `se_value` | Structured-event numeric value. | |
| 59 | **`unstruct_event`** | Self-describing unstructured event JSON. | **TSV special field.** See Section 3. |
| 60 | `tr_orderid` | Transaction/order ID. | Ecommerce transaction fields. |
| 61 | `tr_affiliation` | Transaction affiliation. | |
| 62 | `tr_total` | Transaction total. | |
| 63 | `tr_tax` | Transaction tax. | |
| 64 | `tr_shipping` | Transaction shipping amount. | |
| 65 | `tr_city` | Transaction city. | |
| 66 | `tr_state` | Transaction state. | |
| 67 | `tr_country` | Transaction country. | |
| 68 | `ti_orderid` | Transaction-item order ID. | |
| 69 | `ti_sku` | Transaction-item SKU. | |
| 70 | `ti_name` | Transaction-item name. | |
| 71 | `ti_category` | Transaction-item category. | |
| 72 | `ti_price` | Transaction-item price. | |
| 73 | `ti_quantity` | Transaction-item quantity. | |
| 74 | `pp_xoffset_min` | Minimum horizontal page-ping offset. | |
| 75 | `pp_xoffset_max` | Maximum horizontal page-ping offset. | |
| 76 | `pp_yoffset_min` | Minimum vertical page-ping offset. | |
| 77 | `pp_yoffset_max` | Maximum vertical page-ping offset. | |
| 78 | `useragent` | Raw user-agent string. | Potentially identifying; apply privacy controls. |
| 79 | `br_name` | Browser name. | |
| 80 | `br_family` | Browser family. | |
| 81 | `br_version` | Browser version. | |
| 82 | `br_type` | Browser type. | |
| 83 | `br_renderengine` | Browser rendering engine. | |
| 84 | `br_lang` | Browser language. | |
| 85 | `br_features_pdf` | Browser PDF capability. | |
| 86 | `br_features_flash` | Browser Flash capability. | Legacy field. |
| 87 | `br_features_java` | Browser Java capability. | Legacy field. |
| 88 | `br_features_director` | Browser Director capability. | Legacy field. |
| 89 | `br_features_quicktime` | Browser QuickTime capability. | Legacy field. |
| 90 | `br_features_realplayer` | Browser RealPlayer capability. | Legacy field. |
| 91 | `br_features_windowsmedia` | Browser Windows Media capability. | Legacy field. |
| 92 | `br_features_gears` | Browser Gears capability. | Legacy field. |
| 93 | `br_features_silverlight` | Browser Silverlight capability. | Legacy field. |
| 94 | `br_cookies` | Whether browser cookies are enabled. | |
| 95 | `br_colordepth` | Browser colour depth. | |
| 96 | `br_viewwidth` | Browser viewport width. | |
| 97 | `br_viewheight` | Browser viewport height. | |
| 98 | `os_name` | Operating-system name. | |
| 99 | `os_family` | Operating-system family. | |
| 100 | `os_manufacturer` | Operating-system manufacturer. | |
| 101 | `os_timezone` | Operating-system/browser timezone. | |
| 102 | `dvce_type` | Device type. | |
| 103 | `dvce_ismobile` | Whether device is mobile. | |
| 104 | `dvce_screenwidth` | Device screen width. | |
| 105 | `dvce_screenheight` | Device screen height. | |
| 106 | `doc_charset` | Document character encoding. | |
| 107 | `doc_width` | Document width. | |
| 108 | `doc_height` | Document height. | |
| 109 | `tr_currency` | Transaction currency. | |
| 110 | `tr_total_base` | Transaction total converted to base currency. | Requires relevant currency enrichment/configuration. |
| 111 | `tr_tax_base` | Transaction tax converted to base currency. | |
| 112 | `tr_shipping_base` | Transaction shipping converted to base currency. | |
| 113 | `ti_currency` | Transaction-item currency. | |
| 114 | `ti_price_base` | Item price converted to base currency. | |
| 115 | `base_currency` | Base currency used for conversion. | |
| 116 | `geo_timezone` | Derived timezone. | |
| 117 | `mkt_clickid` | Marketing click identifier. | |
| 118 | `mkt_network` | Marketing network. | |
| 119 | `etl_tags` | Enrichment/ETL tags. | |
| 120 | `dvce_sent_tstamp` | Timestamp the event was sent from the device. | |
| 121 | `refr_domain_userid` | Referring domain's user identifier, when available. | |
| 122 | `refr_device_tstamp` | Referring device timestamp, when available. | |
| 123 | **`derived_contexts`** | Array of derived context/entity JSON objects. | **TSV special field.** See Section 3. |
| 124 | `domain_sessionid` | Session UUID. | |
| 125 | `derived_tstamp` | Best-available derived event timestamp. | Often used for event-time analysis; document timestamp policy. |
| 126 | `event_vendor` | Vendor of the event schema. | Self-describing event metadata. |
| 127 | `event_name` | Name of the event schema. | |
| 128 | `event_format` | Schema format. | |
| 129 | `event_version` | Schema version. | |
| 130 | `event_fingerprint` | Fingerprint of event payload. | Useful for diagnostics/deduplication analysis; not a visitor ID. |
| 131 | `true_tstamp` | True event timestamp, when supplied. | |
| 

> **Implementation gate:** This table is a project working manifest, not a substitute for the exact schema shipped with the pinned Enrich release. In particular, validate positions 3, 10, 19 and 131 against the Enrich version actually deployed. The canonical Snowplow TSV field names and order must be taken from the matching Snowplow release/schema artifact before production COPY statements are generated.

## 3. Special TSV fields: contexts, unstructured events and derived contexts

These fields carry JSON inside a TSV field. They are not expanded into a variable number of physical TSV columns.

### 3.1 `contexts` — position 53 (zero-based index 52)

Contains an array of context entities attached to the event. A context entity is a JSON object that conforms to a self-describing schema.

Example conceptual value:

```json
[
  {
    "schema": "iglu:com.mycompany/page/jsonschema/1-0-0",
    "data": {
      "page_type": "product",
      "page_category": "medical_devices"
    }
  },
  {
    "schema": "iglu:com.mycompany/site/jsonschema/1-0-0",
    "data": {
      "site_name": "uk",
      "site_section": "products"
    }
  }
]
```

In the TSV row this JSON is encoded as a single field, with TSV/JSON escaping applied as required by the serializer. The array can contain multiple entities, each with its own schema URI and data object.

**Important:** A `page` entity and a `site` entity do not each consume their own TSV position. Both can appear in the one `contexts` field. This is why position 53 (zero-based index 52) can contain both page and site context data.

### 3.2 `unstruct_event` — position 59 (zero-based index 58)

Contains the self-describing event payload for an unstructured event.

Example:

```json
{
  "schema": "iglu:com.mycompany/event_data/jsonschema/1-0-0",
  "data": {
    "event_type": "video_interaction",
    "video_id": "intro-001",
    "action": "play"
  }
}
```

There is one unstructured event payload per event. It is distinct from contexts, which are an array of attached entities.

### 3.3 `derived_contexts` — position 123 (zero-based index 122)

Contains contexts generated by Enrichations rather than directly attached by the tracker. The value is also represented as an array of self-describing entities.

Example conceptual value:

```json
[
  {
    "schema": "iglu:com.snowplowanalytics.snowplow/user_agent_utils/jsonschema/1-0-0",
    "data": {
      "deviceFamily": "Generic Smartphone"
    }
  }
]
```

The exact derived entities depend on enabled enrichments and the Enrich version.

### 3.4 Parsing guidance

For S3 TSV ingestion:

- Keep the three fields as `VARIANT` (or retain their raw string form in a raw landing table and parse into `VARIANT` downstream).
- Do not split `contexts` into a fixed set of columns at ingestion time.
- Flatten arrays with Snowflake `LATERAL FLATTEN` when building entity-specific models.
- Preserve each entity's `schema` URI. It identifies vendor, name, format and version and is required to interpret the corresponding `data`.
- Expect optional/empty fields. Do not infer that a missing context means the event is malformed.

## 4. Snowflake table representation: TSV versus Snowplow Snowflake Loader

These are different physical representations and must not be conflated.

| Aspect | Enriched TSV → Snowpipe | Snowplow Snowflake Loader |
|---|---|---|
| Physical layout | Fixed positional TSV fields; no header | Relational atomic columns plus schema-specific columns |
| Core columns | Canonical enriched event fields | Atomic event columns; exact set depends on the integration/loader version |
| Custom unstructured event | One `unstruct_event` field containing self-describing JSON | Schema-specific column, named `unstruct_event_<vendor>_<name>_<major>` |
| Custom contexts/entities | One `contexts` array field containing all attached entities | Schema-specific column per entity schema, named `contexts_<vendor>_<name>_<major>` |
| Derived contexts | One `derived_contexts` array field | Loader-specific handling; validate the loader version and table schema |
| Number of columns | Fixed TSV field count for the pinned Enrich format | atomic columns plus schema-specific columns for each distinct supported self-describing event/entity schema major version |
| Custom schema evolution | JSON payload remains in the same TSV position; downstream parsing changes as schema evolves | New schema major versions can result in additional physical columns |
| Recommended use | Durable raw/event archive and controlled Snowpipe ingestion | Managed Snowplow-to-Snowflake loading pattern |

### Example: one event schema and two context schemas

Suppose the tracker sends:

- Unstructured event: `com.mycompany/event_data` version `1`
- Context entity: `com.mycompany/page` version `1`
- Context entity: `com.mycompany/site` version `1`

In the TSV, the physical positions remain:

| TSV position | TSV field | Value |
|---:|---|---|
| 53 | `contexts` | Array containing both `page` and `site` entities |
| 59 | `unstruct_event` | The `event_data` self-describing event |
| 123 | `derived_contexts` | Derived entities, if any |

In a Snowplow Snowflake Loader-style table, the schema-specific columns are conceptually:

| Loader column | Content |
|---|---|
| `unstruct_event_com_mycompany_event_data_1` | `event_data` payload |
| `contexts_com_mycompany_page_1` | `page` entity payload |
| `contexts_com_mycompany_site_1` | `site` entity payload |

Thus, in this example, the loader table has **the atomic columns + 3 schema-specific columns (the exact atomic-column count is loader-version dependent)**, assuming those are the three distinct schema columns in the table. This is not a universal maximum: adding another distinct schema major version can add another column.

## 5. Snowflake ingestion contract for the TSV route

### 5.1 File format

For gzip-compressed, tab-delimited enriched TSV, configure a Snowflake file format along these lines:

```sql
CREATE OR REPLACE FILE FORMAT SNOWPLOW_ENRICHED_TSV_GZ
  TYPE = CSV
  FIELD_DELIMITER = '\t'
  RECORD_DELIMITER = '\n'
  COMPRESSION = GZIP
  SKIP_HEADER = 0
  FIELD_OPTIONALLY_ENCLOSED_BY = NONE
  ESCAPE_UNENCLOSED_FIELD = NONE
  EMPTY_FIELD_AS_NULL = TRUE
  ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE;
```

Validate escaping against the actual serialized Enrich output before using this in production. Do not configure the file as JSON: GZIP is only compression; the underlying format is TSV.

### 5.2 Landing table and positional mapping

Recommended pattern:

1. Maintain a version-controlled manifest containing the exact ordered column names for the deployed Enrich release.
2. Generate the Snowflake landing-table DDL and `COPY INTO` projection from that manifest.
3. Load the TSV into a raw landing table with an explicit positional projection.
4. Keep `contexts`, `unstruct_event` and `derived_contexts` as semi-structured `VARIANT` values (or raw strings plus parsed variants).
5. Record file name, load time, Enrich version and pipeline run/batch metadata in operational metadata columns outside the source TSV contract.
6. Quarantine files that have the wrong field count or cannot be parsed; do not silently shift columns.

Do not use `SELECT *` as the long-term contract between positional TSV and the warehouse table. Explicitly map positions to named columns.

### 5.3 Contract/versioning

The deployment should pin and record:

- Snowplow Collector version
- Snowplow Enrich version
- Tracker version
- Enrich output format/schema version
- Snowflake file-format definition version
- Column manifest version and checksum
- Loader version, if the Snowflake Loader is used

Any Enrich upgrade must run a schema-diff and sample-file validation before production deployment.

## 6. Validation checklist

- [ ] Confirm the exact 131-field order against the deployed Enrich release's enriched TSV schema.
- [ ] Generate a sample enriched TSV row and count its tab-separated fields with a TSV-aware parser.
- [ ] Verify that positions 52, 58 and 122 contain the expected JSON payloads.
- [ ] Test multiple context entities in one `contexts` array (e.g. `page` and `site`).
- [ ] Test an event with no contexts and no unstructured event.
- [ ] Test escaping for tabs, quotes, backslashes and newlines inside JSON payloads.
- [ ] Confirm GZIP decompression and Snowflake file-format parsing.
- [ ] Verify that `event_id`, `domain_userid`, `user_id`, `network_userid`, `domain_sessionid`, `collector_tstamp` and `derived_tstamp` map to the intended columns.
- [ ] Confirm privacy handling for IP address, URL query strings, user agent and identifiers.
- [ ] Run a schema-diff whenever Enrich or the loader is upgraded.

## 7. Official Snowplow references

- [Enriched stream TSV file format (canonical header and zero-based field indexes)](https://docs.snowplow.io/docs/destinations/custom-streaming/enriched-tsv-format/).
- [Snowplow atomic event properties / Canonical Event Model](https://docs.snowplow.io/docs/fundamentals/canonical-event/).
- [Snowplow event dictionary / enriched event fields](https://docs.snowplow.io/docs/events/ootb-data/).
- [Snowplow self-describing events](https://docs.snowplow.io/docs/events/).
- [Snowplow custom contexts](https://docs.snowplow.io/docs/events/).
- [Snowplow Enrich](https://docs.snowplow.io/docs/pipeline/enrich/).
- [Snowplow loaders overview](https://docs.snowplow.io/docs/destinations/).
- [Load Snowplow data to Snowflake](https://docs.snowplow.io/docs/destinations/warehouses-lakes/snowflake/).
- [RDB Loader wide-row transformation](https://docs.snowplow.io/docs/api-reference/loaders-storage-targets/snowplow-rdb-loader/transforming-enriched-data/).
- [Schema translation to warehouse column types](https://docs.snowplow.io/docs/api-reference/loaders-storage-targets/schemas-in-warehouse/).
- [Snowflake destination / loader documentation](https://docs.snowplow.io/docs/destinations/warehouses-lakes/snowflake/).
- [Snowflake `COPY INTO` documentation](https://docs.snowflake.com/en/sql-reference/sql/copy-into-table).

> **Release gate:** The positional list above is a working contract reconstructed from the project's current design discussion. Do not promote it to a production contract until the pinned Enrich release's canonical schema confirms every position and field name. In particular, verify the disputed final field and timestamp columns against a real output file. The 131-field TSV layout and the Snowflake Loader's wide-row table model are different contracts.
