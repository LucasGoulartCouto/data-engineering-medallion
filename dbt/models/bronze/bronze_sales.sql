{{
  config(
    materialized='table',
    schema='bronze'
  )
}}

-- Model: bronze_sales
-- Layer: Bronze — dados brutos extraídos pelo Airbyte 2.x (Typing and Deduping nativo)
-- Source: bronze.raw_sales (CSV via MinIO → Airbyte)
-- Materialization: table (recriada a cada execução)
-- Description: Extrai e faz type-casting básico dos dados brutos de vendas,
--              preservando os metadados do Airbyte para rastreabilidade.

SELECT
    _airbyte_raw_id,
    _airbyte_extracted_at,
    id::INTEGER AS id,
    date::DATE AS date,
    product_id::INTEGER AS product_id,
    customer_id::INTEGER AS customer_id,
    quantity::INTEGER AS quantity,
    amount::DECIMAL(10, 2) AS amount,
    status::VARCHAR AS status,
    CURRENT_TIMESTAMP AS loaded_at
FROM {{ source('bronze', 'raw_sales') }}