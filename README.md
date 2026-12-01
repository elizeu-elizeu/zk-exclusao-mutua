# Exclusão mútua distribuída com Apache ZooKeeper

Trabalho final de Sistemas Distribuídos I (2026/2). Três (ou mais) processos
independentes disputam um recurso compartilhado — um contador gravado em
`dados/contador.txt` — e a exclusão mútua é garantida por **znodes efêmeros e
sequenciais** do ZooKeeper. Nenhum mutex ou semáforo local é usado.

## Estrutura

| Arquivo | Para que serve |
|---|---|
| `lock_client.py` | Cliente: conecta, pede o lock, espera, executa a seção crítica e libera |
| `monitor.py` | Mostra em tempo real a fila de znodes em `/trabalho-sd/lock` |
| `conf/zoo.cfg` | Configuração standalone do servidor |
| `scripts/instalar_zookeeper.sh` | Instala Java, ZooKeeper e o ambiente Python |
| `scripts/teste1_individual.sh` | Teste 1 – acesso individual |
| `scripts/teste2_concorrente.sh` | Teste 2 – três clientes concorrentes |
| `scripts/demo_tmux.sh` | Teste 2 em 4 painéis (monitor + 3 clientes) para o vídeo |
| `scripts/bonus_sem_lock.sh` | Contraprova: mesmos clientes sem lock → condição de corrida |
| `scripts/bonus_falha.sh` | Cliente morre com o lock; o znode efêmero some e a fila anda |
| `scripts/gerar_evidencias.sh` | Roda a Etapa 1 e todos os testes e salva as saídas em `evidencias/` |

## Como funciona o lock

```
/trabalho-sd/lock
 ├── req-0000000000   (cliente-A)  ← menor sequência = DONO DO LOCK
 ├── req-0000000001   (cliente-B)  → watch em req-0000000000
 └── req-0000000002   (cliente-C)  → watch em req-0000000001
```

1. Cada cliente cria `/trabalho-sd/lock/req-` com as flags **EPHEMERAL + SEQUENTIAL**;
   o ZooKeeper acrescenta um número crescente e único.
2. O cliente lista os filhos e ordena. Se o seu número é o menor, ele tem o lock.
3. Senão, coloca um *watch* **só no znode imediatamente anterior** e dorme.
   Isso evita o *efeito manada*: quando um lock é liberado, só um cliente acorda.
4. Quando o watch dispara, o cliente lista a fila de novo (passo 2).
5. Para liberar, o dono apaga o seu znode. Se o processo cair, o znode é
   efêmero e o ZooKeeper o apaga sozinho quando a sessão expira.

A seção crítica faz *ler contador → esperar alguns segundos → escrever contador+1*.
A pausa entre ler e escrever torna qualquer falha de exclusão mútua visível:
sem lock, o resultado final fica menor que o número de clientes.

## Passo a passo

```bash
# 1. Instalação (Ubuntu/Debian)
./scripts/instalar_zookeeper.sh          # ZK_VERSION=3.9.5 por padrão

# 2. Servidor
~/zookeeper/bin/zkServer.sh version
~/zookeeper/bin/zkServer.sh start
~/zookeeper/bin/zkServer.sh status

# 3. Testes
./scripts/teste1_individual.sh           # esperado: contador = 1
./scripts/teste2_concorrente.sh          # esperado: contador = 3
./scripts/demo_tmux.sh                   # mesma coisa em painéis separados
./scripts/bonus_sem_lock.sh              # sem lock: contador = 1 (errado)
./scripts/bonus_falha.sh                 # A morre; B e C terminam: contador = 2
./scripts/gerar_evidencias.sh            # tudo acima, com saídas salvas em evidencias/
```

Para rodar os clientes à mão em terminais separados:

```bash
source .venv/bin/activate
python3 lock_client.py --nome cliente-A --tempo 5
```

Opções: `--hosts` (padrão `127.0.0.1:2181`), `--tempo` (segundos na seção
crítica), `--sem-lock`, `--falhar`.

## Comandos do zkCli usados na Etapa 1

```
~/zookeeper/bin/zkCli.sh -server 127.0.0.1:2181
ls /
create /teste "ola zookeeper"
get /teste
stat /teste
delete /teste
ls /
create /fila ""
create -e -s /fila/req- "A"
create -e -s /fila/req- "B"
ls /fila
deleteall /fila
quit
```
