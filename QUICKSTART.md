# Quick Start - 10 Minutos para seu Pipeline Funcionando

Este guia te leva do zero a um pipeline completo de dados em **10 minutos**.

## Passo 1: Setup Inicial (2 minutos)

```bash
# Configurar ambiente
make setup

# Ou manualmente
cp .env.example .env
mkdir -p airflow/logs airflow/plugins dbt/target minio/data
```

## Passo 2: Iniciar Serviços (3 minutos)

```bash
# Iniciar todos os containers
make start

# Ou via Docker Compose
docker-compose up -d

# Aguardar inicialização (2-3 minutos)
# Acompanhar com:
make logs
```

## Passo 3: Verificar Status (1 minuto)

```bash
# Testar conexões
python scripts/test_connections.py

# Verificar status
make status

# Ver containers rodando
docker-compose ps
```

Você deve ver os serviços do Docker Compose como "healthy":
- ✅ postgres_warehouse
- ✅ minio_datalake
- ✅ airflow_webserver
- ✅ airflow_scheduler

> **Nota**: O Airbyte não aparece aqui — ele roda via `abctl` separadamente. Consulte [airbyte/README.md](airbyte/README.md).

## Passo 4: Upload de Dados (1 minuto)

```bash
# Instalar dependência (primeira vez)
pip install minio

# Upload arquivos para MinIO
python scripts/upload_to_minio.py
```

Verifique no MinIO Console: http://localhost:9001
- Usuário: `minioadmin`
- Senha: `minioadmin123`
- Bucket: `raw-data` deve conter 3 arquivos

## Passo 5: Configurar Airbyte (3 minutos)

### 5.1 Acessar Airbyte

- URL: http://localhost:8000
- Primeira vez: criar usuário e senha

### 5.2 Criar Source

1. **Sources** → **New Source**
2. Tipo: **File**
3. Configuração:
   ```
   Source Name: Sales CSV
   URL: http://localhost:9000/raw-data/sales.csv
   Format: CSV
   ```
   > O Airbyte roda fora do Docker, então use `localhost`, não `minio`.
4. **Test** e **Save**

### 5.3 Criar Destination

1. **Destinations** → **New Destination**
2. Tipo: **Postgres**
3. Configuração:
   ```
   Name: PostgreSQL Warehouse
   Host: host.docker.internal  (Mac/Windows) ou 172.17.0.1 (Linux)
   Port: 5432
   Database: datawarehouse
   Schema: bronze
   Username: dataeng
   Password: (valor de POSTGRES_PASSWORD no .env)
   ```
   > Use `host.docker.internal` pois o Airbyte não está na rede Docker do compose.
4. **Test** e **Save**

### 5.4 Criar Connection

1. **Connections** → **New Connection**
2. Selecione Source e Destination criados
3. Configure:
   ```
   Sync Schedule: Manual
   Destination Namespace: Custom → bronze
   Streams: Selecione todos
   ```
4. **Save** e **Sync Now**

### 5.5 Repetir para outros arquivos

- `customers.csv` → `bronze.raw_customers`
- `products.json` → `bronze.raw_products`

## Passo 6: Validar Dados Bronze (1 minuto)

```bash
# Conectar ao PostgreSQL
make db-connect

# Ou
docker exec -it postgres_warehouse psql -U dataeng -d datawarehouse
```

```sql
-- Verificar dados ingeridos
SELECT COUNT(*) FROM bronze.raw_sales;     -- Deve retornar 50
SELECT COUNT(*) FROM bronze.raw_customers; -- Deve retornar 20
SELECT COUNT(*) FROM bronze.raw_products;  -- Deve retornar 10

-- Ver amostra
SELECT * FROM bronze.raw_sales LIMIT 3;

-- Sair
\q
```

## Passo 7: Executar Transformações DBT (2 minutos)

```bash
# Executar todos os modelos DBT
make dbt-run

# Você verá:
# - 3 modelos bronze executados
# - 3 modelos silver executados
# - 3 modelos gold executados

# Executar testes de qualidade
make dbt-test
```

## Passo 8: Verificar Dados Transformados (1 minuto)

```bash
make db-connect
```

```sql
-- Verificar camada Silver (dados limpos)
SELECT COUNT(*) FROM silver.silver_sales;
SELECT * FROM silver.silver_sales LIMIT 5;

-- Verificar camada Gold (métricas de negócio)
SELECT * FROM gold.gold_sales_summary
ORDER BY total_revenue DESC LIMIT 10;

SELECT * FROM gold.gold_customer_metrics
WHERE customer_status = 'Active';

SELECT product_name, total_revenue, profit_margin_percentage
FROM gold.gold_product_performance
ORDER BY total_revenue DESC;
```

## Passo 9: Configurar Airflow (2 minutos)

### 9.1 Acessar Airflow

- URL: http://localhost:8080
- Usuário: `admin`
- Senha: `admin`

### 9.2 Criar Conexão PostgreSQL

1. **Admin** → **Connections** → **+**
2. Configure:
   ```
   Connection Id: postgres_default
   Connection Type: Postgres
   Host: postgres
   Schema: datawarehouse
   Login: dataeng
   Password: dataeng_password
   Port: 5432
   ```
3. **Save**

### 9.3 Ativar DAGs

1. Vá em **DAGs**
2. Ative (toggle) os 3 DAGs:
   - `bronze_ingestion_dag`
   - `silver_transformation_dag`
   - `gold_aggregation_dag`

### 9.4 Executar Pipeline

1. Click em `silver_transformation_dag`
2. Click no ▶️ **Trigger DAG**
3. Acompanhe execução no **Graph View**

O DAG executará:
- ✅ Aguarda Bronze estar pronto
- ✅ Executa transformações DBT Silver
- ✅ Executa testes DBT
- ✅ Valida dados
- ✅ Gera documentação

## Passo 10: Explorar Resultados (∞)

Agora você tem um pipeline completo funcionando! 🎉

### Análises Prontas

```sql
-- Top 5 produtos mais lucrativos
SELECT product_name, total_revenue, total_profit
FROM gold.gold_product_performance
ORDER BY total_profit DESC
LIMIT 5;

-- Clientes de alto valor
SELECT customer_name, total_spent, total_orders, customer_segment
FROM gold.gold_customer_metrics
WHERE customer_segment = 'High Value'
ORDER BY total_spent DESC;

-- Tendência de vendas por dia
SELECT date, SUM(total_revenue) as daily_revenue
FROM gold.gold_sales_summary
WHERE status = 'completed'
GROUP BY date
ORDER BY date;
```

## Próximos Passos

### 1. Automatizar com Airflow

Configure schedule para execução automática:

```python
# Editar DAGs
schedule_interval='@daily'  # Executar diariamente
# ou
schedule_interval='0 */6 * * *'  # A cada 6 horas
```

### 2. Adicionar Mais Fontes

- APIs REST
- Bancos de dados externos
- Arquivos em nuvem (S3, GCS)

### 3. Criar Dashboards

Conecte ferramentas de BI:
- Apache Superset
- Metabase
- Grafana
- PowerBI/Tableau

Conexão:
```
Host: localhost
Port: 5432
Database: datawarehouse
Schema: gold
User: dataeng
Password: dataeng_password
```

### 4. Melhorar Qualidade

- Adicionar mais testes DBT
- Implementar Great Expectations
- Criar alertas de qualidade

## Troubleshooting Rápido

### Serviço não inicia

```bash
docker-compose logs <service-name>
docker-compose restart <service-name>
```

### Tabelas vazias

1. Verifique se sync do Airbyte completou
2. Verifique logs: `docker logs airbyte_worker`
3. Re-execute sync manual no Airbyte UI

### DBT falha

```bash
# Debug
docker-compose run dbt debug --profiles-dir /usr/app/dbt

# Ver SQL compilado
cat dbt/target/compiled/medallion_dw/models/silver/silver_sales.sql
```

### Resetar tudo

```bash
# CUIDADO: Apaga todos os dados!
docker-compose down -v
make start
```

## Comandos Úteis

```bash
# Gerenciamento
make help          # Ver todos comandos
make start         # Iniciar serviços
make stop          # Parar serviços
make logs          # Ver logs
make status        # Status

# DBT
make dbt-run       # Executar transformações
make dbt-test      # Executar testes

# Database
make db-connect    # Conectar PostgreSQL
```

## Documentação Completa

- 📖 [README Principal](README.md)
- 🏗️ [Arquitetura](docs/architecture.md)
- 🚀 [Setup Completo](docs/setup.md)
- 🔧 [Troubleshooting](docs/troubleshooting.md)

## Ajuda

- Issues: Abra issue no repositório
- Docs: Consulte pasta `docs/`
- Logs: `make logs` ou `docker logs <container>`

---

**🎉 Parabéns! Seu pipeline de dados está funcionando!**

**📊 Explore os dados, crie análises e aprenda mais sobre engenharia de dados!**
