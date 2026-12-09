# Plano: Multigolpe e Rajada extra na ficha dos golpes de vários golpes

- Data: 2026-12-08
- Estado: **concluído em 2026-12-08** (fatia pequena: só a ficha; Instinto múltiplo deixado de fora por decisão do dono, ver seção 5).
- Pedido original (dono): "Vamos seguir então com a questão do multigolpe e rajada extra" (pendência listada em `docs/ataques-mapa.md`: "a ficha de nível não soma Multigolpe nem Rajada extra aos golpes por uso; a do web soma").

## 1. Resultado visível ao jogador

- Nas fichas dos golpes de vários golpes (Míssil Agulha 2-5, Semente Bala 2-4, Shuriken de Água 2-3, Rajada de Escamas 2-5, Rajada de Pedras 2-4 e Agulha Dupla 2), a linha **"Golpes por uso"** mostra o número que o jogador de fato dispara: o mínimo e o máximo do golpe **mais** o Multigolpe (acampamento, até +4) e a Rajada extra (carta de nível, até +2), com teto de 12.
- Vale na carta de nível (nova, melhora, evolução, golpe que sai), na página de golpes do menu de pausa e na página de parceiros (o bônus do parceiro, que vem das melhorias dele).

## 2. Fora de escopo

- Mudar o lançamento (o gameplay já soma `multi_add`: `MoveCaster._adjusted`, `shot_system.gd` PIN, `area_system.gd` sting).
- A tela de comparação de parceiros capturáveis (`ally_compare.gd`), que mostra o golpe de um candidato sem o bônus de ninguém.

## 3. Contexto (web e port)

- Web: `js/systems/combat.js:309-319` (`multiBonus`, `rollHits`: `min = clamp(hitsMin + bônus, 1, 12)`, `max = clamp(hitsMax + bônus, min, 12)`) e `js/data/moves.js:801-806` (a ficha mostra `min–max` com o mesmo bônus). Fontes do bônus: `pl.multiAdd` (Multigolpe do acampamento `upgrades.js` `multihit`, máx. 4, e a carta `syn_multi` Rajada extra, máx. 2) e `Trainer.run.multiHit` (treinador "Instinto múltiplo", `trainer.js` `multihit`, máx. 3).
- Port: o gameplay já soma o `multi_add` do jogador e do parceiro. A ficha (`MoveSheet.rows`) mostrava só os números do golpe.

## 4. Passos e registro

- **T1 (2026-12-08):** `MoveSheet.rows(cur, next, dmg_mul, cd_mul, multi := 0)` e `MoveSheet.hits_of` (mesmo clamp de `MoveCaster._adjusted`, teto `Balance.syn["hits_cap"]` = 12); chamadas em `level_ui.gd` (4 ficha de carta + a do golpe que sai, com o `multi_add` do jogador), `pause_page_moves.gd` (jogador) e `pause_page_partners.gd` (`multi_add` do parceiro). `tools/check_multi_sheet.gd` confere: 2-5 sem bônus, 4-7 com +2, 12 no teto, mínimo igual ao máximo mostra um número só, a ficha de melhora compara 4-7 » 5-8 com o bônus nos dois lados e golpe de um golpe só não ganha a linha. `check_level_ui_t1` a `t4`, `check_pause_menu`, `check_moves_t2_syn` e `check_infest_t2` passam.
- Não verificado: a ficha vista na tela (só os números, por check).

## 5. Pergunta aberta (do dono)

- **Instinto múltiplo** (web `trainer.js`: melhoria do treinador, +1 mínimo e máximo, máx. 3, 1800 base ×1,85): existe nos dados do port (`data/trainer.json`), mas **não é honrada** (a lista `port` do treinador só tem coins, ticket, magnet, tmag, start, ally, allycap, catchspd, allytier, allytrait): não aparece no painel do acampamento nem soma ao lançamento. *Proposta: honrar (aparece no painel, soma ao `multi_add` do jogador).* **Decisão do dono (2026-12-08): deixar como está** (o Instinto múltiplo continua não honrado no port, de propósito).
