-- Testa que a receita total no gold_sales_summary bate com a soma das vendas no silver
-- Diferenca aceitavel: 0.01 (arredondamento)
WITH gold_total AS (
    SELECT COALESCE(SUM(total_revenue), 0) AS total
    FROM {{ ref('gold_sales_summary') }}
),
silver_total AS (
    SELECT COALESCE(SUM(amount), 0) AS total
    FROM {{ ref('silver_sales') }}
)
SELECT
    g.total AS gold_revenue,
    s.total AS silver_revenue,
    ABS(g.total - s.total) AS difference
FROM gold_total g, silver_total s
WHERE ABS(g.total - s.total) > 0.01
