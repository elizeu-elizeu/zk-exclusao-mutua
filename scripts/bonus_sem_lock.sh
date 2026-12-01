#!/usr/bin/env bash
# BÔNUS - Contraprova: os mesmos 3 clientes SEM o lock do ZooKeeper.
# Todos leem o contador antes de alguém escrever -> atualizações perdidas.
source "$(dirname "$0")/_comum.sh"
zerar_recurso
echo "==> Bônus: 3 clientes SEM exclusão mútua"
for nome in cliente-A cliente-B cliente-C; do
  "$PY" "$RAIZ/lock_client.py" --nome "$nome" --tempo 4 --sem-lock &
  sleep 0.3
done
wait
mostrar_resultado "3, mas deve sair 1 (condição de corrida)"
