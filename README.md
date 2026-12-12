# Bank Deposit Decline & Balance Retention Analysis

An end-to-end analytics project investigating why total bank deposits declined **17.8% (-$209.2M)** from their August 2024 peak despite steady growth in open accounts.

**Interactive Dashboard:** [View on Tableau Public](https://public.tableau.com/views/DepositDecline/DepositDecline)

![Dashboard Preview](images/dashboard_preview.png)

## Executive Summary
* **Peak-to-Current Drawdown:** Total deposits fell from **$1,175.0M** (Aug 2024) to **$965.8M** (Nov 2026), including a **-12.6% YoY** decline.
* **Balances vs. Accounts:** Indexing both series to `100` (Nov 2023) reveals that open account counts continued rising (~113) while total deposit balances dropped (~90), proving the contraction is driven by lower average balances per customer rather than account attrition.
* **12-Month Deposit Bridge:** Over the trailing 12 months, existing-account **shrinkage (-$225.6M)** and **closures (-$122.6M)** outweighed inflows from **new accounts (+$122.6M)** and **organic growth (+$96.1M)**.

## Technical Workflow
1. **SQL (`sql/`):** Extracted and aggregated monthly deposit balances, running peak calculations, YoY deltas, and movement-type bridge components (`headline_trend` and `deposit_bridge` views).
2. **Python (`python/`):** Validated period-over-period reconciliations, indexed balance-to-account series, and prepared summary tables for BI consumption.
3. **Tableau Public:** Built an executive single-view dashboard combining KPI callouts, continuous trend vs. running peak, indexed divergence, and a signed deposit bridge.

*Note: Built on a simulated retail banking dataset created to model deposit runoff and liquidity diagnostics.*
