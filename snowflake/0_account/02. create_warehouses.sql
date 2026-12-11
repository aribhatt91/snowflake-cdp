-- ----------------------------------------------------------------------------
-- WAREHOUSE PRIVILEGES (COMPUTE_WH)
-- Best Practice:
--   - USAGE: Allows running queries on the warehouse.
--   - OPERATE: Allows starting, stopping, suspending, or resuming the warehouse.
--   - MONITOR: Allows viewing warehouse query history and load metrics.
--   - MODIFY: Allows resizing or altering auto-suspend settings (Admin only).
-- ----------------------------------------------------------------------------
USE ROLE SYSADMIN;

-- Ensure COMPUTE_WH exists (optional safety check)
CREATE WAREHOUSE IF NOT EXISTS COMPUTE_WH
    WAREHOUSE_SIZE = 'XSMALL'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE;

-- Transfer or grant warehouse management to CDP_ADMIN
GRANT USAGE, OPERATE, MONITOR, MODIFY ON WAREHOUSE COMPUTE_WH TO ROLE CDP_ADMIN;

-- Engineers need USAGE, OPERATE (to resume/suspend), and MONITOR (to debug slow queries)
GRANT USAGE, OPERATE, MONITOR ON WAREHOUSE COMPUTE_WH TO ROLE CDP_ENGINEER;

-- Analysts only need USAGE (auto-resume handles starting) and MONITOR
GRANT USAGE, MONITOR ON WAREHOUSE COMPUTE_WH TO ROLE ANALYST;