-- =============================================================================
-- 07_rate_gap_correlation.sql   |  Q: How strong is the rate-gap relationship by
--                                  segment? (Savings accounts only)
-- Techniques: CORR / REGR_SLOPE aggregates, LAG to correlate month-to-month
-- CHANGES. Two series that both trend over time correlate even if unrelated
-- ("spurious correlation"); changes remove the shared trend.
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
changes AS (
    SELECT *,
           outflow_rate - LAG(outflow_rate) OVER w AS d_outflow,
           rate_gap     - LAG(rate_gap)     OVER w AS d_gap
    FROM monthly
    WHERE outflow_rate IS NOT NULL
    WINDOW w AS (PARTITION BY wealth_segment ORDER BY month_start)
)
SELECT wealth_segment,
       COUNT(*)                                      AS months_observed,
       CORR(outflow_rate, rate_gap)                  AS corr_levels,
       CORR(d_outflow, d_gap)                        AS corr_monthly_changes,
       REGR_SLOPE(outflow_rate, rate_gap)            AS outflow_pts_per_1pt_gap
FROM changes
GROUP BY wealth_segment
ORDER BY CASE wealth_segment WHEN 'Mass Market' THEN 1 WHEN 'Mass Affluent' THEN 2
                             WHEN 'Affluent' THEN 3 ELSE 4 END;
