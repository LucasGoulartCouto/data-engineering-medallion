"""
DAG: Gold Layer Aggregation
Descricao: Executa transformacoes DBT para camada Gold (agregacoes e metricas de negocio)
"""

import logging
import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import PythonOperator
from airflow.providers.postgres.hooks.postgres import PostgresHook

logger = logging.getLogger(__name__)

ALERT_EMAIL = os.getenv("AIRFLOW_ALERT_EMAIL", "")
SLACK_WEBHOOK = os.getenv("AIRFLOW_SLACK_WEBHOOK_URL", "")


def on_failure_callback(context):
    """Callback executado quando uma task falha."""
    dag_id = context["task_instance"].dag_id
    task_id = context["task_instance"].task_id
    execution_date = context["execution_date"]
    log_url = context["task_instance"].log_url

    error_msg = (
        f"DAG FAILED: {dag_id}\n"
        f"Task: {task_id}\n"
        f"Execution Date: {execution_date}\n"
        f"Log: {log_url}"
    )
    logger.error(error_msg)

    if SLACK_WEBHOOK:
        try:
            import requests

            requests.post(SLACK_WEBHOOK, json={"text": f":red_circle: {error_msg}"}, timeout=10)
        except Exception as e:
            logger.warning(f"Failed to send Slack alert: {e}")


default_args = {
    "owner": "data_engineering",
    "depends_on_past": False,
    "email": [ALERT_EMAIL] if ALERT_EMAIL else [],
    "email_on_failure": bool(ALERT_EMAIL),
    "email_on_retry": False,
    "retries": 3,
    "retry_delay": timedelta(minutes=5),
    "retry_exponential_backoff": True,
    "max_retry_delay": timedelta(minutes=30),
    "execution_timeout": timedelta(hours=2),
    "on_failure_callback": on_failure_callback,
}

dag = DAG(
    "gold_aggregation_dag",
    default_args=default_args,
    description="Agregacoes DBT para camada Gold",
    schedule_interval=None, # Alterado para None: Esta DAG e exclusivamente disparada pela Silver
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["gold", "aggregation", "dbt", "analytics"],
    doc_md="""
    ## Gold Aggregation DAG
    Executa modelos DBT para agregacoes e metricas de negocio na camada Gold.

    **Owner**: data_engineering
    **SLA**: 2 horas
    **Depends on**: silver_transformation_dag (Disparada automaticamente)
    **Runbook**: docs/troubleshooting.md
    """,
)


def validate_gold_data(**context):
    """Valida se as agregacoes foram criadas corretamente na camada gold."""
    pg_hook = PostgresHook(postgres_conn_id="postgres_default")

    validations = {
        "gold_sales_summary": "SELECT COUNT(*) FROM gold.gold_sales_summary",
        "gold_customer_metrics": "SELECT COUNT(*) FROM gold.gold_customer_metrics",
        "gold_product_performance": "SELECT COUNT(*) FROM gold.gold_product_performance",
    }

    results = {}
    for table, query in validations.items():
        count = pg_hook.get_first(query)[0]
        results[table] = count
        logger.info(f"Validated {table}: {count} records")

    if all(count > 0 for count in results.values()):
        logger.info("Gold validation successful")
        context["ti"].xcom_push(key="gold_row_counts", value=results)
        return True
    else:
        empty_tables = [t for t, c in results.items() if c == 0]
        raise ValueError(f"Empty Gold tables: {empty_tables}")


def print_business_metrics(**context):
    """Imprime metricas de negocio da camada Gold."""
    pg_hook = PostgresHook(postgres_conn_id="postgres_default")

    logger.info("=" * 50)
    logger.info("BUSINESS METRICS - GOLD LAYER")
    logger.info("=" * 50)

    sales_query = """
        SELECT
            COALESCE(SUM(total_revenue), 0) as total_revenue,
            COALESCE(SUM(total_profit), 0) as total_profit,
            COALESCE(AVG(profit_margin_percentage), 0) as avg_margin
        FROM gold.gold_sales_summary
        WHERE status = 'completed'
    """
    sales_metrics = pg_hook.get_first(sales_query)
    logger.info(f"Total Revenue: ${sales_metrics[0]:,.2f}")
    logger.info(f"Total Profit: ${sales_metrics[1]:,.2f}")
    logger.info(f"Avg Margin: {sales_metrics[2]:.2f}%%")

    customer_query = """
        SELECT
            COUNT(*) as total_customers,
            COUNT(CASE WHEN customer_status = 'Active' THEN 1 END) as active_customers,
            COALESCE(AVG(total_spent), 0) as avg_clv
        FROM gold.gold_customer_metrics
    """
    customer_metrics = pg_hook.get_first(customer_query)
    logger.info(f"Total Customers: {customer_metrics[0]}")
    logger.info(f"Active Customers: {customer_metrics[1]}")
    logger.info(f"Avg CLV: ${customer_metrics[2]:,.2f}")

    top_products_query = """
        SELECT product_name, COALESCE(total_revenue, 0)
        FROM gold.gold_product_performance
        ORDER BY total_revenue DESC NULLS LAST
        LIMIT 5
    """
    logger.info("TOP 5 Products:")
    for idx, (name, revenue) in enumerate(pg_hook.get_records(top_products_query), 1):
        logger.info(f"  {idx}. {name}: ${revenue:,.2f}")


# Task 1: Executar modelos DBT da camada Gold (DAG disparada pela Silver)
run_dbt_gold = BashOperator(
    task_id="run_dbt_gold_models",
    bash_command="""
    pip install dbt-postgres==1.7.4 && \
    cd /opt/airflow/dbt && \
    dbt deps && \
    dbt run --select gold --profiles-dir /opt/airflow/dbt --full-refresh
    """,
    dag=dag,
)

# Task 2: Executar testes DBT da camada Gold
test_dbt_gold = BashOperator(
    task_id="test_dbt_gold_models",
    bash_command="""
    pip install dbt-postgres==1.7.4 && \
    cd /opt/airflow/dbt && \
    dbt deps && \
    dbt test --select gold --profiles-dir /opt/airflow/dbt
    """,
    dag=dag,
)

# Task 3: Validar agregacoes
validate_data = PythonOperator(
    task_id="validate_gold_data",
    python_callable=validate_gold_data,
    provide_context=True,
    dag=dag,
)

# Task 4: Imprimir metricas de negocio
show_metrics = PythonOperator(
    task_id="print_business_metrics",
    python_callable=print_business_metrics,
    provide_context=True,
    dag=dag,
)

# Task 5: Atualizar snapshots (SCD Type 2)
update_snapshots = BashOperator(
    task_id="update_dbt_snapshots",
    bash_command="""
    pip install dbt-postgres==1.7.4 && \
    cd /opt/airflow/dbt && \
    dbt deps && \
    dbt snapshot --profiles-dir /opt/airflow/dbt || true
    """,
    dag=dag,
)

# Task 6: Log de sucesso
log_success = PythonOperator(
    task_id="log_aggregation_success",
    python_callable=lambda: logger.info(
        "Gold aggregation completed. "
        "Pipeline complete: Bronze -> Silver -> Gold. "
        "Analytics data available in gold schema."
    ),
    dag=dag,
)

# Dependencias (comecando direto pelo run_dbt_gold)
run_dbt_gold >> test_dbt_gold >> validate_data >> show_metrics >> update_snapshots >> log_success