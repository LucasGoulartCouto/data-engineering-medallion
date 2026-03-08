# Airbyte - Data Ingestion (v2.x via abctl)

Airbyte e responsavel pela ingestao de dados de fontes externas para a camada Bronze do data warehouse.

## Mudanca de Arquitetura

A partir da versao 1.0, o Airbyte descontinuou o deploy via Docker Compose.
Agora utiliza o **abctl** (CLI proprio) que roda um Kubernetes local via Docker Desktop.

| Versao Anterior | Versao Atual |
|----------------|--------------|
| 0.50.33 | 2.x (latest) |
| Docker Compose (4 containers) | abctl (Kubernetes local) |
| Integrado ao docker-compose.yml | Deploy separado |

## Requisitos

- Docker Desktop rodando
- 4+ CPUs e 8 GB de RAM (recomendado)
- 2 CPUs e 8 GB de RAM (modo low-resource)

## Instalacao Rapida

```bash
# Script automatizado
bash scripts/setup_airbyte.sh

# Ou manualmente:
# Linux/Mac
curl -LsfS https://get.airbyte.com | bash -
abctl local install

# Mac (Homebrew)
brew tap airbytehq/tap
brew install abctl
abctl local install

# Windows
winget install airbytehq.abctl
abctl local install
```

## Acesso

- **URL**: http://localhost:8000
- **Usuario**: airbyte
- **Senha**: (definida no setup ou via `abctl local credentials`)

## Conectando ao PostgreSQL do Projeto

O Airbyte roda em seu proprio cluster Kubernetes, entao para acessar o PostgreSQL
do docker-compose voce precisa usar o hostname especial:

| OS | Host |
|----|------|
| **Mac/Windows** | `host.docker.internal` |
| **Linux** | `172.17.0.1` (bridge IP) |

### Configuracao do Destination PostgreSQL

1. Destinations > New Destination > **Postgres**
2. Preencha:
   - **Host**: `host.docker.internal`
   - **Port**: `5432`
   - **Database**: `datawarehouse`
   - **Default Schema**: `bronze`
   - **Username**: `dataeng`
   - **Password**: (ver arquivo .env)
   - **SSL Mode**: disable
3. Test & Save

### Configuracao das Sources (arquivos de dados)

#### Source 1: Sales (CSV)

1. Sources > New Source > **File**
2. Config:
   - **URL**: `http://host.docker.internal:9000/raw-data/sales.csv`
   - **Format**: CSV
   - **Provider**: HTTP/HTTPS
3. Test & Save

#### Source 2: Customers (CSV)

1. Sources > New Source > **File**
2. Config:
   - **URL**: `http://host.docker.internal:9000/raw-data/customers.csv`
   - **Format**: CSV

#### Source 3: Products (JSON)

1. Sources > New Source > **File**
2. Config:
   - **URL**: `http://host.docker.internal:9000/raw-data/products.json`
   - **Format**: JSON

### Configuracao das Connections

Para cada par Source/Destination:

1. Connections > New Connection
2. Selecione Source e Destination
3. Config:
   - **Sync Schedule**: Manual
   - **Destination Namespace**: Custom > `bronze`
   - **Sync Mode**: Full Refresh - Overwrite
4. Save & Sync

## Integracao com Airflow

O DAG `bronze_ingestion_dag` pode triggar syncs do Airbyte via API.
Apos configurar as conexoes no Airbyte, substitua o placeholder no DAG pelo
`AirbyteTriggerSyncOperator` com o `connection_id` correto.

```python
from airflow.providers.airbyte.operators.airbyte import AirbyteTriggerSyncOperator

trigger_sync = AirbyteTriggerSyncOperator(
    task_id="trigger_airbyte_sync",
    airbyte_conn_id="airbyte_default",
    connection_id="<seu-connection-id>",
    asynchronous=False,
    timeout=3600,
    wait_seconds=3,
)
```

Configure a connection do Airflow:
- **Conn Id**: `airbyte_default`
- **Conn Type**: HTTP
- **Host**: `localhost`
- **Port**: `8000`

## Comandos Uteis

```bash
# Status do Airbyte
abctl local status

# Ver/alterar credenciais
abctl local credentials
abctl local credentials --password NovaSenha123

# Parar Airbyte
abctl local uninstall

# Reinstalar
abctl local install --low-resource-mode
```

## Estrutura de Dados no Bronze

O Airbyte cria tabelas com a seguinte estrutura padrao:

```sql
CREATE TABLE bronze.raw_sales (
    _airbyte_ab_id VARCHAR(256),       -- ID unico do Airbyte
    _airbyte_emitted_at TIMESTAMP,     -- Timestamp de ingestao
    _airbyte_data JSONB                -- Dados brutos em JSON
);
```

## Troubleshooting

### Airbyte nao inicia

```bash
# Verificar Docker Desktop
docker info

# Verificar status
abctl local status

# Reinstalar
abctl local uninstall
abctl local install --low-resource-mode
```

### Nao conecta ao PostgreSQL

- Verifique se o PostgreSQL esta rodando: `make status`
- Use `host.docker.internal` (nao `localhost` ou `postgres`)
- Verifique se a porta 5432 esta bindada a 127.0.0.1

### Sync falha

- Verifique logs no UI do Airbyte (Connection > Logs)
- Confirme que os arquivos existem no MinIO: `python scripts/upload_to_minio.py`
- Verifique credenciais no .env

## Recursos

- [Airbyte Docs](https://docs.airbyte.com/)
- [abctl Reference](https://docs.airbyte.com/platform/using-airbyte/getting-started/oss-quickstart)
- [Connectors Catalog](https://docs.airbyte.com/integrations/) (600+ conectores)
- [Release Notes v2.0](https://docs.airbyte.com/release_notes/v-2.0)
