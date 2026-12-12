#!/usr/bin/env python3
"""
04_export_for_tableau.py
------------------------
Run every analysis query in sql/ (02_*.sql and up) and save the result as a CSV in
tableau/. Each CSV becomes one data source in Tableau Public.
(00_ and 01_ are build steps run by 03_clean_and_validate.py.)
"""
from pathlib import Path
import duckdb

ROOT = Path(__file__).resolve().parents[1]
DB = ROOT / "data" / "bank.duckdb"
OUT = ROOT / "tableau"


def main():
    OUT.mkdir(exist_ok=True)
    con = duckdb.connect(str(DB))
    for f in sorted((ROOT / "sql").glob("*.sql")):
        prefix, name = f.stem.split("_", 1)
        if int(prefix) < 2:
            continue
        sql = f.read_text().strip().rstrip(";")
        target = OUT / f"{name}.csv"
        con.execute(f"COPY ({sql}) TO '{target.as_posix()}' (HEADER, DELIMITER ',')")
        n = con.execute(f"SELECT COUNT(*) FROM read_csv_auto('{target.as_posix()}')").fetchone()[0]
        size_mb = target.stat().st_size / 1e6
        print(f"{target.name:<36} {n:>9,} rows  {size_mb:6.2f} MB")
    con.close()


if __name__ == "__main__":
    main()
