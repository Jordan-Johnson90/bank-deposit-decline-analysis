-- =============================================================================
-- 06_rate_gap_monthly.sql   |  Q: Does money leave faster when competitors pay
--                              more than we do?
-- Technique: build a comparable "outflow rate" (outflow $ / beginning balance),
-- then join external market rates by month. Rates, not dollars, make wealth
-- segments comparable.
-- =============================================================================
WITH monthly AS (
    SELECT month_start,
           wealth_segment,
           product_type,
           SUM(CASE WHEN movement_type IN ('Shrinkage', 'Closures') THEN -balance_change ELSE 0 END) AS outflow_dollars,
           SUM(prev_balance) FILTER (WHERE movement_type IN ('Growth', 'Shrinkage', 'Closures'))     AS beginning_balance
    FROM fact_account_month
    WHERE product_type IN ('Checking', 'Savings')
    GROUP BY ALL
)
SELECT m.month_start,
       m.wealth_segment,
       m.product_type,
       m.outflow_dollars,
       m.beginning_balance,
       m.outflow_dollars / m.beginning_balance           AS outflow_rate,
       r.competitor_hysa_rate,
       r.bank_savings_rate,
       r.competitor_hysa_rate - r.bank_savings_rate      AS rate_gap
FROM monthly m
JOIN clean_market_rates r USING (month_start)
WHERE m.beginning_balance > 0
ORDER BY m.wealth_segment, m.product_type, m.month_start;
