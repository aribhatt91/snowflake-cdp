output "database_name" {
  description = "Database name."
  value       = snowflake_database.this.name
}

output "schema_names" {
  description = "Schemas created in the database."
  value       = sort(keys(snowflake_schema.this))
}

output "tsv_file_format_fqn" {
  description = "Fully qualified name of the Snowplow TSV file format (used by the Snowpipe)."
  value       = "${snowflake_database.this.name}.${var.file_format_schema}.${snowflake_file_format_csv.snowplow_tsv.name}"
}
