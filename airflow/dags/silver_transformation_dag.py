"""
DAG: Silver Layer Transformation
Descricao: Executa transformacoes DBT para camada Silver (limpeza e padronizacao)
"""

import logging
import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import PythonOperator
from airflow.providers.postgres.hooks.postgres import PostgresHook
from airflow.operators.trigger_dagrun import TriggerDagRunOperator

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
    "silver_transformation_dag",
    default_args=default_args,
    description="Transformacoes DBT para camada Silver",
    schedule_interval=None,  # Disparada pela DAG Bronze
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["silver", "transformation", "dbt"],
    doc_md="""
    ## Silver Transformation DAG
    Executa modelos DBT para limpeza e padronizacao na camada Silver.

    **Owner**: data_engineering
    **SLA**: 2 horas
    **Depends on**: bronze_ingestion_dag (Disparada automaticamente pela Bronze)
    **Runbook**: docs/troubleshooting.md
    """,
)


def validate_silver_data(**context):
    """Valida se os dados foram transformados corretamente na camada silver."""
    pg_hook = PostgresHook(postgres_conn_id="postgres_default")

    validations = {
        "silver_sales": "SELECT COUNT(*) FROM silver.silver_sales",
        "silver_customers": "SELECT COUNT(*) FROM silver.silver_customers",
        "silver_products": "SELECT COUNT(*) FROM silver.silver_products",
    }

    results = {}
    for table, query in validations.items():
        count = pg_hook.get_first(query)[0]
        results[table] = count
        logger.info(f"Validated {table}: {count} records")

    if all(count > 0 for count in results.values()):
        logger.info("Silver validation successful")
        context["ti"].xcom_push(key="silver_row_counts", value=results)
        return True
    else:
        empty_tables = [t for t, c in results.items() if c == 0]
        raise ValueError(f"Empty Silver tables: {empty_tables}")


# Task 1: Executar modelos DBT da camada Silver (A DAG ja foi disparada pela Bronze)
run_dbt_silver = BashOperator(
    task_id="run_dbt_silver_models",
    bash_command="""
    pip install dbt-postgres==1.7.4 && \
    cd /opt/airflow/dbt && \
    dbt deps && \
    dbt run --select silver --profiles-dir /opt/airflow/dbt --full-refresh
    """,
    dag=dag,
)

# Task 2: Executar testes DBT da camada Silver
test_dbt_silver = BashOperator(
    task_id="test_dbt_silver_models",
    bash_command="""
    pip install dbt-postgres==1.7.4 && \
    cd /opt/airflow/dbt && \
    dbt deps && \
    dbt test --select silver --profiles-dir /opt/airflow/dbt
    """,
    dag=dag,
)

# Task 3: Validar dados transformados
validate_data = PythonOperator(
    task_id="validate_silver_data",
    python_callable=validate_silver_data,
    provide_context=True,
    dag=dag,
)

# Task 4: Gerar documentacao DBT (em paralelo com validacao)
generate_dbt_docs = BashOperator(
    task_id="generate_dbt_documentation",
    bash_command="""
    pip install dbt-postgres==1.7.4 && \
    cd /opt/airflow/dbt && \
    dbt deps && \
    dbt docs generate --profiles-dir /opt/airflow/dbt
    """,
    dag=dag,
)

# Task 5: Log de sucesso
log_success = PythonOperator(
    task_id="log_transformation_success",
    python_callable=lambda: logger.info(
        "Silver transformation completed. "
        "Data available in silver.silver_sales, silver.silver_customers, silver.silver_products. "
        "Next: gold_aggregation_dag"
    ),
    dag=dag,
)

# Task 6: NOVA TASK - Disparar a DAG Gold
trigger_gold = TriggerDagRunOperator(
    task_id="trigger_gold_dag",
    trigger_dag_id="gold_aggregation_dag", # Tem de ser exatamente o nome da DAG Gold
    wait_for_completion=False,
    dag=dag,
)

# Dependencias da Silver
run_dbt_silver >> test_dbt_silver
test_dbt_silver >> [validate_data, generate_dbt_docs]
[validate_data, generate_dbt_docs] >> log_success >> trigger_gold