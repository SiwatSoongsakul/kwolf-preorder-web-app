import os
import logging
import gspread
import psycopg2
from psycopg2.extras import execute_values
from google.oauth2.service_account import Credentials
from dotenv import load_dotenv

load_dotenv()

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s"
)
logger = logging.getLogger(__name__)

BRONZE_COLUMN = [
    "order_id", "track_id", "timestamp", "student_id", "full_name",
    "phone", "items_json", "total_price", "slip_url", "slip_ref_id",
    "ocr_amount", "payment_status", "pickup_status", "email", 
    "delivery_method", "shipping_address", "remark"
]

def extract_from_sheets():
    scopes = ["https://www.googleapis.com/auth/spreadsheets.readonly"]
    creds_path = os.getenv("GOOGLE_CREDENTIALS_PATH")
    sheet_id = os.getenv("SHEET_ID")
    worksheet_name = os.getenv("GOOGLE_WORKSHEET_NAME")

    logger.info("Connecting to Google Sheets...")
    creds = Credentials.from_service_account_file(creds_path, scopes=scopes)
    client = gspread.authorize(creds)
    worksheet = client.open_by_key(sheet_id).worksheet(worksheet_name)

    records = worksheet.get_all_records(default_blank="")
    logger.info(f"Extracted {len(records)} raw rows from Google Sheets.")

    rows = []
    for rec in records:
        row = tuple(str(rec.get(col, "")) for col in BRONZE_COLUMN)
        rows.append(row)

    return rows

def load_to_bronze(rows):
    if not rows:
        logger.warning("No rows to load. Skipping database update.")
        return
    
    conn = psycopg2.connect(
        host = os.getenv("POSTGRES_HOST"),
        port = os.getenv("POSTGRES_PORT"),
        dbname = os.getenv("POSTGRES_DB"),
        user = os.getenv("POSTGRES_USER"),
        password = os.getenv("POSTGRES_PASSWORD")
    )

    try:
        with conn:
            with conn.cursor() as cur:
                logger.info("Truncating raw_orders...")
                cur.execute("TRUNCATE TABLE raw_orders;")

                cols_sql = ", ".join(BRONZE_COLUMN)
                insert_query = f"INSERT INTO raw_orders ({cols_sql}) VALUES %s"
                execute_values(cur, insert_query, rows)

        logger.info(f"Successfully loaded {len(rows)} rows into raw_orders.")
    finally:
        conn.close()

if __name__ == "__main__":
    data = extract_from_sheets()
    load_to_bronze(data)