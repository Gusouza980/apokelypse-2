# Plano: captura de lendários

- Data: 2026-12-09
- Estado: **concluída (L1 a L5)**, aguardando o dono ver a sequência em jogo; registro na seção 8.
- Pedido original (dono, via sessão principal): "portar a CAPTURA DE LENDÁRIOS do jogo web, mantendo do jeito que é
  hoje: o jogador vence o lendário (na fenda/grieta) e tem uma chance de capturá-lo." Sequência de captura caprichada e
  coerente com o resto (pode pausar como as cenas de chefe/evolução, já que o web pausa), som se o AudioDirector já tiver
  gancho, rolagem com seed, dados em `data/`, persistência no save e aparecer no elenco/Pokédex como os outros capturados.
- Fonte dos números: clone local do web (`/home/gustavo/Work/personal/apokelypse`, commit `a8ed181e`) conferido contra o
  `origin/main` (`44e667a1`, 2026-12-05) por `gh api`: `js/systems/rift.js` só difere na velocidade da cena
  (`Trainer.catchAnimMul`, "Captura veloz", que o main já aplica também à Pokébola do lendário); `traits.js`,
  `actives.js` (sistema e dados) e `run-allies.js` iguais.

## 1. Resultado visível ao jogador

1. Ao vencer o lendário da fenda, a luta para e começa a **cena da Pokébola** (a mesma da captura de companheiros, em
   pixel art): arremesso, o lendário sugado, quiques, até 3 balanços com a pausa do coração, e o resultado. A placa de
   cima mostra o nome do lendário e a chance de captura da tentativa ("Chance 15%" ou "Master Ball").
2. **Capturou**: clique dourado, raios dourados (todo lendário capturado acende), "Você capturou Zapdos!" com o selo
   "Lendário da fenda" e uma linha que diz se ele é novo na coleção ou repetido (IV escolhido no fim da run).
   **Escapou**: a bola racha e o lendário foge: "Você venceu, mas Zapdos escapou…".
3. Com uma **Master Ball** na bolsa, antes da cena aparece a escolha: usar (captura garantida, a bola gasta) ou guardar
   (tirada normal). A Master Ball cai dos lendários da fenda (4%) e dos chefes de marco (1,5%); na cena a bola é roxa.
4. A **Isca Dourada** ativa soma +10% à chance; a melhoria de treinador **Caçador de fendas** (+5% por nível, 4
   níveis) passa a aparecer na Tenda.
5. No **fim da run** (vitória, derrota ou abandono) o lendário capturado aparece entre as capturas, com o selo
   "LENDÁRIO"; espécie nova entra na coleção com o IV sorteado; repetida pede "Manter o novo IV / Manter o meu", como os
   companheiros. Depois disso ele está na Pokédex como possuído e pode ser escolhido como parceiro.
6. Vencer a run no **Difícil** dá a captura do Mewtwo (garantida na primeira vez, se ainda não o tem), como no web; ela
   aparece no resumo do fim da run.

## 2. Fora de escopo

- **Emblemas de espécie** (`G.Traits`, inclusive o "Poder Legendario" +20% de stats que o web sorteia em 30% das
  capturas de lendário): o port não tem traits de espécie (mesma decisão da Q6 dos companheiros). A cena do web
  "¡Poder Legendario!" fica para quando o sistema existir.
- **Lendário brilhante** (1/512 na fenda, com captura garantida no web): o port não tem lendário brilhante (plano
  shinies, Q7). Fica anotado; quando entrar, é `guaranteed` na mesma função.
- **Luta dupla** Latios/Latias, peso ×4 para lendário ainda não vencido (`save.legends`), regiões e Arceus do modo
  clássico, cooperativo/PvP, conquistas por lendário: dependem de sistemas que o port ainda não tem.
- Sons novos (ver seção 6.4): só uso os ids que o `Sfx` já tem.

## 3. Contexto do jogo web (números reais)

### 3.1 Chance e rolagem (`js/systems/rift.js`)

| O quê | Valor | Origem |
| --- | --- | --- |
| Chance base | `LEG_CAPTURE = 0.10` | `rift.js:56` |
| Fórmula | `min(0.30, 0.10 + tr.legCapture) + Actives.legendBonus()` | `rift.js:640-643` (`captureRate`) |
| Caçador de fendas (`legcap`) | +5% por nível, máx. 4 (teto 0,30 antes da isca) | `trainer.js:28,69` |
| Isca Dourada ativa | +0,10 (fora do teto) | `actives.js:17,180` (`LURE_LEGEND`) |
| Captura garantida | Master Ball usada, lendário brilhante, `debugForceCapture` | `rift.js:651` |
| Balanços da falha | 1 (34%), 2 (33%), 3 (33%): `Math.random() < 0.34 ? 1 : Math.random() < 0.5 ? 2 : 3` | `rift.js:73-75` |
| Sucesso | sempre 3 balanços | `rift.js:116` |
| IV da captura | `IVs.roll()`: cada um dos 6 atributos uniforme em 0..máx. | `rift.js:654`, `data/ivs.js:27-30` |
| Espécie | a raiz da linha (`Evo.rootOf`) | `rift.js:648` |

Chance máxima: 0,30 + 0,10 = **40%** (com Caçador de fendas 4 e a isca).

### 3.2 O que a captura faz (`tryCapture`, `rift.js:646-675`)

- Só para lendários (`DEX_BY[dex].leg`); falha devolve `{captured: false}` e a cena mostra a fuga.
- Espécie nova: `save.owned[root] = {at, from: 'rift', iv}` e grava **na hora** (`DB.commit(true)`).
- Repetida: a coleção não muda; a captura entra na fila de IVs do fim da run (`RunAllies.registerCapture` →
  `applyMeta` → `pending`, mesma tela dos companheiros, `run-allies.js:622-642,709`).
- Brilhante: `save.shiny[root] = {at, from}`.
- Emblema: `Traits.rollOnLegendary` (30% Poder Legendario se ainda não tem; senão o sorteio comum de emblemas,
  `traits.js:143-149`). Fora do port (seção 2).

### 3.3 Fluxo na arena (`won`, `captureOne`, `captureStep`, `rift.js:685-761`)

- Vitória: fase `won`, `endT = 5`, `Pickups.pullAll()` (puxa todos os objetos do chão para o jogador),
  `Progress.event('rift')`. Cada lendário da arena rola a sua captura (luta dupla: um depois do outro).
- Com Master Ball na bolsa (só solo): antes da tirada, a escolha `ActivesUI.masterBallPrompt` (`actives-ui.js:153-166`):
  título "¡Has vencido a X!", subtítulo "¿Usas la Master Ball? Captura asegurada." (ou "Ya lo tienes: capturarlo de nuevo
  te da un vínculo." se já tem), cartas "Usar la Master Ball" (Captura al 100%) e "Guardarla" (Tirada normal de captura;
  te quedas con la Master Ball). Cancelar = guardar. Enquanto decide, a arena espera (`mbPrompt`).
- Depois da cena (confirmar ou 6 s na tela de resultado, ou 12 s no total): `arena.endT = 0.35` e volta ao mapa.
- Derrota (todos caídos 1,4 s ou 150 s de arena): sem captura, "La grieta os ha expulsado…".

### 3.4 A cena do web (`tickLegCine` / `drawLegCapture`, `rift.js:86-256`)

- Escurece a tela a 78%; arremesso 0,4 s (bola cresce de 0,4 a 1), balanços de 0,55 s; som `ball` no arremesso e em
  cada balanço, `select` ao fim do arremesso, `legend` no sucesso, `error` na falha. Velocidade × `catchAnimMul`
  ("Captura veloz", +20% por nível; só antes do resultado; `origin/main`).
- Textos: sucesso "¡Has capturado a X!" (ou "… · Emblema" se veio um emblema), falha "¡Has vencido a X! · X ha
  escapado…"; botão "¡Vamos!" / "¡Qué pena!"; confirmar com Espaço/Enter ou toque.

### 3.5 Master Ball (`js/data/actives.js:40,49-69`)

- `{id: 'masterball', rarity: 'legend', kind: 'special'}`: "Al vencer a un legendario de grieta puedes usarla: captura
  segura (100%)." Não se usa pela tecla.
- Cai por `roll(source, haveMaster)`: antes do sorteio por raridade, `!haveMaster && random < master` → Master Ball;
  `master` = 0,04 no lendário, 0,015 na invasão (o port usa a tabela de invasão para o chefe de marco), 0 no elite.

### 3.6 Mewtwo no Difícil (`js/data/tiers.js:238-250`)

- Ao vencer a run no Difícil (`run.id === 2`) numa região: `tryCapture(save, bossDex, {from: 'hard', guaranteed:
  !owned || shiny})`. Sem cena; aparece no resumo do fim. Fora de região é o Arceus (fora do port).

### 3.7 Lendários: o que o web captura e o port tem

- **Capturáveis no port nesta fatia:** Articuno (144), Zapdos (145), Moltres (146) e Mew (151) na fenda
  (`rift_system.gd LEGENDS`); Mewtwo (150) pelo Difícil.
- **O web captura e o port ainda não tem na fenda** (87 lendários com folha no total, `data/pokedex.json`):
  Johto (Raikou, Entei, Suicune, Lugia, Ho-Oh, Celebi), Hoenn (Regirock, Regice, Registeel, Latias, Latios, Kyogre,
  Groudon, Rayquaza, Jirachi, Deoxys), Sinnoh (Uxie, Mesprit, Azelf, Dialga, Palkia, Heatran, Regigigas, Giratina,
  Cresselia, Phione, Manaphy, Darkrai, Shaymin, Arceus), Teselia (13), Kalos (6), Alola (16), Galar (11) e Paldea (6).
  Entram sozinhos quando a fenda ganhar regiões: a captura não tem lista própria, vale para qualquer `leg` vencido.

## 4. Desenho técnico (regras do CLAUDE.md)

- **Peça única** (CLAUDE.md 1.1): uma captura por vitória na fenda, sem laço quente.
- **Dados:** `data/legend_capture.json` (base, teto, Caçador de fendas por nível, pesos dos balanços da falha, captura do
  Difícil, tempos); `data/actives.json` ganha a Master Ball (lista, `port`, `master` por fonte de queda) e
  `effects.lure_legend`. Carregados uma vez em campos tipados.
- **`LegendCapture`** (novo, `scripts/legend_capture.gd`): `chance()`, `roll(rng, chance, guaranteed)` (puros, para os
  checks), `make_meta` e o fluxo na arena (espera a run estar em "playing", escolha da Master Ball, cena, registro).
  RNG: stream novo `Rng.legend`.
- **Reuso:** a cena é `capture_cine.gd` com `kind = "legend"` (sem vínculo; bola Master roxa; placa com a chance); o
  registro é o mesmo dos companheiros (`AllyMeta` com `legend = true` em `AllyTeam.caught` → `settle` no fim da run →
  coleção/IV/Pokédex; `keep_iv` para repetido); o fim de run reusa o cartão de captura com o selo LENDÁRIO.
- **Arena:** `rift_system._win` chama a captura; enquanto ela não termina, o tempo de saída não corre (a árvore fica
  pausada durante a cena, como na dos companheiros; `RunDirector.begin_capture/end_capture`).
- **Persistência:** como os companheiros, a coleção recebe o lendário no `settle` do fim da run (vitória, derrota ou
  abandono). Desvio do web, que grava na hora da captura: mantém um caminho só para tudo o que se captura na run; o
  único jeito de perder a captura é fechar o jogo no meio da run (que também perde moedas e companheiros).

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| L1 | Dados e rolagem | `data/legend_capture.json`, `LegendCapture.chance/roll`, `Rng.legend`, `legcap` no treinador, isca | check: chance base/treinador/isca/teto, distribuição com seed (sucesso e 34/33/33), determinismo |
| L2 | Fluxo e registro | vitória na fenda → cena → `AllyTeam.caught` → `settle`; derrota sem captura; Mewtwo no Difícil | check: vitória→captura→save e Pokédex, derrota→nada, repetido→IV, Difícil→Mewtwo |
| L3 | Master Ball | item, queda, escolha antes da cena, bola roxa | check: queda com seed, escolha usa/guarda, garantida |
| L4 | Visual | cena com `kind = legend`, escolha da Master Ball, cartão no fim de run, sons com os ids do `Sfx` | capturas de janela `docs/captura-lendarios.png`; check de UI em 1280×720 nos 3 tamanhos de HUD |
| L5 | Fechamento | checks das áreas e suíte inteira | registro |

## 6. Critérios de aceite

1. A chance é `min(0,30; 0,10 + 0,05 × Caçador de fendas) + 0,10 com a isca`, rolada com seed (distribuição checada).
2. Falha balança 1/2/3 vezes em 34/33/33; sucesso sempre 3.
3. Vitória na fenda abre a cena; derrota não; a arena só fecha depois da cena; a run volta a "playing".
4. Captura nova vai para `owned` com IV e `from: "rift"`, aparece na Pokédex como possuída e pode ser parceira;
   repetida pede a escolha do IV no fim da run.
5. Master Ball: cai com as chances do web, a escolha aparece só com ela na bolsa, usar garante e gasta, guardar mantém.
6. Vencer no Difícil captura o Mewtwo (garantido se não o tem).
7. Cena, escolha e cartão do fim de run não saem da tela em 1280×720 nos tamanhos de HUD Grande, Normal e Pequena.
8. Suíte inteira passando e `save.json` do jogador intacto.

### 6.4 Pendências de áudio (para a fatia de som)

- A cena usa `Sfx.BALL` (queda), `Sfx.SHAKE` (balanço), `Sfx.CONFIRM` + `Sfx.LEGEND` (captura), `Sfx.ERROR` (fuga).
  Um som próprio de "clique de Pokébola" e um de "bola rachando" seriam melhores que CONFIRM/ERROR; ficam para o agente
  de áudio (não edito `assets/audio` nem `tools/audio`).

## 7. Dúvidas registradas (segui o web)

- **D1 — Persistência na hora vs. no fim:** o web grava a espécie nova no instante da captura; o port grava no fim da
  run (seção 4). Se o dono preferir na hora, é chamar `settle` parcial na captura.
- **D2 — Mewtwo no Difícil:** o web captura o chefe da região só no Difícil. Portei igual; se o dono quiser a captura do
  Mewtwo com cena ao derrotá-lo, é outra decisão.
- **D3 — Texto da Master Ball com espécie repetida:** o web diz "capturarlo de nuevo te da un vínculo" (emblema). Sem
  emblemas no port, o texto diz que a captura repetida pode trazer um IV melhor.

## 8. Registro

- **Análise (2026-12-09):** leitura de `rift.js`, `traits.js`, `trainer.js`, `actives.js` (dados e sistema),
  `actives-ui.js`, `run-allies.js`, `ivs.js`, `tiers.js`, `achievements.js` (clone e `origin/main`) e do port
  (`rift_system.gd`, `ally_capture.gd`, `capture_cine.gd`, `ally_team.gd`, `ally_meta.gd`, `save_game.gd`,
  `run_end_ui.gd`, `run_director.gd`, `active_*`, `upgrades*.gd`, planos de companheiros, shinies e itens).
- **L1 a L4 (2026-12-09):**
  - Dados: `data/legend_capture.json` (base 0,10, teto 0,30, 0,05 por nível do Caçador de fendas, falha 34/33/33, Mewtwo
    no Difícil); `data/actives.json`: Master Ball (`kind: special`, `port`), `master` por fonte (lendário 0,04, chefe
    0,015, elite 0) e `effects.lure_legend` 0,10 (descrição da Isca atualizada como a do web).
  - Lógica: `scripts/legend_capture.gd` (`LegendCapture`: `chance`, `roll`, `make_meta`, `chance_now`, `hard_win` e o
    fluxo); `Rng.legend`; `Upgrades.Perks.legend_capture` e `legcap` no `port` do treinador (ícone `act_master`, cor e
    nome curto na Tenda); `ActiveItems.roll_master` + `drop_actives` (Master Ball antes do sorteio comum, sem repetir
    se já leva uma); `ActiveBag.legend_bonus/has_master/consume_master` e a tecla não gasta a Master Ball;
    `AllyMeta.legend/from`, `AllyTeam.register_capture` e `settle` com `legend`/`from` (o save grava `from: "rift"` ou
    `"hard"` na espécie nova); `rift_system._win` puxa os objetos do chão (web `pullAll`) e abre a captura, e a saída
    da arena espera ela terminar; `run_director._show_end` rola o Mewtwo ao vencer no Difícil.
  - Visual: `capture_cine.gd` com `kind = "legend"` (placa com "CHANCE N%" ou "MASTER BALL", textos do lendário,
    sucesso sempre dourado com raios, bola Master roxa com as bolinhas rosa assada à parte, sons com os ids do `Sfx`
    — queda, balanço, clique + fanfarra, bola rachando — que valem também para os companheiros, como no web);
    `legend_ball_prompt.gd` (escolha da Master Ball em placa de madeira, duas cartas, teclado 1/2/←→/Enter/Esc e
    mouse, trava de 0,35 s); fim de run com selo LENDÁRIO dourado, origem ("capturado na fenda" / "venceu no
    Difícil") e o título "Capturados na run · N" quando há lendário.
  - **Desvios:** (1) persistência no fim da run, não na hora (seção 4, D1); (2) sem desistência automática da tela de
    resultado (o web confirma sozinho em 6 s): a cena é a mesma dos companheiros, que espera o jogador; (3) depois da
    cena a arena fecha em 2,2 s (o tempo de saída do port), não 0,35 s, para os objetos puxados chegarem ao jogador;
    (4) a cena sem Emblema/Poder Legendario (seção 2).
  - Checks novos: `tools/check_legend_capture_l1.gd` (fórmula, 60 mil rolagens com seed: acerto 15% ±0,6, falhas
    34/33/33 ±1, Master Ball garantida sem RNG, determinismo, meta, Master Ball como item: 4% e 1,5% de queda, nunca
    no sorteio comum), `tools/check_legend_capture_l2.gd` (na clareira com a fenda: vitória com Master Ball → escolha →
    cena roxa → lista → arena fecha depois → run volta → `settle` com IV e `from: "rift"` → parceiro possível; fuga
    com chance 0; derrota sem captura; repetido com Esc guardando a bola e `keep_iv`; Difícil com Mewtwo garantido e
    depois sorteado), `tools/check_legend_capture_ui.gd` (1280×720 nos três tamanhos de HUD: escolha, cena de
    sucesso/fuga/repetido com os 5 nomes, cartões do fim de run sem estourar a coluna). Ajustados à nova regra:
    `check_rift` (confirma a cena e fecha a subida de nível que o cristal do lendário dá), `check_rift_death` (confirma
    a cena; antes desta fatia o caso "vitoria" passava no `run_checks.sh` só porque a saída já tinha um `_OK` do caso
    anterior), `check_articuno_intro`, `check_mew_intro`, `check_moltres_intro` (confirmam a cena da captura; o do Mew passou a
    segurar a oferta de cartas como o do Articuno), `check_actives_a1` (12 itens), `check_upgrades_t1`,
    `check_upgrades_ui_t2`, `check_trainer_ui_t2`, `check_cards_ui_c4`, `check_chests_ui_b5`, `check_rarity_ui_r4`
    (26 melhorias de treinador).
  - Capturas: `docs/captura-lendarios.png` (`tools/capture_legend_capture.gd`, janela): escolha da Master Ball,
    arremesso, sucção, balanços, sucesso, Pokébola comum com "CHANCE 10%" na pausa, fuga e o resumo do fim da run
    (Zapdos novo e Moltres repetido com o cartão de IV). Conferidas.
  - **Não verificado:** teclado e mouse reais (simulados por `push_input`/`pick`), outras resoluções além de
    1280×720, a cena de entrada do Mew/Moltres/Articuno seguida da captura (o fluxo é o mesmo, testado com o Zapdos),
    os sons (Sfx desligado no headless; dependem dos arquivos do agente de áudio), desempenho (peça única com a árvore
    pausada, sem sistema de massa: não medido).
- **L5 — Fechamento (2026-12-09):** suíte inteira `tools/run_checks.sh`: 230/230. Os checks usam save isolado.
