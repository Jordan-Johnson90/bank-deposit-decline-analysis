-- =============================================================================
-- 01_fact_account_month.sql
-- The workhorse table: one row per account per month, with the previous month's
-- balance, a classification of what happened, and customer attributes attached.
-- Every analysis query reads from this table.
-- =============================================================================
CREATE OR REPLACE TABLE fact_account_month AS
WITH base AS (
    SELECT b.account_id,
           a.customer_id,
           a.product_type,
           b.month_start,
           b.end_balance,
           b.status,
           b.was_imputed,
           -- LAG looks at the previous row for the same account
           LAG(b.end_balance) OVER (PARTITION BY b.account_id ORDER BY b.month_start) AS prev_balance,
           (b.month_start = DATE_TRUNC('month', a.open_date)) AS is_opening_month,
           c.wealth_segment, c.age_band, c.state, c.acquisition_channel, c.signup_bonus_flag
    FROM clean_monthly_balances b
    JOIN clean_accounts  a USING (account_id)
    JOIN clean_customers c USING (customer_id)
)
SELECT *,
       -- What kind of movement is this account-month?
       CASE WHEN is_opening_month        THEN 'New accounts'
            WHEN prev_balance IS NULL    THEN 'Baseline'   -- first month of data for an existing account
            WHEN status = 'closed'       THEN 'Closures'
            WHEN end_balance >= prev_balance THEN 'Growth'
            ELSE 'Shrinkage' END AS movement_type,
       CASE WHEN is_opening_month     THEN end_balance
            WHEN prev_balance IS NULL THEN NULL
            ELSE end_balance - prev_balance END AS balance_change
FROM base;
