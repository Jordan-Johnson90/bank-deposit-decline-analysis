-- =============================================================================
-- 08_direct_deposit_event_study.sql   |  Q: Is losing direct deposit an early
--                                        warning sign of leaving?
-- Techniques: event-study design (re-center every customer on their own event
-- month), a placebo/control group, a date spine so closed accounts count as $0
-- (avoids SURVIVORSHIP BIAS), and indexing to the pre-event balance.
-- =============================================================================
WITH bounds AS (
    SELECT MIN(month_start) AS first_m, MAX(month_start) AS last_m FROM clean_direct_deposit
),
dd AS (
    SELECT customer_id, month_start, has_direct_deposit,
           LAG(has_direct_deposit) OVER (PARTITION BY customer_id ORDER BY month_start) AS prev_dd
    FROM clean_direct_deposit
),
losers AS (   -- first month a customer's direct deposit stopped
    SELECT customer_id, MIN(month_start) AS event_month
    FROM dd
    WHERE prev_dd = 1 AND has_direct_deposit = 0
    GROUP BY customer_id
),
keepers AS (  -- customers who never lost it
    SELECT customer_id FROM clean_direct_deposit GROUP BY customer_id HAVING MIN(has_direct_deposit) = 1
),
events AS (
    SELECT customer_id, event_month, 'Lost direct deposit' AS grp FROM losers
    UNION ALL
    -- control group: each keeper gets a pseudo-random "placebo" event month
    SELECT k.customer_id,
           CAST(b.first_m + to_months(6 + CAST(hash(k.customer_id) % (DATE_DIFF('month', b.first_m, b.last_m) - 11) AS INTEGER)) AS DATE),
           'Kept direct deposit (placebo month)'
    FROM keepers k CROSS JOIN bounds b
),
chk AS (
    SELECT customer_id, account_id, DATE_TRUNC('month', open_date) AS open_month
    FROM clean_accounts WHERE product_type = 'Checking'
),
eligible AS (  -- need 6 months of history before and 6 months of follow-up after
    SELECT e.customer_id, e.event_month, e.grp, c.account_id
    FROM events e CROSS JOIN bounds b JOIN chk c USING (customer_id)
    WHERE e.event_month >= CAST(b.first_m + INTERVAL 6 MONTH AS DATE)
      AND e.event_month <= CAST(b.last_m  - INTERVAL 6 MONTH AS DATE)
      AND c.open_month  <= e.event_month - INTERVAL 6 MONTH
),
grid AS (      -- date spine: every eligible customer x months -6..+6 around the event
    SELECT e.grp, e.customer_id, e.account_id, o.months_rel,
           CAST(e.event_month + to_months(CAST(o.months_rel AS INTEGER)) AS DATE) AS month_start
    FROM eligible e CROSS JOIN (SELECT UNNEST(RANGE(-6, 7)) AS months_rel) o
),
balances AS (  -- missing row = account closed = $0
    SELECT g.grp, g.customer_id, g.months_rel, COALESCE(f.end_balance, 0) AS balance
    FROM grid g
    LEFT JOIN fact_account_month f ON f.account_id = g.account_id AND f.month_start = g.month_start
),
indexed AS (
    SELECT *,
           MAX(CASE WHEN months_rel = -1 THEN balance END) OVER (PARTITION BY grp, customer_id) AS base_balance
    FROM balances
)
SELECT grp,
       months_rel,
       COUNT(*)                                      AS customers,
       AVG(balance / base_balance) * 100             AS avg_balance_index,
       MEDIAN(balance / base_balance) * 100          AS median_balance_index,
       AVG(CASE WHEN balance = 0 THEN 1.0 ELSE 0 END) AS share_closed
FROM indexed
WHERE base_balance > 0
GROUP BY grp, months_rel
ORDER BY grp, months_rel;
