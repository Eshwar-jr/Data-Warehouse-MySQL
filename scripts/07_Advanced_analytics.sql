/*
====================================================
            CHANGE OVER TIME ANALYSIS
====================================================
-- Analyze how a measure evolves over time
-- Helps to track trends & identify seasonality in Data
-- FORMULA: Aggregate (Measure) / (Date Dimension)
*/

# Sales Performance over time:
		select
                year(order_date) as order_year,
                month(order_date) as order_month,
				sum(sales) as total_sales,
				count(distinct customer_key) as total_customers,
				sum(quantity) as total_quantity
		from dw_gold.fact_sales
		where order_date is not null
		group by year(order_date), month(order_date)
		order by sum(sales) desc;

/*
====================================================
            CUMULATIVE ANALYSIS
====================================================
-- Aggregate the data progressively overtime
-- Helps to understand whether our business is growing or declining
-- FORMULA: Aggregate (Cumulative Measure) / (Date Dimension)
*/

# Calculate total sales per month & the running total sales over time:

select
  order_date,
  total_sales,
  sum(total_sales) over (order by order_date) as running_total_sales , -- Window function
  avg(avg_price) over (order by order_date) as moving_avg_price
from
(select
   DATE_FORMAT(order_date, '%Y-%01-01') AS order_date,
   sum(sales) as total_sales,
   avg(price) as avg_price
   from dw_gold.fact_sales
   where order_date is not null
   group by DATE_FORMAT(order_date, '%Y-%01-01')
	) f;             -- adding each year's "total_sales" value with the 
					 -- previous values in that year as "total_running_value" 


/*
====================================================
            PERFORMANCE ANALYSIS
====================================================
-- Comparing the current value to a target value
-- Helps to measure success & compare performance
-- FORMULA: Current(Measure) / Target(Measure)

Analyze the yearly performance of products by comparing their sales to both 
the avg sales performance & the previous year's sales:
*/

with yearly_product_sales as ( -- Window function
select
year(f.order_date) as order_year,
p.product_name,
sum(f.sales) as current_sales
from dw_gold.fact_sales f
left join dw_gold.dim_product p
on f.product_key = p.product_key
where f.order_date is not null
group by order_year, p.product_name
)
select 
order_year,
product_name,
current_sales,
cast(avg(current_sales) over (partition by product_name) as signed integer) as avg_sales,
cast(current_sales - avg(current_sales) over (partition by product_name) as signed integer) as diff_in_avg,
case when current_sales - avg(current_sales) over (partition by product_name) > 0 then 'Above avg'
     when current_sales - avg(current_sales) over (partition by product_name) < 0 then 'Below avg'
     else 'Average'
end as change_in_avg,
-- For previous year sales ( year-over-year Analysis):
cast(lag(current_sales)  over (partition by product_name order by order_year) as signed integer) as previousyear_sales,
cast(current_sales - lag(current_sales)  over (partition by product_name order by order_year) as signed integer) as diff_from_prvsyear,
case
  when current_sales - lag(current_sales)  over (partition by product_name order by order_year) > 0 then 'Increase in sales'
  when current_sales - lag(current_sales)  over (partition by product_name order by order_year) < 0 then 'Decrease in sales'
  else 'No change'
end as change_from_prevsyear
from yearly_product_sales
order by product_name, order_year;


/*
====================================================
            PART-TO-WHOLE ANALYSIS
====================================================
-- Analyze how an individual part is performing compared to the overall
-- Helps to understand which category has the greatest impact on the business
-- FORMULA: (Measure / Total(Measure))*100 by (Dimension)
*/

# Which categories contribute the most to overall sales:

with category_sales as (
select
category,
sum(sales) as total_sales
from dw_gold.fact_sales f
left join dw_gold.dim_product p 
on p.product_key = f.product_key
group by category
)
select
category,
total_sales,
sum(total_sales) over() as overall_sales,
concat(round((cast(total_sales as float) / sum(total_sales) over())*100, 2), '%') as percentage_of_total
from category_sales
order by total_sales desc;

/*
====================================================
               DATA SEGMENTATION
====================================================
-- Group the data based on a specific range
-- Helps to understand the correlation b/w two measures
-- FORMULA: Measures / Measures

1. Segment products into cost ranges & count the products fall into each segment:
*/

with product_segments as (
select
product_key,
product_name,
product_cost,
case when product_cost < 200 then 'Below 200'
     when product_cost between 200 and 1000 then '200  - 1000'
     when product_cost between 1000 and 1500 then '1000  - 1500'
     else 'Above 1500'
end as cost_range
from dw_gold.dim_product
)
select
cost_range,
count(product_key) as total_products
from product_segments 
group by cost_range
order by total_products desc;

# 2. Group customers into 3 segments based on there spending behaviour:
	-- VIP:     atleast 12 months of history & spending more than ₹5000
	-- REGULAR: atleast 12 months of history & spending ₹5000 or less
	-- NEW:     lifespan less than 12 months.
-- & find the total no. of customers in each group

with customer_spending as(
select
c.customer_key,
sum(f.sales) as total_spending,
-- For lifespan, A customer's first & last order is required
min(order_date) as first_order,
max(order_date) as last_order,
timestampdiff(month, min(order_date), max(order_date)) as lifespan
from dw_gold.fact_sales f
left join dw_gold.dim_customer c
on f.customer_key = c.customer_key
group by c.customer_key
)
SELECT 
    customer_type,
    COUNT(customer_key) AS total_customers
FROM (
    SELECT
        customer_key,
        total_spending,
        CONCAT(lifespan, ' months'),
        CASE 
            WHEN lifespan >= 12 AND total_spending > 5000 THEN 'VIP Customer'
            WHEN lifespan >= 12 AND total_spending <= 5000 THEN 'REGULAR Customer'
            ELSE 'NEW Customer'
        END AS customer_type
    FROM customer_spending
) t
GROUP BY customer_type
ORDER BY total_customers desc;

-- ----------------------------------------------------------------------------------------------------------------------------------
/*
====================================================
               CUSTOMER REPORT
====================================================

Purpose:
    This report consolidates key customer metrics and behaviors
	
Highlights:     
	1. Gathers essential fields such as names, ages, and transaction details.
	2. Segments customers into categories (VIP, Regular, New) and age groups.
	3. Aggregates customer-level metrics:
				-total orders
				-total sales
				-total quantity purchased
				-total products
				-lifespan (in months)
	4. Calculates valuable KPIs:
				-recency (months since last order)
				-average order value
				-average monthly spend
*/

DROP VIEW IF EXISTS dw_gold.customer_report;
CREATE VIEW dw_gold.customer_report AS
with base_query as( 
    -- retrieving core columns from the tables: 
    select 
        f.order_number, 
        f.product_key, 
        f.order_date, 
        f.sales, 
        f.quantity, 
        c.customer_key, 
        c.customer_number, 
        concat(c.first_name, ' ' , c.last_name) as customer_name, 
        timestampdiff(year, c.birth_date, now()) as age 
    from dw_gold.fact_sales f 
    left join dw_gold.dim_customer c on c.customer_key = f.customer_key 
    where order_date is not null 
), 
customer_aggregation as ( 
    -- Summarizing key metrics at the customer level: 
    select 
        customer_key, 
        customer_number, 
        customer_name, 
        age, 
        count(distinct order_number) as total_orders, 
        sum(sales) as total_sales, 
        sum(quantity) as total_quantity, 
        count(distinct product_key) as total_products, 
        max(order_date) as last_order_date, 
        timestampdiff(month, min(order_date), max(order_date)) as lifespan 
    from base_query 
    group by customer_key, customer_number, customer_name, age 
) 
-- Final Select pulling directly from the customer aggregation tier
select 
    customer_key, 
    customer_number, 
    customer_name, 
    age, 
    CASE 
        WHEN age < 30 THEN 'Under 30' 
        WHEN age between 31 and 50 then 'Middle age' 
        ELSE 'Above 50' 
    END AS age_group, 
    CASE 
        WHEN lifespan >= 12 AND total_sales > 5000 THEN 'VIP Customer' 
        WHEN lifespan >= 12 AND total_sales <= 5000 THEN 'REGULAR Customer'
        ELSE 'NEW Customer' 
    END AS customer_segment,
    last_order_date,
    concat(timestampdiff(month, last_order_date, now()), ' months') as recency,
    
-- Average order value:
case when total_orders = 0 then 0
     else cast(total_sales / total_orders as signed integer)
end as avg_order_value, 

-- Average monthly spend:
case when lifespan = 0 then total_sales
     else cast(total_sales / lifespan as signed integer)
end as avg_monthly_spend,
     total_orders, 
     total_sales, 
     total_quantity, 
     total_products 
from customer_aggregation;

-- NOW PUT THIS FINAL RESULT INSIDE A VIEW--
select * from dw_gold.customer_report;

-- ----------------------------------------------------------------------------------------------------------------------------------
/*
====================================================
               PRODUCT REPORT
====================================================

Purpose:
    This report consolidates key product metrics and behaviors
	
Highlights:     
	1. Gathers essential fields such as product name, category, subcategory and cost details.
	2. Segments products by revenue to identify High-Performers, Mid-Range or Low Performers
	3. Aggregates product-level metrics:
				-total orders
				-total sales
				-total quantity sold
				-total customers (Unique)
				-lifespan (in months)
	4. Calculates valuable KPIs:
				-recency (months since last sale)
				-average order revenue (AOR)
				-average monthly revenue
*/

DROP VIEW IF EXISTS dw_gold.product_report;
CREATE VIEW dw_gold.product_report AS
with base_query as( 
    -- retrieving core columns from the tables: 
    select 
        f.order_number, 
        f.product_key, 
        f.order_date, 
        f.customer_key,
        f.sales, 
        f.quantity, 
        p.product_name,
        p.category,
        p.sub_category,
        p.product_cost
    from dw_gold.fact_sales f 
    left join dw_gold.dim_product p on
    f.product_key = p.product_key 
    where order_date is not null 
), 
product_aggregations as ( 
    -- Summarizing key metrics at the product level: 
    select 
        product_key, 
        product_name, 
        product_cost,
        category,
        sub_category,
        count(distinct order_number) as total_orders, 
        sum(sales) as total_sales, 
        sum(quantity) as total_quantity, 
        count(distinct customer_key) as total_customers, 
        max(order_date) as last_sale_date, 
        timestampdiff(month, min(order_date), max(order_date)) as lifespan ,
        round(avg(cast(sales as float) / nullif(quantity, 0)),1) as avg_selling_price
    from base_query 
    group by
            product_key, 
			product_name, 
			product_cost,
			category,
			sub_category
) 
-- Final Select pulling directly from the product aggregation tier
select 
        product_key, 
        product_name, 
        product_cost,
        category,
        sub_category,
        last_sale_date,
    CASE 
        WHEN total_sales > 50000 THEN 'High-Performer' 
        WHEN total_sales >= 1500 then 'Mid-Range' 
        ELSE 'Low-Performer' 
    END AS product_segment, 
    concat(timestampdiff(month, last_sale_date, now()), ' months') as recency_in_months,
      lifespan,
     avg_selling_price,
     total_orders, 
     total_sales, 
     total_quantity, 
     total_customers,
     
-- Average order Revenue (AOR):
case when total_orders = 0 then 0
     else cast(total_sales / total_orders as signed integer)
end as avg_order_revenue, 

-- Average monthly spend:
case when lifespan = 0 then total_sales
     else cast(total_sales / lifespan as signed integer)
end as avg_monthly_revenue
from product_aggregations;


-- NOW PUT THIS FINAL RESULT INSIDE A VIEW--
select * from dw_gold.product_report;
