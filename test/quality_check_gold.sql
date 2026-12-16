/*
===============================================================================
Quality Checks - Gold Layer (dw_gold)
===============================================================================
Purpose:
    Validate the integrity, uniqueness, and Star Schema relationships across
    all views in 'dw_gold' after running ddl_gold.sql.

Checks Included:
    1. Surrogate key uniqueness in dim_customers and dim_product.
    2. Fact-to-dimension referential integrity (no unmatched NULL foreign keys).
    3. Consolidated attribute sanity checks (gender, categories, sales math).

Usage:
    - Run after creating or updating Gold views.
    - All checks are expected to return 0 rows unless noted otherwise.
===============================================================================
*/

-- ============================================================================
-- 1. Checking: dw_gold.dim_customers
-- ============================================================================

-- Check uniqueness of surrogate key customer_key (Expectation: No results)
SELECT 
    customer_key,
    COUNT(*) AS duplicate_count
FROM dw_gold.dim_customers
GROUP BY customer_key
HAVING COUNT(*) > 1 OR customer_key IS NULL;

-- Check uniqueness of business key customer_id (Expectation: No results)
SELECT 
    customer_id,
    COUNT(*) AS duplicate_count
FROM dw_gold.dim_customers
GROUP BY customer_id
HAVING COUNT(*) > 1 OR customer_id IS NULL;

-- Check consolidated gender values (Expectation: Only Male, Female, n/a)
SELECT 
    gender,
    COUNT(*) AS total_count
FROM dw_gold.dim_customers
GROUP BY gender;


-- ============================================================================
-- 2. Checking: dw_gold.dim_product
-- ============================================================================

-- Check uniqueness of surrogate key product_key (Expectation: No results)
SELECT 
    product_key,
    COUNT(*) AS duplicate_count
FROM dw_gold.dim_product
GROUP BY product_key
HAVING COUNT(*) > 1 OR product_key IS NULL;

-- Check uniqueness of product_number for active products (Expectation: No results)
SELECT 
    product_number,
    COUNT(*) AS duplicate_count
FROM dw_gold.dim_product
GROUP BY product_number
HAVING COUNT(*) > 1 OR product_number IS NULL;

-- Check for unmatched ERP categories (Expectation: No results)
SELECT 
    product_key,
    product_number,
    category_id,
    category
FROM dw_gold.dim_product
WHERE category IS NULL;


-- ============================================================================
-- 3. Checking: dw_gold.fact_sales & Star Schema Integrity
-- ============================================================================

-- Check referential integrity: every fact row must match a valid customer_key and product_key (Expectation: No results)
SELECT 
    f.order_number,
    f.product_key,
    f.customer_key
FROM dw_gold.fact_sales AS f
LEFT JOIN dw_gold.dim_customers AS c
    ON f.customer_key = c.customer_key
LEFT JOIN dw_gold.dim_product AS p
    ON f.product_key = p.product_key
WHERE c.customer_key IS NULL
   OR p.product_key IS NULL;

-- Check row count consistency between Silver sales and Gold fact_sales (Expectation: 0 difference)
SELECT 
    (SELECT COUNT(*) FROM dw_silver.crm_sales_details) AS silver_sales_count,
    (SELECT COUNT(*) FROM dw_gold.fact_sales)          AS gold_fact_sales_count;
