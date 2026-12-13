/*
===============================================================================
Initialize Data Warehouse Databases (MySQL)
===============================================================================
Purpose:
    Drops and recreates the 'dw_bronze', 'dw_silver', and 'dw_gold' databases
    for the warehouse layers.

WARNING:
    Drops existing 'dw_bronze', 'dw_silver', and 'dw_gold' databases and all
    data inside them. Back up any needed data before running.
===============================================================================
*/

drop database if exists DataWarehouse;
create database DataWarehouse;
use DataWarehouse;

drop database if exists dw_bronze;
create database dw_bronze;
drop database if exists dw_silver;
create database dw_silver;
drop database if exists dw_gold;
create database dw_gold;
