----------------------------------------------------------
# CREATE ONE MASTER DATABASE AND THREE SUB LAYER DATABASES
----------------------------------------------------------
create database Datawarehouse;
use Datawarehouse;
create database dw_bronze;
create database dw_silver;
create database dw_gold;

-- =========================================
          # DDL COMMANDS 
-- =========================================

# CREATING BRONZE LAYER:

drop table if exists dw_bronze.crm_cust_info;
CREATE TABLE dw_bronze.crm_cust_info (
    cst_id          VARCHAR(255),
    cst_key         VARCHAR(255),
    cst_firstname   VARCHAR(255),
    cst_lastname    VARCHAR(255),
    cst_marital_status VARCHAR(250),
	cst_gndr VARCHAR(50),
    cst_create_date VARCHAR(255)
);

DROP TABLE IF EXISTS dw_bronze.crm_prd_info;
CREATE TABLE dw_bronze.crm_prd_info (
       prd_id       VARCHAR(255),
       prd_key      VARCHAR(255),
       prd_nm       VARCHAR(255),
       prd_cost     VARCHAR(255),
       prd_line     VARCHAR(255),
       prd_start_dt VARCHAR(255),
       prd_end_dt   VARCHAR(255)
);

DROP TABLE IF EXISTS dw_bronze.crm_sales_details;
CREATE TABLE dw_bronze.crm_sales_details (
       sls_ord_num  VARCHAR(255),
       sls_prd_key  VARCHAR(255),
       sls_cust_id  VARCHAR(255),
       sls_order_dt VARCHAR(255),
       sls_ship_dt  VARCHAR(255),
       sls_due_dt   VARCHAR(255),
       sls_sales    VARCHAR(255),
       sls_quantity VARCHAR(255),
       sls_price    VARCHAR(255)
);

DROP TABLE IF EXISTS dw_bronze.erp_loc_a101;
CREATE TABLE dw_bronze.erp_loc_a101 (
       cid          VARCHAR(255),
       cntry        VARCHAR(255)
);

DROP TABLE IF EXISTS dw_bronze.erp_cust_az12;
CREATE TABLE dw_bronze.erp_cust_az12 (
       cid          VARCHAR(255),
       bdate        VARCHAR(255),
       gen          VARCHAR(255)
);

DROP TABLE IF EXISTS dw_bronze.erp_px_cat_g1v2;
CREATE TABLE dw_bronze.erp_px_cat_g1v2 (
       id           VARCHAR(255),
       cat          VARCHAR(255),
       subcat       VARCHAR(255),
       maintenance  VARCHAR(255)
);

-- =============================================
      # IMPORT FILES INTO BRONZE LAYER
-- =============================================

# 1.CRM_CUST_INFO:
		SELECT '>> Importing File: crm_cust_info.csv' AS `Log`;
		truncate table dw_bronze.crm_cust_info;  -- To prevent data duplication when running multiple times 
		SET GLOBAL local_infile = 1;
		LOAD DATA LOCAL INFILE './datasets/source_crm/cust_info.csv'
		INTO TABLE dw_bronze.crm_cust_info
		FIELDS TERMINATED BY ','
		LINES TERMINATED BY '\r\n'
		IGNORE 1 LINES;

# 2.CRM_PRD_INFO
		SELECT '>> Importing File: prd_info.csv' AS `Log`;
		truncate table dw_bronze.crm_prd_info;
		LOAD DATA LOCAL INFILE './datasets/source_crm/prd_info.csv'
		INTO TABLE dw_bronze.crm_prd_info
		FIELDS TERMINATED BY ','
		LINES TERMINATED BY '\r\n'
		IGNORE 1 LINES;
        
# 3.CRM_SALES_DETAILS:
		SELECT '>> Importing File: sales_details.csv' AS `Log`;
		truncate table dw_bronze.crm_sales_details;
		LOAD DATA LOCAL INFILE './datasets/source_crm/sales_details.csv'
		INTO TABLE dw_bronze.crm_sales_details
		FIELDS TERMINATED BY ','
		LINES TERMINATED BY '\r\n'
		IGNORE 1 LINES;
    
 # 4. ERP_CUST_AZ12:
		SELECT '>> Importing File: erp_cust.csv' AS `Log`;
		truncate table dw_bronze.erp_loc_a101;
		LOAD DATA LOCAL INFILE './datasets/source_erp/loc_a101.csv'
		INTO TABLE dw_bronze.erp_loc_a101
		FIELDS TERMINATED BY ','
		LINES TERMINATED BY '\r\n'
		IGNORE 1 LINES;
    
 # 5. ERP_LOC_A101:
		SELECT '>> Importing File: erp_loc.csv' AS `Log`;
		truncate table dw_bronze.erp_cust_az12;
		LOAD DATA LOCAL INFILE './datasets/source_erp/cust_az12.csv'
		INTO TABLE dw_bronze.erp_cust_az12
		FIELDS TERMINATED BY ','
		LINES TERMINATED BY '\r\n'
		IGNORE 1 LINES;
    
 # 6. ERP_PX_CAT_GLV2:
		SELECT '>> Importing File: erp_px_cat.csv' AS `Log`;
		truncate table dw_bronze.erp_px_cat_g1v2;
		LOAD DATA LOCAL INFILE './datasets/source_erp/px_cat_g1v2.csv'
		INTO TABLE dw_bronze.erp_px_cat_g1v2
		FIELDS TERMINATED BY ','
		LINES TERMINATED BY '\r\n'
		IGNORE 1 LINES;

    SELECT 'Bronze Layer File Import Completed Successfully' AS `Log`;

-- ------------------------------------------------------
# CHECK DATA QUALITY AFTER EACH LOAD
SELECT * FROM dw_bronze.crm_cust_info LIMIT 10 ;
select count(*) from dw_bronze.crm_cust_info;
-- -----------------------------------------------------


