# Troubleshooting - Soluções de Problemas

Guia para resolver problemas comuns no projeto de engenharia de dados.

## Erros Conhecidos e Resolvidos

### `FATAL: database "dataeng" does not exist` (PostgreSQL logs)

**Causa**: O healthcheck do PostgreSQL usava `pg_isready -U dataeng` sem especificar o banco, fazendo o PostgreSQL tentar conectar ao banco `dataeng` (nome do usuário).

**Status**: Corrigido em `docker-compose.yml`. O healthcheck agora usa `-d ${POSTGRES_DB}`.

---

### `No module named 'airflow.providers.airbyte'` (Airflow scheduler logs)

**Causa**: A versão `apache-airflow-providers-airbyte==3.5.0` no `requirements.txt` era inválida/conflitante, causando falha silenciosa no `pip install`.

**Status**: Corrigido em `airflow/requirements.txt`. Agora usa `>=3.3.1,<4.0.0`.

Se o erro persistir após restart:
```bash
# Verificar se o provider foi instalado
docker exec airflow_scheduler pip show apache-airflow-providers-airbyte
```

---

### `GET /admin/metrics HTTP/1.1" 404` (Prometheus logs)

**Causa**: O Airflow 2.x não expõe métricas Prometheus em `/admin/metrics`. Requer configuração de `statsd-exporter`.

**Status**: Job do Airflow removido do `monitoring/prometheus/prometheus.yml`. Consulte os comentários no arquivo para habilitar via StatsD.

---

## Problemas de Inicialização

### 1. Docker Compose Falha ao Iniciar

**Sintomas**:
```
ERROR: Version in "./docker-compose.yml" is unsupported
```

**Solução**:
```bash
# Verificar versão do Docker Compose
docker-compose --version

# Atualizar para versão 2.0+
# Linux
sudo apt-get update && sudo apt-get install docker-compose-plugin

# Mac/Windows: Atualizar Docker Desktop
```

### 2. Porta Já em Uso

**Sintomas**:
```
ERROR: for postgres  Cannot start service postgres:
Bind for 0.0.0.0:5432 failed: port is already allocated
```

**Solução**:

```bash
# Verificar processo usando a porta
# Linux/Mac
lsof -i :5432

# Windows
netstat -ano | findstr :5432

# Opção 1: Parar o serviço conflitante
sudo systemctl stop postgresql

# Opção 2: Mudar porta no .env
POSTGRES_PORT=5433  # Editar no .env
```

**Portas usadas**:
- 5432: PostgreSQL
- 8080: Airflow
- 8000: Airbyte
- 9000: MinIO API
- 9001: MinIO Console

### 3. Memória Insuficiente

**Sintomas**:
```
ERROR: Container killed, exit code 137
```

**Solução**:

```bash
# Verificar uso de memória
docker stats

# Aumentar memória do Docker
# Docker Desktop → Settings → Resources → Memory
# Recomendado: 8 GB mínimo, 16 GB ideal
```

## Problemas com PostgreSQL

### 1. Conexão Recusada

**Sintomas**:
```
psql: error: connection to server at "localhost", port 5432 failed
```

**Diagnóstico**:
```bash
# Verificar se container está rodando
docker ps | grep postgres

# Ver logs
docker logs postgres_warehouse

# Verificar health check
docker inspect postgres_warehouse | grep -A 10 Health
```

**Solução**:
```bash
# Reiniciar container
docker-compose restart postgres

# Se não funcionar, reconstruir
docker-compose up -d --force-recreate postgres
```

### 2. Schemas Não Existem

**Sintomas**:
```sql
ERROR: schema "bronze" does not exist
```

**Solução**:
```bash
# Executar script de inicialização manualmente
docker exec -i postgres_warehouse psql -U dataeng -d datawarehouse < postgres/init/01_create_schemas.sql

# Ou via psql
docker exec -it postgres_warehouse psql -U dataeng -d datawarehouse
```

```sql
-- Criar schemas manualmente
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;
```

### 3. Tabelas Vazias

**Sintomas**:
```sql
SELECT COUNT(*) FROM bronze.raw_sales;
-- Retorna 0
```

**Diagnóstico**:
```bash
# Verificar se Airbyte executou sync
# Acessar http://localhost:8000 → Connections → Status
```

**Solução**:
1. Execute sync manual no Airbyte
2. Verifique logs do Airbyte:
   ```bash
   docker logs airbyte_worker
   ```
3. Insira dados manualmente para teste:
   ```sql
   INSERT INTO bronze.raw_sales (_airbyte_ab_id, _airbyte_emitted_at, _airbyte_data)
   VALUES (
     gen_random_uuid()::text,
     NOW(),
     '{"id": 1, "date": "2024-01-01", "product_id": 101, "customer_id": 1001, "quantity": 2, "amount": 299.98, "status": "completed"}'::jsonb
   );
   ```

## Problemas com Airflow

### 1. Airflow Webserver Não Inicia

**Sintomas**:
```
Cannot connect to http://localhost:8080
```

**Diagnóstico**:
```bash
# Ver logs
docker logs airflow_webserver

# Verificar se init completou
docker logs airflow_init
```

**Solução**:
```bash
# Aguardar inicialização (pode levar 2-3 minutos)
docker logs -f airflow_webserver

# Se travado, reiniciar
docker-compose restart airflow-webserver

# Se persistir, recriar
docker-compose up -d --force-recreate airflow-init airflow-webserver
```

### 2. DAGs Não Aparecem

**Sintomas**:
- Lista de DAGs vazia na UI

**Solução**:
```bash
# Verificar se arquivos DAG existem
ls airflow/dags/

# Ver logs do scheduler
docker logs airflow_scheduler

# Verificar erros de sintaxe Python
docker exec airflow_scheduler python /opt/airflow/dags/bronze_ingestion_dag.py

# Recarregar DAGs na UI
# Airflow UI → Admin → Refresh DAGs
```

### 3. DAG Falha com Import Error

**Sintomas**:
```
ModuleNotFoundError: No module named 'dbt'
```

**Solução**:
```bash
# Verificar requirements instalados
docker exec airflow_webserver pip list | grep dbt

# Reinstalar requirements
docker-compose restart airflow-webserver

# Se não funcionar, rebuild
docker-compose up -d --build airflow-webserver
```

### 4. Conexão PostgreSQL Não Configurada

**Sintomas**:
```
Connection 'postgres_default' not found
```

**Solução**:
1. Acesse Airflow UI: http://localhost:8080
2. Admin → Connections
3. Add Connection:
   - Connection Id: `postgres_default`
   - Connection Type: `Postgres`
   - Host: `postgres`
   - Database: `datawarehouse`
   - Login: `dataeng`
   - Password: `dataeng_password`
   - Port: `5432`

## Problemas com DBT

### 1. DBT Run Falha

**Sintomas**:
```
Runtime Error: Database Error in model bronze_sales
```

**Diagnóstico**:
```bash
# Executar com debug
docker-compose run dbt debug --profiles-dir /usr/app/dbt

# Compilar primeiro para ver SQL gerado
docker-compose run dbt compile --profiles-dir /usr/app/dbt

# Ver SQL compilado
cat dbt/target/compiled/medallion_dw/models/bronze/bronze_sales.sql
```

**Solução**:
```bash
# Verificar conexão
docker-compose run dbt debug --profiles-dir /usr/app/dbt

# Se connection falhar, verificar profiles.yml
cat dbt/profiles.yml

# Testar conexão PostgreSQL
docker exec postgres_warehouse psql -U dataeng -d datawarehouse -c "SELECT 1;"
```

### 2. Modelos Não Executam em Ordem

**Sintomas**:
```
Database Error: relation "silver_sales" does not exist
```

**Solução**:
```bash
# Executar em ordem manual
docker-compose run dbt run --select bronze --profiles-dir /usr/app/dbt
docker-compose run dbt run --select silver --profiles-dir /usr/app/dbt
docker-compose run dbt run --select gold --profiles-dir /usr/app/dbt

# DBT entende dependências via ref(), mas certifique-se de usar {{ ref('bronze_sales') }}
```

### 3. Testes DBT Falham

**Sintomas**:
```
Failure in test unique_silver_sales_id
```

**Diagnóstico**:
```sql
-- Verificar duplicatas manualmente
SELECT id, COUNT(*)
FROM silver.silver_sales
GROUP BY id
HAVING COUNT(*) > 1;
```

**Solução**:
- Revise lógica de deduplicação no modelo
- Use `ROW_NUMBER()` para remover duplicatas
- Ajuste testes no schema.yml se necessário

## Problemas com Airbyte

> **Lembrete**: O Airbyte 2.x roda via `abctl` (Kubernetes local), **separado** do Docker Compose. Os comandos `docker logs airbyte_*` não se aplicam.

### 1. Sync Falha

**Sintomas**:
```
Sync failed: Connection timeout
```

**Diagnóstico**:
```bash
# Verificar se abctl está rodando
abctl local status

# Verificar se MinIO está acessível
curl http://localhost:9000/minio/health/live
```

**Solução**:
```bash
# Reiniciar Airbyte via abctl
abctl local stop && abctl local start

# Se usar MinIO como source no Airbyte UI, use o host da máquina:
# http://localhost:9000  (Airbyte acessa diretamente, não pela rede Docker)
```

### 2. Não Encontra Arquivos no MinIO

**Sintomas**:
```
File not found: sales.csv
```

**Solução**:
```bash
# Verificar se arquivos existem no MinIO
python scripts/upload_to_minio.py

# Verificar via MinIO Console
# http://localhost:9001 → Buckets → raw-data

# Configurar Source no Airbyte corretamente
# Como Airbyte roda via abctl (fora do Docker), use o host da máquina:
# URL: http://localhost:9000/raw-data/sales.csv
```

### 3. Destination Schema Incorreto

**Sintomas**:
```
Relation does not exist: public.raw_sales
```

**Solução**:
- Na configuração do Destination, usar:
  - **Default Schema**: `bronze`
  - **Namespace**: Custom
  - **Custom Format**: `bronze`

### 4. Conexão Recusada ao PostgreSQL no Airbyte

**Sintomas**:
```
Connection refused to postgres:5432
```

**Causa**: O Airbyte roda fora do Docker Compose e não consegue resolver o hostname `postgres`.

**Solução**: Configure o host do PostgreSQL no Airbyte como:
- **Mac/Windows**: `host.docker.internal`
- **Linux**: `172.17.0.1` (ou o IP do bridge Docker: `docker network inspect data_network | grep Gateway`)

## Problemas com MinIO

### 1. Console Não Acessível

**Sintomas**:
```
Cannot connect to http://localhost:9001
```

**Solução**:
```bash
# Verificar se container está rodando
docker ps | grep minio

# Ver logs
docker logs minio_datalake

# Reiniciar
docker-compose restart minio
```

### 2. Buckets Não Criados

**Sintomas**:
- Bucket `raw-data` não existe

**Solução**:
```bash
# Ver logs do minio-client
docker logs minio_client

# Criar bucket manualmente via container minio_client
docker run --rm --network data_engineering_project_data_network \
  minio/mc:latest \
  /bin/sh -c "mc config host add myminio http://minio:9000 minioadmin minioadmin && mc mb myminio/raw-data --ignore-existing"
```

## Problemas de Performance

### 1. Containers Lentos

**Solução**:
```bash
# Aumentar recursos do Docker
# Docker Desktop → Settings → Resources
# - CPU: 4+ cores
# - Memory: 8+ GB
# - Swap: 2 GB

# Limpar containers não usados
docker system prune -a
```

### 2. Queries Lentas

**Solução**:
```sql
-- Criar índices
CREATE INDEX idx_sales_date ON silver.silver_sales(date);
CREATE INDEX idx_sales_customer ON silver.silver_sales(customer_id);
CREATE INDEX idx_sales_product ON silver.silver_sales(product_id);

-- Analisar queries
EXPLAIN ANALYZE SELECT * FROM gold.gold_sales_summary;
```

## Comandos de Diagnóstico

### Verificar Tudo

```bash
# Status de containers
docker-compose ps

# Saúde dos serviços
make status

# Logs de todos os serviços
docker-compose logs

# Uso de recursos
docker stats

# Testar conexões
python scripts/test_connections.py
```

### Reset Completo

**⚠️ CUIDADO: Isso apaga TODOS os dados!**

```bash
# Parar tudo
docker-compose down -v

# Limpar volumes
docker volume prune

# Limpar imagens
docker system prune -a

# Reconstruir do zero
docker-compose up -d --build
```

## Logs Importantes

### Onde Encontrar Logs

```bash
# Airflow
airflow/logs/

# DBT (após execução)
dbt/target/run.log
dbt/logs/dbt.log

# Docker containers
docker logs <container-name>

# PostgreSQL
docker logs postgres_warehouse
```

### Ver Logs Específicos

```bash
# Últimas 100 linhas
docker logs --tail 100 postgres_warehouse

# Seguir logs em tempo real
docker logs -f airflow_scheduler

# Com timestamp
docker logs -t minio_datalake
```

## Perguntas Frequentes

### 1. Quanto tempo leva para iniciar tudo?

Aproximadamente 3-5 minutos na primeira vez. Próximas inicializações: 1-2 minutos.

### 2. Posso rodar apenas alguns serviços?

Sim:
```bash
docker-compose up -d postgres minio
```

### 3. Como fazer backup dos dados?

```bash
# Backup PostgreSQL
docker exec postgres_warehouse pg_dump -U dataeng datawarehouse > backup.sql

# Backup MinIO
docker exec minio_datalake mc mirror myminio/raw-data ./backup/minio/
```

### 4. Como restaurar backup?

```bash
# Restaurar PostgreSQL
docker exec -i postgres_warehouse psql -U dataeng datawarehouse < backup.sql

# Restaurar MinIO
python scripts/upload_to_minio.py
```

## Contato e Suporte

- 📚 Documentação: Ver pasta `docs/`
- 🐛 Issues: Reportar problemas no repositório
- 💬 Comunidade: Stack Overflow, DBT Slack, Airflow Slack

## Recursos Externos

- [Docker Troubleshooting](https://docs.docker.com/config/daemon/)
- [PostgreSQL FAQ](https://wiki.postgresql.org/wiki/FAQ)
- [Airflow Troubleshooting](https://airflow.apache.org/docs/apache-airflow/stable/troubleshooting.html)
- [DBT Debugging](https://docs.getdbt.com/guides/legacy/debugging-errors)
