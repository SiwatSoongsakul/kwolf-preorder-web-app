-- Table for customer detail of each order (1 row = 1 order)
CREATE TABLE IF NOT EXISTS clean_orders(
    order_id            VARCHAR(10) PRIMARY KEY,
    track_id            VARCHAR(10),
    order_timestamp     TIMESTAMP NOT NULL,
    student_id          VARCHAR(10),
    full_name           VARCHAR(150) NOT NULL,
    phone               VARCHAR(20),
    total_price         NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    slip_url            TEXT,
    slip_ref_id         VARCHAR(100),
    ocr_amount          NUMERIC(10, 2),
    payment_status      VARCHAR(30) NOT NULL,
    pickup_status       VARCHAR(30) NOT NULL,
    email               VARCHAR(150),
    delivery_method     VARCHAR(30),
    shipping_address    TEXT,
    remark              TEXT,
    items_json          JSONB,
    cleaned_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table for each order detail (1 row = 1 item)
CREATE TABLE IF NOT EXISTS clean_order_items(
    item_id             SERIAL PRIMARY KEY,
    order_id            VARCHAR(10) NOT NULL REFERENCES clean_orders(order_id) ON DELETE CASCADE,
    style               VARCHAR(150) NOT NULL,
    size                VARCHAR(20) NOT NULL,
    custom_name         VARCHAR(100),
    custom_number       VARCHAR(20),
    qty                 INTEGER NOT NULL CHECK (qty > 0)
);