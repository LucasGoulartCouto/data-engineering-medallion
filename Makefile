.PHONY: help start stop restart logs clean dbt-run dbt-test status ps

# Variaveis
DOCKER_COMPOSE = docker compose
DBT_CONTAINER = dbt

help:
	@echo "=========================================="
	@echo "   Data Engineering Project - Makefile   "
	@echo "=========================================="
	@echo ""
	@echo "Comandos disponiveis:"
	@echo "  make start          - Inicia todos os servicos (exceto Airbyte)"
	@echo "  make stop           - Para todos os servicos"
	@echo "  make restart        - Reinicia todos os servicos"
	@echo "  make logs           - Exibe logs de todos os servicos"
	@echo "  make ps             - Lista containers em execucao"
	@echo "  make status         - Verifica status dos servicos"
	@echo ""
	@echo "Airbyte (v2.x - deploy separado):"
	@echo "  make airbyte-install - Instala Airbyte via abctl"
	@echo "  make airbyte-status  - Verifica status do Airbyte"
	@echo "  make airbyte-stop    - Para o Airbyte"
	@echo "  make airbyte-creds   - Exibe credenciais do Airbyte"
	@echo ""
	@echo "DBT:"
	@echo "  make dbt-run        - Executa modelos DBT"
	@echo "  make dbt-test       - Executa testes DBT"
	@echo "  make dbt-docs       - Gera documentacao DBT"
	@echo "  make dbt-compile    - Compila modelos DBT"
	@echo "  make dbt-clean      - Limpa artefatos DBT"
	@echo "  make dbt-freshness  - Verifica freshness das sources"
	@echo "  make dbt-snapshot   - Executa snapshots (SCD Type 2)"
	@echo ""
	@echo "Database:"
	@echo "  make db-connect     - Conecta ao PostgreSQL"
	@echo "  make db-reset       - Reseta banco de dados (CUIDADO!)"
	@echo ""
	@echo "Manutencao:"
	@echo "  make clean          - Remove volumes e dados (CUIDADO!)"
	@echo "  make clean-logs     - Limpa logs do Airflow"
	@echo "  make setup          - Configura ambiente inicial"
	@echo ""
	@echo "URLs:"
	@echo "  Airflow:    http://localhost:8080"
	@echo "  Airbyte:    http://localhost:8000 (via abctl)"
	@echo "  MinIO:      http://localhost:9001"
	@echo "  Grafana:    http://localhost:3000"
	@echo "  Prometheus: http://localhost:9090"
	@echo ""

start:
	@echo "Iniciando servicos (PostgreSQL, Airflow, MinIO, DBT, Monitoring)..."
	$(DOCKER_COMPOSE) up -d
	@echo "Servicos iniciados!"
	@echo ""
	@echo "Aguarde alguns minutos para os servicos inicializarem completamente."
	@echo "Execute 'make status' para verificar o status."
	@echo ""
	@echo "NOTA: Airbyte roda separado. Execute 'make airbyte-install' se necessario."

stop:
	@echo "Parando todos os servicos..."
	$(DOCKER_COMPOSE) down
	@echo "Servicos parados!"

restart:
	@echo "Reiniciando todos os servicos..."
	$(DOCKER_COMPOSE) restart
	@echo "Servicos reiniciados!"

logs:
	@echo "Exibindo logs (Ctrl+C para sair)..."
	$(DOCKER_COMPOSE) logs -f

ps:
	@echo "Containers em execucao:"
	$(DOCKER_COMPOSE) ps

status:
	@echo "Verificando status dos servicos..."
	@echo ""
	@echo "PostgreSQL:"
	@docker exec postgres_warehouse pg_isready -U dataeng || echo "  Nao disponivel"
	@echo ""
	@echo "Airflow Webserver:"
	@curl -s -o /dev/null -w "  Status: %{http_code}\n" http://localhost:8080/health || echo "  Nao disponivel"
	@echo ""
	@echo "MinIO:"
	@curl -s -o /dev/null -w "  Status: %{http_code}\n" http://localhost:9000/minio/health/live || echo "  Nao disponivel"
	@echo ""
	@echo "Airbyte (abctl):"
	@curl -s -o /dev/null -w "  Status: %{http_code}\n" http://localhost:8000 || echo "  Nao disponivel (execute 'make airbyte-install')"
	@echo ""
	@echo "Grafana:"
	@curl -s -o /dev/null -w "  Status: %{http_code}\n" http://localhost:3000 || echo "  Nao disponivel"
	@echo ""
	@echo "Prometheus:"
	@curl -s -o /dev/null -w "  Status: %{http_code}\n" http://localhost:9090 || echo "  Nao disponivel"

# Airbyte Commands (v2.x via abctl)
airbyte-install:
	@echo "Instalando Airbyte via abctl..."
	@bash scripts/setup_airbyte.sh

airbyte-status:
	@echo "Status do Airbyte:"
	@abctl local status 2>/dev/null || echo "  abctl nao instalado. Execute 'make airbyte-install'"

airbyte-stop:
	@echo "Parando Airbyte..."
	@abctl local uninstall 2>/dev/null || echo "  abctl nao instalado"

airbyte-creds:
	@echo "Credenciais do Airbyte:"
	@abctl local credentials 2>/dev/null || echo "  abctl nao instalado"

# DBT Commands
dbt-run:
	@echo "Executando modelos DBT..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) run --profiles-dir /usr/app/dbt
	@echo "Modelos DBT executados!"

dbt-test:
	@echo "Executando testes DBT..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) test --profiles-dir /usr/app/dbt
	@echo "Testes DBT executados!"

dbt-docs:
	@echo "Gerando documentacao DBT..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) docs generate --profiles-dir /usr/app/dbt
	@echo "Documentacao gerada em dbt/target/!"

dbt-compile:
	@echo "Compilando modelos DBT..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) compile --profiles-dir /usr/app/dbt

dbt-clean:
	@echo "Limpando artefatos DBT..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) clean --profiles-dir /usr/app/dbt

dbt-freshness:
	@echo "Verificando freshness das sources..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) source freshness --profiles-dir /usr/app/dbt

dbt-snapshot:
	@echo "Executando snapshots (SCD Type 2)..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) snapshot --profiles-dir /usr/app/dbt

dbt-deps:
	@echo "Instalando dependencias DBT..."
	$(DOCKER_COMPOSE) run --rm $(DBT_CONTAINER) deps --profiles-dir /usr/app/dbt

# Database Commands
db-connect:
	@echo "Conectando ao PostgreSQL..."
	docker exec -it postgres_warehouse psql -U dataeng -d datawarehouse

db-reset:
	@echo "ATENCAO: Isso ira resetar TODOS os dados do banco!"
	@read -p "Tem certeza? (yes/no): " confirm; \
	if [ "$$confirm" = "yes" ]; then \
		echo "Resetando banco de dados..."; \
		docker exec -it postgres_warehouse psql -U dataeng -d datawarehouse -c "DROP SCHEMA bronze CASCADE; DROP SCHEMA silver CASCADE; DROP SCHEMA gold CASCADE;"; \
		docker exec -it postgres_warehouse psql -U dataeng -d datawarehouse -f /docker-entrypoint-initdb.d/01_create_schemas.sql; \
		echo "Banco resetado!"; \
	else \
		echo "Operacao cancelada."; \
	fi

# Maintenance Commands
clean:
	@echo "ATENCAO: Isso ira remover TODOS os volumes e dados!"
	@read -p "Tem certeza? (yes/no): " confirm; \
	if [ "$$confirm" = "yes" ]; then \
		echo "Removendo containers, volumes e dados..."; \
		$(DOCKER_COMPOSE) down -v; \
		echo "Limpeza concluida!"; \
	else \
		echo "Operacao cancelada."; \
	fi

clean-logs:
	@echo "Limpando logs do Airflow..."
	rm -rf airflow/logs/*
	@echo "Logs limpos!"

setup:
	@echo "Configurando ambiente inicial..."
	@echo "1. Criando arquivo .env..."
	@cp -n .env.example .env || echo "  .env ja existe"
	@echo "2. Criando diretorios necessarios..."
	@mkdir -p airflow/logs airflow/plugins dbt/target minio/data monitoring/prometheus monitoring/grafana/provisioning
	@echo "3. Definindo permissoes..."
	@chmod -R 777 airflow/logs || true
	@chmod +x scripts/setup_airbyte.sh || true
	@echo "Setup concluido!"
	@echo ""
	@echo "Proximos passos:"
	@echo "1. Edite o arquivo .env com suas credenciais"
	@echo "2. Execute 'make start' para iniciar os servicos"
	@echo "3. Execute 'make airbyte-install' para instalar Airbyte"
	@echo "4. Aguarde ~2 minutos para inicializacao"
	@echo "5. Acesse o Airflow em http://localhost:8080"
