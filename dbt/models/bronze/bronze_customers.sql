{{
  config(
    materialized='table',
    schema='bronze'
  )
}}

-- Model: bronze_customers
-- Layer: Bronze — dados brutos extraídos pelo Airbyte 2.x (Typing and Deduping nativo)
-- Source: bronze.raw_customers (CSV via MinIO → Airbyte)
-- Materialization: table (recriada a cada execução)
-- Description: Extrai e faz type-casting básico dos dados brutos de clientes,
--              preservando os metadados do Airbyte para rastreabilidade.

SELECT
    _airbyte_raw_id,
    _airbyte_extracted_at,
    id::INTEGER AS id,
    name::VARCHAR AS name,
    email::VARCHAR AS email,
    country::VARCHAR AS country,
    city::VARCHAR AS city,
    created_at::TIMESTAMP AS created_at,
    is_active::BOOLEAN AS is_active,
    CURRENT_TIMESTAMP AS loaded_at
FROM {{ source('bronze', 'raw_customers') }}