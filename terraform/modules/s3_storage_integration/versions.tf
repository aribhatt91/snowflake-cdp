terraform {
  required_version = ">= 1.10"
  required_providers {
    snowflake = {
      source                = "snowflakedb/snowflake"
      version               = "~> 2.19"
      configuration_aliases = [snowflake.cdp_admin]
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}
