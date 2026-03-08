# DBT - Data Build Tool

Este diretório contém o projeto DBT para transformações de dados na arquitetura medalhão.

## Estrutura

```
dbt/
├── dbt_project.yml       # Configuração do projeto
├── profiles.yml          # Configuração de conexões
├── models/               # Modelos SQL
│   ├── bronze/          # Camada Bronze
│   ├── silver/          # Camada Silver
│   └── gold/            # Camada Gold
├── macros/              # Macros reutilizáveis
├── seeds/               # Dados estáticos (CSV)
├── tests/               # Testes customizados
└── README.md
```

## Camadas Medalhão

### Bronze (Raw Data)
Dados brutos extraídos do Airbyte com transformação mínima.

**Modelos:**
- `bronze_sales.sql` - Vendas raw
- `bronze_customers.sql` - Clientes raw
- `bronze_products.sql` - Produtos raw

### Silver (Cleaned Data)
Dados limpos, padronizados e validados.

**Modelos:**
- `silver_sales.sql` - Vendas limpas com validações
- `silver_customers.sql` - Clientes padronizados
- `silver_products.sql` - Produtos com campos calculados

### Gold (Business Metrics)
Dados agregados e prontos para consumo analítico.

**Modelos:**
- `gold_sales_summary.sql` - Sumário de vendas por dia/produto
- `gold_customer_metrics.sql` - Métricas de clientes (RFM, CLV)
- `gold_product_performance.sql` - Performance de produtos

## Comandos DBT

### Executar transformações

```bash
# Todas as camadas
docker-compose run dbt run

# Apenas uma camada específica
docker-compose run dbt run --select bronze
docker-compose run dbt run --select silver
docker-compose run dbt run --select gold

# Modelo específico
docker-compose run dbt run --select silver_sales
```

### Executar testes

```bash
# Todos os testes
docker-compose run dbt test

# Testes de um modelo específico
docker-compose run dbt test --select silver_sales
```

### Gerar documentação

```bash
# Gerar docs
docker-compose run dbt docs generate

# Servir docs (localmente)
docker-compose run dbt docs serve --port 8080
```

### Outros comandos úteis

```bash
# Compilar modelos sem executar
docker-compose run dbt compile

# Debug de configuração
docker-compose run dbt debug

# Listar modelos
docker-compose run dbt ls

# Limpar artefatos
docker-compose run dbt clean
```

## Workflow Recomendado

1. **Ingestão**: Airbyte carrega dados raw para schema `bronze`
2. **Bronze**: DBT extrai JSONB para colunas estruturadas
3. **Silver**: DBT limpa, valida e padroniza dados
4. **Gold**: DBT agrega e calcula métricas de negócio

## Testes de Qualidade

O projeto inclui testes de qualidade de dados:

- **Uniqueness**: IDs únicos
- **Not Null**: Campos obrigatórios
- **Relationships**: Integridade referencial
- **Accepted Values**: Validação de enums

Execute `dbt test` para validar a qualidade dos dados.

## Materialização

- **Bronze**: `table` (dados raw persistidos)
- **Silver**: `table` (dados limpos persistidos)
- **Gold**: `table` (agregações persistidas)

Para dados incrementais, considere usar `materialized='incremental'`.

## Variáveis de Ambiente

Configuradas em `profiles.yml`:
- **Host**: postgres
- **Database**: datawarehouse
- **Schemas**: bronze, silver, gold
- **User/Password**: definidos no .env
