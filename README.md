# 🏗️ Data Engineering Project — Medallion Architecture

![CI](https://github.com/LucasGoulartCouto/data-engineering-medallion/actions/workflows/ci.yml/badge.svg)
![License](https://img.shields.io/badge/license-MIT-blue.svg)
![Python](https://img.shields.io/badge/python-3.11+-blue.svg)
![Docker](https://img.shields.io/badge/docker-20.10+-blue.svg)
![DBT](https://img.shields.io/badge/dbt-1.7-orange.svg)
![Airflow](https://img.shields.io/badge/airflow-2.8-green.svg)

**Pipeline completo de dados end-to-end**: da ingestão à visualização, implementando as melhores práticas da indústria com ferramentas open source executadas localmente via Docker Compose.

> Este projeto demonstra competências em **Engenharia de Dados** e **Business Intelligence**, cobrindo ingestão, transformação, qualidade de dados, orquestração, monitoramento e visualização.

![Architecture](docs/images/architecture_diagram_light.svg)

---

## 🎯 O Problema

Muitas empresas lidam com dados espalhados em arquivos CSV/JSON sem pipeline estruturado, sem validação de qualidade e sem rastreabilidade. Este projeto resolve isso implementando uma arquitetura moderna de dados que:

- Ingere dados brutos de forma automatizada e idempotente
- Transforma e valida progressivamente em camadas (Bronze → Silver → Gold)
- Orquestra todo o pipeline com retry e monitoramento
- Entrega métricas de negócio prontas para consumo em dashboards

---

## 🛠️ Stack Tecnológico

| Componente | Ferramenta | Função |
|:--|:--|:--|
| 📦 Data Lake | **MinIO** | Object Storage S3-compatible |
| 🔄 Ingestão | **Airbyte** | Conectores de dados (Full/Incremental) |
| 🗄️ Data Warehouse | **PostgreSQL 15** | Armazenamento estruturado (OLAP) |
| 🔨 Transformação | **DBT 1.7** | ELT com testes e documentação automática |
| 🔀 Orquestração | **Apache Airflow 2.8** | DAGs, scheduling, retry |
| 📊 Visualização | **Power BI** | Dashboards e KPIs de negócio |
| 📈 Monitoramento | **Prometheus + Grafana** | Métricas de infraestrutura |
| 🐳 Infra | **Docker Compose** | Todos os serviços containerizados |

---

## 📐 Arquitetura & Decisões de Engenharia

### Por que Medallion Architecture?

A arquitetura em camadas (Bronze → Silver → Gold) garante separação de responsabilidades, rastreabilidade completa e reprocessamento sem risco. Cada camada tem um propósito claro:

**Bronze** — Dados brutos do Airbyte em formato JSONB. Imutáveis e idempotentes, servem como fonte de verdade histórica.

**Silver** — Dados limpos via DBT com deduplicação, type casting, validação de qualidade e campos calculados. É aqui que problemas de dados são detectados e tratados.

**Gold** — Métricas de negócio agregadas (RFM Analysis, Customer Lifetime Value, Product Performance), prontas para consumo direto em dashboards.

### Por que ELT e não ETL?

O padrão ELT (Extract → Load → Transform) aproveita o poder computacional do banco de dados para transformações. Com DBT executando SQL declarativo dentro do PostgreSQL, ganhamos versionamento, testes automatizados e documentação — algo que pipelines ETL tradicionais com scripts Python não oferecem nativamente.

### Por que essas ferramentas?

Cada componente foi escolhido pela equivalência com soluções enterprise, facilitando migração para cloud:

| Local (Docker) | Cloud (AWS) |
|:--|:--|
| MinIO | S3 |
| PostgreSQL | RDS / Redshift |
| Airbyte | Airbyte Cloud |
| DBT | DBT Cloud / ECS |
| Airflow | MWAA / ECS |

---

## 🖥️ O Projeto em Funcionamento

### Airbyte — Ingestão MinIO → PostgreSQL

Conexão configurada entre MinIO (Data Lake) e PostgreSQL (schema Bronze), com sync automático orquestrado pelo Airflow.

![Airbyte Connections](docs/images/airbyte_connections.jpg)

### Apache Airflow — Orquestração de DAGs

Três DAGs cobrindo o pipeline completo: `bronze_ingestion_dag`, `silver_transformation_dag` e `gold_aggregation_dag`, com execução diária e tags organizadas por camada.

![Airflow DAGs](docs/images/airflow_dags.jpg)

### DBT Docs — Documentação Automática

Catálogo de dados gerado automaticamente pelo DBT, com descrição de colunas, testes de qualidade (uniqueness, not_null) e lineage entre modelos.

![DBT Docs](docs/images/dbt_docs.jpg)

### PostgreSQL — Camada Gold no DBeaver

Dados agregados na camada Gold prontos para consumo, com métricas como `profit_margin`, `price`, `cost` por produto.

![DBeaver Gold Layer](docs/images/dbeaver_gold.jpg)

### Grafana — Monitoramento do Data Warehouse

Dashboard de observabilidade com status do PostgreSQL, cache hit rate (99.9%), TPS, conexões ativas, throughput de leitura/escrita e locks.

![Grafana Dashboard](docs/images/grafana_postgres.jpg)

### Power BI — Dashboard de Vendas

Relatório analítico conectado à camada Gold, com KPIs de receita, margem, ticket médio, análise por fornecedor, categoria e período.

![Power BI Dashboard](docs/images/powerbi_vendas.jpg)

---

## 🧪 Data Quality

Testes automatizados em múltiplas camadas via DBT:

**Schema tests** — `unique`, `not_null`, `accepted_values`, `relationships` em todas as tabelas Silver e Gold.

**Custom tests** — Validações de negócio como `assert_no_future_dates_in_sales`, `assert_no_negative_profit_in_products`, `assert_no_orphan_sales` e `assert_gold_revenue_consistency`.

**Range tests** — Uso de `dbt_utils.accepted_range` para validar que preços, quantidades e valores estão dentro de limites aceitáveis.

**Snapshots** — Captura de mudanças históricas em `snapshot_customer_segments` e `snapshot_product_performance` para rastreabilidade temporal.

```bash
# Executar todos os testes
make dbt-test
```

---

## 📁 Estrutura do Projeto

```
data-engineering-medallion/
├── airflow/
│   └── dags/                    # 3 DAGs: bronze, silver, gold
├── dbt/
│   ├── models/
│   │   ├── bronze/              # Extração JSONB → colunas
│   │   ├── silver/              # Limpeza + validação
│   │   └── gold/                # Agregações de negócio
│   ├── macros/                  # Macros reutilizáveis
│   ├── snapshots/               # SCD Type 2
│   └── tests/                   # Testes customizados
├── monitoring/
│   ├── grafana/provisioning/    # Dashboards provisionados
│   └── prometheus/              # Scrape config
├── postgres/init/               # Schema initialization
├── scripts/                     # Upload MinIO, test connections
├── docs/                        # Arquitetura, setup, troubleshooting
├── docker-compose.yml
├── Makefile
└── .github/workflows/ci.yml     # CI: lint Python/SQL, validate DBT/DAGs
```

---

## 🚀 Quick Start

### Pré-requisitos

Docker 20.10+, Docker Compose 2.0+, 8GB RAM mínimo (16GB recomendado).

### Setup em 5 minutos

```bash
git clone https://github.com/LucasGoulartCouto/data-engineering-medallion.git
cd data-engineering-medallion
make setup    # Configura ambiente
make start    # Sobe todos os serviços
make status   # Verifica saúde dos containers
```

### Interfaces

| Serviço | URL | Credenciais |
|:--|:--|:--|
| Airflow | http://localhost:8080 | admin / admin |
| MinIO | http://localhost:9001 | minioadmin / (ver `.env`) |
| Grafana | http://localhost:3000 | admin / admin |
| Prometheus | http://localhost:9090 | — |
| Airbyte | http://localhost:8000 | (criar na primeira vez) |

### Executar o pipeline

```bash
# Ingestão: upload dados para MinIO
python scripts/upload_to_minio.py

# Transformação: rodar todas as camadas DBT
make dbt-run

# Testes de qualidade
make dbt-test

# Ou orquestrar tudo via Airflow (http://localhost:8080)
# Ativar as 3 DAGs e trigger manualmente
```

---

## 📊 Exemplos de Consultas (Camada Gold)

```sql
-- Top produtos por receita e margem
SELECT product_name, total_revenue, total_profit, profit_margin_percentage
FROM gold.gold_product_performance
ORDER BY total_revenue DESC LIMIT 10;

-- Segmentação de clientes (RFM)
SELECT customer_segment, COUNT(*) as total, AVG(total_spent) as avg_spent
FROM gold.gold_customer_metrics
GROUP BY customer_segment
ORDER BY avg_spent DESC;

-- KPIs de negócio
SELECT SUM(total_revenue) as revenue, SUM(total_profit) as profit,
       AVG(profit_margin_percentage) as avg_margin
FROM gold.gold_sales_summary
WHERE status = 'completed';
```

---

## 📖 Documentação Completa

| Documento | Descrição |
|:--|:--|
| [Arquitetura Detalhada](docs/architecture.md) | Diagramas, fluxo de dados, padrões |
| [Guia de Setup](docs/setup.md) | Instalação passo a passo |
| [Troubleshooting](docs/troubleshooting.md) | Resolução de problemas comuns |
| [Airbyte Setup](airbyte/README.md) | Configuração de conectores |
| [DBT Docs](http://localhost:8085) | Catálogo de dados (requer `make dbt-docs`) |

---

## 🔮 Roadmap

- [x] CI/CD com GitHub Actions (lint Python/SQL, validação DBT e DAGs)
- [ ] Adicionar Great Expectations para data quality avançado
- [ ] Data lineage com DataHub ou OpenLineage
- [ ] Alertas Slack/email no Airflow para falhas de pipeline
- [ ] Novas fontes: APIs REST, webhooks, bancos externos
- [ ] Migração para cloud (Terraform + AWS)

---

## 📝 Licença

MIT License — veja [LICENSE](LICENSE) para detalhes.
