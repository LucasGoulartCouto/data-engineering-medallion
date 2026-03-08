{#
  Snapshot: snapshot_product_performance
  Type: SCD Tipo 2 (Slowly Changing Dimension)
  Source: gold.gold_product_performance
  Target Schema: gold
  Strategy: check — registra nova versão quando qualquer coluna monitorada muda
  Monitored Cols: product_segment, stock_status, total_revenue, stock_quantity
  Purpose: Rastreia mudanças de performance e estoque de produtos ao longo do tempo.
           Permite análise histórica de como produtos migraram entre segmentos
           (ex: Low Performer → Best Seller) ou mudaram de status de estoque.
  Unique Key: product_id
#}
{% snapshot snapshot_product_performance %}

{{
    config(
        target_schema='gold',
        unique_key='product_id',
        strategy='check',
        check_cols=['product_segment', 'stock_status', 'total_revenue', 'stock_quantity'],
        invalidate_hard_deletes=True
    )
}}

SELECT
    product_id,
    product_name,
    category,
    price,
    cost,
    total_orders,
    total_quantity_sold,
    total_revenue,
    total_profit,
    stock_quantity,
    product_segment,
    stock_status,
    stock_turnover_ratio,
    created_at
FROM {{ ref('gold_product_performance') }}

{% endsnapshot %}
