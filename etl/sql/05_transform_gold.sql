TRUNCATE TABLE
    gold_daily_sales_summary,
    gold_product_demand,
    gold_fulfillment_status,
    gold_payment_anomalies,
    gold_production_order_sheet
RESTART IDENTITY;

-- -----------------------------------------------------------------------------
-- 1. gold_daily_sales_summary
-- Note: Excludes 'REJECTED' orders to reflect valid sales performance.
-- -----------------------------------------------------------------------------
INSERT INTO gold_daily_sales_summary (
    sale_date,
    total_orders,
    paid_orders,
    pending_orders,
    total_revenue,
    paid_revenue,
    avg_order_value
)
SELECT
    DATE(order_timestamp)                                                       AS sale_date,
    COUNT(*)                                                                    AS total_orders,
    COUNT(*) FILTER (WHERE payment_status = 'VERIFIED')                         AS paid_orders,
    COUNT(*) FILTER (WHERE payment_status = 'PENDING_VERIFY')                   AS pending_orders,
    COALESCE(SUM(total_price), 0)                                               AS total_revenue,
    COALESCE(SUM(total_price) FILTER (WHERE payment_status = 'VERIFIED'), 0)    AS paid_revenue,
    COALESCE(ROUND(AVG(total_price), 2), 0)                                     AS avg_order_value
FROM clean_orders
WHERE order_timestamp IS NOT NULL AND payment_status <> 'REJECT'
GROUP BY DATE(order_timestamp)
ORDER BY sale_date;

-- -----------------------------------------------------------------------------
-- 2. gold_product_demand
-- Note: Excludes 'REJECTED' orders so production quantities are accurate.
-- -----------------------------------------------------------------------------
INSERT INTO gold_product_demand (
    style,
    size,
    total_qty,
    paid_qty,
    custom_screen_qty
)
SELECT 
    ci.style                                                                AS style,
    ci.size                                                                 AS size,
    COALESCE(SUM(ci.qty), 0)                                                AS total_qty,
    COALESCE(SUM(ci.qty) FILTER (WHERE co.payment_status = 'VERIFIED'), 0)  AS paid_qty,
    COALESCE(SUM(ci.qty) FILTER (
        WHERE ci.custom_name IS NOT NULL OR ci.custom_number IS NOT NULL
    ), 0)                                                                   AS custom_screen_qty
FROM clean_order_items ci
INNER JOIN clean_orders co
    ON ci.order_id = co.order_id
WHERE co.payment_status <> 'REJECT'
GROUP BY ci.style, ci.size
ORDER BY ci.style, ci.size;

-- -----------------------------------------------------------------------------
-- 3. gold_fulfillment_status
-- Note: Keeps all statuses (including REJECTED) to monitor bottlenecks.
-- -----------------------------------------------------------------------------
INSERT INTO gold_fulfillment_status (
    delivery_method,
    payment_status,
    pickup_status,
    order_count,
    total_amount
)
SELECT
    COALESCE(delivery_method, 'unknown')    AS delivery_method,
    payment_status                          AS payment_status,
    pickup_status                           AS pickup_status,
    COUNT(*)                                AS order_count,
    COALESCE(SUM(total_price), 0)           AS total_amount
FROM clean_orders
GROUP BY COALESCE(delivery_method, 'unknown'), payment_status, pickup_status
ORDER BY delivery_method, payment_status, pickup_status;

-- -----------------------------------------------------------------------------
-- 4. gold_payment_anomalies
-- Note: Flags duplicate slip reference IDs, missing OCR amounts, and
--       amount mismatches between OCR and order total_price.
-- -----------------------------------------------------------------------------
WITH duplicate_slips AS (
    SELECT slip_ref_id
    FROM clean_orders
    WHERE slip_ref_id IS NOT NULL AND slip_ref_id <> 'MANUAL_CHECK'
    GROUP BY slip_ref_id
    HAVING COUNT(*) > 1
)
INSERT INTO gold_payment_anomalies (
    order_id,
    full_name,
    payment_status,
    total_price,
    ocr_amount,
    slip_ref_id,
    slip_url,
    anomaly_type
)
SELECT
    co.order_id,
    co.full_name,
    co.payment_status,
    co.total_price,
    co.ocr_amount,
    co.slip_ref_id,
    co.slip_url,
    CASE
        WHEN ds.slip_ref_id IS NOT NULL     THEN 'DUPLICATE_SLIP_REF'
        WHEN co.ocr_amount IS NULL          THEN 'MISSING_OCR_AMOUNT'
        WHEN co.ocr_amount < co.total_price THEN 'UNDERPAID'
        WHEN co.ocr_amount > co.total_price THEN 'OVERPAID'
    END AS anomaly_type
FROM clean_orders co
LEFT JOIN duplicate_slips ds
    ON co.slip_ref_id = ds.slip_ref_id
WHERE (
    ds.slip_ref_id IS NOT NULL
    OR (co.slip_url IS NOT NULL AND co.ocr_amount IS NULL)
    OR (co.ocr_amount IS NOT NULL AND co.ocr_amount <> co.total_price)
);

-- -----------------------------------------------------------------------------
-- 5. gold_production_order_sheet
-- Note: Operational sheet for factory screening. Excludes 'REJECTED' orders.
-- -----------------------------------------------------------------------------
INSERT INTO gold_production_order_sheet (
    order_id,
    full_name,
    style,
    size,
    qty,
    custom_name,
    custom_number,
    payment_status,
    has_custom_screen
)
SELECT
    ci.order_id,
    co.full_name,
    COALESCE(
        NULLIF(TRIM(REGEXP_REPLACE(ci.style, E'^.*[-\u2013\u2014]\\s*', '')), ''), 
        ci.style) 
    AS style,
    ci.size,
    ci.qty,
    ci.custom_name,
    ci.custom_number,
    co.payment_status,
    (ci.custom_name IS NOT NULL OR ci.custom_number IS NOT NULL) AS has_custom_screen
FROM clean_order_items ci
INNER JOIN clean_orders co
    ON ci.order_id = co.order_id
WHERE co.payment_status <> 'REJECT' AND co.remark IS NULL
ORDER BY
    ci.style,
    ci.size,
    has_custom_screen DESC,
    ci.order_id;