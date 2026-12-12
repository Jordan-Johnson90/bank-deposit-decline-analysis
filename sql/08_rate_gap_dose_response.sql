-- =============================================================================
-- 08_rate_gap_dose_response.sql   |  Q: Does MORE rate gap mean MORE outflow?
-- Technique: dose-response. Bucket months by how big the rate gap was, then
-- compare average outflow rates across buckets within each segment. Easier to
-- explain to executives than a correlation coefficient, and it sidesteps the
-- time-trend problem because every segment is compared against ITSELF.
-- =============================================================================
WITH monthly AS (
    SELECT f.month_start,
           f.wealth_segment,
           SUM(CASE WHEN f.movement_type IN ('Shrinkage', 'Closures') THEN -f.balance_change ELSE 0 END)
             / SUM(f.prev_balance) FILTER (WHERE f.movement_type IN ('Growth', 'Shrinkage', 'Closures')) AS outflow_rate,
           MAX(r.competitor_hysa_rate - r.bank_savings_rate) AS rate_gap
    FROM fact_account_month f
    JOIN clean_market_rates r USING (month_start)
    WHERE f.product_type = 'Savings'
    GROUP BY f.month_start, f.wealth_segment
),
bucketed AS (
    SELECT *,
           CASE WHEN rate_gap < 1.5 THEN '1) Gap under 1.5 pts'
                WHEN rate_gap < 3.0 THEN '2) Gap 1.5 - 3.0 pts'
                ELSE                     '3) Gap over 3.0 pts' END AS gap_bucket
    FROM monthly
    WHERE outflow_rate IS NOT NULL
)
SELECT wealth_segment,
       gap_bucket,
       COUNT(*)           AS months,
       AVG(outflow_rate)  AS avg_monthly_outflow_rate
FROM bucketed
GROUP BY wealth_segment, gap_bucket
ORDER BY CASE wealth_segment WHEN 'Mass Market' THEN 1 WHEN 'Mass Affluent' THEN 2
                             WHEN 'Affluent' THEN 3 ELSE 4 END, gap_bucket;
