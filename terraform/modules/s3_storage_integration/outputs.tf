output "integration_name" {
  description = "Storage integration name, referenced by the S3 stage in 2_ingestion."
  value       = snowflake_storage_integration_aws.this.name
}

output "iam_role_arn" {
  description = "IAM role assumed by the integration."
  value       = aws_iam_role.snowflake.arn
}

output "snowflake_iam_user_arn" {
  description = "Snowflake's IAM user ARN. Copy into snowflake_iam_user_arn for apply 2."
  value       = try(snowflake_storage_integration_aws.this.describe_output[0].iam_user_arn, "")
}

output "trust_phase" {
  description = "'complete' once the role trusts only Snowflake's IAM user."
  value       = var.snowflake_iam_user_arn != "" ? "complete" : "phase-1: set snowflake_iam_user_arn and apply again"
}
