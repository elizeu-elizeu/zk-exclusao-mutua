#!/usr/bin/env bash
# Teste 2 - Acesso concorrente: três clientes pedem o lock quase ao mesmo tempo
source "$(dirname "$0")/_comum.sh"
zerar_recurso
echo "==> Teste 2: disparando 3 clientes com 0,3 s de intervalo"
for nome in cliente-A cliente-B cliente-C; do
  "$PY" "$RAIZ/lock_client.py" --nome "$nome" --tempo 4 &
  sleep 0.3
done
wait
mostrar_resultado 3
