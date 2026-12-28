TRUNCATE TABLE clean_orders, clean_order_items RESTART IDENTITY CASCADE;

INSERT INTO clean_orders (
    order_id,
    track_id,
    order_timestamp,
    student_id,
    full_name,
    phone,
    total_price,
    slip_url,
    slip_ref_id,
    ocr_amount,
    payment_status,
    pickup_status,
    email,
    delivery_method,
    shipping_address,
    remark,
    items_json,
)
SELECT DISTINCT ON (TRIM(order_id))
    TRIM(order_id)                                                  AS order_id,
    NULLIF(TRIM(track_id), '')                                      AS track_id,
    NULLIF(TRIM(timestamp), '')::TIMESTAMP                          AS order_timestamp,
    NULLIF(TRIM(student_id), '')                                    AS student_id,
    TRIM(full_name)                                                 AS full_name,
    NULLIF(REGEXP_REPLACE(phone, '[^0-9]', '', 'g'), '')            AS phone,
    COALESCE(NULLIF(TRIM(total_price), ''), '0')::NUMERIC(10, 2)    AS total_price,
    NULLIF(TRIM(slip_url), '')                                      AS slip_url,
    NULLIF(TRIM(slip_ref_id), '')                                   AS slip_ref_id,
    NULLIF(TRIM(ocr_amount), '')::NUMERIC(10, 2)                    AS ocr_amount,
    COALESCE(UPPER(NULLIF(TRIM(payment_status), '')), 'UNKNOWN')    AS payment_status,
    COALESCE(UPPER(NULLIF(TRIM(pickup_status), '')), 'UNKNOWN')     AS pickup_status,
    LOWER(NULLIF(TRIM(email), ''))                                  AS email,
    LOWER(NULLIF(TRIM(delivery_method), ''))                        AS delivery_method,
    NULLIF(NULLIF(TRIM(shipping_address), ''), '-')                 AS shipping_address,
    NULLIF(NULLIF(TRIM(remark), ''), '-')                           AS remark,
    NULLIF(TRIM(items_json), '')::JSONB                             AS items_json
FROM raw_orders
WHERE TRIM(order_id) <> ''
ORDER BY TRIM(order_id), ingested_at DESC;

INSERT INTO clean_order_items (
    order_id,
    style,
    size,
    custom_name,
    custom_number,
    qty
)
SELECT
    co.order_id,
    TRIM(item ->> 'style')                              AS style,
    UPPER(TRIM(item ->> 'size'))                        AS size,
    NULLIF(TRIM(item ->> 'name'), '')                   AS custom_name,
    NULLIF(TRIM(item ->> 'number'), '')                 AS custom_number,
    COALESCE(NULLIF(item ->> 'qty', ''), '1')::INTEGER  AS qty
FROM clean_orders co
CROSS JOIN LATERAL jsonb_array_elements(co.items_json) AS item
WHERE co.items_json IS NOT NULL AND jsonb_typeof(co.items_json) = 'array';