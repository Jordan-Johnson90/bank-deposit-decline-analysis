-- =============================================================================
-- 10_branch_closure_monthly.sql   |  Q: Did the VA/GA branch closures hurt deposits?
-- Technique: pick a COMPARABLE control group (same kind of customer, other
-- states), then track both groups' monthly outflow rate. Powers a "parallel
-- trends" chart.
-- =============================================================================
SELECT month_start,
       CASE WHEN state IN ('VA', 'GA') THEN 'Closure states (VA, GA)' ELSE 'Other states' END AS state_group,
       SUM(CASE WHEN movement_type IN ('Shrinkage', 'Closures') THEN -balance_change ELSE 0 END)
         / SUM(prev_balance) FILTER (WHERE movement_type IN ('Growth', 'Shrinkage', 'Closures')) AS outflow_rate,
       COUNT(DISTINCT customer_id) AS customers
FROM fact_account_month
WHERE product_type IN ('Checking', 'Savings')
  AND (acquisition_channel = 'Branch' OR age_band IN ('55-64', '65+'))   -- branch-oriented / older customers
GROUP BY ALL
HAVING SUM(prev_balance) FILTER (WHERE movement_type IN ('Growth', 'Shrinkage', 'Closures')) > 0
ORDER BY month_start, state_group;
