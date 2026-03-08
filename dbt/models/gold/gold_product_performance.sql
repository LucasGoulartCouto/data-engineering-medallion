{{
  config(
    materialized='incremental',
    schema='gold',
    unique_key='product_id',
    on_schema_change='append_new_columns'
  )
}}

-- Camada Gold: Performance de produtos
-- Analise de vendas, estoque e rentabilidade por produto

WITH product_sales AS (
    SELECT
        p.id AS product_id,
        p.name AS product_name,
        p.category,
        p.subcategory,
        p.price,
        p.cost,
        p.profit_margin,
        p.profit_margin_percentage,
        p.supplier,
        p.stock_quantity,
        p.is_available,
        -- Metricas de vendas
        COUNT(DISTINCT s.id) AS total_orders,
        COUNT(DISTINCT s.customer_id) AS unique_customers,
        SUM(s.quantity) AS total_quantity_sold,
        SUM(s.amount) AS total_revenue,
        SUM(s.quantity * p.cost) AS total_cost,
        SUM(s.amount) - SUM(s.quantity * p.cost) AS total_profit,
        AVG(s.quantity) AS avg_quantity_per_order,
        -- Performance temporal
        MIN(s.date) AS first_sale_date,
        MAX(s.date) AS last_sale_date
    FROM {{ ref('silver_products') }} p
    LEFT JOIN {{ ref('silver_sales') }} s
        ON p.id = s.product_id
        AND s.status = 'completed'
    GROUP BY
        p.id,
        p.name,
        p.category,
        p.subcategory,
        p.price,
        p.cost,
        p.profit_margin,
        p.profit_margin_percentage,
        p.supplier,
        p.stock_quantity,
        p.is_available
)

SELECT
    product_id,
    product_name,
    category,
    subcategory,
    price,
    cost,
    profit_margin,
    profit_margin_percentage,
    supplier,
    stock_quantity,
    is_available,
    total_orders,
    unique_customers,
    total_quantity_sold,
    total_revenue,
    total_cost,
    total_profit,
    avg_quantity_per_order,
    first_sale_date,
    last_sale_date,
    -- Metricas calculadas
    CASE
        WHEN total_quantity_sold > 0
        THEN ROUND(total_revenue / total_quantity_sold, 2)
        ELSE 0
    END AS avg_selling_price,
    CASE
        WHEN stock_quantity > 0 AND total_quantity_sold > 0
        THEN ROUND(stock_quantity::DECIMAL / total_quantity_sold, 2)
        ELSE 0
    END AS stock_turnover_ratio,
    -- Segmentacao de produtos
    CASE
        WHEN total_revenue >= 5000 THEN 'Best Seller'
        WHEN total_revenue >= 2000 THEN 'Good Performer'
        WHEN total_revenue > 0 THEN 'Low Performer'
        ELSE 'No Sales'
    END AS product_segment,
    -- Status de estoque
    CASE
        WHEN stock_quantity = 0 THEN 'Out of Stock'
        WHEN stock_quantity <= 50 THEN 'Low Stock'
        WHEN stock_quantity <= 150 THEN 'Normal Stock'
        ELSE 'High Stock'
    END AS stock_status,
    -- Timestamp
    CURRENT_TIMESTAMP AS created_at
FROM product_sales
ORDER BY total_revenue DESC
