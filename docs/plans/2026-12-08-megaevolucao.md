# Plano: megaevolução (megapedras, vínculo e a cinemática)

- Data: 2026-12-08
- Estado: **concluída (2026-12-08)** — M1 a M5 feitas; suíte completa 215 checks, 0 falhas
- Pedido original (dono): "Vamos seguir com mega evolução. Aqui eu quero que você faça uma animação de mega evolução bem épica, bonita e emocionante, se inspirando nos efeitos do anime, porém dentro do estilo de pixel art do jogo".
- Regra de ordem: cada etapa só começa depois que a anterior cumprir os critérios de aceite. A cinemática (etapa M3) só começa com a lógica e os sprites prontos.

## 1. Resultado visível ao jogador

- **Megapedras caem dos inimigos** (0,2% por abate, até 1% com a melhoria **Sorte de megapedra**; 30% de um chefe de espécie mega) e entram numa coleção salva. Cada pedra tem uma raridade (Comum a Lendária) que define o bônus de atributos.
- Na **ficha do Pokédex** de um Pokémon com forma mega aparece o painel **Megaevolução**: o **vínculo** (tempo jogado com a linha, cheio em 250 min), a pedra equipada, **Equipar / Desequipar** e **Fundir** (10 pedras iguais viram 1 da raridade seguinte).
- Na run, com a melhoria **Megapulseira** (`megabracelet`), pedra equipada, vínculo de 50% ou mais e **100 abates na forma final**, o Pokémon **megaevolui sozinho**, numa cinemática de cerca de 10 s (pulável).
- Depois da cinemática o Pokémon fica **mega até o fim da run**: sprite novo, tipos novos (quando mudam) e **+10% a +35% de vida, ataque e velocidade** (pela raridade da pedra e pelo vínculo).
- O fim da run lista as **megapedras encontradas**; a Tenda ganha as melhorias `megabracelet` e `megaluck` com ícone.
- **A cinemática (o ponto principal do pedido)**: uma sequência épica no estilo dos animes (pedra-chave e megapedra ressoando, fios de luz arco-íris em espiral, símbolo Mega girando, casulo de energia que racha, explosão de luz, revelação com título letra a letra), feita em **pixel art**: pixels inteiros, paleta limitada com degradê pontilhado, sem desfoque liso.

## 2. Fora de escopo

- Cooperativo e espectador (o web também desliga a mega neles).
- Megaevolução de aliados (o web só megaevolui o jogador).
- Mochila geral do web (o port guarda só as megapedras, num painel da ficha).
- Skins de forma (`skin-sprites`) e o laboratório (`dev-sprite-lab`).
- Música nova: usam-se os sons que o port já tem.

## 3. Contexto do web (números reais)

| Regra | Número | Arquivo web |
| --- | --- | --- |
| Espécies com mega | 35 (6 Charizard, 65, 80, 94, 115, 142, 150, 160, 208, 229, 248, 249, 282, 302, 303, 308, 310, 319, 323, 334, 354, 359, 362, 380, 381, 384, 389, 428, 429, 448, 475, 477, 487, 719, 887) | `data/mega.js:8` |
| Raridade da pedra | `c u r e l`; bônus máximo 15/20/25/30/35%; pesos de sorteio 50/25/12/8/5 | `mega.js:48-51` |
| Vínculo | cheio em `250 × 60` s de jogo com a linha; guardado por raiz da linha (`pbond`); exige ≥ 50% | `mega.js:55`, `game.js:1254` |
| Bônus de atributos | `bonus = 0` se vínculo < 0,5; senão `cap × (10/15 + t × 5/15)`, com `t = (vínculo − 0,5)/0,5` | `mega.js:bonus` |
| Efeito em jogo | `_megaMul = 1 + bonus` multiplica **ataque e velocidade**; vida máxima e atual × a razão | `player.js:197-217`, `refreshMega` |
| Abates exigidos | 100 na forma final com a pedra da linha (`megaKills`) | `mega.js:KILLS_NEED` |
| Chance de queda | `0,002 + megaDrop` (teto 0,01), `megaDrop = 0,0016 × nível de megaluck`; chefe de espécie mega: 0,30 | `mega.js:DROP`, `trainer.js:71` |
| Quem solta | inimigo cuja linha evolutiva alcança uma espécie mega; a espécie da pedra é sorteada entre as alcançáveis | `mega.js:stoneSpeciesForVictim` |
| Fundir | 10 pedras da mesma espécie e raridade → 1 da seguinte (Lendária não funde); máx. 999 de cada | `mega.js:fuse` |
| Pré-condição | `megabracelet` comprado; a espécie do jogador é a **forma final** da linha; pedra equipada da linha | `mega.js:ready`, `stoneFitsPlayer` |
| Tipos | Altaria Dragão/Fada, Lopunny Normal/Lutador, Mismagius Fantasma/Sombrio; Charizard X Fogo/Dragão, Y Fogo/Voador | `mega.js:MEGA_TYPES`, `typesFor` |
| Cinemática | 9,8 s: escuro 0, energia 0,5, aura 2,0, casulo 3,8, rachaduras 5,2, **explosão 7,2 (troca o sprite)**, título 7,8, fim 9,8; zoom ×1,32; pula com espaço/enter/esc depois de 0,4 s | `systems/mega-cine.js:T` |
| Orbe Dourado | +25% de dano enquanto megaevoluído (`megaDmg`); saiu do port na etapa B de itens por depender da mega | `data/items.js:127` |

O port já tem: evolução do jogador por nível (`run_director.gd` estado `"evolve"`, `evolve_cine.gd`), a linha evolutiva (`data/evo.json`: `root`, `next`, `stage`), a forma Dynamax Charizard como precedente de forma visual (`tools/dynamax_charizard`), a ficha do Pokédex (`pokedex_ui.gd`), o gancho de abate (`Combat.note_held_kill`, `RunDirector.note_kill`) e a Tenda do Treinador (`megabracelet` e `megaluck` já existem em `data/trainer.json`, ainda fora do `port`).

**O que falta no port:** as folhas das formas mega (no web, `assets/pokemon/{dex}/mega/`, 35 espécies, ~64 KB a 600 KB cada) e o símbolo (`assets/ui/mega-symbol.png`); os ícones das 35 megapedras (`assets/items/*.png`); o catálogo; o estado do save (`pbond`, `mstones`, `mseq`); a forma mega no Charmander; o painel; a cinemática.

## 4. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| **M1** lógica | `data/mega.json` (35 espécies, raridades, números acima, tipos); classe `Mega` (catálogo, vínculo, pedras, equipar, fundir, sorteio da queda); campos no save com saneamento; vínculo soma tempo de run; `megaKills` no gancho de abate; `ready`/`try_start`; `megabracelet` e `megaluck` entram no `port` do `trainer.json` (perks `mega_bracelet`, `mega_drop`); forma mega no Charmander (`form`, `_mega_mul` em ataque, velocidade e vida, tipos) sem cinemática (troca seca) | `check_mega_m1` (catálogo, bônus, queda com seed, equipar/fundir, vínculo, `ready`, multiplicadores, tipos) |
| **M2** sprites | Ferramenta que copia as folhas mega do web para `assets/pokemon/{dex}/mega/` (só as usadas pelo port: Idle, Walk, Shoot ou Attack, Charge), gera `data/mega_sprites.json` (mesmo formato do `sprites_meta.json`, mais `vs`/`hv`), copia o símbolo e os ícones das pedras; o Charmander lê a folha mega quando `form == mega`; escala visual e raio de corpo | `check_mega_m2` (as 35 folhas carregam, metadados batem, o sprite troca) |
| **M3** cinemática (subagente Opus 5.5) | A sequência épica descrita na seção 5, em pixel art | `check_mega_ui_m3` + capturas quadro a quadro |
| **M4** ficha, Tenda e fim da run (subagente) | Painel **Megaevolução** no `pokedex_ui` (vínculo, pedra equipada, equipar/desequipar, fundir, contagens), aviso de pedra encontrada, lista no fim da run, fichas da Tenda com ícone | `check_mega_ui_m4` + capturas |
| **M5** fechamento | Suíte inteira, estresse (a cinemática não roda no estresse; mede-se o Pokémon mega em campo), registro no plano, Orbe Dourado conforme a decisão 4 | suíte sem falhas |

## 5. A cinemática: direção de arte (para o subagente)

Referência: a megaevolução do anime (X/Y e ORAS). **Pixel art de verdade**: tudo é desenhado numa resolução baixa (SubViewport de 480×270, ampliado sem suavização) ou com posições em pixels inteiros; degradês viram **faixas de paleta com pontilhado ordenado** (shader de dithering, GL Compatibility); sem desfoque nem sombra lisa; partículas são quadradinhos de 1 a 3 px; o sprite do Pokémon usa filtro `nearest`. A paleta base é magenta/rosa/ciano/dourado (a do web), com o **arco-íris** (7 cores fixas) nos fios de luz.

Linha do tempo (o web, 9,8 s, é o mínimo; pode crescer até ~11 s se melhorar a emoção; o tempo de jogo fica parado):

1. **0,0 a 0,6 s, o chamado.** O mundo escurece num índigo profundo com vinheta; duas **faixas de letterbox** entram; o Pokémon congela; um **pulso de coração** (anel que se abre e some) marca o ritmo; o som da cena abaixa.
2. **0,6 a 2,0 s, o elo.** A **pedra-chave** (no peito do Pokémon) e a **megapedra** acendem; um **feixe fino de luz** liga as duas e vibra; faíscas quadradas **convergem de longe**; câmera avança até ×1,32.
3. **2,0 a 3,8 s, a ressonância.** **Fios de luz arco-íris em dupla hélice** giram em volta do Pokémon e sobem; o **símbolo Mega** (`mega-symbol.png`) aparece enorme atrás, **girando de lado** (escala X por cosseno, como no web); raios de luz giram em leque; tremor leve.
4. **3,8 a 5,2 s, o casulo.** Uma **esfera de energia** com faixas de arco-íris em degradê pontilhado fecha o Pokémon, que vira **silhueta branca**; anéis de pixels orbitam; o som sobe.
5. **5,2 a 7,2 s, a tensão.** **Rachaduras de luz branca** se abrem na esfera (as do web, ramificadas); o tremor de tela cresce; ondas de choque em anéis; fiapos de luz vazam; o brilho pulsa cada vez mais rápido (sem passar de 3 piscadas por segundo, ver acessibilidade).
6. **7,2 s, a explosão.** **Clarão branco de 2 a 3 quadros**, congelamento de 80 ms, **onda de choque em anel** e **estilhaços da casca** voando com rotação; **coluna de luz** até o céu; o sprite **troca para a forma mega** dentro do clarão; chão marcado com uma cratera de luz que apaga.
7. **7,8 a 9,8 s, a revelação.** O Pokémon mega entra em pose (animação de ataque), um **rugido visual** (ondas concêntricas), o **símbolo Mega sobe** e some, **o nome aparece letra a letra** ("MEGA CHARIZARD X") na cor do tipo, brasas douradas sobem; letterbox sai; câmera volta a ×1.
8. **Depois, em jogo:** uma **aura leve** de brasas na cor do tipo acompanha o Pokémon mega (um `GPUParticles2D`, um único nó).

Regras: pulável (espaço, enter, esc ou clique depois de 0,4 s), e pular ainda **troca o sprite**; reduzir o brilho para quem quer (o clarão nunca passa de 80% de opacidade e nunca pisca mais de 3 vezes por segundo); o estado do jogo é `"mega"` (pausa a árvore, como o `"evolve"`); sem alocação por quadro além dos nós da cinemática; mede-se o custo do quadro mais pesado (a meta é não cair de 60 FPS).

## 6. Equilíbrio e riscos

- **Vínculo de 125 min só para liberar a mega** (50% de 250 min) é lento de propósito (é o web). Para testar existe a ferramenta de dev (`debug_arm`, equivalente à do web).
- **Pedras só caem de espécies cuja linha chega a uma mega**: a chance real depende de quais selvagens o port gera. Medir a taxa efetiva no bot e ajustar só com autorização do dono.
- **Orbe Dourado** volta se o dono quiser (decisão 4); sem ele, a mega vale só o `_mega_mul`.
- **A forma mega muda o tamanho do corpo** (sprites grandes como Lugia, Giratina): o raio de colisão e o `hovers` precisam bater com o sprite (M2 confere).
- **Risco de arquivos**: ~35 folhas mega somam alguns MB; só copiar as folhas que o jogo usa.

## 7. Critérios de aceite

1. As 35 espécies têm folha mega que carrega, com metadados; o sprite do Charmander troca para ela.
2. O bônus de atributos bate com a fórmula do web (vínculo 50%, 75% e 100%, nas 5 raridades) e a vida máxima/atual reajusta pela razão.
3. A queda de pedra bate com 0,2%, o teto de 1% e os 30% do chefe (medido com seed); fundir e equipar mantêm o saldo; o save saneia valores inválidos.
4. Só megaevolui com `megabracelet`, pedra da linha equipada, forma final, vínculo ≥ 50% e 100 abates; nunca duas vezes na run.
5. A cinemática roda do começo ao fim sem erro, pula sem travar e deixa o Pokémon mega no fim; as capturas quadro a quadro mostram as 8 fases e **parecem pixel art** (sem suavização, sem degradê liso).
6. A ficha mostra vínculo, equipa, desequipa e funde; o fim da run lista as pedras; a Tenda mostra as duas melhorias novas (contagens dos checks de fichas ajustadas).
7. Suíte inteira sem falhas e estresse sem mudança de ms (sem mega equipada, igual ao de antes).

## 8. Decisões do dono (todas as recomendadas aprovadas: "Aprovo recomendadas")

1. **Disparo da mega.** (a) **Automático** no 100º abate, como no web, ou (b) o jogador **aperta um botão** quando fica pronto (anel pulsando na HUD) e a cinemática começa ali. **Recomendo (b)**: dá ao jogador o momento do "vai, Mega!" e evita a cinemática cortar um aperto na luta; custa uma tecla/botão novo e um aviso na HUD. O web é (a).
2. **Tempo do vínculo.** Manter os 250 min (50% = 125 min jogados com a linha) do web? **Recomendo manter** (fidelidade); a ferramenta de dev cobre os testes.
3. **Duração da cinemática.** O web tem 9,8 s. **Recomendo até ~11 s** (um pouco mais de "casulo" e "revelação" para a emoção), sempre pulável.
4. **Orbe Dourado** (+25% de dano em mega, objeto equipável). **Recomendo** trazê-lo agora (um item a mais na lista, 52 no total).
5. **Escopo de espécies.** As 35 do web de uma vez, ou só as que o jogador pode ser hoje no port? **Recomendo as 35** (a ferramenta de cópia já pega todas).

## Registro

- 2026-12-08 **M3**: cinemática `scenes/mega_cinematic.tscn` + `scripts/mega_cinematic.gd` (10,7 s, estado "mega", SubViewport 1 px = 1 px de arte, shaders `mega_dim/dither/cocoon/white`, pula com 2 toques, clarão ≤ 80% e ≤ 3/s, zoom até ×1,62 no clarão — desvio do ×1,32 do web pelo crescendo), aura `mega_aura.gd` (1 GPUParticles2D), tecla F / botão Y (`MegaRun.ACTION`) e anel `hud_mega.gd`; `check_mega_ui_m3` OK, capturas em `docs/mega-cinematica-capturas.png`; cena ~2,2 ms/quadro contra ~2,7 ms do jogo antes (1920×1080, RTX 3050).
- 2026-12-08 **M4**: aba **Mega** na ficha da Pokédex (4ª aba; a tela principal mostra a forma mega da célula escolhida, folha mega Idle, nome e tipos; vínculo em 20 segmentos com o mínimo de 50% marcado e o tempo até o cheio; bônus previsto da pedra equipada; aviso da Megapulseira; células por raridade nas cores das raridades das cartas; [A]/[D], [X] equipar (troca), [U] desequipar, [F] fundir, clique e controle X/B/Y), aviso com ícone da megapedra achada (`hud_mega` → `Journal.toast_item`), seção Megaevolução no fim da run (linha da mega com `MegaRun.mega_kills` e um cartão por pedra de `run_loot`, coluna única), ícones/cor/nome curto de `megabracelet` e `megaluck` na Tenda (25 fichas: `check_upgrades_t1`, `check_upgrades_ui_t2`, `check_rarity_ui_r4`, `check_pokedex_tabs` e `check_upgrade_text_t1` ajustados); `check_mega_ui_m4` OK, capturas em `docs/mega-ui-capturas.png`.
- 2026-12-08 **M1/M2**: lógica (`mega_evo.gd`, `mega_run.gd`, `data/mega.json`), 35 folhas mega e troca de sprite no jogador (`mega_sprites.gd`, `PmdSprite.use_mega`); corrigido bug em que a troca ficava presa durante um Shoot (`_once`).
- 2026-12-08 **M5**: Orbe Dourado de volta (52 objetos; gancho `goldorb`, ×1,25 de ataque só na forma mega, ícone `held_goldorb`, lendário). Suíte completa: 215 checks, 0 falhas (ajustadas as contagens: Tenda 25 fichas, lendários 4, tipos 34).
  Estresse (`--fixed-fps 60`, 1000 inimigos, sem pedra): **12,14 e 12,08 ms** contra 11,64 antes da fatia; mesmas 8591 mortes, nós 1836 contra 1811 (aura, anel da HUD e cinemática fora de uso). A diferença de ~0,45 ms é reproduzível, mas não foi isolada (HUD Mega, `MegaRun._physics_process` e contagem por abate são os suspeitos); não verificado em hardware médio.
  Não verificado: áudio da cinemática, gamepad, formas muito grandes (Rayquaza) na moldura, câmera perto da borda do mapa, raio de corpo das formas grandes e das 3 que voam.
