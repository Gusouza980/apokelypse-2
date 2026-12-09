# Plano: raridade das cartas de nível e a Sorte de raridade

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono pediu: "o próximo passo ... será justamente a raridade das cartas").
- Pedido original (dono): implementar a raridade das cartas de nível (Comum a Lendário), que ficou de fora da fatia
  `2026-12-08-cartas-de-nivel` junto com a melhoria `luck` (Sorte de raridade) da Tenda do Treinador.

## 1. Resultado visível ao jogador

- Cada carta de **golpe novo, potenciador novo e melhoria de atributo** sai com uma raridade sorteada: Comum (×1,0),
  Incomum (×1,1), Raro (×1,2), Épico (×1,3) ou Lendário (×1,4). A raridade multiplica os números do golpe (e o bônus de
  cada melhoria dele) ou o valor da melhoria de atributo.
- A carta mostra a raridade: selo com o nome e o multiplicador, cor da borda, texto com os números já multiplicados e,
  na ficha, um bloco "Rareza" com cada número sem raridade → com raridade. O Lendário ganha um brilho animado.
- Cartas de **melhoria de golpe** (subir de nível) e de **evolução** herdam a raridade do golpe que você tem. Os golpes e
  melhorias na pausa e na barra mostram a raridade.
- A Tenda do Treinador ganha a **Sorte de raridade** (5 níveis): cada ponto empurra o sorteio para raridades altas.

## 2. Fora de escopo

- Itens (a "Caramelo Raro" que sobe a raridade de um golpe, `luckAdd` de objetos): o port não tem itens.
- Raridade dos companheiros (`allyRarity`, vínculos): é outro sistema e já existe no port.
- Raridade de golpes de companheiros de run (entram sempre Comuns, como hoje).
- Melhorias especiais (`syn_*`) e a Saraivada (`shots`): no web são `noTier` (contagens, não valores) e seguem assim.
- Cooperativo (o web manda o tier na rede).

## 3. Contexto: web (fonte) e port

Web (`/home/gustavo/Work/personal/apokelypse/js`):

| Regra | Número real | Arquivo |
| --- | --- | --- |
| Raridades | Comum ×1,0 (peso 70), Incomum ×1,1 (20), Raro ×1,2 (7), Épico ×1,3 (2,5), Lendário ×1,4 (0,5); cores `#9fb1c9 #5fe08a #4fb4ff #c47bff #ffcb3d` | `data/rarity.js` |
| Sorte | cada ponto multiplica o peso da raridade `i` por `1,15^i`; a Tenda dá 1 ponto por nível (máx. 5); itens somam (fora) | `rarity.js` (`odds`, `LUCK_STEP`), `trainer.js` (`luck`), `levelup.js` (`luckOf`) |
| Sorteio | cada carta nova / de melhoria de atributo sorteia o seu tier ao ser montada; as de subir de nível e de evolução usam `m.tier` do golpe | `systems/levelup.js:164-234` |
| Golpe | o tier multiplica a base (`dmg amount speed radius dur arc width life size pull knock stun charge`, `stats/typeBoost/defType`); a recarga **divide**; contagens, perfuração e `spread` não mudam | `data/moves.js` `applyTierBase` (565-580) |
| Melhorias do golpe | cada passo de `ups` e a evolução: o fator `f` vira `1 + (f−1)·T` (a recarga com piso 0,2); os campos somados (`count`, `pierce`…) não mudam; o `amount` de potenciador também | `moves.js` `applyMods` (599-615) |
| Melhoria de atributo | `apply(pl, T)`: cada valor × T (`atk +10%·T`, `hp +20·T`, `heal 45%·T`, `cd −8%·T`…); cada empilhada guarda o seu tier (`statTiers`); `shots` e `syn_*` sem tier | `levelup.js` STATS, `player.js` `takeStat` / `replaceStat` / rebuild (305-361) |
| Texto | os números do texto da carta saem × T (`tierText`, `statDesc`); na ficha, "Rareza: nome · todos os números ×X" e cada atributo sem → com raridade | `moves.js` `tierText`, `levelup.js` `statDesc`, `ui/run-ui.js` (365-410) |
| Custo da Sorte | 2600 × 1,9^n, 5 níveis | `data/trainer.js` |

Port: `level_offer.gd` monta as cartas (o `Offer.build` do plano das cartas de nível já recebe `count` e `banned`);
`move_bag.gd` cria os golpes e aplica os passos (`apply_mods` estático, `leveled`, `evolve`, `replace`);
`charmander.gd` `apply_stat_effect` / `rebuild_stats` reaplica as melhorias de atributo por empilhada (`stat_stacks`,
só contagens, sem tier); `run_director.gd` `apply_card` / `replace_with` / `_give_stat`; `level_ui.gd`,
`pause_page_moves.gd`, `pause_page_status.gd`, `hud_dock.gd` mostram as cartas e golpes. `Rng` tem um stream por sistema.

## 4. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| R1 | Dados e sorteio: seção `rarity` em `balance.json` (nomes, mult, cores, pesos, `luck_step`); `scripts/card_rarity.gd` (`info`, `mult`, `odds`, `roll`); stream `Rng.rarity` (não mexe no sorteio das cartas); `luck` entra no `port` da Tenda e em `Perks.luck` | `check_rarity_r1` (odds sem sorte = 70/20/7/2,5/0,5%; com sorte 5 = números do web) |
| R2 | Golpes: `tier` no golpe; base ×T e recarga ÷T na criação; `apply_mods` com o fator `1+(f−1)·T`, evolução inclusa; `try_add`, `try_add_buff`, `replace` recebem o tier; a ficha de nível (`leveled`) preserva | `check_rarity_r2` |
| R3 | Melhorias de atributo: `stat_tiers` por empilhada, `apply_stat_effect(id, T)`, vida e fruta × T, `replace_with`; cartas ganham `tier`/`show_tier`; `Offer.build` sorteia com a Sorte; `apply_card` passa o tier | `check_rarity_r3` |
| R4 | Visual (subagente): selo, borda e cor por raridade nas cartas, texto multiplicado, bloco de raridade na ficha com "sem → com", brilho do Lendário, raridade na pausa e na barra; ícone e linha da Sorte na Tenda | capturas + `check_rarity_ui_r4` |
| R5 | Suíte completa, estresse, bot (faixa 800–1200), registro e docs | suíte sem falhas |

## 5. Equilíbrio e riscos

- A raridade média sem sorte é ×1,04 nos números; com a Sorte 5 sobe para perto de ×1,15. O bot precisa continuar na
  faixa 800–1200; se passar, a decisão de nerf é do dono (o web é a referência).
- Os 3 stats `hp`, `rgn` e `heal` não têm teto no web; com tier ×1,4 a vida sobe 28 por carta. Mantido como no web.
- Os tetos das melhorias (`atk` 40 etc.) contam empilhadas, não o valor: com tier o teto de dano pode passar de ×1,10^40;
  igual ao web.
- O sorteio da raridade usa um stream próprio para não alterar quais cartas aparecem (os checks e o bot continuam
  determinísticos). Cada carta nova consome 1 sorteio.
- O perfil de estados do golpe (`Combat.profile`) é atualizado a cada lançamento, então tier e nível novos entram sem cache velho.

## 6. Critérios de aceite

1. Sem sorte as raridades saem em 70 / 20 / 7 / 2,5 / 0,5 % (medido em muitos sorteios); com a Sorte 5 as chances batem a fórmula do web.
2. Um golpe Lendário tem dano e área ×1,4 e a recarga ÷1,4; uma melhoria do golpe dá `1+(f−1)·1,4`; as contagens não mudam.
3. Uma melhoria de atributo Lendária vale ×1,4 (ex.: +14% de dano em vez de +10%) e guarda o tier por empilhada; trocar a melhoria remove os tiers dela.
4. Cartas de subir de nível e de evolução mostram a raridade do golpe; golpes de companheiros seguem Comuns.
5. A carta mostra selo, cor e números multiplicados; a ficha mostra "sem → com raridade"; a pausa mostra a raridade.
6. A Sorte da Tenda compra, custa o do web e muda o sorteio.
7. Suíte inteira sem falhas; estresse sem mudança de ms; bot na faixa.

## 7. Decisões do dono (já dadas)

- Seguir com a raridade das cartas (e a Sorte), que ficou de fora da fatia das cartas de nível.

## 8. Registro

- **R1–R3 (2026-12-08) — dados e lógica:** `balance.json` `rarity` (nomes, ×1,0 a ×1,4, pesos 70/20/7/2,5/0,5, cores, `luck_step` 1,15); `scripts/card_rarity.gd` (`info`, `mult`, `odds`, `roll`); stream `Rng.rarity`; `luck` no `port` da Tenda e em `Perks.luck`. `MoveBag`: `apply_tier_base` (base ×T, recarga ÷T, mapas stats/typeBoost/defType ×T), `apply_mods` com `1+(f−1)·T` (a recarga com piso 0,2; evolução inclusa; `spread` e os campos somados não mudam), `try_add`, `try_add_buff` e `replace` recebem o tier. `Charmander`: `stat_tiers` (tier por empilhada), `stat_mult`, `stat_sum`, `apply_stat_effect(id, tier_mult)` (atk, spd, cd, def, rgn, mag, xp, area, mine, aura, pspd e Cobertura × T; `shots` e as `syn_*` de contagem sem raridade, como `noTier` do web); vida e fruta × T. `RunDirector`: `_give_stat`, `replace_with` e `apply_card` passam o tier. `LevelOffer.build(..., luck)`: cartas de golpe novo e de atributo sorteiam a raridade só depois de escolhidas; "up" e "evo" herdam a do golpe (arquivo da outra sessão, edição mínima). Check: `tools/check_rarity_r1.gd` (chances do web com e sem Sorte, números do golpe Lendário, passo 1+(f−1)·1,4, vida +28, rebuild, troca, ofertas).
- **R5 (2026-12-08) — fechamento:** suíte completa (191 checks) sem falhas reais: `check_gacha_iv_t9` falhou uma vez com o erro do renderer headless (`Parameter "t" is null`) e passa sozinho. Estresse `ref` com `--fixed-fps 60`: 10,7–10,8 ms médio, 0 erros (antes 11,3–11,5). Bot (4 espécies × 4 sementes, tempo de 15 min, abates): com raridade 775 / 1136 / 905 / 892 (média 927); a mesma cópia com todos os multiplicadores em ×1,0: 911 / 944 / 1078 / 947 (média 970). A diferença (−4%) fica dentro do ruído do bot (a mesma espécie varia 185 abates entre sementes); a raridade não elevou o bot. **Não verificado:** a Sorte em partida real e o efeito do Lendário no ritmo de uma run longa (o bot não escolhe cartas pelo valor).
- **R4 (visual)**: `CardRarity` ganhou `stat_desc`, `tier_text`, `num`, `mult_text`, `label` e `first_amount` (regras de
  `statDesc`/`tierText` do web, 1 casa e vírgula, sem ",0"). Tela de nível (`level_ui.gd`): selo "Nome ×1,1" ao lado do
  tipo de carta (Comum cinza; os outros na cor cheia com texto escuro; a letra desce 10→8 e, sem espaço, sai o "×"), fundo
  e borda puxados para a cor, halo atrás da carta (Incomum a Lendário; some no modo veto) e, no Lendário, halo que
  respira, reflexo que passa e três faíscas (um tween em laço, roda com a árvore pausada). Linha da carta com os números
  multiplicados (atributo, "up" e "evo"). Ficha: bloco "Raridade: nome · todos os números base e de melhoria ×X"; no golpe
  novo, as linhas da direita viram "sem » com raridade" (seta na cor da raridade) para a ficha não crescer; em "up"/"evo"
  o bloco lista dano base, recarga, área, duração, largura e velocidade sem → com (potenciador: recarga e duração);
  atributo: "Efeito +10% → +13%". Pausa: selo da raridade em cada golpe/potenciador e na ficha (com o passo seguinte
  multiplicado); melhorias com um quadradinho por empilhada na cor da raridade (acima de 8, um por raridade com a
  quantidade). Dock: gema no canto do golpe/potenciador com raridade > 0, tier na assinatura. Tenda: ícone "clover",
  `SORTE` no Seu bônus, "AGORA +N"; o ícone do Seu bônus do Treinador encolhe com 16 linhas (passo 27 px). Contagens dos
  checks 15 → 16. Check `check_rarity_ui_r4`; capturas em `docs/raridade-capturas.png`.
  Não verificado: janela estreita real (só 1280×720 e a conta da fila), controle físico, leitura em monitor pequeno do
  texto da Sorte na ficha (o `unit` longo desce para 7 px). Desvio conhecido do web mantido: no Vigor o texto vira
  "+28 de vida máxima, e recupera esses 20." (só o primeiro número muda, como `statDesc`; o jogo cura 28).
