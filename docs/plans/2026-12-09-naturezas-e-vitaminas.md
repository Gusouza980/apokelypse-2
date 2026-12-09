# Naturezas e vitaminas

## Pedido original

Portar **naturezas** e **vitaminas** do web e, além disso:

1. **Balancear as vitaminas**: no web elas parecem inúteis nas runs. Torná-las relevantes sem quebrar o equilíbrio
   (números com contas e tetos, comparados com cartas de nível, itens, maestria e IVs).
2. **Escolha de vitaminas ao pular** uma escolha de subida de nível, como no web.
3. **Pokédex mostra a natureza** do Pokémon e os efeitos dela, no estilo LCD do aparelho.

## Resultado visível ao jogador

- Na tela de subida de nível aparece o botão **Pular [Espaço]** (Select no controle). Pular abre, na mesma tela,
  **"Escolha uma vitamina"**: duas cartas (rosadas, selo "Vitamina", doses x/10) e, na ficha de baixo, o atributo
  de agora » com mais uma dose. Às vezes (8%) as cartas são **Troca extra**, **Veto extra** ou **Baga amarga**.
- A vitamina escolhida vale até o fim da run e aparece na pausa (aba Status: "Vitaminas: Proteína ×2, ...").
- Cada Pokémon seu tem uma **natureza** fixa (a da linha evolutiva). Ela muda ±10% dois atributos da espécie e
  aparece na **Pokédex, aba Dados**: nome, distintivos ▲ verde / ▼ vermelho, descrição curta, e os rótulos das barras
  que ela mexe pintados de verde/vermelho com a seta. O "visto" mostra **???**. A pausa também mostra a natureza.

Capturas: `docs/naturezas-vitaminas.png` (`tools/capture_naturezas.gd`, 4 quadros 1280×720): escolha de vitamina com
doses já tomadas; as de identidade; Pokédex com a natureza; pausa com natureza e vitaminas.

## Fora de escopo

- **Menta** e a Loja Kecleon (trocar a natureza): o port só **lê** `save.pnat` (save vindo do web).
- **Habilidades** e **MT** (o resto do `mons.js`).
- Naturezas nos **companheiros** (o web também não aplica: `run-ally.js` usa a espécie sem `monFor`).
- Vitaminas da **invasão** (`data/invasion.js`), PvP e cooperativo.
- Vitaminas como inventário persistente (no web elas são **só da run**; ver Dúvidas).

## Contexto do jogo web

Clone local (`a8ed181e`, 2026-11-27) conferido com `origin/main` (`44e667a1`, 2026-12-05) por `gh api`:
`natures.js`, `vitamins.js`, `levelup.js`, `mons.js`, `dex-extras.js`, `abil-pt.js` e `stats.js` são **iguais**;
`run-ui.js` e `player.js` só diferem no evento de Natal (nada de vitamina).

### Naturezas

- `js/data/natures.js:9-35`: 25 naturezas `{id, n, up, down}`; 5 neutras (hardy, docile, bashful, quirky, serious).
  Atributos: `pa` Ataque, `sa` At. Especial, `df` Defesa, `sd` Def. Especial, `spd` Velocidade. A vida nunca muda.
- `js/data/abil-pt.js:3-9`: nomes em português (`G.NATURE_PT`).
- `js/systems/mons.js:72-81` (`applyNature`): `up ×1,1`, `down ×0,9` **no atributo da espécie**, `atk = max(pa, sa)`.
  `monFor` (`:87-91`) aplica antes de `playStats` (shiny, papel evolutivo, IV): a natureza vem **antes do IV**.
- **Sorteio e persistência** (`mons.js:13-19, 46-58`): por **raiz da linha evolutiva** e por conta, sem gravar:
  `hash(save.created + ':' + raiz + ':nat')` (FNV-1a 32 bits + mistura MurmurHash) × 25. Saves antigos já têm a sua.
  A **Menta** grava `save.pnat[raiz] = [id, data]` (`:65-70`), saneada em `core/db.js:392-399`.
- Onde entra: `game.js:119` (parceiro da run), `player.js:550` (`evolveTo` reaplica na nova forma), `ui/menu.js:737-745`
  (ficha da coleção: barras com `nat-up`/`nat-down`), `ui/dex-extras.js:4-36` (bloco "Naturaleza" com distintivo verde do
  que sobe, vermelho do que desce, cinza "neutra"). Não tem relação com IV além da ordem (natureza × espécie, depois IV).

### Vitaminas

- `js/data/vitamins.js:5-26`: `ATK_MUL = 0,01`. Mais PS `+5` vida; Proteína `+0,01` no `pa`; Ferro `+1` df; Cálcio
  `+0,01` no `sa`; Zinco `+1` sd; Carbos `+1` spd. **Sem teto.** Só na run (`player.vitaminStacks`, `player.js:165`).
- `:38-47` identidade: Troca extra (+1 `rerollTok`), Veto extra (+1 `banTok`), Baga amarga (cura 25%, `atkMul ×0,92`
  para sempre, `player.js:322-323`).
- `:50-58`: `rollPair` = 2 diferentes ao acaso; `rollSkip` = 8% de 2 das 3 de identidade.
- `:60-91`: `apply` soma a dose e aplica; `reapplyFlats` repõe depois da evolução; `hpBonus` entra no rebuild
  (`player.js:319-320`, `addMaxHp` = vida máxima e atual, `:499`).
- **Como se obtém**: só ao **Pular** a carta de nível (`ui/run-ui.js:147-183`, tecla Espaço em `game.js:913`). O botão
  aparece em toda oferta de recompensa e some na troca "vagas cheias" (`:95`). Pular cancela a escolha dupla e o nível
  conta como gasto (`finishVitaminPick` → `cb(..., true)`).
- Histórico (`js/data/changelog.js`): `:1233` +1 inteiro → `:1156/2344` +0,05× → `:1090` (2026-10-26) **+0,01×**.
  O web cortou o ataque para 1/5; é por isso que hoje elas quase não aparecem na run.

## Rebalanceamento das vitaminas

### Por que eram inúteis

Pular troca **uma carta** por **uma dose**. No port, uma carta de atributo vale: Vigor +20 vida, Potência +10% de dano
em tudo, Couraça −6% de dano recebido, Corrida +7% de velocidade (`level_offer.gd STATS`, `charmander.gd
apply_stat_effect`). A dose do web valia 1/4 de Vigor, **1/10** de Potência (e só em metade dos golpes), ~1/8 de
Couraça (Ferro +1 com Charmander df 43: −0,8% do dano físico) e ~1/7 de Corrida. Ninguém pula por isso.

### Regra nova

Cada dose vale **cerca de metade da carta equivalente**, e só onde a vitamina age; **teto de 10 doses de cada uma por
run** (os jogos: 10 vitaminas enchem um atributo). Pular continua pior do que pegar uma carta boa, mas passa a ser a
saída certa quando a oferta não serve (vagas de melhoria cheias: o port começa com 3), e não ocupa vaga.

| Vitamina | Web (dose) | Port (dose) | Carta comparável | Dose ÷ carta | 5 doses (Charmander) | Teto (10 doses) |
| --- | --- | --- | --- | --- | --- | --- |
| Mais PS | +5 vida | **+10 vida** (e cura 10) | Vigor +20 | 50% | +50 (87 → 137) | +100 |
| Proteína | +0,01 no pa (≈ +1%) | **+5% no Ataque** (golpes físicos) | Potência +10% em tudo | 50% (só físico) | +25% dano físico | +50% |
| Cálcio | +0,01 no sa (≈ +1%) | **+5% no At. Esp.** (especiais) | Potência +10% | 50% (só especial) | +25% dano especial | +50% |
| Ferro | +1 df | **+10 Defesa** | Couraça −6% em tudo | ~55–115% só no físico | df 43 → 93: dano físico ×1,215 → ×0,927 (−24%) | df 143: ×0,798 (−34%); piso ×0,78 em 152 |
| Zinco | +1 sd | **+10 Def. Esp.** | Couraça | idem, só especial | sd 50 → 100: ×1,152 → ×0,904 (−22%) | sd 150: ×0,785 (−32%) |
| Carbos | +1 spd (≈ +1%) | **+4% de velocidade** | Corrida +7% | 57% | +20% | +40% |
| Troca/Veto extra, Baga amarga | — | iguais ao web (8%; −8% de dano e cura 25%) | — | — | — | sem teto (como o web) |

Contas: guard = `clamp((75/def)^0,35; 0,78; 1,25)` (`stats.js`, `Stats.guard`). Proteína/Cálcio somam por dose
(`1 + 0,05·n`), não compõem; a Potência compõe (`×1,1^n`). Ataque e defesa entram em `Combat.set_species_attack` e
`guard` (mesma camada do IV); vida e velocidade no `rebuild_stats`.

### Comparação com os outros sistemas do port

| Sistema | Ganho máximo | Custo |
| --- | --- | --- |
| Cartas de nível | Potência ×1,1 por carta (até 40); vagas de melhoria 3 a 7 | 1 nível cada |
| Itens (objetos) | `atk_mul` até ×1,6 sobre o resto (`charmander._apply_held`) | sorte de baú/chefe |
| Maestria (permanente, em construção) | ataque estimado até ×1,40 no nível 30, +4 vida, +1 df/sd/spd | centenas de runs |
| IV (permanente) | 0,70 a 1,35 por atributo (IV 31 vs neutro 14: +31%) | gacha |
| Natureza (permanente) | +10% num atributo, −10% noutro | fixa (Menta fora de escopo) |
| **Vitaminas (só na run)** | +50% de um lado do ataque, +100 vida, +100 df/sd, +40% velocidade, **cada** no teto de 10 | **1 carta de nível por dose** |

Chegar ao teto de uma vitamina custa 10 cartas (≈ ×2,6 de Potência abandonados) e depende do sorteio do par (cada
vitamina aparece em 1/3 dos pulos): não supera cartas, mas não é mais desprezível.

### Efeito aproximado numa run

Run de estresse chega ao nível 30 em 20 min. Supondo **6 pulos** (oferta ruim no fim da run) com escolhas boas para um
atacante físico como o Charmander (4 Proteína, 2 Ferro):

| | Web | Port |
| --- | --- | --- |
| Dano físico | +4% | **+20%** |
| Dano físico recebido | ×1,215 → ×1,198 (−1,4%) | ×1,215 → ×1,063 (**−12,5%**) |
| Tempo de vida contra golpes físicos | +1,4% | **+14%** |

Com 6 doses de Mais PS: +30 vida no web, **+60** aqui (o Charmander começa com 87).

### O que o bot mede

`tools/sim_run.gd` escolhe sempre a 1ª carta (`_choose(0)`) e **nunca pula**, e roda com save na memória
(`created 0` → natureza neutra). Ele **não mede** vitaminas nem naturezas; o equilíbrio delas fica pelas contas acima e
pelo teto (o bot também não mede buffs: memória "platô do bot aceito"). Não rodei o bot (nada no equilíbrio dele mudou).

## Decisões e desvios

- **Natureza sem gravar** (como o web): sai de `save.created` + raiz. Isso já é a "persistência": `created` é gravado no
  save; save antigo sem `created` ganha um na migração (`SaveGame.migrate`, já existente) e a partir daí a natureza fica
  fixa. Um save do web dá as mesmas naturezas aqui (o hash bate bit a bit: `check_nature_table`). `pnat` (Menta) é lido.
- **Save só na memória** (checks, estresse, bot) agora tem `created = 0`, e `created 0` = **todas neutras**: os ~200
  checks com números exatos e a medição de estresse continuam iguais e determinísticos (antes `created` era a hora).
  O diário (`journal.gd`) também semeia de `created`; nos testes ficou fixo em 0 (antes variava com a hora).
- Natureza só no **parceiro** (como o web). Na **evolução dentro da run** o port já trocava vida e velocidade pela espécie
  crua (sem IV nem brilhante: simplificação antiga do `run_director._apply_evo_job`); agora a velocidade leva a natureza.
  O IV continua de fora na evolução (não mexi: fora do pedido).
- **Vitaminas** em `%` da espécie no ataque e na velocidade (o web soma no número cru; `+0,05` no pa ≈ 1 → 5%), para
  valer igual para quem tem ataque alto ou baixo. Defesa e vida seguem somas fixas, como no web.
- **Teto** de 10 doses por vitamina (o web não tem): sem ele, pular sempre seria uma fonte infinita. Vitamina no teto
  sai do sorteio; com todas no teto, só as de identidade.
- Stream de RNG próprio (`Rng.vitamin`): pular não muda as cartas que vêm depois.
- **Espaço pula** (como o web) e é tratado antes do `ui_accept` (no Godot o Espaço também confirma). Confirmar continua
  com Enter, A do controle, clique ou [1]/[2]. Select do controle pula. Antes, "Pular melhoria" existia só em debug e
  só fechava a tela.
- Ícones das 6 vitaminas copiados do web (`assets/items/vitamins/*.png`, 24 px); identidade com `UiIcons` (troca, veto,
  baga).
- Pokédex: o bloco da natureza fica **na aba Dados, abaixo do IV total**, numa linha só + a descrição, para caber na
  tela de dados (226 px) sem rolar; a aba **já rolava ~12 px** antes (o fim do "Estilo"), e continua rolando. Rótulo das
  barras 100 → 118 px para "Velocidade" + seta. Setas em pixel art (a Silkscreen não tem ▲▼ nem "−"; uso "-").
- A Pokédex **não** mostra vitaminas: elas só existem durante a run (no web também). Ficam na pausa (aba Status).

## Passos

1. Dados: `data/natures.json` (25, nomes do web, textos curtos), `data/vitamins.json` (valores novos, `web` ao lado,
   teto, identidade). Lidos uma vez (`Natures.ensure`, `Vitamins.ensure`).
2. `scripts/natures.gd` (`class_name Natures`): hash do web, `rolled`, `of_save`/`of_dex`, `apply`, textos.
3. `scripts/vitamins.gd` (`class_name Vitamins`): tabela, `roll_skip`, fatores por dose, ícones.
4. Parceiro (`charmander.gd`): natureza em `_apply_species` antes do IV; `vit_stacks`, `bitter_n`, `_side_st`,
   `_apply_side`, `side_stats`, `take_vitamin`; vida/Carbos/Baga no `rebuild_stats`.
5. `run_director.gd`: `skip_offer`, `apply_vitamin`; natureza na velocidade da evolução. `rng.gd`: stream `vitamin`.
6. `level_ui.gd`: botão Pular, modo vitamina (cartas, ficha, faixa, teclado e controle).
7. `pokedex_ui.gd`: bloco Natureza, barras com cor/seta, "???" no visto. `pause_page_status.gd`: natureza e vitaminas.
8. `save_game.gd`: save na memória com `created 0`.
9. Checks, capturas, estresse, suíte inteira.

## Critérios de aceite

- [x] 25 naturezas com os números do web; hash igual ao web; neutra com `created 0`; Menta lida. (`check_nature_table`)
- [x] Natureza entra no ataque/defesa/velocidade do parceiro antes do IV; migração e ida/volta do JSON mantêm a
  natureza. (`check_nature_stats`)
- [x] Pular abre 2 vitaminas, escolhe por teclado/controle/mouse, aplica e conta o nível; botões certos; proteção de
  abertura; sem estouro em 1280×720 nos 3 tamanhos de HUD; mesmo seed, mesmo par. (`check_vitamin_skip`)
- [x] Cada vitamina aplica o número da tabela, sobrevive a rebuild e evolução, respeita o teto; identidade funciona.
  (`check_vitamin_stats`)
- [x] Pokédex mostra nome, distintivos, descrição, cores nas barras; visto "???"; desconhecido nada; cabe sem rolar.
  (`check_nature_dex`)
- [x] Capturas conferidas.
- [x] Estresse sem custo novo no laço quente (nada novo por quadro).
- [x] Suíte inteira.

## Registro

- Checks novos: `tools/check_nature_table.gd`, `tools/check_nature_stats.gd`, `tools/check_nature_dex.gd`,
  `tools/check_vitamin_stats.gd` (`--fixed-fps 60`), `tools/check_vitamin_skip.gd` (`--fixed-fps 60`): todos OK.
- Áreas (`run_checks.sh nature vitamin level cards stats iv pokedex dex save persist hud title shiny journal buffs pause
  status t15`, 63 checks): 1 falha real, `check_shiny_s7` (lia o rótulo da barra como 1º filho da linha; mudei a seta
  para dentro do rótulo e ele voltou a passar).
- Suíte inteira (`tools/run_checks.sh`, sem filtro): **240 checks, 0 falhas** (229 s).
- **Estresse** (`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, `--count=1000 --horde=1
  --aim=auto`, RTX 3050 Laptop), depois da fatia, 4 rodadas: avg 11,67 / 18,58 / 12,07 / 16,34 ms; p95 17,7 / 38,4 / 18,8
  / 31,3; **nós 2098, abates 8591, nível 30 em todas**. As rodadas de 16–18 ms coincidiram com outro agente rodando
  checks em paralelo (carga 4,2); as limpas (11,7 e 12,1) ficam na faixa já registrada (altares: 11,4–12,2 ms). Os
  abates e o nível são **idênticos** ao registro anterior com os mesmos argumentos (8591, nível 30, plano de altares):
  com natureza neutra e sem pulos, a trajetória não mudou. Não fiz rodada "antes" separada: não há cópia do código
  anterior, e nada desta fatia roda por quadro (só ao começar a run, ao pular e no `rebuild_stats`).

## Não verificado

- Jogo real com controle físico (só eventos sintéticos de Select/A).
- Run inteira pulando muito (equilíbrio fino das vitaminas): o bot não pula. As contas acima são estimativas.
- Janelas diferentes de 1280×720 na escolha de vitamina (o check mede 1280×720; a tela de nível escala sozinha como já
  fazia).
- Save real importado do web com `created` (testado com dicionário sintético).

## Dúvidas para o dono

1. **Valores**: +10 vida / +5% ataque / +10 defesa / +4% velocidade por dose e teto 10 estão bons? Mais fortes (≈ 75% da
   carta) ou mais fracos (≈ 33%)?
2. **Vitaminas persistentes?** No web elas são só da run. Se quiser um estoque permanente (Mochila, usar na ficha), isso
   vira progressão de conta e se sobrepõe à maestria: precisa de decisão.
3. ~~**Nomes repetidos do web**~~: respondida (dono, 2026-12-09): sim, ver "Ajustes pós-aprovação".
4. **Menta**: portar a Loja Kecleon (Menta 1500 moedas, `data/shop.js:15`) numa fatia própria?
5. **Evolução na run sem IV**: o port troca vida/velocidade pela espécie crua ao evoluir (o web reaplica IV, brilhante e
   natureza). Corrigir numa fatia à parte?

## Ajustes pós-aprovação (2026-12-09)

- **Nomes repetidos (Dúvida 3):** o web (`abil-pt.js`) chama docile e mild de "Mansa" e bashful e timid de "Tímida".
  Decisão do dono: as neutras mudam, as que mexem em atributo ficam. `data/natures.json`: docile → **"Dócil"**,
  bashful → **"Acanhada"**; mild segue "Mansa" (+At. Esp.) e timid segue "Tímida" (+Vel.). Desvio anotado no `_src.pt`
  do JSON. Os 25 nomes agora são únicos.
- Os textos de natureza só vêm do JSON (`Natures.info(id)["name"]`): Pokédex, pausa e a lista da Menta da Loja
  Kecleon passam a mostrar os nomes novos sem mudar código (a loja é de outro agente e não foi tocada).
- `check_nature_table`: confere nomes únicos e os quatro nomes (Dócil, Acanhada, Mansa, Tímida). Nenhum outro check lia
  esses nomes (`check_nature_stats` usa timid/"Tímida", que não mudou).
- `docs/plans/2026-12-09-loja-kecleon.md` (do outro agente) ainda cita os nomes repetidos como dúvida 4: ficou para quem
  cuida da loja atualizar.
- Checks: `tools/run_checks.sh mastery nature vitamin hud camp run_end` (21 checks), 0 falhas.

