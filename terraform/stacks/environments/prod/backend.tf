# Remote state in S3 with native lockfile locking (Terraform >= 1.10).
# Supplied at init time: terraform init -backend-config=backend.hcl
terraform {
  backend "s3" {}
}
