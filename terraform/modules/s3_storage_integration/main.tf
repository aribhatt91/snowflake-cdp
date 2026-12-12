# S3 access for Snowflake: AWS IAM role (read-only, scoped to bucket/prefix) plus the
# Snowflake storage integration that assumes it. Mirrors
# 1_infrastructure/03_integrations/storage_integration.sql, but also creates the IAM role
# so both sides of the trust relationship live in code.
#
# Two-phase trust (AWS and Snowflake each need a value the other generates):
#   Apply 1: role trusts the identity running Terraform; integration is created and
#            Snowflake generates its IAM user ARN.
#   Apply 2: set snowflake_iam_user_arn from the output; the role now trusts only
#            Snowflake's IAM user, with the external ID as a second check.
# Run apply 2 straight after apply 1.

data "aws_partition" "current" {}

data "aws_caller_identity" "current" {
  lifecycle {
    postcondition {
      condition     = self.account_id == var.aws_account_id
      error_message = "AWS credentials belong to account ${self.account_id}, not aws_account_id (${var.aws_account_id})."
    }
  }
}

# The IAM role behind an assumed-role session (used only for phase-1 trust).
data "aws_iam_session_context" "current" {
  count = var.snowflake_iam_user_arn == "" ? 1 : 0
  arn   = data.aws_caller_identity.current.arn
}

# Shared secret between the IAM trust policy and the integration. Stored in state,
# which is one reason the state bucket must be encrypted and access-restricted.
resource "random_password" "external_id" {
  length  = 32
  special = false
}

locals {
  integration_name = "${upper(var.environment)}_SNOWPLOW_S3_INTEGRATION"
  role_name        = coalesce(var.iam_role_name, "snowflake-snowplow-${var.environment}")
  partition        = data.aws_partition.current.partition
  allowed_location = "s3://${var.s3_bucket}/${var.s3_prefix}"

  trust_principal = (
    var.snowflake_iam_user_arn != ""
    ? var.snowflake_iam_user_arn
    : one(data.aws_iam_session_context.current[*].issuer_arn)
  )
}

data "aws_iam_policy_document" "trust" {
  statement {
    sid     = "SnowflakeAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [local.trust_principal]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [random_password.external_id.result]
    }
  }
}

# Read-only: Snowpipe only needs to list and read files under the prefix.
data "aws_iam_policy_document" "s3_read" {
  statement {
    sid       = "ReadObjects"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:GetObjectVersion"]
    resources = ["arn:${local.partition}:s3:::${var.s3_bucket}/${var.s3_prefix}*"]
  }

  statement {
    sid       = "ListPrefix"
    effect    = "Allow"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = ["arn:${local.partition}:s3:::${var.s3_bucket}"]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${var.s3_prefix}*"]
    }
  }
}

resource "aws_iam_role" "snowflake" {
  name                 = local.role_name
  description          = "Assumed by Snowflake ${local.integration_name} to read ${local.allowed_location}"
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  max_session_duration = 3600
  tags                 = var.tags
}

resource "aws_iam_role_policy" "s3_read" {
  name   = "${local.role_name}-s3-read"
  role   = aws_iam_role.snowflake.id
  policy = data.aws_iam_policy_document.s3_read.json
}

# Created by CDP_ADMIN (granted CREATE INTEGRATION in the account stack), so CDP_ADMIN
# owns it and ACCOUNTADMIN isn't needed day to day.
resource "snowflake_storage_integration_aws" "this" {
  provider = snowflake.cdp_admin

  name                      = local.integration_name
  enabled                   = true
  storage_provider          = "S3"
  storage_aws_role_arn      = aws_iam_role.snowflake.arn
  storage_aws_external_id   = random_password.external_id.result
  storage_allowed_locations = [local.allowed_location]
  comment                   = "Read access to Snowplow landing data (${var.environment})"
}

resource "snowflake_grant_privileges_to_account_role" "usage" {
  provider = snowflake.cdp_admin
  for_each = toset(var.usage_roles)

  account_role_name = each.value
  privileges        = ["USAGE"]

  on_account_object {
    object_type = "INTEGRATION"
    object_name = snowflake_storage_integration_aws.this.name
  }
}
