-- =============================================================================
-- 05_cohort_retention.sql   |  Q: Do newly acquired accounts stick around? Do
--                              sign-up-bonus customers behave differently?
-- Techniques: cohort analysis, DATE_DIFF for "months since open", FIRST_VALUE
-- window to index each curve to month 0. Right-censoring is handled by only
-- keeping cohorts we can observe for the full 12 months.
-- =============================================================================
WITH latest AS (SELECT MAX(month_start) AS m FROM fact_account_month),
opens AS (
    SELECT a.account_id,
           c.signup_bonus_flag,
           c.acquisition_channel,
           DATE_TRUNC('month', a.open_date) AS cohort_month
    FROM clean_accounts a
    JOIN clean_customers c USING (customer_id)
    WHERE c.is_new_in_window = 1
      AND a.product_type IN ('Checking', 'Savings')
),
aged AS (
    SELECT o.signup_bonus_flag,
           o.acquisition_channel,
           o.account_id,
           DATE_DIFF('month', o.cohort_month, f.month_start) AS months_since_open,
           f.end_balance,
           f.status
    FROM opens o
    JOIN fact_account_month f USING (account_id)
    CROSS JOIN latest l
    WHERE o.cohort_month <= CAST(l.m - INTERVAL 12 MONTH AS DATE)   -- fully observable cohorts only
),
curve AS (
    SELECT signup_bonus_flag,
           acquisition_channel,
           months_since_open,
           COUNT(*) FILTER (WHERE status = 'open') AS open_accounts,
           SUM(end_balance)                        AS balance
    FROM aged
    WHERE months_since_open BETWEEN 0 AND 12
    GROUP BY ALL
)
SELECT CASE WHEN signup_bonus_flag = 1 THEN 'Sign-up bonus' ELSE 'No bonus' END AS bonus_group,
       acquisition_channel,
       months_since_open,
       open_accounts,
       balance,
       open_accounts::DOUBLE / FIRST_VALUE(open_accounts) OVER w AS account_retention,
       balance / FIRST_VALUE(balance) OVER w                     AS balance_retention
FROM curve
WINDOW w AS (PARTITION BY signup_bonus_flag, acquisition_channel ORDER BY months_since_open)
ORDER BY bonus_group, acquisition_channel, months_since_open;
