#!/usr/bin/env python3
"""
Cliente de exclusão mútua distribuída usando Apache ZooKeeper.

Algoritmo (receita clássica de lock do ZooKeeper):
  1. Conecta ao servidor ZooKeeper.
  2. Cria um znode EFÊMERO e SEQUENCIAL em /trabalho-sd/lock
     (ex.: /trabalho-sd/lock/req-0000000007).
  3. Lista os filhos de /trabalho-sd/lock e ordena pelo número de sequência.
     - Se o seu znode é o MENOR, o processo é dono do lock.
     - Senão, coloca um watch APENAS no znode imediatamente anterior
       (evita o "efeito manada") e espera ele ser apagado.
  4. Executa a seção crítica: incrementa um contador guardado em arquivo
     (leitura -> pausa -> escrita, para deixar a condição de corrida visível).
  5. Libera o lock apagando o próprio znode.

Como o znode é efêmero, se o processo cair o ZooKeeper apaga o znode quando a
sessão expira, e o próximo da fila recebe o lock automaticamente.

Nenhum mutex/semáforo local é usado: toda a coordenação passa pelo ZooKeeper.
"""

import argparse
import os
import sys
import threading
import time
from datetime import datetime
from pathlib import Path

from kazoo.client import KazooClient, KazooState

LOCK_DIR = "/trabalho-sd/lock"
PREFIXO = "req-"

BASE = Path(__file__).resolve().parent
DADOS = BASE / "dados"
ARQ_CONTADOR = DADOS / "contador.txt"
ARQ_LOG = DADOS / "recurso.log"

CORES = ["\033[96m", "\033[93m", "\033[95m", "\033[92m", "\033[94m", "\033[91m"]
RESET = "\033[0m"
NEGRITO = "\033[1m"


def agora():
    return datetime.now().strftime("%H:%M:%S.%f")[:-3]


class Cliente:
    def __init__(self, nome, hosts, tempo_sc, usar_lock=True, falhar=False):
        self.nome = nome
        self.pid = os.getpid()
        self.hosts = hosts
        self.tempo_sc = tempo_sc
        self.usar_lock = usar_lock
        self.falhar = falhar
        self.cor = CORES[sum(map(ord, nome)) % len(CORES)]
        self.zk = None
        self.meu_znode = None  # caminho completo do znode criado

    # ------------------------------------------------------------------ log
    def log(self, msg, destaque=False):
        estilo = NEGRITO if destaque else ""
        print(f"{self.cor}{estilo}[{agora()}] [{self.nome} pid={self.pid}] {msg}{RESET}",
              flush=True)

    # ------------------------------------------------------ passo 1: conectar
    def conectar(self):
        self.log(f"(1) Conectando ao ZooKeeper em {self.hosts} ...")
        self.zk = KazooClient(hosts=self.hosts, timeout=6.0)
        self.zk.add_listener(self._estado_sessao)
        self.zk.start(timeout=10)
        sessao = self.zk.client_id[0] if self.zk.client_id else 0
        self.log(f"(1) Conectado. Sessão = 0x{sessao:x}")

    def _estado_sessao(self, estado):
        if estado == KazooState.SUSPENDED:
            self.log("!! Conexão suspensa (ZooKeeper inacessível)")
        elif estado == KazooState.LOST:
            self.log("!! Sessão perdida: znodes efêmeros desta sessão foram apagados")

    # ---------------------------------------------- passos 2 e 3: adquirir
    def adquirir(self):
        self.zk.ensure_path(LOCK_DIR)
        self.meu_znode = self.zk.create(
            f"{LOCK_DIR}/{PREFIXO}",
            value=f"{self.nome} pid={self.pid}".encode(),
            ephemeral=True,
            sequence=True,
        )
        meu_nome = self.meu_znode.rsplit("/", 1)[1]
        self.log(f"(2) Pedido registrado: znode EFÊMERO+SEQUENCIAL {self.meu_znode}")

        while True:
            filhos = sorted(self.zk.get_children(LOCK_DIR))
            posicao = filhos.index(meu_nome)
            self.log(f"(3) Fila atual: {filhos}  -> minha posição: {posicao + 1}")

            if posicao == 0:
                return  # menor número de sequência: lock é meu

            anterior = filhos[posicao - 1]
            liberado = threading.Event()

            def watcher(evento):
                self.log(f"(3) Watch disparado: {anterior} -> {evento.type}")
                liberado.set()

            # exists() registra o watch apenas no antecessor imediato
            if self.zk.exists(f"{LOCK_DIR}/{anterior}", watch=watcher):
                self.log(f"(3) Recurso ocupado. Aguardando a remoção de {anterior} ...")
                liberado.wait()
            # Ao acordar, reavalia a fila (o antecessor pode ter desistido
            # sem ser o dono, então não basta assumir que o lock é meu).

    # -------------------------------------------- passo 4: seção crítica
    def secao_critica(self):
        DADOS.mkdir(exist_ok=True)
        self.log(">>> ENTROU NA SEÇÃO CRÍTICA", destaque=True)

        valor = int(ARQ_CONTADOR.read_text().strip() or 0) if ARQ_CONTADOR.exists() else 0
        self.log(f"(4) Leu contador = {valor}. Processando por {self.tempo_sc:.1f}s ...")
        time.sleep(self.tempo_sc)  # simula trabalho entre a leitura e a escrita

        if self.falhar:
            self.log("XX Simulando FALHA dentro da seção crítica (processo morre sem liberar)",
                     destaque=True)
            os._exit(1)  # morte abrupta: não apaga o znode, não fecha a sessão

        ARQ_CONTADOR.write_text(f"{valor + 1}\n")
        with ARQ_LOG.open("a") as f:
            f.write(f"{agora()}  {self.nome:<10} pid={self.pid:<7} "
                    f"contador {valor} -> {valor + 1}\n")
        self.log(f"(4) Escreveu contador = {valor + 1}")
        self.log("<<< SAIU DA SEÇÃO CRÍTICA", destaque=True)

    # ------------------------------------------------- passo 5: liberar
    def liberar(self):
        if self.meu_znode:
            self.zk.delete(self.meu_znode)
            self.log(f"(5) Lock liberado: znode {self.meu_znode} apagado")
            self.meu_znode = None

    def encerrar(self):
        if self.zk:
            self.zk.stop()
            self.zk.close()
        self.log("Desconectado. Fim.")

    # ------------------------------------------------------------ fluxo
    def executar(self):
        if self.usar_lock:
            self.conectar()
        try:
            if self.usar_lock:
                inicio = time.time()
                self.adquirir()
                espera = time.time() - inicio
                self.log(f"*** LOCK ADQUIRIDO (esperou {espera:.2f}s)", destaque=True)
            else:
                self.log("!!! Modo SEM LOCK (sem ZooKeeper): entrando direto na seção crítica")
            self.secao_critica()
        finally:
            if self.usar_lock:
                self.liberar()
            self.encerrar()


def main():
    p = argparse.ArgumentParser(description="Cliente de exclusão mútua com ZooKeeper")
    p.add_argument("--nome", default=f"cliente-{os.getpid()}", help="nome do processo")
    p.add_argument("--hosts", default=os.environ.get("ZK_HOSTS", "127.0.0.1:2181"),
                   help="endereço do ZooKeeper (padrão 127.0.0.1:2181)")
    p.add_argument("--tempo", type=float, default=4.0,
                   help="segundos dentro da seção crítica (padrão 4)")
    p.add_argument("--sem-lock", action="store_true",
                   help="NÃO usa o ZooKeeper (para mostrar a condição de corrida)")
    p.add_argument("--falhar", action="store_true",
                   help="morre dentro da seção crítica sem liberar o lock")
    a = p.parse_args()

    Cliente(a.nome, a.hosts, a.tempo, usar_lock=not a.sem_lock, falhar=a.falhar).executar()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(130)
