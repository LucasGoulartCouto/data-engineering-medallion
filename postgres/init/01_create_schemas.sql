-- ===================================
-- Script de Inicializacao PostgreSQL
-- Cria schemas para arquitetura medallion
-- ===================================

-- Conectar ao banco de dados principal
\c datawarehouse

-- Criar schemas para camadas medallion
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;

-- Criar schema para Airbyte
CREATE SCHEMA IF NOT EXISTS airbyte;

-- Comentarios nos schemas
COMMENT ON SCHEMA bronze IS 'Camada Bronze - Dados brutos ingeridos sem transformacao';
COMMENT ON SCHEMA silver IS 'Camada Silver - Dados limpos e padronizados';
COMMENT ON SCHEMA gold IS 'Camada Gold - Dados agregados e prontos para consumo';
COMMENT ON SCHEMA airbyte IS 'Schema utilizado pelo Airbyte para controle de ingestao';

-- Criar banco de dados Airflow (se nao existir)
SELECT 'CREATE DATABASE airflow'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'airflow')\gexec

-- Criar banco de dados Airbyte (se nao existir)
SELECT 'CREATE DATABASE airbyte'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'airbyte')\gexec

-- Garantir permissoes
GRANT ALL PRIVILEGES ON SCHEMA bronze TO dataeng;
GRANT ALL PRIVILEGES ON SCHEMA silver TO dataeng;
GRANT ALL PRIVILEGES ON SCHEMA gold TO dataeng;
GRANT ALL PRIVILEGES ON SCHEMA airbyte TO dataeng;

-- ===================================
-- Tabelas Bronze (populadas pelo Airbyte)
-- ===================================
CREATE TABLE IF NOT EXISTS bronze.raw_sales (
    _airbyte_ab_id VARCHAR(256),
    _airbyte_emitted_at TIMESTAMP,
    _airbyte_data JSONB
);

CREATE TABLE IF NOT EXISTS bronze.raw_customers (
    _airbyte_ab_id VARCHAR(256),
    _airbyte_emitted_at TIMESTAMP,
    _airbyte_data JSONB
);

CREATE TABLE IF NOT EXISTS bronze.raw_products (
    _airbyte_ab_id VARCHAR(256),
    _airbyte_emitted_at TIMESTAMP,
    _airbyte_data JSONB
);

-- ===================================
-- Indexes Bronze (ingestao)
-- ===================================
CREATE INDEX IF NOT EXISTS idx_raw_sales_emitted ON bronze.raw_sales(_airbyte_emitted_at);
CREATE INDEX IF NOT EXISTS idx_raw_customers_emitted ON bronze.raw_customers(_airbyte_emitted_at);
CREATE INDEX IF NOT EXISTS idx_raw_products_emitted ON bronze.raw_products(_airbyte_emitted_at);

-- Index GIN para queries JSONB
CREATE INDEX IF NOT EXISTS idx_raw_sales_data ON bronze.raw_sales USING GIN (_airbyte_data);
CREATE INDEX IF NOT EXISTS idx_raw_customers_data ON bronze.raw_customers USING GIN (_airbyte_data);
CREATE INDEX IF NOT EXISTS idx_raw_products_data ON bronze.raw_products USING GIN (_airbyte_data);

-- Comentarios nas tabelas
COMMENT ON TABLE bronze.raw_sales IS 'Dados brutos de vendas ingeridos pelo Airbyte';
COMMENT ON TABLE bronze.raw_customers IS 'Dados brutos de clientes ingeridos pelo Airbyte';
COMMENT ON TABLE bronze.raw_products IS 'Dados brutos de produtos ingeridos pelo Airbyte';

-- ===================================
-- Funcao para criar indexes pos-DBT (executar apos dbt run)
-- ===================================
CREATE OR REPLACE FUNCTION create_post_dbt_indexes() RETURNS VOID AS $$
BEGIN
    -- Silver layer indexes
    IF EXISTS (SELECT FROM information_schema.tables WHERE table_schema = 'silver' AND table_name = 'silver_sales') THEN
        CREATE INDEX IF NOT EXISTS idx_silver_sales_date ON silver.silver_sales(date);
        CREATE INDEX IF NOT EXISTS idx_silver_sales_product_id ON silver.silver_sales(product_id);
        CREATE INDEX IF NOT EXISTS idx_silver_sales_customer_id ON silver.silver_sales(customer_id);
        CREATE INDEX IF NOT EXISTS idx_silver_sales_status ON silver.silver_sales(status);
        CREATE INDEX IF NOT EXISTS idx_silver_sales_loaded_at ON silver.silver_sales(loaded_at);
    END IF;

    IF EXISTS (SELECT FROM information_schema.tables WHERE table_schema = 'silver' AND table_name = 'silver_customers') THEN
        CREATE INDEX IF NOT EXISTS idx_silver_customers_email ON silver.silver_customers(email);
        CREATE INDEX IF NOT EXISTS idx_silver_customers_country ON silver.silver_customers(country);
        CREATE INDEX IF NOT EXISTS idx_silver_customers_active ON silver.silver_customers(is_active);
    END IF;

    IF EXISTS (SELECT FROM information_schema.tables WHERE table_schema = 'silver' AND table_name = 'silver_products') THEN
        CREATE INDEX IF NOT EXISTS idx_silver_products_category ON silver.silver_products(category);
        CREATE INDEX IF NOT EXISTS idx_silver_products_supplier ON silver.silver_products(supplier);
        CREATE INDEX IF NOT EXISTS idx_silver_products_available ON silver.silver_products(is_available);
    END IF;

    -- Gold layer indexes
    IF EXISTS (SELECT FROM information_schema.tables WHERE table_schema = 'gold' AND table_name = 'gold_sales_summary') THEN
        CREATE INDEX IF NOT EXISTS idx_gold_sales_date ON gold.gold_sales_summary(date);
        CREATE INDEX IF NOT EXISTS idx_gold_sales_product_id ON gold.gold_sales_summary(product_id);
        CREATE INDEX IF NOT EXISTS idx_gold_sales_status ON gold.gold_sales_summary(status);
        CREATE INDEX IF NOT EXISTS idx_gold_sales_category ON gold.gold_sales_summary(product_category);
    END IF;

    IF EXISTS (SELECT FROM information_schema.tables WHERE table_schema = 'gold' AND table_name = 'gold_customer_metrics') THEN
        CREATE INDEX IF NOT EXISTS idx_gold_customers_segment ON gold.gold_customer_metrics(customer_segment);
        CREATE INDEX IF NOT EXISTS idx_gold_customers_status ON gold.gold_customer_metrics(customer_status);
        CREATE INDEX IF NOT EXISTS idx_gold_customers_country ON gold.gold_customer_metrics(country);
    END IF;

    IF EXISTS (SELECT FROM information_schema.tables WHERE table_schema = 'gold' AND table_name = 'gold_product_performance') THEN
        CREATE INDEX IF NOT EXISTS idx_gold_products_segment ON gold.gold_product_performance(product_segment);
        CREATE INDEX IF NOT EXISTS idx_gold_products_stock_status ON gold.gold_product_performance(stock_status);
        CREATE INDEX IF NOT EXISTS idx_gold_products_category ON gold.gold_product_performance(category);
    END IF;

    RAISE NOTICE 'Post-DBT indexes created successfully';
END;
$$ LANGUAGE plpgsql;

\echo 'Schemas, tabelas e indexes criados com sucesso!'
