output "database_name" {
  description = "Environment database."
  value       = module.database.database_name
}

output "tsv_file_format_fqn" {
  description = "Snowplow TSV file format used by RAW_EVENTS_PIPE."
  value       = module.database.tsv_file_format_fqn
}

output "storage_integration_name" {
  description = "Storage integration used by the S3 stage in snowflake/2_ingestion."
  value       = module.s3_storage_integration.integration_name
}

output "iam_role_arn" {
  description = "IAM role Snowflake assumes to read the bucket."
  value       = module.s3_storage_integration.iam_role_arn
}

output "snowflake_iam_user_arn" {
  description = "Copy into snowflake_iam_user_arn in terraform.tfvars, then apply again."
  value       = module.s3_storage_integration.snowflake_iam_user_arn
}

output "trust_phase" {
  description = "Shows 'complete' once the IAM role trusts only Snowflake."
  value       = module.s3_storage_integration.trust_phase
}
