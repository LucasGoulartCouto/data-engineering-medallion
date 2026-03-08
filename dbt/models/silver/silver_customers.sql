{{
  config(
    materialized='incremental',
    schema='silver',
    unique_key='id',
    on_schema_change='append_new_columns'
  )
}}

-- Camada Silver: Clientes limpos e padronizados
-- Data cleaning, standardization, validation

WITH cleaned_customers AS (
    SELECT
        id,
        TRIM(name) AS name,
        LOWER(TRIM(email)) AS email,
        TRIM(country) AS country,
        TRIM(city) AS city,
        created_at,
        COALESCE(is_active, FALSE) AS is_active,
        loaded_at,
        -- Validacoes
        CASE
            WHEN email LIKE '%@%' AND email LIKE '%.%'
            THEN TRUE
            ELSE FALSE
        END AS is_valid_email,
        -- Deduplicacao
        ROW_NUMBER() OVER (
            PARTITION BY id
            ORDER BY loaded_at DESC
        ) AS row_num
    FROM {{ ref('bronze_customers') }}
    WHERE id IS NOT NULL
        AND name IS NOT NULL

    {% if is_incremental() %}
        AND loaded_at > (SELECT COALESCE(MAX(loaded_at), '1900-01-01') FROM {{ this }})
    {% endif %}
)

SELECT
    id,
    name,
    email,
    country,
    city,
    created_at,
    is_active,
    is_valid_email,
    loaded_at,
    CURRENT_TIMESTAMP AS transformed_at
FROM cleaned_customers
WHERE row_num = 1  -- Remove duplicatas
    AND is_valid_email = TRUE
