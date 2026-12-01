#!/usr/bin/env bash
# Teste 1 - Acesso individual: um único cliente adquire, usa e libera o lock
source "$(dirname "$0")/_comum.sh"
zerar_recurso
echo "==> Teste 1: executando UM cliente"
"$PY" "$RAIZ/lock_client.py" --nome cliente-A --tempo 3
mostrar_resultado 1
