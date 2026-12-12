output "role_names" {
  description = "Names of the roles managed by this module."
  value       = sort(keys(snowflake_account_role.this))
}
