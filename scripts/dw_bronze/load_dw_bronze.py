# this is python script to load bronze layer from local files with time and number of rows loaded and total required time to load bronze layer
# this script loads data in existing sql table so run ddl bronze layer befor running this if data already exists there it clears it then loads
# so created table is idempotent 

import pandas as pd
from sqlalchemy import create_engine
from sqlalchemy import text
import time  

engine = create_engine("mysql+mysqlconnector://root:hari123@localhost/dw_bronze")

files = {
    "crm_cust_info": r"D:\Learnings\Data Engineering Course\sql-data-warehouse-project\datasets\source_crm\cust_info.csv",
    "crm_prd_info": r"D:\Learnings\Data Engineering Course\sql-data-warehouse-project\datasets\source_crm\prd_info.csv",
    "crm_sales_details": r"D:\Learnings\Data Engineering Course\sql-data-warehouse-project\datasets\source_crm\sales_details.csv",
    "erp_cust_az12": r"D:\Learnings\Data Engineering Course\sql-data-warehouse-project\datasets\source_erp\CUST_AZ12.csv",
    "erp_loc_a101": r"D:\Learnings\Data Engineering Course\sql-data-warehouse-project\datasets\source_erp\LOC_A101.csv",
    "erp_px_cat_g1v2": r"D:\Learnings\Data Engineering Course\sql-data-warehouse-project\datasets\source_erp\PX_CAT_G1V2.csv",
}

total_time_bronze = []

for table, path in files.items():
    start_time = time.time() 
    with engine.begin() as conn:
        conn.execute(text(f"TRUNCATE TABLE dw_bronze.{table}"))
    df = pd.read_csv(path)
    df.to_sql(table, con=engine, if_exists="append", index=False)
    end_time = time.time()
    load_time = end_time - start_time
    total_time_bronze.append(load_time)
    print(f"Loaded {len(df)} rows into {table} in {round(load_time,2)} seconds")

print(f"Total time to load bronze layer is {round(sum(total_time_bronze),2)} seconds")
