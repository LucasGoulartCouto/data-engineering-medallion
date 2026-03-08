# PostgreSQL - Data Warehouse

Este diretório contém os scripts de inicialização do PostgreSQL utilizado como Data Warehouse.

## Estrutura

```
postgres/
├── init/
│   └── 01_create_schemas.sql    # Script de inicialização dos schemas
└── README.md
```

## Schemas Criados

### Arquitetura Medalhão

- **bronze**: Dados brutos ingeridos pelo Airbyte sem transformação
- **silver**: Dados limpos, padronizados e validados via DBT
- **gold**: Dados agregados e prontos para consumo/análise

### Outros Schemas

- **airbyte**: Utilizado pelo Airbyte para controle de sincronização
- **public**: Schema padrão do PostgreSQL

## Bancos de Dados

- **datawarehouse**: Banco principal com as camadas medalhão
- **airflow**: Banco de metadados do Apache Airflow
- **airbyte**: Banco de metadados do Airbyte

## Conexão

```bash
# Via docker exec
docker exec -it postgres_warehouse psql -U dataeng -d datawarehouse

# Via psql local
psql -h localhost -p 5432 -U dataeng -d datawarehouse
```

**Credenciais padrão** (definidas no .env):
- Usuário: `dataeng`
- Senha: `dataeng_password`
- Banco: `datawarehouse`
- Porta: `5432`

## Scripts de Inicialização

Os scripts na pasta `init/` são executados automaticamente na primeira vez que o container PostgreSQL é iniciado, em ordem alfabética.

### 01_create_schemas.sql

Cria:
- Schemas (bronze, silver, gold, airbyte)
- Bancos de dados (airflow, airbyte)
- Tabelas iniciais na camada bronze
- Índices para otimização
- Permissões necessárias
