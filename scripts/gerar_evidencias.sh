#!/usr/bin/env bash
# Roda a Etapa 1 e todos os testes, gravando cada saída em evidencias/.
# No fim gera evidencias.tar.gz (é esse arquivo que vira os prints dos slides).
source "$(dirname "$0")/_comum.sh"
OUT="$RAIZ/evidencias"
ZK="$ZK_HOME/bin"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$RAIZ"

# run <arquivo> <comando...>: grava "$ comando" + saída
run() {
  local f="$OUT/$1"; shift
  echo "\$ $*" | sed "s#$HOME#~#g" >> "$f"
  "$@" >> "$f" 2>&1
  echo >> "$f"
}
# run_sh <arquivo> "<linha de comando com pipe>"
run_sh() {
  local f="$OUT/$1"; shift
  echo "\$ $1" >> "$f"
  bash -c "$1" >> "$f" 2>&1
  echo >> "$f"
}
# zkcli <arquivo> <comando do zkCli...>: uma sessão por comando
zkcli() {
  local f="$OUT/$1"; shift
  echo "[zk] $*" >> "$f"
  "$ZK/zkCli.sh" -server "$ZK_HOSTS" "$@" >> "$f" 2>&1
  echo >> "$f"
}
monitor_on()  { "$PY" "$RAIZ/monitor.py" > "$OUT/$1" 2>&1 & MON=$!; sleep 2; }
monitor_off() { sleep 1; kill "$MON" 2>/dev/null; wait "$MON" 2>/dev/null; }

uname -a > "$OUT/00_sistema.txt"; java -version >> "$OUT/00_sistema.txt" 2>&1
"$PY" -c "import kazoo,sys;print('python', sys.version.split()[0], '| kazoo', kazoo.__version__ if hasattr(kazoo,'__version__') else '')" >> "$OUT/00_sistema.txt" 2>&1
"$PY" -m pip show kazoo 2>/dev/null | grep -i '^version' >> "$OUT/00_sistema.txt"
cp "$ZK_HOME/conf/zoo.cfg" "$OUT/00_zoo.cfg"

echo "==> Etapa 1: servidor"
"$ZK/zkServer.sh" stop >/dev/null 2>&1; sleep 1
run 01_servidor.txt "$ZK/zkServer.sh" version
run 01_servidor.txt "$ZK/zkServer.sh" start
sleep 3
run 01_servidor.txt "$ZK/zkServer.sh" status
run_sh 01_servidor.txt "echo srvr | nc -w 2 localhost 2181"
run_sh 01_servidor.txt "ss -ltn | grep 2181"

echo "==> Etapa 1: zkCli"
"$ZK/zkCli.sh" -server "$ZK_HOSTS" deleteall /teste >/dev/null 2>&1
zkcli 02_zkcli.txt ls /
zkcli 02_zkcli.txt create /teste "ola zookeeper"
zkcli 02_zkcli.txt get /teste
zkcli 02_zkcli.txt stat /teste
zkcli 02_zkcli.txt delete /teste
zkcli 02_zkcli.txt ls /

echo "==> Etapa 1: efêmeros e sequenciais (uma sessão só)"
"$ZK/zkCli.sh" -server "$ZK_HOSTS" deleteall /fila >/dev/null 2>&1
"$ZK/zkCli.sh" -server "$ZK_HOSTS" > "$OUT/03_zkcli_seq.txt" 2>&1 <<'EOF'
create /fila ""
create -e -s /fila/req- "A"
create -e -s /fila/req- "B"
ls /fila
stat /fila/req-0000000000
deleteall /fila
quit
EOF

echo "==> Teste 1"
monitor_on 04_teste1_monitor.txt
run 04_teste1.txt ./scripts/teste1_individual.sh
monitor_off

echo "==> Teste 2"
monitor_on 05_teste2_monitor.txt
run 05_teste2.txt ./scripts/teste2_concorrente.sh
monitor_off

echo "==> Bônus"
run 06_bonus_sem_lock.txt ./scripts/bonus_sem_lock.sh
monitor_on 07_bonus_falha_monitor.txt
run 07_bonus_falha.txt ./scripts/bonus_falha.sh
monitor_off

cd "$RAIZ" && tar czf evidencias.tar.gz evidencias
echo
echo "Pronto: $RAIZ/evidencias.tar.gz  (envie este arquivo)"
