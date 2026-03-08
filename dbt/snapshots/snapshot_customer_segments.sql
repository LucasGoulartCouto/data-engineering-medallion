{#
  Snapshot: snapshot_customer_segments
  Type: SCD Tipo 2 (Slowly Changing Dimension)
  Source: gold.gold_customer_metrics
  Target Schema: gold
  Strategy: check — registra nova versão quando qualquer coluna monitorada muda
  Monitored Cols: customer_segment, customer_status, total_spent, total_orders
  Purpose: Rastreia mudanças de segmentação e comportamento de clientes ao longo do tempo.
           Permite análise histórica de como clientes migraram entre segmentos
           (ex: Low Value → High Value) ou mudaram de status (Active → Churned).
  Unique Key: customer_id
#}
{% snapshot snapshot_customer_segments %}

{{
    config(
        target_schema='gold',
        unique_key='customer_id',
        strategy='check',
        check_cols=['customer_segment', 'customer_status', 'total_spent', 'total_orders'],
        invalidate_hard_deletes=True
    )
}}

SELECT
    customer_id,
    customer_name,
    customer_email,
    country,
    total_orders,
    total_spent,
    avg_order_value,
    days_since_last_purchase,
    customer_segment,
    customer_status,
    clv_per_order,
    created_at
FROM {{ ref('gold_customer_metrics') }}

{% endsnapshot %}
