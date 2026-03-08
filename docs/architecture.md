# Arquitetura do Projeto

## Visão Geral

Este projeto implementa uma arquitetura moderna de engenharia de dados usando o padrão **Medallion Architecture** (Bronze, Silver, Gold) com ferramentas open source executadas localmente via Docker.

## Diagrama de Arquitetura

```
┌─────────────────────────────────────────────────────────────────────┐
│                         DATA SOURCES                                 │
│                    (CSV Files, JSON Files)                           │
└────────────────────────────┬────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│                          MinIO (S3)                                  │
│                     Data Lake - Raw Storage                          │
│                  Buckets: raw-data, processed-data                   │
└────────────────────────────┬────────────────────────────────────────┘
                             │
                             ▼ Ingestão
                      ┌──────────────┐
                      │   Airbyte    │
                      │  (Connector)  │
                      └──────┬───────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     PostgreSQL - Data Warehouse                      │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐              │
│  │ BRONZE       │  │ SILVER       │  │ GOLD         │              │
│  │ (Raw Data)   │→ │ (Cleaned)    │→ │ (Aggregated) │              │
│  │              │  │              │  │              │              │
│  │ raw_sales    │  │ silver_sales │  │ sales_summary│              │
│  │ raw_customers│  │ silver_...   │  │ customer_... │              │
│  │ raw_products │  │ silver_...   │  │ product_...  │              │
│  └──────────────┘  └──────────────┘  └──────────────┘              │
└─────────────────────────────────────────────────────────────────────┘
         ▲                    ▲                    ▲
         │                    │                    │
         │                    └────────┬───────────┘
         │                             │
    ┌────┴─────┐                  ┌───┴────┐
    │ Airbyte  │                  │  DBT   │
    │  Sync    │                  │ (ELT)  │
    └──────────┘                  └────────┘
         ▲                             ▲
         │                             │
         └─────────┬───────────────────┘
                   │
            ┌──────┴──────┐
            │   Airflow   │
            │ (Orchestration)│
            └─────────────┘
```

## Componentes

### 1. Data Lake - MinIO

**Função**: Armazenamento de objetos S3-compatible

- **Buckets**:
  - `raw-data`: Dados brutos (CSV, JSON)
  - `processed-data`: Dados processados

- **Acesso**: http://localhost:9001
- **Credenciais**: minioadmin / minioadmin123

### 2. Ingestão - Airbyte

**Função**: Ingestão de dados de diversas fontes para o data warehouse

- **Sources**: File (CSV/JSON), APIs, Databases
- **Destination**: PostgreSQL (schema bronze)
- **Sync Mode**: Full Refresh, Incremental
- **Acesso**: http://localhost:8000
- **Instalação**: Roda via `abctl` (Kubernetes local), **separado** do Docker Compose

> **Atenção**: Ao configurar o Destination no Airbyte, use `host.docker.internal` (Mac/Windows) ou `172.17.0.1` (Linux) como host do PostgreSQL — não `postgres`, pois o Airbyte está fora da rede Docker do compose.

### 3. Data Warehouse - PostgreSQL

**Função**: Armazenamento estruturado de dados

#### Schemas:

**Bronze** (Raw Layer)
- Dados brutos do Airbyte em formato JSONB
- Transformação mínima
- Tabelas: `raw_sales`, `raw_customers`, `raw_products`

**Silver** (Cleaned Layer)
- Dados limpos e padronizados via DBT
- Validações de qualidade
- Deduplicação
- Type casting
- Tabelas: `silver_sales`, `silver_customers`, `silver_products`

**Gold** (Aggregated Layer)
- Métricas de negócio
- Agregações complexas
- Dados prontos para BI/Analytics
- Tabelas: `gold_sales_summary`, `gold_customer_metrics`, `gold_product_performance`

### 4. Transformação - DBT

**Função**: Transformação de dados (ELT)

- **Modelos**: SQL declarativo
- **Testes**: Data quality checks
- **Documentação**: Auto-generated docs
- **Materialização**: Tables/Views/Incremental

### 5. Orquestração - Apache Airflow

**Função**: Orquestração de pipelines de dados

**DAGs**:
1. `bronze_ingestion_dag`: Ingestão Airbyte → Bronze
2. `silver_transformation_dag`: DBT Bronze → Silver
3. `gold_aggregation_dag`: DBT Silver → Gold

**Schedule**: Daily (@daily)
**Acesso**: http://localhost:8080

## Fluxo de Dados

### Pipeline Completo

1. **Upload para MinIO**
   - Arquivos CSV/JSON são carregados no MinIO
   - Script: `scripts/upload_to_minio.py`

2. **Ingestão Bronze** (Airbyte)
   - Airbyte lê arquivos do MinIO
   - Insere dados raw no PostgreSQL (schema bronze)
   - Formato: JSONB em `_airbyte_data`

3. **Transformação Silver** (DBT)
   - Extrai JSONB para colunas estruturadas
   - Limpa e valida dados
   - Remove duplicatas
   - Calcula campos derivados

4. **Agregação Gold** (DBT)
   - Agrega dados de múltiplas fontes
   - Calcula métricas de negócio
   - RFM Analysis, CLV, Performance

5. **Consumo** (BI Tools)
   - Dados prontos em tabelas gold
   - Conectar via PostgreSQL
   - Dashboards, relatórios, análises

## Padrões de Design

### Medallion Architecture

**Bronze → Silver → Gold**

Benefícios:
- Separação de concerns
- Rastreabilidade
- Reprocessamento fácil
- Qualidade progressiva

### ELT vs ETL

Este projeto usa **ELT** (Extract, Load, Transform):
- Extract: Airbyte
- Load: PostgreSQL
- Transform: DBT (dentro do warehouse)

Vantagem: Aproveita poder computacional do banco de dados

### Idempotência

Todos os pipelines são idempotentes:
- Re-executar não causa duplicatas
- Uso de TRUNCATE/UPSERT
- Determinístico

### Data Quality

Testes em múltiplos níveis:
- DBT tests (uniqueness, not_null, relationships)
- Validações em DAGs
- Schema evolution tracking

## Tecnologias

| Componente | Tecnologia | Versão | Função |
|-----------|-----------|--------|---------|
| Data Lake | MinIO | latest | Object Storage (S3) |
| Ingestão | Airbyte | 2.x (abctl) | Data Connectors |
| Warehouse | PostgreSQL | 15 | OLAP Database |
| Transformação | DBT | 1.7.x | ELT Tool |
| Orquestração | Airflow | 2.8.x | Workflow Engine |
| Monitoramento | Prometheus + Grafana | 2.48 / 10.2 | Métricas e dashboards |
| Container | Docker | latest | Containerization |

## Escalabilidade

### Desenvolvimento Local → Produção

O projeto foi desenhado para facilitar migração para cloud:

| Componente | Local | Cloud (AWS) |
|-----------|-------|-------------|
| MinIO | Docker | S3 |
| PostgreSQL | Docker | RDS/Redshift |
| Airbyte | Docker | Airbyte Cloud |
| DBT | Docker | DBT Cloud / ECS |
| Airflow | Docker | MWAA / ECS |

### Performance

Para produção, considere:
- Particionamento de tabelas
- Índices otimizados
- Materialização incremental (DBT)
- Paralelização (Airflow)
- Conexão pooling

## Segurança

**Desenvolvimento Local**:
- Credenciais em `.env` (não commitar!)
- Rede Docker isolada
- Portas expostas apenas localmente

**Produção**:
- Secrets Manager (AWS/GCP)
- VPC privada
- IAM roles
- Encryption at rest/in transit
- Row-level security (PostgreSQL)

## Monitoramento

Implementado via Docker Compose:
- **Prometheus** (porta 9090): coleta métricas do PostgreSQL via `postgres-exporter` (scrape a cada 15s)
- **Grafana** (porta 3000): dashboards de observabilidade (admin / admin)
- **postgres-exporter**: expõe métricas do PostgreSQL no formato Prometheus (porta interna 9187)
- **Dashboards provisionados automaticamente** via arquivos JSON em `monitoring/grafana/provisioning/dashboards/`:
  - `postgres_performance.json` — Desempenho e CPU do PostgreSQL: TPS, conexões, cache hit rate, checkpoints, locks
- **Datasources com UIDs fixos**: `prometheus` (Prometheus) e `postgres-dw` (PostgreSQL direto)

> **Nota**: Métricas do Airflow requerem configuração adicional de `statsd-exporter`. Consulte os comentários em `monitoring/prometheus/prometheus.yml`.

## Diagramas Adicionais

### Entity Relationship

```
┌─────────────┐       ┌─────────────┐
│  Customers  │       │  Products   │
│             │       │             │
│ * id        │       │ * id        │
│   name      │       │   name      │
│   email     │       │   category  │
│   country   │       │   price     │
└──────┬──────┘       └──────┬──────┘
       │                     │
       │                     │
       │  ┌─────────────┐   │
       └──│   Sales     │───┘
          │             │
          │ * id        │
          │   date      │
          │   customer_id (FK)
          │   product_id (FK)
          │   quantity  │
          │   amount    │
          │   status    │
          └─────────────┘
```

## Referências

- [Medallion Architecture](https://www.databricks.com/glossary/medallion-architecture)
- [DBT Best Practices](https://docs.getdbt.com/guides/best-practices)
- [Airflow DAG Best Practices](https://airflow.apache.org/docs/apache-airflow/stable/best-practices.html)
- [Airbyte Documentation](https://docs.airbyte.com/)
