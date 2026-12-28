# 🐺 KWOLF KMITL — End-to-End Pre-Order & Medallion Data Pipeline (ELT + Reverse ETL)

![Python](https://img.shields.io/badge/Python_3.11-3776AB?style=flat-square&logo=python&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL_16-4169E1?style=flat-square&logo=postgresql&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-2088FF?style=flat-square&logo=github-actions&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?style=flat-square&logo=docker&logoColor=white)
![Google Sheets](https://img.shields.io/badge/Google_Sheets-34A853?style=flat-square&logo=google-sheets&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-009688?style=flat-square&logo=fastapi&logoColor=white)
![React](https://img.shields.io/badge/React_19-61DAFB?style=flat-square&logo=react&logoColor=black)
![Vite](https://img.shields.io/badge/Vite-646CFF?style=flat-square&logo=vite&logoColor=white)
![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-06B6D4?style=flat-square&logo=tailwindcss&logoColor=white)
![Cloudinary](https://img.shields.io/badge/Cloudinary-3448C5?style=flat-square&logo=cloudinary&logoColor=white)
![OpenCV](https://img.shields.io/badge/OpenCV-5C3EE8?style=flat-square&logo=opencv&logoColor=white)

An automated, end-to-end **Data Engineering pipeline** built for the **KWOLF KMITL** jersey pre-order campaign. It ingests raw transactional data from a **Google Sheets** operational store into an ephemeral **PostgreSQL 16** container, transforms it using pure **SQL** across a **Medallion Architecture (Bronze → Silver → Gold)**, and performs **Reverse ETL** back to Google Sheets for executive reporting and factory production—orchestrated automatically via **GitHub Actions**.

---

## 🏗️ System & Pipeline Architecture

```mermaid
flowchart LR
    subgraph App["Upstream Operational System"]
        A[React + Vite Frontend] -->|Order & Slip| B[FastAPI Backend]
        B -->|Store Slip Image| C[Cloudinary]
        B -->|Append Row| D[(Google Sheets<br/>'Order' Tab)]
    end

    subgraph CI["Orchestration (GitHub Actions)"]
        E[Cron Schedule<br/>Every 2 Hours] -->|Triggers| F[run_pipeline.py]
    end

    subgraph Pipeline["Medallion ELT Pipeline (PostgreSQL 16 Alpine)"]
        D -->|Extract & Load<br/>extract_load_bronze.py| G["Bronze Layer<br/>raw_orders (TEXT)"]
        G -->|SQL Transform<br/>03_transform_silver.sql| H["Silver Layer<br/>clean_orders + clean_order_items"]
        H -->|SQL Aggregate<br/>05_transform_gold.sql| I["Gold Layer<br/>5 Business-Ready Tables"]
    end

    subgraph Serving["Reverse ETL (export_to_gsheet.py)"]
        I --> J["[GOLD] Daily_Sales"]
        I --> K["[GOLD] Product_Demand"]
        I --> L["[GOLD] Fulfillment"]
        I --> M["[GOLD] Payment_Anomalies"]
        I --> N["[GOLD] Factory_Order_Sheet"]
        J & K & L & M & N --> O[Executive Dashboard<br/>& Factory Ops]
    end

    F -.-> G
```

---

## 🎯 Data Engineering Problem & Solution

* **Challenge:** Operational order data stored in a flat Google Sheet contains nested JSON arrays (`items_json`), inconsistent string formatting, and potential payment slip anomalies—making manual factory aggregation slow and error-prone.
* **Solution:** Built a zero-cost, automated **ELT + Reverse ETL** pipeline orchestrated by GitHub Actions that spins up an ephemeral **PostgreSQL 16** database, executes idempotent SQL transformations across Bronze/Silver/Gold layers, and pushes clean analytical tables back to Google Sheets.
* **Key Engineering Highlights:**
  * **Idempotent Pipeline Execution:** Each layer uses `TRUNCATE ... RESTART IDENTITY` before loading, ensuring safe reruns without duplicate records.
  * **JSONB Normalization in SQL:** Uses `CROSS JOIN LATERAL jsonb_array_elements()` to explode nested order item arrays into normalized relational rows (`clean_order_items`).
  * **Automated Anomaly Detection:** SQL CTE rules (`gold_payment_anomalies`) automatically flag `DUPLICATE_SLIP_REF`, `MISSING_OCR_AMOUNT`, `UNDERPAID`, and `OVERPAID` orders before production.
  * **Ephemeral Compute Architecture:** Runs `postgres:16-alpine` as a GitHub Actions service container—zero always-on database hosting costs.
  * **Security & Secrets Hygiene:** Database credentials and Google Service Account keys are injected strictly via GitHub Secrets (`GOOGLE_CREDENTIALS_JSON`, `POSTGRES_*`, `GOOGLE_SHEET_ID`).

---

## 🛠️ Tech Stack

* **Data Pipeline & Orchestration:** Python 3.11 (`run_pipeline.py`), GitHub Actions (`pipeline.yml`)
* **Database & Transformation:** PostgreSQL 16 (`postgres:16-alpine`), Pure SQL, `psycopg2-binary`
* **Data Integration (Extract & Reverse ETL):** `gspread`, `google-auth`, `python-dotenv`
* **Local Environment:** Docker Compose (`docker-compose.yml`)
* **Upstream Web App:** FastAPI, Cloudinary, React 19, Vite, Tailwind CSS 4 *(plus `OpenCV` + `RapidOCR` slip scanner module in `backend/slip_scanner.py`)*

---

## 📊 Medallion Architecture & Data Models

The pipeline orchestrates 7 sequential steps via `run_pipeline.py`:

| Step | Layer | Script / SQL | Description |
| :--- | :--- | :--- | :--- |
| **1–2** | **Bronze** | `01_bronze_raw_orders.sql`<br/>`extract_load_bronze.py` | Extracts raw rows from Google Sheets (`Order` tab) and bulk-loads them into `raw_orders` as `TEXT` using `execute_values` to preserve all source data. |
| **3–4** | **Silver** | `02_silver_clean_tables.sql`<br/>`03_transform_silver.sql` | Deduplicates with `DISTINCT ON (TRIM(order_id))`, enforces data types (`NUMERIC`, `TIMESTAMP`, `JSONB`), strips non-numeric phone chars, and explodes `items_json` into `clean_order_items`. |
| **5–6** | **Gold** | `04_gold_summary_tables.sql`<br/>`05_transform_gold.sql` | Aggregates KPIs, demand matrices, fulfillment bottlenecks, payment anomalies, and factory screening lists using `FILTER (WHERE ...)` and CTEs. |
| **7** | **Reverse ETL** | `export_to_gsheet.py` | Serializes PostgreSQL types (`Decimal`, `date`, `bool`) and syncs all 5 Gold tables to dedicated Google Sheets tabs. |

### Gold Layer Tables (Exported to Google Sheets)

* **`[GOLD] Daily_Sales`** (`gold_daily_sales_summary`) — Grain: 1 row per `sale_date`. Tracks `total_orders`, `paid_orders`, `pending_orders`, `total_revenue`, `paid_revenue`, and `avg_order_value`.
* **`[GOLD] Product_Demand`** (`gold_product_demand`) — Grain: 1 row per `(style, size)`. Tracks `total_qty`, `paid_qty`, and `custom_screen_qty` (excludes `REJECT` orders).
* **`[GOLD] Fulfillment`** (`gold_fulfillment_status`) — Grain: 1 row per `(delivery_method, payment_status, pickup_status)` to monitor operational bottlenecks.
* **`[GOLD] Payment_Anomalies`** (`gold_payment_anomalies`) — Flags orders with `DUPLICATE_SLIP_REF`, `MISSING_OCR_AMOUNT`, `UNDERPAID`, or `OVERPAID`.
* **`[GOLD] Factory_Order_Sheet`** (`gold_production_order_sheet`) — Line-item production sheet ordered by `style`, `size`, and `has_custom_screen` for factory screening.

---

## ⚙️ Orchestration & Scheduling

Automated via **GitHub Actions** (`.github/workflows/pipeline.yml`):
* **Schedule:** Runs every 2 hours during the active campaign window (`Dec 28, 2026 – Jan 5, 2027`), with timezone alignment between **UTC** runners and **ICT (UTC+7)**.
* **Final Closing Run:** Executes at `17:05 UTC` on Jan 5, 2027 (`00:05 ICT` on Jan 6, 2027) after pre-order closes.
* **Manual Trigger:** Supports `workflow_dispatch` for ad-hoc reruns.

---

## 📁 Project Structure

```text
├── .github/workflows/
│   └── pipeline.yml               # Automated CI/CD & cron schedule (Postgres 16 service)
├── backend/
│   ├── main.py                    # FastAPI server (Orders, Tracking, Inquiries)
│   ├── slip_scanner.py            # OpenCV QR detector + RapidOCR slip amount reader
│   └── requirements.txt
├── etl/
│   ├── extract_load_bronze.py     # Extract Google Sheets -> Load PostgreSQL Bronze
│   ├── export_to_gsheet.py        # Reverse ETL: PostgreSQL Gold -> Google Sheets
│   └── sql/
│       ├── 01_bronze_raw_orders.sql
│       ├── 02_silver_clean_tables.sql
│       ├── 03_transform_silver.sql
│       ├── 04_gold_summary_tables.sql
│       └── 05_transform_gold.sql
├── frontend/                      # React + Vite + Tailwind CSS storefront
├── docker-compose.yml             # Local PostgreSQL 16 setup
├── requirements.txt               # ETL pipeline dependencies
└── run_pipeline.py                # Main pipeline orchestrator
```

---

## 🚀 Running Locally

1. **Start local PostgreSQL 16 container:**
   ```bash
   docker-compose up -d
   ```
2. **Install ETL dependencies:**
   ```bash
   pip install -r requirements.txt
   ```
3. **Configure `.env` and `credentials.json`:**
   Set `POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `GOOGLE_CREDENTIALS_PATH`, `SHEET_ID`, and `GOOGLE_WORKSHEET_NAME`.
4. **Run the full Medallion pipeline:**
   ```bash
   python run_pipeline.py
   ```

---

## 📈 Downstream Impact: Automated Serving Layer

The 5 Gold Layer tables exported by `export_to_gsheet.py` automatically power a branded **Google Sheets Executive Dashboard** featuring live KPI cards, Combo/Stacked/Doughnut charts via Pivot Tables, and a floating Anomaly Alert Table Chart.

![Dashboard Preview](./docs/dashboard_preview.png)
*(Place your dashboard screenshot at `docs/dashboard_preview.png`)*

---

## 🔮 Future Improvements

* **Incremental Loading:** Replace `TRUNCATE` full-refresh loads with watermark-based incremental ingestion (`updated_at` / `ingested_at`) as order volume scales.
* **Real-Time Alerting:** Trigger webhook notifications (LINE/Discord/Slack) whenever new rows appear in `gold_payment_anomalies`.
* **Data Quality Testing:** Add automated assertion checks (e.g., dbt tests or Great Expectations) between Silver and Gold layers.