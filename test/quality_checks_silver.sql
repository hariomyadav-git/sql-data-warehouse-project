/*
===============================================================================
Quality Checks - Silver Layer (dw_silver)
===============================================================================
Purpose:
    Validate data consistency, accuracy, and standardization across all 6 tables
    in the 'dw_silver' database after running the Silver load scripts.
Usage:
    - Run after populating dw_silver.
    - Investigate and resolve any discrepancies returned by the queries.
===============================================================================
*/

-- ============================================================================
-- 1. Checking: dw_silver.crm_cust_info
-- ============================================================================

-- Check for NULLs or duplicates in primary key (Expectation: No results)
SELECT 
    cst_id,
    COUNT(*) AS record_count
FROM dw_silver.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*) > 1 OR cst_id IS NULL;

-- Check for unwanted leading/trailing spaces in text fields (Expectation: No results)
SELECT 
    cst_id,
    cst_firstname,
    cst_lastname,
    cst_gndr
FROM dw_silver.crm_cust_info
WHERE cst_firstname != TRIM(cst_firstname)
   OR cst_lastname != TRIM(cst_lastname)
   OR cst_gndr != TRIM(cst_gndr);

-- Check data standardization & consistency for gender (Expectation: Female, Male, n/a)
SELECT 
    cst_gndr,
    COUNT(*) AS total_count
FROM dw_silver.crm_cust_info
GROUP BY cst_gndr;

-- Check data standardization & consistency for marital status (Expectation: Single, Married, n/a)
SELECT 
    cst_marital_status,
    COUNT(*) AS total_count
FROM dw_silver.crm_cust_info
GROUP BY cst_marital_status;


-- ============================================================================
-- 2. Checking: dw_silver.crm_prd_info
-- ============================================================================

-- Check for NULLs or duplicates in primary key (Expectation: No results)
SELECT 
    prd_id,
    COUNT(*) AS record_count
FROM dw_silver.crm_prd_info
GROUP BY prd_id
HAVING COUNT(*) > 1 OR prd_id IS NULL;

-- Check for unwanted leading/trailing spaces in product name or line (Expectation: No results)
SELECT 
    prd_id,
    prd_nm,
    prd_line
FROM dw_silver.crm_prd_info
WHERE prd_nm != TRIM(prd_nm)
   OR prd_line != TRIM(prd_line);

-- Check for NULLs or negative numbers in product cost (Expectation: No results)
SELECT 
    prd_id,
    prd_key,
    prd_cost
FROM dw_silver.crm_prd_info
WHERE prd_cost < 0 OR prd_cost IS NULL;

-- Check data standardization & consistency for product line (Expectation: Mountain, Road, Other Sales, Touring, n/a)
SELECT 
    prd_line,
    COUNT(*) AS total_count
FROM dw_silver.crm_prd_info
GROUP BY prd_line;

-- Check for invalid date orders where start date is after end date (Expectation: No results)
SELECT 
    prd_id,
    prd_key,
    prd_start_dt,
    prd_end_dt
FROM dw_silver.crm_prd_info
WHERE prd_start_dt > prd_end_dt;


-- ============================================================================
-- 3. Checking: dw_silver.crm_sales_details
-- ============================================================================

-- Check for NULLs in order number or product/customer foreign keys (Expectation: No results)
-- Note: sls_ord_num can legitimately repeat across multiple line items in the same order
SELECT 
    sls_ord_num,
    sls_prd_key,
    sls_cust_id
FROM dw_silver.crm_sales_details
WHERE sls_ord_num IS NULL
   OR sls_prd_key IS NULL
   OR sls_cust_id IS NULL;

-- Check for invalid date sequence: order date must be <= ship date and <= due date (Expectation: No results)
SELECT 
    sls_ord_num,
    sls_order_dt,
    sls_ship_dt,
    sls_due_dt
FROM dw_silver.crm_sales_details
WHERE sls_order_dt > sls_ship_dt
   OR sls_order_dt > sls_due_dt;

-- Check data consistency: Sales = Quantity * Price, and no NULL/zero/negative values (Expectation: No results)
SELECT 
    sls_ord_num,
    sls_sales,
    sls_quantity,
    sls_price
FROM dw_silver.crm_sales_details
WHERE sls_sales != sls_quantity * sls_price
   OR sls_sales IS NULL
   OR sls_quantity IS NULL
   OR sls_price IS NULL
   OR sls_sales <= 0
   OR sls_quantity <= 0
   OR sls_price <= 0;

-- Check referential integrity: orphan product keys or customer IDs not found in Silver dimensions (Expectation: No results)
SELECT 
    s.sls_ord_num,
    s.sls_prd_key,
    s.sls_cust_id
FROM dw_silver.crm_sales_details s
LEFT JOIN dw_silver.crm_prd_info p
    ON s.sls_prd_key = p.prd_key
LEFT JOIN dw_silver.crm_cust_info c
    ON s.sls_cust_id = c.cst_id
WHERE p.prd_key IS NULL
   OR c.cst_id IS NULL;


-- ============================================================================
-- 4. Checking: dw_silver.erp_cust_az12
-- ============================================================================

-- Check for NULLs or duplicates in customer ID (Expectation: No results)
SELECT 
    cid,
    COUNT(*) AS record_count
FROM dw_silver.erp_cust_az12
GROUP BY cid
HAVING COUNT(*) > 1 OR cid IS NULL;

-- Check for out-of-range birthdates (too old or in the future) (Expectation: No results)
SELECT 
    cid,
    bdate
FROM dw_silver.erp_cust_az12
WHERE bdate < '1924-01-01'
   OR bdate > CURRENT_DATE;

-- Check data standardization & consistency for gender (Expectation: Female, Male, n/a)
SELECT 
    gen,
    COUNT(*) AS total_count
FROM dw_silver.erp_cust_az12
GROUP BY gen;


-- ============================================================================
-- 5. Checking: dw_silver.erp_loc_a101
-- ============================================================================

-- Check for NULLs or duplicates in customer ID (Expectation: No results)
SELECT 
    cid,
    COUNT(*) AS record_count
FROM dw_silver.erp_loc_a101
GROUP BY cid
HAVING COUNT(*) > 1 OR cid IS NULL;

-- Check data standardization & consistency for country names (Expectation: No DE/US/USA abbreviations, blanks, or whitespace)
SELECT 
    cntry,
    COUNT(*) AS total_count
FROM dw_silver.erp_loc_a101
GROUP BY cntry
ORDER BY cntry;


-- ============================================================================
-- 6. Checking: dw_silver.erp_px_cat_g1v2
-- ============================================================================

-- Check for NULLs or duplicates in category ID (Expectation: No results)
SELECT 
    id,
    COUNT(*) AS record_count
FROM dw_silver.erp_px_cat_g1v2
GROUP BY id
HAVING COUNT(*) > 1 OR id IS NULL;

-- Check for unwanted leading/trailing spaces in category fields (Expectation: No results)
SELECT 
    id,
    cat,
    subcat,
    maintenance
FROM dw_silver.erp_px_cat_g1v2
WHERE cat != TRIM(cat)
   OR subcat != TRIM(subcat)
   OR maintenance != TRIM(maintenance);

-- Check data standardization & consistency for maintenance flag (Expectation: Yes, No)
SELECT 
    maintenance,
    COUNT(*) AS total_count
FROM dw_silver.erp_px_cat_g1v2
GROUP BY maintenance;
