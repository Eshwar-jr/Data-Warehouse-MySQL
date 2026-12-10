/*
===================================================
              EXPLORATORY DATA ANALYSIS
===================================================
Before querying explore the databases and its structure
*/

# 1. DATABASE EXPLORATION:

-- Explore all tables/columns in the database:
SELECT * 
FROM INFORMATION_SCHEMA.TABLES; -- / COLUMNS;

# Filter by schema:
		SELECT * FROM INFORMATION_SCHEMA.COLUMNS 
		WHERE TABLE_SCHEMA = 'dw_gold';

# Filter by specific table:
		SELECT * FROM INFORMATION_SCHEMA.COLUMNS 
		WHERE TABLE_SCHEMA = 'dw_gold' AND TABLE_NAME = 'dim_customer';
        
-- ---------------------------------------------------------------------------------
# 2. DIMENSION EXPLORATION:

-- identify unique values/ categories in each dimension
-- Recognizing how data is grouped/segmented

# Explore about the customers
		select distinct country from dw_gold.dim_customer;
		select distinct marital_status from dw_gold.dim_customer;
		select distinct gender from dw_gold.dim_customer;

# Explore about the products
		select distinct category, sub_category, product_name from dw_gold.dim_product
		order by 1,2,3;
		select distinct maintanance from dw_gold.dim_product;

-- ---------------------------------------------------------------------------------
# 3. DATE EXPLORATION:

-- Identify the earliest and latest dates ( Boundaries)
-- Understand the scope of data & its timespan

# Find dates of first & last order with the years of sales available:
select 
	min(order_date) as first_order_date,
	max(order_date) as last_order_date,
TIMESTAMPDIFF(YEAR, MIN(order_date), MAX(order_date)) AS order_range_in_years
from dw_gold.fact_sales;

# Find the youngest & oldest customer:
		(SELECT first_name, last_name, birth_date, 'Oldest' AS customer_type
		 FROM dw_gold.dim_customer
		 WHERE birth_date IS NOT NULL
		 ORDER BY birth_date ASC
		 LIMIT 1)
UNION ALL
		(SELECT first_name, last_name, birth_date, 'Youngest' AS customer_type
		 FROM dw_gold.dim_customer
		 WHERE birth_date IS NOT NULL
		 ORDER BY birth_date DESC
		 LIMIT 1);

# To get the age:
select
	min(birth_date) as oldest_birthdate,
    TIMESTAMPDIFF(YEAR, MIN(birth_date), now()) AS oldest_age,
	max(birth_date) as youngest_birthdate,
    TIMESTAMPDIFF(YEAR, Max(birth_date), now()) AS youngest_age
 from dw_gold.dim_customer;

-- ---------------------------------------------------------------------------------
# 4. MEASURES EXPLORATION:

-- Calculate the key metric of business ( Big Numbers)
-- Highest level of Aggregation | Lowest Level of Details

# Total sales:
   select sum(sales) as total_sales from dw_gold.fact_sales;

# Number of items sold:
   select count(quantity) as total_quantity from dw_gold.fact_sales;
   
# Avg selling price:
   select avg(price) as average_price from dw_gold.fact_sales;

# Total Number of Orders:
   select count(distinct order_number) as total_orders from dw_gold.fact_sales;

# Total Number of products:
    select count(distinct product_number) as total_products from dw_gold.dim_product;

# Total Number of Customer:
   select count(distinct customer_number) as total_customers from dw_gold.dim_customer;

# Total Number of customers who placed Order:
   select count(distinct customer_key) as ordered_customers from dw_gold.fact_sales;
/*
=============================================================================
        GENERATE A REPORT OF ALL THE KEY METRICS IN THE BUSINESS:
=============================================================================
*/

select 'Total Sales' as measure_name, cast(sum(sales) as char) as measure_value from dw_gold.fact_sales
union all
select 'Total Quantity' as measure_name, cast(sum(quantity) as char) as measure_value from dw_gold.fact_sales
union all
select 'Average price' as measure_name, cast(avg(price) as char) as measure_value from dw_gold.fact_sales
union all
select 'Total no. of Orders' as measure_name, cast(count(distinct order_number) as char) as measure_value from dw_gold.fact_sales
union all
select 'Total no. of products' as measure_name, cast(count(product_name) as char) as measure_value from dw_gold.dim_product
union all
select 'Total no. of Customers' as measure_name, cast(count(customer_key) as char) as measure_value from dw_gold.dim_customer;

-- ---------------------------------------------------------------------------------
# 5. MAGNITUDE ANALYSIS:

-- FORMULA : (Measure) / (Dimension)
-- Compare the measure values by categories
-- Helps to understand the importance of diff categories

# Total Customers by countries:
select country, count(customer_key) as total_customers
from dw_gold.dim_customer
group by country
order by total_customers desc;

# Total Customers by gender:
select gender, count(customer_key) as total_customers
from dw_gold.dim_customer
group by gender order by total_customers desc;

# Total products by category:
select category, count(product_key) as total_products
from dw_gold.dim_product
group by category order by total_products desc;

# Average costs in each category:
select category, avg(product_cost) as avg_cost
from dw_gold.dim_product
group by category order by avg_cost desc;

# Total revenue generated in each category:
select c.category, sum(f.sales) as total_revenue
from dw_gold.fact_sales f     -- Always start with FACT then LEFT join with dimensions
left join dw_gold.dim_product c
on c.product_key = f.product_key
group by c.category order by total_revenue desc;


# Total revenue generated by each customer:
select
c.customer_key,
first_name,
last_name,
sum(f.sales) as total_revenue
from dw_gold.fact_sales f     -- Always start with FACT then LEFT join with dimensions
left join dw_gold.dim_customer c
on c.customer_key = f.customer_key
group by 
c.customer_key,
first_name,
last_name
order by total_revenue desc;

# Distribution of sold items across countries:
select
c.country,
sum(f.quantity) as sold_items
from dw_gold.fact_sales f     -- Always start with FACT then LEFT join with dimensions
left join dw_gold.dim_customer c
on c.customer_key = f.customer_key
group by c.country
order by sold_items desc;

-- ---------------------------------------------------------------------------------
# 6. RANKING ANALYSIS:

-- Order the values of dimensions by measure ( like Top performers/ Bottom performers)
-- FORMULA: Rank(dimensions) / Aggregate(Measures)

# Which 5 products generate highest revenue?
select p.product_name, sum(f.sales) as highest_revenue
from dw_gold.fact_sales f
left join dw_gold.dim_product p
on p.product_key = f.product_key
group by p.product_name
order by sum(f.sales) desc limit 5;

# which 5 products are performing low in terms of sales?
select p.product_name, sum(f.sales) as low_sales
from dw_gold.fact_sales f
left join dw_gold.dim_product p
on p.product_key = f.product_key
group by p.product_name
order by sum(f.sales) limit 5;

# The above are basic ranking queries,
# use WINDOW FUNCTIONS for more flexible & complex queries with extra details






















