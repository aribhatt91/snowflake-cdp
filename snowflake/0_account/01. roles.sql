-- ----------------------------------------------------------------------------
-- CREATE FUNCTIONAL ROLES
-- ----------------------------------------------------------------------------
USE ROLE USERADMIN;

CREATE ROLE IF NOT EXISTS CDP_ADMIN
    COMMENT = 'Full administrative control over CDP databases, schemas, tables, and compute.';

CREATE ROLE IF NOT EXISTS CDP_ENGINEER
    COMMENT = 'Data Engineering role: Full CRUD/DDL in DEV; Create/Read/Update (no Drop/Delete/Truncate) in STAGE & PROD.';

CREATE ROLE IF NOT EXISTS ANALYST
    COMMENT = 'BI/Analytics role: Read-only access strictly to MART schemas in STAGE and PROD.';

-- ----------------------------------------------------------------------------
-- ESTABLISH ROLE HIERARCHY (BEST PRACTICE)
-- Always roll custom admin roles up to SYSADMIN so SYSADMIN retains visibility
-- and management capabilities across the account.
-- ----------------------------------------------------------------------------
USE ROLE SECURITYADMIN;

GRANT ROLE ANALYST TO ROLE CDP_ENGINEER;
GRANT ROLE CDP_ENGINEER TO ROLE CDP_ADMIN;
GRANT ROLE CDP_ADMIN TO ROLE SYSADMIN;

GRANT CREATE INTEGRATION ON ACCOUNT TO ROLE CDP_ADMIN;
