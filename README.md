> **Part 2 — Analytics & EDA:** After building `dw_gold`, explore the EDA, advanced SQL queries, and reporting views in my [**SQL Data Analytics Project**](https://github.com/hariomyadav-git/sql-data-analytics-project).
>
> **AI Usage:** AI was used only for formatting, fixing typos, rephrasing comments, and structuring documentation.

# End-to-End SQL & Python Data Warehouse (Medallion Architecture)

Welcome to my Data Warehouse & Analytics project. This repository documents the complete engineering lifecycle of building a modern, production-style data warehouse from raw CSV files to business-ready analytical views using **MySQL** and **Python**.

I wrote this README not just to showcase the project, but as a **reusable blueprint**. Whether you are a recruiter reviewing my engineering approach or my future self building a new warehouse from scratch, this guide walks through **how to think, structure, model, test, and build a data warehouse in the right order.**

---

## Tech Stack
* **Database Engine:** MySQL 8.0+ (using separate databases for `dw_bronze`, `dw_silver`, `dw_gold`)
* **Ingestion & Automation:** Python 3.13 (`pandas`, `sqlalchemy`, `mysql-connector-python`)
* **Data Modeling:** Medallion Architecture (Bronze / Silver / Gold) + Star Schema
* **Tools:** MySQL Workbench, VS Code, Git/GitHub

---

## 1. High-Level Architecture

This warehouse follows the **Medallion Architecture**, which separates data into three progressive layers of quality and structure.

![Data Warehouse Architecture](docs/architecture.png)

| Layer | Database | Object Type | Load Strategy | Primary Goal | Data Model |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Bronze** | `dw_bronze` | Tables | Full Load (`TRUNCATE` + `INSERT`) via Python | Store raw, untouched source data for traceability. | None (As-is) |
| **Silver** | `dw_silver` | Tables | Full Load (`TRUNCATE` + `INSERT`) via SQL | Clean, deduplicate, standardize, and enrich data. | None (Normalized) |
| **Gold** | `dw_gold` | Views | No Load (Virtual Views) | Integrate sources, apply business logic, serve BI/ML. | Star Schema |

> **MySQL Architecture Note:** Unlike SQL Server (which supports multiple schemas inside a single database), MySQL treats schemas as independent databases. To keep layers cleanly isolated, I created three dedicated databases: `dw_bronze`, `dw_silver`, and `dw_gold`.

---

## 2. The Blueprint: How to Build a Data Warehouse (In Order)

When building a data warehouse from scratch, **never jump straight into writing SQL**. Follow this exact sequence to avoid messy rewrites later:

1. **Understand the Business & Sources First:** Identify all source systems (here: CRM and ERP), what each file represents, and how tables relate to each other.
2. **Design the Architecture & Naming Conventions:** Decide on your layers (Medallion) and lock in strict naming rules before creating a single table.
3. **Initialize Databases:** Write an idempotent `init_database.sql` script to create your Bronze, Silver, and Gold databases.
4. **Build Bronze (Ingest Raw Data):** Create DDL tables matching the raw files, then build an automated ingestion pipeline. **Do not transform data here.**
5. **Explore & Profile Bronze Data:** Run exploratory queries to hunt for NULLs, duplicates, unwanted spaces, bad dates, and inconsistent codes.
6. **Build Silver (Clean & Standardize):** Write Silver DDL (adding audit columns like `dwh_create_date`), then write `TRUNCATE` + `INSERT` transformation scripts.
7. **Test Silver:** Run automated data quality checks on every Silver table. Do not move to Gold until all Silver tests pass.
8. **Model & Build Gold (Star Schema):** Map out Facts vs. Dimensions, resolve overlapping columns between sources, generate surrogate keys, and create Gold Views.
9. **Test Gold & Document:** Validate Star Schema integrity (no orphan foreign keys, no fan-out row explosions) and publish a Data Catalog.

---

## 3. Source Data & Integration Map

Before writing transformations, I mapped out how the two source systems (**CRM** and **ERP**) connect:

![Source Integration Model](docs/source_integration.png)

* **CRM (`source_crm`):** Contains core operational data — `crm_cust_info` (customers), `crm_prd_info` (products + history), and `crm_sales_details` (transactional orders).
* **ERP (`source_erp`):** Contains supplementary attributes — `erp_cust_az12` (birthdates & gender), `erp_loc_a101` (customer countries), and `erp_px_cat_g1v2` (product categories & maintenance flags).

---

## 4. Naming Conventions

Consistent naming prevents confusion as the warehouse grows. Every object in this project follows `snake_case` (all lowercase, words separated by underscores) with no reserved SQL keywords:

* **Bronze & Silver Tables:** `<source_system>_<entity>`
  * *Examples:* `crm_cust_info`, `erp_loc_a101`
  * *Rule:* Keep original source names so anyone can trace a table back to its raw CSV.
* **Gold Views:** `<category>_<entity>`
  * `dim_<entity>` for Dimension tables (e.g., `dim_customers`, `dim_product`)
  * `fact_<entity>` for Fact tables (e.g., `fact_sales`)
* **Surrogate Keys (Gold):** `<entity>_key` (e.g., `customer_key`, `product_key`)
* **Technical / Audit Columns:** `dwh_<column_name>` (e.g., `dwh_create_date`)
* **SQL Scripts:**
  * `ddl_<layer>.sql` for creating tables/views
  * `load_<layer>.sql` (or Python script) for populating data
  * `quality_check_<layer>.sql` for validation tests

---

## 5. Layer-by-Layer Deep Dive

![Data Lineage Flow](docs/data_flow.png)

### Layer 1: Bronze (`dw_bronze`) — Raw Ingestion
* **What to do:** Load raw CSVs as-is into MySQL tables.
* **Why Python instead of `LOAD DATA INFILE`?** MySQL's `LOAD DATA INFILE` enforces strict server-side file path restrictions (`secure-file-priv`) on Windows. Using Python (`pandas` + `sqlalchemy` + `mysql-connector-python`) bypasses those restrictions, runs cleanly from any local directory, and logs per-table and total load times.
* **Idempotency:** The Python loader runs `TRUNCATE TABLE` before `df.to_sql(..., if_exists="append")` so re-running the pipeline never duplicates rows.
* **Why define DDL first?** Letting `pandas` auto-create tables leads to guessed data types (like `TEXT` or `BIGINT` instead of exact `VARCHAR`/`DATE`/`INT` types). Pre-creating tables in `ddl_bronze.sql` guarantees schema stability.

### Layer 2: Silver (`dw_silver`) — Cleaning & Standardization
* **What to do:** Transform raw Bronze data into clean, reliable tables while keeping the same 1-to-1 table structure.
* **Key Transformations Applied:**
  * **Deduplication:** Used `ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY cst_create_date DESC)` to keep only the latest record per primary key.
  * **String Cleaning:** Applied `TRIM()` to remove leading/trailing whitespace.
  * **Data Standardization:** Mapped cryptic codes to readable values (e.g., `'M'`/`'F'` → `'Male'`/`'Female'`, `'S'`/`'M'` → `'Single'`/`'Married'`, nulls/blanks → `'n/a'`).
  * **Derived Columns & Key Alignment:** Stripped prefixes/hyphens from ERP keys (`cid`) so they cleanly join with CRM keys (`cst_key`).
  * **Business Rule Fixes:** Recalculated invalid/negative/null `sls_sales` using `sls_quantity * sls_price` and ensured product `prd_start_dt <= prd_end_dt`.
  * **Audit Metadata:** Added `dwh_create_date DATETIME DEFAULT CURRENT_TIMESTAMP` to track when each row entered the warehouse.

### Layer 3: Gold (`dw_gold`) — Data Modeling (Star Schema)
* **How to Choose the Schema:** For BI dashboards (Power BI) and ad-hoc analytics, a **Star Schema** is the gold standard. It separates data into:
  * **Fact Tables (`fact_sales`):** Quantitative measurements/events (sales amount, quantity, price) + dates + foreign keys.
  * **Dimension Tables (`dim_customers`, `dim_product`):** Descriptive context (who bought it, what they bought, where they live).
* **Data Integration (Master Source Rule):** When two tables hold the same attribute (e.g., gender in both CRM and ERP), check how they overlap first. Here, **CRM is the master source**, falling back to ERP only when CRM is `'n/a'`:
  ```sql
  CASE 
      WHEN ci.cst_gndr != 'n/a' THEN ci.cst_gndr
      ELSE COALESCE(ca.gen, 'n/a')
  END AS gender

  ## Next Steps: Analytics & EDA
Once `dw_gold` is built and validated, check out the companion analytics repository where I perform EDA and advanced SQL reporting on these views:
👉 [SQL Data Analytics Project](https://github.com/hariomyadav-git/sql-data-analytics-project)

