#!/usr/bin/env bash
# Instala o Apache ZooKeeper (modo standalone) em ~/zookeeper
set -euo pipefail
ZK_VERSION="${ZK_VERSION:-3.9.5}"
ZK_HOME="${ZK_HOME:-$HOME/zookeeper}"
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"

echo "==> Instalando Java e utilitários"
sudo apt-get update
sudo apt-get install -y default-jre-headless wget netcat-openbsd python3-venv tmux

echo "==> Baixando ZooKeeper $ZK_VERSION"
cd /tmp
wget -nc "https://archive.apache.org/dist/zookeeper/zookeeper-${ZK_VERSION}/apache-zookeeper-${ZK_VERSION}-bin.tar.gz"
rm -rf "$ZK_HOME"
mkdir -p "$ZK_HOME"
tar -xzf "apache-zookeeper-${ZK_VERSION}-bin.tar.gz" -C "$ZK_HOME" --strip-components=1

echo "==> Configurando conf/zoo.cfg"
mkdir -p "$HOME/zookeeper-data"
sed "s#__DATADIR__#$HOME/zookeeper-data#" "$RAIZ/conf/zoo.cfg" > "$ZK_HOME/conf/zoo.cfg"

echo "==> Criando ambiente Python (kazoo)"
python3 -m venv "$RAIZ/.venv"
"$RAIZ/.venv/bin/pip" install -q -r "$RAIZ/requirements.txt"

echo
echo "Pronto. ZooKeeper em $ZK_HOME"
echo "Iniciar:  $ZK_HOME/bin/zkServer.sh start"
