variable "aws_region" {
  description = "AWS region of the Snowplow landing bucket."
  type        = string
}

variable "aws_account_id" {
  description = "AWS account that owns the Snowplow landing bucket."
  type        = string
}

variable "s3_bucket" {
  description = "Snowplow landing bucket for stage."
  type        = string
}

variable "s3_prefix" {
  description = "Prefix under the bucket where Enrich writes files, ending in '/'."
  type        = string
  default     = "snowplow/"
}

variable "snowflake_iam_user_arn" {
  description = "Empty on the first apply; then set from the snowflake_iam_user_arn output (see README)."
  type        = string
  default     = ""
}

variable "data_retention_days" {
  description = "Time Travel retention for the database and schemas. Values above 1 need Enterprise edition."
  type        = number
  default     = 1
}

variable "drop_public_schema" {
  description = "Drop the default PUBLIC schema (uses snowflake_execute; see README)."
  type        = bool
  default     = false
}
