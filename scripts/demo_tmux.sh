#!/usr/bin/env bash
# Abre 4 painéis no tmux: monitor da fila + 3 clientes em terminais separados.
# Os 3 clientes partem no mesmo instante (sincronizados pelo relógio).
source "$(dirname "$0")/_comum.sh"
zerar_recurso
S=demo-lock
tmux kill-session -t $S 2>/dev/null || true
INICIO=$(( $(date +%s) + 3 ))   # todos começam daqui a 3 s
cmd() { echo "while [ \$(date +%s) -lt $INICIO ]; do sleep 0.05; done; $PY $RAIZ/lock_client.py --nome $1 --tempo 4; exec bash"; }

tmux new-session  -d -s $S -x 220 -y 50 "$PY $RAIZ/monitor.py"
tmux split-window -h -t $S "$(cmd cliente-A)"
tmux split-window -v -t $S "$(cmd cliente-B)"
tmux split-window -v -t $S "$(cmd cliente-C)"
tmux select-layout -t $S tiled
tmux attach -t $S
