{{
  config(
    materialized='incremental',
    schema='silver',
    unique_key='id',
    on_schema_change='append_new_columns'
  )
}}

-- Camada Silver: Produtos limpos e padronizados
-- Data cleaning, calculated fields, validation

WITH cleaned_products AS (
    SELECT
        id,
        TRIM(name) AS name,
        TRIM(category) AS category,
        TRIM(subcategory) AS subcategory,
        price,
        cost,
        TRIM(supplier) AS supplier,
        stock_quantity,
        COALESCE(is_available, FALSE) AS is_available,
        created_at,
        loaded_at,
        -- Campos calculados
        price - cost AS profit_margin,
        CASE
            WHEN cost > 0 THEN ROUND(((price - cost) / cost) * 100, 2)
            ELSE 0
        END AS profit_margin_percentage,
        -- Validacoes
        CASE WHEN price > 0 THEN TRUE ELSE FALSE END AS is_valid_price,
        CASE WHEN cost >= 0 THEN TRUE ELSE FALSE END AS is_valid_cost,
        -- Deduplicacao
        ROW_NUMBER() OVER (
            PARTITION BY id
            ORDER BY loaded_at DESC
        ) AS row_num
    FROM {{ ref('bronze_products') }}
    WHERE id IS NOT NULL
        AND name IS NOT NULL

    {% if is_incremental() %}
        AND loaded_at > (SELECT COALESCE(MAX(loaded_at), '1900-01-01') FROM {{ this }})
    {% endif %}
)

SELECT
    id,
    name,
    category,
    subcategory,
    price,
    cost,
    profit_margin,
    profit_margin_percentage,
    supplier,
    stock_quantity,
    is_available,
    is_valid_price,
    is_valid_cost,
    created_at,
    loaded_at,
    CURRENT_TIMESTAMP AS transformed_at
FROM cleaned_products
WHERE row_num = 1  -- Remove duplicatas
    AND is_valid_price = TRUE
    AND is_valid_cost = TRUE
