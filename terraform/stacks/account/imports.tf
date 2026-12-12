# COMPUTE_WH already exists in the account, so adopt it instead of creating it.
# Before the first apply, make SYSADMIN its owner (it is currently ACCOUNTADMIN):
#   USE ROLE ACCOUNTADMIN;
#   GRANT OWNERSHIP ON WAREHOUSE COMPUTE_WH TO ROLE SYSADMIN COPY CURRENT GRANTS;
# Delete this block once the import has been applied; it has no effect afterwards.
import {
  to = module.warehouse.snowflake_warehouse.this
  id = "\"COMPUTE_WH\""
}
