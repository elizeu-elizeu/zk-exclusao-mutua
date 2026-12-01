# Variáveis compartilhadas pelos scripts de teste
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -x "$RAIZ/.venv/bin/python" ]; then PY="$RAIZ/.venv/bin/python"; else PY=python3; fi
ZK_HOME="${ZK_HOME:-$HOME/zookeeper}"
export ZK_HOSTS="${ZK_HOSTS:-127.0.0.1:2181}"

zerar_recurso() {
  mkdir -p "$RAIZ/dados"
  echo 0 > "$RAIZ/dados/contador.txt"
  : > "$RAIZ/dados/recurso.log"
  echo "Recurso compartilhado zerado: contador = 0"
}

mostrar_resultado() {
  echo
  echo "================ RESULTADO ================"
  echo "contador.txt = $(cat "$RAIZ/dados/contador.txt")   (esperado: $1)"
  echo "recurso.log:"
  cat "$RAIZ/dados/recurso.log"
  echo "==========================================="
}
