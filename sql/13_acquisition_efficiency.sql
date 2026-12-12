-- =============================================================================
-- 12_acquisition_efficiency.sql   |  Q: Which ad channels buy deposits that STAY?
-- Techniques: multiple CTEs joined on a shared key, cost metrics at the right
-- grain (spend vs. retained dollars), consistent time windows for spend and
-- outcomes (only cohorts old enough to measure 12-month retention).
-- =============================================================================
WITH latest AS (SELECT MAX(month_start) AS m FROM fact_account_month),
cohort AS (
    SELECT c.customer_id, c.acquisition_channel AS channel, c.signup_bonus_flag,
           DATE_TRUNC('month', c.open_date) AS cohort_month
    FROM clean_customers c CROSS JOIN latest l
    WHERE c.is_new_in_window = 1
      AND DATE_TRUNC('month', c.open_date) <= CAST(l.m - INTERVAL 12 MONTH AS DATE)
),
spend AS (
    SELECT s.channel, SUM(s.spend) AS marketing_spend
    FROM clean_marketing_spend s CROSS JOIN latest l
    WHERE s.month_start <= CAST(l.m - INTERVAL 12 MONTH AS DATE)
    GROUP BY s.channel
),
counts AS (
    SELECT channel,
           COUNT(*)                                       AS new_customers,
           COUNT(*) FILTER (WHERE signup_bonus_flag = 1)  AS bonus_customers
    FROM cohort GROUP BY channel
),
initial AS (
    SELECT co.channel,
           SUM(f.end_balance)                                              AS initial_deposits,
           SUM(f.end_balance) FILTER (WHERE co.signup_bonus_flag = 1)      AS initial_deposits_bonus
    FROM cohort co
    JOIN fact_account_month f ON f.customer_id = co.customer_id AND f.is_opening_month
    GROUP BY co.channel
),
retained AS (
    SELECT co.channel,
           SUM(f.end_balance)                                              AS retained_12m,
           SUM(f.end_balance) FILTER (WHERE co.signup_bonus_flag = 1)      AS retained_12m_bonus
    FROM cohort co
    JOIN fact_account_month f
      ON f.customer_id = co.customer_id
     AND f.month_start = CAST(co.cohort_month + INTERVAL 12 MONTH AS DATE)
    GROUP BY co.channel
)
SELECT n.channel,
       n.new_customers,
       n.bonus_customers,
       s.marketing_spend,
       s.marketing_spend / n.new_customers                  AS cost_per_new_customer,
       i.initial_deposits,
       r.retained_12m,
       r.retained_12m / i.initial_deposits                  AS pct_deposits_retained_12m,
       s.marketing_spend / r.retained_12m * 1000            AS spend_per_1000_retained,
       i.initial_deposits_bonus,
       r.retained_12m_bonus,
       r.retained_12m_bonus / NULLIF(i.initial_deposits_bonus, 0) AS pct_retained_12m_bonus_only
FROM counts n
JOIN spend s    USING (channel)
JOIN initial i  USING (channel)
JOIN retained r USING (channel)
ORDER BY spend_per_1000_retained;
