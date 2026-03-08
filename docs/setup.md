# Guia de Setup

Este guia detalha passo a passo como configurar e executar o projeto de engenharia de dados localmente.

## Pré-requisitos

### Software Necessário

- **Docker**: versão 20.10+
- **Docker Compose**: versão 2.0+
- **Python**: 3.11+ (opcional, para scripts)
- **Git**: para clonar o repositório
- **Make**: para usar comandos do Makefile (opcional)

### Requisitos de Hardware

**Mínimo**:
- 8 GB RAM
- 20 GB espaço em disco
- CPU de 4 cores

**Recomendado**:
- 16 GB RAM
- 50 GB espaço em disco
- CPU de 8 cores

## Instalação

### 1. Clonar o Repositório

```bash
git clone <repository-url>
cd qa_local_repositorio
```

### 2. Configurar Variáveis de Ambiente

```bash
# Copiar arquivo de exemplo
cp .env.example .env

# Editar se necessário (opcional)
nano .env
```

**Nota**: As configurações padrão funcionam para desenvolvimento local.

### 3. Verificar Estrutura

```bash
# Listar diretórios
ls -la

# Você deve ver:
# - docker-compose.yml
# - .env
# - Makefile
# - airflow/
# - dbt/
# - data/
# - scripts/
```

## Iniciando os Serviços

### Opção 1: Usando Makefile (Recomendado)

```bash
# Setup inicial
make setup

# Iniciar todos os serviços
make start

# Verificar status
make status
```

### Opção 2: Usando Docker Compose Diretamente

```bash
# Iniciar todos os serviços
docker-compose up -d

# Verificar containers
docker-compose ps
```

### Tempo de Inicialização

⏱️ **Aguarde 3-5 minutos** para todos os serviços inicializarem completamente.

Durante este tempo:
- PostgreSQL cria schemas e tabelas
- Airflow inicializa banco de metadados
- MinIO cria buckets

> **Nota**: O Airbyte **não** faz parte do Docker Compose. Ele roda via `abctl` (Kubernetes local) e deve ser instalado e iniciado separadamente. Consulte [airbyte/README.md](../airbyte/README.md).

## Verificação de Serviços

### Verificar Status

```bash
# Via Makefile
make status

# Via Docker
docker-compose ps

# Logs em tempo real
make logs
# ou
docker-compose logs -f
```

### Acessar Interfaces Web

1. **Airflow**
   - URL: http://localhost:8080
   - Usuário: `admin`
   - Senha: `admin`

2. **Airbyte** (requer `abctl` instalado e rodando separadamente)
   - URL: http://localhost:8000
   - Primeira vez: criar usuário

3. **Grafana**
   - URL: http://localhost:3000
   - Usuário: `admin` / Senha: `admin`

4. **MinIO Console**
   - URL: http://localhost:9001
   - Usuário: `minioadmin`
   - Senha: `minioadmin123`

### Testar Conexões

```bash
# Instalar dependências Python (opcional)
pip install psycopg2-binary minio requests

# Executar testes
python scripts/test_connections.py
```

## Configuração do Pipeline

### Passo 1: Upload de Dados para MinIO

```bash
# Instalar dependência
pip install minio

# Upload dos arquivos CSV/JSON
python scripts/upload_to_minio.py
```

**Verificar no MinIO Console**:
- Acesse http://localhost:9001
- Bucket: `raw-data`
- Arquivos: `sales.csv`, `customers.csv`, `products.json`

### Passo 2: Configurar Airbyte

#### 2.1 Criar Source (Fonte de Dados)

1. Acesse http://localhost:8000
2. Vá em **Sources** → **New Source**
3. Selecione **File**
4. Configure:
   - **Source Name**: `MinIO Files`
   - **URL**: `http://minio:9000/raw-data/sales.csv`
   - **Format**: CSV
   - **Provider**: HTTP/HTTPS
5. **Test** e **Save**

#### 2.2 Criar Destination (Destino)

1. Vá em **Destinations** → **New Destination**
2. Selecione **Postgres**
3. Configure:
   - **Destination Name**: `PostgreSQL Warehouse`
   - **Host**: `host.docker.internal` (Mac/Windows) ou `172.17.0.1` (Linux)
   - **Port**: `5432`
   - **Database**: `datawarehouse`
   - **Schema**: `bronze`
   - **Username**: `dataeng`
   - **Password**: (valor de `POSTGRES_PASSWORD` no seu `.env`)
4. **Test** e **Save**

#### 2.3 Criar Connection (Conexão)

1. Vá em **Connections** → **New Connection**
2. Selecione Source e Destination criados
3. Configure:
   - **Sync Schedule**: Manual (para testes)
   - **Destination Namespace**: Custom (bronze)
   - **Streams**: Selecione todos
4. **Save** e **Sync Now**

**Repetir para**:
- `customers.csv` → `bronze.raw_customers`
- `products.json` → `bronze.raw_products`

### Passo 3: Validar Dados Bronze

```bash
# Conectar ao PostgreSQL
make db-connect

# Ou via docker
docker exec -it postgres_warehouse psql -U dataeng -d datawarehouse
```

```sql
-- Verificar dados ingeridos
SELECT COUNT(*) FROM bronze.raw_sales;
SELECT COUNT(*) FROM bronze.raw_customers;
SELECT COUNT(*) FROM bronze.raw_products;

-- Ver estrutura
\dt bronze.*

-- Sair
\q
```

### Passo 4: Executar Transformações DBT

```bash
# Executar todos os modelos
make dbt-run

# Ou específicos
docker-compose run dbt run --select bronze
docker-compose run dbt run --select silver
docker-compose run dbt run --select gold

# Executar testes
make dbt-test
```

### Passo 5: Validar Camadas Silver e Gold

```sql
-- Conectar novamente
make db-connect

-- Verificar Silver
SELECT COUNT(*) FROM silver.silver_sales;
SELECT * FROM silver.silver_sales LIMIT 5;

-- Verificar Gold
SELECT * FROM gold.gold_sales_summary LIMIT 10;
SELECT * FROM gold.gold_customer_metrics LIMIT 10;
SELECT * FROM gold.gold_product_performance;
```

### Passo 6: Configurar Airflow

#### 6.1 Criar Conexão PostgreSQL no Airflow

1. Acesse http://localhost:8080
2. **Admin** → **Connections**
3. **Add Connection**:
   - **Connection Id**: `postgres_default`
   - **Connection Type**: `Postgres`
   - **Host**: `postgres`
   - **Schema**: `datawarehouse`
   - **Login**: `dataeng`
   - **Password**: `dataeng_password`
   - **Port**: `5432`
4. **Save**

#### 6.2 Executar DAGs

1. Vá em **DAGs**
2. Você verá 3 DAGs:
   - `bronze_ingestion_dag`
   - `silver_transformation_dag`
   - `gold_aggregation_dag`

3. **Ativar** cada DAG (toggle switch)

4. **Trigger** manualmente:
   - Click no DAG → **Trigger DAG**

5. **Acompanhar execução**:
   - Graph View
   - Grid View
   - Logs

## Workflow Completo

### Pipeline End-to-End

```bash
# 1. Upload dados
python scripts/upload_to_minio.py

# 2. Sync Airbyte (via UI ou API)
# Manual via http://localhost:8000

# 3. Trigger DAG Bronze (via Airflow UI)
# http://localhost:8080

# 4. DAGs Silver e Gold executarão automaticamente (sensor)

# 5. Verificar resultados
make db-connect
```

```sql
SELECT * FROM gold.gold_sales_summary ORDER BY total_revenue DESC LIMIT 10;
SELECT * FROM gold.gold_customer_metrics WHERE customer_status = 'Active';
SELECT * FROM gold.gold_product_performance WHERE product_segment = 'Best Seller';
```

## Comandos Úteis

### Gerenciamento de Serviços

```bash
# Iniciar
make start

# Parar
make stop

# Reiniciar
make restart

# Logs
make logs

# Status
make ps
```

### DBT

```bash
# Run modelos
make dbt-run

# Testes
make dbt-test

# Documentação
make dbt-docs

# Compilar
make dbt-compile

# Limpar
make dbt-clean
```

### Database

```bash
# Conectar
make db-connect

# Reset (CUIDADO!)
make db-reset
```

### Limpeza

```bash
# Limpar logs
make clean-logs

# Limpar tudo (CUIDADO!)
make clean
```

## Troubleshooting Rápido

### Serviço não inicia

```bash
# Ver logs
docker-compose logs <service-name>

# Exemplo
docker-compose logs postgres
docker-compose logs airflow-webserver
```

### Porta já em uso

```bash
# Verificar portas
netstat -tulpn | grep <port>

# Parar serviço conflitante ou mudar porta no .env
```

### Memória insuficiente

```bash
# Verificar uso de memória
docker stats

# Aumentar memória do Docker (Docker Desktop Settings)
```

### Resetar tudo

```bash
# Parar e remover tudo
docker-compose down -v

# Reconstruir
docker-compose up -d --build
```

## Próximos Passos

Após setup completo:

1. ✅ **Explorar dados**: Conecte um cliente SQL
2. ✅ **Criar dashboards**: Use Metabase, Superset, ou PowerBI
3. ✅ **Adicionar fontes**: Configure novos sources no Airbyte
4. ✅ **Customizar DBT**: Adicione novos modelos
5. ✅ **Agendar DAGs**: Configure schedules no Airflow

## Recursos

- [Documentação Airflow](https://airflow.apache.org/docs/)
- [Documentação DBT](https://docs.getdbt.com/)
- [Documentação Airbyte](https://docs.airbyte.com/)
- [PostgreSQL Docs](https://www.postgresql.org/docs/)

## Ajuda

Encontrou problemas? Consulte [troubleshooting.md](troubleshooting.md)
