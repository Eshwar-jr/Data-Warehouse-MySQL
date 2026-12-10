-- =================================================================
       # CHECKING AND CLEANING OF DATA FROM BRONZE TO SILVER LAYER
-- =================================================================
# ( CHECK TABLE BY TABLE AND COLUMN BY COLUMN FOR EACH)


# 1.CRM_CUST_INFO:
--------------------------------------------------------------
-- Check for nulls and duplicates in primary key (Expectation : No Results):
		select cst_id, count(*) from dw_bronze.crm_cust_info
		group by cst_id
		having count(*) > 1
		order by count(*);
---------------------------------------------------------------

		select * from 
		(select * ,
		row_number() over (partition by cst_id order by cst_create_date desc) as flag_last
		from dw_bronze.crm_cust_info) as ft
		where flag_last = 1;   -- Elimination of duplicates

-- check for unwanted spaces in each string columns
		select cst_gndr
		from dw_bronze.crm_cust_info
		where cst_gndr != trim(cst_gndr);


# check data quality of silver layer after inserting from bronze layer

		select cst_id, count(*) from dw_silver.crm_cust_info
		group by cst_id
		having count(*) > 1
		order by count(*);  -- check for nulls and duplicates in primary key

		select * from 
		(select * ,
		row_number() over (partition by cst_id order by cst_create_date desc) as flag_last
		from dw_silver.crm_cust_info) as ft
		where flag_last = 1;   -- Elimination of duplicates

-- check for unwanted spaces in each string columns
		select cst_lastname
		from dw_silver.crm_cust_info
		where cst_lastname != trim(cst_lastname);

-- Data standardization & Consistency
		select distinct cst_gndr
		from dw_silver.crm_cust_info;
		select * from dw_silver.crm_cust_info;

-- ==================================================================

# 2.CRM_PRD_INFO:

-- Check for nulls and duplicates in primary key (Expectation : No Results):
		select prd_id, count(*) from dw_bronze.crm_prd_info
		group by prd_id
		having count(*) > 1 or prd_id is null
		order by count(*);

-- check for unwanted spaces (Expectation : No Results)
		select prd_nm
		from dw_bronze.crm_prd_info
		where prd_nm != trim(prd_nm);

-- Check for null/negative numbers (Expectation: No Results):
	select prd_nm -- 1
	from dw_bronze.crm_prd_info
	where prd_nm != trim(prd_nm);

     select prd_cost -- 2
     from dw_bronze.crm_prd_info
     where prd_cost < 0 or prd_cost is null;

-- Data Standardization & Consistensy
		select distinct prd_line
		from dw_bronze.crm_prd_info;  

-- Check for Invalid date orders
		select * from dw_bronze.crm_prd_info
		where prd_end_dt < prd_start_dt;    
-- End date must not be earlier than start date
-- and the end date of one should be the start date of the next.
-- data with start date and no end is fine but data with end date and no start date should be removed
 # SOLUTION 1:
 -- Get only start date from the data
 -- Derive end date from the start date as follows
 -- END DATE = (START DATE OF NEXT - 1)
 -- and keep the end date of last data as null.

select prd_id, prd_key , prd_nm, prd_start_dt,
date_sub(
     lead( prd_start_dt ) over( partition by prd_key order by prd_start_dt),
     interval 1 day
     ) as prd_end_dt
from dw_bronze.crm_prd_info
where prd_key in ('AC-HE-HL-U509-R', 'AC-HE-HL-U509');
-- picking up the values from prd_key which has no correct start or end date
-- and deriving the dates

# CHECK DATA QUALITY AFTER INSERTING

		select prd_id, count(*) from dw_silver.crm_prd_info
		group by prd_id
		having count(*) > 1 or prd_id is null
		order by count(*);

-- check for unwanted spaces (Expectation : No Results)
		select prd_nm
		from dw_silver.crm_prd_info
		where prd_nm != trim(prd_nm);

-- Check for null/negative numbers (Expectation: No Results):
	select prd_nm -- 1
	from dw_silver.crm_prd_info
	where prd_nm != trim(prd_nm);

     select prd_cost -- 2
     from dw_silver.crm_prd_info
     where prd_cost < 0 or prd_cost is null;

-- Data Standardization & Consistensy
		select distinct prd_line
		from dw_silver.crm_prd_info; 

-- Check for Invalid date orders
		select * from dw_silver.crm_prd_info
		where prd_end_dt < prd_start_dt;

# 3.CRM_SALES_DETAILS:
		SELECT
			  sls_ord_num,  -- where sls_ord_num != trim(sls_ord_num)
			  sls_prd_key,  -- where sls_cust_id not in (select cst_id from dw_silver.crm_cust_info)
			  sls_cust_id,  -- check whether these 2 is in crm_prd_info as cst_id,crm_cust_info as cst_id order to JOIN
			  sls_order_dt,
			  sls_ship_dt,
			  sls_due_dt,
			  sls_sales,
			  sls_quantity,
			  sls_price
		FROM dw_bronze.crm_sales_details;
# Check whether the sales details in crm_sales_details can be connected to the crm_prd_info & crm_cust_info:
-- ( Expectation : No Results)
-- where sls_prd_key not in (select prd_key from dw_silver.crm_prd_info);
-- where sls_cust_id not in (select cst_id from dw_silver.crm_cust_info);

-- Check for invalid dates
		select 
		nullif(sls_order_dt, 0) sls_order_dt  -- returns null if 2 values inside the () are equal, if not returns the first expression
		from dw_bronze.crm_sales_details
		where sls_order_dt <= 0  -- Negative no. & 0 cant be cast as date
		or char_length(sls_order_dt) != 8; -- Length of the values in date should be 8
# Also check for the boundaries of the date range
-- where sls_order_dt > 20400101 or sls_order_dt < 19990101
-- these are the highest date and the starting date of the company

# Same for sls_ship_date:
		select 
		nullif(sls_ship_dt, 0) sls_ship_dt  -- returns null if 2 values inside the () are equal, if not returns the first expression
		from dw_bronze.crm_sales_details
		where sls_ship_dt <= 0  -- Negative no. & 0 cant be cast as date
		or char_length(sls_ship_dt) != 8;

# Same for sls_due_date:
		select 
		nullif(sls_due_dt, 0) sls_due_dt  -- returns null if 2 values inside the () are equal, if not returns the first expression
		from dw_bronze.crm_sales_details
		where sls_due_dt <= 0  -- Negative no. & 0 cant be cast as date
		or char_length(sls_due_dt) != 8;

# IF THE RAW DATES ARE ENTERED AS SHORT DATES:
		select
		case 
			-- 1. First clean spaces and pad with a leading zero if it's 7 digits
			WHEN sls_order_dt = 0 OR CHAR_LENGTH(LPAD(TRIM(sls_order_dt), 8, '0')) != 8 THEN NULL
			-- 2. Convert to date using the padded string and lowercase %d
			ELSE STR_TO_DATE(LPAD(TRIM(sls_order_dt), 8, '0'), '%Y%m%d')
		END AS sls_order_dt;
-- ( HOW THIS PROCESSES):
-- LPAD('9052023', 8, '0') turns the value into '09052023'.
-- The CHAR_LENGTH() of this new string is exactly 8.
-- The guard condition passes, and STR_TO_DATE('09052023', '%Y%m%d') successfully
-- converts it into the date 2023-05-09 instead of returning NULL


# Check for invalid Date Orders
		select * from dw_bronze.crm_sales_details
		where sls_order_dt > sls_ship_dt or sls_order_dt > sls_due_dt;
-- Order date must be earlier(smaller) than the shipping and due date
-- Now write this logic in B_to_S

# Check for data consistency : b/w Sales, Quantity and Price
	-- |=============================================================|
	-- | BUSINESS RULES >> Sales = Quantity * Price                  |
	-- |		  --    >> values must not be NULL< zero or negative |
	-- |=============================================================|

		select distinct
		 sls_sales, sls_quantity, sls_price
		FROM dw_bronze.crm_sales_details
		where sls_sales != sls_quantity * sls_price
		or sls_sales is null or sls_quantity is null or sls_price is null
		 or sls_sales <=0 or sls_quantity <=0 or sls_price <=0
		 order by  sls_sales, sls_quantity, sls_price;
 -- here only quantity is in valid form so recalc the sales & price --
 # RULES: If sales is negative, 0 ro null, Derive using Quantity & Price
	  --  id price is 0 or null, calc using sales & quantity
	  --  if Price is negative, convert into positive
# Recalc into useful data:

 WITH cleaned_price_baseline AS (  -- Common Table Expression
    SELECT 
        sls_sales AS old_sales,
        sls_quantity AS old_q,
        sls_price AS old_pr,
        
        -- Step 1: Clean and isolate the unit price first
        CASE 
            WHEN sls_price IS NULL OR sls_price <= 0 
            THEN sls_sales / NULLIF(sls_quantity, 0)
            ELSE abs(sls_price)
        END AS calculated_price
    FROM dw_bronze.crm_sales_details
) -- calculate the clean Price first, and then use that clean price to determine the Sales value
SELECT 
    old_sales,
    old_q,
    old_pr,
    
    -- Step 2: Safely calculate sales using our reliable price baseline
    CASE 
        WHEN old_sales IS NULL OR old_sales <= 0 OR old_sales != old_q * calculated_price 
        THEN old_q * calculated_price
        ELSE old_sales
    END AS sls_sales,
    
    old_q AS sls_quantity,
    calculated_price AS sls_price

FROM cleaned_price_baseline
WHERE old_sales != old_q * old_pr
   OR old_sales IS NULL OR old_q IS NULL OR old_pr IS NULL
   OR old_sales <= 0 OR old_q <= 0 OR old_pr <= 0
ORDER BY old_sales, old_q, old_pr;

 
 # CHECK DATA QUALITY AFTER INSERTING
 
 # Check for invalid Date Orders
		select * from dw_silver.crm_sales_details
		where sls_order_dt > sls_ship_dt or sls_order_dt > sls_due_dt;

# Check for data consistency : b/w Sales, Quantity and Price
		select distinct
		 sls_sales, sls_quantity, sls_price
		FROM dw_silver.crm_sales_details
		where sls_sales != sls_quantity * sls_price
		or sls_sales is null or sls_quantity is null or sls_price is null
		 or sls_sales <=0 or sls_quantity <=0 or sls_price <=0
		 order by  sls_sales, sls_quantity, sls_price;
 -- -------------------------------------------------------------------------------------------------------------
 # 4. ERP_CUST_AZ12:
 
 select 
		 cid, -- this can be connected with crm_cust_info ( cst_key)
			 case when cid like 'NAS%' then substring(cid, 4, length(cid))
			  else cid -- transforming cid by trimming from 4th letter to the rest of the cid inorder to match the cst_key
		end as cid
		 from dw_bronze.erp_cust_az12
 # check if any unmatched data occurs in cid after standardization (Expectation = 0):
		 where  case when cid like 'NAS%' then substring(cid, 4, length(cid))
		   else cid
		 end not in (select distinct cst_key from dw_silver.crm_cust_info);
 
 -- Identify Out of range dates as birthdates
		 select distinct bdate from dw_bronze.erp_cust_az12
		 where bdate < '1930-01-01' or bdate > now();
         
 -- Data Standardization
		select gen,  
		case when upper(trim(gen)) in ( 'F', 'FEMALE') then 'Female'  -- changing from abbrevation
			 when upper(trim(gen)) in ('M', 'MALE') then 'Male'    -- and space removal
			 else 'n/a' 
		end as gen from dw_bronze.erp_cust_az12;

-- after cleaning insert and then check for data quality --
-- ----------------------------------------------------------------------------------------------
 # 5. ERP_LOC_A101:
 
 select 
		 replace(cid, '-' , '')cid,   -- this can be connected with crm_cust_info (cst_key)
		 cntry
		 from dw_bronze.erp_loc_a101 -- check if anything remains
		 where  replace(cid, '-' , '') not in (select distinct cst_key from dw_silver.crm_cust_info);
		 
		 select  distinct
		 case
			 when trim(cntry) = 'DE' then 'Germany'
			 when trim(cntry) in ( 'US','USA') then 'United States'
			 when trim(cntry) = '' or null  then 'n/a'
			 else trim(cntry)
		 end cntry
		 from dw_bronze.erp_loc_a101;
         
 -- Data Quality check after inserting:
 select distinct cntry from dw_silver.erp_loc_a101;
 
 select* from dw_silver.erp_loc_a101;
 
-- -------------------------------------------------------------------------------------------------------- 
  # 6. ERP_PX_CAT_GLV2:
  
  -- Already created a column called 'cat_id' in dw_silver.crm_prd_info inorder to match & join with
  -- 'id' in dw_bronze.erp_px_cat_g1v2. So no need for checking 'id' column
 select * from dw_silver.crm_prd_info;
 
 -- Check  for unwanted spaces:
		 select * from dw_bronze.erp_px_cat_g1v2
		 where cat != trim(cat) or subcat != trim(subcat) or maintenance != trim(maintenance);
		 -- Data standardization:
		 select distinct cat #same for subcat, maintenance
		 from dw_bronze.erp_px_cat_g1v2;
		  -- Data Quality check after inserting as above:
		 select * from dw_silver.erp_px_cat_g1v2;
 
 
 -- =======================================================================
 --       CHECKS AFTER INSERTING IN GOLD LAYER:
 -- =======================================================================

#  1. DIMENSION CUSTOMERS:
-- Check if any data duplication after joining 
			select cst_id, count(*) from ( 
			select 
					ci.cst_id, -- giving an alias inorder to join with other tables
					ci.cst_key,
					ci.cst_firstname,
					ci.cst_lastname,
					ci.cst_marital_status,
					ci.cst_gndr,
					ci.cst_create_date,
					ca.bdate,
					ca.gen,
					la.cntry
			from dw_silver.crm_cust_info ci
			left join dw_silver.erp_cust_az12 ca
			on ci.cst_key = ca.cid
			left join dw_silver.erp_loc_a101 la
			on ci.cst_key = la.cid
			) b group by cst_id having count(*) > 1;
 
 
# DATA INTEGRATION:
 -- There are 2 gender columns after joining so check the quality of both.
 
 select distinct ci.cst_gndr,ca.gen,
 -- After checkig join quality and assuming the master source(CRM):
			 case 
			   when ci.cst_gndr != "n/a" then ci.cst_gndr
			   else coalesce(ca.gen, "n/a" ) -- to conv. null values
			end as Gender
			from dw_silver.crm_cust_info ci
			left join dw_silver.erp_cust_az12 ca
			on ci.cst_key = ca.cid
			left join dw_silver.erp_loc_a101 la
			on ci.cst_key = la.cid
			order by 1,2;

-- HERE IF ANY NULLS APPEARS THEN ITS OFTEN FROM THE JOINS. SQL RETURNS NULL IF THERE ISNT ANY MATCH.
 -- IF THE VALUES OF BOTH COLUMNS DIFFER, THEN ASK THE EXPECTS WHICH SOURCE IS THE MASTER
 -- THEN USE THE MASTER SOURCE AS PRIMARY COLUMN OPTION
 
 select distinct gender from dw_gold.dim_customer;
 
-- -----------------------------------------------------------------------------------------------------------
# 2. DIMENSION PRODUCTS:
-- Check if any data duplication after joining 
			select product_key, count(*) from ( 
					select
					row_number() over (order by prd_id ) as  product_number,
					pi.prd_id as product_id,
					pi.cat_id as category_id,
					pi.prd_key as product_key,
					pi.prd_cost as product_cost,
					pi.prd_line as product_line,
					pc.cat as category,
					pc.subcat as sub_category,
					pc.maintenance as maintanance,
					pi.prd_start_dt as start_date,
					pi.dwh_create_date as create_date
					from dw_silver.crm_prd_info pi
					left join dw_silver.erp_px_cat_g1v2 pc
					on pi.cat_id = pc.id
-- filtering out the products those are not finished yet cuz we dont need historical data:
			where prd_end_dt is null
			) b group by product_key having count(*) > 1;
 -- ------------------------------------------------------------------------------------------

# 3. FACT SALES

# DATA LOOKUP
-- Replace the Original IDs(prd_key, cust_id) with surrogate keys.

# Quality check: 
-- Check foreign key integrity (Dimensions):
					select * from dw_gold.fact_sales f
					left join dw_gold.dim_customer c
					on c.customer_key = f.customer_key
					left join dw_gold.dim_product p
					on p.product_key = f.product_key
					where p.product_key is null;


select * from dw_gold.fact_sales;
 
 
 
 
 
 
 
 





