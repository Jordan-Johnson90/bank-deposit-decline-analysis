#!/usr/bin/env python3
"""
02_load_duckdb.py
-----------------
Load the raw CSV files into a local DuckDB database as raw_* tables.
"""
from pathlib import Path
import duckdb

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
DB = ROOT / "data" / "bank.duckdb"

TABLES = ["customers", "accounts", "monthly_balances", "direct_deposit_status",
          "service_events", "marketing_spend", "market_rates"]


def main():
    con = duckdb.connect(str(DB))
    for name in TABLES:
        path = RAW / f"{name}.csv"
        con.execute(f"CREATE OR REPLACE TABLE raw_{name} AS "
                    f"SELECT * FROM read_csv_auto('{path.as_posix()}', header=true)")
        n = con.execute(f"SELECT COUNT(*) FROM raw_{name}").fetchone()[0]
        print(f"raw_{name:<24} {n:>10,} rows")
    con.close()
    print(f"\nDatabase ready: {DB}")


if __name__ == "__main__":
    main()
