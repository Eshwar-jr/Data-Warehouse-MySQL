-- ====================================================================
--         CREATING SILVER LAYER WITH PROPER DATATYPES AND METADATA
-- ====================================================================

DROP TABLE IF EXISTS dw_silver.crm_cust_info;
CREATE TABLE dw_silver.crm_cust_info (
    cst_id              INT,
    cst_key             VARCHAR(50),
    cst_firstname       VARCHAR(100),
    cst_lastname        VARCHAR(100),
    cst_marital_status  VARCHAR(50),
    cst_gndr            VARCHAR(20),
    cst_create_date     DATE,
    dwh_create_date     datetime default now(),  -- Metadata pipeline tracking timestamp
    dwh_load_date       timestamp default current_timestamp,
    dwh_source_system   VARCHAR(50) not null default 'CRM',
    dwh_hash_key        varchar(65) null
);

DROP TABLE IF EXISTS dw_silver.crm_prd_info;
CREATE TABLE dw_silver.crm_prd_info (
    prd_id              INT,
    cat_id              VARCHAR(50),
    prd_key             VARCHAR(50),
    prd_nm              VARCHAR(150),
    prd_cost            DECIMAL(18, 4),     -- Financial value (keeps decimal accuracy)
    prd_line            VARCHAR(50),
    prd_start_dt        DATE,
    prd_end_dt          DATE,
    dwh_create_date     datetime default now(),
    dwh_load_date       timestamp default current_timestamp,
    dwh_source_system   VARCHAR(50) not null default 'CRM',
    dwh_hash_key        varchar(65) null
);

DROP TABLE IF EXISTS dw_silver.crm_sales_details;
CREATE TABLE dw_silver.crm_sales_details (
    sls_ord_num         VARCHAR(50),        -- Order numbers often contain letters/hyphens
    sls_prd_key         VARCHAR(50),        -- Foreign key to product
    sls_cust_id         INT,                -- Foreign key to customer
    sls_order_dt        DATE,
    sls_ship_dt         DATE,
    sls_due_dt          DATE,
    sls_sales           INT,     -- Total sales revenue
    sls_quantity        INT,                -- Count of items sold
    sls_price           INT ,
    dwh_create_date     datetime default now(),
    dwh_load_date       timestamp default current_timestamp,
    dwh_source_system   VARCHAR(50) not null default 'CRM',
    dwh_hash_key        varchar(65) null
);

DROP TABLE IF EXISTS dw_silver.erp_loc_a101;
CREATE TABLE dw_silver.erp_loc_a101 (
    cid                 VARCHAR(50),        -- ERP Customer ID (kept as varchar if it contains prefixes)
    cntry               VARCHAR(100),
    dwh_create_date     datetime default now(),
    dwh_load_date       timestamp default current_timestamp,
    dwh_source_system   VARCHAR(50) not null default 'ERP',
    dwh_hash_key        varchar(65) null
);

DROP TABLE IF EXISTS dw_silver.erp_cust_az12;
CREATE TABLE dw_silver.erp_cust_az12 (
    cid                 VARCHAR(50),        -- ERP Customer ID
    bdate               DATE,
    gen                 VARCHAR(20),
    dwh_create_date     datetime default now(),
    dwh_load_date       timestamp default current_timestamp,
    dwh_source_system   VARCHAR(50) not null default 'ERP',
    dwh_hash_key        varchar(65) null
);

DROP TABLE IF EXISTS dw_silver.erp_px_cat_g1v2;
CREATE TABLE dw_silver.erp_px_cat_g1v2 (
    id                  VARCHAR(50),        -- Category/Product ID
    cat                 VARCHAR(100),
    subcat              VARCHAR(100),
    maintenance         VARCHAR(100),
    dwh_create_date     datetime default now(),
    dwh_load_date       timestamp default current_timestamp,
    dwh_source_system   VARCHAR(50) not null default 'ERP',
    dwh_hash_key        varchar(65) nulL
);
