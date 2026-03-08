# Dados de Exemplo

Este diretório contém dados de exemplo para o projeto de engenharia de dados.

## Estrutura

```
data/
├── raw/              # Dados brutos (CSV/JSON)
│   ├── sales.csv
│   ├── customers.csv
│   └── products.json
└── README.md
```

## Arquivos de Dados

### sales.csv
Dados de vendas com 50 registros de exemplo.

**Campos:**
- `id`: ID único da venda
- `date`: Data da venda
- `product_id`: ID do produto vendido
- `customer_id`: ID do cliente
- `quantity`: Quantidade vendida
- `amount`: Valor total da venda
- `status`: Status da venda (completed, pending, cancelled)

### customers.csv
Dados de clientes com 20 registros de exemplo.

**Campos:**
- `id`: ID único do cliente
- `name`: Nome completo
- `email`: Email do cliente
- `country`: País
- `city`: Cidade
- `created_at`: Data de cadastro
- `is_active`: Status ativo/inativo

### products.json
Dados de produtos em formato JSON com 10 produtos de exemplo.

**Campos:**
- `id`: ID único do produto
- `name`: Nome do produto
- `category`: Categoria principal
- `subcategory`: Subcategoria
- `price`: Preço de venda
- `cost`: Custo do produto
- `supplier`: Fornecedor
- `stock_quantity`: Quantidade em estoque
- `is_available`: Disponibilidade
- `created_at`: Data de cadastro

## Como Usar

### Upload para MinIO

Use o script `scripts/upload_to_minio.py` para fazer upload destes arquivos para o MinIO:

```bash
python scripts/upload_to_minio.py
```

### Configurar no Airbyte

1. Acesse http://localhost:8000
2. Configure um Source do tipo "File" apontando para o MinIO
3. Configure um Destination para PostgreSQL (schema bronze)
4. Crie conexões para cada arquivo

### Validar Dados

Após a ingestão via Airbyte, valide os dados no PostgreSQL:

```sql
-- Conectar ao banco
\c datawarehouse

-- Verificar dados bronze
SELECT COUNT(*) FROM bronze.raw_sales;
SELECT COUNT(*) FROM bronze.raw_customers;
SELECT COUNT(*) FROM bronze.raw_products;
```

## Relacionamentos

- `sales.product_id` → `products.id`
- `sales.customer_id` → `customers.id`

Estes relacionamentos serão explorados nas camadas Silver e Gold via DBT.
