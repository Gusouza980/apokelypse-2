# Elite 4: avisos mais curtos (2026-12-13)

Situação: **feito e coberto por checks em 2026-12-13**. Falta o dono jogar. Depende de
`2026-12-11-elite-four.md` e `2026-12-12-elite-quatro-ataques.md`.

## Pedido original

"Testei lutar contra a Elite 4. As animações, a variedade e os efeitos dos ataques deles estão excelentes.
Contudo, estão muito fáceis de desviar. Precisamos diminuir o tempo entre o aviso (telegraph) e o ataque, de
forma que obrigue o jogador a ser mais rápido na reação."

## Resultado visível ao jogador

Todos os ataques que causam dano, dos vinte Pokémon da Elite 4 e dos quatro eventos de câmara, avisam por menos
tempo: cerca de 30% menos. O desenho, a geometria, o dano e o repertório não mudam.

## Fora de escopo

- Desenho e efeitos dos golpes (aprovados pelo dono).
- Dano, vida, área, velocidade, descanso (`rest`), janela de punição (`recover`) e ritmo dos combos (uma exceção,
  abaixo).
- Ginásios comuns, lendários e Mewtwo.

## Contexto do jogo web

A Elite 4 com kits é desenho próprio deste port; não há número do web a seguir. O desvio aqui é **intencional** em
relação ao plano anterior do próprio port: a decisão 6 de `2026-12-12-elite-quatro-ataques.md` ("telegrafia mínima
de 0,45 s") passa a ser **0,3 s**, por pedido do dono depois de jogar.

Onde ficam os números: `data/elite_four.json` (`tele`, `lock`, `tele_min`) e `data/league_halls.json` (`warn_s`).
O jogador anda a 126 px/s (`scripts/charmander.gd`).

## Regra usada

- `tele` novo = `tele` antigo × 0,7, arredondado a 0,05 (meio para baixo), com piso de 0,3 s.
- `lock` (quanto antes do golpe a mira ou a sombra congela) × 0,7, com piso de 0,15 s. Onde valia o padrão do
  código, o número passou a estar escrito no JSON.
- Eventos de câmara (`warn_s`) pela mesma proporção.
- Golpes que eram "grandes" (aviso ≥ 0,9 s, `BIG_TELE`) e caíram abaixo disso receberam `"big": true`, para
  continuarem sendo adiados durante o evento da câmara.
- Os raios do Trovão (Lance) já avisam a `tele × 0,85`; continuam assim (0,55 → 0,38 s).

Sem mudança, por não causarem dano: canalizações (Preguiça, Quebra-casca, Fortalecer, Dança do Dragão), Espelho de
Gelo, o escurecer do Pesadelo e a guarda Recolher (o Canhão de Espinhos que vem depois encurtou).

## Ajustes que o aviso curto exigiu

- **Chute Giratório**: o segundo passo do combo passou de 0,5 s para **0,35 s**. O calcanhar de trás mira a posição
  do jogador quando o passo começa; com o chute da frente saindo aos 0,5 s, ele só miraria depois do primeiro
  golpe e deixaria de pegar quem dá a volta. Agora ele mira quando a frente trava, como antes, e acerta aos 0,85 s
  (antes 1,2 s).
- **Salto, mergulho e cavar**: a mira travada no desenho usa o mesmo `lock` da lógica (`scripts/gym_mon.gd`
  `_begin_air`), e os shaders do Chute Alto e do Mergulho Aéreo pararam de usar 0,35 e 0,4 s fixos.
- Os outros combos mantêm os tempos (`at`). Em alguns (Terremoto, Tumba de Rochas) o próximo aviso agora aparece
  quando o anterior bate, em vez de se sobrepor.

## Efeitos colaterais

- **Cavar e a Falha** (`dig`, `fault-line-dig`): a rachadura persegue a 170 px/s por menos tempo. Contra um jogador
  parado, o alcance total (perseguição + raio) cai de cerca de 407 para 314 px. Fugindo correndo, a distância
  necessária quase não muda. A velocidade não foi alterada.
- **Pressão um pouco maior**: o ciclo de cada golpe ficou mais curto, então `tools/elite_dps.py` mede de **+5% a
  +12%** de dano por segundo por Pokémon (Lorelei +5 a +12%, Bruno +6 a +11%, Agatha +7 a +8%, Lance +5 a +12%).
  Não foi compensado.

## Antes e depois por ataque

### Lorelei

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Dewgong (87) | Raio Aurora | `aurora-beam` | 0,8 → 0,55 | 0,3 → 0,2 |
| Dewgong (87) | Deslize Glacial | `icy-slide` | 0,7 → 0,5 | — |
| Dewgong (87) | Granizo | `hail` | 0,75 → 0,5 | — |
| Dewgong (87) | Onda Gélida | `icy-wave` | 0,7 → 0,5 | — |
| Dewgong (87) | Chifre de Gelo | `ice-horn-1` | 0,6 → 0,4 | — |
| Dewgong (87) | Chifre de Gelo | `ice-horn-2` | 0,5 → 0,35 | — |
| Cloyster (91) | Canhão de Espinhos | `spike-cannon` | 0,6 → 0,4 | — |
| Cloyster (91) | Lança de Gelo | `icicle-spear` | 0,6 → 0,4 | — |
| Cloyster (91) | Espinhos Fixos | `ice-spikes` | 0,6 → 0,4 | — |
| Slowbro (80) | Previsão | `future-sight` | 1,4 → 1 | — |
| Slowbro (80) | Bocejo | `yawn` | 0,5 → 0,35 | — |
| Slowbro (80) | Hidrobomba | `hydro-pump` | 0,8 → 0,55 | — |
| Slowbro (80) | Onda Mental | `psychic` | 0,8 → 0,55 | — |
| Jynx (124) | Beijo Doce | `sweet-kiss` | 0,55 → 0,4 | — |
| Jynx (124) | Soco de Gelo | `ice-punch-slide` | 0,45 → 0,3 | — |
| Jynx (124) | Soco de Gelo | `ice-punch-jab` | 0,45 → 0,3 | — |
| Jynx (124) | Soco de Gelo | `ice-punch-last` | 0,45 → 0,3 | — |
| Jynx (124) | Dança Gélida | `frost-spin` | 0,7 → 0,5 | — |
| Lapras (131) | Nevasca | `blizzard` | 0,9 → 0,65 | 0,3 → 0,2 |
| Lapras (131) | Surfar | `surf` | 1 → 0,7 | — |
| Lapras (131) | Raio Confuso | `confuse-ray` | 0,6 → 0,4 | — |
| Lapras (131) | Pancada | `body-slam` | 0,9 → 0,65 | 0,35 → 0,25 |
| Lapras (131) | Zero Absoluto | `sheer-cold` | 1,3 → 0,9 | — |

### Bruno

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Onix (95) | Tumba de Rochas | `rock-tomb-cage` | 0,8 → 0,55 | — |
| Onix (95) | Tumba de Rochas | `rock-tomb-rain` | 0,6 → 0,4 | — |
| Onix (95) | Cavar | `dig` | 2,5 → 1,75 | 0,6 → 0,4 |
| Onix (95) | Cauda de Ferro | `iron-tail` | 0,7 → 0,5 | 0,25 → 0,15 |
| Onix (95) | Terremoto | `earthquake-a` | 0,8 → 0,55 | — |
| Onix (95) | Terremoto | `earthquake-b` | 0,8 → 0,55 | — |
| Hitmonchan (107) | Sequência Mach | `mach-jab` | 0,45 → 0,3 | — |
| Hitmonchan (107) | Sequência Mach | `mach-last` | 0,45 → 0,3 | — |
| Hitmonchan (107) | Socos Elementais | `elemental-punch` | 0,7 → 0,5 | — |
| Hitmonchan (107) | Contra-Ataque | `counter` | 1,1 → 0,75 | — |
| Hitmonchan (107) | Contra-Ataque | `counter-blow` | 1,1 → 0,75 | — |
| Hitmonchan (107) | Soco Dinâmico | `dynamic-punch` | 0,95 → 0,65 | — |
| Hitmonlee (106) | Chute Alto | `hi-jump-kick` | 0,9 → 0,65 | 0,35 → 0,25 |
| Hitmonlee (106) | Chute Giratório | `rolling-kick-front` | 0,7 → 0,5 | 0,25 → 0,15 |
| Hitmonlee (106) | Chute Giratório | `rolling-kick-back` | 0,7 → 0,5 | 0,25 → 0,15 |
| Hitmonlee (106) | Chute Elástico | `stretch-kick-l` | 0,5 → 0,35 | 0,2 → 0,15 |
| Hitmonlee (106) | Chute Elástico | `stretch-kick-r` | 0,45 → 0,3 | 0,2 → 0,15 |
| Hitmonlee (106) | Chute Elástico | `stretch-kick-c` | 0,6 → 0,4 | 0,2 → 0,15 |
| Hitmonlee (106) | Rasteira | `low-kick-sweep` | 0,6 → 0,4 | — |
| Onix (95) | Pedras Furtivas | `stealth-rock` | 0,6 → 0,4 | — |
| Onix (95) | Constrição | `bind` | 0,9 → 0,65 | — |
| Onix (95) | Deslize de Pedras | `rock-slide` | 0,75 → 0,5 | — |
| Onix (95) | Fenda Sísmica | `fault-line-cracks` | 0,8 → 0,55 | — |
| Onix (95) | Fenda Sísmica | `fault-line-dig` | 2,5 → 1,75 | 0,6 → 0,4 |
| Machamp (68) | Golpe Cruzado | `cross-chop` | 0,7 → 0,5 | — |
| Machamp (68) | Quatro Braços | `four-arms-jab` | 0,5 → 0,35 | — |
| Machamp (68) | Submissão | `four-arms-grab` | 0,5 → 0,35 | — |
| Machamp (68) | Arremesso Sísmico | `seismic-toss-pull` | 0,8 → 0,55 | — |
| Machamp (68) | Arremesso Sísmico | `seismic-toss-slam` | 0,8 → 0,55 | — |
| Machamp (68) | Mil Punhos | `thousand-fists-spin` | 0,9 → 0,65 | — |
| Machamp (68) | Mil Punhos | `thousand-fists-marks` | 0,9 → 0,65 | — |

### Agatha

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Gengar (94) | Soco Sombrio | `shadow-punch` | 0,55 → 0,4 | — |
| Gengar (94) | Raio Confuso | `confuse-ray` | 0,55 → 0,4 | — |
| Gengar (94) | Tóxico | `toxic` | 0,55 → 0,4 | — |
| Gengar (94) | Duplicata | `double-team` | 0,7 → 0,5 | 0,25 → 0,15 |
| Golbat (42) | Supersônico | `supersonic` | 0,6 → 0,4 | 0,25 → 0,15 |
| Golbat (42) | Rasante | `swoop-pass` | 0,6 → 0,4 | — |
| Golbat (42) | Presa Venenosa | `poison-fang` | 0,45 → 0,3 | — |
| Golbat (42) | Revoada | `zubat-swarm` | 0,6 → 0,4 | — |
| Haunter (93) | Sombra Noturna | `night-shade-hit` | 0,7 → 0,5 | — |
| Haunter (93) | Lambida | `lick` | 0,45 → 0,3 | 0,2 → 0,15 |
| Haunter (93) | Hipnose | `hypnosis` | 0,8 → 0,55 | — |
| Haunter (93) | Olhar Malicioso | `mean-look` | 1 → 0,7 | — |
| Arbok (24) | Olhar Paralisante | `glare` | 0,6 → 0,4 | 0,25 → 0,15 |
| Arbok (24) | Bote | `strike-lunge` | 0,45 → 0,3 | — |
| Arbok (24) | Enrolar | `wrap` | 0,9 → 0,65 | — |
| Arbok (24) | Lixo Tóxico | `gunk-shot` | 0,8 → 0,55 | — |
| Arbok (24) | Troca de Pele | `shed-skin-burst` | 1,2 → 0,85 | — |
| Arbok (24) | Troca de Pele | `shed-skin-flee` | 0,6 → 0,4 | — |
| Gengar (94) | Bola Sombria | `shadow-ball` | 0,75 → 0,5 | — |
| Gengar (94) | Bomba de Lodo | `sludge-bomb` | 0,75 → 0,5 | — |
| Gengar (94) | Hipnose | `hypnosis` | 0,8 → 0,55 | — |
| Gengar (94) | Comedor de Sonhos | `dream-eater-bite` | 0,6 → 0,4 | — |
| Gengar (94) | Soco Sombrio | `shadow-punch` | 0,55 → 0,4 | — |
| Gengar (94) | Desfile Fantasma | `phantom-parade` | 0,7 → 0,5 | — |

### Lance

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Gyarados (130) | Hiper-raio | `hyper-beam` | 1,1 → 0,75 | 0,4 → 0,3 |
| Gyarados (130) | Fúria do Dragão | `dragon-rage` | 0,6 → 0,4 | — |
| Gyarados (130) | Tornado | `twister` | 1 → 0,7 | — |
| Gyarados (130) | Mordida | `bite` | 0,5 → 0,35 | — |
| Gyarados (130) | Furacão | `hurricane` | 0,8 → 0,55 | — |
| Dragonair (148) | Onda de Trovão | `thunder-wave` | 0,65 → 0,45 | — |
| Dragonair (148) | Pancada de Cauda | `tail-slam` | 0,6 → 0,4 | 0,25 → 0,15 |
| Dragonair (148) | Fúria do Dragão | `dragon-rage` | 0,6 → 0,4 | — |
| Dragonair (148) | Hiper-raio em Varredura | `hyper-beam-sweep` | 1 → 0,7 | 0,3 → 0,2 |
| Dragonair (148) | Cauda Aquática | `aqua-tail-leap` | 0,8 → 0,55 | 0,35 → 0,25 |
| Dragonair (148) | Cauda Aquática | `aqua-tail-splash` | 0,45 → 0,3 | — |
| Dragonair (148) | Tornado | `twister` | 1 → 0,7 | — |
| Dragonair (148) | Hiper-raio Duplo | `hyper-beam-twin-1` | 0,9 → 0,65 | 0,35 → 0,25 |
| Dragonair (148) | Hiper-raio Duplo | `hyper-beam-twin-2` | 0,7 → 0,5 | 0,25 → 0,15 |
| Dragonair (148) | Ultraje | `outrage-1` | 0,5 → 0,35 | — |
| Dragonair (148) | Ultraje | `outrage-2` | 0,45 → 0,3 | — |
| Dragonair (148) | Ultraje | `outrage-3` | 0,45 → 0,3 | — |
| Aerodactyl (142) | Mergulho | `sky-dive` | 1 → 0,7 | 0,4 → 0,3 |
| Aerodactyl (142) | Poder Ancestral | `ancient-power` | 0,9 → 0,65 | — |
| Aerodactyl (142) | Deslize de Pedras | `rock-slide` | 0,75 → 0,5 | — |
| Aerodactyl (142) | Ataque de Asa | `wing-attack` | 0,55 → 0,4 | — |
| Aerodactyl (142) | Hiper-raio Aéreo | `sky-beam` | 1 → 0,7 | 0,35 → 0,25 |
| Dragonite (149) | Ultraje | `outrage-1` | 0,5 → 0,35 | — |
| Dragonite (149) | Ultraje | `outrage-2` | 0,45 → 0,3 | — |
| Dragonite (149) | Ultraje | `outrage-3` | 0,45 → 0,3 | — |
| Dragonite (149) | Ultraje | `outrage-4` | 0,45 → 0,3 | — |
| Dragonite (149) | Hiper-raio Triplo | `hyper-beam-triple` | 1,15 → 0,8 | — |
| Dragonite (149) | Trovão | `thunder` | 0,65 → 0,45 | — |
| Dragonite (149) | Meteoro do Dragão | `draco-meteor` | 0,9 → 0,65 | — |
| Dragonite (149) | Velocidade Extrema | `extreme-speed` | 0,6 → 0,4 | — |

### Lorelei

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Evento da câmara | Maré Polar | `arena` | 1,7 → 1,2 | — |

### Bruno

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Evento da câmara | Punho Sísmico | `arena` | 1,4 → 1 | — |

### Agatha

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Evento da câmara | Cortejo das Almas | `arena` | 2 → 1,4 | — |

### Lance

| Pokémon (dex) | Ataque | `id` | Aviso (s) | Trava da mira `lock` (s) |
|---|---|---|---|---|
| Evento da câmara | Ira dos Céus | `arena` | 1,6 → 1,1 | — |

## Passos

1. Dados (`elite_four.json`, `league_halls.json`) e piso padrão em `scripts/gyms.gd`.
2. Sincronia da mira travada (`gym_mon.gd`, `elite_bruno.gdshaderinc`, `elite_lance.gdshaderinc`).
3. Checks `tools/check_elite_four_*.gd` atualizados (piso 0,3 e tempos derivados dos novos avisos).

## Critérios de aceite

- [x] Todo ataque da Elite 4 que causa dano avisa por menos tempo (tabela acima).
- [x] Números nos dados; o código só guarda o piso padrão.
- [x] Aviso, dano e desenho continuam no mesmo relógio (os shaders usam `tele` e `lock_t` do perigo).
- [x] Checks passam: suíte inteira (317) sem falhas; `check_gacha_iv_t9` só falhou em paralelo e passou em série.
- [ ] O dono joga e aprova o tempo de reação.

Sem medição de estresse: nada de sistema em massa nem VFX novo.

## O que só dá para julgar jogando

Nada foi jogado nem capturado em tela nesta fatia.

- Os golpes de **0,3 s** (Mach, Soco de Gelo, Fúria, Presa Venenosa, Lambida, Bote): é menos que o tempo de reação
  somado ao de sair da área; talvez só dê para escapar antecipando o ritmo. Se ficar injusto, o primeiro ajuste é
  `tele_min` e o `tele` desses golpes.
- Áreas grandes, como o Zero Absoluto (0,9 s) e os anéis e ondas: se ainda há tempo de chegar à saída.
- Se o desenho do aviso continua legível tão curto (piscadas, contagem, números do Desfile Fantasma).
- O ritmo dos combos sem sobreposição e o do Chute Giratório.
- Os eventos de câmara, que também encurtaram: para voltar, basta restaurar os quatro `warn_s`
  (1,7 · 1,4 · 2,0 · 1,6).
