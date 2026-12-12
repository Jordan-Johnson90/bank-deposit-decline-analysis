-- =============================================================================
-- 03_deposit_bridge.sql   |  Q: Is the decline coming from closures, shrinking
--                            balances, or slower new-account inflow?
-- Technique: classify every account-month into a movement type (done in the fact
-- table), then aggregate. The categories add up exactly to the month's change.
-- =============================================================================
SELECT month_start,
       wealth_segment,
       product_type,
       movement_type,
       SUM(balance_change) AS amount,
       COUNT(*)            AS n_accounts
FROM fact_account_month
WHERE movement_type <> 'Baseline'
GROUP BY ALL
ORDER BY month_start, wealth_segment, product_type, movement_type;
