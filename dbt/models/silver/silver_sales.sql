{{
  config(
    materialized='incremental',
    schema='silver',
    unique_key='id',
    on_schema_change='append_new_columns'
  )
}}

-- Camada Silver: Vendas limpas e padronizadas
-- Data cleaning, type casting, null handling, deduplication

WITH cleaned_sales AS (
    SELECT
        id,
        date,
        product_id,
        customer_id,
        quantity,
        amount,
        LOWER(TRIM(status)) AS status,
        loaded_at,
        -- Campos calculados
        CASE
            WHEN quantity > 0 THEN amount / quantity
            ELSE 0
        END AS unit_price,
        -- Flags de qualidade
        CASE WHEN amount > 0 THEN TRUE ELSE FALSE END AS is_valid_amount,
        CASE WHEN quantity > 0 THEN TRUE ELSE FALSE END AS is_valid_quantity,
        -- Ranking para deduplicacao (caso haja duplicatas)
        ROW_NUMBER() OVER (
            PARTITION BY id
            ORDER BY loaded_at DESC
        ) AS row_num
    FROM {{ ref('bronze_sales') }}
    WHERE id IS NOT NULL

    {% if is_incremental() %}
        AND loaded_at > (SELECT COALESCE(MAX(loaded_at), '1900-01-01') FROM {{ this }})
    {% endif %}
)

SELECT
    id,
    date,
    product_id,
    customer_id,
    quantity,
    amount,
    status,
    unit_price,
    is_valid_amount,
    is_valid_quantity,
    loaded_at,
    CURRENT_TIMESTAMP AS transformed_at
FROM cleaned_sales
WHERE row_num = 1  -- Remove duplicatas
    AND is_valid_amount = TRUE
    AND is_valid_quantity = TRUE
    AND status IN ('completed', 'pending', 'cancelled')
