-- ============================================================
--   INSERTING INTO SILVER LAYER TABLE BY TABLE AFTER CLEANING:
-- ============================================================

DROP PROCEDURE IF EXISTS dw_silver.LoadSilverLayer;

DELIMITER //

CREATE PROCEDURE dw_silver.LoadSilverLayer()
BEGIN
	DECLARE v_start_time DATETIME;
    DECLARE v_end_time DATETIME;
    DECLARE v_batch_start_time DATETIME;
    DECLARE v_batch_end_time DATETIME;
    
	DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 
            @p_sqlstate = RETURNED_SQLSTATE, 
            @p_errno = MYSQL_ERRNO, 
            @p_msg = MESSAGE_TEXT;

        SELECT 'ERROR OCCURED DURING LOADING BRONZE LAYER' AS `Log`;
        SELECT CONCAT('Error Message: ', @p_msg) AS `Log`;
        SELECT CONCAT('Error Number: ', @p_errno) AS `Log`;
        SELECT CONCAT('Error State: ', @p_sqlstate) AS `Log`;
        RESIGNAL;
    END;
    
    SET v_batch_start_time = NOW();
    
    SELECT 'Loading Silver Layer' AS `Log`;

    SELECT 'Loading CRM Tables' AS `Log`;

    SET v_start_time = NOW();

		# 1.CRM_CUST_INFO:
		truncate dw_silver.crm_cust_info;
		select 'TRUNCATE COMPLETED. INSERTING INTO DW_SILVER.CRM_CUST_INFO...' as  `Log`;
		insert into dw_silver.crm_cust_info (  
			   cst_id, 
			   cst_key,
			   cst_firstname,
			   cst_lastname,
			   cst_marital_status,
			   cst_gndr,
			   cst_create_date,
			   dwh_load_date,
			   dwh_source_system,
			   dwh_hash_key
		)
		select           -- 1. data standardization processes
		cst_id,
		cst_key,
		trim(cst_firstname) as cst_firstname, -- Elimination of unwanted spaces
		trim(cst_lastname) as cst_lastname,

		case when upper(trim(cst_marital_status)) = 'M' then 'Married' 
			 when upper(trim(cst_marital_status)) = 'S' then 'Single'
			 else 'n/a'  -- standard missing value notation
		end cst_marital_status,

		case when upper(trim(cst_gndr)) = 'F' then 'Female'  -- changing from abbrevation
			 when upper(trim(cst_gndr)) = 'M' then 'Male'    -- and space removal
			 else 'n/a' 
		end cst_gndr,
		cst_create_date,
		current_timestamp() as dwh_load_date,
		'CRM_SYSTEM' as dwh_source_system,
			MD5(CONCAT(
				COALESCE(TRIM(cst_firstname), ''), '||',
				COALESCE(TRIM(cst_lastname), ''), '||',
				COALESCE(UPPER(TRIM(cst_marital_status)), ''), '||',
				COALESCE(UPPER(TRIM(cst_gndr)), '')
			)) AS dwh_hash_key
		from (
			select * ,
			row_number() over (partition by cst_id order by cst_create_date desc) as flag_last
			from dw_bronze.crm_cust_info
			where cst_id is not null
			and trim(cst_id) <>''
		) as ft
		where flag_last = 1;
        
            SET v_end_time = NOW();
    
		SELECT CONCAT('>> Load Duration: ', TIMESTAMPDIFF(SECOND, v_start_time, v_end_time), ' seconds') AS `Log`;
-- ----------------------------------------------------------------------------------------------------------------------
		# 2.CRM_PRD_INFO
        
        SET v_start_time = NOW();
		truncate dw_silver.crm_prd_info;
		select 'TRUNCATE COMPLETED. INSERTING INTO DW_SILVER.CRM_PRD_INFO...' as  `Log`;
		insert into dw_silver.crm_prd_info (
			prd_id,
			cat_id, 
			prd_key, 
			prd_nm ,
			prd_cost, 
			prd_line,
			prd_start_dt,
			prd_end_dt, 
			dwh_create_date, 
			dwh_load_date, 
			dwh_source_system,
			dwh_hash_key
		)
		select 
			prd_id, 
		replace( substring(prd_key,1, 5), '-' , '_' ) as cat_id, 
		substring(prd_key, 7, length(prd_key)) as prd_key,   
			prd_nm,
			COALESCE(NULLIF(prd_cost, ''), 0) AS prd_cost,
		-- NULLIF turns blank spaces '' into NULL, and COALESCE turns all NULLs into 0. It catches both types of empty values.
		case upper(trim(prd_line))
			   when 'M' then 'Mountain'
			   when 'R' then 'Road'
			   when 'S' then 'Other Sales'  -- simplified case statement
			   when'T' then 'Touring'
			else 'n/a'
			end as prd_line,  
			cast(prd_start_dt as date) as prd_start_dt,
			cast(date_sub(
			 lead( prd_start_dt ) over( partition by prd_key order by prd_start_dt),
			 interval 1 day) as date 
			 ) as prd_end_dt,  -- calc end date as one day before the next start date
			 CURRENT_TIMESTAMP() AS dwh_create_date,
			 current_timestamp() as dwh_load_date,
			'CRM_SYSTEM' as dwh_source_system,
			 MD5(CONCAT(
					COALESCE(UPPER(TRIM(SUBSTRING(prd_key, 7, LENGTH(prd_key)))), ''), '||',
					COALESCE(UPPER(TRIM(REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_'))), '')
				)) AS dwh_hash_key
		from dw_bronze.crm_prd_info;
        
                    SET v_end_time = NOW();
    
		SELECT CONCAT('>> Load Duration: ', TIMESTAMPDIFF(SECOND, v_start_time, v_end_time), ' seconds') AS `Log`;

-- ----------------------------------------------------------------------------------------------------------------------
        # 3.CRM_SALES_DETAILS:
        
		 SET v_start_time = NOW();
		truncate dw_silver.crm_sales_details;
		select 'TRUNCATE COMPLETED. INSERTING INTO DW_SILVER.CRM_SALES_DETAILS...' as  `Log`;
		INSERT INTO dw_silver.crm_sales_details (
			sls_ord_num, 
			sls_prd_key,  
			sls_cust_id,
			sls_order_dt,
			sls_ship_dt,
			sls_due_dt,
			sls_sales,
			sls_quantity,
			sls_price,
			dwh_create_date,
			dwh_load_date,
			dwh_source_system,
			dwh_hash_key
		)
		-- Step 1: Handle independent data cleaning and calculate the reliable price baseline
		WITH cleaned_price_baseline AS (
			SELECT
				sls_ord_num,
				sls_prd_key,
				sls_cust_id,
				CASE -- handling invalid data
					WHEN sls_order_dt <= 0 OR CHAR_LENGTH(sls_order_dt) != 8 THEN NULL
					ELSE STR_TO_DATE(sls_order_dt, '%Y%m%d')  -- data typecasting
				END AS cleaned_order_dt,
				CASE 
					WHEN sls_ship_dt = 0 OR CHAR_LENGTH(TRIM(sls_ship_dt)) != 8 THEN NULL
					ELSE STR_TO_DATE(TRIM(sls_ship_dt), '%Y%m%d')
				END AS cleaned_ship_dt,
				CASE 
					WHEN sls_due_dt = 0 OR CHAR_LENGTH(TRIM(sls_due_dt)) != 8 THEN NULL
					ELSE STR_TO_DATE(TRIM(sls_due_dt), '%Y%m%d')
				END AS cleaned_due_dt,
				
				sls_sales AS old_sales,
				sls_quantity AS old_q,
				sls_price AS old_pr,
				
				-- Safely clean and isolate the unit price first
				CASE 
					WHEN sls_price IS NULL OR sls_price <= 0 
					THEN ABS(sls_sales) / NULLIF(sls_quantity, 0)
					ELSE ABS(sls_price)
				END AS calculated_price
			FROM dw_bronze.crm_sales_details
		)
		-- Step 2: Use the baseline to safely map columns in the exact structure expected by the Silver table
		SELECT
			sls_ord_num,
			sls_prd_key,
			sls_cust_id,
			cleaned_order_dt AS sls_order_dt,
			cleaned_ship_dt AS sls_ship_dt,
			cleaned_due_dt AS sls_due_dt,
			
			-- Clean and derive the final sales value safely using the calculated_price baseline
			CASE -- handling null & invalid data
				WHEN old_sales IS NULL OR old_sales <= 0 OR old_sales != old_q * calculated_price 
				THEN old_q * calculated_price
				ELSE old_sales
			END AS sls_sales,
			
			old_q AS sls_quantity,
			calculated_price AS sls_price,
			
			CURRENT_TIMESTAMP() AS dwh_create_date,
			CURRENT_TIMESTAMP() AS dwh_load_date,
			'CRM_SYSTEM' AS dwh_source_system,
			MD5(CONCAT(
				COALESCE(UPPER(TRIM(sls_ord_num)), ''), '||',
				COALESCE(UPPER(TRIM(sls_prd_key)), '')
			)) AS dwh_hash_key
		FROM cleaned_price_baseline;
        
                    SET v_end_time = NOW();
    
		SELECT CONCAT('>> Load Duration: ', TIMESTAMPDIFF(SECOND, v_start_time, v_end_time), ' seconds') AS `Log`;

-- ----------------------------------------------------------------------------------------------------------------------
		 # 4. ERP_CUST_AZ12:
		 
			 SELECT 'Loading ERP Tables' AS `Log`;
             
		 SET v_start_time = NOW();
		 truncate dw_silver.erp_cust_az12;
		 select 'TRUNCATE COMPLETED. INSERTING INTO DW_SILVER.ERP_CUST_AZ12...' as  `Log`;
		 insert into dw_silver.erp_cust_az12(
			cid,
			bdate,
			gen,
			dwh_create_date,
			dwh_load_date,
			dwh_source_system, 
			dwh_hash_key)
		  select 
			 case when cid like 'NAS%' then substring(cid, 4, length(cid))
			  else cid -- transforming cid by trimming from 4th letter to the rest of the cid inorder to match the cst_key
		end as cid,
			 case when bdate > now() or bdate < '1930-01-01' then null
			  else bdate 
		 end as bdate,
		 case when upper(trim(gen)) in ( 'F', 'FEMALE') then 'Female'  
			 when upper(trim(gen)) in ('M', 'MALE') then 'Male' 
			 else 'n/a'   -- Normalize & handle unknown cases
		end as gen,
			CURRENT_TIMESTAMP() AS dwh_create_date,
			CURRENT_TIMESTAMP() AS dwh_load_date,
			'ERP_SYSTEM' AS dwh_source_system,
		-- Hash Key Logic (MD5 composite of the natural keys/attributes)
			MD5(CONCAT(
				COALESCE(TRIM(cid), ''), '||',
				COALESCE(DATE_FORMAT(bdate, '%Y-%m-%d'), ''), '||',
				COALESCE(UPPER(TRIM(gen)), '')
			))AS dwh_hash_key
		from dw_bronze.erp_cust_az12;

                    SET v_end_time = NOW();
    
		SELECT CONCAT('>> Load Duration: ', TIMESTAMPDIFF(SECOND, v_start_time, v_end_time), ' seconds') AS `Log`;

-- ----------------------------------------------------------------------------------------------------------------------
		 # 5. ERP_LOC_A101:
	
		SET v_start_time = NOW();
		truncate dw_silver.erp_loc_a101;
		select 'TRUNCATE COMPLETED. INSERTING INTO DW_SILVER.ERP_LOC_A101...' as  `Log`;
		 insert into dw_silver.erp_loc_a101(
			cid, 
			cntry,
			dwh_create_date,
			dwh_load_date,
			dwh_source_system ,
			dwh_hash_key)
		 select 
			replace(cid, '-' , '')cid,
			 case
				 when trim(cntry) = 'DE' then 'Germany'
				 when trim(cntry) in ( 'US','USA') then 'United States'
				 when trim(cntry) = '' or null  then 'n/a'
				 else trim(cntry)
			 end as cntry, -- Data Normalization
			 CURRENT_TIMESTAMP() AS dwh_create_date,
			 CURRENT_TIMESTAMP() AS dwh_load_date,
			'ERP_SYSTEM' AS dwh_source_system,
			  MD5(CONCAT(
				COALESCE(TRIM(cid), ''), '||',
				COALESCE(UPPER(TRIM(cntry)), '')
			)) AS dwh_hash_key
		 from dw_bronze.erp_loc_a101;

                    SET v_end_time = NOW();
    
		SELECT CONCAT('>> Load Duration: ', TIMESTAMPDIFF(SECOND, v_start_time, v_end_time), ' seconds') AS `Log`;
-- ----------------------------------------------------------------------------------------------------------------------
		 # 6. ERP_PX_CAT_GLV2:
         
		SET v_start_time = NOW();
		truncate dw_silver.erp_px_cat_g1v2;
		select 'TRUNCATE COMPLETED. INSERTING INTO DW_SILVER.ERP_PX_CAT_GLV21...' as  `Log`;
		insert into dw_silver.erp_px_cat_g1v2(
			id, 
			cat , 
			subcat, 
			maintenance, 
			dwh_create_date,
			dwh_load_date, 
			dwh_source_system , 
			dwh_hash_key)
		select 	id, 
			cat , 
			subcat, 
			maintenance,
			CURRENT_TIMESTAMP() AS dwh_create_date,
			CURRENT_TIMESTAMP() AS dwh_load_date,
			'ERP_SYSTEM' AS dwh_source_system,
				MD5(CONCAT(
				COALESCE(TRIM(id), ''), '||',
				COALESCE(UPPER(TRIM(cat)), ''), '||',
				COALESCE(UPPER(TRIM(subcat)), ''), '||',
				COALESCE(UPPER(TRIM(maintenance)), '')
			)) AS dwh_hash_key
		from dw_bronze.erp_px_cat_g1v2;
        
                    SET v_end_time = NOW();
    
		SELECT CONCAT('>> Load Duration: ', TIMESTAMPDIFF(SECOND, v_start_time, v_end_time), ' seconds') AS `Log`;
        
            SET v_batch_end_time = NOW();

    SELECT 'Loading Silver Layer is Completed' AS `Log`;
    SELECT CONCAT('    - Total Load Duration: ', TIMESTAMPDIFF(SECOND, v_batch_start_time, v_batch_end_time), ' seconds') AS `Log`;

END // 
--   after declaring all tables put it inside a stored procedure  --
DELIMITER ;

CALL dw_silver.LoadSilverLayer();










