/*
script perpose : this script create datawarehouse and other 3 sehmas dw_bronze,dw_silver,dw_gold
warning : this will drop schemas with this name and delete its data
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
