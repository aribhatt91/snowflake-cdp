# Terraform: CDP Snowflake platform

Terraform for everything in `snowflake/0_account` and `snowflake/1_infrastructure`:
roles, role hierarchy, warehouse, databases, schemas, file formats and the S3 storage
integration (including its AWS IAM role).

Ingestion objects (`snowflake/2_ingestion`: table, stage, pipe) are **not** managed here;
they stay SQL and are deployed with `snowflake/scripts/deploy.sh --layer ingestion`.

## Layout

```
terraform/
  modules/                        reusable building blocks, no provider config
    account_rbac/                 roles, hierarchy, account-level privileges
    warehouse/                    warehouse + per-role privileges
    cdp_database/                 database, managed-access schemas, Snowplow file formats
    s3_storage_integration/       AWS IAM role + Snowflake storage integration
  stacks/                         deployable roots, each with its own state
    account/                      shared by all environments; apply once
    environments/{dev,stage,prod} one per environment
```

Each stack has its own state file, so a change to prod can never touch dev, and the
account-wide roles are managed exactly once.

| File in a stack | Purpose |
|---|---|
| `versions.tf` | Terraform and provider version pins |
| `backend.tf` | S3 remote state (values supplied via `backend.hcl`) |
| `providers.tf` | One Snowflake provider alias per admin role |
| `main.tf` | Module calls: what this stack builds |
| `variables.tf` / `terraform.tfvars.example` | Inputs and a template for them |
| `outputs.tf` | Values other tools need (integration name, IAM ARNs) |
| `imports.tf` | Adopts objects that already exist (account and dev only) |

## Mapping from the SQL files

| SQL | Terraform |
|---|---|
| `0_account/01. roles.sql` | `stacks/account` → `modules/account_rbac` |
| `0_account/02. create_warehouses.sql` | `stacks/account` → `modules/warehouse` |
| `1_infrastructure/00_databases`, `01_schemas`, `02_file_formats` | `stacks/environments/<env>` → `modules/cdp_database` |
| `1_infrastructure/03_integrations` | `stacks/environments/<env>` → `modules/s3_storage_integration` |

### Deliberate differences from the SQL

- **Ownership:** the SQL creates databases as SYSADMIN and the integration as ACCOUNTADMIN,
  then transfers ownership to CDP_ADMIN. Here CDP_ADMIN creates them directly, which needs
  one extra account grant: `CREATE DATABASE` to CDP_ADMIN (in `stacks/account/main.tf`).
- **One database per stack:** the SQL creates all three databases in one file. Here each
  environment stack creates only its own.
- **IAM role in code:** the SQL takes an existing role ARN as input. Here the role, its
  read-only policy and the external ID are created by Terraform.
- **Dropping PUBLIC:** optional (`drop_public_schema`, default `false`). It uses
  `snowflake_execute`, which runs raw SQL and has no real drift detection.
- **Not covered by the SQL either:** the future grants described in `RBAC.md`.

## Prerequisites

- Terraform >= 1.10 (S3 native locking and `import` blocks with `for_each`).
- An S3 bucket for state, with versioning, default encryption and restricted access.
  State contains the storage integration's external ID.
- AWS credentials allowed to manage IAM roles in the bucket's account.

## One-time bootstrap (run as ACCOUNTADMIN in Snowsight)

### 1. Terraform service user (key-pair auth)

Generate a key pair locally:

```bash
openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out terraform_key.p8 -nocrypt
openssl rsa -in terraform_key.p8 -pubout -out terraform_key.pub
```

Create the user. It needs the admin roles that the provider aliases use:

```sql
USE ROLE USERADMIN;
CREATE USER IF NOT EXISTS TERRAFORM_SVC
  TYPE = SERVICE
  RSA_PUBLIC_KEY = '<contents of terraform_key.pub without header/footer lines>'
  DEFAULT_WAREHOUSE = COMPUTE_WH
  COMMENT = 'Terraform deployments for snowflake-cdp';

USE ROLE SECURITYADMIN;
GRANT ROLE USERADMIN     TO USER TERRAFORM_SVC;
GRANT ROLE SECURITYADMIN TO USER TERRAFORM_SVC;
GRANT ROLE SYSADMIN      TO USER TERRAFORM_SVC;
-- CDP_ADMIN is created by the account stack; grant it after the first account apply:
-- GRANT ROLE CDP_ADMIN TO USER TERRAFORM_SVC;
```

Keep `terraform_key.p8` in your secrets manager or CI secrets, never in the repo
(`*.p8` is already git-ignored).

### 2. Hand existing objects to the right owners

These already exist and are imported, not created:

```sql
USE ROLE ACCOUNTADMIN;
GRANT OWNERSHIP ON WAREHOUSE COMPUTE_WH TO ROLE SYSADMIN COPY CURRENT GRANTS;
```

Run this after the account apply, before the dev apply:

```sql
USE ROLE ACCOUNTADMIN;
GRANT OWNERSHIP ON DATABASE CDP_DEV TO ROLE CDP_ADMIN COPY CURRENT GRANTS;
GRANT OWNERSHIP ON ALL SCHEMAS IN DATABASE CDP_DEV TO ROLE CDP_ADMIN COPY CURRENT GRANTS;
```

## Connection settings

The provider reads these environment variables (no credentials in code):

```bash
export SNOWFLAKE_ORGANIZATION_NAME="<org>"
export SNOWFLAKE_ACCOUNT_NAME="<account>"
export SNOWFLAKE_USER="TERRAFORM_SVC"
export SNOWFLAKE_AUTHENTICATOR="SNOWFLAKE_JWT"
export SNOWFLAKE_PRIVATE_KEY="$(cat terraform_key.p8)"
export SNOWFLAKE_WAREHOUSE="COMPUTE_WH"
```

Find the organization and account name with
`SELECT CURRENT_ORGANIZATION_NAME(), CURRENT_ACCOUNT_NAME();`.

## Apply order

Always review the plan before applying.

```bash
# 1. Account-wide objects
cd terraform/stacks/account
cp backend.hcl.example backend.hcl            # fill in
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
# then: GRANT ROLE CDP_ADMIN TO USER TERRAFORM_SVC;  and the CDP_DEV ownership grants above

# 2. Each environment (dev first, then stage, then prod)
cd ../environments/dev
cp backend.hcl.example backend.hcl            # fill in
cp terraform.tfvars.example terraform.tfvars  # fill in
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply tfplan

# 3. Second apply to lock the IAM trust to Snowflake (see below)
```

### Two-phase IAM trust (every environment)

AWS and Snowflake each need a value the other generates:

1. **First apply:** creates the IAM role, which temporarily trusts the identity running
   Terraform, and the storage integration. Snowflake generates its IAM user ARN.
2. **Second apply, straight away:**
   ```bash
   terraform output -raw snowflake_iam_user_arn
   ```
   Paste it into `snowflake_iam_user_arn` in `terraform.tfvars`, then plan and apply again.
   The role now trusts only Snowflake's IAM user, with the external ID as a second check.
   `terraform output trust_phase` shows `complete`. Keep the value in tfvars: an apply
   without it puts the temporary trust back.

### After imports

Once the account and dev stacks have applied cleanly, delete their `imports.tf` files.
They do nothing after the first successful apply.

## Working alongside the SQL deploy

The SQL in `snowflake/0_account` and `snowflake/1_infrastructure` is left in place.
Once Terraform manages these objects, don't run both against the same environment,
or two tools will fight over the same objects. Deploy ingestion only:

```bash
./snowflake/scripts/deploy.sh --env dev --layer ingestion
```

`2_ingestion` still needs the `env`, `database`, `s3_bucket` and `s3_prefix` variables
in `snowflake/config`; their values must match this stack's tfvars, because the stage
uses `<ENV>_SNOWPLOW_S3_INTEGRATION` and its allowed location.

## Production notes

- **Commit `.terraform.lock.hcl`.** It pins exact provider builds so CI and laptops use
  the same binaries. The repo's `.gitignore` currently ignores it; remove that line.
- **Run plan on every PR and apply only from CI,** with approval required for prod.
- **`prevent_destroy`** is set on databases and schemas. Removing them from code makes
  the plan fail instead of dropping data.
- **Retention:** prod defaults to 7 days of Time Travel. Values above 1 need Enterprise
  edition or higher; set `data_retention_days = 1` on Standard edition.
- **Preview resources:** the typed file format resources (`snowflake_file_format_csv`,
  `snowflake_file_format_json`) and `snowflake_execute` are preview in the provider.
  Check the provider changelog when upgrading.
