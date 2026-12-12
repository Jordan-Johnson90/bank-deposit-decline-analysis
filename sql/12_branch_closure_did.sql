-- =============================================================================
-- 11_branch_closure_did.sql   |  Q: How much of the post-closure outflow is caused
--                                by the closures (vs. everything else happening)?
-- Technique: DIFFERENCE-IN-DIFFERENCES. Compare the change in the treated group
-- to the change in the control group. Anything that hit both groups (rates,
-- seasonality, the fee change) is netted out.
-- Pre period: Feb-Jul 2025. Post period: Aug 2025 - Jan 2026 (closures began Aug 2025).
-- =============================================================================
WITH monthly AS (
    SELECT month_start,
           CASE WHEN state IN ('VA', 'GA') THEN 'treated' ELSE 'control' END AS grp,
           SUM(CASE WHEN movement_type IN ('Shrinkage', 'Closures') THEN -balance_change ELSE 0 END)
             / SUM(prev_balance) FILTER (WHERE movement_type IN ('Growth', 'Shrinkage', 'Closures')) AS outflow_rate
    FROM fact_account_month
    WHERE product_type IN ('Checking', 'Savings')
      AND (acquisition_channel = 'Branch' OR age_band IN ('55-64', '65+'))
    GROUP BY ALL
),
tagged AS (
    SELECT *,
           CASE WHEN month_start BETWEEN DATE '2025-02-01' AND DATE '2025-07-01' THEN 'pre'
                WHEN month_start BETWEEN DATE '2025-08-01' AND DATE '2026-01-01' THEN 'post' END AS period
    FROM monthly
),
avgs AS (
    SELECT AVG(outflow_rate) FILTER (WHERE grp = 'treated' AND period = 'pre')  AS treated_pre,
           AVG(outflow_rate) FILTER (WHERE grp = 'treated' AND period = 'post') AS treated_post,
           AVG(outflow_rate) FILTER (WHERE grp = 'control' AND period = 'pre')  AS control_pre,
           AVG(outflow_rate) FILTER (WHERE grp = 'control' AND period = 'post') AS control_post
    FROM tagged
)
SELECT *,
       (treated_post - treated_pre) AS treated_change,
       (control_post - control_pre) AS control_change,
       (treated_post - treated_pre) - (control_post - control_pre) AS diff_in_diff
FROM avgs;
