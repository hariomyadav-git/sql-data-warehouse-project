/*
===============================================================================
DDL Script: Create Gold Views (dw_gold)
===============================================================================
Purpose:
    Creates the business-ready Star Schema views in the 'dw_gold' database
    from cleansed and standardized Silver layer tables ('dw_silver').

Objects Created:
    - dw_gold.dim_customers : Enriched customer dimension (CRM + ERP).
    - dw_gold.dim_product   : Active product catalog dimension (CRM + ERP).
    - dw_gold.fact_sales    : Transactional sales fact view linked via surrogate keys.

Usage:
    - Run after populating and validating all tables in 'dw_silver'.
    - Safe to re-run anytime using CREATE OR REPLACE VIEW.
===============================================================================
*/

-- ============================================================================
-- 1. Create Dimension: dw_gold.dim_customers
-- ============================================================================
CREATE OR REPLACE VIEW dw_gold.dim_customers AS
SELECT
    ROW_NUMBER() OVER (ORDER BY ci.cst_id) AS customer_key,
    ci.cst_id                              AS customer_id,
    ci.cst_key                             AS customer_number,
    ci.cst_firstname                       AS first_name,
    ci.cst_lastname                        AS last_name,
    la.cntry                               AS country,
    ci.cst_marital_status                  AS marital_status,
    CASE 
        WHEN ci.cst_gndr != 'n/a' THEN ci.cst_gndr  -- CRM is the primary/master source
        ELSE COALESCE(ca.gen, 'n/a')                -- Fallback to ERP gender if CRM is 'n/a'
    END                                    AS gender,
    ca.bdate                               AS birthdate,
    ci.cst_create_date                     AS create_date
FROM dw_silver.crm_cust_info AS ci
LEFT JOIN dw_silver.erp_cust_az12 AS ca
    ON ci.cst_key = ca.cid
LEFT JOIN dw_silver.erp_loc_a101 AS la
    ON ci.cst_key = la.cid;


-- ============================================================================
-- 2. Create Dimension: dw_gold.dim_product
-- ============================================================================
CREATE OR REPLACE VIEW dw_gold.dim_product AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY pn.prd_start_dt, pn.prd_key) AS product_key,
    pn.prd_id       AS product_id,
    pn.prd_key      AS product_number,
    pn.prd_nm       AS product_name,
    pn.cat_id       AS category_id,
    pc.cat          AS category,
    pc.subcat       AS subcategory,
    pc.maintenance  AS maintenance,
    pn.prd_cost     AS cost,
    pn.prd_line     AS product_line,
    pn.prd_start_dt AS start_date
FROM dw_silver.crm_prd_info AS pn
LEFT JOIN dw_silver.erp_px_cat_g1v2 AS pc
    ON pn.cat_id = pc.id
WHERE pn.prd_end_dt IS NULL; -- Filter out historical versions; keep active products only


-- ============================================================================
-- 3. Create Fact: dw_gold.fact_sales
-- ============================================================================
CREATE OR REPLACE VIEW dw_gold.fact_sales AS
SELECT 
    sd.sls_ord_num  AS order_number,
    pd.product_key  AS product_key,
    cu.customer_key AS customer_key,
    sd.sls_order_dt AS order_date,
    sd.sls_ship_dt  AS ship_date,
    sd.sls_due_dt   AS due_date,
    sd.sls_sales    AS sales_amount,
    sd.sls_quantity AS quantity,
    sd.sls_price    AS price
FROM dw_silver.crm_sales_details AS sd
LEFT JOIN dw_gold.dim_product AS pd
    ON sd.sls_prd_key = pd.product_number
LEFT JOIN dw_gold.dim_customers AS cu
    ON sd.sls_cust_id = cu.customer_id;
