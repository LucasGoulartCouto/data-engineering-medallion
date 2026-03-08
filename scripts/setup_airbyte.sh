#!/bin/bash
# ===================================
# Airbyte Setup via abctl
# Instala e configura Airbyte 2.x OSS
# ===================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "========================================"
echo "  Airbyte 2.x - Setup via abctl"
echo "========================================"
echo ""

# 1. Check prerequisites
echo -e "${YELLOW}[1/5] Verificando pre-requisitos...${NC}"

if ! command -v docker &> /dev/null; then
    echo -e "${RED}Docker nao encontrado. Instale Docker Desktop primeiro.${NC}"
    exit 1
fi
echo -e "${GREEN}  Docker: OK${NC}"

# 2. Install abctl
echo ""
echo -e "${YELLOW}[2/5] Instalando abctl...${NC}"

if command -v abctl &> /dev/null; then
    ABCTL_VERSION=$(abctl version 2>/dev/null || echo "unknown")
    echo -e "${GREEN}  abctl ja instalado: ${ABCTL_VERSION}${NC}"
else
    echo "  Instalando abctl..."
    if [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS
        brew tap airbytehq/tap 2>/dev/null || true
        brew install abctl
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        # Linux
        curl -LsfS https://get.airbyte.com | bash -
    elif [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]]; then
        # Windows (Git Bash / WSL)
        echo -e "${YELLOW}  No Windows, instale via:"
        echo "    winget install airbytehq.abctl"
        echo -e "  Ou baixe de: https://github.com/airbytehq/abctl/releases${NC}"
        echo ""
        echo "  Apos instalar, execute este script novamente."
        exit 1
    fi
    echo -e "${GREEN}  abctl instalado com sucesso!${NC}"
fi

# 3. Install Airbyte
echo ""
echo -e "${YELLOW}[3/5] Instalando Airbyte (pode levar ate 30 min na primeira vez)...${NC}"

# Check if already running
if curl -s -o /dev/null -w "%{http_code}" http://localhost:8000 2>/dev/null | grep -q "200\|302"; then
    echo -e "${GREEN}  Airbyte ja esta rodando em http://localhost:8000${NC}"
else
    echo "  Iniciando instalacao..."
    abctl local install --low-resource-mode
    echo -e "${GREEN}  Airbyte instalado!${NC}"
fi

# 4. Set credentials
echo ""
echo -e "${YELLOW}[4/5] Configurando credenciais...${NC}"

# Load .env if exists
if [ -f "$(dirname "$0")/../.env" ]; then
    source "$(dirname "$0")/../.env"
fi

AIRBYTE_PWD="${AIRBYTE_PASSWORD:-airbyte_secure_password}"
abctl local credentials --password "$AIRBYTE_PWD" 2>/dev/null || true
echo -e "${GREEN}  Credenciais configuradas${NC}"

# 5. Show connection info
echo ""
echo -e "${YELLOW}[5/5] Informacoes de conexao...${NC}"
echo ""
echo "========================================"
echo -e "${GREEN}  Airbyte esta pronto!${NC}"
echo "========================================"
echo ""
echo "  UI:       http://localhost:8000"
echo "  Usuario:  airbyte"
echo "  Senha:    ${AIRBYTE_PWD}"
echo ""
echo "  Para conectar ao PostgreSQL do projeto:"
echo "    Host:     host.docker.internal (Mac/Win) ou 172.17.0.1 (Linux)"
echo "    Port:     5432"
echo "    Database: datawarehouse"
echo "    Schema:   bronze"
echo "    User:     ${POSTGRES_USER:-dataeng}"
echo "    Password: (ver arquivo .env)"
echo ""
echo "  Comandos uteis:"
echo "    abctl local status     - Ver status"
echo "    abctl local credentials - Ver/alterar credenciais"
echo "    abctl local uninstall  - Remover Airbyte"
echo ""
echo "  Proximo passo:"
echo "    1. Acesse http://localhost:8000"
echo "    2. Crie Source (File CSV/JSON)"
echo "    3. Crie Destination (PostgreSQL)"
echo "    4. Configure as conexoes (ver airbyte/README.md)"
echo ""
