import os
from datetime import date, datetime
from decimal import Decimal

import gspread
import psycopg2
from dotenv import load_dotenv
from google.oauth2.service_account import Credentials

# Load environment variables from .env
load_dotenv()
PG_HOST = os.getenv("POSTGRES_HOST")
PG_PORT = os.getenv("POSTGRES_PORT")
PG_DB = os.getenv("POSTGRES_DB")
PG_USER = os.getenv("POSTGRES_USER")
PG_PASS = os.getenv("POSTGRES_PASSWORD")

# Google Sheets settings
GOOGLE_CREDS_FILE = os.getenv("GOOGLE_CREDENTIALS_PATH")
SPREADSHEET_ID = os.getenv("SHEET_ID")

# Mapping: { "Google Sheet Tab Name": "SQL Query" }
GOLD_EXPORTS = {
    "[GOLD] Daily_Sales": """
        SELECT sale_date, total_orders, paid_orders, pending_orders,
                total_revenue, paid_revenue, avg_order_value, updated_at
        FROM gold_daily_sales_summary
        ORDER BY sale_date;
    """,
    "[GOLD] Product_Demand": """
        SELECT style, size, total_qty, paid_qty, custom_screen_qty, updated_at
        FROM gold_product_demand
        ORDER BY style, size;
    """,
    "[GOLD] Fulfillment": """
        SELECT delivery_method, payment_status, pickup_status,
                order_count, total_amount, updated_at
        FROM gold_fulfillment_status
        ORDER BY delivery_method, payment_status, pickup_status;
    """,
    "[GOLD] Payment_Anomalies": """
        SELECT order_id, full_name, payment_status, total_price,
                ocr_amount, slip_ref_id, anomaly_type, slip_url, updated_at
        FROM gold_payment_anomalies
        ORDER BY anomaly_type, order_id;
    """,
    "[GOLD] Factory_Order_Sheet": """
        SELECT order_id, full_name, style, size, qty,
                COALESCE(custom_name, '')   AS custom_name,
                COALESCE(custom_number, '') AS custom_number,
                payment_status, has_custom_screen, updated_at
        FROM gold_production_order_sheet
        ORDER BY style, size, has_custom_screen DESC, order_id;
    """,
}


def serialize_value(val):
    """Convert PostgreSQL types (Decimal, date, datetime, None) to JSON-safe values."""
    if val is None:
        return ""
    if isinstance(val, Decimal):
        return float(val)
    if isinstance(val, (datetime, date)):
        return val.isoformat()
    if isinstance(val, bool):
        return "YES" if val else "NO"
    return val


def get_gsheet_client():
    scopes = [
        "https://www.googleapis.com/auth/spreadsheets",
        "https://www.googleapis.com/auth/drive",
    ]
    creds = Credentials.from_service_account_file(GOOGLE_CREDS_FILE, scopes=scopes)
    return gspread.authorize(creds)


def get_or_create_worksheet(spreadsheet, tab_name, rows=100, cols=15):
    """Find an existing tab by exact name, or create a new one without touching others."""
    try:
        return spreadsheet.worksheet(tab_name)
    except gspread.exceptions.WorksheetNotFound:
        print(f"  -> Tab '{tab_name}' not found. Creating new tab...")
        return spreadsheet.add_worksheet(title=tab_name, rows=rows, cols=cols)


def main():
    if not SPREADSHEET_ID:
        raise ValueError("Missing GOOGLE_SHEET_ID in environment variables (.env)")

    print("1) Fetching data from PostgreSQL...")
    exported_data = {}
    conn = psycopg2.connect(
        host=PG_HOST,
        port=PG_PORT,
        dbname=PG_DB,
        user=PG_USER,
        password=PG_PASS,
    )
    try:
        with conn.cursor() as cur:
            for tab_name, query in GOLD_EXPORTS.items():
                cur.execute(query)
                headers = [desc[0] for desc in cur.description]
                rows = cur.fetchall()
                exported_data[tab_name] = [headers] + [
                    [serialize_value(cell) for cell in row] for row in rows
                ]
                print(f"  -> Fetched {len(rows)} rows for '{tab_name}'")
    finally:
        conn.close()  # ปิด Postgres ทันทีที่ดึงครบ

    print("\n2) Uploading data to Google Sheets...")
    gc = get_gsheet_client()
    spreadsheet = gc.open_by_key(SPREADSHEET_ID)

    for tab_name, data in exported_data.items():
        print(f"Exporting -> {tab_name} ...")
        ws = get_or_create_worksheet(
            spreadsheet,
            tab_name,
            rows=max(len(data) + 10, 50),
            cols=max(len(data[0]) + 2, 10),
        )
        ws.clear()
        ws.update(values=data, range_name="A1")
        print(f"  -> Done! Wrote {len(data) - 1} rows to '{tab_name}'.")

    print("\nAll Gold Layer tabs updated successfully!")


if __name__ == "__main__":
    main()