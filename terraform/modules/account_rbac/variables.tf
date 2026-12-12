variable "roles" {
  description = "Functional roles to create, keyed by role name. Mirrors snowflake/0_account/01. roles.sql."
  type = map(object({
    comment = string
  }))
}

variable "role_hierarchy" {
  description = <<-EOT
    Role grants as child -> parent. Every chain should end at SYSADMIN so SYSADMIN
    keeps visibility of all objects owned by custom roles.
  EOT
  type = list(object({
    role        = string
    parent_role = string
  }))
}

variable "account_privileges" {
  description = "Account-level privileges per role, e.g. { CDP_ADMIN = [\"CREATE INTEGRATION\", \"CREATE DATABASE\"] }."
  type        = map(list(string))
  default     = {}
}
