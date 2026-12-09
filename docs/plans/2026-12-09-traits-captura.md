# Traits nas capturas (e Poder Lendário)

Continuação de `docs/plans/2026-12-09-traits.md` (respostas do dono às Dúvidas 1, 2, 3 e 5 daquele plano).

## Pedido original

Decisões do dono:

1. Dar traits também na **captura de companheiro** e na **captura de lendário**, como o web faz (chances, raridades e
   sorteio do web). Incluir o **Poder Lendário** (`legpow`, +20%, que estava com `ready: false`): passa a sair onde o web o
   dá e a funcionar na run. Mostrar a trait obtida no aviso/tela de captura, coerente com a UI atual.
2. Trait repetida: só se mantém (sem compensação), como já está.
3. Balanceio: se as traits estiverem fracas diante do custo do gacha, ajustar `data/traits.json` com justificativa
   numérica; se estiverem bem, dizer e deixar.
4. Espelho nos tiros **não** agora: pendência explícita (com "Teleguiado nos projéteis de Fogo").

## Resultado visível ao jogador

- **Captura de companheiro** com sucesso: 30% das vezes a tela da Pokébola mostra, embaixo do selo do vínculo, duas
  linhas na cor da raridade, como no gacha: "TRAIT RARA · NOVA!  EMBLEMA DE ELÉTRICO" e "+16% de dano dos golpes de
  Elétrico." (repetida: "JÁ TINHA", apagada). A trait vai para a **linha do capturado** (raiz), mesmo se ele for solto.
- **Captura de lendário** (fenda e a do Mewtwo no Difícil): 30% de **Poder Lendário** se a linha ainda não o tem; senão
  (ou se já tem) o sorteio comum de 30%. Na cena: "TRAIT LENDÁRIA · NOVA!  PODER LENDÁRIO" / "+20% nos atributos da
  espécie. Só lendários.".
- **Fim da run**: o cartão de cada captura com trait ganha a linha "Trait Rara: Emblema de Elétrico" na cor da raridade
  ("(já tinha)" apagado); a dica do cartão traz o efeito. Cobre também o Mewtwo do Difícil (que não tem cena).
- **Poder Lendário** na run: com um lendário de parceiro e a trait equipada, vida, ataques, defesas e velocidade da
  espécie ×1,20 (ex.: Zapdos vida 86→103, ataque especial ×1,67→×2,00, velocidade 160→193). Aparece como **Lendária**
  (cor, nome, primeiro na coleção) na tela de Traits, Pokédex e pausa.

Captura: `docs/traits-captura.png` (`tools/capture_traits_capture.gd`, 4 quadros 1280×720): Zapdos com Poder Lendário
novo; Pikachu com trait Rara nova; Pikachu com trait repetida; fim da run com as linhas de trait. Conferida.

## Fora de escopo

- Compensação por repetida (decisão 2 do dono: nada, como o web).
- **Espelho nos tiros inimigos** e **Teleguiado nos projéteis de Fogo**: ver Pendências.
- Vagas da maestria (Dúvida 4 do plano de traits, sem resposta).

## Contexto do jogo web

Clone local `a8ed181e`; `traits.js`, `run-allies.js` e `rift.js` (partes de trait) iguais ao `origin/main` conferido no
plano de traits.

- `js/data/traits.js:6-8`: `CHANCE = 0.30`, `LEGPOW_ID = 'legpow:0'`, `LEGPOW_CHANCE = 0.30`. `:37` legpow `min 0`,
  `vals [0.20]`. `:79` o `roll` exclui legpow. `:108` `grant` recusa legpow se a raiz não é lendária.
- `:143-150` `rollOnLegendary`: linha lendária sem legpow → `Math.random() < 0.30` dá legpow; senão `roll()` (30% de
  uma trait comum). Linha não lendária → `roll()`.
- `:152-163` `applyLegpow`: × (1 + 0,20) em `maxHp` (arredondado), `baseAtk`, `basePa`, `baseSa` (2 casas),
  `baseSpd`, `df`, `sd` (inteiros); `:187` depois das outras traits; `game.js:197` antes da maestria.
- `js/systems/run-allies.js:548-553` `metaFromEnemy` (na captura com sucesso): `Traits.roll()` e `Traits.grant(save,
  root, id)` **na hora**, para a raiz do capturado, fique ele no time ou não. A cena do web não mostra a trait do
  companheiro (só `pending` a carrega); mostrar é acréscimo do port (pedido do dono).
- `js/systems/rift.js:663-671` `tryCapture` (fenda e `tiers.js:245-248`, Difícil): `rollOnLegendary` + `grant`;
  `:694-701` a cena mostra "¡Has capturado a X! · {trait}" e comemora o Poder Lendário (`celebrate`).

Chances resultantes (por captura com sucesso):

| Captura | Poder Lendário | Outra trait | Nada |
| --- | --- | --- | --- |
| Companheiro | 0 | 30% | 70% |
| Lendário, linha sem legpow | 30% | 0,7 × 30% = 21% | 49% |
| Lendário, linha com legpow | 0 | 30% | 70% |

A "outra trait" usa o mesmo sorteio do gacha (raridade 58/26/12/4/1, família uniforme, tipo uniforme).

## Decisões e desvios

- **Stream próprio `Rng.trait_catch`**: o gacha (`Rng.traits`, `Rng.gacha`) e as capturas (`Rng.ally`, `Rng.legend`)
  sorteiam exatamente o que sorteavam antes (`check_trait_capture` compara com uma rodada sem traits).
- **Concedida na hora** (como o web), no `SaveGame.data()`; o arquivo é gravado no fim da run (`AllyTeam.settle`, que
  já grava a coleção, inclusive no abandono). Fechar o jogo no meio da run perde a trait como perde a captura.
- `AllyMeta.emblem`/`emblem_new` (o nome `traits` já é dos vínculos da run; `trait` é palavra reservada).
- **Poder Lendário aparece como Lendária** (`show_rarity: 4` nos dados); o id segue `legpow:0` como o web (no web o chip
  sai com a cor da Comum). Só a exibição e a ordem mudam.
- **Poder Lendário na run** (`Traits.scale_base`): × 1,20 nos atributos da espécie (`Stats.play_stats`) antes da
  maestria, com os arredondamentos do web; vale também na evolução em run (`_set_species_stats`). Desvio pequeno: no
  web o +vida do Emblema Vital também é multiplicado (aplicado antes); aqui não (o Emblema Vital e o Poder Lendário
  ocupam a mesma vaga única, então só se somam com 2+ vagas).
- A cena de companheiro com trait de espécie **não** acende os raios dourados (eles seguem só para vínculo/trait de
  vínculo lendário). A do lendário já acende sempre.

## Balanceamento (decisão 3)

Conta direta (o bot e o teto de ataque não medem traits).

**Custo.** O ticket paga a tirada (espécie, IV, devolução de moedas); a trait vem **de brinde** em 30% delas: o custo
marginal da trait é zero. O que pesa é a **diluição**: a trait cai na linha do sorteado. Banners de 31 a 63 iniciais
(gen 1: 63), então uma linha específica ganha trait em 0,30 / 63 ≈ **0,48% das tiradas** (≈ 210 tiradas por trait). Com
~1 ticket por run (> 60 s) mais 1/750 abates, isso dá dezenas de runs por trait numa linha escolhida. Pela captura a
linha é escolhida pelo jogador: **30% por captura** daquela espécie.

**Valor.** Régua do plano de traits (cartas de nível: Potência ×1,10, Vigor +20, Corrida +7%):

| Raridade | Chance | Punho (dano) | Em Potências | Vital | Corredor |
| --- | --- | --- | --- | --- | --- |
| Comum | 57,4% | +4% | 0,4 | +6 | 0,4 Corrida |
| Incomum | 25,7% | +6% | 0,6 | +10 | 0,7 |
| Rara | 11,9% | +9% | 0,9 | +16 | 1,0 |
| Épica | 4,0% | +13% | 1,3 | +24 | 1,4 |
| Lendária | 1,0% | +20% | 1,9 | +36 | 2,1 |
| Poder Lendário | 30% na captura de lendário | ×1,20 em tudo da espécie | ~1,9 + vida/defesa/velocidade | | |

Melhor trait esperada numa linha com k traits (só a vaga única conta): P(pelo menos Rara) = 1 − 0,831^k → 17% (k=1),
43% (k=3), 61% (k=5). Uma linha bem capturada (≈ 10 capturas da espécie → ~3 traits) costuma ter uma Incomum ou Rara
(+6% a +9% de dano, ~0,6–0,9 carta de nível, permanente).

**Decisão: valores mantidos (iguais ao web).** Motivos: (1) o custo marginal no gacha é zero; (2) as Lendárias já valem
2–3 cartas, e o teto empilhado registrado (×4,26 com Emblema de {tipo} Lendário no tipo; ×3,87 com o Punho) não muda —
o Poder Lendário (×1,20 nos ataques) fica abaixo do Emblema de tipo e ocupa a mesma vaga; (3) a fraqueza real é a
**diluição** (linha 1/63 no gacha; Emblema de {tipo}/contra {tipo} com tipo uniforme entre 18, então ~17/18 deles não
servem ao parceiro da linha), que subir números não resolve: só premiaria mais as linhas que já tiveram sorte. A captura
de companheiro agora dá ao jogador um caminho dirigido. Se o dono quiser mexer, a sugestão é na diluição (ver Dúvidas),
não nos valores.

## Pendências explícitas (decisão 4: não fazer agora)

- **Emblema do Espelho nos tiros inimigos** (web `combat.js:2347` chama `bounce` também no tiro): o port só reflete o
  dano de **toque** (horda e `WildEnemy`), porque os tiros inimigos (`EnemyShots`) não guardam quem atirou. Fazer exige
  um array paralelo de dono por tiro (ref do atirador) e reflexo no acerto.
- **Emblema Teleguiado nos projéteis de Fogo**: os projéteis próprios do Fogo (Brasa/Lança-chamas do Charmander, sistema
  `fire_*`) não passam pelo `ShotSystem` (onde o `_homing_of` age) e por isso não curvam. Fazer exige ler
  `Traits.homing` no laço dos projéteis `fire_*`.
  **Resolvido** em `2026-12-09-fogo-no-sistema-comum.md`: a Brasa passou para o `ShotSystem` e curva com a trait
  (`tools/check_fire_homing.gd`).

## Passos

1. `data/traits.json`: `legpow` `ready: true`, `gacha: false`, `leg_only`, `show_rarity: 4`; bloco `capture`
   (`legpow_id`, `legpow_chance`) com `_src`.
2. `scripts/traits.gd`: `roll_on_legend`, `roll_capture` (sorteia e concede), `grant` recusa `leg_only` fora de linha
   lendária, `rarity_of` com `show_rarity`, `legpow` na run e `scale_base`.
3. `scripts/rng.gd`: stream `trait_catch`.
4. `scripts/ally_meta.gd` (`emblem`, `emblem_new`, `roll_emblem`), `ally_capture.roll_outcome` (companheiro),
   `legend_capture.make_meta` (fenda e Difícil), `ally_team.settle` (leva a trait para o fim da run).
5. `scripts/charmander.gd` `_set_species_stats`: `Traits.scale_base` antes da maestria (uma linha).
6. UI: `capture_cine.gd` (duas linhas da trait no painel do resultado), `run_end_ui.gd` (linha "Trait ...: ..." no cartão
   da captura e efeito na dica).
7. `tools/check_trait_capture.gd`, `tools/capture_traits_capture.gd`, checks das áreas e suíte.

## Critérios de aceite

- [x] Lendário: 30% legpow e ~21% outra sem legpow; com legpow, nunca mais legpow e ~30% outra; linha comum nunca legpow;
  legpow fora do pool do gacha (`check_trait_capture`, 20 000 sorteios: 30,31% e 20,62%).
- [x] Poder Lendário só em linha lendária, aparece como Lendária, vai para a vaga vazia.
- [x] Companheiro: ~30% das capturas (632 capturas, 186 com trait, 29,4%), na raiz, repetida sem efeito; `Rng.ally`
  igual ao de sem traits; mesma seed = mesmas traits.
- [x] Lendário (`make_meta`): IVs de `Rng.legend` iguais; legpow sai uma vez e fica; `settle` leva a trait.
- [x] Run: Poder Lendário ×1,20 em vida, ataques, defesas e velocidade; sobrevive ao `rebuild_stats`; zera sem a trait.
- [x] Cena e fim da run mostram a trait, dentro de 1280×720; a trait de texto mais longo cabe na placa.
- [x] Capturas conferidas (`docs/traits-captura.png`).
- [x] Checks das áreas e suíte inteira (ver Registro).

## Registro

- `tools/check_trait_capture.gd`: OK (números acima; Zapdos vida 86→103, ataque especial 1,67→2,00, velocidade
  160→193).
- `tools/run_checks.sh trait legend capture gacha allies end`: 27 checks, 0 falhas.
- Suíte inteira (`tools/run_checks.sh`, sem filtro): **257 checks, 0 falhas** (183 s).
- Estresse: não rodado. Nada desta fatia roda por quadro nem em sistema de massa (sorteio só na captura; `scale_base`
  só no começo da run e na evolução).

## Não verificado

- Uma run de verdade até capturar um lendário com o Poder Lendário e jogar com ele (a cena e os números foram conferidos
  por partes; a captura em jogo já tem os checks do plano captura-de-lendarios).
- A linha da trait no cartão do fim da run é cortada (`clip_text`) se o nome + "(já tinha)" passar da largura do cartão
  (a dica do cartão mostra tudo). O cartão do companheiro diz "sem traits" (vínculos) e logo abaixo "Trait Rara: ..."
  (espécie): os dois sistemas usam a palavra "trait" desde antes desta fatia.

## Dúvidas para o dono

1. **Diluição do Emblema de {tipo}/contra {tipo}**: hoje (como o web) o tipo é uniforme entre os 18. Quer que, na
   captura (ou também no gacha), o tipo saia preferindo os tipos da linha que recebe? Seria desvio do web.
2. A cena da captura de companheiro com trait de espécie Lendária deveria acender os raios dourados (hoje só o vínculo
   lendário acende)?
