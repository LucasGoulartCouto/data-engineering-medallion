{{
  config(
    materialized='incremental',
    schema='gold',
    unique_key=['date', 'product_id', 'status'],
    on_schema_change='append_new_columns'
  )
}}

-- Camada Gold: Sumario de vendas agregado por dia, produto e status
-- Metricas de negocio prontas para consumo

SELECT
    s.date,
    s.product_id,
    p.name AS product_name,
    p.category AS product_category,
    p.subcategory AS product_subcategory,
    s.status,
    -- Metricas de vendas
    COUNT(DISTINCT s.id) AS total_orders,
    COUNT(DISTINCT s.customer_id) AS unique_customers,
    SUM(s.quantity) AS total_quantity_sold,
    SUM(s.amount) AS total_revenue,
    AVG(s.amount) AS avg_order_value,
    AVG(s.quantity) AS avg_quantity_per_order,
    MIN(s.amount) AS min_order_value,
    MAX(s.amount) AS max_order_value,
    -- Metricas de margem (usando dados de produto)
    SUM(s.quantity * p.cost) AS total_cost,
    SUM(s.amount) - SUM(s.quantity * p.cost) AS total_profit,
    CASE
        WHEN SUM(s.quantity * p.cost) > 0
        THEN ROUND(
            ((SUM(s.amount) - SUM(s.quantity * p.cost)) / SUM(s.quantity * p.cost)) * 100,
            2
        )
        ELSE 0
    END AS profit_margin_percentage,
    -- Timestamp
    CURRENT_TIMESTAMP AS created_at
FROM {{ ref('silver_sales') }} s
INNER JOIN {{ ref('silver_products') }} p
    ON s.product_id = p.id

{% if is_incremental() %}
WHERE s.transformed_at > (SELECT COALESCE(MAX(created_at), '1900-01-01') FROM {{ this }})
{% endif %}

GROUP BY
    s.date,
    s.product_id,
    p.name,
    p.category,
    p.subcategory,
    s.status
