-- Testa que nao existem margens de lucro negativas nos produtos
SELECT
    id,
    name,
    price,
    cost,
    profit_margin
FROM {{ ref('silver_products') }}
WHERE profit_margin < 0
