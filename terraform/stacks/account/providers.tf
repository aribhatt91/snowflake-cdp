# One provider alias per Snowflake admin role, mirroring the USE ROLE statements in
# snowflake/0_account. Connection details (organization, account, user, private key)
# come from SNOWFLAKE_* environment variables; see README.

provider "snowflake" {
  alias = "useradmin"
  role  = "USERADMIN"
}

provider "snowflake" {
  alias = "securityadmin"
  role  = "SECURITYADMIN"
}

provider "snowflake" {
  alias = "sysadmin"
  role  = "SYSADMIN"
}
