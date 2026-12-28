-- =============================================================================
-- Gold Layer: Analytics & Business Summary Tables
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. gold_daily_sales_summary
-- Business Question: How many orders and how much revenue are generated each day,
--                    and how much of it has actually been paid?
-- Grain: 1 row per day (sale_date)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS gold_daily_sales_summary (
    sale_date         DATE PRIMARY KEY,
    total_orders      INTEGER NOT NULL DEFAULT 0,
    paid_orders       INTEGER NOT NULL DEFAULT 0,
    pending_orders    INTEGER NOT NULL DEFAULT 0,
    total_revenue     NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    paid_revenue      NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    avg_order_value   NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    updated_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- -----------------------------------------------------------------------------
-- 2. gold_product_demand
-- Business Question: How many shirts of each style and size need to be produced,
--                    and how many require custom name/number screening?
-- Grain: 1 row per (style, size)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS gold_product_demand (
    style              VARCHAR(150) NOT NULL,
    size               VARCHAR(20) NOT NULL,
    total_qty          INTEGER NOT NULL DEFAULT 0,
    paid_qty           INTEGER NOT NULL DEFAULT 0,
    custom_screen_qty  INTEGER NOT NULL DEFAULT 0,
    updated_at         TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (style, size)
);

-- -----------------------------------------------------------------------------
-- 3. gold_fulfillment_status
-- Business Question: Where are orders currently bottlenecked across delivery
--                    methods, payment statuses, and pickup statuses?
-- Grain: 1 row per (delivery_method, payment_status, pickup_status)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS gold_fulfillment_status (
    delivery_method   VARCHAR(30) NOT NULL,
    payment_status    VARCHAR(30) NOT NULL,
    pickup_status     VARCHAR(30) NOT NULL,
    order_count       INTEGER NOT NULL DEFAULT 0,
    total_amount      NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    updated_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (delivery_method, payment_status, pickup_status)
);

-- -----------------------------------------------------------------------------
-- 4. gold_payment_anomalies
-- Business Question: Which orders have potential payment issues (amount mismatch,
--                    unreadable OCR amount, or duplicate slip reference IDs)?
-- Grain: 1 row per flagged order (order_id)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS gold_payment_anomalies (
    order_id          VARCHAR(50) PRIMARY KEY,
    full_name         VARCHAR(150) NOT NULL,
    payment_status    VARCHAR(30) NOT NULL,
    total_price       NUMERIC(10, 2) NOT NULL,
    ocr_amount        NUMERIC(10, 2),
    slip_ref_id       VARCHAR(100),
    slip_url          TEXT,
    anomaly_type      VARCHAR(50) NOT NULL,
    updated_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- -----------------------------------------------------------------------------
-- 5. gold_production_order_sheet
-- Business Question: What are the exact item-level details (style, size, custom
--                    name/number) to send to the factory for production?
-- Grain: 1 row per shirt line item (item_id)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS gold_production_order_sheet (
    item_id                 SERIAL PRIMARY KEY,
    order_id                VARCHAR(50) NOT NULL,
    full_name               VARCHAR(150) NOT NULL,
    style                   VARCHAR(150) NOT NULL,
    size                    VARCHAR(20) NOT NULL,
    qty                     INTEGER NOT NULL,
    custom_name             VARCHAR(100),
    custom_number           VARCHAR(20),
    payment_status          VARCHAR(30) NOT NULL,
    has_custom_screen       BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at              TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);