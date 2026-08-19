#!/usr/bin/env bash
# Despliega el backend a Oracle Free Tier (o cualquier VPS con Docker) vía SSH.
#
# Uso:
#   ./deploy.sh <usuario@IP> [ruta_clave_ssh]
#   ./deploy.sh ubuntu@123.123.123.123
#   ./deploy.sh ubuntu@123.123.123.123 ~/.ssh/otra.pem
set -euo pipefail

# --- Argumentos ---------------------------------------------------------------
DEST="${1:-}"
KEY="${2:-$HOME/.ssh/oracle.pem}"
SERVER_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REMOTE_DIR="/opt/botv"

if [[ -z "$DEST" ]]; then
    echo "Uso: $0 <usuario@IP> [ruta_clave_ssh]"
    echo "Ejemplo: $0 ubuntu@123.123.123.123"
    exit 1
fi

echo "==> 1/4 Sincronizando $SERVER_DIR a $DEST:$REMOTE_DIR"
ssh -i "$KEY" "$DEST" "mkdir -p $REMOTE_DIR"
rsync -avz --delete \
    --exclude '.venv' \
    --exclude '__pycache__' \
    --exclude '*.pyc' \
    --exclude '.env' \
    -e "ssh -i $KEY" \
    "$SERVER_DIR/" "$DEST:$REMOTE_DIR/"

echo "==> 2/4 Preparando .env de producción"
if [[ -f "$SERVER_DIR/.env" ]]; then
    scp -q -i "$KEY" "$SERVER_DIR/.env" "$DEST:$REMOTE_DIR/.env"
else
    ssh -i "$KEY" "$DEST" "test -f $REMOTE_DIR/.env || cp $REMOTE_DIR/.env.example $REMOTE_DIR/.env"
fi

echo "==> 3/4 Build + arranque de contenedores"
ssh -i "$KEY" "$DEST" "cd $REMOTE_DIR && docker compose up -d --build"

echo "==> 4/4 Comprobando salud"
sleep 6
HOST_IP="$(echo "$DEST" | cut -d@ -f2)"
curl -sf "http://$HOST_IP:8000/health/" || { echo "Error: no responde el healthcheck en $HOST_IP:8000"; exit 1; }
echo
echo "Deploy completado: http://$HOST_IP:8000/health/"