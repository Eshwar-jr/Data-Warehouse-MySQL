
# ALL THE TABLES IN THE GOLD LAYER SHOULD BE VIRTUAL

-- Pick all the columns that we want to be in the master table from different tables and join them together
-- using "LEFT JOIN". after joining and quality check give FRIENDLY NAMES to the coumns.
-- And sort them in logical order for better readability

# NAMING PRINCIPLES:
  -- Use snake_case with lowercase & (_) with English names
  -- Avoid SQL reserved words

-- -----------------------------------------------------------------------------------------------------------------
#  1. DIMENSION CUSTOMERS:

-- Collecting all the customer informations from the crm_cust_info, erp_loc_a101
--  & erp_cust_az12 and storing in one table:

# Create a dim table as these are descriptive infos. 

DROP VIEW IF EXISTS dw_gold.dim_customer; 
		CREATE VIEW dw_gold.dim_customer as
		select   -- Create a surrogate key for this dimension table in order to connect with the data model
						row_number() over (order by cst_id ) as  customer_key,
						ci.cst_id as customer_id,
						ci.cst_key as customer_number,
						ci.cst_firstname as first_name,  -- giving an alias for all inorder to join with other tables
						ci.cst_lastname as last_name,
						la.cntry as country,
						ci.cst_marital_status as marital_status,
				case 
					   when ci.cst_gndr != "n/a" then ci.cst_gndr
					   else coalesce(ca.gen, "n/a" ) 
				end as gender,
						ca.bdate as birth_date,
						ci.cst_create_date as create_date
		from dw_silver.crm_cust_info ci
		left join dw_silver.erp_cust_az12 ca
		on ci.cst_key = ca.cid
		left join dw_silver.erp_loc_a101 la
		on ci.cst_key = la.cid; 

-- -----------------------------------------------------------------------------------------------------------
# 2. DIMENSION PRODUCTS

DROP VIEW IF EXISTS dw_gold.dim_product;
		CREATE VIEW dw_gold.dim_product as
		select
					row_number() over (order by prd_start_dt, prd_key ) as  product_key,
					pi.prd_id as product_id,
					pi.prd_key as product_number,
					pi.prd_nm as product_name,
					pi.cat_id as category_id,
					pc.cat as category,
					pc.subcat as sub_category,
					pc.maintenance as maintanance,
					pi.prd_cost as product_cost,
					pi.prd_line as product_line,
					pi.prd_start_dt as start_date,
					pi.dwh_create_date as create_date
		from dw_silver.crm_prd_info pi
		left join dw_silver.erp_px_cat_g1v2 pc
		on pi.cat_id = pc.id
        where prd_end_dt is null;
-- ------------------------------------------------------------------------------------------

# 3. FACT SALES
-- As it contains transactions, events, measures and keys it is a "FACT TABLE"
-- FACT is a connection of multiple Dimensions.
-- So, use the dimension's surrogate keys instead of IDs to connect facts with dimension.

DROP VIEW IF EXISTS dw_gold.fact_sales;
		CREATE VIEW dw_gold.fact_sales as
		select
						-- Dimension Keys
						sd.sls_ord_num as order_number,
						dp.product_key,  -- Replaced with surrogate keys
						dc.customer_key ,
						-- Dates
						sd.sls_order_dt as order_date,
						sd.sls_ship_dt as shipping_date,
						sd.sls_due_dt as due_date,
						-- Measures
						sd.sls_sales as sales,
						sd.sls_quantity as quantity,
						sd.sls_price as price,
						-- Audit Metadata
						sd.dwh_create_date as create_date
		from dw_silver.crm_sales_details sd
		left join dw_gold.dim_product dp
		on sd.sls_prd_key = dp.product_number
		left join dw_gold.dim_customer dc
		on sd.sls_cust_id = dc.customer_id

















