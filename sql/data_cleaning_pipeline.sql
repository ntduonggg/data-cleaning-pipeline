-- Project: E-commerce Data Cleaning & KPI Analysis
-- Author: Nguyen Thai Duong
-- Description: Cleans a legacy e-commerce dataset and computes 10 business KPIs.
-- Environment: MSSQL


-- =========================================
-- PHASE 1: Profiling and measuring the mess
-- =========================================
SELECT *
FROM C01_l01_ecommerce_retail_data_table
LIMIT 20;

-- Count NULL
SELECT
  COUNT(*) AS total_rows,
  SUM(CASE WHEN date IS NULL THEN 1 ELSE 0 END) AS null_date,
  SUM(CASE WHEN customer_segment IS NULL THEN 1 ELSE 0 END) AS null_customer_segment,
  SUM(CASE WHEN order_amount_old IS NULL THEN 1 ELSE 0 END) AS null_order_amount_old,
  SUM(CASE WHEN cost IS NULL THEN 1 ELSE 0 END) AS null_cost,
  SUM(CASE WHEN is_return IS NULL THEN 1 ELSE 0 END) AS null_is_return,
  SUM(CASE WHEN payment_method IS NULL THEN 1 ELSE 0 END) AS null_payment_method,
  SUM(CASE WHEN hour_of_day IS NULL THEN 1 ELSE 0 END) AS null_hour_of_day
FROM C01_l01_ecommerce_retail_data_table;

-- Count customer segment
SELECT customer_segment, COUNT(*) AS count_customer_segment
FROM C01_l01_ecommerce_retail_data_table
GROUP BY customer_segment
ORDER BY count_customer_segment;

-- Count payment method
SELECT payment_method, COUNT(*) AS count_payment_method
FROM C01_l01_ecommerce_retail_data_table
GROUP BY payment_method
ORDER BY count_payment_method;

-- =========================================
-- PHASE 2: Parsing and typing (silver layer)
-- =========================================
CREATE OR REPLACE TEMP VIEW silver_parsed AS
SELECT
  row_id,
  COALESCE(
    try_strptime(replace(date, '.', '-'), '%Y-%m-%d'),
    try_strptime(replace(date, '.', '-'), '%d-%m-%Y')
  ) AS parsed_dt,
  lower(trim(customer_segment)) AS customer_segment_raw,
  try_cast(order_amount_old AS DOUBLE) AS order_amount_old,
  try_cast(cost AS DOUBLE) AS cost,
  try_cast(is_return AS INTEGER) AS is_return,
  payment_method,
  try_cast(hour_of_day AS INTEGER) AS hour_of_day
FROM C01_l01_ecommerce_retail_data_table;

-- Check
SELECT 
  COUNT(*) AS total_rows,
  SUM(CASE WHEN parsed_dt IS NULL THEN 1 ELSE 0 END) as date_parse_failures
FROM silver_parsed;

CREATE OR REPLACE TEMP VIEW silver_normalised AS
SELECT
  row_id,
  parsed_dt,
  strftime(parsed_dt::DATE, '%d-%m-%Y') AS date,
  CASE
    WHEN customer_segment_raw IS NULL THEN NULL
    WHEN regexp_replace(customer_segment_raw, '[^a-z]', '') IN ('standrad') then 'standard'
    WHEN regexp_replace(customer_segment_raw, '[^a-z]', '') IN ('premuim') then 'premium'
    WHEN regexp_replace(customer_segment_raw, '[^a-z]', '') IN ('platnum') then 'platinum'
    ELSE customer_segment_raw
  END AS customer_segment,
  order_amount_old,
  cost,
  CASE WHEN is_return IN (0, 1) THEN is_return ELSE NULL END AS is_return,
  payment_method,
  hour_of_day
FROM silver_parsed;

SELECT * 
FROM silver_normalised
LIMIT 10;

--Check
SELECT customer_segment, COUNT(*) AS count_customer_segment
FROM silver_normalised
GROUP BY customer_segment
ORDER BY count_customer_segment;

-- =========================================
-- PHASE 3: Business rules and filtering
-- =========================================

--Pre-filter issue counts(diagnostic)
SELECT
  SUM(CASE WHEN parsed_dt IS NULL THEN 1 ELSE 0 END) AS bad_date,
  SUM(CASE WHEN order_amount_old IS NULL OR order_amount_old < 5.0 THEN 1 ELSE 0 END) AS bad_amount,
  SUM(CASE WHEN cost IS NULL OR cost < 0 THEN 1 ELSE 0 END) AS bad_cost,
  SUM(CASE WHEN is_return NOT IN (0, 1) THEN 1 ELSE 0 END) AS bad_is_return,
  SUM(CASE WHEN hour_of_day IS NULL OR hour_of_day NOT BETWEEN 0 AND 23 THEN 1 ELSE 0 END) AS bad_day
FROM silver_normalised;

CREATE OR REPLACE TEMP VIEW silver_filtered AS
SELECT *
FROM silver_normalised
WHERE parsed_dt IS NOT NULL
      AND order_amount_old IS NOT NULL AND order_amount_old >= 5.0
      AND cost IS NOT NULL AND cost > 0 
      AND is_return IS NOT NULL
      AND hour_of_day IS NOT NULL;
      
SELECT COUNT(*) AS kept_after_filter
FROM silver_filtered;


-- =========================================
-- PHASE 4: Deduplication and gold layer
-- =========================================

SELECT COUNT(*) AS distinct_rows
FROM (
  SELECT DISTINCT
    row_id, date, order_amount_old, cost, customer_segment, is_return, payment_method, hour_of_day
  FROM silver_filtered
);

CREATE OR REPLACE TEMP VIEW clean_table AS
SELECT DISTINCT
  row_id, date, order_amount_old, cost, customer_segment, is_return, payment_method, hour_of_day
FROM silver_filtered;

SELECT *
FROm clean_table
LIMIT 10;