# Remote state in S3 with native lockfile locking (Terraform >= 1.10).
# Bucket, key and region are supplied at init time so no account details are committed:
#   terraform init -backend-config=backend.hcl
terraform {
  backend "s3" {}
}
