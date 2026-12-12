# Snowflake objects in this stack are created as CDP_ADMIN so CDP_ADMIN owns them.
# Connection details (organization, account, user, private key) come from SNOWFLAKE_*
# environment variables; see README.
provider "snowflake" {
  alias = "cdp_admin"
  role  = "CDP_ADMIN"

  # The typed file format resources are preview features in the provider.
  preview_features_enabled = [
    "snowflake_file_format_csv_resource",
    "snowflake_file_format_json_resource",
  ]
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.tags
  }
}
