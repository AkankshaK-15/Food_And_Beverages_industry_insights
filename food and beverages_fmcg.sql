SELECT * FROM dim_customer

SELECT * FROM dim_product

SELECT * FROM fact_gross_price

SELECT * FROM fact_manufacturing_cost

SELECT * FROM fact_pre_invoice_deductions

SELECT * FROM fact_sales_monthly
---------------------------------------------------------------------------------------------------------------------
-- Provide the list of markets in which customer "Atliq Exclusive" operates its business in the APAC region.

SELECT DISTINCT market,customer,region 
FROM dim_customer 
WHERE customer = "Atliq Exclusive" AND region = "APAC"

----------------------------------------------------------------------------------------------------------------------
-- What is the percentage of unique product increase in 2021 vs. 2020? The final output contains these fields, unique_products_2020 unique_products_2021 percentage_chg
WITH unique_products as
(
SELECT 
COUNT(DISTINCT CASE WHEN fiscal_year = '2020' THEN product_code END) AS Unique_products_2020,
COUNT(DISTINCT CASE WHEN fiscal_year = '2021' THEN product_code END) AS Unique_products_2021
FROM fact_sales_monthly
)
SELECT Unique_products_2020,
	   Unique_products_2021,
       Round((Unique_products_2021-Unique_products_2020)*100/Unique_products_2020,2) AS percentage_change
FROM unique_products

--------------------------------------------------------------------------------------------------------------------------------------
-- Provide a report with all the unique product counts for each segment and sort them in descending order of product counts. 
-- The final output contains 2 fields, segment , product_count

SELECT segment, COUNT(product_code) AS product_count
FROM dim_product
GROUP BY segment
ORDER BY product_count DESC

----------------------------------------------------------------------------------------------------------------------------------------
-- Follow-up: Which segment had the most increase in unique products in 2021 vs 2020? 
-- The final output contains these fields, segment product_count_2020 product_count_2021 difference

WITH unique_products as
(
SELECT 
pr.segment,
COUNT(DISTINCT CASE WHEN fsm.fiscal_year = '2020' THEN fsm.product_code END) AS Unique_products_2020,
COUNT(DISTINCT CASE WHEN fsm.fiscal_year = '2021' THEN fsm.product_code END) AS Unique_products_2021
FROM fact_sales_monthly fsm
join dim_product pr
on pr.product_code = fsm.product_code
GROUP BY segment
)
SELECT segment,
       Unique_products_2020,
	   Unique_products_2021,
       Round((Unique_products_2021-Unique_products_2020)*100/Unique_products_2020,2) AS percentage_change
FROM unique_products
ORDER BY percentage_change desc



----------------------------------------------------------------------------------------------------------------------------------------------------------
-- Get the products that have the highest and lowest manufacturing costs. 
-- The final output should contain these fields, product_code product manufacturing_cost
WITH min_max as
(
(SELECT DISTINCT product_code,manufacturing_cost
FROM fact_manufacturing_cost
ORDER BY manufacturing_cost desc
LIMIT 1)
UNION ALL
(SELECT DISTINCT product_code,manufacturing_cost
FROM fact_manufacturing_cost
ORDER BY manufacturing_cost ASC
LIMIT 1)
)
SELECT MM.product_code,
       p.product,
       mm.manufacturing_cost
FROM dim_product p
JOIN min_max MM
USING (product_code)


---------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- Generate a report which contains the top 5 customers who received an average high pre_invoice_discount_pct for the fiscal year 2021 and in the Indian market. 
-- The final output contains these fields, customer_code, customer, average_discount_percentage
 
 SELECT 
 cust.customer_code,
 cust.customer,
 ROUND(AVG(pre_ded.pre_invoice_discount_pct)*100,2) AS avg_dict_pct
 FROM dim_customer cust
 join fact_pre_invoice_deductions pre_ded
 ON cust.customer_code = pre_ded.customer_code
 WHERE pre_ded.fiscal_year = '2021' AND cust.market = 'India'
 GROUP BY customer_code,customer
 ORDER BY avg_dict_pct DESC
 LIMIT 5
 
 ---------------------------------------------------------------------------------------------------------------------------------------------------------------
 
-- Get the complete report of the Gross sales amount for the customer “Atliq Exclusive” for each month . 
-- This analysis helps to get an idea of low and high-performing months and take strategic decisions.
-- The final report contains these columns: Month, Year, Gross sales Amount

SELECT MONTHNAME(fsm.date) AS mnth_name, 
       YEAR(fsm.date) AS yr,
       ROUND(SUM(fgp.gross_price * fsm.sold_quantity),2)AS gross_sales_amount
FROM fact_sales_monthly fsm
JOIN fact_gross_price fgp
ON fsm.product_code = fgp.product_code
JOIN dim_customer cust
ON cust.customer_code = fsm.customer_code
WHERE customer = 'Atliq Exclusive'
GROUP BY mnth_name, yr
ORDER BY gross_sales_amount desc
-------------------------------------OR--------------------------------
WITH gross_sales AS
(
SELECT MONTHNAME(fsm.date) as month_name,
       YEAR(fsm.date) as calender_year,
       fsm.fiscal_year,
       (fsm.sold_quantity * fgp.gross_price) as sales_amount
FROM fact_sales_monthly fsm
JOIN fact_gross_price fgp
ON fsm.product_code = fgp.product_code
JOIN dim_customer cust
ON cust.customer_code = fsm.customer_code
WHERE customer = 'Atliq Exclusive'
)
SELECT month_name,
       calender_year,
       fiscal_year,
	   ROUND(SUM(sales_amount),2) AS gross_sales_amnt
FROM gross_sales 
GROUP BY month_name,calender_year,fiscal_year

---------------------------------------------------------------------------------------------------------------------------

-- In which quarter of 2020, got the maximum total_sold_quantity? 
-- The final output contains these fields sorted by the total_sold_quantity, Quarter total_sold_quantity
-- consider atliq's fiscal_year start from september

SELECT CASE WHEN MONTH(fsm.date) IN (12,1,2) THEN 'Q1'
            WHEN MONTH(fsm.date) IN (3,4,5) THEN 'Q2'
            WHEN MONTH(fsm.date) IN (6,7,8) THEN 'Q3'
		    ELSE 'Q4'
        END AS qrtr,
        SUM(sold_quantity) AS total_sold_quantity
FROM fact_sales_monthly fsm
WHERE fiscal_year = '2020'
GROUP BY qrtr
ORDER BY  total_sold_quantity desc
-----------------------------------------------------------------------------------------------------------------------

-- Which channel helped to bring more gross sales in the fiscal year 2021 and the percentage of contribution? 
-- The final output contains these fields, channel gross_sales_mln percentage
WITH chnl_wise_sales AS
(
SELECT cust.channel as chnl,
	   SUM(fsm.sold_quantity) as sales_by_channel
FROM dim_customer cust
join fact_sales_monthly fsm
ON cust.customer_code = fsm.customer_code
WHERE fiscal_year = '2021'
GROUP BY cust.channel
)
SELECT chnl,
	   sales_by_channel,
       ROUND(sales_by_channel*100/(SELECT SUM(sales_by_channel) FROM chnl_wise_sales),2) AS pct_contribution
FROM chnl_wise_sales
ORDER BY pct_contribution DESC

-------------------------------------------------------------------------------------------------------------------------------

-- Get the Top 3 products in each division that have a high total_sold_quantity in the fiscal_year 2021?
-- The final output contains these fields, division product_code,product ,total_sold_quantity ,rank_order
WITH divisional_sales AS
(
SELECT pr.division,
	   pr.product_code,
       pr.product,
       SUM(fsm.sold_quantity) AS sales,
	   RANK() OVER(PARTITION BY division ORDER BY SUM(fsm.sold_quantity) DESC) AS RNK
FROM dim_product pr
JOIN fact_sales_monthly fsm
ON pr.product_code = fsm.product_code
WHERE fsm.fiscal_year = '2021'
GROUP BY division,product_code,product
)
SELECT  division,
	    product_code,
        product,
        sales,
        RNK 
FROM divisional_sales
WHERE RNK <= 3
---------------------------OR-----------------------------------

WITH divisional_sales AS
(
SELECT pr.division,
	   pr.product_code,
       pr.product,
       SUM(fsm.sold_quantity) AS sales
FROM dim_product pr
JOIN fact_sales_monthly fsm
ON pr.product_code = fsm.product_code
WHERE fsm.fiscal_year = '2021'
GROUP BY division,product_code,product
),
ranked_divisional_sales AS
(
SELECT *,
       DENSE_RANK() OVER(PARTITION BY division ORDER BY sales DESC) AS rnk
FROM divisional_sales 
)
SELECT *,
       rnk
FROM ranked_divisional_sales
WHERE rnk <= 3