# Plano: VFX dos golpes de fogo restantes

- Data: 2026-11-29
- Pedido original (dono, repassado pela sessão "Atualizar os 6 checks antigos"): "construir a
  animação do restante dos golpes de fogo (atualmente estamos só com o ember, o fire spin e o
  flamethrower. Não precisa seguir, exatamente, o que era no outro jogo. Quero que se baseie no que
  a skill é para criar animações bonitas, realistas e performáticas. Um exemplo é o fogo fátuo, que
  acredito que ficaria melhor sendo uma espécie de fantasma de fogo que solta Ember nos inimigos".
- Resultado visível ao jogador: os sete golpes de ataque de fogo que faltavam ganham visual próprio
  (detalhes na seção 2), no lugar do `FireVfx.burst` genérico (o mesmo puff de partículas para todos).
- Fora de escopo: Dia de Sol e Sol da Manhã (buffs, sem ataque); evoluções desses golpes (o
  `fire_cast.gd` ainda não implementa os efeitos de evolução deles, ver seção 4); balanceamento.

Regras: `CLAUDE.md` 1 (desempenho), 2.2 (fidelidade e desvios), 3. Continua a fatia
`2026-11-29-vfx-fogo.md` (Brasa, Lança-chamas, Giro), cujos shaders e achados são reaproveitados.

## 1. Golpes, números e como o web desenha

Dados: `data/moves.json` (igual a `js/data/moves/fire.js` do web). Lógica no Godot: `scripts/fire_cast.gd`.

| Golpe (id) | Números | Godot hoje | Web (desenho) |
| --- | --- | --- | --- |
| Onda de Calor (`heat-wave`) | cd 1,25, dmg 14, raio 95, stoke 3 | dano instantâneo no raio + puff | pulso que se abre (`pulse`, `combat.js`), miragem na evolução (`drawHeatHaze`) |
| Fogo-fátuo (`will-o-wisp`) | cd 4, dmg 14, rate 0,45, dur 4,5, range 150, speed 260, size 7, roam 45 | ponto invisível que anda até o inimigo e dá dano em área (36 px) a cada 0,45 s | **turret**: lanterna azul-violeta que flutua até o grupo (`wispRoam`, `combat-fire.js:301`) e **dispara projéteis** (`combat.js:1901`, vida 1,4 s) |
| Roda de Fogo (`flame-wheel`) | cd 0,28, dmg 12, raio 28, dur 2,6 | poça de dano a cada 0,28 s + puff | roda de chamas em volta do Pokémon (`FX.flameWheel`) e chão em chamas |
| Ataque de Chamas (`flame-charge`) | cd 0,8, dmg 22, alcance 115, largura 36 | teleporte + puff no início e no fim | estela de cópias ao longo do caminho (`combat.js:988`) e corte no fim |
| Soco de Fogo (`fire-punch`) | cd 0,9, dmg 36, raio 45, arco ±0,7 rad, torch 3 s | dano no arco + puff; tocha: puff a cada 0,4 s | soco de fogo (`FX.firePunch`), inimigo-tocha (`drawTorch`) |
| Erupção (`eruption`) | cd 2,4, dmg 44, count 4 (× vida), raio 48, fall 0,7 | puff no céu, puff no impacto | rocha de lava em arco do Pokémon até o alvo (`drawLavaRock`, `vfx-fire.js:300`), impacto com mancha escura (`lavaImpact`) |
| Superaquecimento (`overheat`) | cd 3,2, carga 0,6, dmg 60, alcance 170, largura 56 | timer + puff na boca | carga com brilho branco e partículas sugadas (`overheatCharge`), cone curto e grosso branco-amarelo com borda laranja (`BEAM_DRAW.overheat`, `vfx-fire.js:181`) |

## 2. Como fica no Godot

### Sistema novo: `scripts/fire_fx.gd` (efeitos curtos em lote)
Explosões, clarões, chão queimado, aviso de queda, chão em chamas, onda, golpe em arco, rastro de
investida e rocha de lava podem aparecer às dezenas (Erupção com 4 rochas, tochas a cada 0,4 s por
inimigo), então são **massa** (seção 1.1):
- Um nó `FireFx` por mundo, criado sob demanda. Quatro camadas, cada uma um `MultiMeshInstance2D`
  com um shader: chão (`fx_ground`, z −2), explosão (`fx_blast`), formas (`fx_shape`) e rocha
  (`fx_rock`). Cada camada é uma chamada de desenho e fica invisível quando vazia.
- Estado em arrays paralelos (`PackedVector2Array`/`PackedFloat32Array`), capacidade fixa 192 por
  camada, remoção por troca com o último. Os dados por instância (progresso, seed, parâmetro,
  modo) vão em `INSTANCE_CUSTOM`.
- O quad da malha tem ±32 px (o mesmo cuidado com `snap_2d_vertices_to_pixel` da fatia anterior).
- Efeitos que viajam (rocha) têm origem, destino e altura de arco; o `FireFx` calcula a posição.
- `FireVfx.burst` deixa de ser usado pelos golpes de fogo (cada chamada criava 2 `GPUParticles2D`,
  2 materiais e um timer).

### Por golpe
- **Onda de Calor**: anel de fogo que se abre até o raio em 0,5 s, com brilho de calor por dentro.
- **Fogo-fátuo**: fantasma de fogo azul-violeta (`fire_wisp.gd` + `wisp_ghost.gdshader`): cabeça
  redonda com chamas subindo, cauda que ondula, olhos que olham para o alvo e piscam; no disparo,
  os olhos e a boca acendem e ele infla. Dispara a Brasa (`ember_shot.tscn`) na paleta azul. Luz azul
  e faíscas frias. Um nó por fantasma (no máximo ~2 vivos: cd 4 s, vida 4,5 s).
- **Roda de Fogo**: roda de quatro chamas girando nos pés enquanto o golpe está equipado e o jogador
  anda (reaproveita `fire_orbit.gdshader`, achatada para ficar deitada no chão); cada poça vira chão
  em chamas (línguas que sobem e encolhem em 2,6 s sobre uma mancha queimada).
- **Ataque de Chamas**: rastro de fogo do início ao destino, mais quente perto do destino, que
  some do início para o fim; clarão na largada e explosão pequena na chegada.
- **Soco de Fogo**: arco de fogo que varre ±0,7 rad à frente em 0,24 s + clarão no punho. Tocha:
  clarão no inimigo a cada tique.
- **Erupção**: aviso no chão (anel pulsando e rachaduras que acendem até a queda), rocha de lava
  (rachaduras em brasa girando, rastro de fogo) em arco do Charmander até o alvo, explosão com faíscas
  e fumaça e chão queimado com brasas que esfriam em 4 s.
- **Superaquecimento**: carga na boca (núcleo branco crescendo, faíscas sugadas, anel que se fecha,
  luz subindo) e jato curto e grosso branco-quente (o `flame_jet.gdshader` com calor no máximo), com
  distorção de calor (`overheat_fx.gd`, filho do jogador).

### Desvios intencionais do web e do Godot anterior
1. **Fogo-fátuo (mecânica)**: no Godot anterior era um ponto invisível que dava dano em área de
   36 px a cada 0,45 s. Agora segue o web e o pedido do dono: um fantasma que flutua até o inimigo
   mais próximo (para a 40 px dele) e **dispara uma brasa** (14 de dano, queimadura 1, 260 px/s,
   vida 1,4 s) a cada 0,45 s no inimigo mais próximo dentro de 150 px; sem alvo, tenta de novo em
   0,15 s. Nasce atrás do jogador (web). Diferença do web: o web anda até o centro do grupo mais
   próximo; aqui anda até o inimigo mais próximo (o `Combat` não tem consulta de grupo).
2. Roda de Fogo: a roda nos pés aparece com o golpe equipado e o jogador andando (no web depende do
   "embalo", que o Godot não implementa).
3. Onda de Calor: o anel se abre em 0,5 s, mas o dano continua instantâneo (como já era no Godot).
4. Arte: fogo procedural suave, não pixel art (pedido do dono, como na fatia anterior).

## 3. Desempenho

Medição (`CLAUDE.md` 1.6): `stress_horde.tscn` com `--count=1000 --fire=1 --horde=1
--moves=<golpe>` (a Brasa está sempre junto), na tomada, duas execuções por golpe, antes (cópia do
projeto sem as mudanças) e depois. Resultados na seção 5.

## 4. Passos e critérios de aceite

1. `fire_fx.gd` + shaders; visual de cada um dos sete golpes; Fogo-fátuo com a mecânica nova.
2. Capturas (`tools/capture_fire_vfx.gd --moves=a,b [--walk=1]`) mostradas ao dono.
3. Medição antes/depois sem regressão relevante (meta: média ≤ 16,6 ms, p99 ≤ 25 ms).
4. `tools/check_*.gd` continuam passando (29).

Pendências conhecidas (fora desta fatia): efeitos de evolução desses golpes no Godot (miragem da
Onda de Calor, atração do Fogo-fátuo, laço da Roda de Fogo, Combustão, tocha arremessada, rocha
gigante) e as 5 faíscas da Brasa evoluída.

## 5. Resultados

### Medição (2026-11-29, na tomada, i7-13620H + RTX 3050 Laptop)
`--count=1000 --fire=1 --horde=1 --moves=<golpe>` (+ Brasa). "Antes" rodou numa cópia do projeto
sem as mudanças. Mortes e nós iguais entre r1 e r2 de cada caso (determinístico).

| Golpe | Versão | avg r1 / r2 (ms) | p99 r1 / r2 | max r1 / r2 | nós | draws | mortes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Onda de Calor | antes | 9,16 / 9,12 | 21,34 / 21,00 | 28,30 / 28,02 | 871 | 116 | 7972 |
| | depois | 9,10 / 9,32 | 20,83 / 21,26 | 28,85 / 29,26 | 875 | 115 | 7972 |
| Fogo-fátuo | antes | 10,44 / 10,42 | 21,76 / 22,34 | 31,42 / 32,95 | 1172 | 143 | 10129 |
| | depois | 5,12 / 5,19 | 20,17 / 19,77 | 25,83 / 25,73 | 194 | 64 | 17 |
| Roda de Fogo | antes | 10,13 / 10,22 | 22,43 / 22,93 | 28,46 / 30,65 | 1123 | 143 | 9627 |
| | depois | 10,38 / 10,43 | 22,02 / 22,66 | 28,46 / 30,25 | 1122 | 138 | 9627 |
| Ataque de Chamas | antes | 10,00 / 10,03 | 21,90 / 21,43 | 31,32 / 30,52 | 956 | 125 | 5426 |
| | depois | 10,05 / 10,27 | 22,45 / 22,69 | 29,38 / 31,90 | 957 | 122 | 5426 |
| Soco de Fogo | antes | 10,04 / 10,01 | 23,88 / 23,70 | 32,75 / 33,14 | 1069 | 134 | 8771 |
| | depois | 10,09 / 10,15 | 23,65 / 23,94 | 32,45 / 33,21 | 1071 | 132 | 8771 |
| Erupção | antes | 5,23 / 5,17 | 18,59 / 17,71 | 27,81 / 24,36 | 215 | 67 | 65 |
| | depois | 5,40 / 5,27 | 21,52 / 18,65 | 29,61 / 25,93 | 215 | 64 | 65 |
| Superaquecimento | antes | 8,58 / 8,50 | 21,66 / 20,56 | 28,24 / 28,65 | 751 | 106 | 6527 |
| | depois | 8,83 / 8,50 | 21,65 / 21,57 | 32,33 / 30,79 | 756 | 111 | 6527 |

Leitura:
- Onda de Calor, Roda de Fogo, Ataque de Chamas, Soco de Fogo, Erupção e Superaquecimento: mesmas
  mortes antes e depois (mesma simulação) e diferença de 0 a +0,3 ms na média, dentro do ruído entre
  execuções; p99 dentro da meta (≤ 25 ms) em todos. Sem regressão relevante.
- Fogo-fátuo: **não é comparável** em desempenho, porque a mecânica mudou (desvio 1). O dano em área
  de 36 px a cada 0,45 s matava 10129 inimigos em 20 s na horda de 1000; a brasa de alvo único mata
  17. Com menos mortes há menos trabalho (gemas, números), daí os 5 ms. **Consequência de
  balanceamento**: o Fogo-fátuo ficou bem mais fraco contra hordas do que no Godot anterior (agora
  igual ao web, que também é alvo único). Decisão do dono se quer compensar (ex.: mais fantasmas,
  brasa que atravessa ou explosão pequena no impacto).

## 6. Compensação do Fogo-fátuo (pedido do dono, 2026-11-29)

Pedido: "que ele use o ataque Ember no mesmo nível, e com as mesmas melhorias do jogador, porém com
um dano reduzido para não ficar desequilibrado [...] pense em uma porcentagem de dano reduzido".

Como ficou (`fire_cast.gd` `_wisp_shot`/`_wisp`, `fire_wisp.gd`):
- Cada rajada do fantasma é a **Brasa do jogador como está no lançamento**: nível e melhorias
  (projéteis, leque, crescimento, dano, evolução com explosão de 64 px), mais a Saraivada
  (`count_add`), no mesmo leque de `charmander.gd`. Sem a Brasa na bolsa, usa a Brasa base.
- Dano por brasa = dano da Brasa × **`wisp_ember_mul` = 0,35** (`data/balance.json`, seção
  `moves`) × (dano do Fogo-fátuo ÷ 14), para as melhorias de dano do próprio golpe (+40%, +40%)
  continuarem valendo. Os multiplicadores do jogador (ataque, mono-fogo etc.) entram pela própria
  brasa (`Combat.player_mul()`).
- Intervalo = `rate` do Fogo-fátuo (0,45 s; −25% na melhoria) × recarga da Brasa relativa à base
  (−25% no nível 4) × `cd_mul` do jogador.
- Fantasmas por vez = `count` do Fogo-fátuo (a melhoria "+1 a la vez" agora vale; antes o Godot
  ignorava): ao lançar, os mais velhos além do limite somem (como o web).
- Valor em `balance.json` e não em `moves.json`, porque o `moves.json` é exportado do web
  (`tools/export_roster.js`) e perderia a chave.

Por que 35% (DPS sem crescimento por distância; um fantasma fica no ar o tempo todo, pois dura 4,5 s
com recarga de 4 s):

| Brasa do jogador | Fogo-fátuo | DPS da Brasa | DPS dos fantasmas | Fantasmas ÷ Brasa |
| --- | --- | --- | --- | --- |
| nível 1 | nível 1 | 34,6 | 14,0 | 0,40 |
| nível 5 + 2 Saraivadas (26,1 × 5, cd 0,39) | nível 1 | 335 | 135 | 0,40 |
| nível 1 | nível 5 (dano ×1,96, intervalo ×0,75, 2 fantasmas) | 34,6 | 73 | 2,1 |
| nível 5 + 2 Saraivadas | nível 5 | 335 | 706 | 2,1 |

- Com o mesmo investimento, o fantasma soma ~40% da Brasa (é um segundo atirador, mais rápido:
  0,45 s contra 0,52 s); com o Fogo-fátuo no máximo, ~2× a Brasa, comparável a outro golpe no máximo.
  Na prática rende um pouco menos que a tabela: ele atira de perto (até 150 px), e a Brasa ganha até
  +50% de dano com a distância voada.
- Referência: no web o Fogo-fátuo nível 1 dava 31 DPS (14 a cada 0,45 s) e não crescia com a
  Brasa. Aqui começa mais fraco (14 DPS) e cresce com ela.
- Ajuste fino: só mudar `wisp_ember_mul` (0,25 deixa o máximo em ~1,5× a Brasa).

Teste novo: `tools/check_wisp.gd` (dano nível 1 e nível 5 + evolução + Fogo-fátuo nível 2,
4 projéteis com a Saraivada, evolução herdada, a Brasa do jogador não muda, rajada de 4 brasas,
fantasma antigo dispensado).

Medição (`--moves=will-o-wisp`, 2 execuções): avg 5,20 / 5,23 ms, p99 20,29 / 20,17 ms,
193 nós, 64 draws, 13 mortes (antes da compensação: 5,12 / 5,19 ms, 17 mortes; o dano por brasa
caiu de 14 para 6,3 com a Brasa nível 1).

### Critérios de aceite
- [x] Sete golpes com visual novo, conferido em capturas (`vfx-fogo-golpes-capturas.png` nas notas
  da sessão). Aprovação do dono: pendente.
- [x] Medição antes/depois, 2 execuções por golpe.
- [x] `tools/check_*.gd`: 30 de 30 passam (29 antigos + `check_wisp.gd`).
