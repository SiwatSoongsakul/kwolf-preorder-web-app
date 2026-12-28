-- 1. Daily Sales Summary
-- Question: 
CREATE TABLE IF NOT EXISTS gold_daily_sales_summary (
    sale_date               DATE PRIMARY KEY,
    total_orders            INTEGER NOT NULL DEFAULT 0,
    paid_orders             INTEGER NOT NULL DEFAULT 0,
    pending_orders          INTEGER NOT NULL DEFAULT 0,
    total_revenue           NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    paid_revenue            NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    avg_order_value         NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    updated_at              TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

