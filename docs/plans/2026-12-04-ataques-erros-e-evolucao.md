# Plano: ataques que erram e evolução dos golpes

- Data: 2026-12-04 (rascunho de 2026-12-03)
- Estado: **T1 a T7 feitas (2026-12-04), com ressalvas nos critérios 4 e 6** (ver o registro da T7 e das correções).
- Pedido original (dono): depois do mapa dos ataques (`docs/ataques-mapa.md`), "Corrigir erros e evolução".
- Fonte dos números: `origin/main` do web (`Gusouza980/apokelypse`, `a31cc598`): `js/data/moves.js` (`MULT`/`ADD`,
  `applyMods`, `EVO`, `EVO_MODS`, `evoInfo`, `evolve`, `tagsOf`), `js/data/moves/<tipo>.js`, `js/systems/levelup.js`
  (`STATS`, `statOk`), `js/systems/combat.js` (`gust`, `sting`, `turret`, `sweep`, `cone`, `quake`, `stunZone`),
  `combat-normal.js` (`substitute`, `fakeOutMul`) e `combat-ground.js` (`magnitude`, `stompZone`).

## 1. Resultado visível ao jogador

1. As melhorias de nível dos golpes passam a fazer o que o texto diz (hoje algumas pioram o golpe em silêncio).
2. Todo golpe que evolui no web evolui aqui, com os números certos e a carta dizendo o que muda.
3. As melhorias especiais de nível (Campo minado, Torreta extra, Remolino extra…) existem, então nenhuma evolução fica
   impossível.
4. Os 13 golpes que hoje saem como um projétil comum passam a funcionar como no web.
5. Nos tipos já completos (Fogo, Água, Planta, Elétrico, Normal, Psíquico, Veneno), as evoluções ganham a regra própria.

## 2. Fora de escopo

Visual completo dos tipos provisórios (as formas corrigidas ganham marcas legíveis feitas pelo subagente; o visual
próprio de cada tipo vem nas fatias de cada tipo);
estados de tipo que faltam (Infestação, Anticura, Ferida, Fraqueza, Vulnerável, Cegueira, Ancorado, Frio, Fragmentado,
Quebra) e as regras de Fantasma; regras próprias de evolução e mecânicas isoladas dos 11 tipos ainda provisórios;
sistema de crítico (Q3); clima; potenciadores.

## 3. O que foi confirmado (web x port)

### 3.1 Erro nas melhorias de nível (novo, achado ao escrever o plano)

O web (`applyMods`) **multiplica** `dmg, cd, speed, radius, dur, amount, arc, width, spread, life, size, rate, pull,
knock, stun, charge, lure` e **soma** `count, pierce, stacks, bounce, crit, hitsMin, hitsMax, leap, frags`. O port
(`MoveBag.leveled` e `MoveBag.evolve`) só multiplica parte e **substitui** o resto. Efeitos hoje:
- `knock ×1,45` vira empurrão de 1,45 px (10 golpes); `pull ×1,4` deixa o redemoinho sem puxar (6); `stun ×1,5` vira
  1,5 s fixos (6); `charge ×0,7` vira 0,7 s (3).
- `pierce +1` e `bounce +1` viram 1 (13 e 10 golpes); `hitsMin/hitsMax +1` viram 1 (3).
- Na evolução, `count +2` vira 2 (26 golpes).

### 3.2 Evolução

- Os dados do port batem com o web nos 108 golpes com evolução própria. Os outros **36** usam no web a tabela genérica
  por forma (`EVO_MODS[kind]`), que não foi exportada: no port evoluem sem mudar nada. 4 golpes não evoluem nem no web
  (`pin-missile`, `megahorn`, `silver-wind`, `twinneedle`).
- **34** golpes pedem uma melhoria de nível que o port não tem: `syn_dash` (6), `syn_meteor` (5), `syn_vortex` (4),
  `syn_mine` (4), `syn_aura` (3), `syn_turret` (3), `syn_multi` (2), `syn_grit` (2), `syn_mind` (2), `syn_frenzy`,
  `syn_blaze`, `syn_toxin` (1 cada). `syn_orbit` já existe.
- A carta de evolução mostra o texto do anel para quase todos (`level_offer.gd` `_evo_text`).
- **61** golpes têm regra própria de evolução (campos de `evo_mods`) que nenhum script lê.

### 3.3 Melhorias especiais (`levelup.js`)

Só saem se o jogador tem um golpe com a etiqueta (`tagsOf`: forma, queima/veneno, tipo, vários golpes, Revancha).
Todas com peso 6, menos onde indicado.

| id | Nome (web) | Efeito | Máx. |
| --- | --- | --- | --- |
| `syn_mine` | Campo minado | minas +30% de tamanho e +20% de dano por vez | 2 |
| `syn_dash` | Embestida | investidas +20% de dano e −15% de recarga | 1 |
| `syn_turret` | Torreta extra | +1 torreta (ou fantasma) | 2 |
| `syn_multi` | Rajada extra | +1 golpe mínimo e máximo nos de vários golpes | 2 |
| `syn_vortex` | Redemoinho extra | +1 redemoinho no 2º inimigo, puxa +20% | 2 |
| `syn_meteor` | Chuva extra | +1 meteoro, caem 20% mais rápido | 2 |
| `syn_toxin` | Virulência | +1 acúmulo de veneno/queimadura por golpe | 2 |
| `syn_blaze` | Incêndio | queimado que morre passa metade aos 2 mais perto (+1 por vez) | 2 |
| `syn_mind` | Mente aberta | Confusão e Desvario +1 s, Desvario +30% | 2 |
| `syn_frenzy` | Frenesi | golpe de Dragão em quem tem < 30% de vida: +6% dano de Dragão, +3% velocidade, até 5, some em 3 s | 1 |
| `syn_grit` | Aguante | Revancha até 7 e +2 s | 1 |
| `syn_aura` | Aura ampla | +25% de área em auras e rastros | 2 |

### 3.4 Os 13 golpes quebrados

| Forma (web) | Regra | Golpes |
| --- | --- | --- |
| `cone` | `count` (mín. 2) tiros num leque `arc` (±0,05 rad), velocidade ×0,85–1,1, vida ×0,85–1,05 | Sopro do Dragão, Cortador de Ar |
| `gust` | golpe instantâneo no arco `arc`, raio do golpe; Surpresa: ×2,5 em quem está com a vida cheia (chefe ×1,5) e atordoa 0,4 s | Vento Prateado, Surpresa |
| `sting` | `hitsMin..hitsMax` (+Rajada, teto 12) golpes a cada 0,12 s, alternando os lados (a 40 px à frente, 32 de lado, raio 28) | Agulha Dupla |
| `sweep` | raio de `range` 300 que trava no inimigo mais perto e gira até 5,2 rad/s; acerta a cada `rate` 0,12 s por `dur` 1,4 s; um por vez | Raio Sinal |
| `quake` | `count` explosões em linha, a cada 34 px e 0,07 s, param na parede; Magnitude sorteia 4–10 (mais ondas e dano; leque `fan`; lascas ao evoluir) | Magnitude |
| `stun` | zona no alvo com aviso de 0,45 s que fere e atordoa (`stun`, chefe ×0,35); Pataleta: aviso 0,35 s e a cada 3ª vez ×1,6 de dano, evoluída com 2ª onda ×1,4 de raio | Soco Dinâmico, Liofilização, Tumba de Pedra, Pataleta |
| `turret` | Homenagem Póstuma: `count` fantasmas que perseguem e lambem (vida `dur` 7 s, teto 24); Substituto: boneco que atrai inimigos num raio `lure` por `dur` e estoura | Últimos Respeitos, Substituto |

## 4. Desenho técnico (regras do CLAUDE.md)

- **Dados:** a tabela genérica por forma e os textos de evolução entram em `data/moves.json` (campo `evo_mods` dos 36 e
  `evo_text` em português nos 144), gerados a partir do web, com `_src`. As listas `MULT`/`ADD` e os números das
  melhorias especiais vão para `data/balance.json`.
- **Uma conta só:** `MoveBag.apply_mods(move, mods)` usada pelas melhorias de nível e pela evolução.
- **Melhorias especiais:** entram em `LevelOffer.STATS` com `tags`; `LevelOffer` ganha `tags_of(move)`; os efeitos são
  lidos pelo jogador como os outros atributos (`stat_stacks`) e aplicados no `MoveCaster`/sistemas. Valem também para o
  que o web aplica só ao jogador (companheiro não tem melhorias).
- **Formas novas:** no `AreaSystem` (gust, sting, sweep, quake, stun) e no `ShotSystem` (cone), em arrays, sem nó por
  efeito. Fantasmas (até 24) em arrays no `AreaSystem`; o boneco isca precisa que a `HordeSystem` aceite um **alvo
  alternativo** por inimigo dentro do raio (um campo vetorial só, sem alocar).
- **Desempenho:** medir `stress_horde` antes e depois; formas novas sem alocação no laço.

### 4.1 Quem faz a parte visual (decisão do dono)

**Tudo o que for questão visual** nesta fatia vai para um **subagente Opus 5.5 com esforço médio** (`model: opus`,
`effort: medium`): as marcas das formas corrigidas (T3 e T4: leque, rajada, golpe duplo, raio giratório, tremor, zonas
de atordoar, fantasmas e boneco isca), a carta de evolução e o texto na tela (T1), os ícones e cartas das melhorias
especiais (T2), o visual que as regras de evolução pedirem (T5 e T6) e as capturas de conferência. A sessão principal faz
a lógica, os dados e os checks, entrega ao subagente a interface que a lógica expõe, confere o resultado e as capturas
contra os critérios de aceite e roda a suíte. O subagente entra só depois de a lógica do passo estar pronta, e dois nunca
mexem nos mesmos arquivos. Como a regra é do dono, ela vale também para correções visuais pedidas depois.

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T1 | Contas de nível e evolução | `apply_mods` igual ao web; tabela por forma nos 36; `evo_text`. **Visual (subagente):** carta de evolução com o texto certo | check que compara **os 148 ataques**, nível a nível e evoluídos, com valores calculados pelo próprio código web (gerados em Node para um arquivo de referência) |
| T2 | Melhorias especiais | as 12 do 3.3, com etiquetas, ofertas e efeitos. **Visual (subagente):** ícones e cartas | check por melhoria (só sai com golpe compatível; efeito medido); as 34 evoluções passam a ser alcançáveis |
| T3 | Formas quebradas I | lógica de `cone`, `gust`, `sting`, `sweep`, `quake` (7 golpes). **Visual (subagente):** marcas de cada forma | check por golpe (acertos, tempos, alvos); capturas |
| T4 | Formas quebradas II | lógica das zonas de atordoar (4) e `turret` (fantasmas e boneco isca). **Visual (subagente):** zonas, fantasmas e boneco | check por golpe; medição por causa da isca na horda |
| T5 | Regras de evolução: Fogo, Água, Planta, Elétrico, Normal | as regras próprias dos campos de `evo_mods` desses tipos | check por golpe evoluído; lista do que ficar de fora |
| T6 | Regras de evolução: Psíquico e Veneno | idem; Poder Armazenado passa a ler os acúmulos dos potenciadores | idem |
| T7 | Fechamento | desempenho, bot de balanço, suíte, `docs/ataques-mapa.md` atualizado | números no plano |

T1 corrige um erro que afeta o jogo hoje e é pequeno: sai primeiro.

## 6. Critérios de aceite

1. Para os 148 ataques, os números em cada nível e evoluídos são iguais aos do web (check automático).
2. Nenhum golpe com evolução no web fica sem efeito ao evoluir; a carta descreve a mudança daquele golpe.
3. As 12 melhorias especiais aparecem só com golpe compatível e fazem o efeito descrito.
4. Os 13 golpes se comportam conforme o 3.4.
5. Cada regra própria de evolução dos sete tipos completos está implementada ou listada com o motivo.
6. Sem regressão de desempenho (60 FPS na meta do CLAUDE.md); suíte passando; `save.json` intacto.

## 7. Perguntas abertas (com a minha proposta)

- **Q1 — Tamanho.** São 7 passos; T5 e T6 são os mais longos (cerca de 40 regras). Proposta: seguir a ordem, e você
  pode parar depois do T4 se quiser passar ao visual dos tipos.
- **Q2 — Regras de evolução dos 11 tipos provisórios** (cerca de 20 a 30 golpes). Proposta: entram na fatia de cada
  tipo, junto do estado de tipo e do visual, porque várias dependem do estado. Até lá, evoluem com os números certos.
- **Q3 — Crítico.** 4 golpes (e as traits de crítico) pedem um sistema que o port não tem. Proposta: fora desta fatia.
- **Q4 — `pspd` (Impulso) e `syn_cover` (Cobertura).** Também faltam no port, mas nenhuma evolução depende deles.
  Proposta: incluir no T2, são baratas.
- **Q5 — Efeito do conserto no balanço.** Melhorias que hoje saem erradas ficarão mais fortes (perfuração, ricochete,
  empurrão). Proposta: números do web, medidos no T7.

## 8. Riscos

1. **T1 muda o poder de golpes** já conhecidos; o check contra o web é a rede de segurança.
2. **Boneco isca** mexe no alvo da horda (sistema de massa): medir.
3. **Regras de evolução** são muitas e pequenas, fáceis de errar: um check por golpe, e o que não der para fazer fica
   escrito.

## 9. Registro

- **Análise (2026-12-03):** comparação dos dados com o web carregado em Node (188 golpes iguais; 108 `evo_mods` próprios
  idênticos; 36 genéricos ausentes; 4 sem evolução nos dois), leitura das formas e melhorias citadas. Nada implementado.
- **T1 — Contas de nível e evolução (2026-12-03):** `MoveBag.apply_mods` (uma conta só para melhorias e evolução, como o
  `applyMods` do web), listas em `data/balance.json` (`move_mods`), `evo_mods` genérico por forma nos 36 golpes e
  `evo_text` em português (tradução do web) nos 144 em `data/moves.json`, `LevelOffer._evo_text` lê o dado (Brasa,
  Lança-chamas e Giro de Fogo mantêm o texto do port). Visual pelo subagente Opus 5.5 (esforço médio): carta de
  evolução com a ficha "antes » depois" (`MoveSheet.evolved_of`, cópia do golpe), bloco "EVOLUÇÃO" na aba Ataques da
  pausa ("Dá:" / "Ganhou:"), linhas novas na ficha (Puxão, Golpes por uso, Crítico, Empurrão, Atordoa, Ângulo, Tamanho,
  Fragmentos). Verificação: `tools/check_moves_t1_levels.gd` compara os **148 ataques**, nível a nível e evoluídos, com
  `tools/fixtures/web_move_levels.json` (gerado pelo código do web): zero diferenças; suíte de 106 checks; `save.json`
  igual. Capturas conferidas (carta com texto longo). **Não verificado:** as 144 cartas uma a uma; ficha com mais de 12
  linhas. Pendências: o requisito mostra o id cru (`syn_multi`…) até o T2; a Brasa mostra "Área 0 » 64" (o raio da
  explosão nasce na evolução); nomes longos quebram no meio da palavra (já acontecia).
- **T2 — Melhorias especiais (2026-12-03):** 14 melhorias em `LevelOffer.STATS` (as 12 do 3.3, mais Impulso e
  Cobertura, Q4), com `tags` e peso; `LevelOffer.tags_of` (moves.js `tagsOf`); números em `data/balance.json` (`syn`).
  Efeitos: Campo minado (raio ×1,3, dano ×1,2), Embestida (recarga ×0,85, dano ×1,2, também no fogo e no Ataque
  Rápido), Torreta extra (Fogo-fátuo; as outras torretas no T4), Rajada extra e Impulso (cópia do golpe no lançamento,
  também na Brasa), Redemoinho extra (mais um no próximo inimigo, puxa ×1,2), Chuva extra (meteoros do `AreaSystem`,
  Visão do Futuro e Erupção), Virulência (`Combat.ignite/poison`), Incêndio (`HordeSystem._blaze_death`), Mente aberta
  (Confusão e Desvarío +1 s, estalo +30%), Frenesi (`Combat.strike` nos golpes de Dragão), Aguante (Revancha 7 / 6 s),
  Aura ampla, Cobertura (`Combat.attack_mul`). **Desvios:** Virulência vale também para queimadura e veneno dos
  companheiros (mesmo ponto); o Giro de Fogo (código próprio) não gira mais rápido com Impulso. Visual pelo subagente
  Opus 5.5 (médio): 14 ícones, cartas com texto que encolhe e rodapé "afeta" / "Vale para", `frenzy_fx.gd` e o acúmulo no
  dock, descrições longas na aba Status. Verificação: `tools/check_moves_t2_syn.gd` (etiquetas dos 188 golpes iguais ao
  web via `tools/fixtures/web_move_tags.json`, nenhum golpe pede melhoria inexistente, ofertas só com golpe compatível,
  efeito de cada uma); suíte de 107 checks; `save.json` igual. **Não verificado:** o Frenesi nascendo de um golpe de
  Dragão em partida (testado direto no `strike`), desempenho do efeito, dica do mouse.
- **T3 — Formas quebradas I (2026-12-03):** `cone` no `ShotSystem` (`_fire_cone`), `gust` (com a Surpresa ×2,5 e
  atordoamento em quem está de vida cheia; chefe ×1,5), `sting`, `sweep` (trava no mais perto, gira 5,2 rad/s, um por
  vez com a recarga esperando) e `quake` (Magnitude 4–10 pelos pesos do web) no `AreaSystem`; números em
  `data/balance.json` (`shapes`). Visual pelo subagente Opus 5.5 (médio): `shaders/fx_forms.gdshader`,
  `fx_signal_beam.gdshader`, looks 21/22 nos tiros, palmas da Surpresa, texto "MAGNITUDE N". **Fora:** a cortina de fogo
  do Sopro do Dragão evoluído, as lascas/leque da Magnitude evoluída (T5/fatias de tipo), Ferida do Dragão, crítico do
  Cortador de Ar, empurrão. Verificação: `tools/check_moves_t3_shapes.gd`; suíte de 108 checks; `save.json` igual;
  folha de capturas conferida. Desempenho (`stress_horde` com os 7 golpes, medido pelo subagente): 10,60 → 10,3 ms,
  draws 121 → 124, mortes iguais (2634). **Não verificado:** os efeitos numa partida normal com horda densa.
- **T4 — Formas quebradas II (2026-12-03):** no `AreaSystem`, zonas de atordoar (aviso 0,45 s; Pataleta 0,35 s e a 3ª
  ×1,6; chefe atordoa ×0,35), Últimos Respeitos (fantasmas que procuram, perseguem e lambem; teto 24; +Torreta extra) e o
  boneco do Substituto (puxa pela `HordeSystem.lure_add/lure_remove`: quem está no raio anda e atira nele, sem ferir o
  jogador; um por vez +Torreta extra; estoura no fim; a isca sai junto se o dono some). `generic_move.gd` removido (as 28
  formas têm sistema); `check_stats_t6` e `check_title_t8` ajustados. Números em `data/balance.json` (`shapes`). Visual
  pelo subagente Opus 5.5 (médio): avisos e impactos por tipo, fantasminhas e boneco de palha em lote (um
  `MultiMeshInstance2D`), paletas novas em `forms_common.gdshaderinc`. Verificação: `tools/check_moves_t4_zones.gd`;
  suíte de 109 checks; `save.json` igual; capturas conferidas. Desempenho (`stress_horde`, 4 golpes novos, medido pelo
  subagente): 13,35 → 13,1 ms, draws 161 → 160, abates iguais (11448). **Fora:** a 2ª onda da Pataleta evoluída e o
  estouro com atordoar do Substituto evoluído (T5), estados Ancorado/Frio, regras de Fantasma. **Não verificado:** os
  efeitos numa partida normal com horda densa; fantasmas além do teto somem sem animação.
- **T5a — Regras de evolução: Fogo, Água, Planta (2026-12-03):** a T5 foi dividida: T5a (esta) e
  T5b (Normal: 11 regras, várias presas a mecânicas base que ainda faltam). As regras de Elétrico já eram lidas pelo
  código; nenhuma pendente. Números em `data/balance.json` (`evo`). Feitas as 14: Brasa (estrela de cinco braços), Onda
  de Calor (ar em chamas), Fogo-fátuo (puxa), Roda de Fogo (laço estoura), Ataque de Chamas (Nitro com validade e
  velocidade, Combustão), Soco de Fogo (tocha lançada), Erupção (rocha gigante), Superaquecimento (Combustão em volta),
  Hidrocorte (corta atrás), Bolha Saltitante (cura), Chicote de Vinha (arco, puxão e choque), Bomba de Sementes (quica),
  Tornado de Folhas (cancela o golpe preparado e os avisos), Abrir Caminho (escudo de folhas).
  **Correções de base feitas junto:** Combustão do web (`Combat.combust`) no lugar do bônus de 0,15 por queimadura do
  Superaquecimento (bem mais forte); Nitro agora expira em 4 s; a tocha do Soco de Fogo usa `torchR` (a melhoria de
  nível não fazia nada). **Desvios:** o centro do grupo mais denso é procurado numa amostra de 48 alvos (comparar todos
  custava picos de dezenas de ms); a cura da Bolha e o escudo de folhas são só do jogador; o Fogo-fátuo segue o inimigo
  mais próximo, não o centro do grupo como no web.
  Verificação (lógica): `tools/check_moves_t5_evo.gd`; suíte de 110 checks; `save.json` igual. Desempenho
  (`stress_horde`, 1000 inimigos, os 13 golpes de `--moves`, opção nova `--evo`): regras desligadas (`--evo=2`) 11,35–
  11,85 ms (p99 18,6–19,3); ligadas (`--evo=1`) 11,31–11,35 ms (p99 18,5), draws 168 → 179.
  Visual pelo subagente Opus 5.5 (médio), nos 15 efeitos (as 14 regras e a Combustão): `shaders/fx_evo.gdshader`,
  `fire_aura`, `leaf_orbit`, `wisp_lure`, novas camadas no `FireFx`, cipó em arco em `fx_grass`; efeitos em lote com
  teto, shaders aquecidos no `run_loader`. Depois do visual: abates iguais (5542, a lógica não mudou), média 11,17–
  11,56 ms (antes 10,96–11,22), p99 17,9–19,6, draws 179 → 186–187; suíte de 110 checks; `save.json` igual.
  **Não verificado:** nas capturas não se distinguem o cometa da tocha, as motas de cura, a marca de golpe
  interrompido e a reação das folhas ao dano; os cipós do Chicote aparecem quase retos; nada conferido em partida
  normal; o aquecimento dos shaders não foi medido.
- **T5b — Regras de Normal (2026-12-04):** 13 evoluções (as 11 com campos próprios mais Rapidez,
  `carry`, e Explosão, `chain`) e as mecânicas base que faltavam: Superdente (morde só o de mais vida, com um pedaço
  dela; teto, metade nos chefes), Triataque (queima / paralisa / esfria em rodízio), Desquite (mira quem encostou há
  menos de 3 s), Rapidez (uma estrela por inimigo mais distante) e Explosão (aviso de 0,35 s, custa 6% da vida, +2 de
  Revancha). Evoluções: onda do Derribo, passo rápido e prioridade sem recarga, Gigaimpacto, Hipervoz que recarrega
  mais depressa, dois bonecos que atordoam, prisma, voltas extras andando, segunda mordida, triângulo que se parte,
  Emboscada, contragolpes, estrela que segue, reação em cadeia. Números em `data/balance.json` (`evo`).
  **Desvios:** o Frio do Triataque só atrasa (0,05 por 3 s; o estado Frio e o congelamento não existem no port); o
  Desquite só reconhece quem bate por contato (tiros e avisos caem no mais próximo); os golpes de Normal seguem sem o
  empurrão do web; companheiro não gasta Revancha, não paga vida nem acelera.
  Verificação (lógica): `tools/check_moves_t5b_normal.gd`; suíte de 111 checks; `save.json` igual. Desempenho
  (`stress_horde`, 13 golpes de Normal, `--fire=1`): regras desligadas 11,20–11,43 ms; ligadas 11,01–11,79 ms (uma
  rodada ruidosa de 12,96), p99 17,7–19,5 (a ruidosa 23,4), draws 140.
  **Visual das regras de Normal (subagente Opus 5.5, médio; 2026-12-04):** desenho próprio do Godot, liso e com luz
  somada, em `shaders/fx_normal_evo.gdshader` (três camadas novas no `FireFx`: ar, chão e uma só para os estouros
  pequenos, com teto de 6 por tique na reação em cadeia e de uma faísca de estado a cada 0,03 s no Triataque). O que segue
  quem lançou e muda a cada tique vai numa camada viva do `AreaSystem` (`LiveLayer`, criada no primeiro uso): carga da
  Explosão no corpo, anel do pulso no raio exato do acerto (no lugar do `draw_arc` provisório) e o casco do Giro Rápido
  (o mesmo desenho de `fx_normal`, agora pelo tempo real dos giros + 0,3 s; as voltas extras esticam e o acendem). Assim
  os três seguem o companheiro que lançou, não o jogador. Por golpe: onda no chão e golpe de ar no Derribo evoluído;
  Revancha que se solta do corpo e impacto em 360° na queda do Gigaimpacto; arcadas que fecham no alvo do Superdente e
  um caco da barra de vida que voa (maior quanto maior a fração tirada), a segunda mordida girada e avermelhada; carga,
  estouro, chão queimado e o custo "-N" (número flutuante, cor do Tambor) da Explosão, estouros pequenos na cadeia;
  três raios prismáticos e o clarão de prisma na ponta do Hiper-raio (desenhados na ponta do raio desenhado, que gira em
  passos de π/16); linhas de velocidade, rastro e poeira enquanto dura o passo rápido e setas da prioridade ao apanhar;
  redemoinho no pé a cada volta extra; looks 23–26 nos tiros (triângulo com os três elementos, estrela com cauda, punho
  e punho do contragolpe com aura vermelha), faísca por estado e cacos na divisão do Triataque, cintilar da estrela que
  segue, mira que fecha sobre quem bateu (vermelha no contragolpe), "!" e linhas de foco da Emboscada, ressonância sutil
  da Hipervoz (mais forte quanto mais a recarga encurtou) e anel com estrelas no boneco que atordoa.
  Verificação: abates iguais (5753), `MOVES_T5B_OK`, suíte de 111 checks, `save.json` igual. Desempenho (mesma
  medição, 6 rodadas): média 11,43–12,25 ms (antes 11,0–11,8; a de 12,25 isolada), p99 18,1–19,5, draws 140 → 142,
  nós 1485 → 1490. Capturas forçadas (Derribo, Gigaimpacto, mordidas, Explosão com cadeia, prisma, voltas, Triataque,
  Rapidez, Desquite e contragolpe, Emboscada, Hipervoz, boneco que atordoa, passo rápido, apanhar dano) conferidas.
  **Não verificado:** nada em partida normal; os efeitos num companheiro (só lido no código); o pico máximo das
  rodadas subiu de ~21 para 23–30 ms (um quadro isolado; não isolado de ruído).
  **Correção depois do visual:** a estrela da Rapidez evoluída agora procura o "mais distante" a partir de quem atirou
  (era sempre do jogador, errado para o companheiro); comentários de `extreme_boost`/`frenzy_hit` acertados. Suíte de
  111 checks refeita; `save.json` igual. **Com isso a T5 está concluída** (Fogo, Água, Planta, Normal; as regras de
  Elétrico já eram lidas pelo código).
- **T6 — Regras de Psíquico e Veneno (2026-12-04):** feitas as 18 (Confusão que se divide, giro do Psíquico, salto do
  Psicorraio, corte residual, puxão do Extrassensorial, colapso da névoa, laço e Desvarío da Psicocolisão, eco duplo,
  puxão e batida da Sala Invertida, orbe que estoura; Lama, Ferrão, gás do Tóxico, salto dos Espinhos, chuva ácida,
  estouro do Venenochoque, fosso da Onda de Lama, X voador). O Poder Armazenado passa a ler os acúmulos dos
  potenciadores (orbes e dano, mesmo sem evoluir). A Premonição evoluída só muda números. Números em
  `data/balance.json` (`evo`, `_src_t6`).
  **Desvios:** o Poder Armazenado atualiza a cada lançamento, não a cada quadro; o teto de poças de Veneno vale por golpe
  (no web, um só para todos); o crítico contra envenenados do Corte Venenoso segue fora (não há crítico); o X voador não
  empurra; a onda que se parte, o giro e a poça usam a área do jogador mesmo em golpe de companheiro.
  Verificação (lógica): `tools/check_moves_t6_evo.gd`; suíte de 113 checks (só `check_gacha_iv_t9` falhou uma vez e
  passou 3 vezes seguidas). Desempenho (`stress_horde`, 1000 inimigos, os 18 golpes, `--aim=auto`): regras desligadas
  (`--evo=2`) 12,00–13,20 ms (p99 20,5–21,4); ligadas 13,12–13,27 ms (p99 21,4–22,0).
  **Visual (subagente Opus 5.5, médio):** `shaders/fx_psy_venom_evo.gdshader`, camadas novas no `FireFx` e vivas no
  `AreaSystem`, looks 27–30 em `shot_blob`; os orbes do Poder Armazenado viraram um quad por orbe (somem ao estourar e
  valem para companheiro), no lugar do `P_ORBS`. Depois do visual: abates iguais (5854), suíte 113/113, `save.json`
  igual. Desempenho: antes 12,22 ms (2 rodadas, repetidas no mesmo momento), depois 12,22–12,79 ms (6 rodadas), p99
  19,4–20,9, draws 135 → 140, nós 1378 → 1385.
  **Não verificado:** nada em partida normal; companheiro só lido no código; tempo de compilação do shader novo. Fraco: com
  muitos tiros o giro do Psíquico lê como anel; a nuvem de gás e a marca do Ferrão são discretas.
- **T7 — Fechamento (2026-12-04):** só medições e documentação; nenhum código mudou. `docs/ataques-mapa.md` atualizado.
  - **Desempenho** (`stress_horde`, 1000 inimigos, `--fixed-fps 60`, sem vsync, 2 rodadas, abates e nós iguais entre
    rodadas; havia o editor aberto e, em parte das rodadas, outro processo do Godot):

    | Cenário | avg (ms) | p95 | p99 | draws |
    | --- | --- | --- | --- | --- |
    | padrão (Lança-chamas e Giro de Fogo) | 10,74 / 11,13 | 16,9–17,5 | 20,4–20,5 | 189 |
    | elenco da run, 0 companheiros | 11,40 / 11,53 (antes da fatia: 11,62 / 11,85) | 18,8–19,4 | 24,9–25,1 | 193 |
    | elenco da run, 2 companheiros | 15,35 / 15,77 (antes: 14,36 / 13,74) | 22,4–23,7 | 29,4–35,3 | 304 (antes 274) |
    | 13 formas corrigidas, evoluídas | 11,89 / 12,54 | 17,3–18,3 | 20,6–22,2 | 146 |
    | Fogo, Água e Planta evoluídos | 11,96 / 12,58 | 17,1–18,0 | 19,7–21,3 | 187 |
    | Normal evoluído | 12,18 / 12,29 | 16,1–16,7 | 19,3 | 143 |
    | Psíquico e Veneno evoluídos | 12,20 / 12,42 | 16,9–17,1 | 19,9–20,2 | 140 |

    `bench_shots` (1000 inimigos parados + 2000 tiros): 14,57 / 15,04 ms, p95 28,6–29,1 (sem tiros: 9,55 / 9,91 ms, p95
    23,8–24,9); em 2026-12-01 eram 12,1–12,6 ms. A/B numa cópia do projeto, trocando só o `shot_system.gd` de antes da
    T6 (3 pares alternados): 15,50 → 15,80 ms de média, cerca de 0,5 ms no custo dos 2000 tiros; o resto da diferença
    não foi isolado. Com `--cast=1` o bench só manteve 80 tiros vivos e não serve para a meta.
    A média fica dentro dos 60 FPS (16,7 ms) em todos os casos, mas o p99 passa disso em todos. Com 2 companheiros o
    custo subiu 1,3–2 ms em relação ao fechamento deles; a causa não foi isolada (não há cópia do projeto de antes da
    fatia, e outras mudanças entraram no meio). Uma primeira rodada de três cenários deu erros de script por arquivos
    do Moltres sendo salvos por outra sessão; foi repetida sem erros, com os mesmos abates.
  - **Balanço** (bot `sim_run`, 900 s, carta sempre a primeira, numa cópia congelada do projeto, sem erros de script),
    tempo até morrer nas seeds 1 e 2. Charmander: Fácil 174 / 120 s (média 147; antes da fatia 159), Normal 125 / 109
    (117; antes 120), Difícil 120 / 122 (121; antes 109). Normal com outros: Squirtle 99 / 114, Bulbasaur 214 / 110,
    Pikachu 216 / 92, Abra 42 / 95, Ekans 92 / 111, Rattata 201 / 95 (sem número anterior para comparar). Com o
    Charmander as diferenças cabem na variação entre seeds. **O bot não mede o efeito das evoluções:** morre cedo (nível
    13 no máximo) e não escolhe cartas. Números do web mantidos (Q5).
  - **Suíte:** 114 checks passando; `save.json` igual ao do começo da T7.
  - **Critérios de aceite:** 1 (`check_moves_t1_levels`), 2, 3 e 5 conferidos. 4 **parcial:** os 13 golpes se comportam
    como o 3.4, menos duas partes de evolução em tipos provisórios: as lascas da Magnitude e a 2ª onda da Pataleta.
    6 **com ressalvas:** suíte e save certos; desempenho como acima.
  - **Achado no mapa:** a Erupção diverge do web desde a fatia do Fogo: o web faz dano × (0,6 + 0,4 × fração de vida) e
    o port faz dano × fração (mínimo 0,25). Não corrigido.
  - **Não verificado na fatia:** partida normal jogada; efeitos de evolução em companheiros (só no código).
- **Correções depois da T7 (2026-12-04, pedido do dono):** Erupção com a conta do web (dano × (0,6 + 0,4 × fração de
  vida); a fração vai até 0, com uma rocha no mínimo); Pataleta evoluída com a 2ª onda (0,5 s, raio ×1,4, aviso de
  0,3 s, mesmo dano); Magnitude evoluída com as duas linhas laterais (±`fan`, 60% das ondas, até 5, dano ×0,6, raio
  ×0,8), que também faltavam e não tinham sido notadas (a busca por texto achava `fan` em outro script). Números em
  `data/balance.json` (`shapes`, `evo.erupt_*`). **Fora:** as lascas da Magnitude, que só saem contra inimigo Ancorado
  (estado que o port não tem; fica para a fatia de Terra), então o critério 4 segue parcial só nesse ponto.
  **Achado, não corrigido:** a Erupção escolhe os alvos diferente do web (os primeiros da lista de todos os inimigos, e
  não um sorteado entre os 6 mais próximos).
  Visual (subagente Opus 5.5, médio): desenho próprio da 2ª pisada (rachaduras da borda da 1ª, três anéis, tremor 3) e
  laterais da Magnitude mais apagadas, sem cratera e com menos tremor (`area_system.gd`, `fx_forms.gdshader`).
  Verificação: `tools/check_moves_t7_fix.gd`; suíte de 115 checks (só `check_gacha_t4` falhou uma vez, com textura nula,
  e passou 3 vezes seguidas); `save.json` igual. Desempenho (`stress_horde`, os 3 golpes evoluídos, `--aim=auto`): antes
  do visual 10,11 / 10,22 ms (p99 20,6–21,0); depois 9,75 / 10,01 ms (p99 19,4–21,2), draws 145–146, nós 1795, abates
  iguais (2649). **Não verificado:** partida normal; o tremor da câmera em movimento. Fraco: na Magnitude 4–5 a linha
  principal e as laterais se distinguem pouco; a proporção entre as duas pisadas está fixa no shader (`TWIN_IN`).
- **Alvos da Erupção (2026-12-04, pedido do dono):** como no web: cada rocha num sorteado entre os 6 inimigos mais
  próximos a 340 px (±8 / ±6 px); sem alvo, em volta (±140 / ±110); com mira no mouse, à frente na mira (136–196 px,
  ±0,18 rad), e a rocha gigante também vai à frente. Números em `data/balance.json` (`evo.erupt_*`), sorteios no
  `Rng.combat`. **Ainda diferente:** no web as rochas caem uma a cada 0,09 s; no port, juntas.
  Verificação: `check_moves_t7_fix` estendido; suíte de 115 checks (`check_gacha_t3` falhou uma vez e passou 3 vezes
  seguidas). O `save.json` mudou durante a suíte (+2 runs e +16 moedas sobre os dados reais, às 10:03); havia o editor
  aberto e uma captura do Moltres de outra sessão rodando, e a origem não foi identificada; o arquivo não foi mexido.
  Desempenho (mesmo cenário, 2 rodadas): 10,24 / 10,35 ms, p99 17,0–17,6; abates 2649 → 2145 e nós 1795 → 1539 (a carga
  mudou: as rochas agora se concentram perto, então não se compara com antes). Sem mudança visual. **Não verificado:**
  partida normal.
- **Ritmo da Erupção (2026-12-04, pedido do dono):** a rocha `i` cai em `fall + i × 0,09 s` (`evo.erupt_gap`, que
  substitui `giant_gap`; a gigante segue em `fall + n × 0,09 + 0,1`). Visual pelo subagente Opus 5.5 (médio): cada rocha
  sai do Pokémon no seu tempo e pousa no instante do dano; o aviso no chão aparece no lançamento e dura até a queda; a
  gigante sai depois da última comum. Como no web, a rocha sai de onde o Pokémon estava no lançamento.
  Verificação: `check_moves_t7_fix` estendido; suíte de 116 checks (um deles de outra sessão; `check_gacha_t2` falhou
  uma vez, com textura nula, e passou 3 vezes seguidas); `save.json` igual. Desempenho (os 3 golpes evoluídos): lógica
  11,09 / 11,35 ms (p99 19,3–20,3), com o visual 11,25 / 11,28 ms (p99 19,4–20,9), abates iguais (8325), draws 150. Os
  abates desse cenário variam de forma caótica com o intervalo (0 s: 2563; 0,02: 3505; 0,09: 8325; 0,12: 2802), então
  não medem a força do golpe. **Não verificado:** partida normal. Com isso a Erupção não tem diferença conhecida do web.

