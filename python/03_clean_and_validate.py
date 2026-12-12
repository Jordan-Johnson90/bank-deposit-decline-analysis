#!/usr/bin/env python3
"""
03_clean_and_validate.py
------------------------
1. Profile the RAW tables for data-quality problems (the "before" picture).
2. Run sql/00_clean_tables.sql and sql/01_fact_account_month.sql.
3. Re-run the checks on the CLEAN tables (the "after" picture). Any ERROR-level
   failure stops the pipeline.
4. Run a Python outlier scan and a reconciliation test on the fact table.
5. Write reports/data_quality_report.md.
"""
import sys
from pathlib import Path

import duckdb
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DB = ROOT / "data" / "bank.duckdb"
SQL = ROOT / "sql"
REPORT = ROOT / "reports" / "data_quality_report.md"

# (name, severity, SQL returning ONE number = how many rows violate the rule)
# {c} {a} {b} are replaced with raw_* or clean_* table names.
CHECKS = [
    ("Duplicate customer_id", "error",
     "SELECT COUNT(*) FROM (SELECT customer_id FROM {c} GROUP BY 1 HAVING COUNT(*) > 1)"),
    ("Duplicate account_id", "error",
     "SELECT COUNT(*) FROM (SELECT account_id FROM {a} GROUP BY 1 HAVING COUNT(*) > 1)"),
    ("Accounts with no matching customer (orphans)", "error",
     "SELECT COUNT(*) FROM {a} a LEFT JOIN {c} c USING (customer_id) WHERE c.customer_id IS NULL"),
    ("Balance rows with no matching account (orphans)", "error",
     "SELECT COUNT(*) FROM {b} b LEFT JOIN {a} a USING (account_id) WHERE a.account_id IS NULL"),
    ("Duplicate (account, month) balance rows", "error",
     "SELECT COALESCE(SUM(n - 1), 0) FROM (SELECT COUNT(*) AS n FROM {b} GROUP BY account_id, month_start HAVING COUNT(*) > 1)"),
    ("Negative balances", "error",
     "SELECT COUNT(*) FROM {b} WHERE end_balance < 0"),
    ("Malformed or missing state codes", "error",
     "SELECT COUNT(*) FROM {c} WHERE state IS NULL OR (state <> 'UNKNOWN' AND NOT regexp_matches(state, '^[A-Z]{{2}}$'))"),
    ("Accounts with a gap in their monthly history", "error",
     "SELECT COUNT(*) FROM (SELECT account_id FROM {b} GROUP BY 1 "
     "HAVING COUNT(DISTINCT month_start) <> DATE_DIFF('month', MIN(month_start), MAX(month_start)) + 1)"),
    ("Balance rows outside the account's open/close dates", "error",
     "SELECT COUNT(*) FROM {b} b JOIN {a} a USING (account_id) "
     "WHERE b.month_start < DATE_TRUNC('month', a.open_date) "
     "OR (a.close_date IS NOT NULL AND b.month_start > DATE_TRUNC('month', a.close_date))"),
    ("Closed-status rows with a non-zero balance", "error",
     "SELECT COUNT(*) FROM {b} WHERE status = 'closed' AND end_balance <> 0"),
    ("Accounts closed before they opened", "error",
     "SELECT COUNT(*) FROM {a} WHERE close_date IS NOT NULL AND close_date < open_date"),
]


def run_checks(con, c, a, b):
    out = {}
    for name, sev, sql in CHECKS:
        out[name] = (sev, con.execute(sql.format(c=c, a=a, b=b)).fetchone()[0])
    return out


def outlier_scan(con) -> pd.DataFrame:
    """Python step: flag balances far from the norm for their product (log scale z-score)."""
    df = con.execute("""
        SELECT a.product_type, b.end_balance
        FROM clean_monthly_balances b JOIN clean_accounts a USING (account_id)
        WHERE b.end_balance > 0""").df()
    df["log_bal"] = np.log10(df["end_balance"])
    g = df.groupby("product_type")["log_bal"]
    df["z"] = (df["log_bal"] - g.transform("mean")) / g.transform("std")
    summary = (df.assign(flag=df["z"].abs() > 4)
                 .groupby("product_type")
                 .agg(rows=("flag", "size"), flagged=("flag", "sum"), max_balance=("end_balance", "max"))
                 .reset_index())
    return summary


def main():
    con = duckdb.connect(str(DB))

    print("== Profiling RAW tables ==")
    before = run_checks(con, "raw_customers", "raw_accounts", "raw_monthly_balances")
    for k, (sev, v) in before.items():
        print(f"  {'FAIL' if v else 'ok  '}  {k}: {v:,}")

    print("\n== Cleaning (sql/00_clean_tables.sql) and building fact table (sql/01_...) ==")
    for f in ("00_clean_tables.sql", "01_fact_account_month.sql"):
        con.execute((SQL / f).read_text())
        print(f"  ran {f}")
    imputed = con.execute("SELECT COUNT(*) FROM clean_monthly_balances WHERE was_imputed").fetchone()[0]
    print(f"  rows filled in for missing months: {imputed:,}")

    print("\n== Re-checking CLEAN tables ==")
    after = run_checks(con, "clean_customers", "clean_accounts", "clean_monthly_balances")
    hard_fail = False
    for k, (sev, v) in after.items():
        print(f"  {'FAIL' if v else 'ok  '}  {k}: {v:,}")
        hard_fail |= (v > 0 and sev == "error")

    # Reconciliation: the movement categories must add up exactly to the change in total deposits
    recon_bad = con.execute("""
        WITH m AS (SELECT month_start, SUM(end_balance) AS tot FROM fact_account_month GROUP BY 1),
             d AS (SELECT month_start, tot - LAG(tot) OVER (ORDER BY month_start) AS delta FROM m),
             b AS (SELECT month_start, SUM(balance_change) AS bridge FROM fact_account_month
                   WHERE movement_type <> 'Baseline' GROUP BY 1)
        SELECT COUNT(*) FROM d JOIN b USING (month_start) WHERE ABS(d.delta - b.bridge) > 0.01""").fetchone()[0]
    print(f"\n  {'FAIL' if recon_bad else 'ok  '}  Bridge reconciles to total deposits (months off): {recon_bad}")
    hard_fail |= recon_bad > 0

    outliers = outlier_scan(con)
    print("\n== Outlier scan (|z| > 4 on log10 balance), informational ==")
    print(outliers.to_string(index=False))

    # ---- report ----------------------------------------------------------------
    lines = ["# Data quality report", "",
             "Generated by `src/03_clean_and_validate.py`.", "",
             "| Check | Violations before cleaning | Violations after cleaning |", "|---|---:|---:|"]
    for k in before:
        lines.append(f"| {k} | {before[k][1]:,} | {after[k][1]:,} |")
    lines += ["", f"- Rows filled in for missing months (last balance carried forward): **{imputed:,}**",
              f"- Months where the deposit bridge fails to reconcile: **{recon_bad}**", "",
              "## Outlier scan (informational, nothing removed)", "",
              "Balances more than 4 standard deviations from the product average on a log scale.", "",
              outliers.to_markdown(index=False), "",
              "## Cleaning rules (assumptions)", "",
              "- State codes are trimmed and upper-cased; blanks become `UNKNOWN`.",
              "- Exact duplicate (account, month) rows are collapsed to one.",
              "- Negative balances are treated as sign-flip errors and converted to positive (balances cannot be negative for these products).",
              "- Missing months for an open account get the previous month's balance carried forward and are flagged `was_imputed`.",
              ""]
    REPORT.write_text("\n".join(lines))
    print(f"\nWrote {REPORT}")
    con.close()
    if hard_fail:
        sys.exit("Data quality checks FAILED; fix before analysing.")


if __name__ == "__main__":
    main()
