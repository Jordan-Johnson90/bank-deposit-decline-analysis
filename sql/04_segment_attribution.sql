-- =============================================================================
-- 04_segment_attribution.sql   |  Q: WHO is driving the decline, in dollars and in
--                                 accounts?
-- Techniques: conditional aggregation (pivot with CASE / FILTER), a window SUM
-- over the whole result for "share of total change".
-- =============================================================================
WITH bounds AS (
    SELECT MAX(month_start) AS latest,
           CAST(MAX(month_start) - INTERVAL 12 MONTH AS DATE) AS year_ago
    FROM fact_account_month
),
snap AS (
    SELECT f.wealth_segment,
           f.product_type,
           SUM(CASE WHEN f.month_start = b.year_ago THEN f.end_balance END) AS deposits_year_ago,
           SUM(CASE WHEN f.month_start = b.latest   THEN f.end_balance END) AS deposits_latest,
           COUNT(*) FILTER (WHERE f.month_start = b.year_ago AND f.status = 'open') AS accounts_year_ago,
           COUNT(*) FILTER (WHERE f.month_start = b.latest   AND f.status = 'open') AS accounts_latest
    FROM fact_account_month f CROSS JOIN bounds b
    GROUP BY f.wealth_segment, f.product_type
)
SELECT wealth_segment,
       product_type,
       deposits_year_ago,
       deposits_latest,
       deposits_latest - deposits_year_ago                                 AS dollar_change,
       deposits_latest / deposits_year_ago - 1                             AS dollar_change_pct,
       accounts_year_ago,
       accounts_latest,
       accounts_latest::DOUBLE / accounts_year_ago - 1                     AS account_change_pct,
       (deposits_latest - deposits_year_ago)
         / SUM(deposits_latest - deposits_year_ago) OVER ()                AS share_of_net_dollar_change
FROM snap
ORDER BY dollar_change;
