-- ============ REVENUE ============
-- Total Revenue
SELECT SUM(amount) AS total_revenue FROM fact_daily_sales;

-- Average Daily Sales
SELECT SUM(amount) / NULLIF(COUNT(DISTINCT sale_date),0) AS avg_daily_sales
FROM fact_daily_sales;

-- Delivery Sales %
SELECT SUM(CASE WHEN channel_type='Delivery' THEN amount ELSE 0 END)
       / NULLIF(SUM(amount),0) AS delivery_sales_pct
FROM fact_daily_sales;

-- Card Sales % (share of till payments)
SELECT SUM(CASE WHEN channel='card' THEN amount ELSE 0 END)
       / NULLIF(SUM(CASE WHEN channel IN ('cash','card') THEN amount ELSE 0 END),0) AS card_share
FROM fact_daily_sales;

-- ============ TIME INTELLIGENCE ============
-- Revenue by month + Month-over-Month growth (window function)
WITH monthly AS (
    SELECT d.year, d.month_number, d.month, SUM(s.amount) AS revenue
    FROM fact_daily_sales s
    JOIN dim_date d ON s.sale_date = d.date
    GROUP BY d.year, d.month_number, d.month
)
SELECT month, revenue,
       LAG(revenue) OVER (ORDER BY year, month_number) AS revenue_lm,
       (revenue - LAG(revenue) OVER (ORDER BY year, month_number))
         / NULLIF(LAG(revenue) OVER (ORDER BY year, month_number),0) AS mom_growth_pct
FROM monthly
ORDER BY year, month_number;

-- ============ LABOUR ============
-- Scheduled Hours (handles overnight shifts: end < start => +24h)
SELECT SUM(
    CASE WHEN end_time >= start_time
         THEN EXTRACT(EPOCH FROM (end_time - start_time))/3600
         ELSE EXTRACT(EPOCH FROM (end_time - start_time))/3600 + 24
    END) AS scheduled_hours
FROM fact_shifts;

-- Actual Worked Hours
SELECT SUM(total_hours) AS actual_worked_hours FROM fact_attendance;

-- Labour Cost & Labour Cost % (hourly_rate = 11.44 example)
SELECT
    (SELECT SUM(total_hours) FROM fact_attendance) * 11.44 AS labour_cost,
    ((SELECT SUM(total_hours) FROM fact_attendance) * 11.44)
        / NULLIF((SELECT SUM(amount) FROM fact_daily_sales),0) AS labour_cost_pct;

-- ============ PUNCTUALITY (derived) ============
WITH matched AS (
    SELECT a.id, a.clock_in,
           (SELECT MIN(s.start_time) FROM fact_shifts s
            WHERE s.user_id = a.user_id AND s.shift_date = a.attendance_date) AS scheduled_start
    FROM fact_attendance a
),
classified AS (
    SELECT CASE
             WHEN scheduled_start IS NULL THEN 'Unmatched'
             WHEN clock_in::time > scheduled_start + INTERVAL '10 minutes' THEN 'Late'
             ELSE 'On Time'
           END AS punctuality
    FROM matched
)
SELECT
    COUNT(*) FILTER (WHERE punctuality='On Time')::numeric
      / NULLIF(COUNT(*) FILTER (WHERE punctuality IN ('On Time','Late')),0) AS on_time_rate,
    COUNT(*) FILTER (WHERE punctuality='Late')::numeric
      / NULLIF(COUNT(*) FILTER (WHERE punctuality IN ('On Time','Late')),0) AS late_rate
FROM classified;

-- ============ PROCUREMENT ============
SELECT SUM(total_amount) AS total_procurement_cost FROM fact_receipts;

SELECT SUM(total_amount) / NULLIF((SELECT SUM(amount) FROM fact_daily_sales),0) AS procurement_pct
FROM fact_receipts;

SELECT SUM(quantity * buy_price) AS inventory_valuation FROM fact_inventory;

-- Top 10 suppliers by spend
SELECT s.supplier_name, SUM(r.total_amount) AS spend
FROM fact_receipts r
JOIN dim_suppliers s ON r.supplier_id = s.supplier_id
GROUP BY s.supplier_name
ORDER BY spend DESC
LIMIT 10;

-- Inventory value by category
SELECT category, SUM(quantity * buy_price) AS stock_value
FROM fact_inventory
GROUP BY category
ORDER BY stock_value DESC;