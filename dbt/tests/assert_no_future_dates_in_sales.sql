-- Testa que nao existem datas futuras nas vendas
SELECT
    id,
    date
FROM {{ ref('silver_sales') }}
WHERE date > CURRENT_DATE
