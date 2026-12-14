# Online 08 — Chat privado entre amigos

Situação: **planejado, não implementado**. Contrato comum e decisões: `2026-12-13-online-social-roadmap.md`.

## Pedido original

"Chat ingame", começando pelo privado entre amigos.

## Resultado visível ao jogador

- No amigo, **Mensagem** abre a conversa: histórico, horário, campo de texto e envio com Enter.
- Contador de não lidas no botão Social e em cada amigo.
- **Compartilhar carta**: escolhe uma carta própria e ela aparece clicável na conversa, desenhada com os assets
  locais.
- **Silenciar** conversa e **denunciar** mensagem; bloquear já existe (07).
- Na partida, só um aviso discreto de mensagem nova, desligável nos Ajustes (decisão D4). Não se digita na partida.

## Fora de escopo

Chat global ou em grupo, voz, imagens, links clicáveis, editar ou apagar mensagem, filtro automático de palavrões,
notificação fora do jogo e "digitando…".

## Contexto do jogo web

O web **não tem chat** (`js/net/social.js` só tem amigos, presença, convites e salas). É desenho novo do port.

## Passos

1. Migração:
   - `game.messages(id identity, sender, recipient, body text, card_id text null → card_catalog, sent_at,
     read_at)`, índice por par e `id`.
   - `game.reports(id, reporter, message_id, reason, created_at)`; `game.mutes(user_id, other)`.
   - RPCs: `chat_send(nickname, body, card_id, operation)` (idempotente), `chat_fetch(nickname, after_id)`,
     `chat_mark_read(nickname, up_to)`, `chat_unread()`, `chat_report(message_id, reason)`, `chat_mute(nickname, on)`.
   - Regras no servidor: só entre amigos não bloqueados; texto de 1 a **300** caracteres, sem caracteres de
     controle; **20 mensagens por minuto**; `card_id` só se o remetente tiver a carta; guardar as **200** últimas
     por conversa.
2. `scripts/online/chat_service.gd`: consulta a cada **3 s** com a conversa aberta, a cada **30 s** no menu e a cada
   **60 s** na partida (só não lidas). Uma requisição por vez; reenvio com o mesmo `operation`.
3. Tela de conversa. O texto é mostrado em `Label` ou `RichTextLabel` **sem BBCode**, para uma mensagem não injetar
   formatação.
4. `supabase/tests/chat.sql` e `tools/check_online_chat.gd`.

## Moderação

Denúncias são lidas por você no painel do Supabase (SQL), com a mensagem e as 10 anteriores. O texto fica guardado
no servidor; o aviso de que o chat é registrado aparece na primeira abertura.

## Critérios de aceite

- [ ] Não amigo, bloqueado e removido não enviam nem leem.
- [ ] Reenvio após falha não duplica mensagem; a ordem é a do servidor.
- [ ] Limites de tamanho e frequência valem no servidor.
- [ ] BBCode digitado aparece como texto.
- [ ] Teste real entre duas contas: mensagem chega em até 5 s com a conversa aberta.
- [ ] O aviso na partida não rouba entrada nem pausa o jogo.
