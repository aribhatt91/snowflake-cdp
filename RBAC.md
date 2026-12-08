# Snowflake RBAC Architecture & Privilege Matrix (CDP)

This document outlines the Role-Based Access Control (RBAC) design, industry best practices, and privilege mappings for the Customer Data Platform (`CDP_DEV`, `CDP_STAGE`, `CDP_PROD`).

---

## 1. Role Hierarchy

Snowflake best practices dictate building a functional role hierarchy that rolls up to `SYSADMIN`. This ensures that higher-level roles automatically inherit the visibility of lower-level roles without duplicating `GRANT` statements.

```text
          SYSADMIN
             │
         CDP_ADMIN       (Project Leads / Enterprise Architects)
             │
        CDP_ENGINEER     (Data Engineers / ETL Pipelines)
             │
          ANALYST        (BI Developers / Data Analysts)
```

---

## 2. Industry Best Practices: Schemas & Warehouses

### A. Schema Governance (`WITH MANAGED ACCESS`)
* **The Ownership Problem:** In standard Snowflake schemas, the role that executes `CREATE TABLE` becomes the `OWNER` of that table. In Snowflake, **an object owner always has the right to `DROP` or `TRUNCATE` that object**, regardless of other restrictions.
* **The Solution:** All schemas (`RAW`, `STAGING`, `MART`) across all three databases are created using `WITH MANAGED ACCESS` and owned by `CDP_ADMIN`. 
  * In a Managed Access Schema, `CDP_ENGINEER` can be granted `CREATE TABLE` to build new tables, while `CDP_ADMIN` retains centralized privilege management over those objects.
  * Because `CDP_ENGINEER` is only granted `SELECT`, `INSERT`, and `UPDATE` on tables in `STAGE` and `PROD` (and not `DELETE`, `TRUNCATE`, or `OWNERSHIP`), engineers can build and populate tables without being able to wipe or drop production datasets.
* **Schema Isolation:** In Snowflake, object visibility is hierarchical (`Database USAGE` $
ightarrow$ `Schema USAGE` $
ightarrow$ `Table SELECT`). Because `ANALYST` is never granted `USAGE` on `CDP_DEV`, or on `RAW` and `STAGING` in `STAGE`/`PROD`, those databases and schemas are completely invisible in their UI and inaccessible via SQL.

### B. Warehouse Distribution (`COMPUTE_WH`)
Warehouse privileges separate **query execution** from **cost and infrastructure management**:

| Privilege | Purpose | Assigned To |
| :--- | :--- | :--- |
| **`USAGE`** | Allows running queries using the warehouse compute. | `CDP_ADMIN`, `CDP_ENGINEER`, `ANALYST` |
| **`MONITOR`** | Allows viewing query history and warehouse load metrics. | `CDP_ADMIN`, `CDP_ENGINEER`, `ANALYST` |
| **`OPERATE`** | Allows manually resuming, suspending, or aborting queries on the warehouse. | `CDP_ADMIN`, `CDP_ENGINEER` |
| **`MODIFY`** | Allows changing warehouse size (e.g., X-Small to Large), scaling clusters, or changing `AUTO_SUSPEND`. | `CDP_ADMIN` only |

> **Scaling Tip:** As your team grows, consider splitting `COMPUTE_WH` into workload-specific warehouses (e.g., `ETL_WH` for `CDP_ENGINEER` and `BI_WH` for `ANALYST`) so heavy data transformations do not slow down analyst dashboards, and so compute costs can be tracked per department.

---

## 3. Comprehensive Privilege Matrix

### Database & Schema Visibility (`USAGE` & DDL)

| Environment | Schema | `CDP_ADMIN` | `CDP_ENGINEER` | `ANALYST` |
| :--- | :--- | :--- | :--- | :--- |
| **`CDP_DEV`** | `RAW` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | *No Access (Hidden)* |
| **`CDP_DEV`** | `STAGING` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | *No Access (Hidden)* |
| **`CDP_DEV`** | `MART` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | *No Access (Hidden)* |
| **`CDP_STAGE`** | `RAW` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | *No Access (Hidden)* |
| **`CDP_STAGE`** | `STAGING` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | *No Access (Hidden)* |
| **`CDP_STAGE`** | `MART` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | `USAGE` (Read-Only) |
| **`CDP_PROD`** | `RAW` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | *No Access (Hidden)* |
| **`CDP_PROD`** | `STAGING` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | *No Access (Hidden)* |
| **`CDP_PROD`** | `MART` | Full Control (`ALL`) | `USAGE`, `CREATE TABLE/VIEW` | `USAGE` (Read-Only) |

---

### Table & View Operations (DML & Destructive Actions)

| Environment | Schema | `CDP_ADMIN` | `CDP_ENGINEER` | `ANALYST` |
| :--- | :--- | :--- | :--- | :--- |
| **`CDP_DEV`** | All Schemas | `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, `DROP` | `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, `DROP` | *No Access* |
| **`CDP_STAGE`** | All Schemas | `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, `DROP` | `SELECT`, `INSERT`, `UPDATE` *(No Delete/Truncate/Drop)* | `SELECT` on `MART` only |
| **`CDP_PROD`** | All Schemas | `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, `DROP` | `SELECT`, `INSERT`, `UPDATE` *(No Delete/Truncate/Drop)* | `SELECT` on `MART` only |

---

## 4. Deployment Order

Execute the SQL scripts in the following order:

1. `01_roles_and_hierarchy.sql` — Creates functional roles, establishes the hierarchy up to `SYSADMIN`, and configures `COMPUTE_WH` grants.
2. `02_databases_and_managed_schemas.sql` — Creates `CDP_DEV`, `CDP_STAGE`, and `CDP_PROD` along with `WITH MANAGED ACCESS` schemas owned by `CDP_ADMIN`.
3. `03_grants_and_future_privileges.sql` — Applies all current and `FUTURE` object privileges for `ANALYST` and `CDP_ENGINEER`.
4. `04_user_assignments_template.sql` — Template script to assign functional roles and default warehouses to individual Snowflake users.
