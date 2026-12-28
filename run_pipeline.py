import os
import subprocess
import sys
import time
from pathlib import Path
import psycopg2

from dotenv import load_dotenv

load_dotenv()

PG_HOST = os.getenv("POSTGRES_HOST")
PG_PORT = os.getenv("POSTGRES_PORT")
PG_PASS = os.getenv("POSTGRES_PASSWORD")
PG_USER = os.getenv("POSTGRES_USER")
PG_DB = os.getenv("POSTGRES_DB")
BASE_DIR = Path(__file__).resolve().parent

# Order of execution: Schema -> Ingest -> Silver -> Gold -> Reverse ETL
PIPELINE_STEPS = [
    ("1. Create Bronze Schema", "sql", "etl/sql/01_bronze_raw_orders.sql"),
    ("2. Extract & Load to Bronze", "python", "etl/extract_load_bronze.py"),
    ("3. Create Silver Schema", "sql", "etl/sql/02_silver_clean_tables.sql"),
    ("4. Transform Bronze -> Silver", "sql", "etl/sql/03_transform_silver.sql"),
    ("5. Create Gold Tables", "sql", "etl/sql/04_gold_summary_tables.sql"),
    ("6. Transform Silver -> Gold", "sql", "etl/sql/05_transform_gold.sql"),
    ("7. Export Gold -> Google Sheets", "python", "etl/export_to_gsheet.py"),
]


def run_sql_file(relative_path: str):
    sql_path = BASE_DIR / relative_path
    if not sql_path.exists():
        raise FileNotFoundError(f"SQL file not found: {sql_path}")

    sql_content = sql_path.read_text(encoding="utf-8")
    conn = psycopg2.connect(
        host=PG_HOST,
        port=PG_PORT,
        dbname=PG_DB,
        user=PG_USER,
        password=PG_PASS,
    )
    conn.autocommit = True
    try:
        with conn.cursor() as cur:
            cur.execute(sql_content)
    finally:
        conn.close()


def run_python_script(relative_path: str):
    script_path = BASE_DIR / relative_path
    if not script_path.exists():
        raise FileNotFoundError(f"Python script not found: {script_path}")

    subprocess.run([sys.executable, str(script_path)], check=True, cwd=BASE_DIR)


def main():
    start_total = time.time()
    print("=" * 60)
    print("  KWOLF Medallion Data Pipeline - Full Run")
    print("=" * 60)

    for step_name, step_type, path in PIPELINE_STEPS:
        step_start = time.time()
        print(f"\n[{step_name}] ({path})")
        try:
            if step_type == "sql":
                run_sql_file(path)
            elif step_type == "python":
                run_python_script(path)
            elapsed = time.time() - step_start
            print(f"  -> SUCCESS ({elapsed:.2f}s)")
        except Exception as exc:
            print(f"\n  -> FAILED at step '{step_name}': {exc}")
            sys.exit(1)

    total_elapsed = time.time() - start_total
    print("\n" + "=" * 60)
    print(f"  ALL STEPS COMPLETED SUCCESSFULLY! ({total_elapsed:.2f}s)")
    print("=" * 60)


if __name__ == "__main__":
    main()