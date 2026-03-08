#!/usr/bin/env python3
"""
Script para upload de arquivos CSV/JSON para MinIO
Faz upload dos dados de exemplo para o bucket raw-data
"""

import os
import sys
from pathlib import Path
from minio import Minio
from minio.error import S3Error

# Configurações MinIO
MINIO_ENDPOINT = os.getenv('MINIO_ENDPOINT', 'localhost:9000')
MINIO_ACCESS_KEY = os.getenv('MINIO_ROOT_USER', 'minioadmin')
MINIO_SECRET_KEY = os.getenv('MINIO_ROOT_PASSWORD', 'minioadmin123')
BUCKET_NAME = os.getenv('MINIO_BUCKET_RAW', 'raw-data')

# Diretório com dados
DATA_DIR = Path(__file__).parent.parent / 'data' / 'raw'


def upload_files_to_minio():
    """Faz upload dos arquivos de dados para o MinIO"""

    # Conectar ao MinIO
    print(f"🔌 Conectando ao MinIO em {MINIO_ENDPOINT}...")
    client = Minio(
        MINIO_ENDPOINT,
        access_key=MINIO_ACCESS_KEY,
        secret_key=MINIO_SECRET_KEY,
        secure=False  # Para desenvolvimento local
    )

    # Verificar se o bucket existe
    if not client.bucket_exists(BUCKET_NAME):
        print(f"⚠️  Bucket '{BUCKET_NAME}' não existe. Criando...")
        client.make_bucket(BUCKET_NAME)
        print(f"✓ Bucket '{BUCKET_NAME}' criado!")
    else:
        print(f"✓ Bucket '{BUCKET_NAME}' já existe.")

    # Listar arquivos para upload
    files_to_upload = [
        'sales.csv',
        'customers.csv',
        'products.json'
    ]

    print(f"\n📤 Fazendo upload de {len(files_to_upload)} arquivos...\n")

    uploaded_count = 0
    for filename in files_to_upload:
        file_path = DATA_DIR / filename

        if not file_path.exists():
            print(f"❌ Arquivo não encontrado: {file_path}")
            continue

        try:
            # Upload do arquivo
            client.fput_object(
                BUCKET_NAME,
                filename,
                str(file_path),
            )

            file_size = file_path.stat().st_size / 1024  # KB
            print(f"✓ {filename} ({file_size:.2f} KB) - Upload concluído!")
            uploaded_count += 1

        except S3Error as e:
            print(f"❌ Erro ao fazer upload de {filename}: {e}")
            continue

    print(f"\n{'='*50}")
    print(f"✓ Upload concluído! {uploaded_count}/{len(files_to_upload)} arquivos enviados.")
    print(f"{'='*50}\n")

    # Listar arquivos no bucket
    print("📋 Arquivos no bucket:")
    try:
        objects = client.list_objects(BUCKET_NAME)
        for obj in objects:
            print(f"  - {obj.object_name} ({obj.size} bytes)")
    except S3Error as e:
        print(f"❌ Erro ao listar arquivos: {e}")

    print(f"\n🌐 Acesse o MinIO Console em: http://localhost:9001")
    print(f"   Usuário: {MINIO_ACCESS_KEY}")
    print(f"   Senha: {MINIO_SECRET_KEY}\n")


if __name__ == '__main__':
    try:
        upload_files_to_minio()
        sys.exit(0)
    except Exception as e:
        print(f"\n❌ Erro fatal: {e}")
        sys.exit(1)
