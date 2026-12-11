USE ROLE SYSADMIN;
-- ----------------------------------------------------------------------------
-- 1. CREATE DATABASES
-- ----------------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS CDP_DEV
    COMMENT = 'Development environment for Customer Data Platform';

CREATE DATABASE IF NOT EXISTS CDP_STAGE
    COMMENT = 'Staging/QA environment for Customer Data Platform';

CREATE DATABASE IF NOT EXISTS CDP_PROD
    COMMENT = 'Production environment for Customer Data Platform';

-- Transfer Database Ownership to CDP_ADMIN
GRANT OWNERSHIP ON DATABASE CDP_DEV   TO ROLE CDP_ADMIN COPY CURRENT GRANTS;
GRANT OWNERSHIP ON DATABASE CDP_STAGE TO ROLE CDP_ADMIN COPY CURRENT GRANTS;
GRANT OWNERSHIP ON DATABASE CDP_PROD  TO ROLE CDP_ADMIN COPY CURRENT GRANTS;