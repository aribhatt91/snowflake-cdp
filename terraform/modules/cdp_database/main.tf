# One CDP environment database: database, managed-access schemas and Snowplow file formats.
# Mirrors 1_infrastructure/00_databases, 01_schemas and 02_file_formats.
#
# Everything is created by the cdp_admin provider (role CDP_ADMIN), so CDP_ADMIN owns it
# from the start. The SQL version creates objects as SYSADMIN and then runs GRANT OWNERSHIP;
# ownership transfers are hard to express idempotently in Terraform, so we avoid them.

resource "snowflake_database" "this" {
  provider = snowflake.cdp_admin

  name                        = var.database_name
  comment                     = var.database_comment
  data_retention_time_in_days = var.data_retention_days

  lifecycle {
    # Dropping a database drops all data in it. Remove this only on purpose.
    prevent_destroy = true
  }
}

resource "snowflake_schema" "this" {
  provider = snowflake.cdp_admin
  for_each = var.schemas

  database            = snowflake_database.this.name
  name                = each.key
  comment             = each.value.comment
  with_managed_access = "true"

  data_retention_time_in_days = var.data_retention_days

  lifecycle {
    prevent_destroy = true
  }
}

# Optional: remove the default PUBLIC schema to enforce schema governance.
# snowflake_execute runs raw SQL; `revert` runs if this resource is destroyed.
resource "snowflake_execute" "drop_public_schema" {
  provider = snowflake.cdp_admin
  count    = var.drop_public_schema ? 1 : 0

  execute = "DROP SCHEMA IF EXISTS \"${snowflake_database.this.name}\".\"PUBLIC\""
  revert  = "CREATE SCHEMA IF NOT EXISTS \"${snowflake_database.this.name}\".\"PUBLIC\""
}

# --- Snowplow file formats -----------------------------------------------------

# Enriched TSV: matches SNOWPLOW_COLUMNS.md section 5.1 and
# 1_infrastructure/02_file_formats/format_enriched_tsv.sql (see that file for the
# reasoning behind each option).
resource "snowflake_file_format_csv" "snowplow_tsv" {
  provider = snowflake.cdp_admin

  database = snowflake_database.this.name
  schema   = snowflake_schema.this[var.file_format_schema].name
  name     = "SNOWPLOW_TSV_FORMAT"

  field_delimiter                = "\t"
  record_delimiter               = "\n"
  skip_header                    = 0
  field_optionally_enclosed_by   = "NONE"
  escape_unenclosed_field        = "NONE"
  empty_field_as_null            = "true"
  error_on_column_count_mismatch = "true"
  multi_line                     = "false"
  compression                    = "GZIP"
  encoding                       = "UTF8"
  comment                        = "Snowplow enriched TSV (131 fields, gzip, unquoted). Contract: SNOWPLOW_COLUMNS.md"
}

resource "snowflake_file_format_json" "snowplow_json" {
  provider = snowflake.cdp_admin

  database    = snowflake_database.this.name
  schema      = snowflake_schema.this[var.file_format_schema].name
  name        = "ENRICHED_JSON_FORMAT"
  compression = "GZIP"
  comment     = "Gzip-compressed Snowplow enriched JSON."
}
