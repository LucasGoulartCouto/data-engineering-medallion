{{
  config(
    materialized='incremental',
    schema='gold',
    unique_key='customer_id',
    on_schema_change='append_new_columns'
  )
}}

-- Camada Gold: Metricas de clientes agregadas
-- Customer Lifetime Value, RFM Analysis, e outras metricas

WITH customer_sales AS (
    SELECT
        s.customer_id,
        c.name AS customer_name,
        c.email AS customer_email,
        c.country,
        c.city,
        c.is_active,
        c.created_at AS customer_since,
        -- Metricas de vendas por cliente
        COUNT(DISTINCT s.id) AS total_orders,
        SUM(s.amount) AS total_spent,
        AVG(s.amount) AS avg_order_value,
        SUM(s.quantity) AS total_items_purchased,
        MIN(s.date) AS first_purchase_date,
        MAX(s.date) AS last_purchase_date,
        -- RFM Metrics
        CURRENT_DATE - MAX(s.date) AS days_since_last_purchase,
        COUNT(DISTINCT s.product_id) AS unique_products_purchased,
        -- Status breakdown
        COUNT(DISTINCT CASE WHEN s.status = 'completed' THEN s.id END) AS completed_orders,
        COUNT(DISTINCT CASE WHEN s.status = 'pending' THEN s.id END) AS pending_orders,
        COUNT(DISTINCT CASE WHEN s.status = 'cancelled' THEN s.id END) AS cancelled_orders
    FROM {{ ref('silver_sales') }} s
    INNER JOIN {{ ref('silver_customers') }} c
        ON s.customer_id = c.id
    GROUP BY
        s.customer_id,
        c.name,
        c.email,
        c.country,
        c.city,
        c.is_active,
        c.created_at
)

SELECT
    customer_id,
    customer_name,
    customer_email,
    country,
    city,
    is_active,
    customer_since,
    total_orders,
    total_spent,
    avg_order_value,
    total_items_purchased,
    first_purchase_date,
    last_purchase_date,
    days_since_last_purchase,
    unique_products_purchased,
    completed_orders,
    pending_orders,
    cancelled_orders,
    -- Customer Lifetime Value (simplificado)
    ROUND(total_spent / NULLIF(total_orders, 0), 2) AS clv_per_order,
    -- Segmentacao basica
    CASE
        WHEN total_spent >= 1000 THEN 'High Value'
        WHEN total_spent >= 500 THEN 'Medium Value'
        ELSE 'Low Value'
    END AS customer_segment,
    -- Status do cliente
    CASE
        WHEN days_since_last_purchase <= 30 THEN 'Active'
        WHEN days_since_last_purchase <= 90 THEN 'At Risk'
        ELSE 'Churned'
    END AS customer_status,
    -- Timestamp
    CURRENT_TIMESTAMP AS created_at
FROM customer_sales
