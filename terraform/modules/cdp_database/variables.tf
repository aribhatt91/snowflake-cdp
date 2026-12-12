variable "database_name" {
  description = "Database name, e.g. CDP_DEV."
  type        = string

  validation {
    condition     = can(regex("^[A-Z][A-Z0-9_]*$", var.database_name))
    error_message = "database_name must be an unquoted uppercase identifier (A-Z, 0-9, _)."
  }
}

variable "database_comment" {
  description = "Database comment."
  type        = string
}

variable "schemas" {
  description = "Schemas to create in the database. All are created WITH MANAGED ACCESS (see RBAC.md)."
  type = map(object({
    comment = string
  }))
}

variable "data_retention_days" {
  description = "Time Travel retention for the database and its schemas. Use more in prod (paid storage)."
  type        = number
  default     = 1

  validation {
    condition     = var.data_retention_days >= 0 && var.data_retention_days <= 90
    error_message = "data_retention_days must be between 0 and 90."
  }
}

variable "drop_public_schema" {
  description = <<-EOT
    Drop the default PUBLIC schema, as 1_infrastructure/01_schemas/create_schemas.sql does.
    Uses the snowflake_execute resource (runs raw SQL). Off by default; see README.
  EOT
  type        = bool
  default     = false
}

variable "file_format_schema" {
  description = "Schema (key of var.schemas) that holds the Snowplow file formats."
  type        = string
  default     = "RAW"
}
