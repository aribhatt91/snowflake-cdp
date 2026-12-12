# Account-wide objects shared by every environment: functional roles, the role
# hierarchy, account privileges and the shared warehouse. Applied once per account.
# Source of truth before Terraform: snowflake/0_account/*.sql and RBAC.md.

module "rbac" {
  source = "../../modules/account_rbac"

  providers = {
    snowflake.useradmin     = snowflake.useradmin
    snowflake.securityadmin = snowflake.securityadmin
  }

  roles = {
    CDP_ADMIN = {
      comment = "Full administrative control over CDP databases, schemas, tables, and compute."
    }
    CDP_ENGINEER = {
      comment = "Data Engineering role: Full CRUD/DDL in DEV; Create/Read/Update (no Drop/Delete/Truncate) in STAGE & PROD."
    }
    ANALYST = {
      comment = "BI/Analytics role: Read-only access strictly to MART schemas in STAGE and PROD."
    }
  }

  # ANALYST -> CDP_ENGINEER -> CDP_ADMIN -> SYSADMIN
  role_hierarchy = [
    { role = "ANALYST", parent_role = "CDP_ENGINEER" },
    { role = "CDP_ENGINEER", parent_role = "CDP_ADMIN" },
    { role = "CDP_ADMIN", parent_role = "SYSADMIN" },
  ]

  account_privileges = {
    # CREATE INTEGRATION: from 0_account/01. roles.sql.
    # CREATE DATABASE: added for Terraform so CDP_ADMIN creates (and owns) the CDP
    # databases directly, instead of SYSADMIN creating them and transferring ownership.
    CDP_ADMIN = ["CREATE DATABASE", "CREATE INTEGRATION"]
  }
}

module "warehouse" {
  source = "../../modules/warehouse"

  providers = {
    snowflake.sysadmin      = snowflake.sysadmin
    snowflake.securityadmin = snowflake.securityadmin
  }

  name                 = var.warehouse_name
  size                 = var.warehouse_size
  auto_suspend_seconds = var.warehouse_auto_suspend_seconds

  # See RBAC.md section 2B: MODIFY (resize, change auto-suspend) is admin-only.
  role_privileges = {
    CDP_ADMIN    = ["USAGE", "OPERATE", "MONITOR", "MODIFY"]
    CDP_ENGINEER = ["USAGE", "OPERATE", "MONITOR"]
    ANALYST      = ["USAGE", "MONITOR"]
  }

  # Grants need the roles to exist first.
  depends_on = [module.rbac]
}
