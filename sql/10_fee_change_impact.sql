-- =============================================================================
-- 09_fee_change_impact.sql   |  Q: Did the Feb-2025 checking fee change cause the
--                               decline? (A red herring worth ruling out.)
-- Technique: compare COUNT-based and DOLLAR-based views of the same event, using
-- RATES (closures / accounts at risk) rather than raw counts.
-- Business event date (from the product team): fee change effective 2025-02-01.
-- =============================================================================
SELECT month_start,
       CASE WHEN prev_balance < 1500 THEN 'Low balance (< $1.5K)' ELSE '$1.5K and above' END AS balance_tier,
       COUNT(*)                                                   AS accounts_at_risk,
       COUNT(*) FILTER (WHERE movement_type = 'Closures')         AS closed_accounts,
       COALESCE(SUM(prev_balance) FILTER (WHERE movement_type = 'Closures'), 0) AS dollars_withdrawn,
       COUNT(*) FILTER (WHERE movement_type = 'Closures')::DOUBLE / COUNT(*) AS closure_rate,
       (month_start >= DATE '2025-02-01')                         AS after_fee_change
FROM fact_account_month
WHERE product_type = 'Checking'
  AND movement_type IN ('Growth', 'Shrinkage', 'Closures')
GROUP BY ALL
ORDER BY month_start, balance_tier;
