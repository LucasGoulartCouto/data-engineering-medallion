-- Testa que todas as vendas referenciam clientes e produtos validos
SELECT
    s.id,
    s.customer_id,
    s.product_id
FROM {{ ref('silver_sales') }} s
LEFT JOIN {{ ref('silver_customers') }} c ON s.customer_id = c.id
LEFT JOIN {{ ref('silver_products') }} p ON s.product_id = p.id
WHERE c.id IS NULL
   OR p.id IS NULL
