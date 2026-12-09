# Loja Kecleon, MTs e Mochila

## Pedido original

"Portar a LOJA KECLEON do web, incluindo as TMs (MTs) que adicionam golpes à POOL do Pokémon, fazendo com que o golpe
apareça como OPÇÃO na run (nas cartas de golpe/subida de nível)."

## Resultado visível ao jogador

- **Acampamento, aba Mercado** (antes "Em breve"): opções **Loja Kecleon** ("8 MTs hoje · N para o parceiro") e
  **Mochila** ("N MTs · N Mentas"). A **barraca do Kecleon** no cenário também abre a loja (clique).
- **Loja Kecleon** (tela cheia, 1056 px como a Tenda e a Maestria): à esquerda, a barraca do acampamento ampliada num dia
  de sol, com os **dois irmãos Kecleon** (o verde e o roxo) que piscam no **Mudar de Cor** (somem em faixas e voltam) e
  pulam com a pose de ataque a cada compra; o balão do roxo fala ("Bem-vindo à Loja Kecleon!", "Muito obrigado!", ou por
  que não deu); embaixo, **"MTs novas em X h YY min"**, quantas das MTs de hoje o parceiro aprende e como a MT funciona.
  À direita, aba **LOJA**: **Menta** (1.500) e as **8 MTs do dia**, cada uma com o emblema do golpe (tipo + forma), tipo e
  forma, "Charmander pode aprender" / "já sabe" / "N dos seus aprendem", o motivo em vermelho quando não pode comprar,
  "×n NA MOCHILA" e a placa de preço (vermelha sem moedas). O saldo fica no alto. **Q/E** (LB/RB) troca de aba.
- Aba **MOCHILA**: à esquerda o que tem (Menta ×n, MT X ×n); escolher uma **MT** lista os Pokémon seus (um por linha
  evolutiva) que podem aprender; escolher um **ensina** (gasta a MT). A **Menta** lista os Pokémon com a natureza de
  agora; escolher um abre as **25 naturezas** (a atual apagada, "+10% DEFESA -10% ATAQUE"); escolher troca a natureza da
  linha. Esc volta um passo.
- **Na run**: o golpe ensinado por MT entra no **pool** do Pokémon (qualquer tipo): sai nas **cartas de golpe novo**
  da subida de nível, pode ser o **Golpe inicial** escolhido na Tenda e pode sair no sorteio do **Repertório**.
- **Pokédex, aba Golpes**: seção **"Aprendidos por MT"** (com a etiqueta dourada **MT**) e, embaixo, apagada, **"Por MT
  (Loja Kecleon)"** com as MTs que ele ainda aprende.

Capturas: `docs/loja-kecleon.png` (`tools/capture_loja_kecleon.gd`, 5 quadros 1280×720): Mercado; Loja depois de
comprar a Garra de Dragão; Mochila com a MT e quem aprende; a Menta com as naturezas; a Pokédex com o golpe de MT.

## Fora de escopo

- **Cápsula de Habilidade** (1.500) e **Cápsula de Habilidade Oculta** (5.000): o port não tem habilidades com vagas nem
  oculta (`data/abilities.json` só tem uma por dex, para o efeito de aperto). Ficam em `shop.json`, `not_ported`; as que
  vierem de um save do web ficam guardadas em `save.bag`.
- **Efeitos de Pokémon perfeito** (Holo e Rastro cromático, 30.000 cada, `js/data/iv-fx.js:12-25`, vendidos na Kecleon
  pela chave `fx:`): o port não tem o efeito de IV 100% nem a Personalização.
- **Loja da Mimikyu** (Halloween) e **Delibird** (Natal, `origin/main`), **Megapedras** e **Permanentes** da Mochila do
  web (`shop-ui.js:639-707`): eventos e sistemas que o port não tem; as megapedras já moram na Pokédex (aba Mega).
- **Fundir saves de aparelhos** (`db.js:321`, união de `ptm`): o port não sincroniza saves.
- A **entrada animada** da loja do web (persiana, confete, letreiro; `shop-ui.js:121-169`): ver Decisões.

## Contexto do jogo web

Clone local `a8ed181e` (2026-11-27) conferido com `origin/main` `44e667a1` (2026-12-05) por `git diff`/`gh api`:
`shop.js`, `tms.js`, `mons.js`, `levelup.js`, `moves.js`, `starters.js` e `dex-extras.js` são **iguais**; `shop-ui.js` só
mudou a aba de Natal da Mochila (Delibird), fora do escopo.

| O quê | Onde (web) | Número / regra |
| --- | --- | --- |
| Objetos | `js/data/shop.js:14-22` | Menta **1.500**; Cápsula 1.500; Cápsula Oculta 5.000 |
| MTs por dia | `shop.js:23` | **8** |
| Dia | `shop.js:46-51` | data em `America/Sao_Paulo` (AAAAMMDD); igual para todos |
| Semente | `shop.js:52-56` | FNV-1a 32 bits de `"kecleon:" + dia`, depois o gerador (`h += 0x6D2B79F5`, mistura `imul`) |
| Sorteio | `shop.js:58-68` | MTs que existem (`BY_ID`), em ordem alfabética, Fisher–Yates, as 8 primeiras; se nenhuma serve ao parceiro, a 8ª vira uma das que ele aprende (semente `"kecleon:" + dia + ":" + dex`) |
| Preço MT | `js/data/tms.js:72-132`, `shop.js:69` | `300 + 6 × potência` (arredondado), de estado **400**; sem preço, 400 |
| Comprar | `shop.js:74-88` | precisa estar à venda hoje e ter moedas; soma na Mochila até **999**; grava |
| Quem aprende | `tms.js:7-66` (`TM_MOVES`, PokeAPI), `:67-71` (`TM_OF`) | 58 golpes; `agility` não existe no web → **57** à venda |
| Ensinar | `js/systems/mons.js:129-162` | `learnable(dex)` = `TM_OF(dex)` − os do pool dos tipos (`natural`) − os já aprendidos; `teach` gasta 1 MT e grava `save.ptm[raiz]` (linha toda, para sempre) |
| MT na run | `js/data/moves.js:541-550` | `poolFor(mon)` soma `Mons.taught(mon.dex)` |
| Cartas | `js/systems/levelup.js:145-170` | cartas de golpe novo saem de `poolFor` (com as MTs) |
| Golpe inicial | `js/data/starters.js:52-57` | `startChoices` usa `poolFor` (com as MTs) |
| Repertório | `js/game.js:187-196` | o 2º golpe sorteia em `poolFor` (com as MTs) |
| Onde usa | `js/ui/dex-extras.js:16-98` | na ficha da coleção: botões Menta / Cápsula / Ensinar MT; a Menta pede `confirm` |
| Menta | `mons.js:60-70` | `save.pnat[raiz] = [natureza, data]` |
| Save | `js/core/db.js:123-127, 373-391` | `bag`, `tms`, `ptm`, `pnat`, `pabil`; saneados |
| Cena | `js/ui/shop-ui.js:29-447` | barraca em pixel art, dois Kecleon (o roxo com `hueSwap` [70, 175, 288]), camuflagem, pulos, confete, letreiro |
| Moeda | `shop.js:82` | as mesmas moedas da run (`save.coins`) |

### Economia (port = web: `js/game.js applyPayout`, `data/balance.json payout`)

| Fonte / gasto | Moedas |
| --- | --- |
| Run do bot (fácil, morre a 700–1000 s, ~860–1300 abates) | ≈ 200 (tempo) + 215–325 (abates) + 0–160 (chefes) ≈ **450–650** |
| Run inteira de jogador (900 s + Mewtwo, 3000–8000 abates, 3–4 chefes) | ≈ 180 + 750–2000 + 240–320 ≈ **1.200–2.500** |
| Tenda: Potência (10 níveis, base 100 × 1,43ⁿ) | ≈ **8.000** por linha |
| Tenda: Espaços de ataque (3 níveis) | 1.200 + 2.520 + 5.292 = **9.012** |
| Tenda: Golpe inicial / Repertório | 400 / 1.800 |
| MT | **400–1.200** (média ≈ 700) |
| Menta | **1.500** |

Uma MT custa de um terço a uma run inteira de jogador médio, menos que um nível alto de qualquer melhoria da Tenda, e
**não dá poder direto**: só põe uma carta a mais no sorteio (e a carta sai com o mesmo peso das outras). O preço do web
**fica como está**: os pagamentos do port são os mesmos do web, então a proporção MT/run é a mesma do jogo de origem.
A Menta (1.500) também fica: ±10% em dois atributos para sempre vale mais que uma MT.

### Tabela das 57 MTs (preço → golpes)

| Preço | Qtde | MTs |
| --- | --- | --- |
| 400 | 11 | Dança das Espadas (Normal), Dança do Dragão (Dragão), Espinhos (Terra), Espinhos Tóxicos (Veneno), Fogo Fátuo (Fogo), Granizo (Gelo), Onda de Trovão (Elétrico), Sombra Noturna (Sombrio), Substituição (Normal), Trama Maldosa (Sombrio), Tóxico (Veneno) |
| 510 | 3 | Giro de Fogo (Fogo), Redemoinho (Água), Tumba de Areia (Terra) |
| 540 | 3 | Onda de Vácuo (Lutador), Spray Ácido (Veneno), Voz Desarmante (Fada) |
| 600 | 3 | Ataque de Chamas (Fogo), Beijo Drenante (Fada), Garra de Metal (Aço) |
| 630 | 1 | Tiro de Lama (Terra) |
| 660 | 6 | Bola Elétrica (Elétrico), Girobola (Aço), Picada (Inseto), Tremor (Terra), Tumba de Rochas (Pedra), Ás dos Ares (Voador) |
| 690 | 2 | Feitiço (Fantasma), Psicorraio (Psíquico) |
| 720 | 2 | Corte Psíquico (Psíquico), Ida e Volta (Inseto) |
| 750 | 3 | Corte Aéreo (Voador), Deslize de Pedras (Pedra), Gigadreno (Planta) |
| 780 | 8 | Bola Sombria (Fantasma), Bomba de Sementes (Planta), Brilho Deslumbrante (Fada), Canhão de Clarão (Aço), Esfera de Aura (Lutador), Garra de Dragão (Dragão), Gema do Poder (Pedra), Pulso Sombrio (Sombrio) |
| 810 | 1 | Pancada (Normal) |
| 840 | 8 | Bola de Energia (Planta), Brincadeira Brutal (Fada), Hipervoz (Normal), Lança-chamas (Fogo), Psíquico (Psíquico), Raio de Gelo (Gelo), Relâmpago (Elétrico), Zumbido (Inseto) |
| 870 | 1 | Onda de Calor (Fogo) |
| 960 | 1 | Hidrobomba (Água) |
| 1020 | 2 | Raio Solar (Planta), Ultrage (Dragão) |
| 1080 | 1 | Tempestade de Folhas (Planta) |
| 1200 | 1 | Hiper-raio (Normal) |

**Inviáveis agora**: nenhuma das que o web vende. As 58 de `tms.js` menos `agility` (que não existe nem no web) estão
todas em `data/moves.json` e funcionam com qualquer Pokémon (o Tutor dos companheiros já usa o mesmo caminho para golpes
de outro tipo). Os 969 dex do `pokedex.json` são os mesmos do web; `tms.json` guarda as listas inteiras (formato do web).

## Decisões e desvios

- **Mistura de tipos** (memória "mistura de tipos via parceiro"): a regra "cartas só do tipo do Pokémon" continua para o
  sorteio; a MT é a **exceção pedida pelo dono** e segue a regra do web: só golpes que o Pokémon aprende por MT nos jogos
  (`TM_OF`), escolhidos e pagos pelo jogador, um a um.
- **Rotação**: a mesma do web, bit a bit (data de Brasília, fixa em UTC−3; Brasília não tem horário de verão desde 2019).
  Conferido contra o `shop.js` original rodado no node para 4 datas. Não entra nada do save na semente (o web não usa:
  todos veem a mesma loja), só o parceiro na troca da 8ª. `KecleonShop.day_override` fixa o dia nos testes e capturas.
- **Onde se usa**: o web ensina e troca a natureza na **ficha da coleção**; aqui fica na **Mochila** da loja (pedido), com
  a lista de quem pode aprender. A Pokédex só **mostra** (aba Golpes), sem botões: evita mexer na lógica de foco dela.
  (**Substituído**: o dono pediu os botões na Pokédex também, ver Ajustes pós-aprovação.)
- **Compra repetida bloqueada** (desvio; **substituído** pelo limite diário, ver Ajustes pós-aprovação): o web deixa
  comprar até 999 cópias, mesmo inúteis. Aqui a MT fica bloqueada
  quando **nenhum Pokémon seu ainda a aprende** ("Nenhum Pokémon seu aprende.") ou quando **as cópias na Mochila já
  cobrem todas as linhas suas que a aprendem** ("Já tem cópias para quem aprende."). A Menta não tem limite além de 999.
  Ver Dúvidas.
- **Um Pokémon por linha** nas listas da Mochila (o golpe e a natureza valem para a linha toda, como no web): a MT lista
  a forma que pode aprender (Charizard aprende Corte Aéreo, Charmander não); a Menta lista a forma mais evoluída que o
  jogador tem (ou o parceiro).
- **Sem `confirm`** na Menta (o web pede): na Mochila são dois passos (Pokémon, depois natureza) e Esc volta.
- **Cena**: a barraca é a do acampamento (`assets/camp/stall_kecleon.png`) ampliada 4×, sobre céu e colinas desenhados;
  os Kecleon são as folhas SpriteCollab (352) com o shader `kecleon_hue.gdshader` (roxo do irmão e o Mudar de Cor). Não
  copiei a entrada animada do web (persiana, confete, letreiro): a tela abre direto, com a saudação; a camuflagem e os
  pulos na compra ficaram (memória "direção visual": não copiar o desenho do web). (Depois: abertura própria, ver
  Ajustes pós-aprovação.)
- **Dados uma vez**: `KecleonShop.ensure` lê `shop.json` e `tms.json` e monta o índice dex → MTs; o pool natural por dex
  fica em cache. Na run, `charmander._apply_species` resolve `tm_moves` **uma vez**; `LevelOffer.learnable` só o soma.
  Nada roda por quadro (sem estresse: nenhum sistema de massa mudou).
- `kecleon_shop.gd` carrega `level_offer.gd` na hora (não `preload`): ele usa o autoload `Rng` pelo nome e não
  compilaria nos scripts `-s` (o mesmo problema anotado em `natures.gd`).
- Save: `new_save` ganhou `bag`, `tms`, `ptm`, `pnat` (vazios); a migração cria os que faltam. Chaves do web (`cap`,
  `caph` na Mochila, `pabil`) ficam como vieram.

## Passos

1. Dados `data/shop.json` e `data/tms.json` (do `tms.js`, formato do web).
2. `scripts/kecleon_shop.gd` (`class_name KecleonShop`): dia, semente e rotação do web, preços, `learnable`/`teach`,
   compra com bloqueios, Mochila, Menta, `run_tms`.
3. Run: `charmander.tm_moves`; `LevelOffer.learnable`; Repertório; `StartPick.choices` (e a Tenda passa o dex).
4. `scripts/kecleon_shop_ui.gd` + `shaders/kecleon_hue.gdshader`; ícones `mint` e `tm` em `ui_icons.gd`.
5. Acampamento: Mercado em `camp_menu.gd`, barraca clicável em `camp_scene.gd`, `title_screen.gd` hospeda a tela.
6. Pokédex, aba Golpes (`pokedex_ui.gd`).
7. `save_game.gd`: chaves novas e migração.
8. Checks, capturas, suíte.

## Critérios de aceite

- [x] Rotação diária determinística e igual à do web; dia de Brasília; troca da 8ª pelo parceiro. (`check_shop_daily`)
- [x] Compra desconta o saldo; sem moedas e fora do dia não compra; repetida bloqueada; ensinar grava na linha e gasta;
  Menta troca a natureza; save vai e volta do disco; migração. (`check_shop_buy`)
- [x] MT entra no pool, sai nas cartas com seed fixa (e igual na mesma seed), vira Golpe inicial e entra no Repertório;
  outra linha não herda. (`check_shop_run_pool`, `--fixed-fps 60`)
- [x] Tela em 1280×720 sem estouro (linhas, rótulos, naturezas); compra e saldo pela interface; Q/E; Mochila ensina;
  Menta com Esc; Mercado e barraca abrem; Pokédex marca a MT. (`check_shop_ui`)
- [x] Checks da Pokédex e do acampamento atualizados e passando.
- [x] Capturas conferidas.
- [x] Suíte inteira.

## Registro

- Rotação conferida com o web: `node` com o `tms.js` original e a função de `shop.js` (só `agility` fora, como `BY_ID`)
  deu, para 09/12/2026, `nasty-plot, seed-bomb, psycho-cut, spikes, dragon-claw, ice-beam, substitute, mud-shot`; o port
  dá a mesma lista nesse e em mais 3 dias (10/12/2026, 01/01/2026, 31/12/2027), e o primeiro número do gerador com a
  semente `kecleon:20261209:4` é 0,30182376806624 nos dois.
- Checks novos: `tools/check_shop_daily.gd`, `tools/check_shop_buy.gd`, `tools/check_shop_run_pool.gd` (no `FIXED` do
  `run_checks.sh`), `tools/check_shop_ui.gd`: todos OK. Na run de teste a carta "new:dragon-claw" saiu na 5ª oferta
  (seed 1).
- Checks alterados: `check_camp_t6` (o Mercado não tem mais "Em breve": agora confere Loja e Mochila e nenhuma placa),
  `check_pokedex_tabs` (a aba Golpes ganhou os emblemas das MTs que aprende).
- Áreas (`run_checks.sh shop camp title pokedex dex nature save persist level slots upgrades start buffs allies t6 t7`):
  68 checks, 0 falhas.
- Suíte inteira (`tools/run_checks.sh`, sem filtro): **244 checks, 0 falhas** (171 s).
- Estresse: não rodado (nenhum sistema de massa nem VFX pesado; a MT só soma uma lista resolvida no começo da run).
- Bot: não rodado (o bot não compra nem usa MT; nada no equilíbrio dele mudou).

## Dúvidas para o dono

1. **Compra repetida**: está bloqueada quando as cópias já cobrem todos os seus Pokémon que aprendem a MT (e quando
   nenhum aprende). O web deixa comprar à vontade. Prefere liberar (como o web) ou limitar a 1 cópia por dia?
2. **Onde usar**: ensinar MT e usar Menta ficaram na **Mochila** da loja. Quer também os botões na Pokédex (como a ficha
   da coleção do web)?
3. **Cápsulas e efeitos de IV 100%**: ficam fora até existirem habilidades trocáveis e o efeito do Pokémon perfeito.
4. **Nomes de natureza repetidos** (já vinham do port de naturezas, `data/natures.json`): Docile e Mild são "Mansa";
   Bashful e Timid são "Tímida". Na lista da Menta aparecem dois "Mansa" e dois "Tímida" (o efeito ao lado diferencia).
   Trocar um de cada (ex.: Bashful "Acanhada", Docile "Dócil")?
5. A entrada animada do web (persiana, confete, letreiro) não foi feita; quer uma abertura própria?
   (Respostas do dono em "Ajustes pós-aprovação": 1 → limite de 1 por MT por dia; 2 → botões também na Pokédex;
   4 → outro agente renomeia Docile "Dócil" e Bashful "Acanhada" em `natures.json`; 5 → abertura própria.)

## Ajustes pós-aprovação (2026-12-09)

### Pedido do dono

1. Limite de **1 compra por MT por dia** (dia de Brasília). A MT comprada fica na Mochila e pode ser usada em **outro**
   Pokémon que a aprenda (sai o bloqueio "cópias na Mochila cobrem as linhas"); vale o limite diário e, se ainda fizer
   sentido, o de não comprar MT que nenhum Pokémon seu aprende, com o motivo na UI e o rótulo/contador "comprado hoje".
   Persistência no save do que foi comprado hoje (chave por data), reset na troca de dia, testável com data injetável.
2. Botões na **Pokédex** para ensinar MT e usar Menta na ficha (abas Golpes/Dados), com as mesmas regras e custos da
   Mochila, só para Pokémon que o jogador tem, navegação por teclado/controle, sem quebrar filtros nem o resto.
3. (Maestria na Pokédex: planos `2026-12-09-maestria` seção 8 e `2026-12-09-filtros-da-pokedex` seção 9.)
4. **Abertura animada própria** da loja (~1 s, pulável com qualquer tecla), com identidade, sem copiar a
   persiana/confete/letreiro do web, com som reaproveitando `Sfx`.

### Resultado visível

- **Loja:** a MT comprada hoje troca a placa de preço pelo selo dourado **COMPRADA**, a linha diz "Comprada hoje: volta
  amanhã" e apaga; tentar de novo faz o Kecleon dizer "Já comprou esta MT hoje.". Na coluna da barraca, **"COMPRADAS
  HOJE: n DE 8"** (dourado com alguma) e o texto de como funciona ("Cada MT sai 1 vez por dia; a cópia fica na Mochila
  para qualquer Pokémon seu que a aprenda... Use na Mochila ou na Pokédex."). A Menta não tem limite diário.
- **Pokédex, aba Golpes** (Pokémon seu): no topo, **[X] Ensinar MT** e "n MTs da Mochila que ele aprende". [X] (ou o X
  do controle, ou o clique) abre, sobre a tela da lista, o seletor **ENSINAR MT A CHARMANDER** com as MTs da Mochila
  que ele aprende (emblema, nome, ×n; embaixo, tipo e forma da que tem o foco). Escolher ensina, fecha o seletor e mostra
  "Charmander aprendeu Garra de Dragão! Já sai nas cartas de nível." até trocar de Pokémon. Sem MT que sirva, o botão
  apaga e diz por quê.
- **Pokédex, aba Dados:** na linha da natureza, **[X] Menta ×n** ("Sem Menta" apagado). Abre o **quadro 5 × 5 das
  naturezas** como o dos jogos: linha = o atributo que sobe, coluna = o que desce, a diagonal com as 5 neutras (apagadas);
  a atual em âmbar e desligada; embaixo, o efeito da que tem o foco. Escolher troca a natureza da linha e gasta a Menta.
  Esc fecha só o seletor (como o de tipo).
- **Abertura** (só ao abrir a LOJA; a Mochila abre direto): a tela cai na noite do acampamento; no meio, o Kecleon
  verde aparece camuflado (só o contorno tremulando, o shader `kecleon_hue` com `camo` = 1) e se revela enquanto um
  lampião acende atrás dele (luz quente radial, somada, que tremula) com faíscas subindo; aos 0,55 s ele salta e saúda
  (pose de ataque) com um anel de luz; de 0,68 s a 1 s a noite vai embora e ele encolhe e desce até o lugar dele na
  barraca (o verde da barraca fica escondido até ele chegar). Som: `Sfx.SHINY` ao começar a revelar, `Sfx.SELECT` na
  saudação. Qualquer tecla, botão do controle ou clique pula (e não faz mais nada: Esc, Enter e Q/E não agem).

Capturas: `docs/loja-kecleon-2.png` (`tools/capture_loja_kecleon_2.gd`, grade 2 × 4 de quadros 1280×720): a abertura em
0,1 s, 0,35 s, 0,6 s e 0,85 s; a loja com a Garra de Dragão comprada e a 2ª tentativa recusada; a Pokédex com o
seletor de MT; o quadro de naturezas; a aba Golpes depois de ensinar.

### Decisões

- **Save:** `save.tmbuy = {"AAAAMMDD": [golpes comprados nesse dia]}` (chave por data). Só o dia da última compra fica
  gravado: a compra seguinte em outro dia troca o dicionário inteiro; ler com outra data dá zero (o reset na troca de
  dia não precisa de relógio rodando). `new_save` e `migrate` criam a chave. A data é a mesma `KecleonShop.today()` da
  rotação (`day_override` nos checks e capturas; `block_reason`/`buy`/`bought_today` também aceitam o dia como
  argumento).
- **Limite em dados:** `data/shop.json` `tm_daily_limit: 1` (com `_src` explicando o desvio do web, que não limita).
- **"Nenhum Pokémon seu aprende." fica:** uma MT que nenhum Pokémon seu ainda pode aprender seria uma cópia sem uso;
  com a mudança, a cópia que sobra serve para qualquer outro seu que a aprenda depois (ganhe ou evolua), então o
  bloqueio só cai quando há pelo menos um. A ordem dos motivos: fora do dia → já comprada hoje → Mochila cheia →
  ninguém aprende → moedas.
- **Pokédex usa a mesma lógica da Mochila:** `KecleonShop.can_learn`/`teach`/`use_mint` (mesma forma da espécie: a
  ficha do Charizard só ensina se você tem o Charizard). O botão só aparece em Pokémon seu; para o só visto, nada.
  Os seletores moram sobre a tela da lista (como o seletor de tipo): a tela de dados tem só ~226 px. O conteúdo é
  refeito ao abrir (≤ 25 botões, num evento de menu); a lista virtual não ganha nem perde nós.
- **Tecla da ação:** **[X]** na aba Golpes e na Dados, como o [X] Equipar da aba Mega (o X do controle também). Mudar
  de aba, de Pokémon, de geração ou de filtro fecha o seletor.
- **Abertura:** desenhada para o port (memória "direção visual"): luz radial por `GradientTexture2D` com mistura
  aditiva, faíscas e anel num único `draw`, o mesmo `PmdSprite` e shader da barraca; tudo montado uma vez e escondido
  fora da abertura (custo zero depois). `seek_intro(t)` põe um instante e `_end_intro()` encerra (capturas e
  checks). Não é sistema de massa nem VFX pesado: sem estresse.

### Arquivos

- `data/shop.json` (`tm_daily_limit`); `scripts/kecleon_shop.gd` (`bought_today`, `bought_today_total`,
  `_mark_bought`, `block_reason`/`buy` com o limite); `scripts/save_game.gd` (`tmbuy`).
- `scripts/kecleon_shop_ui.gd`: selo COMPRADA, contador, texto; abertura (`_build_intro`, `_start_intro`,
  `_intro_step`, `_end_intro`, `seek_intro`, `_input`).
- `scripts/pokedex_ui.gd`: botões e seletores de MT/Menta (`_tm_row`, `_mint_button`, `open_use_pop`,
  `_fill_use_pop`, `_use_tm`, `_use_mint`), [X]/X do controle/Esc; e a maestria (lista, filtro, aba).
- Checks: `check_shop_buy` e `check_shop_ui` ajustados; `check_pokedex_use` (novo); `check_pokedex_tabs`,
  `check_pokedex_filters` ajustados; `check_pokedex_mastery` (novo).
- Capturas: `tools/capture_loja_kecleon_2.gd` (nova), `tools/capture_loja_kecleon.gd` (pula a abertura).

### Critérios de aceite

- [x] 1 compra por MT por dia; a 2ª no mesmo dia é recusada mesmo com outra linha que aprende; com a data injetada no
  dia seguinte, compra de novo; só o dia da última compra fica no save; vai e volta do disco; migração cria `tmbuy`; a
  Menta não tem limite. (`check_shop_buy`)
- [x] Loja mostra o selo COMPRADA, o motivo no balão e o contador; troca de dia limpa; a coluna da barraca e a lista
  cabem em 1280×720. (`check_shop_ui`)
- [x] Abertura começa camuflada no escuro, revela, termina em 1 s, qualquer tecla pula sem agir; o Kecleon da barraca
  volta. (`check_shop_ui`; quadros olhados em `docs/loja-kecleon-2.png`)
- [x] Pokédex: [X] Ensinar MT só com MT que ele aprende, Esc fecha só o seletor, ensinar grava a linha e gasta; X do
  controle; quem é só visto não tem botão; Menta pelo quadro 5 × 5 (25, a atual desligada) troca e gasta; nada corta
  em 1280×720; filtros e lista virtual intactos. (`check_pokedex_use`)
- [x] `tools/run_checks.sh shop pokedex dex mastery camp` e a suíte inteira (ver Registro abaixo).

### Registro

- Áreas (`tools/run_checks.sh shop pokedex dex mastery camp`): 21 checks, 0 falhas (19 s).
- Suíte inteira (`tools/run_checks.sh`, sem filtro): **247 checks, 0 falhas** (174 s).
- Estresse: não rodado (nenhum sistema de massa; a abertura é uma tela de menu de 1 s).
- Bot: não rodado (o bot não compra MT).
- Não verificado: o som de verdade (Sfx fica desligado nos checks; só a chamada está no código), controle físico
  (só eventos de `JOY_BUTTON_X`), o tempo real da abertura em janela (os quadros foram postos com `seek_intro`; o
  andamento por `_process` foi visto rodando na janela da captura, não cronometrado).
