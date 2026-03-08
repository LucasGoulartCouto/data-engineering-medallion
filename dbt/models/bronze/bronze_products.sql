{{
  config(
    materialized='table',
    schema='bronze'
  )
}}

-- Model: bronze_products
-- Layer: Bronze — dados brutos extraídos pelo Airbyte 2.x (Typing and Deduping nativo)
-- Source: bronze.raw_products (CSV via MinIO → Airbyte)
-- Materialization: table (recriada a cada execução)
-- Description: Extrai e faz type-casting básico dos dados brutos de produtos,
--              incluindo preço, custo, estoque e disponibilidade.

SELECT
    _airbyte_raw_id,
    _airbyte_extracted_at,
    id::INTEGER AS id,
    name::VARCHAR AS name,
    category::VARCHAR AS category,
    subcategory::VARCHAR AS subcategory,
    price::DECIMAL(10,2) AS price,
    cost::DECIMAL(10,2) AS cost,
    supplier::VARCHAR AS supplier,
    stock_quantity::INTEGER AS stock_quantity,
    is_available::BOOLEAN AS is_available,
    created_at::TIMESTAMP AS created_at,
    CURRENT_TIMESTAMP AS loaded_at
FROM {{ source('bronze', 'raw_products') }}