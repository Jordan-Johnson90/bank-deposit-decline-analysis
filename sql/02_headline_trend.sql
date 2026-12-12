-- =============================================================================
-- 02_headline_trend.sql   |  Q: How big is the decline, and when did it start?
-- Techniques: GROUP BY, LAG (month-over-month and year-over-year), rolling
-- window average, running maximum (peak-to-current drawdown).
-- =============================================================================
WITH monthly AS (
    SELECT month_start,
           SUM(end_balance)                         AS total_deposits,
           COUNT(*) FILTER (WHERE status = 'open')  AS open_accounts
    FROM fact_account_month
    GROUP BY month_start
),
with_windows AS (
    SELECT *,
           LAG(total_deposits)     OVER w AS prior_month,
           LAG(total_deposits, 12) OVER w AS prior_year,
           AVG(total_deposits)     OVER (ORDER BY month_start ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS rolling_3m_avg,
           MAX(total_deposits)     OVER (ORDER BY month_start ROWS UNBOUNDED PRECEDING) AS running_peak
    FROM monthly
    WINDOW w AS (ORDER BY month_start)
)
SELECT month_start,
       total_deposits,
       open_accounts,
       total_deposits - prior_month             AS mom_change,
       total_deposits / prior_month - 1         AS mom_pct,
       total_deposits / prior_year - 1          AS yoy_pct,
       rolling_3m_avg,
       running_peak,
       total_deposits / running_peak - 1        AS pct_from_peak
FROM with_windows
ORDER BY month_start;
