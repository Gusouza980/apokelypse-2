# Online 07 — Amigos e presença

Situação: **planejado, não implementado**. Contrato comum e decisões: `2026-12-13-online-social-roadmap.md`.

## Pedido original

"Lista de amigos": adicionar, aceitar, recusar, remover, bloquear e ver quem está online.

## Resultado visível ao jogador

- Aba **Amigos**: pedidos recebidos, amigos (online primeiro) e pedidos enviados. Adicionar pelo apelido exato
  (decisão D1).
- Cada amigo mostra avatar e estado: **no jogo**, **em partida** (com o Pokémon) ou **visto há…**.
- Abrir um amigo mostra o perfil e a vitrine dele.
- Remover e bloquear, com confirmação. O bloqueado não consegue pedir amizade nem aparece.
- Um selo no botão Social indica pedidos pendentes.

## Fora de escopo

Chat (08), convites, salas, assistir partida, busca por parte do nome e sugestões de amigos.

## Contexto do jogo web (`js/net/social.js`)

- `friendships`: um documento por par (`uidA_uidB` ordenado), estado `pending` ou `ok`, com quem pediu. Pedir a quem
  já pediu a você **aceita**. Remover apaga o documento.
- Presença: batida a cada **30 min**, "online" se a última tem menos de **40 min**, leitura válida por **1 min**,
  e só escreve quem tem amigos. Esses intervalos vêm da cota do Firebase.
- `setPlaying` marca "em partida" e o dex usado.

**Desvio intencional:** sem a cota do Firebase, a batida passa a **60 s** e "online" é última batida há menos de
**150 s**. Só bate quem tem ao menos um amigo, como no web. Convites e salas não são portados.

## Passos

1. Migração:
   - `game.friendships(user_a, user_b, requested_by, status 'pending'|'ok', created_at, accepted_at)`, chave
     `(user_a, user_b)` com `user_a < user_b`.
   - `game.blocks(blocker, blocked, created_at)`.
   - `game.presence(user_id pk, last_seen, playing bool, dex int)`.
   - RPCs: `friend_request(nickname)`, `friend_accept(nickname)`, `friend_remove(nickname)` (recusa, cancela e
     desfaz), `block(nickname)`, `unblock(nickname)`, `friends_list()`, `friend_profile(nickname)`,
     `presence_beat(playing, dex)`.
   - Limites: 100 amigos, 50 pedidos pendentes enviados, 30 pedidos por hora. Apelido inexistente e bloqueio
     recebem a **mesma** resposta.
2. `scripts/online/friends_service.gd`: lista atualizada ao abrir a aba e a cada 30 s com ela aberta; fora dela,
   uma consulta a cada 120 s só para o selo. Batida a cada 60 s; `run_director.gd` informa início e fim da partida
   por sinal, sem código no laço de jogo.
3. Aba Amigos e perfil do amigo.
4. `supabase/tests/friends.sql` e `tools/check_online_friends.gd`.

## Critérios de aceite

- [ ] Pedir, aceitar, recusar, cancelar, remover, bloquear e desbloquear funcionam entre duas contas.
- [ ] Pedido cruzado vira amizade, sem duplicar o par.
- [ ] Só amigos veem perfil completo e presença; quem não é amigo não lê nada além de existir o apelido.
- [ ] Bloqueado não distingue "bloqueado" de "não existe".
- [ ] Falha de rede não derruba a sessão nem a partida.
- [ ] Teste real com duas contas em dois computadores (ou duas instâncias): presença muda em até 150 s.
- [ ] Partida com horda: nenhuma diferença mensurável em `stress_horde.tscn` com a batida ativa.
