# Shared warehouse plus per-role privileges (snowflake/0_account/02. create_warehouses.sql).
#
# The warehouse is created/managed as SYSADMIN; grants are issued by SECURITYADMIN,
# which holds MANAGE GRANTS and so can grant on objects it doesn't own.

resource "snowflake_warehouse" "this" {
  provider = snowflake.sysadmin

  name                = var.name
  warehouse_size      = var.size
  auto_suspend        = var.auto_suspend_seconds
  auto_resume         = "true"
  initially_suspended = true
  comment             = var.comment

  lifecycle {
    # initially_suspended only applies at creation; ignore it for imported warehouses.
    ignore_changes = [initially_suspended]
  }
}

resource "snowflake_grant_privileges_to_account_role" "this" {
  provider = snowflake.securityadmin
  for_each = var.role_privileges

  account_role_name = each.key
  privileges        = sort(each.value)

  on_account_object {
    object_type = "WAREHOUSE"
    object_name = snowflake_warehouse.this.name
  }
}
