#!/usr/bin/env python3
"""
Monitor da fila de lock: mostra, em tempo real, os znodes em /trabalho-sd/lock,
quem é o dono do lock (menor sequência) e quem está esperando.

Uso: python3 monitor.py [--hosts 127.0.0.1:2181]
"""

import argparse
import os
import time
from datetime import datetime

from kazoo.client import KazooClient
from kazoo.exceptions import NoNodeError

from lock_client import LOCK_DIR


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--hosts", default=os.environ.get("ZK_HOSTS", "127.0.0.1:2181"))
    a = p.parse_args()

    zk = KazooClient(hosts=a.hosts)
    zk.start(timeout=10)
    zk.ensure_path(LOCK_DIR)
    print(f"Monitorando {LOCK_DIR} em {a.hosts} (Ctrl+C para sair)\n", flush=True)

    @zk.ChildrenWatch(LOCK_DIR)
    def mudou(filhos):
        hora = datetime.now().strftime("%H:%M:%S.%f")[:-3]
        if not filhos:
            print(f"[{hora}] fila vazia - recurso LIVRE", flush=True)
            return
        linhas = []
        for i, f in enumerate(sorted(filhos)):
            try:
                dono = zk.get(f"{LOCK_DIR}/{f}")[0].decode()
            except NoNodeError:
                dono = "(já removido)"
            papel = "DONO DO LOCK" if i == 0 else f"esperando (vigia {sorted(filhos)[i-1]})"
            linhas.append(f"    {f}  {dono:<22} {papel}")
        print(f"[{hora}] {len(filhos)} znode(s) na fila:\n" + "\n".join(linhas), flush=True)

    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        zk.stop()


if __name__ == "__main__":
    main()
