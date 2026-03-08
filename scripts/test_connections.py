#!/usr/bin/env python3
"""
Script para testar conexões com todos os serviços
Valida se PostgreSQL, MinIO, Airflow e Airbyte estão acessíveis
"""

import os
import sys
import psycopg2
import requests
from minio import Minio
from minio.error import S3Error

# Cores para output
GREEN = '\033[92m'
RED = '\033[91m'
YELLOW = '\033[93m'
RESET = '\033[0m'


def test_postgres():
    """Testa conexão com PostgreSQL"""
    print(f"\n{'='*50}")
    print("🔍 Testando PostgreSQL...")
    print(f"{'='*50}")

    try:
        conn = psycopg2.connect(
            host=os.getenv('POSTGRES_HOST', 'localhost'),
            port=os.getenv('POSTGRES_PORT', '5432'),
            user=os.getenv('POSTGRES_USER', 'dataeng'),
            password=os.getenv('POSTGRES_PASSWORD', 'dataeng_password'),
            database=os.getenv('POSTGRES_DB', 'datawarehouse')
        )

        cursor = conn.cursor()

        # Testar conexão
        cursor.execute('SELECT version();')
        version = cursor.fetchone()[0]
        print(f"{GREEN}✓ Conexão bem-sucedida!{RESET}")
        print(f"  Versão: {version[:50]}...")

        # Verificar schemas
        cursor.execute("""
            SELECT schema_name
            FROM information_schema.schemata
            WHERE schema_name IN ('bronze', 'silver', 'gold', 'airbyte')
            ORDER BY schema_name;
        """)
        schemas = [row[0] for row in cursor.fetchall()]
        print(f"\n  Schemas encontrados: {', '.join(schemas)}")

        # Verificar tabelas bronze
        cursor.execute("""
            SELECT table_name
            FROM information_schema.tables
            WHERE table_schema = 'bronze'
            ORDER BY table_name;
        """)
        tables = [row[0] for row in cursor.fetchall()]
        print(f"  Tabelas bronze: {', '.join(tables) if tables else 'Nenhuma'}")

        cursor.close()
        conn.close()
        return True

    except Exception as e:
        print(f"{RED}❌ Erro: {e}{RESET}")
        return False


def test_minio():
    """Testa conexão com MinIO"""
    print(f"\n{'='*50}")
    print("🔍 Testando MinIO...")
    print(f"{'='*50}")

    try:
        client = Minio(
            os.getenv('MINIO_ENDPOINT', 'localhost:9000'),
            access_key=os.getenv('MINIO_ROOT_USER', 'minioadmin'),
            secret_key=os.getenv('MINIO_ROOT_PASSWORD', 'minioadmin123'),
            secure=False
        )

        # Listar buckets
        buckets = client.list_buckets()
        print(f"{GREEN}✓ Conexão bem-sucedida!{RESET}")
        print(f"  Buckets encontrados: {len(buckets)}")

        for bucket in buckets:
            print(f"    - {bucket.name} (criado em {bucket.creation_date})")

            # Contar objetos no bucket
            try:
                objects = list(client.list_objects(bucket.name))
                print(f"      → {len(objects)} arquivo(s)")
            except:
                pass

        return True

    except Exception as e:
        print(f"{RED}❌ Erro: {e}{RESET}")
        return False


def test_airflow():
    """Testa conexão com Airflow"""
    print(f"\n{'='*50}")
    print("🔍 Testando Airflow...")
    print(f"{'='*50}")

    try:
        url = 'http://localhost:8080/health'
        response = requests.get(url, timeout=5)

        if response.status_code == 200:
            print(f"{GREEN}✓ Airflow está acessível!{RESET}")
            print(f"  URL: http://localhost:8080")
            print(f"  Status: {response.status_code}")

            # Tentar obter informações da API
            try:
                health_data = response.json()
                print(f"  Status do serviço: {health_data.get('metadatabase', {}).get('status', 'N/A')}")
            except:
                pass

            return True
        else:
            print(f"{YELLOW}⚠️  Airflow respondeu mas com status: {response.status_code}{RESET}")
            return False

    except requests.exceptions.ConnectionError:
        print(f"{RED}❌ Não foi possível conectar ao Airflow{RESET}")
        print(f"  Certifique-se de que o serviço está rodando em http://localhost:8080")
        return False
    except Exception as e:
        print(f"{RED}❌ Erro: {e}{RESET}")
        return False


def test_airbyte():
    """Testa conexao com Airbyte (v2.x via abctl)"""
    print(f"\n{'='*50}")
    print("Testando Airbyte (v2.x via abctl)...")
    print(f"{'='*50}")

    try:
        url = 'http://localhost:8000'
        response = requests.get(url, timeout=5)

        if response.status_code in [200, 302]:
            print(f"{GREEN}Airbyte esta acessivel!{RESET}")
            print(f"  URL: http://localhost:8000")
            print(f"  Status: {response.status_code}")
            return True
        else:
            print(f"{YELLOW}Airbyte respondeu mas com status: {response.status_code}{RESET}")
            return False

    except requests.exceptions.ConnectionError:
        print(f"{RED}Nao foi possivel conectar ao Airbyte{RESET}")
        print(f"  Airbyte roda via abctl (separado do docker-compose)")
        print(f"  Instale com: make airbyte-install")
        print(f"  Ou: bash scripts/setup_airbyte.sh")
        return False
    except Exception as e:
        print(f"{RED}Erro: {e}{RESET}")
        return False


def main():
    """Executa todos os testes de conexão"""
    print(f"\n{'#'*50}")
    print("#  TESTE DE CONEXÕES - DATA ENGINEERING PROJECT  #")
    print(f"{'#'*50}")

    results = {
        'PostgreSQL': test_postgres(),
        'MinIO': test_minio(),
        'Airflow': test_airflow(),
        'Airbyte': test_airbyte(),
    }

    # Sumário
    print(f"\n{'='*50}")
    print("📊 SUMÁRIO DOS TESTES")
    print(f"{'='*50}\n")

    for service, status in results.items():
        status_icon = f"{GREEN}✓{RESET}" if status else f"{RED}❌{RESET}"
        status_text = "OK" if status else "FALHOU"
        print(f"  {status_icon} {service:20s} - {status_text}")

    total = len(results)
    passed = sum(results.values())

    print(f"\n{'='*50}")
    print(f"Total: {passed}/{total} serviços acessíveis")
    print(f"{'='*50}\n")

    if passed == total:
        print(f"{GREEN}✓ Todos os serviços estão funcionando!{RESET}\n")
        return 0
    else:
        print(f"{YELLOW}⚠️  Alguns serviços não estão acessíveis.{RESET}")
        print(f"Execute 'make start' para iniciar os serviços.\n")
        return 1


if __name__ == '__main__':
    sys.exit(main())
