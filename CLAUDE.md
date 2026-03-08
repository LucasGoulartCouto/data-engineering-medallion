# CLAUDE.md — Contexto do Projeto

## Objetivo

Projeto de portfólio de engenharia de dados implementando **Medallion Architecture** (Bronze → Silver → Gold) com ferramentas open source rodando localmente via Docker Compose. O repositório serve como demonstração de habilidades para GitHub.

## Stack Técnica

- **Data Warehouse**: PostgreSQL 15 (schemas: bronze, silver, gold, airbyte)
- **Data Lake**: MinIO (S3-compatible)
- **Ingestão**: Airbyte 2.x (roda via `abctl` externo ao compose)
- **Transformação**: DBT 1.7.4 (dbt-postgres)
- **Orquestração**: Apache Airflow 2.8.1 (Python 3.11, LocalExecutor)
- **Observabilidade**: Prometheus 2.48 + Grafana 10.2
- **Containerização**: Docker Compose
- **CI**: GitHub Actions (`.github/workflows/ci.yml`)
- **Linting SQL**: SQLFluff (`.sqlfluff`)
- **Pre-commit hooks**: `.pre-commit-config.yaml`

## Estrutura do Repositório

```
qa_local_repositorio/
├── .claude/                  # Configurações Claude Code
├── .github/workflows/        # CI/CD (GitHub Actions)
├── airflow/
│   ├── config/               # Configurações do Airflow
│   ├── dags/                 # DAGs de orquestração
│   │   ├── bronze_ingestion_dag.py
│   │   ├── silver_transformation_dag.py
│   │   └── gold_aggregation_dag.py
│   ├── logs/                 # Logs do Airflow
│   ├── plugins/              # Plugins customizados
│   └── requirements.txt      # Dependências Python do Airflow
├── airbyte/
│   ├── connections/          # Configurações de conexões Airbyte
│   └── README.md
├── dbt/
│   ├── models/
│   │   ├── bronze/           # Modelos raw (materialized: table)
│   │   ├── silver/           # Modelos limpos (materialized: incremental)
│   │   └── gold/             # Modelos agregados (materialized: incremental)
│   ├── macros/               # Macros reutilizáveis
│   │   ├── create_indexes.sql          # create_post_dbt_indexes()
│   │   └── generate_schema_name.sql    # Naming dinâmico de schemas
│   ├── tests/                # Testes customizados de qualidade
│   ├── snapshots/            # Snapshots (SCD tipo 2)
│   │   ├── snapshot_customer_segments.sql
│   │   └── snapshot_product_performance.sql
│   ├── seeds/                # Dados seed (atualmente vazio)
│   ├── analyses/             # Análises ad-hoc (atualmente vazio)
│   ├── dbt_project.yml       # Configuração do projeto DBT
│   ├── profiles.yml          # Conexão com PostgreSQL
│   └── packages.yml          # Pacotes externos
├── data/raw/                 # Arquivos CSV/JSON de exemplo
├── postgres/init/            # Script de inicialização do banco
├── monitoring/
│   ├── grafana/
│   │   └── provisioning/
│   │       ├── datasources/
│   │       │   └── datasource.yml         # Datasources com UIDs fixos
│   │       └── dashboards/
│   │           ├── dashboard.yml          # Configuração do provider
│   │           └── postgres_performance.json  # Dashboard PostgreSQL (CPU/perf)
│   └── prometheus/
│       └── prometheus.yml                 # Configuração de scrape
├── scripts/                  # Scripts auxiliares (setup, testes, upload)
├── docs/                     # Documentação (arquitetura, setup, troubleshooting)
├── minio/                    # Dados do MinIO
├── docker-compose.yml        # Orquestração de todos os serviços
├── Makefile                  # Comandos úteis (make start, make dbt-run, etc.)
├── QUICKSTART.md             # Guia de início rápido (10 minutos)
├── README.md                 # Documentação principal do projeto
├── arvore_projeto.txt        # Snapshot da estrutura do projeto
├── .env / .env.example       # Variáveis de ambiente
└── gerar_dados.py.py         # Script de geração de dados (typo no nome: duplo .py)
```

## Arquitetura Medallion

### Fluxo de Dados
```
CSV/JSON → MinIO (Data Lake) → Airbyte → PostgreSQL (Bronze) → DBT (Silver) → DBT (Gold) → Analytics
                                                  ↑
                                            Airflow (Orquestração)
```

### Camadas e Tabelas

**Bronze** (schema: `bronze`) — Dados brutos, formato JSONB, imutáveis:
- `raw_sales` / `raw_customers` / `raw_products`
- Colunas padrão Airbyte: `_airbyte_ab_id`, `_airbyte_emitted_at`, `_airbyte_data`

**Silver** (schema: `silver`) — Dados limpos, padronizados, deduplicados:
- `silver_sales` / `silver_customers` / `silver_products`
- Transformações: type casting, limpeza, validação, campos calculados

**Gold** (schema: `gold`) — Métricas de negócio prontas para consumo:
- `gold_sales_summary` — Receita, lucro, margem
- `gold_customer_metrics` — RFM, CLV, segmentação
- `gold_product_performance` — Performance de produtos

## Convenções e Padrões

### DAGs Airflow
- Nomenclatura: `{camada}_{ação}_dag.py` (ex: `bronze_ingestion_dag.py`)
- Schedule: `@daily`
- 3 DAGs sequenciais: bronze → silver → gold

### Modelos DBT
- Projeto: `medallion_dw` (profile: `medallion_dw`)
- Bronze: `bronze_{entidade}.sql` — materialized: **table**
- Silver: `silver_{entidade}.sql` — materialized: **incremental**, on_schema_change: append_new_columns
- Gold: `gold_{metrica}.sql` — materialized: **incremental**, on_schema_change: append_new_columns
- Snapshots: target_schema: gold, strategy: **check** (check_cols em campos de segmentação)
- Seeds: schema: bronze
- Testes: severity: warn
- Cada camada tem seu `schema.yml` com testes e documentação
- Hooks on-run-end: chama `create_post_dbt_indexes()` para indexação automática
- Macros: `create_indexes.sql` (indexação automática) e `generate_schema_name.sql` (naming dinâmico)

### Testes de Qualidade (DBT)
- Testes genéricos: unique, not_null, relationships, accepted_values (nos schema.yml)
- Testes customizados em `tests/`:
  - `assert_gold_revenue_consistency.sql`
  - `assert_no_future_dates_in_sales.sql`
  - `assert_no_negative_profit_in_products.sql`
  - `assert_no_orphan_sales.sql`

### Observabilidade (Grafana)
- Datasources com UIDs fixos (definidos em `monitoring/grafana/provisioning/datasources/datasource.yml`):
  - Prometheus: UID `prometheus`
  - PostgreSQL: UID `postgres-dw`
- Dashboards provisionados automaticamente via arquivos JSON em `monitoring/grafana/provisioning/dashboards/`
- Para adicionar novo dashboard: criar JSON com `"datasource": {"uid": "prometheus"}` e reiniciar Grafana
- Dashboard existente: `postgres_performance.json` — Desempenho e CPU do PostgreSQL (pasta "Data Engineering", refresh 30s)

### SQL
- Usar CTEs em vez de subqueries
- Comentários em blocos complexos
- Indexes criados automaticamente via função `create_post_dbt_indexes()`

### Python
- Versão: 3.11
- Preferir type hints, logging estruturado, docstrings

## Serviços Docker e Acessos

| Serviço          | Container             | Porta  | Credenciais           |
|------------------|-----------------------|--------|-----------------------|
| Airflow Web      | airflow_webserver     | 8080   | admin / admin         |
| PostgreSQL       | postgres_warehouse    | 5432   | Definido no .env      |
| MinIO Console    | minio_datalake        | 9001   | minioadmin / (ver .env) |
| MinIO API        | minio_datalake        | 9000   | —                     |
| Grafana          | grafana               | 3000   | admin / admin         |
| Prometheus       | prometheus            | 9090   | —                     |
| postgres-exporter| postgres-exporter     | 9187 (interno) | —            |
| Airbyte          | (externo via abctl)   | 8000   | Criado no 1º acesso   |

**Redes Docker**: `data_network` (serviços de dados), `monitoring_network` (observabilidade)

## Comandos Úteis (Makefile)

```bash
make start          # Iniciar todos os serviços
make stop           # Parar serviços
make restart        # Reiniciar
make status         # Status dos containers
make logs           # Ver logs
make dbt-run        # Executar todos os modelos DBT
make dbt-test       # Executar testes de qualidade
make dbt-docs       # Gerar documentação DBT
make dbt-compile    # Compilar modelos
make db-connect     # Conectar ao PostgreSQL
make db-reset       # Resetar banco (CUIDADO!)
make clean          # Limpar tudo (CUIDADO!)
make setup          # Setup inicial completo
```

## Variáveis de Ambiente

Configuradas via `.env` (copiado de `.env.example`). Inclui: credenciais PostgreSQL, MinIO, Airflow (Fernet key, executor, SQL alchemy conn), IDs de conexão Airbyte, webhooks de alerta.

## Contexto para Desenvolvimento

- Este é um projeto **didático/portfólio** — priorizar clareza, boas práticas e documentação
- O banco de dados é PostgreSQL local (não Redshift) — evitar sintaxe específica de Redshift
- Airbyte roda externamente via `abctl` (Kubernetes local), não faz parte do docker-compose
- Ao configurar o Destination do Airbyte, o host do PostgreSQL deve ser `host.docker.internal` (Mac/Windows) ou `172.17.0.1` (Linux) — não `postgres`
- Dados de exemplo estão em `data/raw/` (customers, products, sales em CSV/JSON)
- Ao criar novos modelos DBT, seguir o padrão de schema.yml existente com testes e docs
- Ao criar novas DAGs, seguir o padrão das 3 DAGs existentes
- Sempre considerar impacto em performance e adicionar indexes quando relevante
- O `airflow/requirements.txt` instala `apache-airflow-providers-airbyte` para o scheduler/webserver — manter constraint `>=3.3.1,<4.0.0`
- Métricas Airflow para Prometheus requerem `statsd-exporter` adicional (ver comentários em `monitoring/prometheus/prometheus.yml`)