# Plano: vagas extras de golpe, potenciador e melhoria (upgrades e traits) e o Repertório

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono aprovou a direção na conversa e deu as decisões da seção 7).
- Pedido original (dono): "verifique se já temos os upgrades que aumentam os slots de ataques, potencializadores e melhorias" → não temos (só nos dados). Decisões do dono: "Pode adicionar o Repertório também. Sobre os ataques, vamos deixar o limite como 5, ao invés de 6 como é no web. Quero fazer o de melhoria agora também. Melhore o layout para que seja dinâmico, pois temos traits de companheiros que também dão slots extras."
- Regra do dono que vale aqui: o que for visual vai para subagente Opus 5.5 médio; aqui o layout dinâmico é pequeno e fica comigo (sem desenho novo), e as capturas conferem.

## 1. Resultado visível ao jogador

- **Acampamento (Tenda de Pesquisa, melhorias do Pokémon, por linha evolutiva):** 4 melhorias novas: **Espaços de ataque** (+1 espaço por nível, 3 níveis: 2 → 5), **Espaços de potencializador** (+1 por nível, 2 níveis: 2 → 4), **Espaços de melhoria** (+1 por nível, 3 níveis: 3 → 6) e **Repertório** (começa a run com um segundo ataque sorteado do tipo dele).
- **Vínculos dos companheiros** com 5 de raridade: **Vínculo do Arsenal** (+1 espaço de ataque), **da Aura** (+1 de potencializador) e **do Saco** (+1 de melhoria) passam a sair no sorteio e valer no time do jogador.
- **Na run:** as vagas de golpe, de potenciador e de melhoria passam a ser o que o jogador tem (base 2 / 2 / 3, mais as melhorias e os vínculos, com teto 5 / 5 / 7); a HUD (dock), a página de golpes da pausa, a página de status, as cartas de nível e a troca "vagas cheias" seguem a conta. A dock **encolhe sozinha** quando as vagas somam mais do que cabe na largura da janela.

## 2. Fora de escopo

- "Golpe inicial" e "Segundo golpe inicial" (escolher os ataques com que a run começa): o Repertório só sorteia o segundo. Companheiros de run: o time deles continua com a vaga base (2 golpes, 2 potenciadores). Itens ativos e bolsos de objeto do treinador (o port não tem itens).

## 3. Contexto: web (fonte) e port

| Parte | Web | Port hoje |
| --- | --- | --- |
| Vagas base e melhorias | `player.js:85-87`: `maxDmg = 2 + slotsDmg`, `maxBuf = 2 + slotsBuf`, `maxStat = 3 + slotsStat` (`upgrades.js:14-16`: `slotsDmg` máx. 4 base 1200 ×2,1; `slotsBuf` máx. 2, 1200 ×2,3; `slotsStat` máx. 3, 1200 ×2,1) | nos dados (`data/upgrades.json`), **fora da lista `port`**; as vagas são constantes: `MoveBag.MAX_DMG` 2, `Balance.buff_max_slots` 2, 3 melhorias em `run_director._give_stat` e `level_offer` |
| Repertório | `upgrades.js:13`, `game.js:187-196`: `startMoves = 1 + moves`; com 2, um segundo ataque (não buff) sorteado de `Moves.poolFor(mon)` | nos dados, não honrado |
| Vínculos | `ally-traits.js:27-29,238-240`: `slotDmg`, `slotBuf`, `slotStat`, só na raridade 5 (`vals[4] = 1`), `maxDmg/maxBuf/maxStat += 1` | `data/allies.json` tem os três com `ready: false` e a nota `_vagas_extras`; o `vals` de `slotStat` está errado (`4.88e-05` na posição 3, em vez de `1` na 4); o `AllyBonus` não tem as famílias |

## 4. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| V1 | Vagas dinâmicas na bolsa e no jogador | `data/balance.json` seção `slots` (base 2/2/3 e teto 5/5/7), `MoveBag` (`max_dmg`, `max_buf`, `max_stat` por instância; `MAX_DMG` fica como a vaga base dos companheiros), `Charmander` (soma base + melhorias + vínculos, com teto, a cada `rebuild_stats`), `Upgrades.Perks` (`slots_dmg`, `slots_buf`, `slots_stat`, `start_moves`), `AllyBonus` (`slot_dmg`, `slot_buf`, `slot_stat`), `LevelOffer.build` e `RunDirector._give_stat` leem o limite | check: soma com melhorias e vínculos, teto, `try_add`, `try_add_buff` e melhoria cheios |
| V2 | Melhorias do acampamento e Repertório | `upgrades.json` `port` + `slotsDmg` com 3 níveis; ícones, cores e nomes curtos na Tenda; segundo ataque sorteado no início da run (Repertório) | check: perks por nível, Repertório com 2 golpes do tipo, sem buff |
| V3 | Vínculos | `allies.json`: `ready: true` e `vals` corrigidos nos três; `AllyBonus.add`; o sorteio os inclui só em raridade 5 | check: sorteio, soma no time, vagas no jogador |
| V4 | Layout dinâmico | `hud_dock.gd` (vagas pelo limite do jogador; encolhe para caber), `pause_page_moves.gd`, `pause_page_status.gd`, cartas de nível e "vagas cheias" (`level_offer.gd`, `level_ui.gd`), Tenda com as 4 cartas novas | capturas com 5/4/6 vagas e janela estreita; checks existentes |
| V5 | Fechamento | suíte, estresse, docs | números no registro |

## 5. Equilíbrio e riscos

- Os custos são os do web (base 1200 e crescimento 2,1 / 2,3 / 2,1; Repertório 1800). O teto de 5 golpes é decisão do dono (no web 6 só com melhoria, 7 com vínculo): com os 3 níveis o jogador já está no teto e o vínculo do Arsenal só vale se faltar.
- O equilíbrio com muitas vagas não é medido pelo bot (usa só o golpe inicial); o dono ajusta os números de `slots` se ficar forte.
- `run_director.gd` é de outra sessão: a edição é **uma linha** (o `3` de `_give_stat` vira o limite do jogador), por pedido do dono (melhorias nesta fatia); registrada aqui.
- A dock com 5 + 5 + 7 + mira = 18 vagas passa de 1000 px: por isso o encolhimento automático.

## 6. Critérios de aceite

1. As vagas do jogador somam base + melhorias + vínculos, com teto 5 / 5 / 7; o jogador sem nada tem 2 / 2 / 3 como hoje.
2. Golpe, potenciador e melhoria só entram até o limite; acima disso a carta pede a troca como hoje.
3. O Repertório começa a run com 2 ataques (o segundo do tipo do Pokémon, não buff, sem repetir o inicial).
4. Os vínculos de vaga saem do sorteio (raridade 5) e valem no time.
5. A HUD, a pausa e as cartas mostram as vagas certas; a dock cabe na janela.
6. Os companheiros de run mantêm 2 / 2.
7. Suíte inteira passa; `save.json` igual; sem custo no estresse.

## 7. Decisões do dono (já dadas)

- Repertório entra; teto de ataques 5 (não 6); melhorias de vaga (stat) entram agora; layout dinâmico por causa dos vínculos de companheiros.
- Minhas propostas, que valem se o dono não disser o contrário: o teto de potenciadores é 5 e o de melhorias 7 (o que o web permite com tudo, vínculo incluído); o "Segundo golpe inicial" fica fora; o Repertório sorteia o segundo ataque com o `Rng.offer`.

## 8. Registro

- **V1–V3 (2026-12-08) — dados e lógica:** `balance.json` ganhou a seção `slots` (base 2/2/3; tetos 5/5/7). `Charmander` calcula `max_dmg/max_buf/max_stat = min(teto, base + Tenda + traits de aliados)` em `_rebuild_slots()` e espelha no `MoveBag`; `MoveBag.MAX_DMG` ficou como base para companheiros e ferramentas de dev. Tenda: melhorias `slotsDmg` (3 níveis, 2→5), `slotsBuf`, `slotsStat` e o Repertório (`moves`: começa com 2 golpes; o segundo é um ataque não-buff sorteado com `Rng.offer`). Traits `slotDmg/slotBuf/slotStat` de aliados marcadas `ready`. Edições mínimas em arquivos de outra sessão: `run_director.gd` (`_give_stat`) e `level_offer.gd` (cheio = limite do jogador). "Segundo golpe inicial" ficou de fora. Checks: `check_slots_v1` (novo), contagens de ids da Tenda atualizadas (17 do Pokémon, 11 do Treinador).
- **V5 (2026-12-08) — fechamento:** suíte completa sem falhas (a única, `check_upgrade_text_t1`, exigia número em todo `unit`; o Repertório mostra "ATIVO", então o check o exclui). `check_gacha_t4` oscila só quando surge um shiny sem moedas (aceita os dois textos). Estresse `ref` com `--fixed-fps 60`: 11,3 ms médio, 1211 nós, sem erros (antes ≈ 10,7–11,4). Bot não mede vagas. **Não verificado:** janela real menor que 1092 px lógicos, controle físico, partida longa com 5/5/7 vagas.
- **V4 (2026-12-08) — layout dinâmico** (subagente Opus 5.5, esforço médio; folha `docs/vagas-capturas.png`):
  - **Tenda de Pesquisa** (`scripts/upgrades_ui.gd`): o formato da aba sai da conta de linhas que cabem na altura útil do quadro (`GRID_H` 537 px): ficha alta (102 px) se as linhas cabem, senão a ficha baixa, que foi refeita (320 × 84: nome na largura toda, efeito numa linha, nível e marcas, "agora"/"próximo" à esquerda do selo; antes o nome cortava sob o selo, como "ESPAÇOS DE ATA" e "SORTE BRILHANTE"). Se nem as baixas cabem (Pokémon: 17 fichas = 9 linhas, 6 à vista), o quadro **rola por linhas**: as fichas moram numa página dentro de uma vista que recorta (`VistaFichas`), o foco puxa a linha para a vista (deslize de 0,12 s), a roda do mouse rola uma linha, as linhas fora da vista ficam transparentes e sem mouse (continuam no foco), ↑/↓ entre fichas vão por caminho fixo na mesma coluna (a busca por distância do Godot pulava para as abas quando a linha de cima estava rolada para fora), um trilho de latão à direita e plaquinhas "▲ MAIS n" / "▼ MAIS n" na moldura mostram o que falta. Treinador (11 = 6 linhas) cabe sem rolar. Também: a letra do selo desce até caber (preços de 5–6 dígitos do Treinador); o saldo desce de letra para não entrar no VOLTAR (com 24.100 entrava); efeito sem número (Repertório) mostra "ATIVO" na ficha e "+1" no Seu bônus; o Seu bônus do Pokémon aperta as linhas para os 17 caberem (9 linhas de 14 px) e o do Treinador ganhou a 11ª linha (a Sorte brilhante não aparecia); nomes curtos ATAQUES / POTENC. / MELHORIAS (os antigos invadiam a coluna vizinha).
  - **Dock** (`scripts/hud_dock.gd`): **sem mudança**. Com o teto (5 + 5 + 7 + mira) ela tem 1092 px lógicos; como o projeto usa `canvas_items` + `expand` com base 1280 × 720, a largura lógica nunca fica abaixo de 1280 (janela 1920 × 1080 e 1280 × 720 dão a mesma tela lógica): ela cabe em escala 1. O encolhimento só entra numa tela lógica mais estreita, simulada na captura (`content_scale_size` 1000 × 400): escala 0,85, legível; por isso não troquei por duas fileiras.
  - **Pausa, Ataques** (`scripts/pause_page_moves.gd`): com mais de 5 golpes a linha fica baixa (50 px, emblema 32) e a lista vai para um `ScrollContainer` (`ListaGolpes`, barra escondida, `follow_focus`): com 5 + 4 a lista passava do papel e cobria o rodapé. **Status** (`scripts/pause_page_status.gd`): com mais de 3 melhorias da run, grade de duas colunas (ícone, nome com reticências, ×n/teto; descrição na dica do mouse); com 6 a lista passava do papel.
  - **Cartas de nível / vagas cheias** (`scripts/level_ui.gd`): **bug corrigido** — só existiam 3 cartas montadas (`MAX_CARDS`); a troca com 4+ golpes, potenciadores ou melhorias indexava `_panels[3]` (erro) e as cartas 4+ não apareciam. Agora monta o maior entre 3 e os tetos de `Balance.slots`; com mais de 3 cartas o espaço entre elas cai para 12 px e a largura cai até caber (5 cartas: 236 px; 7: 165 px); o nome usa a maior letra (14 → 9) em que a palavra mais longa cabe ao lado do ícone, a mesma na fila toda; as teclas [1]–[9] escolhem. Corrigido também (já existia): ao abrir a troca, a carta que tinha o foco na oferta ficava erguida sem foco (dois tweens de erguer na mesma carta; agora um por carta).
  - **Checks:** novo `tools/check_slots_ui_v4.gd` (5/5/7: dock com 18 vagas dentro da tela; Ataques com 10 golpes e a lista seguindo o foco até o último e de volta; Status com a grade das 7 dentro do papel; troca com 5 e com 7 cartas, todas na tela e sem sobrepor, [5] e [7] soltam o certo). `check_upgrades_ui_t2`: em vez de conferir a posição fixa, anda o foco por todas as fichas das duas abas e confere que cada uma fica à vista e inteira no quadro, que as fora da vista ficam transparentes e sem mouse, que o Pokémon rola e o Treinador não, a roda do mouse (para baixo até o fim e de volta) e o Seu bônus das duas abas dentro da ficha. `check_upgrades_ui_t7`: ↓ com entrada de verdade até a última linha (Espaços de melhoria), Enter compra lá, ↑ volta à Vitalidade com o quadro no alto.
  - **Suíte** (0 SCRIPT ERROR, `--fixed-fps 60`): `check_slots_v1`, `check_slots_ui_v4`, `check_upgrades_t1`–`t3`, `check_upgrades_ui_t2`/`t3`/`t4`/`t7` (e `t5` sem `--fixed-fps`, como já era), `check_hud_run`, `check_pause_menu`, `check_level_ui_t1`–`t4`, `check_camp_t4`–`t7`. `check_pause_menu` imprime um `ERROR: Can't use get_node() with absolute paths` de `pause_page_settings.gd:166` (não é deste passo). `check_run_end_t3` falha com `--fixed-fps 60` e passa sem (depende de tempo real; não tocado).
  - **Não verificado:** janela de verdade com tela lógica menor que 1092 px (a captura simula); a Tenda e a pausa com controle físico (o teclado foi testado com `Input.parse_input_event`); o estresse (nada mexe em sistema de massa: só interface fora da run e a pausa). **Limites:** na pausa as linhas que passam da borda da lista aparecem cortadas (é o sinal de que há mais; não há seta); na Status com 4+ melhorias a descrição só aparece na dica do mouse e nomes longos ("Redemoinho extra") ganham reticências; no Treinador o preço de 5 dígitos fica com letra menor que os de 4.

