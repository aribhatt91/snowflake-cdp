variable "environment" {
  description = "Environment name; used to name the integration <ENV>_SNOWPLOW_S3_INTEGRATION."
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "environment must be dev, stage or prod."
  }
}

variable "aws_account_id" {
  description = "AWS account that owns the bucket. Terraform stops if its AWS credentials belong to another account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be a 12-digit AWS account ID."
  }
}

variable "s3_bucket" {
  description = "Snowplow landing bucket name (no s3:// prefix)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.s3_bucket))
    error_message = "s3_bucket must be a valid S3 bucket name without s3://."
  }
}

variable "s3_prefix" {
  description = "Key prefix Snowflake may read, ending in '/', e.g. snowplow/."
  type        = string
  default     = "snowplow/"

  validation {
    condition     = can(regex("^[^/].*/$", var.s3_prefix))
    error_message = "s3_prefix must not start with '/' and must end with '/'."
  }
}

variable "iam_role_name" {
  description = "Name of the IAM role Snowflake assumes. Defaults to snowflake-snowplow-<env>."
  type        = string
  default     = null
}

variable "snowflake_iam_user_arn" {
  description = <<-EOT
    Two-phase trust. Leave empty on the first apply. Afterwards run
    `terraform output -raw snowflake_iam_user_arn`, set this variable to that value,
    and apply again so the role trusts only Snowflake's IAM user.
  EOT
  type        = string
  default     = ""
}

variable "usage_roles" {
  description = "Roles granted USAGE on the integration (needed to create stages that use it)."
  type        = list(string)
  default     = ["CDP_ENGINEER"]
}

variable "tags" {
  description = "Tags applied to AWS resources."
  type        = map(string)
  default     = {}
}
