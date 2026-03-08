"""
DAG: Bronze Layer Ingestion
Descricao: Orquestra a ingestao de dados brutos via Airbyte para a camada Bronze
"""

import logging
import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.trigger_dagrun import TriggerDagRunOperator
from airflow.providers.airbyte.operators.airbyte import AirbyteTriggerSyncOperator
from airflow.providers.postgres.hooks.postgres import PostgresHook
from airflow.providers.postgres.operators.postgres import PostgresOperator

logger = logging.getLogger(__name__)

ALERT_EMAIL = os.getenv("AIRFLOW_ALERT_EMAIL", "")
SLACK_WEBHOOK = os.getenv("AIRFLOW_SLACK_WEBHOOK_URL", "")
AIRBYTE_CONNECTION_ID = os.getenv("AIRBYTE_CONNECTION_ID", "")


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
    "bronze_ingestion_dag",
    default_args=default_args,
    description="Ingestao de dados para camada Bronze via Airbyte",
    schedule_interval="@daily",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["bronze", "ingestion", "airbyte"],
    doc_md="""
    ## Bronze Ingestion DAG
    Orquestra a ingestao de dados brutos para a camada Bronze.

    **Owner**: data_engineering
    **SLA**: 2 horas
    **Runbook**: docs/troubleshooting.md
    """,
)


def validate_bronze_data(**context):
    """Valida se os dados foram ingeridos corretamente na camada bronze."""
    pg_hook = PostgresHook(postgres_conn_id="postgres_default")

    validations = {
        "raw_sales": "SELECT COUNT(*) FROM bronze.raw_sales",
        "raw_customers": "SELECT COUNT(*) FROM bronze.raw_customers",
        "raw_products": "SELECT COUNT(*) FROM bronze.raw_products",
    }

    results = {}
    for table, query in validations.items():
        count = pg_hook.get_first(query)[0]
        results[table] = count
        logger.info(f"Validated {table}: {count} records")

    if all(count > 0 for count in results.values()):
        logger.info("Bronze validation successful - all tables have data")
        context["ti"].xcom_push(key="bronze_row_counts", value=results)
        return True
    else:
        empty_tables = [t for t, c in results.items() if c == 0]
        raise ValueError(f"Empty tables found: {empty_tables}")


# Task 1: Limpar dados antigos (idempotente por execution_date)
clear_bronze_data = PostgresOperator(
    task_id="clear_bronze_data",
    postgres_conn_id="postgres_default",
    sql="""
        -- Placeholder: implementar limpeza idempotente por data quando necessario
        -- DELETE FROM bronze.raw_sales WHERE _airbyte_emitted_at::date = '{{ ds }}';
        -- DELETE FROM bronze.raw_customers WHERE _airbyte_emitted_at::date = '{{ ds }}';
        -- DELETE FROM bronze.raw_products WHERE _airbyte_emitted_at::date = '{{ ds }}';
        SELECT 1;
    """,
    dag=dag,
)

# Task 2: Trigger Airbyte Sync (v2.x via abctl)
# Requisitos:
#   1. Airbyte rodando via abctl (http://localhost:8000)
#   2. Source/Destination/Connection configurados no Airbyte UI
#   3. Airflow Connection "airbyte_default" configurada (Admin > Connections):
#      - Conn Type: HTTP | Host: localhost | Port: 8000
#   4. Variavel de ambiente AIRBYTE_CONNECTION_ID definida no .env
#      com o ID da conexao do Airbyte (visivel na URL do Airbyte UI)
if AIRBYTE_CONNECTION_ID:
    trigger_airbyte_sync = AirbyteTriggerSyncOperator(
        task_id="trigger_airbyte_sync",
        airbyte_conn_id="airbyte_default",
        connection_id=AIRBYTE_CONNECTION_ID,
        asynchronous=False,
        timeout=3600,
        wait_seconds=3,
        dag=dag,
    )
else:
    trigger_airbyte_sync = PythonOperator(
        task_id="trigger_airbyte_sync",
        python_callable=lambda: (_ for _ in ()).throw(
            ValueError(
                "AIRBYTE_CONNECTION_ID nao definido. "
                "Configure a variavel no .env com o ID da conexao do Airbyte. "
                "Veja: airbyte/README.md"
            )
        ),
        dag=dag,
    )

# Task 3: Validar dados ingeridos
validate_data = PythonOperator(
    task_id="validate_bronze_data",
    python_callable=validate_bronze_data,
    provide_context=True,
    dag=dag,
)

# Task 4: Log de sucesso
log_success = PythonOperator(
    task_id="log_ingestion_success",
    python_callable=lambda: logger.info(
        "Bronze ingestion completed. "
        "Next: silver_transformation_dag will process the data."
    ),
    dag=dag,
)

# Task 5: NOVA TASK - Disparar a DAG Silver
trigger_silver = TriggerDagRunOperator(
    task_id="trigger_silver_dag",
    trigger_dag_id="silver_transformation_dag",
    wait_for_completion=False,
    dag=dag,
)

# Definir dependencias
clear_bronze_data >> trigger_airbyte_sync >> validate_data >> log_success >> trigger_silver