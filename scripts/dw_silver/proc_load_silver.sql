/*
===============================================================================
Stored Procedure: Load Silver Layer (dw_bronze -> dw_silver)
===============================================================================
Script Purpose:
    This stored procedure performs the ETL (Extract, Transform, Load) process to
    populate the 'dw_silver' schema tables from the 'dw_bronze' schema.
    Actions Performed:
        - Truncates all target tables in 'dw_silver'.
        - Cleans, standardizes, deduplicates, derives fields, and casts dates
          on raw records from 'dw_bronze'.
        - Inserts transformed records into 'dw_silver' inside a transaction
          (rolling back if any SQL error occurs).

Parameters:
    None.

Usage Example:
    CALL dw_silver.load_silver();

Notes:
    - Ensure date columns (sls_order_dt, sls_ship_dt, sls_due_dt) in
      dw_silver.crm_sales_details are defined as DATE before running.
    - DDL statements like TRUNCATE in MySQL perform an implicit commit, so
      treat this as a full batch reload and test on sample data first.
===============================================================================
*/

USE dw_silver;

DROP PROCEDURE IF EXISTS load_silver;

DELIMITER //

CREATE PROCEDURE load_silver()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- 1. crm_cust_info
    TRUNCATE TABLE dw_silver.crm_cust_info;
    INSERT INTO dw_silver.crm_cust_info (
        cst_id,
        cst_key,
        cst_firstname,
        cst_lastname,
        cst_marital_status,
        cst_gndr,
        cst_create_date
    )
    SELECT
        cst_id,
        cst_key,
        TRIM(cst_firstname) AS cst_firstname,
        TRIM(cst_lastname) AS cst_lastname,
        CASE
            WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
            WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
            ELSE 'n/a'
        END AS cst_marital_status,
        CASE
            WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
            WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
            ELSE 'n/a'
        END AS cst_gndr,
        cst_create_date
    FROM (
        SELECT
            *,
            ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY cst_create_date DESC) AS flag_last
        FROM dw_bronze.crm_cust_info
        WHERE cst_id IS NOT NULL
    ) t
    WHERE flag_last = 1;

    -- 2. crm_prd_info
    TRUNCATE TABLE dw_silver.crm_prd_info;
    INSERT INTO dw_silver.crm_prd_info (
        prd_id,
        cat_id,
        prd_key,
        prd_nm,
        prd_cost,
        prd_line,
        prd_start_dt,
        prd_end_dt
    )
    SELECT
        prd_id,
        REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') AS cat_id,
        SUBSTRING(prd_key, 7) AS prd_key,
        prd_nm,
        COALESCE(prd_cost, 0) AS prd_cost,
        CASE UPPER(TRIM(prd_line))
            WHEN 'M' THEN 'Mountain'
            WHEN 'R' THEN 'Road'
            WHEN 'S' THEN 'Other Sales'
            WHEN 'T' THEN 'Touring'
            ELSE 'n/a'
        END AS prd_line,
        CAST(prd_start_dt AS DATE) AS prd_start_dt,
        CAST(LEAD(prd_start_dt) OVER (PARTITION BY prd_key ORDER BY prd_start_dt) AS DATE) AS prd_end_dt
    FROM dw_bronze.crm_prd_info;

    -- 3. crm_sales_details (ensure sls_order_dt, sls_ship_dt, sls_due_dt are DATE in Silver DDL)
    TRUNCATE TABLE dw_silver.crm_sales_details;
    INSERT INTO dw_silver.crm_sales_details (
        sls_ord_num,
        sls_prd_key,
        sls_cust_id,
        sls_order_dt,
        sls_ship_dt,
        sls_due_dt,
        sls_sales,
        sls_quantity,
        sls_price
    )
    SELECT
        sls_ord_num,
        sls_prd_key,
        sls_cust_id,
        CASE
            WHEN sls_order_dt IS NULL OR sls_order_dt <= 0 OR CHAR_LENGTH(CAST(sls_order_dt AS CHAR)) != 8 THEN NULL
            ELSE STR_TO_DATE(CAST(sls_order_dt AS CHAR), '%Y%m%d')
        END AS sls_order_dt,
        CASE
            WHEN sls_ship_dt IS NULL OR sls_ship_dt <= 0 OR CHAR_LENGTH(CAST(sls_ship_dt AS CHAR)) != 8 THEN NULL
            ELSE STR_TO_DATE(CAST(sls_ship_dt AS CHAR), '%Y%m%d')
        END AS sls_ship_dt,
        CASE
            WHEN sls_due_dt IS NULL OR sls_due_dt <= 0 OR CHAR_LENGTH(CAST(sls_due_dt AS CHAR)) != 8 THEN NULL
            ELSE STR_TO_DATE(CAST(sls_due_dt AS CHAR), '%Y%m%d')
        END AS sls_due_dt,
        CASE
            WHEN sls_sales IS NULL OR sls_sales <= 0 OR sls_sales != sls_quantity * ABS(sls_price)
                THEN sls_quantity * ABS(sls_price)
            ELSE sls_sales
        END AS sls_sales,
        sls_quantity,
        CASE
            WHEN sls_price IS NULL OR sls_price <= 0
                THEN sls_sales / NULLIF(sls_quantity, 0)
            ELSE sls_price
        END AS sls_price
    FROM dw_bronze.crm_sales_details;

    -- 4. erp_cust_az12
    TRUNCATE TABLE dw_silver.erp_cust_az12;
    INSERT INTO dw_silver.erp_cust_az12 (
        cid,
        bdate,
        gen
    )
    SELECT
        CASE
            WHEN cid LIKE 'NAS%' THEN SUBSTRING(cid, 4)
            ELSE cid
        END AS cid,
        CASE
            WHEN bdate > CURDATE() THEN NULL
            ELSE bdate
        END AS bdate,
        CASE
            WHEN TRIM(gen) IS NULL OR TRIM(gen) = '' THEN 'n/a'
            WHEN UPPER(TRIM(gen)) IN ('M', 'MALE') THEN 'Male'
            WHEN UPPER(TRIM(gen)) IN ('F', 'FEMALE') THEN 'Female'
            ELSE 'n/a'
        END AS gen
    FROM dw_bronze.erp_cust_az12;

    -- 5. erp_loc_a101
    TRUNCATE TABLE dw_silver.erp_loc_a101;
    INSERT INTO dw_silver.erp_loc_a101 (
        cid,
        cntry
    )
    SELECT
        REPLACE(cid, '-', '') AS cid,
        CASE
            WHEN TRIM(cntry) IS NULL OR TRIM(cntry) = '' THEN 'n/a'
            WHEN LOWER(TRIM(cntry)) IN ('us', 'usa', 'united states') THEN 'United States'
            WHEN LOWER(TRIM(cntry)) IN ('de', 'germany') THEN 'Germany'
            ELSE TRIM(cntry)
        END AS cntry
    FROM dw_bronze.erp_loc_a101;

    -- 6. erp_px_cat_g1v2 (add once your transformation is ready)
    TRUNCATE TABLE dw_silver.erp_px_cat_g1v2;
    INSERT INTO dw_silver.erp_px_cat_g1v2 (
        id,
        cat,
        subcat,
        maintenance
    )
    SELECT
        id,
        cat,
        subcat,
        maintenance
    FROM dw_bronze.erp_px_cat_g1v2;

    COMMIT;
END //

DELIMITER ;
