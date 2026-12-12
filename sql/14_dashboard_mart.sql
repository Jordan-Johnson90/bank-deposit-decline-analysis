-- =============================================================================
-- 13_dashboard_mart.sql   |  A flexible, pre-aggregated table for Tableau.
-- Grain: month x segment x age x state x product x channel x bonus flag.
-- Pre-aggregating keeps the file small (Tableau Public friendly) and the
-- dashboard fast, while still letting viewers slice any way they like.
-- =============================================================================
SELECT month_start,
       wealth_segment,
       age_band,
       state,
       product_type,
       acquisition_channel,
       CASE WHEN signup_bonus_flag = 1 THEN 'Sign-up bonus' ELSE 'No bonus' END AS bonus_group,
       SUM(end_balance)                                                          AS deposits,
       COUNT(*) FILTER (WHERE status = 'open')                                   AS open_accounts,
       COUNT(*) FILTER (WHERE movement_type = 'Closures')                        AS closed_accounts,
       COALESCE(SUM(prev_balance) FILTER (WHERE movement_type = 'Closures'), 0)  AS closed_dollars,
       COALESCE(SUM(-balance_change) FILTER (WHERE movement_type = 'Shrinkage'), 0) AS shrinkage_dollars,
       COALESCE(SUM(balance_change) FILTER (WHERE movement_type = 'Growth'), 0)  AS growth_dollars,
       COALESCE(SUM(balance_change) FILTER (WHERE movement_type = 'New accounts'), 0) AS new_account_dollars
FROM fact_account_month
GROUP BY ALL
ORDER BY month_start;
