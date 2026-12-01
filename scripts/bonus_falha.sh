#!/usr/bin/env bash
# BÔNUS - Tolerância a falha: cliente-A morre DENTRO da seção crítica sem liberar.
# Como o znode é efêmero, o ZooKeeper o apaga quando a sessão de A expira
# (~6 s) e o cliente-B recebe o lock sem intervenção manual.
source "$(dirname "$0")/_comum.sh"
zerar_recurso
echo "==> Bônus: cliente-A vai falhar dentro da seção crítica"
"$PY" "$RAIZ/lock_client.py" --nome cliente-A --tempo 2 --falhar &
sleep 0.3
"$PY" "$RAIZ/lock_client.py" --nome cliente-B --tempo 3 &
sleep 0.3
"$PY" "$RAIZ/lock_client.py" --nome cliente-C --tempo 3 &
wait
mostrar_resultado "2 (A morreu antes de escrever)"
