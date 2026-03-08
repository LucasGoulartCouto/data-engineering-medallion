import os
import random
from datetime import datetime, timedelta
import pandas as pd
from faker import Faker

# Inicializa o gerador de dados falsos
fake = Faker('pt_BR')

# Garante que a pasta de destino exista
OUTPUT_DIR = os.path.join("data", "raw")
os.makedirs(OUTPUT_DIR, exist_ok=True)

def generate_customers(num_records=100):
    print(f"Gerando {num_records} clientes...")
    data = []
    for i in range(1, num_records + 1):
        data.append({
            "customer_id": i,
            "name": fake.name(),
            "email": fake.email(),
            "city": fake.city(),
            "state": fake.state_abbr(),
            "created_at": fake.date_time_between(start_date="-2y", end_date="now").isoformat()
        })
    df = pd.DataFrame(data)
    df.to_csv(os.path.join(OUTPUT_DIR, "raw_customers.csv"), index=False)
    return df

def generate_products(num_records=20):
    print(f"Gerando {num_records} produtos...")
    categories = ["Eletrônicos", "Móveis", "Roupas", "Alimentos", "Livros"]
    data = []
    for i in range(1, num_records + 1):
        data.append({
            "product_id": i,
            "product_name": fake.word().capitalize() + " " + fake.word().capitalize(),
            "category": random.choice(categories),
            "price": round(random.uniform(10.0, 1500.0), 2)
        })
    df = pd.DataFrame(data)
    df.to_csv(os.path.join(OUTPUT_DIR, "raw_products.csv"), index=False)
    return df

def generate_sales(customers_df, products_df, num_records=500):
    print(f"Gerando {num_records} vendas...")
    data = []
    customer_ids = customers_df['customer_id'].tolist()
    product_ids = products_df['product_id'].tolist()
    
    for i in range(1, num_records + 1):
        # Gera uma data de venda nos últimos 30 dias para simularmos ingestão diária
        sale_date = fake.date_time_between(start_date="-30d", end_date="now")
        data.append({
            "sale_id": i,
            "customer_id": random.choice(customer_ids),
            "product_id": random.choice(product_ids),
            "quantity": random.randint(1, 5),
            "sale_date": sale_date.isoformat(),
            "status": random.choices(["completed", "pending", "cancelled"], weights=[0.8, 0.15, 0.05])[0]
        })
    df = pd.DataFrame(data)
    df.to_csv(os.path.join(OUTPUT_DIR, "raw_sales.csv"), index=False)
    return df

if __name__ == "__main__":
    print("Iniciando geração de dados mockados...")
    df_customers = generate_customers(100)
    df_products = generate_products(20)
    generate_sales(df_customers, df_products, 500)
    print(f"Sucesso! Arquivos CSV gerados na pasta: {OUTPUT_DIR}")