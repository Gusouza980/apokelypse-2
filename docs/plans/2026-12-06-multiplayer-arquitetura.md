# Multiplayer (coop e PvP): decisão de arquitetura

Status: **decisão de arquitetura, sem código ainda.** A primeira fatia jogável está descrita
no fim e só começa depois de o dono aprovar este documento.

## Pedido original

> Trazer do web o modo coop e pvp. Antes, analisar a melhor forma de implementar multiplayer
> no jogo e se o Firebase continua sendo uma boa opção.

Restrições informadas pelo dono:
- Distribuição pelo **itch.io** (builds desktop Windows e Linux, ver `export_presets.cfg`).
- Já existe uma **VPS barata (1 vCPU, 2 GB de RAM)**, que também pode hospedar banco de dados.

## Resultado visível ao jogador (da fatia 1, ver fim do documento)

Dois jogadores entram na mesma sala por código e jogam juntos na arena de teste, vendo um ao
outro andar e atirar, sem depender de port-forward nem de NAT.

## Fora de escopo (por enquanto)

- Contas, ranking online, lista de amigos, Firebase (regra 2.4 do `CLAUDE.md`).
- PvP competitivo/ranqueado e servidor autoritativo dedicado.
- Build web (WebSocket no navegador); só é preparado, não entregue.
- Coop completo (XP e cartas de nível compartilhados, chefes, eventos): vem em fatias seguintes.

---

## Contexto do jogo web

Arquivos de origem em `/home/gustavo/Work/personal/apokelypse`:

| Arquivo | O que faz |
|---|---|
| `js/net/coop.js` (661 linhas) | Partida cooperativa de até 4 jogadores e PvP |
| `js/net/net.js` (236 linhas) | Transporte: WebRTC direto, relé opcional |
| `js/net/social.js` | Salas, convites, modos `coop` e `pvp` |
| `js/net/watch.js` | Assistir partida |
| `database.rules.json`, `firestore.rules` | Regras do Firebase |

Como o web funciona hoje:
- **Topologia em estrela**: o anfitrião fala com cada convidado; convidados só falam com o
  anfitrião.
- **Anfitrião autoritativo** sobre inimigos (spawn, IA, vida, morte), itens do chão, XP e nível
  do time, relógio e fim da partida. **Cada jogador** manda no próprio Pokémon (posição, vida,
  golpes). Golpes em inimigos são enviados ao anfitrião, que os aplica.
- Convidados veem **cópias** dos inimigos do anfitrião (`enemy.remote`) e os ataques dos
  companheiros como "fantasmas" sem dano.
- **Taxa**: 15 mensagens/s (`RATE_FAST = 1/15`) no canal direto; 3/s no relé (`RATE_SLOW`).
- **Interesse**: só inimigos num raio de `NEAR = 950` px de cada jogador são enviados.
- **Escala de dificuldade** por número de jogadores (`scaleRate`, `scaleHp`, `scaleDmg`):
  spawn ×(1 + 0,75·(n−1)), vida ×(1 + 0,2·(n−1)), dano ×(1 + 0,05·(n−1)). No PvP tudo ×1.
- **PvP**: cada jogador nasce a ~700 px do centro, em círculo (`pvpSpots`); o dono do alvo
  aplica o dano que recebe (confiança no cliente).
- **Firebase** serve só para sinalização WebRTC, salas, convites, contas e ranking. O gameplay
  não passa por ele.
- Problemas registrados no código: o relé pela Realtime Database foi desligado em 12-10-2026
  (US$ 1 por GB) e o TURN foi removido em 15-10-2026 (pago). Sem TURN, quem está atrás de NAT
  restritivo não consegue jogar com aquele par. Se o anfitrião troca de aba, o jogo pára para
  todos (`STALL_MS = 2500`).

Esses números são do web e devem ser revalidados no código original ao portar cada mecânica
(regra 2.2).

---

## Decisões

### D1. Firebase não será o transporte nem a sinalização
No web ele só era usado como sinalização, salas e persistência, e o custo do relé já o tirou do
gameplay. No Godot não há motivo para mantê-lo. Contas e ranking, se vierem, usam a VPS (D5).

### D2. Modelo: anfitrião simula a horda, convidados recebem snapshots
- Um dos jogadores é o **anfitrião**: roda a simulação de massa (inimigos, projéteis, gemas) já
  existente, em `_physics_process` com RNG com seed.
- Convidados enviam **entrada** (e o estado do próprio Pokémon) e recebem **snapshots
  compactos**: posições quantizadas de inimigos perto de cada um (equivalente ao `NEAR` do web),
  em `PackedByteArray`, sem um nó por entidade.
- O `MultiplayerSynchronizer`/`MultiplayerSpawner` do Godot **não** serve para a horda: ele é
  feito para nós, e a regra 1.1 do `CLAUDE.md` proíbe nó por inimigo. Eles só podem ser usados
  para as peças únicas (jogador, chefes), se valer a pena.
- Pré-requisito de código: a simulação precisa ficar separada de desenho e **entrada**. Hoje o
  jogador lê o teclado direto; é preciso uma camada de "entrada por jogador".

### D3. Transporte: ENet, com relé na VPS
- Builds desktop no itch.io, então **ENet** (UDP, canais confiáveis e não confiáveis) funciona
  direto, sem extensões.
- O tráfego passa por um **relé na VPS**, o que elimina o problema de NAT/TURN do web e não
  cobra por GB (a banda do plano é a única cota).
- O relé fala também **WebSocket**, para deixar aberta uma futura build web no itch.
- Cálculo de capacidade: ~15 msg/s por jogador com pacotes pequenos é muito leve para 1 vCPU.
  **Confirmar a cota mensal de tráfego do plano da VPS.**

### D4. Por que a VPS não roda a simulação por sala (por enquanto)
Simular ~1000 inimigos e ~2000 projéteis (meta da regra 1.6) em GDScript ocupa uma parte
grande de um núcleo por sala. Com 1 vCPU, não escala. O papel da VPS é **relé + lobby +
banco**. Servidor autoritativo dedicado fica para o PvP competitivo (D6), que tem menos
entidades e cabe melhor.

> Ação pendente: medir o custo da simulação em modo headless na VPS com
> `scenes/stress_horde.tscn --fixed-fps 60` e registrar os números aqui.

### D5. Banco de dados na VPS (somente quando houver contas ou ranking)
- **PostgreSQL** (~200–300 MB ajustado) se houver contas e consultas de ranking; **SQLite** se
  for pouca coisa.
- Autenticação: login anônimo (ID gerado + nome escolhido) cobre ranking sem guardar senha. Se
  houver senha, hash com argon2/bcrypt.
- **Backup**: `pg_dump` por cron, copiado para fora da VPS.
- Formato dos dados de ranking e conquistas segue o do web sempre que possível.

### D6. PvP
- Fase 1 (amistoso entre amigos): igual ao web, o dono do alvo aplica o dano. Aceitável porque
  é confiança entre amigos.
- Fase futura (competitivo): servidor autoritativo dedicado na VPS. Só depois de medir (D4).

### D7. Segurança do relé
Token por sala, limite de taxa por conexão, limite de tamanho de pacote, descarte de salas
ociosas. Sem isso a VPS vira relé aberto.

### D8. Anfitrião ausente
O web pára o jogo para todos quando o anfitrião some. Decidir na fatia 2 entre manter isso,
pausar com contagem ou migrar o anfitrião. Não decidido ainda.

---

## Componentes previstos

```
Cliente Godot (desktop, itch.io)
  └─ camada de rede (ENet) ──► Relé + Lobby (VPS)  ◄── outros clientes
                               ├─ criar sala / entrar por código
                               ├─ token por sala, limite de taxa e tamanho
                               └─ (futuro) PostgreSQL: contas, ranking
```

O relé é um processo Godot headless (o mesmo projeto exportado, com código em um só lugar) ou
um serviço leve em Go/Node. A escolha fica para o início da fatia 1; o critério é consumo de
RAM e facilidade de deploy.

## Fatia 1: coop de 2 jogadores com relé (primeira a implementar)

Fora de escopo da fatia: XP e cartas de nível compartilhados, chefes, eventos, PvP, contas.

**Passos**
1. Separar entrada de simulação: camada de "entrada por jogador" (teclado local, entrada remota).
2. Relé mínimo na VPS: criar sala, entrar por código, repassar pacotes, token de sala, limites.
3. Cliente: criar/entrar na sala por código, tela de espera, início com seed comum.
4. Snapshots do anfitrião (inimigos próximos, `PackedByteArray`) e estado do segundo jogador.
5. Segundo jogador visível e com golpes (como "fantasma" sem dano ao inimigo no cliente; o dano
   é aplicado pelo anfitrião).
6. Medição: banda por jogador e custo de CPU do anfitrião com 2 jogadores na arena de estresse.

**Critérios de aceite**
- Dois clientes em redes diferentes jogam juntos pelo relé, sem port-forward.
- O segundo jogador aparece andando e atirando, sem salto visível a 60 FPS locais.
- Mesma seed gera a mesma horda para os dois lados (determinismo, regra 3).
- Meta de 60 FPS estáveis no anfitrião com a carga de referência (regra 1.6), com os números
  de antes e depois registrados aqui.
- Banda por jogador medida e registrada; abaixo da cota mensal da VPS para uso esperado.
- O relé rejeita pacotes grandes, taxa excessiva e sala sem token.
- Os scripts carregam sem erros no Godot 4.7; o que não foi verificado fica dito aqui.

## Perguntas em aberto

1. Provedor e região da VPS (a latência do salto extra depende disso) e cota de tráfego.
2. Relé em Godot headless ou em Go/Node.
3. Política de anfitrião ausente (D8).
4. Contas: login anônimo basta, ou haverá senha/e-mail?
