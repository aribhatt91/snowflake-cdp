# CDP stage environment: database, managed-access schemas, Snowplow file formats and the
# S3 storage integration (with its AWS IAM role).
# Source of truth before Terraform: snowflake/1_infrastructure/*.

locals {
  environment = "stage"

  tags = {
    project     = "snowflake-cdp"
    environment = local.environment
    managed_by  = "terraform"
  }
}

module "database" {
  source = "../../../modules/cdp_database"

  providers = {
    snowflake.cdp_admin = snowflake.cdp_admin
  }

  database_name       = "CDP_STAGE"
  database_comment    = "Staging/QA environment for Customer Data Platform"
  data_retention_days = var.data_retention_days
  drop_public_schema  = var.drop_public_schema

  schemas = {
    RAW     = { comment = "Landing zone: data exactly as received from sources." }
    STAGING = { comment = "Cleaned, typed and de-duplicated models." }
    MART    = { comment = "Business-facing models for BI and analytics." }
  }
}

module "s3_storage_integration" {
  source = "../../../modules/s3_storage_integration"

  providers = {
    snowflake.cdp_admin = snowflake.cdp_admin
  }

  environment            = local.environment
  aws_account_id         = var.aws_account_id
  s3_bucket              = var.s3_bucket
  s3_prefix              = var.s3_prefix
  snowflake_iam_user_arn = var.snowflake_iam_user_arn
  usage_roles            = ["CDP_ENGINEER"]
  tags                   = local.tags
}
