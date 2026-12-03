#!/usr/bin/env bash
set -euo pipefail

# Script para compilar y levantar Rincón Didáctico (servidor web + túnel cloudflared)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

WEB_PORT="${WEB_PORT:-8787}"
PUBLIC_PORT="${PUBLIC_PORT:-8788}"
BIN_PATH="/tmp/palabrea-target/debug/rincon-didactico"

SERVER_PID=""
TUNNEL_PID=""

cleanup() {
  echo ""
  echo "Deteniendo servicios..."
  if [[ -n "$TUNNEL_PID" ]] && kill -0 "$TUNNEL_PID" 2>/dev/null; then
    kill "$TUNNEL_PID" 2>/dev/null || true
  fi
  if [[ -n "$SERVER_PID" ]] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill "$SERVER_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

echo "Compilando Rincón Didáctico..."
cargo build

echo "Iniciando servidor web (Estudio: :$WEB_PORT | Portal Público: :$PUBLIC_PORT)..."
"$BIN_PATH" --web --puerto "$WEB_PORT" &
SERVER_PID=$!

sleep 1
if ! kill -0 "$SERVER_PID" 2>/dev/null; then
  echo "Error: el servidor web no pudo iniciarse."
  exit 1
fi

if command -v cloudflared >/dev/null 2>&1; then
  echo "Iniciando túnel público con cloudflared -> http://127.0.0.1:$PUBLIC_PORT ..."
  cloudflared tunnel --url "http://127.0.0.1:$PUBLIC_PORT" &
  TUNNEL_PID=$!
  wait "$SERVER_PID" "$TUNNEL_PID"
else
  echo "Aviso: 'cloudflared' no está instalado; solo se inició el servidor local."
  echo "Presiona Ctrl+C para detener el servidor."
  wait "$SERVER_PID"
fi
