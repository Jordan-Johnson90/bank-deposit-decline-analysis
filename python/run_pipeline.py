#!/usr/bin/env python3
"""Run the whole pipeline: generate -> load -> clean/validate -> export."""
import subprocess
import sys
from pathlib import Path

SRC = Path(__file__).resolve().parent
STEPS = ["01_generate_data.py", "02_load_duckdb.py", "03_clean_and_validate.py", "04_export_for_tableau.py"]

for step in STEPS:
    print(f"\n{'=' * 70}\n>>> {step}\n{'=' * 70}")
    subprocess.run([sys.executable, str(SRC / step)], check=True)
print("\nAll done. Open the CSVs in the tableau/ folder with Tableau Public.")
