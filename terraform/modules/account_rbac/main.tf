# Functional roles and their hierarchy.
#
# Role creation uses USERADMIN and grants use SECURITYADMIN, matching Snowflake's
# separation of duties (and the USE ROLE statements in 0_account/01. roles.sql).

resource "snowflake_account_role" "this" {
  provider = snowflake.useradmin
  for_each = var.roles

  name    = each.key
  comment = each.value.comment
}

# child role -> parent role (e.g. ANALYST -> CDP_ENGINEER -> CDP_ADMIN -> SYSADMIN)
resource "snowflake_grant_account_role" "hierarchy" {
  provider = snowflake.securityadmin
  for_each = { for g in var.role_hierarchy : "${g.role}->${g.parent_role}" => g }

  role_name        = each.value.role
  parent_role_name = each.value.parent_role

  # Parent may be a system role (SYSADMIN) that Terraform doesn't manage, so depend on
  # all managed roles rather than referencing one directly.
  depends_on = [snowflake_account_role.this]
}

resource "snowflake_grant_privileges_to_account_role" "account" {
  provider = snowflake.securityadmin
  for_each = var.account_privileges

  account_role_name = each.key
  privileges        = sort(each.value)
  on_account        = true

  depends_on = [snowflake_account_role.this]
}
