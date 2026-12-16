# Data Catalog — Gold Layer (`dw_gold`)

## Overview
The Gold Layer (`dw_gold`) serves as the business-ready analytical layer modeled as a **Star Schema**. It consolidates, cleans, and structures data from the Silver Layer (`dw_silver`) into dimension and fact views optimized for BI reporting and ad-hoc analytics.

---

## 1. `dw_gold.dim_customers`
* **Purpose:** Stores enriched, deduplicated customer profiles combining CRM identity/demographic records with ERP birthdates and country data.
* **Grain:** One row per unique customer.
* **Source Tables:** `dw_silver.crm_cust_info`, `dw_silver.erp_cust_az12`, `dw_silver.erp_loc_a101`

| Column Name | Data Type | Description | Example |
| :--- | :--- | :--- | :--- |
| `customer_key` | `BIGINT` / `INT` | Surrogate primary key generated for Gold layer joins. | `1` |
| `customer_id` | `INT` | Unique numeric customer identifier from the CRM system. | `11000` |
| `customer_number` | `VARCHAR` | Alphanumeric business customer code used across systems. | `AW00011000` |
| `first_name` | `VARCHAR` | Customer's trimmed first name. | `Jon` |
| `last_name` | `VARCHAR` | Customer's trimmed last name. | `Yang` |
| `country` | `VARCHAR` | Standardized country of residence from ERP location records. | `Australia` |
| `marital_status` | `VARCHAR` | Standardized marital status (`Single`, `Married`, or `n/a`). | `Married` |
| `gender` | `VARCHAR` | Consolidated gender (`Male`, `Female`, or `n/a`), prioritizing CRM with ERP fallback. | `Male` |
| `birthdate` | `DATE` | Customer's date of birth (`YYYY-MM-DD`). | `1971-10-06` |
| `create_date` | `DATE` | Date the customer record was created in CRM. | `2025-10-06` |

---

## 2. `dw_gold.dim_product`
* **Purpose:** Stores current, active product catalog details enriched with ERP product categories, subcategories, and maintenance flags (historical versions excluded).
* **Grain:** One row per active product.
* **Source Tables:** `dw_silver.crm_prd_info`, `dw_silver.erp_px_cat_g1v2`

| Column Name | Data Type | Description | Example |
| :--- | :--- | :--- | :--- |
| `product_key` | `BIGINT` / `INT` | Surrogate primary key generated for Gold layer joins. | `1` |
| `product_id` | `INT` | Unique numeric product identifier from the CRM system. | `210` |
| `product_number` | `VARCHAR` | Standardized alphanumeric product SKU/code used to link sales. | `FR-R92B-58` |
| `product_name` | `VARCHAR` | Descriptive name of the product. | `HL Road Frame - Black- 58` |
| `category_id` | `VARCHAR` | Category code linking CRM products to ERP categories. | `CO_RF` |
| `category` | `VARCHAR` | High-level product category from ERP. | `Components` |
| `subcategory` | `VARCHAR` | Detailed product subcategory from ERP. | `Road Frames` |
| `maintenance` | `VARCHAR` | Indicates whether the product requires maintenance (`Yes` or `No`). | `Yes` |
| `cost` | `DECIMAL` / `INT` | Standard unit cost of the product. | `1059` |
| `product_line` | `VARCHAR` | Standardized product line (`Mountain`, `Road`, `Touring`, `Other Sales`, `n/a`). | `Road` |
| `start_date` | `DATE` | Effective start date of the active product version (`YYYY-MM-DD`). | `2003-07-01` |

---

## 3. `dw_gold.fact_sales`
* **Purpose:** Records transactional sales line items linked to `dim_product` and `dim_customers` via surrogate keys for revenue, quantity, and pricing analysis.
* **Grain:** One row per product line item within a sales order.
* **Source Tables:** `dw_silver.crm_sales_details`, `dw_gold.dim_product`, `dw_gold.dim_customers`

| Column Name | Data Type | Description | Example |
| :--- | :--- | :--- | :--- |
| `order_number` | `VARCHAR` | Unique sales order identifier (can span multiple line items). | `SO54496` |
| `product_key` | `BIGINT` / `INT` | Foreign key referencing `dw_gold.dim_product.product_key`. | `282` |
| `customer_key` | `BIGINT` / `INT` | Foreign key referencing `dw_gold.dim_customers.customer_key`. | `5400` |
| `order_date` | `DATE` | Date the sales order was placed (`YYYY-MM-DD`). | `2013-03-16` |
| `ship_date` | `DATE` | Date the order was shipped (`YYYY-MM-DD`). | `2013-03-23` |
| `due_date` | `DATE` | Payment/delivery due date (`YYYY-MM-DD`). | `2013-03-28` |
| `sales_amount` | `DECIMAL` / `INT` | Total line-item revenue (`quantity * price`). | `25` |
| `quantity` | `INT` | Number of units sold in the line item. | `1` |
| `price` | `DECIMAL` / `INT` | Unit selling price of the product. | `25` |
