# CDP_DEV and its schemas already exist, so adopt them instead of creating them.
# Before the first apply, make CDP_ADMIN the owner (they are currently ACCOUNTADMIN's):
#   USE ROLE ACCOUNTADMIN;
#   GRANT OWNERSHIP ON DATABASE CDP_DEV TO ROLE CDP_ADMIN COPY CURRENT GRANTS;
#   GRANT OWNERSHIP ON ALL SCHEMAS IN DATABASE CDP_DEV TO ROLE CDP_ADMIN COPY CURRENT GRANTS;
# Delete these blocks once the import has been applied; they have no effect afterwards.

import {
  to = module.database.snowflake_database.this
  id = "\"CDP_DEV\""
}

import {
  for_each = toset(["RAW", "STAGING", "MART"])
  to       = module.database.snowflake_schema.this[each.key]
  id       = "\"CDP_DEV\".\"${each.key}\""
}
