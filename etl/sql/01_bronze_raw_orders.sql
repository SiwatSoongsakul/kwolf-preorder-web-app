--- Create Table for raw orders in TEXT to keep all data
CREATE TABLE IF NOT EXISTS raw_orders (
    order_id            TEXT,
    track_id            TEXT,
    timestamp           TEXT,
    student_id          TEXT,
    full_name           TEXT,
    phone               TEXT,
    items_json          TEXT,
    total_price         TEXT,
    slip_url            TEXT,
    slip_ref_id         TEXT,
    ocr_amount          TEXT,
    payment_status      TEXT,
    pickup_status       TEXT,
    email               TEXT,
    delivery_method     TEXT,
    shipping_address    TEXT,
    ingested_at         TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    remark              TEXT
);