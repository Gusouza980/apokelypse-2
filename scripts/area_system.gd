class_name AreaSystem
extends Node2D

## Golpes de área do jogador (plano docs/plans/2026-11-30-golpes-agua-planta.md, T2), kinds
## `melee`, `beam`, `aura`, `dash`, `jet`, `charge` e `vortex`, de qualquer tipo que não seja fogo.
## Regras de js/systems/combat.js (meleeStrike, aquaCutter, beam, aura, dash, jet/jetStrike,
## chargeUp e o tique 'charge', vortex e o tique 'vortex') e js/systems/combat-grass.js
## (vineWhip, trailblaze). Elétrico e Normal (plano golpes-eletrico-normal, T1): `chain`, `stun`
## (Onda de Trovão), `spin` e as regras de js/systems/combat-normal.js (combo da Investida, fileira e
## empurrão do Hiper-raio). Golpes instantâneos acertam na hora; os que duram (jato, carga,
## redemoinho) vivem em arrays pequenos. Um _draw provisório mostra cada golpe (o visual por golpe
## entra no T3/T4). Um por mundo, criado sob demanda no grupo "world".

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const FightFx := preload("res://scripts/fight_fx.gd")
const RockFx := preload("res://scripts/rock_fx.gd")
const DragonFx := preload("res://scripts/dragon_fx.gd")
const FairyFx := preload("res://scripts/fairy_fx.gd")
const SteelFx := preload("res://scripts/steel_fx.gd")
const DarkFx := preload("res://scripts/dark_fx.gd")
const GhostFx := preload("res://scripts/ghost_fx.gd")
const IceFx := preload("res://scripts/ice_fx.gd")
## Água (T3) e Planta (T4) têm visual próprio no FireFx; os outros tipos usam as marcas
## provisórias do _draw.
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros
const CAP := 128 ## golpes que duram, vivos ao mesmo tempo (minas e poças chegam a dezenas; plano golpes-psiquico-veneno, T2)
const MARKS := 64 ## desenhos curtos
const WALL_STEP := 8.0 ## o raio e o avanço param na primeira parede, testada a cada 8 px (web)
const BODY_R := 12.0 ## raio do corpo do jogador (charmander.gd BODY_R)
const JET_LEAD := 14.0 ## jetMouth: a boca fica a r + 14 px à frente
const BEAM_LEAD := 4.0 ## raio: começa no focinho (r + 4 px); com r + 14 sobrava um vão no Squirtle
const DASH_WIDTH := 34.0 ## dash: largura padrão (wid || 34)
const DASH_INVULN := 0.3
const SOLAR_TICK := 0.12 ## Raio Solar: depois da carga, acerta a cada 0,12 s
const SOLAR_MUL := 0.45 ## e cada tique vale 45%
const CHARGE_DEFAULT := 0.75
const VORTEX_TICK := 0.4 ## o redemoinho fere a cada 0,4 s
const VORTEX_GRAB := 1.4 ## e puxa quem está a até 1,4 × o raio
const VORTEX_KEEP := 2 ## no máximo 2 redemoinhos por jogador (vortex: slice(0, len − 2))
const VORTEX_REACH := 300.0 ## reach() do vortex
const HEAVY_PULL := 0.25 ## chefe é puxado com 25% da força
const VINE_SPREAD := 6.0 ## vineWhip: os dois cipós abrem 6 px
const VINE_FRONT := 6.0 ## desenho do cipó: sai 6 px à frente do centro (borda da frente do corpo)
const VINE_SIDE := 9.0 ## e 9 px para cada lado (lados do bulbo)
const TRAIL_DIST := 175.0 ## trailblaze: m.dist || 175
const TRAIL_PATH_MUL := 0.8 ## trailblaze: quem é atropelado leva 80%
const CHAIN_REACH := 280.0 ## reach() do chain: primeiro alvo a até 280 px
const CHAIN_FALL := 0.85 ## cada salto vale 85% do anterior
const CHAIN_MAX := 32 ## saltos guardados por lançamento (o web tem 4–8)
const WAVE_ARC := 0.72 ## thunderWave: leque de 0,72 rad
const BOSS_STUN := 0.35 ## chefe paralisa 35% do tempo
const SPIN_GAP := 0.13 ## spin: um giro a cada 0,13 s (m.gap)
const SPIN_TURN := 2.2 ## e o corte gira 2,2 rad por giro
const SPIN_ARC := 3.6
const COMBO_DMG := 1.8 ## tackle: o golpe do combo dá ×1,8
const COMBO_ARC := 1.2 ## com arco ×1,2
const LINE_PICK := 0.2 ## bestLine: a fileira é escolhida nos últimos 0,2 s da carga
const LINE_ANGLES := 16
const LINE_NEAREST := 10
## part: knock 120 px/s para o lado, que o web amortece por 0,0015^dt; o deslocamento total é
## 120 / ln(1/0,0015) ≈ 18,5 px. Aqui ele é aplicado de uma vez (o port ainda não tem empurrão).
const PART_SHOVE := 120.0 / 6.5023
const BOLT_MARGIN := 8.0 ## fx_electric.gdshader MARGIN
const PULSE_PAD := 16.0 ## fx_electric.gdshader PULSE_PAD: folga para o tremor dos arcos e o contorno
## Normais: folgas de fx_normal.gdshader (SHELL_PAD, SLASH_PAD).
const NORMAL_SHELL_PAD := 8.0
const NORMAL_SLASH_PAD := 6.0
const NORMAL_CHARGE_PX := 120.0 ## partículas a até 44 px do orbe
const STREAK_EVERY := 22.0 ## dash: um traço a cada 22 px do caminho
const BEAM_SNAP := PI / 16.0 ## drawBeam gira o desenho em passos de π/16
## Visual próprio do Godot (T3b, seção 8 do plano): raio que cai de verdade, faíscas em lote.
const SPARK_HOT := Color(1.0, 0.82, 0.2) ## cor a que a faísca esfria
const STRIKE_LIFE := 0.42
const STRIKE_GAP := 0.06 ## cada salto do Relâmpago cai 0,06 s depois do anterior (só o desenho)
const DISCHARGE_ARCS := 4 ## Descarga: arcos até no máximo 4 atingidos (medido: 6 + 3 pesavam)
const DISCHARGE_LOOSE := 2 ## e 2 arcos soltos no ar
## Poses do jogador (charmander.gd: POSE_*).
enum PoseKind { NONE, LUNGE, HOP, RECOIL, SPIN }
const ZONE_TWIN := 7 ## _zone_look: segundo impacto do Megasoco (desenho do Lutador, fight_fx.gd)
const PEND := 32 ## efeitos atrasados (faíscas dos saltos, aterrissagem da Pancada)
enum { PEND_SPARKS, PEND_SLAM, PEND_MELEE, PEND_SHOCK, PEND_BITE, PEND_BOOM, PEND_PULL, PEND_STOMP, PEND_BRAVE, PEND_REDASH, PEND_WELL, PEND_DIG, PEND_TWIN, PEND_MACH, PEND_CRACK, PEND_CAGE, PEND_WRECK, PEND_SHARD, PEND_TAIL, PEND_ECHO, PEND_ROLL, PEND_BACK }
## Normais (T3b): corpo, poeira, detritos e marcas no chão.
const DUST := Color(0.77, 0.73, 0.66)
## Água (T2 de visual-agua-planta-fogo).
const WATER := Color(0.42, 0.68, 1.0)
const WHIRL_BUBBLE := Color(0.62, 0.84, 1.0)
## Borda do redemoinho em relação ao alcance de ferir, e a razão entre o raio vertical e o horizontal da elipse
## (o quad do chão é 2,2 × 1,3 do alcance; shaders/fx_water.gdshader, modos 5 e 6).
const WHIRL_RIM := 0.99
const WHIRL_FLAT := 0.59
## Planta (T3 de visual-agua-planta-fogo).
const LEAF := Color(0.36, 0.7, 0.28)
const LIFE := Color(0.6, 1.0, 0.5)
const CLOD := Color(0.42, 0.3, 0.18)
const SUN_COLUMN := 140.0 ## altura da coluna de sol da carga do Raio Solar
const DRAIN_MOTES := 2 ## Gigadreno: partículas de vida por atingido (até 4 atingidos)
const MIST := Color(0.78, 0.9, 1.0)
const DUST_RED := Color(0.8, 0.5, 0.42)
const DEBRIS := Color(0.45, 0.4, 0.36)
const HYPER := Color(1.0, 0.6, 0.2)
const SLAM_HOP := 16.0 ## px que o Pokémon sobe na Pancada
const SLAM_AIR := 0.24 ## s no ar: a aterrissagem (rachadura, poeira, tremor) vem depois disso

enum { JET, CHARGE, VORTEX, SPIN, PULSE, METEOR, MINE, PATCH, ORBIT, FOG, ECHO, ZONE, FUTURE, SPIKE, STING, SWEEP, QUAKE, STUNZONE, GHOST, DECOY, VINE, CUT, WIND, VACUUM, EMBER, RAIL, BED, STICK, BASH, SHOCK, LEAP,
	HAZE, TORCH, THROW, WISP } ## Fogo: ar em chamas, tocha, tocha lançada, fogo-fátuo
## Aço (plano golpes-aco, T3; js/systems/combat-steel.js): trilho do Canhão, canteiro dos Espinhos, bomba grudada e 2ª cabeçada.
const RAIL_SCAN := 0.1 ## o trilho imanta quem cruza a cada 0,1 s (uma vez por inimigo)
const RAIL_PAD := 28.0 ## e procura até 28 px além da largura
const BED_TICK := 0.5 ## canteiro: fere a cada 0,5 s
const BED_R := 0.7 ## com 70% do raio da mina
const BED_DMG := 0.25 ## e 25% do dano
const STICK_PULL := 160.0 ## bomba grudada: puxa 160 px/s
const BASH_AT := 0.16 ## 2ª cabeçada: 0,16 s depois
const CRUSH_PULL := 80.0 ## Soco Meteoro evoluído: puxa os marcados a até 80 px
const CRUSH_WAVE := 0.5 ## e a 2ª onda dá 50%
var _thief_stk := 0 ## Ladrão Espectral: acúmulos vivos (cada um soma 15% ao dano) e o tempo até acabarem
var _thief_t := 0.0
var _punch_extra := 0 ## Soco Bala: socos a mais por causa da marcha, no último lançamento
const XSLASH_R := 1.25 ## Talho Noturno evoluído: o corte em cruz da última volta
const XSLASH_MUL := 0.5
const LEAP_AT := 0.2 ## Mordida evoluída: a segunda mordida vem 0,2 s depois
const LEAP_R := 0.6 ## no 0,6 do raio
const VORTEX_END_R := 1.15 ## Vento Sinistro evoluído: o estouro final
const VORTEX_END_BASE := 2.2
const VORTEX_END_PER := 0.28
const THIEF_STACK := 0.15 ## Ladrão Espectral: +15% de dano por acúmulo (combat.js THIEF_STACK)
const SHOCK_AT := 0.25 ## Corpo Pesado evoluído: a onda de choque vem 0,25 s depois
const SHOCK_MUL := 0.5 ## com 50% do dano
const SHOCK_R := 1.6 ## num anel até 1,6 × o raio
const SLAM_MUL := 1.45 ## Girobola evoluída: a última volta ×1,45
const SLAM_R := 1.2 ## com raio ×1,2
const SLAM_KNOCK := 160.0 ## empurra 160 (as outras voltas empurram 40)
const GYRO_KNOCK := 40.0
## Regras de Veneno (js/systems/combat-poison.js; plano golpes-psiquico-veneno, T4):
const SPIKE_FLY := 0.25 ## Espinhos Tóxicos: voam 0,25 s até 70–130 px à frente, em leque de 1,1 rad
const SPIKE_FAN := 1.1
const SPIKE_JIT := 0.08
const SPIKE_NEAR := 70.0
const SPIKE_FAR := 130.0
const SPIKE_BACK := 20.0 ## parede: recua de 20 em 20 px
const SPIKE_SCAN := 0.1 ## procuram quem pisa a cada 0,1 s
const SPIKE_REHIT := 0.8 ## o mesmo inimigo, de novo só depois de 0,8 s
const SPIKE_KEEP := 12 ## no máximo 12 + 2n por golpe
const SPIKE_ARC := 26.0
## Regras Psíquicas (js/systems/combat-psychic.js; plano golpes-psiquico-veneno, T3):
const FOCUS_ARC := 1.05 ## Psicorraio: mira o mais confuso a até ±1,05 rad da mira
const MIST_FIRST := 0.25 ## Bola de Névoa: a névoa fere em 0,25 s e depois a cada 0,5 s
const MIST_EVERY := 0.5
const MIST_CONF_BELOW := 4 ## e só confunde quem tem menos de 4
const MIST_CAP := 6
const FUTURE_REACH := 340.0
const FUTURE_GAP := 0.25
const FUTURE_SPEED_CAP := 240.0
const BLINK_TRIES: Array[float] = [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0]
const BLINK_STILL := 25.0 ## parado (velocidade < 25): foge do grupo a até 220 px
const BLINK_AWAY := 220.0
const BLINK_INVULN := 0.35
const ECHO_CAP := 4
const ECHO_PULL := 0.8 ## o eco puxa 80% da distância (mín. 8 px do centro)
const ECHO_GAP := 8.0
const ZONE_EVERY := 0.4 ## Sala Invertida: a cada 0,4 s; põe confusão a cada 0,8 s
const ZONE_HOLD := 0.6
const ZONE_SLOW_DUR := 0.8
const ZONE_CAP := 3
const ZONE_SPOT := 220.0 ## nasce no grupo mais denso a até 220 px
const TUG_BOSS := 0.2
## Visual Psíquico (T3): motas na cor da paleta de shaders/psychic_common.gdshaderinc.
const PSY := Color(0.94, 0.46, 0.78)
const SLUDGE := Color(0.71, 0.36, 0.84) ## Veneno (T4), paleta de shaders/poison_common.gdshaderinc
const ACID := Color(0.61, 0.89, 0.23)
const PSY_PALE := Color(1.0, 0.77, 0.93)
const FALL_TOP := 120.0 ## igual a fx_psychic.gdshader FALL_TOP
const EYE_LIFT := 44.0
## Kinds do plano golpes-psiquico-veneno (T2), regras de js/systems/combat.js:
const PULSE_LIFE := 0.62 ## pulse: o anel abre em 0,62 s (pulseGrow) e acerta cada um uma vez
const EMBER_TICK := 0.3 ## Sopro evoluído: a brasa fere a cada 0,3 s
const EMBER_R := 24.0
const EMBER_DMG := 0.4 ## do dano da baforada
const EMBER_CAP := 24
const KNOCK_DECAY := 6.5023 ## empurrão do web: v amortecido por 0,0015^dt soma v / ln(1/0,0015) px
const METEOR_REACH := 340.0 ## reach() do meteor
const METEOR_GAP := 0.09 ## cada meteoro cai 0,09 s depois do anterior
const METEOR_FALL := 0.5
const FLASH_MUL := 3.0 ## Brilho Deslumbrante: o clarão bate ×3 (combat-fairy.js dazzlingGleam)
const VOICE_GAP := 0.18 ## Voz Desarmante: intervalo entre os anéis
const BOWL_FLY := 100.0 ## Quebra Espiritual: voo do inimigo lançado (px)
const BOWL_PUNCH := 0.4 ## e o soco final leva 40% do dano
const LOCK_BOSS := 0.35 ## Fechadura de Fada: chefes ficam presos 35% do tempo
const ROLL_SPEED := 320.0 ## nuvem rolando da Brincadeira evoluída
const ROLL_REACH := 150.0
const ROLL_DMG := 0.8
const DAZZLE_STUN := 0.5 ## clarão evoluído: atordoa 0,5 s quem está com Fraqueza máxima
const DAZZLE_GAP := 3.0 ## e no máximo uma vez a cada 3 s por inimigo
const DAZZLE_MEM := 16 ## inimigos lembrados pelo limite de 3 s
const SHARD_SPEED := 340.0 ## lascas da lua (combat-fairy.js moonImpact)
const SHARD_LIFE := 0.38
const SHARD_DMG := 0.4
const LOCK_PULL_R := 1.6 ## Fechadura evoluída: puxa num raio 1,6× maior
const LOCK_PULL_K := 0.65 ## até 65% da distância (chefes ×0,25)
const BACK_AFTER := 0.15 ## Quebra evoluída: volta 0,15 s depois
const MINE_ARM := 0.35 ## a mina arma em 0,35 s
const MINE_TRIGGER := 14.0 ## e dispara com um inimigo a até 14 px
const MINE_LIFE := 7.0
const MINE_EXPIRE_MUL := 0.5 ## ao acabar sem ser pisada, estoura com 50%
const PATCH_TICK := 0.5 ## a poça fere a cada 0,5 s
const PATCH_LIFE := 3.0
const PATCH_CAP := 18 ## poças por jogador (Veneno: 30)
const PATCH_CAP_POISON := 30
const ORBIT_REHIT_MIN := 0.12 ## o orbe acerta o mesmo alvo de novo depois de máx(0,12; cd)
const ORB_RING := 32 ## alvos lembrados por órbita

static var _inst: AreaSystem

# Golpes que duram.
var count := 0
var kind := PackedInt32Array()
var at := PackedVector2Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var tick := PackedFloat32Array()
var every := PackedFloat32Array()
var power := PackedFloat32Array()
var reach := PackedFloat32Array()
var width := PackedFloat32Array()
var pull := PackedFloat32Array()
var firing := PackedInt32Array()
var slot := PackedInt32Array()
var tint := PackedColorArray()
## CHARGE com bestLine: mira fixada (NAN = ainda não escolheu).
var fix_aim := PackedFloat32Array()
## Fantasmas (Últimos Respeitos): velocidade e tempo até procurar de novo; os bonecos usam `firing` como a vaga da isca.
var ghost_vel := PackedVector2Array()
var ghost_scan := PackedFloat32Array()
## Chicote de Vinha evoluído: quem cada cipó já acertou e quem foi arrastado, por número do açoite (`firing`).
var _vines: Dictionary = {}
var _vine_serial := 0
## Quantas pisadas cada golpe de Pataleta já deu (a 3ª bate mais).
var _beats: Dictionary = {}
## Espinhos evoluídos: minas já marcadas em cada cadeia (anel de grupos; golpes-terra T3).
const SPIKE_CHAINS := 16
var _chain_n := PackedInt32Array()
var _chain_next := 0
## Corrida Perfurante: quantos tiques cada alvo já levou da broca (anel fixo por unidade).
const DRILL_MEM := 8
var _drill_ref := PackedInt32Array()
var _drill_n := PackedInt32Array()
var _drill_best := PackedInt32Array() ## os primeiros do jato neste tique
var _drill_along := PackedFloat32Array()
var _lure_horde: HordeSystem

# Desenhos curtos (provisórios): tipo de forma, de, até, raio/largura, ângulo/arco, idade, vida.
enum { M_ARC, M_LINE, M_RING }
var mark_n := 0
var mark_kind := PackedInt32Array()
var mark_a := PackedVector2Array()
var mark_b := PackedVector2Array()
var mark_r := PackedFloat32Array()
var mark_ang := PackedFloat32Array()
var mark_arc := PackedFloat32Array()
var mark_age := PackedFloat32Array()
var mark_life := PackedFloat32Array()
var mark_col := PackedColorArray()

var _names: Array[String] = []
var _tints := PackedColorArray() ## cor do último lançamento de cada golpe (golpes rápidos na fila)
var _moves: Array[Dictionary] = []
var _slot_of: Dictionary = {}
var _foes := PackedInt32Array()
var _prof := PackedInt32Array() ## perfil de estados (Combat.profile) por golpe
# Órbita: alvos acertados (ref, hora) por entrada que dura; trilha: última poça por golpe.
var _orb_ref := PackedInt32Array()
var _orb_t := PackedFloat32Array()
var _last_patch := PackedInt32Array() ## índice da última poça do golpe (-1 = nenhuma)
var _struck := PackedInt32Array() ## Extrassensorial: quem levou o empurrão
# Perfis derivados (Psíquico, T3): névoa com e sem confusão, golpe do futuro sem confusão, zona.
var _prof_alt := PackedInt32Array() ## por golpe: perfil sem confusão (−1 = igual ao normal)
var _prof_one := PackedInt32Array() ## por golpe: perfil com 1 de confusão
var _mist_prof1 := -1
var _mist_prof0 := -1
var _melee_hits := 0 ## golpes que _melee acertou na última chamada (Soco Crescente)
var _feed := PackedInt32Array() ## Soco Crescente: socos que acertaram desde o último acúmulo dado ao potenciador
var _combo := PackedInt32Array() ## por golpe: toques desde o último golpe de combo
var _done := PackedInt32Array() ## chain: alvos já atingidos neste lançamento
var _near_d := PackedFloat32Array() ## bestLine: distância de cada candidato
var _cands := PackedFloat32Array()
var _arc_to := PackedVector2Array() ## Descarga: onde estavam os atingidos
# Faíscas que esperam o raio cair (visual): tempo, lugar, chão.
var _pend_n := 0
var _clock_fx := 0.0 ## relógio só do visual (varia o desenho entre lançamentos)
var _pend_t := PackedFloat32Array()
var _pend_at := PackedVector2Array()
var _pend_floor := PackedFloat32Array()
var _pend_kind := PackedInt32Array() ## PEND_SPARKS, PEND_SLAM
var _pend_par := PackedFloat32Array() ## Pancada: 1 = Revancha vermelha; golpe rápido: o slot
## Golpe rápido (PEND_MELEE): `_pend_at` = (dano, passo); `_pend_floor` sem uso. Placaje (PEND_SHOCK): lugar da onda e
## dano em `_pend_floor`. Superdente (PEND_BITE): dano em `_pend_floor` e o alvo em `_pend_ref`. Explosão (PEND_BOOM):
## dano em `_pend_floor`. Nos três, o slot em `_pend_par`.
var _pend_ref := PackedInt32Array()
## Explosão evoluída: onde caiu quem morreu neste passo do anel.
var _chain_at := PackedVector2Array()
var _player: Node2D
var _map: Node


## Uma área só de `owner` (companheiro): os efeitos que duram (órbitas, minas, redemoinhos) seguem quem lançou, o que o
## sistema do mundo, preso ao jogador, não consegue com dois lançadores. Fica como filho do mundo.
## Regras de evolução de Psíquico e Veneno (plano 2026-12-04-ataques-erros-e-evolucao, T6).
const ORB_MAX := 16 ## orbes do Poder Armazenado que podem estar estourados ao mesmo tempo
const WIND_LOOK := 30.0 ## folga da busca do muro de vento (web: +30)
const RECOIL_AT := Vector2(-10.0, -46.0) ## número do recuo do Pássaro Bravo, sobre a cabeça
const RECOIL_COLOR := Color(0.56, 0.72, 1.0)
const PLAYER_R := 12.0 ## corpo do jogador (o puxão do Extrassensorial para antes dele)
var _prof_evo := PackedInt32Array() ## variante psíquica do golpe sem confusão e com a Colheita da evolução
var _orb_back: Dictionary = {} ## slot -> PackedFloat32Array: quando cada orbe estourado volta (relógio _clock_fx)
var _child_of: Dictionary = {} ## slot do golpe -> golpe derivado (poça)
var _burst_foes := PackedInt32Array()
## Dragão (plano golpes-dragao, T2): alvos da mira `prey` e candidatos do grupo mais denso (buffers reutilizados).
const DENSE_MAX := 256
var _prey_out := PackedInt32Array()
var _dense_pos := PackedVector2Array()
var _dense_spots := PackedVector2Array()
var _fork_key := PackedFloat64Array()
var _dart_skip := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0]) ## alvos das Dracoflechas em voo (buffer reutilizado)
var _dazzle_ref := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]) ## Brilho evoluído: quem foi atordoado e quando
var _dazzle_at := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _dazzle_next := 0
var _swell := 0 ## P3: anéis da Voz que incham a nuvem da Brincadeira (e quanto tempo falta)
var _swell_t := 0.0
var _echo_hits: Dictionary = {} ## Voz evoluída: anéis que cada inimigo recebeu neste lançamento
var _pounce_ready := 0.0
## Fogo (plano 2026-12-09-fogo-no-sistema-comum): vistas que só desenham, filhas de quem lança.
const FLAME_JET := preload("res://scripts/flame_cone.gd")
const FIRE_SPIN := preload("res://scripts/fire_spin.gd")
const FIRE_ORB_R := 12.0 ## Giro de Fogo: cada orbe acerta um alvo a até 12 px
const FIRE_ORB_CD := 0.34 ## e espera 0,34 s × cd_mul
const FIRE_RING_BAND := 18.0 ## anel evoluído: fere a até ±18 px da borda
var _jet_view: Node2D
var _spin_view: Node2D
var _ring_next: Dictionary = {} ## anel do Giro evoluído: ref -> _clock_fx em que pode levar de novo
var _ring_prune := 0.0
## Giro de Fogo (combat-fire.js spinHold/holdTick): a chama que toca um alvo o arrasta junto por `hold` s e o solta com um
## empurrão para fora. Não prende chefes/pesados; 1,5 s entre agarres do mesmo alvo. Vagas fixas, sem alocação.
const FIRE_HOLD_MAX := 32
const FIRE_HOLD_GAP := 1.5
const FIRE_HOLD_FOLLOW := 14.0 ## 1/s: quão rápido o alvo alcança a chama
const FIRE_HOLD_TOSS := 8.0 ## px: empurrão para fora ao soltar
var _fh_ref := PackedInt32Array()
var _fh_end := PackedFloat32Array()
var _fh_slot := PackedInt32Array() ## índice `i` do golpe que segura
var _fh_orb := PackedInt32Array() ## orbe `o` que o leva; -1 = anel (ponto do anel mais perto do alvo)
var _fh_n := 0
var _hold_next: Dictionary = {} ## ref -> _clock_fx em que pode ser agarrado de novo
const FireTypeFx := preload("res://scripts/fire_type_fx.gd")
const FIRE_BODY := preload("res://scripts/fire_body.gd")
const FIRE_WISP := preload("res://scripts/fire_wisp.gd")
const OVERHEAT_FX := preload("res://scripts/overheat_fx.gd")
const FIRE_PATCH_TICK := 0.35 ## Roda de Fogo: a poça fere a cada 0,35 s
const FIRE_PATCH_MUL := 0.35 ## com 35% do dano
const FIRE_TORCH_TICK := 0.4 ## Soco de Fogo: a tocha queima em volta a cada 0,4 s
const FIRE_TORCH_DMG := 6.0 ## com 6 de dano fixo
const FIRE_TORCH_NAME := "Tocha"
const FIRE_PUNCH_ARC := 0.7 ## o soco pega ±0,7 rad
const FIRE_CONE_ARC := 0.45 ## a labareda do Superaquecimento, ±0,45 rad
const FIRE_TONGUE_CAP := 18 ## línguas de fogo por Superaquecimento evoluído (desenho)
const WISP_FIRST := 0.3 ## Fogo-fátuo (web: shotT inicial 0,3)
const WISP_RETRY := 0.15 ## sem alvo, tenta de novo em 0,15 s
const WISP_HOVER := 40.0 ## para de se aproximar a esta distância do alvo
const WISP_SIGHT := 260.0
const WISP_FADE := 0.25
const WISP_KICK := 0.18 ## desenho: o coice do disparo some em 0,18 s
const WISP_LIFT := 26.0 ## boca do fantasma (fire_wisp.gd LIFT)
const WISP_TINT := Color(0.45, 0.5, 1.0)
var _body_view: Node2D
var _heat_view: Node2D
var _wisp_views: Array[Node2D] = []
var _wisp_shots: Dictionary = {} ## slot -> rajada do Fogo-fátuo (a Brasa de quem lança no último lançamento)
var _wisp_serial := 0
var _nitro := 0 ## Ataque de Chamas: Nitro de quem lança e quanto tempo falta
var _nitro_t := 0.0
var _loop_p := PackedVector2Array() ## Roda de Fogo evoluída: caminho das poças e quando cada uma nasceu (_clock_fx)
var _loop_t := PackedFloat32Array()
var _loop_wait := 0.0
var _erupt_refs := PackedInt32Array() ## Erupção: os mais próximos e as distâncias ao quadrado
var _erupt_d := PackedFloat32Array() ## Garra evoluída: o bote só volta a sair depois deste instante (_clock_fx)


static func for_owner(tree: SceneTree, owner: Node2D) -> AreaSystem:
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var sys := AreaSystem.new()
	sys.name = "AreaSystem_%s" % owner.name
	world.add_child(sys)
	sys._player = owner
	return sys


static func of(tree: SceneTree) -> AreaSystem:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var sys := AreaSystem.new()
	sys.name = "AreaSystem"
	world.add_child(sys)
	_inst = sys
	return sys


func _init() -> void:
	kind.resize(CAP)
	at.resize(CAP)
	age.resize(CAP)
	life.resize(CAP)
	tick.resize(CAP)
	every.resize(CAP)
	power.resize(CAP)
	reach.resize(CAP)
	width.resize(CAP)
	pull.resize(CAP)
	firing.resize(CAP)
	slot.resize(CAP)
	tint.resize(CAP)
	fix_aim.resize(CAP)
	ghost_vel.resize(CAP)
	ghost_scan.resize(CAP)
	_struck.resize(Combat.MAX_REFS)
	_orb_ref.resize(CAP * ORB_RING)
	_orb_t.resize(CAP * ORB_RING)
	_done.resize(CHAIN_MAX)
	_near_d.resize(Combat.MAX_REFS)
	_cands.resize(LINE_ANGLES + LINE_NEAREST)
	_arc_to.resize(DISCHARGE_ARCS)
	_pend_t.resize(PEND)
	_pend_at.resize(PEND)
	_pend_floor.resize(PEND)
	_pend_kind.resize(PEND)
	_pend_par.resize(PEND)
	_pend_ref.resize(PEND)
	mark_kind.resize(MARKS)
	mark_a.resize(MARKS)
	mark_b.resize(MARKS)
	mark_r.resize(MARKS)
	mark_ang.resize(MARKS)
	mark_arc.resize(MARKS)
	mark_age.resize(MARKS)
	mark_life.resize(MARKS)
	mark_col.resize(MARKS)
	_foes.resize(Combat.MAX_REFS)
	_burst_foes.resize(Combat.MAX_REFS)
	_prey_out.resize(Combat.PREY_MAX)
	_dense_pos.resize(DENSE_MAX)
	_dense_spots.resize(Combat.PREY_MAX)
	_fork_key.resize(Combat.PREY_MAX)
	_vis.resize(CAP)
	_chain_n.resize(SPIKE_CHAINS)
	_drill_ref.resize(DRILL_MEM)
	_drill_ref.fill(Combat.NONE)
	_drill_n.resize(DRILL_MEM)
	_drill_best.resize(DRILL_MEM)
	_drill_along.resize(DRILL_MEM)


func _ready() -> void:
	z_index = 2
	# Raio Sinal (T3 do plano de erros): um item de canvas por raio ligado, com o shader do raio.
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = load("res://shaders/fx_signal_beam.gdshader") as Shader
	for b in BEAM_ITEMS:
		var ci := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(ci, get_canvas_item())
		RenderingServer.canvas_item_set_material(ci, _beam_mat.get_rid())
		RenderingServer.canvas_item_set_z_index(ci, 1)
		RenderingServer.canvas_item_set_visible(ci, false)
		_beam_ci.append(ci)
	# Aquecimento (como o FireFx): um quad de 1 px todo descartado (fim = 0) nos primeiros quadros,
	# para o GL compilar o shader do raio no carregamento e não no primeiro Raio Sinal.
	RenderingServer.canvas_item_add_rect(_beam_ci[0], Rect2(0.0, -0.5, 1.0, 1.0), Color(1.0, 0.0, 0.0, 1.0))
	RenderingServer.canvas_item_set_visible(_beam_ci[0], true)
	_make_actor_layer()
	WindHaze.warm(get_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Um companheiro que sai leva os bonecos dele: a isca tem de sair da horda junto.
		if is_instance_valid(_lure_horde):
			for i in count:
				if kind[i] == DECOY:
					_lure_horde.lure_remove(firing[i])
		for ci in _beam_ci:
			RenderingServer.free_rid(ci)
		_beam_ci.clear()


# ---------------------------------------------------------------- lançar

## Lança o golpe `move` do jogador `player`. `dmg` = dano final de um acerto (golpe × jogador).
func cast(move: Dictionary, player: Node2D, dmg: float, col: Color) -> void:
	_player = player
	var s := _slot(move)
	_tints[s] = col
	var aim := float(player.get("aim"))
	if _type(s) == "fire" and _fire_cast(s, aim, dmg, col):
		return
	match str(move.get("kind", "")):
		"melee":
			match str(move.get("id", "")):
				"megahorn":
					_horn(s, aim, dmg, col)
				"brick-break":
					_melee(s, aim, dmg, col)
					if _num(s, "wave", 0.0) > 0.0:
						_brick_wave(s, aim, dmg, col)
				"power-up-punch":
					_melee_hits = 0
					if _num(s, "surge", 0.0) > 0.0:
						_surge(s, aim, dmg, col)
					else:
						_melee(s, aim, dmg, col)
					_feed_buffs(s)
				"vine-whip":
					if _num(s, "arcVines", 0.0) > 0.0:
						_vine_arc(s, aim, dmg, col)
					else:
						_vine_whip(s, aim, dmg, col)
				"aqua-cutter":
					# Evoluído: corta também para trás.
					if _num(s, "both", 0.0) > 0.0:
						# Desenho: as duas lâminas saem num corte só, com um pulo curto em vez de duas estocadas.
						_aqua_both = true
						_melee(s, aim + PI, dmg, col)
						_melee(s, aim, dmg, col)
						_aqua_both = false
						_aqua_both_fx(_player.global_position, aim, _rad(s, 60.0))
					else:
						_melee(s, aim, dmg, col)
				_:
					if _num(s, "fang", 0.0) > 0.0:
						_super_fang(s, aim, dmg, col)
					elif _num(s, "giga", 0.0) > 0.0 and _grit_full():
						_giga(s, aim, dmg, col)
					elif _num(s, "combo", 0.0) > 0.0:
						_tackle(s, aim, dmg, col)
					else:
						if _num(s, "xchop", 0.0) > 0.0:
							_karate_cross(s, aim, dmg, col)
						# combat.js melee: `rapid` golpes, um a cada `rapidGap` s (Corte Venenoso, T4).
						var rapid := int(_num(s, "rapid", 0.0))
						# Par Lambida + Laço Espiritual: com o Laço equipado e alguém preso ao alcance, a lambida dá 3 chicotadas.
						if _id(s) == "lick" and rapid < 3 and has_move("spirit-shackle") and _any_slowed(_player.global_position, _rad(s, 60.0)):
							rapid = 3
						# Par Soco Bala + Troca de Marcha: com a marcha cheia, a rajada ganha um soco (o último é o que atordoa, na evolução).
						if _id(s) == "bullet-punch":
							_punch_extra = int(Balance.steel["punch_extra"]) if Combat.steel_marcha() >= int(Balance.steel["punch_marcha"]) else 0
							rapid += _punch_extra
						for k in range(1, rapid):
							_queue(PEND_MELEE, Vector2(dmg, float(k)), 0.0, float(k) * _num(s, "rapidGap", 0.13), float(s))
						# Cauda do Dragão (`rear`): o arco sai para trás, oposto à mira (combat.js meleeStrike).
						_melee(s, aim + (PI if _num(s, "rear", 0.0) > 0.0 else 0.0), dmg, col)
						# Brincadeira Brutal evoluída (`rollCloud`): depois do último golpe, a nuvem sai rolando para a frente.
						if _num(s, "rollCloud", 0.0) > 0.0:
							_queue(PEND_ROLL, Vector2(dmg, 0.0), 0.0, float(maxi(rapid, 1) - 1) * _num(s, "rapidGap", 0.13) + 0.05, float(s))
						if _num(s, "pounce", 0.0) > 0.0:
							_pounce(s, aim, dmg, col)
						if _num(s, "tailBack", 0.0) > 0.0:
							_queue(PEND_TAIL, Vector2.ZERO, dmg * _num(s, "tailBack", 0.0), 0.15, float(s))
		"beam":
			_beam(s, aim, dmg, col, false)
		"aura":
			if _num(s, "beat", 0.0) > 0.0:
				_bulldoze(s, dmg, col)
			else:
				_aura(s, dmg, col)
		"dash":
			if str(move.get("id", "")) == "mach-punch":
				_mach(s, aim, dmg, col)
			elif str(move.get("id", "")) == "trailblaze":
				_trailblaze(s, aim, dmg, col)
			elif _num(s, "windup", 0.0) > 0.0:
				_brave_brace(s, dmg)
			elif _num(s, "burrow", 0.0) > 0.0:
				_dig(s, aim, dmg, col)
			elif _num(s, "sureCrit", 0.0) > 0.0:
				_fly_dash(s, aim, dmg, col, _rad(s, 120.0))
				# Ás dos Ares evoluído (acrobata): gira no ar e investe outra vez.
				if _num(s, "redash", 0.0) > 0.0:
					_queue(PEND_REDASH, Vector2.ZERO, dmg, float(Balance.evo["redash_delay"]), float(s))
					_spin_fx(float(Balance.evo["redash_delay"]))
			else:
				if _num(s, "blink", 0.0) > 0.0:
					_blink(s, aim, dmg, col)
				else:
					_dash(s, aim, dmg, col)
				# Ataque Rápido evoluído: anda mais depressa por um tempo depois da investida.
				if _num(s, "extreme", 0.0) > 0.0 and _player.has_method("extreme_boost"):
					_player.call("extreme_boost")
		"gust":
			_gust(s, aim, dmg, col, move)
		"sting":
			_sting(s, aim, dmg, col)
		"sweep":
			_sweep(s, aim, dmg, col)
		"quake":
			_quake(s, aim, dmg, col)
		"jet":
			_jet(s, dmg, col)
		"charge":
			_charge(s, dmg, col)
		"vortex":
			if _num(s, "terrain", 0.0) > 0.0:
				_mist_terrain(s, aim, dmg, col)
			elif _num(s, "mindZone", 0.0) > 0.0:
				_mind_zone(s, aim, dmg, col)
			elif _num(s, "zone", 0.0) > 0.0:
				_sand_field(s, dmg, col)
			else:
				_vortex(s, aim, dmg, col)
		"chain":
			_chain(s, dmg, col)
		"stun":
			if str(move.get("id", "")) == "thunder-wave":
				_thunder_wave(s, aim, dmg, col)
			else:
				_stun_zone(s, dmg, col, move)
		"turret":
			if float(move.get("decoy", 0.0)) > 0.0:
				_substitute(s, aim, dmg, col)
			else:
				_summon_ghosts(s, aim, dmg, col)
		"spin":
			_spin(s, aim, dmg, col)
		"shove":
			_shove(s, dmg, col)
		"pulse":
			if _num(s, "windup", 0.0) > 0.0:
				# Explosão: aviso e só então o estouro, que custa vida.
				_queue(PEND_BOOM, _player.global_position, dmg, _num(s, "windup", 0.35), float(s))
			else:
				_pulse(s, dmg, col)
		"meteor":
			if _num(s, "future", 0.0) > 0.0:
				_future_sight(s, aim, dmg, col)
			elif _num(s, "line", 0.0) > 0.0:
				_arrows(s, aim, dmg)
			else:
				_meteors(s, aim, dmg, col)
		"mine":
			if _num(s, "carpet", 0.0) > 0.0:
				_spikes(s, aim, dmg, col)
			else:
				_mines(s, dmg, col)
		"trail":
			_trail_patch(s, dmg, col)
		"orbit":
			_orbit(s, dmg, col)


func _slot(move: Dictionary) -> int:
	var id := str(move.get("id", ""))
	if not _slot_of.has(id):
		_slot_of[id] = _names.size()
		_names.append(str(move.get("name", id)))
		_moves.append(move)
		_combo.append(0)
		_feed.append(0)
		_prof.append(-1)
		_last_patch.append(-1)
		_prof_alt.append(-1)
		_prof_one.append(-1)
		_prof_evo.append(-1)
		_tints.append(Color.WHITE)
	var s: int = _slot_of[id]
	_moves[s] = move ## o golpe pode ter subido de nível desde a última vez
	_prof[s] = Combat.profile(move) ## estados de tipo (plano golpes-psiquico-veneno, T1)
	if str(move.get("type", "")) == "psychic":
		# Variantes do mesmo golpe sem confusão e com 1 (Visão do Futuro, Sala Invertida; T3).
		var base := {"type": "psychic", "reap": move.get("reap", 0), "mindK": move.get("mindK", 1.0),
			"slow": move.get("slow", 0.0)}
		base["id"] = id + "#c0"
		base["conf"] = 0
		_prof_alt[s] = Combat.profile(base)
		base["id"] = id + "#c1"
		base["conf"] = 1
		_prof_one[s] = Combat.profile(base)
		# Evolução: a volta do pulso, o colapso da névoa, a batida da sala e o orbe que estoura gastam a Confusão.
		var reap := int(move.get("backReap", move.get("beatReap", move.get("burstReap", 0))))
		if float(move.get("mistCollapse", 0.0)) > 0.0:
			reap = int(Balance.evo["collapse_reap"])
		if reap > 0:
			base["id"] = id + "#evo"
			base["conf"] = 0
			base["reap"] = reap
			_prof_evo[s] = Combat.profile(base)
	return s


func _type(s: int) -> String:
	return str(_moves[s].get("type", ""))


func _id(s: int) -> String:
	return str(_moves[s].get("id", ""))


func _num(s: int, key: String, fallback: float) -> float:
	return float(_moves[s].get(key, fallback))


## Alcance, largura e tamanho do golpe do slot `s` com o fator de área do jogador (plano
## fator-de-area; js/systems/combat.js `rad`, `wid` e `sz`). Só no lançamento, nunca por entidade.
func _rad(s: int, fallback: float) -> float:
	return _num(s, "radius", fallback) * Combat.reach_of(_player, _moves[s])


func _wid(s: int, fallback: float) -> float:
	return _num(s, "width", fallback) * Combat.area_of(_player, _moves[s])


func _sz(s: int, fallback: float) -> float:
	return _num(s, "size", fallback) * Combat.area_of(_player, _moves[s])


# ---------------------------------------------------------------- instantâneos

## meleeStrike: arco de `arc` rad à frente, alcance `radius`. (aquaCutter é o mesmo no golpe base.)
func _melee(s: int, aim: float, dmg: float, col: Color, arc_mul: float = 1.0, step: int = 0, r_mul: float = 1.0, stun_s: float = 0.0) -> void:
	# Soco Bala evoluído (`punchStun`): o último soco da rajada atordoa por um instante (chefes não).
	if _num(s, "punchStun", 0.0) > 0.0 and step >= maxi(0, int(_num(s, "rapid", 0.0)) + _punch_extra - 1):
		stun_s = _num(s, "punchStun", 0.0)
	if _num(s, "crossFly", 0.0) > 0.0 and step >= maxi(0, int(_num(s, "rapid", 0.0)) - 1):
		_cross_fly(s, aim, dmg, col)
	# `side`: cada golpe do `rapid` sai deslocado para um lado (esquerda, direita, esquerda...).
	var side := _num(s, "side", 0.0)
	if side > 0.0:
		aim += side * (1.0 if step % 2 == 1 else -1.0)
	# Brincadeira Brutal (`scatter`): cada golpe da briga sai para um lado sorteado dentro do arco (combat.js melee).
	var scatter := _num(s, "scatter", 0.0)
	if scatter > 0.0 and _type(s) == "fairy":
		aim += Rng.combat.randf_range(-scatter, scatter)
	var r := _rad(s, 60.0) * r_mul
	if _swell > 0 and _id(s) == "play-rough":
		r *= 1.0 + float(Balance.fairy["voice_cloud_k"]) * float(_swell)
	var half := minf(_num(s, "arc", 1.2) * arc_mul, TAU) * 0.5
	var origin := _player.global_position
	if _num(s, "feathers", 0.0) > 0.0:
		_feathers(s, aim, dmg, col)
	# Só o desenho (T5 de golpes-lutador): o Quebra-Telha mostra a quebra do Vulnerável e o crítico em atordoado, lidos
	# antes do golpe (que os consome).
	var eat_fx := _num(s, "eat", 0.0) > 0.0
	var steel_fx := _type(s) == "steel" ## só o desenho (golpes-aco, T6): faísca de metal em cada acerto, atordoado do Soco Bala
	var dark_fx := _type(s) == "dark" ## só o desenho (golpes-sombrio, T6): presas ou sombra em cada acerto, escudo arrancado do Derrubar
	var strip_fx := dark_fx and _num(s, "strip", 0.0) > 0.0
	var ghost_fx := _type(s) == "ghost" ## só o desenho (golpes-fantasma, T6): baba da língua em cada acerto
	var horde: HordeSystem = Combat.horde() if strip_fx else null
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		if to.length_squared() > (r + Combat.radius(ref)) * (r + Combat.radius(ref)):
			continue
		if absf(angle_difference(aim, to.angle())) > half and to.length() > Combat.radius(ref):
			continue
		if eat_fx:
			_eat_fx(s, ref, origin + to)
		if dark_fx:
			# Só o desenho: o escudo é lido antes do golpe (que o arranca).
			var hi := horde.index_of(ref) if horde != null and ref >= 0 else -1
			if hi >= 0 and horde.shield[hi] > 0.0:
				DarkFx.shield_break(get_tree(), origin + to)
			else:
				DarkFx.hit(get_tree(), origin + to, DarkFx.HIT_SHADOW if strip_fx else DarkFx.HIT_FANG)
		if ghost_fx:
			GhostFx.hit(get_tree(), origin + to, GhostFx.HIT_SLIME)
		Combat.strike(ref, dmg, _names[s], _prof[s])
		_melee_hits += 1
		Combat.push_hit(ref, to, _prof[s])
		if stun_s > 0.0 and not Combat.is_heavy(ref) and Combat.is_alive(ref):
			Combat.stun(ref, stun_s)
			if steel_fx:
				SteelFx.stunned(get_tree(), Combat.pos(ref))
		if steel_fx:
			SteelFx.hit(get_tree(), Combat.pos(ref), SteelFx.HIT_SPARK)
	if _num(s, "tip", 0.0) > 0.0:
		_bone_tip(s, aim, dmg, col, step)
	if _num(s, "leapBite", 0.0) > 0.0 and step == 0:
		_leap_bite(s, origin, r, dmg)
	match _id(s):
		"aqua-cutter":
			Fx.spawn(get_tree(), Fx.W_BLADE, origin - Vector2(0, LIFT), Vector2(r, r) * 2.0, 0.36, half, aim)
			_aqua_fx(origin, aim, r, half)
		"tackle":
			_tackle_fx(origin - Vector2(0, LIFT * 0.5), aim, r, half * 2.0, arc_mul > 1.0)
		"body-slam":
			_slam_fx(origin - Vector2(0, LIFT * 0.5), aim, r, half * 2.0)
		"wing-attack":
			_wing_fx(origin, aim, r, half * 2.0, step)
		"bug-bite":
			_jaws_fx(s, origin, aim, r, half)
		"bone-club":
			_club_fx(s, origin, aim, r, half * 2.0, step)
		"karate-chop":
			FightFx.chop(get_tree(), origin, aim, r, half, step)
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 3.0, 0.1)
		"brick-break":
			FightFx.brick(get_tree(), origin, aim, r)
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 4.0, 0.14)
		"power-up-punch":
			FightFx.punch(get_tree(), origin, aim, r, arc_mul > 1.0)
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * (5.0 if arc_mul > 1.0 else 3.0), 0.1)
		_ when _num(s, "xcut", 0.0) > 0.0:
			# Corte Venenoso (T4): um risco por passo; os dois cruzam em X e pingam ácido.
			var dir := Vector2.from_angle(aim)
			Fx.spawn(get_tree(), Fx.V_X, origin + dir * r * 0.45 - Vector2(0, LIFT * 0.5), Vector2(r, r) * 1.3, 0.42, float(step % 2), aim)
			Parts.burst(get_tree(), Parts.DROP, origin + dir * r * 0.6 - Vector2(0, LIFT * 0.5), 2, 60.0, -PI * 0.5, 1.6, ACID, 2.0, 0.45, origin.y + 4.0)
			_pose(PoseKind.LUNGE, dir * 4.0, 0.12)
		"dragon-claw":
			# Garra de Dragão (plano golpes-dragao, T6): três riscos; o rasgo do bote (step 1) é mais longo.
			DragonFx.claw(get_tree(), origin, aim, r, half, step == 1)
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 4.0, 0.1)
		"dragon-tail":
			# Cauda do Dragão (T6): varrida de escamas para trás; a volta pela frente da evoluída (step 1) tem o fio dourado.
			DragonFx.tail(get_tree(), origin, aim, r, half, step == 1)
		"play-rough":
			# Brincadeira Brutal (golpes-fada, T6): nuvem de briga e o soco para o lado sorteado; inchada pelos anéis da Voz (P3).
			FairyFx.brawl(get_tree(), origin, aim, r, step, _swell)
		"metal-claw":
			# Garra de Metal (golpes-aco, T6): três talhos de aço; o 2.º da evoluída (`side`) varre do outro lado.
			SteelFx.claw(get_tree(), origin, aim, r, half, side > 0.0 and step % 2 == 1)
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 4.0, 0.1)
		"bullet-punch":
			# Soco Bala (T6): o punho de aço dispara; o soco que atordoa (evoluída) estala mais forte.
			SteelFx.punch(get_tree(), origin, aim, r, step, stun_s > 0.0)
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 3.0, 0.08)
		"bite":
			# Mordida (golpes-sombrio, T6): fauces de sombra que fecham à frente; a evoluída (360°) é um anel de presas em volta.
			DarkFx.bite(get_tree(), origin, aim, r, half * 2.0 >= TAU - 0.01)
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 3.0, 0.08)
		"knock-off":
			# Derrubar (T6): patada pesada de sombra que varre e bate na frente.
			DarkFx.knock(get_tree(), origin, aim, r, _evolved(s))
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 5.0, 0.14)
		"lick":
			# Lambida (golpes-fantasma, T6): a língua espectral sai e varre o arco; cada chicotada (`step`) vem do outro lado.
			GhostFx.lick(get_tree(), origin, aim, r, half, step, _evolved(s))
			_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 3.0, 0.08)
		_:
			_mark(M_ARC, origin, origin, r, aim, half * 2.0, 0.2, col)


## Quebra-Telha (só o desenho): estalo de telha quebrada em quem perde o Vulnerável, brilho dourado no crítico em
## atordoado. Lido antes do golpe; não muda nada.
func _eat_fx(s: int, ref: int, at_: Vector2) -> void:
	var had := Combat.vuln_stacks(ref)
	if had > 0:
		FightFx.star(get_tree(), at_, FightFx.STAR_BREAK, 34.0 + 2.0 * float(had))
	elif _num(s, "stunCrit", 0.0) > 0.0 and Combat.is_stunned(ref):
		FightFx.star(get_tree(), at_, FightFx.STAR_STUN_CRIT, 50.0)


## Clava de Osso (combat-ground.js boneTip): estalo sísmico na ponta do golpe; evoluída, a última martelada solta
## pedras em leque.
func _bone_tip(s: int, aim: float, dmg: float, col: Color, step: int) -> void:
	var b: Dictionary = Balance.ground
	var origin := _player.global_position
	var at_ := origin + Vector2.from_angle(aim) * _rad(s, 62.0) * float(b["tip_at"])
	var r := float(b["tip_r"])
	var tip: Dictionary = _moves[s].duplicate()
	tip["id"] = _id(s) + "#tip"
	tip["seismK"] = float(b["tip_seism"])
	tip["knock"] = float(_moves[s].get("knock", 0.0)) * float(b["tip_knock"])
	var prof := Combat.profile(tip)
	var n := Combat.each_in_circle(at_, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if at_.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, dmg * float(b["tip_dmg"]), _names[s], prof)
		Combat.push_hit(ref, Combat.pos(ref) - origin, prof)
	_tip_fx(s, at_, r, step)
	if _num(s, "stones", 0.0) <= 0.0 or step < maxi(0, int(_num(s, "rapid", 0.0)) - 1):
		return
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var stone: Dictionary = _moves[s].duplicate()
	stone["kind"] = "projectile"
	stone["speed"] = float(b["stone_speed"])
	stone["life"] = float(b["stone_life"])
	stone["size"] = float(b["stone_r"])
	stone.erase("radius")
	var count_ := int(b["stone_n"])
	for k in count_:
		shots.dart(stone, at_, aim + (float(k) - float(count_ - 1) * 0.5) * float(b["stone_fan"]), dmg * float(b["stone_dmg"]),
			float(b["stone_r"]), col)


## Comprimento (x) e meia largura na base (y) do chifre do Megachifre com raio de golpe `r`
## (vfx.js megahornHornReach e hornMetrics). O desenho usa os mesmos números do acerto.
static func horn_metrics(r: float) -> Vector2:
	var f: Dictionary = Balance.shapes
	var reach_ := maxf(float(f["horn_reach_min"]), r * float(f["horn_reach_mul"]))
	var half := float(f["horn_px"]) * minf(float(f["horn_half_max"]), float(f["horn_half_base"]) + reach_ / float(f["horn_half_div"]))
	return Vector2(reach_ * float(f["horn_len"]), half)


## Megachifre (combat.js megahornMelee): faixa longa à frente do corpo, que afina até a ponta; acerta e empurra todos
## nela. Não usa o arco do golpe.
func _horn(s: int, aim: float, dmg: float, _col: Color) -> void:
	var f: Dictionary = Balance.shapes
	var m := horn_metrics(_rad(s, 80.0))
	var length := m.x
	var base := m.y
	var taper := float(f["horn_taper"])
	var back := float(f["horn_back"])
	var dir := Vector2.from_angle(aim)
	var origin := _player.global_position
	var mouth := origin + dir * (float(f["horn_body"]) + float(f["horn_lead"]))
	# O círculo cobre a faixa inteira com folga para o corpo dos maiores alvos.
	var n := Combat.each_in_circle(mouth + dir * length * 0.5, length * 0.5 + base, _foes)
	for k in n:
		var ref := _foes[k]
		var at := Combat.pos(ref)
		var rel := at - mouth
		var pad := Combat.radius(ref)
		var along := rel.dot(dir)
		if along < -pad * back or along > length + pad:
			continue
		if absf(rel.cross(dir)) > base * (1.0 - clampf(along / length, 0.0, 1.0) * taper) + pad:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		Combat.push_hit(ref, at - origin, _prof[s])
	_horn_fx(mouth, dir, aim, length, base, taper)


## Ataque de Asa evoluído (wingFeathers): cada batida solta `feathers` penas à frente, que atravessam um inimigo.
func _feathers(s: int, aim: float, dmg: float, col: Color) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var e: Dictionary = Balance.evo
	var n := int(_num(s, "feathers", 0.0))
	var move := {"id": _id(s) + "#feather", "name": _names[s], "type": "flying", "kind": "projectile",
		"speed": float(e["feather_speed"]) * _shot_speed_mul(), "life": e["feather_life"], "pierce": e["feather_pierce"],
		"knock": e["feather_knock"]}
	var fan := float(e["feather_fan"])
	for k in n:
		var a := aim + (0.0 if n == 1 else (float(k) / float(n - 1) - 0.5) * fan)
		var from := _player.global_position + Vector2.from_angle(a) * float(e["feather_ahead"])
		shots.dart(move, from, a, dmg * float(e["feather_dmg"]), float(e["feather_r"]), col)


func _shot_speed_mul() -> float:
	var v: Variant = _player.get("shot_spd_mul")
	return float(v) if v != null else 1.0


## combat-grass.js vineWhip: dois cipós retos à frente, afastados `off`, abrindo 6 px.
func _vine_whip(s: int, aim: float, dmg: float, col: Color) -> void:
	var r := _rad(s, 115.0)
	var w := maxf(10.0, _wid(s, 16.0))
	var dir := Vector2.from_angle(aim)
	var side_axis := Vector2(-dir.y, dir.x)
	var off := 6.0 + w * 0.3
	var origin := _player.global_position
	var seen := PackedInt32Array()
	for side: float in [-1.0, 1.0]:
		var a := origin + side_axis * side * off
		var b := a + dir * r + side_axis * side * VINE_SPREAD
		var n := Combat.each_in_circle((a + b) * 0.5, r * 0.5 + w, _foes)
		for k in n:
			var ref := _foes[k]
			if seen.has(ref):
				continue
			var reach_ := w * 0.5 + Combat.radius(ref)
			if ShotSystem._seg_dist2(a, b, Combat.pos(ref)) > reach_ * reach_:
				continue
			seen.append(ref)
			Combat.strike(ref, dmg, _names[s], _prof[s])
		# Desenho (plano colisao-e-origem-dos-golpes, T3): o cipó sai do corpo, de um lado do bulbo,
		# na frente do Pokémon, e não do centro deslocado na perpendicular (que, mirando para o lado,
		# punha um cipó no meio do corpo e outro embaixo). A profundidade (y) da saída é achatada como
		# o chão; o cipó do lado de trás vai numa camada atrás do sprite. O acerto segue o web (a → b).
		var root_ := origin + Vector2(dir.x, dir.y * 0.85) * VINE_FRONT + Vector2(side_axis.x, side_axis.y * 0.5) * side * VINE_SIDE
		# A ponta também tem a profundidade achatada: mirando para o lado, os dois cipós correm quase
		# paralelos (um um pouco atrás do outro) em vez de abrir em V na tela.
		var tip := origin + dir * (b - origin).dot(dir) + Vector2(side_axis.x, side_axis.y * 0.5) * side * (off + VINE_SPREAD)
		var back := root_.y < origin.y - 1.0
		var kind := Fx.G_VINE_BACK if back else Fx.G_VINE
		# vfx-grass.js FX.vine: o cipó estala para a frente e recolhe (0,42 s). extra = lado (curva
		# para fora, espelhada entre os dois cipós).
		Fx.spawn(get_tree(), kind, (root_ + tip) * 0.5 - Vector2(0, LIFT * 0.5), Vector2(root_.distance_to(tip), w * 2.4), 0.42, side, (tip - root_).angle())
		# O estalo da ponta solta folhas (T3).
		Parts.burst(get_tree(), Parts.LEAF, tip - Vector2(0, LIFT * 0.5), 2, 60.0, -PI * 0.5, 2.0, LEAF, 7.0, 1.0)


## combat-grass.js vineWhip evoluído: dois cipós açoitam em arco a partir de ±1,15 rad e se encontram na mira. Quem
## eles pegam é arrastado para o ponto de encontro, onde o choque fere de novo.
func _vine_arc(s: int, aim: float, dmg: float, col: Color) -> void:
	var i := _add(VINE, s)
	if i < 0:
		return
	_vine_serial += 1
	firing[i] = _vine_serial
	_vines[_vine_serial] = {"hit0": {}, "hit1": {}, "pulled": {}, "crashed": false}
	at[i] = _player.global_position
	age[i] = 0.0
	life[i] = float(Balance.evo["vine_dur"])
	pull[i] = aim
	power[i] = dmg
	reach[i] = _rad(s, 115.0)
	width[i] = maxf(10.0, _wid(s, 16.0))
	tint[i] = col
	# Desenho: os cipós são escritos a cada quadro em _draw_vines (seguem o giro da regra).
	Parts.burst(get_tree(), Parts.LEAF, at[i] - Vector2(0, LIFT), 2, 50.0, aim, 2.0, LEAF, 6.0, 0.7)


func _step_vine(i: int, delta: float) -> bool:
	var data: Dictionary = _vines.get(firing[i], {})
	if data.is_empty():
		return true
	var e: Dictionary = Balance.evo
	var u := age[i] / life[i]
	var origin := at[i]
	var aim := pull[i]
	var r := reach[i]
	var focus := origin + Vector2.from_angle(aim) * r * float(e["vine_focus"])
	var pulled: Dictionary = data["pulled"]
	var close := float(e["vine_close"])
	if u <= close:
		var k := 1.0 - pow(1.0 - clampf(u / close, 0.0, 1.0), 3.0)
		for side in 2:
			var swing := aim + (1.0 if side == 1 else -1.0) * float(e["vine_spread"]) * (1.0 - k)
			var seen: Dictionary = data["hit1" if side == 1 else "hit0"]
			var n := Combat.each_in_circle(origin, r + 24.0, _foes)
			for q in n:
				var ref := _foes[q]
				if seen.has(ref):
					continue
				var to := Combat.pos(ref) - origin
				var d := to.length()
				var body := Combat.radius(ref)
				if d > r + body or absf(angle_difference(swing, to.angle())) > atan2(width[i] * 0.5 + body, maxf(d, 24.0)) + 0.14:
					continue
				seen[ref] = true
				pulled[ref] = true
				Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
	if u <= float(e["vine_pull_until"]):
		for ref: int in pulled:
			if not Combat.is_alive(ref):
				continue
			var to := focus - Combat.pos(ref)
			var d := to.length()
			if d < 3.0:
				continue
			var step := minf(d, float(e["vine_pull"]) * delta * (float(e["heavy_pull"]) if Combat.is_heavy(ref) else 1.0))
			Combat.displace(ref, to / d * step)
	if not data["crashed"] and u >= float(e["vine_crash"]):
		data["crashed"] = true
		_vine_crash_fx(focus, aim)
		var landed := 0
		for ref: int in pulled:
			if not Combat.is_alive(ref):
				continue
			var reach_ := float(e["vine_crash_r"]) + Combat.radius(ref)
			if focus.distance_squared_to(Combat.pos(ref)) > reach_ * reach_:
				continue
			landed += 1
			Combat.strike(ref, power[i] * float(e["vine_crash_dmg"]), _names[slot[i]], _prof[slot[i]])
		if landed > 0:
			Fx.spawn(get_tree(), Fx.G_BURST, focus - Vector2(0, LIFT * 0.5), Vector2.ONE * 80.0, 0.5)
			Cam.kick_in(get_tree(), 2.0)
		pulled.clear()
	if age[i] >= life[i]:
		_vines.erase(firing[i])
		return true
	return false


## Choque dos cipós no ponto de encontro (desenho): palmas, folhas e poeira; o estouro verde só quando alguém
## foi esmagado (acima).
func _vine_crash_fx(focus: Vector2, aim: float) -> void:
	var at_ := focus - Vector2(0, LIFT * 0.5)
	Fx.spawn(get_tree(), Fx.F_CLAP, at_, Vector2(64, 64), 0.3, 0.0, aim)
	Fx.spawn(get_tree(), Fx.M_GRASS, focus, Vector2(56, 26), 2.0)
	Parts.burst(get_tree(), Parts.LEAF, at_, 4, 120.0, -PI * 0.5, PI, LEAF, 6.0, 0.9)
	Parts.burst(get_tree(), Parts.DUST, focus, 3, 70.0, -PI * 0.5, 2.6, Color(0.77, 0.73, 0.66), 10.0, 0.5)


## Par Fúria do Dragão + Sopro do Dragão: as brasas que o raio toca explodem (`pair_ember_r`, `pair_ember_dmg` do raio) e
## renovam a Ferida pelo perfil do Sopro.
func _pop_embers(a: Vector2, b: Vector2, w: float, hit: float) -> void:
	var d: Dictionary = Balance.dragon
	var r := float(d["pair_ember_r"])
	for j in range(count - 1, -1, -1):
		if kind[j] != EMBER:
			continue
		var reach_ := w * 0.5 + EMBER_R
		if _seg_near(a, b, at[j]).distance_squared_to(at[j]) > reach_ * reach_:
			continue
		DragonFx.ember_pop(get_tree(), at[j], r)
		_frag_blast(slot[j], at[j], r, hit * float(d["pair_ember_dmg"]), Combat.NONE)
		_remove(j)


## beam: raio reto de `radius`, cortado na primeira parede; acerta quem está na faixa de `width`.
func _beam(s: int, aim: float, dmg: float, col: Color, solar_tick: bool) -> void:
	if _num(s, "focus", 0.0) > 0.0:
		aim = _focus_aim(_player.global_position, aim, _rad(s, 200.0) + 20.0)
	var w := _wid(s, 24.0)
	var dir := Vector2.from_angle(aim)
	var origin := _player.global_position
	var max_len := _rad(s, 200.0)
	var length := _clear_len(origin, dir, max_len)
	var hit := dmg * (SOLAR_MUL if str(_moves[s].get("id", "")) == "solar-beam" else 1.0)
	var part := _num(s, "part", 0.0) > 0.0
	var mid := origin + dir * length * 0.5
	var n := Combat.each_in_circle(mid, length * 0.5 + w, _foes)
	var marked := 0
	for k in n:
		var ref := _foes[k]
		var p := Combat.pos(ref) - origin
		var rr := Combat.radius(ref)
		var along := p.dot(dir)
		if along < -rr or along > length + rr:
			continue
		var side := p.dot(Vector2(-dir.y, dir.x))
		if absf(side) > w * 0.5 + rr:
			continue
		Combat.strike(ref, hit, _names[s], _prof[s])
		_struck[marked] = ref
		marked += 1
		if part and Combat.is_alive(ref) and not Combat.is_heavy(ref):
			# Hiper-raio (part): afasta para o lado em que o inimigo já está.
			Combat.displace(ref, Vector2(-dir.y, dir.x) * (1.0 if side >= 0.0 else -1.0) * PART_SHOVE)
	if solar_tick:
		return
	if _num(s, "fork", 0.0) > 0.0:
		_fork(s, origin, origin + dir * length, hit)
	if _num(s, "rail", 0.0) > 0.0:
		_rail_add(s, origin, origin + dir * length, w, marked)
	# Nevasca (Raio de Gelo evoluído): um cristal no fim do raio estoura depois e soma `crystal` de Frio a mais em quem pega.
	if _num(s, "crystal", 0.0) > 0.0:
		_ice_later(s, origin + dir * length, float(Balance.ice["crystal_r"]), hit * float(Balance.ice["crystal_dmg"]), float(Balance.ice["crystal_delay"]), int(_num(s, "crystal", 0.0)))
		IceFx.crystal(get_tree(), origin + dir * length, float(Balance.ice["crystal_delay"])) # só o desenho (golpes-gelo, T6): o cristal que espera
	if _id(s) == "dragon-rage":
		_pop_embers(origin, origin + dir * length, w, hit)
	if _num(s, "bounceDesv", 0.0) > 0.0:
		_beam_bounce(s, marked, hit)
	# Só abre se o raio chegou ao fim do alcance (não parou numa parede).
	if _num(s, "prism", 0.0) > 0.0 and length >= max_len - float(Balance.evo["prism_open"]):
		_prism(s, origin + dir * length, aim, hit, w)
	# Desenho da boca até o fim do alcance (plano colisao-e-origem-dos-golpes, T2): o acerto segue o
	# web (faixa a partir do centro); só o começo do desenho anda para a frente do Pokémon.
	var m0 := _mouth(dir, BEAM_LEAD)
	var m1 := origin + dir * length
	var span := maxf(m0.distance_to(m1), 4.0)
	var ang := (m1 - m0).angle() if span > 4.0 else aim
	var mid_ := (m0 + m1) * 0.5 - Vector2(0, LIFT)
	var lip := m0 - Vector2(0, LIFT)
	if _id(s) == "solar-beam":
		# vfx-grass.js BEAM_DRAW.sunbeam: o raio fica aceso o tempo dos tiques (dur) + 0,1 s.
		Fx.spawn(get_tree(), Fx.G_SUN, mid_, Vector2(span, w * 1.6), _num(s, "dur", 0.4) + 0.1, 0.0, ang)
		# Luz dourada ao longo do raio, clarão na boca, recuo e tremor (T3).
		Fx.spawn(get_tree(), Fx.L_STREAK, mid_, Vector2(span, w * 4.0), _num(s, "dur", 0.4) + 0.15, Fx.LIGHT_SUN, ang)
		Fx.spawn(get_tree(), Fx.L_FLASH, lip, Vector2(80, 80), 0.25, Fx.LIGHT_SUN)
		_pose(PoseKind.RECOIL, -dir * 6.0, 0.3)
		Cam.kick_in(get_tree(), 3.0)
	elif _id(s) == "hydro-pump":
		_hydro_fx(m0, ang, span, w)
	elif _id(s) == "hyper-beam":
		_hyper_beam_fx(lip, ang, span, w)
	elif _id(s) == "psybeam":
		# Psicorraio (T3): fitas trançadas rosa e ciano, halo ao longo do raio e clarão na boca.
		Fx.spawn(get_tree(), Fx.P_BEAM, mid_, Vector2(span, w * 1.6), 0.32, 0.0, ang)
		Fx.spawn(get_tree(), Fx.L_STREAK, mid_, Vector2(span, w * 3.0), 0.3, Fx.LIGHT_PSYCHIC, ang)
		Fx.spawn(get_tree(), Fx.L_FLASH, lip, Vector2(56, 56), 0.2, Fx.LIGHT_PSYCHIC)
	elif _id(s) == "dragon-rage":
		# Fúria do Dragão (plano golpes-dragao, T6): raio de energia com hélices e a mandíbula na ponta.
		DragonFx.rage_beam(get_tree(), lip, mid_, ang, span, w, _num(s, "fork", 0.0) > 0.0)
		_pose(PoseKind.RECOIL, -dir * 3.0, 0.15)
	elif _id(s) == "flash-cannon":
		# Canhão de Clarão (golpes-aco, T6): feixe frio com anéis cromados e hélice de Ímã; o trilho da evoluída é camada viva.
		SteelFx.cannon(get_tree(), lip, mid_, ang, span, w, _num(s, "rail", 0.0) > 0.0)
		_pose(PoseKind.RECOIL, -dir * 4.0, 0.18)
	elif _id(s) == "ice-beam":
		# Raio de Gelo (golpes-gelo, T6): núcleo branco com hélices frias e cristais que brotam pelo caminho.
		IceFx.beam(get_tree(), lip, mid_, ang, span, w, _evolved(s))
		_pose(PoseKind.RECOIL, -dir * 3.0, 0.15)
	elif _id(s) == "aurora-beam":
		# Raio Aurora (golpes-gelo, T6): cortinas de aurora boreal ao longo do raio.
		IceFx.aurora(get_tree(), lip, mid_, ang, span, w, _evolved(s))
	else:
		_mark(M_LINE, m0, m1, w, 0.0, 0.0, 0.25, col)
	if _prism_due:
		_prism_fx(m1 - Vector2(0, LIFT), aim, w)


## Boca do Pokémon na direção `dir` (jetMouth do web: r + `lead` px à frente, y achatado como o chão),
## no chão; quem desenha sobe LIFT. Raios e jatos saem daqui.
func _mouth(dir: Vector2, lead: float) -> Vector2:
	return _player.global_position + Vector2(dir.x, dir.y * 0.85) * (BODY_R + lead)


## aura: fere todos a até `radius` (× área) em volta do jogador.
func _aura(s: int, dmg: float, col: Color) -> void:
	var r := _rad(s, 80.0)
	var origin := _player.global_position
	# Par Paisagem Nevada + Neve em Pó: cada acúmulo do potenciador soma 6% ao raio da Neve.
	if _id(s) == "powder-snow":
		r *= 1.0 + float(Balance.ice["pair_snowscape_r"]) * float(_stacks(&"snowscape"))
	# Brilho Deslumbrante (`flash`): a cada `flash` pulsos um clarão: ×3 de dano e +1 de Fraqueza em quem ele pega.
	var flash := false
	if _num(s, "flash", 0.0) > 0.0:
		var pulses := int(_beats.get(_id(s), 0)) + 1
		flash = pulses >= int(_num(s, "flash", 0.0))
		_beats[_id(s)] = 0 if flash else pulses
		if flash:
			dmg *= FLASH_MUL
			var fb: Dictionary = Balance.fairy
			var shots_ := ShotSystem.of(get_tree())
			# P1 Vento + Brilho: as pétalas dentro do clarão ficam brilhantes.
			if shots_ != null and has_move("fairy-wind"):
				if shots_.brighten_petals(origin, r, float(fb["gleam_wind_mul"]), int(fb["gleam_wind_pierce"])) > 0:
					FairyFx.glint(get_tree(), origin, r) # só o desenho (T6)
			# P7 Névoa + Brilho: o clarão soma +1 de Fraqueza em todos que estão dentro de uma névoa.
			if has_move("misty-terrain"):
				_mist_weak()
	# Vento Gelado (Neve em Pó evoluída): a cada `wave_every` pulsos sai uma onda de frio mais larga.
	var wave := false
	if _num(s, "wave", 0.0) > 0.0:
		var beats := int(_beats.get(_id(s), 0)) + 1
		wave = beats >= int(Balance.ice["wave_every"])
		_beats[_id(s)] = 0 if wave else beats
	var n := Combat.each_in_circle(origin, r, _foes)
	var healed := 0.0
	var arcs := 0
	var steal_n := 0 if _moves[s].has("steal") else -1 ## Sombra Noturna evoluída: quem morre dentro dá Trama
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		var was_at := Combat.pos(ref) ## só o desenho (golpes-sombrio, T6): de onde a alma sai
		if origin.distance_squared_to(was_at) > rr * rr:
			continue
		if arcs < DISCHARGE_ARCS:
			_arc_to[arcs] = Combat.pos(ref)
			arcs += 1
		Combat.strike(ref, dmg, _names[s], _prof[s])
		if steal_n >= 0 and not Combat.is_alive(ref):
			steal_n += 1
			if steal_n <= DarkFx.SOUL_PER_CAST:
				DarkFx.soul(get_tree(), was_at, origin)
		if flash and Combat.is_alive(ref):
			Combat.weak_apply(ref, 1)
			# Brilho evoluído (`dazzle`): quem já está com a Fraqueza no máximo fica atordoado 0,5 s (chefes não; 1 vez a cada 3 s).
			if _num(s, "dazzle", 0.0) > 0.0 and not Combat.is_heavy(ref) and Combat.weak_stacks(ref) >= Balance.weak_cap and _dazzle_ok(ref):
				Combat.stun(ref, DAZZLE_STUN)
				FairyFx.dazzled(get_tree(), Combat.pos(ref)) # só o desenho (T6)
		healed += _num(s, "drain", 0.0)
	if wave:
		_frost_wave(s, origin, r, dmg)
	# Par Neve em Pó + Nevasca: com a Nevasca equipada, cada pulso da Neve soma Frio a mais.
	if _id(s) == "powder-snow" and has_move("blizzard"):
		_cold_ring(origin, r, int(Balance.ice["pair_snow_blizzard_cold"]))
	if steal_n > 0:
		var held: Variant = _player.get("buffs")
		if held != null:
			for q in steal_n:
				held.call("cast", _moves[s]["steal"])
	if healed > 0.0:
		var hp := float(_player.get("hp"))
		_player.set("hp", minf(float(_player.get("max_hp")), hp + minf(healed, 6.0)))
	match _id(s):
		"leaf-storm":
			Fx.spawn(get_tree(), Fx.G_STORM, origin - Vector2(0, LIFT * 0.5), Vector2(r, r) * 2.2, 0.45)
			Parts.burst(get_tree(), Parts.LEAF, origin - Vector2(0, LIFT * 0.5), 6, 140.0, 0.0, TAU, LEAF, 7.0, 1.0)
		"giga-drain":
			Fx.spawn(get_tree(), Fx.G_DRAIN, origin - Vector2(0, LIFT * 0.5), Vector2(r, r) * 2.0, 0.4)
			# A vida sai dos atingidos e voa até o Pokémon, que brilha verde ao recebê-la (T3).
			for k in arcs:
				Parts.burst(get_tree(), Parts.MOTE, _arc_to[k] - Vector2(0, LIFT), DRAIN_MOTES, 90.0, -PI * 0.5, 2.4, LIFE, 5.0, 2.0)
			Fx.spawn(get_tree(), Fx.L_FLASH, origin - Vector2(0, LIFT), Vector2(60, 60), 0.3, Fx.LIGHT_LIFE, 0.0, null, 0.0, 0.3)
		"discharge":
			_discharge_fx(origin, r, arcs)
		"bug-buzz":
			_buzz_fx(s, origin, r)
		"dazzling-gleam":
			# Brilho Deslumbrante (golpes-fada, T6): aura prateada; o 4.º pulso é o clarão de estrela (evoluído, mais forte).
			FairyFx.gleam(get_tree(), origin, r, flash, _num(s, "dazzle", 0.0) > 0.0)
		"night-shade":
			# Sombra Noturna (golpes-sombrio, T6): poça e fiapos que seguem o jogador; cada pulso dura ~ a recarga e emenda no próximo.
			DarkFx.shade(get_tree(), origin, r, clampf(_num(s, "cd", 0.5) * 1.15, 0.25, 0.9), steal_n >= 0)
		"powder-snow":
			# Neve em Pó (golpes-gelo, T6): anel de neve em pó que gira e abre; a onda do Vento Gelado sai de _frost_wave.
			IceFx.snow(get_tree(), origin, r, _evolved(s))
		_:
			_mark(M_RING, origin, origin, r, 0.0, 0.0, 0.28, col)


## Tremor (combat-ground.js bulldoze): pulso, pulso, Sacudida (maior, mais forte, sísmica, que empurra); evoluído, a
## Sacudida lança estilhaços e dois deles deixam terreno onde caem.
func _bulldoze(s: int, dmg: float, col: Color) -> void:
	var b: Dictionary = Balance.ground
	var id := _id(s)
	var n_ := int(_beats.get(id, 0)) + 1
	_beats[id] = n_
	var big := n_ % maxi(1, int(_num(s, "beat", 3.0))) == 0
	var origin := _player.global_position
	var r := _rad(s, 80.0) * (float(b["beat_r"]) if big else 1.0)
	var prof := _prof[s]
	if big:
		var quake: Dictionary = _moves[s].duplicate()
		quake["id"] = id + "#big"
		quake["seismK"] = float(b["beat_seism"])
		quake["root"] = int(b["beat_root"])
		quake["knock"] = float(b["beat_knock"])
		prof = Combat.profile(quake)
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if origin.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, dmg * (float(b["beat_dmg"]) if big else 1.0), _names[s], prof)
		if big:
			Combat.push_hit(ref, Combat.pos(ref) - origin, prof)
	_bulldoze_fx(s, origin, r, big)
	var shards := int(_num(s, "shards", 0.0))
	if not big or shards <= 0:
		return
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var shard := _piece(s, "shard")
	var start := Rng.combat.randf() * TAU
	for k in shards:
		var j := shots.dart(shard, origin, start + float(k) / float(shards) * TAU, dmg * float(b["shard_dmg"]), float(b["shard_r"]), col)
		@warning_ignore("integer_division")
		if j >= 0 and (k == 0 or k == shards / 2):
			shots.flags[j] |= ShotSystem.FLAG_ROCKPOOL


## Golpe derivado para um pedaço que voa (estilhaço, lasca): o mesmo golpe como projétil curto. `part` é o prefixo dos
## números em balance.json "ground".
func _piece(s: int, part: String) -> Dictionary:
	var b: Dictionary = Balance.ground
	var m: Dictionary = _moves[s].duplicate()
	m["kind"] = "projectile"
	m["speed"] = float(b[part + "_speed"])
	m["life"] = float(b[part + "_life"])
	m["size"] = float(b[part + "_r"])
	m["pierce"] = 0
	m.erase("radius")
	return m


## Há um Vento Sinistro vivo cobrindo `p`? (par Vento + Bola)
func in_wind(p: Vector2) -> bool:
	for q in count:
		if kind[q] == VORTEX and _id(slot[q]) == "ominous-wind" and at[q].distance_squared_to(p) <= reach[q] * reach[q]:
			return true
	return false


func _any_slowed(center: Vector2, r: float) -> bool:
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		if Combat.is_slowed(_foes[k]):
			return true
	return false


## Ladrão Espectral (combat.js thiefDash): corre como sombra até o inimigo mais perto (até `dist` px), para junto dele e salta em baixo dele,
## ferindo em área (`radius`); cada uso soma um acúmulo (até `stacks`, `dur` s) que dá +15% ao próximo.
func _thief_dash(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var max_len := _num(s, "dist", 190.0)
	var tgt := Combat.nearest_ref(origin, max_len)
	var dir_aim := aim
	var dist := max_len * 0.7
	if tgt != Combat.NONE:
		var to_t := Combat.pos(tgt) - origin
		dir_aim = to_t.angle()
		dist = minf(max_len, to_t.length())
	var dir := Vector2.from_angle(dir_aim)
	var stop := maxf(0.0, dist - Combat.radius(tgt) - 6.0) if tgt != Combat.NONE else dist
	var length := _free_len(origin, dir, stop)
	var to := origin + dir * length
	var centre := Combat.pos(tgt) if tgt != Combat.NONE and length >= stop - 8.0 else to + dir * 14.0
	var stk := _thief_stk if _thief_t > 0.0 else 0
	# Par Ladrão + Passo Fantasma: cada acúmulo do potenciador soma 1 ao empilhamento de partida (até +3).
	stk += mini(int(Balance.ghost["pair_thief_phantom_max"]), _stacks(&"phantom-force"))
	_move_player(to)
	_thief_stk = mini(int(_num(s, "stacks", 5.0)) + int(Balance.ghost["pair_thief_phantom_max"]), stk + 1)
	_thief_t = _num(s, "dur", 3.0)
	var pop := dmg * (1.0 + THIEF_STACK * float(stk))
	var r := _rad(s, 54.0)
	_blast(centre, r, pop, s)
	GhostFx.thief(get_tree(), origin, to, centre, r) # só o desenho (golpes-fantasma, T6): a corrida como sombra e as mãos sob o alvo
	# Ladrão evoluído (`twin`): uma cópia sombria repete o golpe 0,16 s depois (90% do raio).
	if _num(s, "twin", 0.0) > 0.0:
		blast_later(_moves[s], centre, r * 0.9, pop, 0.16)


## dash: o jogador avança `radius` px na mira (para antes da parede) e fere quem cruzou.
func _dash(s: int, aim: float, dmg: float, col: Color) -> void:
	if _id(s) == "spectral-thief":
		_thief_dash(s, aim, dmg, col)
		return
	var pursuit_mul := 1.0
	# Perseguição (`seekFear`): corre atrás de quem está fugindo de medo, se houver.
	if _num(s, "seekFear", 0.0) > 0.0:
		# Par Perseguição + Pulso Sombrio: com o Pulso equipado a corrida alcança 40% mais longe.
		var reach_mul := float(Balance.dark["pair_pursuit_len"]) if has_move("dark-pulse") else 1.0
		var prey := Combat.afraid_pick(_player.global_position, _rad(s, 150.0) * reach_mul + 100.0)
		if prey != Combat.NONE:
			aim = (Combat.pos(prey) - _player.global_position).angle()
		pursuit_mul = reach_mul
	# Cabeçada de Ferro (`marcha`, `lastroPen`): dano × headMul (a Troca de Marcha sobe, a Defesa de Ferro desce).
	if _num(s, "marcha", 0.0) > 0.0:
		dmg *= Combat.steel_head_mul(_num(s, "marcha", 0.08), _num(s, "lastroPen", 0.05))
	var dir := Vector2.from_angle(aim)
	var from := _player.global_position
	var length := _free_len(from, dir, _rad(s, 120.0) * pursuit_mul)
	var to := from + dir * length
	_move_player(to)
	var w := _wid(s, DASH_WIDTH)
	if w <= 0.0:
		w = DASH_WIDTH
	var n := Combat.each_in_circle((from + to) * 0.5, length * 0.5 + w, _foes)
	if _num(s, "bowl", 0.0) > 0.0:
		_lock_cross(from, to)
	var last := Combat.NONE ## o último cruzado (Quebra Espiritual)
	var last_t := -INF
	for k in n:
		var ref := _foes[k]
		var reach_ := w * 0.5 + Combat.radius(ref)
		if ShotSystem._seg_dist2(from, to, Combat.pos(ref)) <= reach_ * reach_:
			Combat.strike(ref, dmg, _names[s], _prof[s])
			Combat.push_hit(ref, dir, _prof[s])
			var along := (Combat.pos(ref) - from).dot(dir)
			if along > last_t:
				last_t = along
				last = ref
	if last != Combat.NONE and _num(s, "bowl", 0.0) > 0.0:
		_bowl(s, last, dir, dmg)
	if _num(s, "bash", 0.0) > 0.0:
		_bash_add(s, from, to, w, dmg * _num(s, "bashK", 0.7), col)
	if _num(s, "hitRun", 0.0) > 0.0:
		_queue(PEND_BACK, from, 0.0, BACK_AFTER, float(s))
	if _id(s) == "quick-attack":
		_quick_fx(from, aim, length)
	elif _id(s) == "u-turn":
		_uturn_fx(s, from, aim, length, w)
	elif _id(s) == "spirit-break":
		FairyFx.spirit_dash(get_tree(), from, to) # Quebra Espiritual (golpes-fada, T6)
	elif _id(s) == "iron-head":
		SteelFx.dash(get_tree(), from, to, w, false) # Cabeçada de Ferro (golpes-aco, T6)
	elif _id(s) == "pursuit":
		DarkFx.dash(get_tree(), from, to, w, DarkFx.DASH_RUN) # Perseguição (golpes-sombrio, T6)
	else:
		_mark(M_LINE, from, to, w, 0.0, 0.0, 0.22, col)


## Quebra Espiritual (combat-fairy.js spiritBreak): o último inimigo cruzado leva um soco (40% do dano) e sai voando ~100 px na direção
## da investida; quem estiver no caminho leva `bowl` do dano (uma vez cada). Chefes e pesados não voam. O voo é instantâneo (o web
## o segue por 0,45 s): desvio do port, registrado no plano.
func _bowl(s: int, ref: int, dir: Vector2, dmg: float) -> void:
	if not Combat.is_alive(ref):
		return
	var punch_at := Combat.pos(ref) ## só o desenho (T6): onde o soco estala
	Combat.strike(ref, dmg * BOWL_PUNCH, _names[s], _prof[s])
	if not Combat.is_alive(ref) or Combat.is_heavy(ref):
		FairyFx.bowl(get_tree(), punch_at, punch_at)
		return
	var a := Combat.pos(ref)
	Combat.displace(ref, dir * BOWL_FLY)
	var b := Combat.pos(ref)
	FairyFx.bowl(get_tree(), a, b) # só o desenho (T6): o soco e o voo
	_lock_cross(a, b)
	var hit := dmg * _num(s, "bowl", 0.6)
	var m := Combat.each_in_circle((a + b) * 0.5, a.distance_to(b) * 0.5 + 40.0, _burst_foes)
	for k in m:
		var o := _burst_foes[k]
		if o == ref:
			continue
		var rr := 16.0 + Combat.radius(o)
		if ShotSystem._seg_dist2(a, b, Combat.pos(o)) <= rr * rr:
			Combat.strike(o, hit, _names[s], _prof[s])


## Quebra Espiritual evoluída (`hitRun`): 0,15 s depois do golpe o jogador volta ao ponto de partida (se estiver livre).
func _spirit_back(to: Vector2, s: int) -> void:
	var map := _get_map()
	if map and bool(map.call("solid", to)):
		return
	var was := _player.global_position ## só o desenho (T6)
	_move_player(to)
	if s >= 0 and s < _moves.size() and _type(s) == "dark":
		DarkFx.dash(get_tree(), was, to, DASH_WIDTH, DarkFx.DASH_BACK) # Perseguição volta (golpes-sombrio, T6)
	else:
		FairyFx.spirit_back(get_tree(), was, to)


## Investidas Voadoras (combat-flying.js dashLine): avança até `max_len` (para antes da parede), fere quem cruzou na
## ordem em que cruza e empurra no sentido do avanço. Com `sureCrit`, o primeiro leva crítico. Devolve os atingidos.
func _fly_dash(s: int, aim: float, dmg: float, col: Color, max_len: float) -> PackedInt32Array:
	var dir := Vector2.from_angle(aim)
	var from := _player.global_position
	var length := _free_len(from, dir, max_len)
	var to := from + dir * length
	_move_player(to)
	var w := _wid(s, DASH_WIDTH)
	if w <= 0.0:
		w = DASH_WIDTH
	var n := Combat.each_in_circle((from + to) * 0.5, length * 0.5 + w, _foes)
	var found: Array[int] = []
	var order: Array[Vector2] = [] ## (avanço ao longo do traço, índice em `found`)
	for k in n:
		var ref := _foes[k]
		var reach_ := w * 0.5 + Combat.radius(ref)
		if ShotSystem._seg_dist2(from, to, Combat.pos(ref)) <= reach_ * reach_:
			order.append(Vector2((Combat.pos(ref) - from).dot(dir), found.size()))
			found.append(ref)
	order.sort()
	var crossed := PackedInt32Array()
	var sure := _num(s, "sureCrit", 0.0) > 0.0
	for k in order.size():
		var ref := found[int(order[k].y)]
		crossed.append(ref)
		if k == 0:
			_ace_at = Combat.pos(ref) ## só o desenho: onde cai o corte do crítico
		Combat.strike(ref, dmg, _names[s], _prof[s], sure and k == 0)
		Combat.push_hit(ref, dir, _prof[s])
	_fly_dash_fx(s, from, to, w, sure and not crossed.is_empty())
	return crossed


## aerialRedash: só com alguém no alcance; vai até um pouco além do mais próximo, de novo com o crítico no primeiro.
func _redash(s: int, dmg: float) -> bool:
	var origin := _player.global_position
	var reach_ := _rad(s, 120.0)
	var tgt := Combat.nearest_ref(origin, reach_)
	if tgt == Combat.NONE:
		return false
	var to := Combat.pos(tgt) - origin
	_fly_dash(s, to.angle(), dmg, _tints[s], minf(reach_, to.length() + float(Balance.evo["redash_over"])))
	return true


## Pássaro Bravo (combat-flying.js braveBird): parado `windup` s, depois a investida.
func _brave_brace(s: int, dmg: float) -> void:
	var windup := _num(s, "windup", 0.35)
	if _player.get("brace_t") != null:
		_player.set("brace_t", maxf(float(_player.get("brace_t")), windup))
	_queue(PEND_BRAVE, Vector2.ZERO, dmg, windup, float(s))
	_brace_fx(windup)


## braveGo: investida na mira da hora, recuo de `recoil` da vida máxima (nunca abaixo de 1 e sem contar como golpe
## recebido) e remate dos comuns que ficaram com `execute` da vida ou menos. Devolve quantos morreram.
func _brave_go(s: int, dmg: float) -> int:
	var crossed := _fly_dash(s, float(_player.get("aim")), dmg, _tints[s], _rad(s, 230.0))
	var recoil := _num(s, "recoil", 0.0)
	if recoil > 0.0:
		var hp := float(_player.get("hp"))
		var loss := minf(hp - 1.0, maxf(1.0, float(_player.get("max_hp")) * recoil))
		if loss > 0.0:
			_player.set("hp", hp - loss)
			DamageNumbers.emit(get_tree(), _player.global_position + RECOIL_AT, "-%d" % roundi(loss), 16, RECOIL_COLOR, true)
			_recoil_fx()
	var execute := _num(s, "execute", 0.0)
	var kills := 0
	var finishes := 0 ## só o desenho: golpes finais desenhados nesta investida
	for ref in crossed:
		if not Combat.is_alive(ref):
			kills += 1
		elif execute > 0.0 and Combat.hp_ratio(ref) <= execute:
			var spot := Combat.pos(ref)
			if Combat.execute(ref, _names[s]):
				kills += 1
				if finishes < FINISH_FX_CAP:
					_finish_fx(spot)
					finishes += 1
	# Evoluído (sem freios): se matou alguém, o que falta da recarga cai pela metade.
	var reset := _num(s, "killReset", 0.0)
	if kills > 0 and reset > 0.0:
		var caster: Variant = _player.get("caster")
		if caster != null:
			(caster as MoveCaster).scale_cd(_id(s), reset)
			_reset_fx()
	return kills


## combat-grass.js trailblaze: avança até o inimigo mais perto (até `dist`), atropela com 80% e
## explode `radius` no fim com 100% em quem não foi atropelado.
func _trailblaze(s: int, aim: float, dmg: float, col: Color) -> void:
	var from := _player.global_position
	var max_len := _num(s, "dist", TRAIL_DIST)
	var ang := aim
	var dist := max_len
	var tgt := Combat.nearest_ref(from, max_len)
	if tgt != Combat.NONE:
		var to_t := Combat.pos(tgt) - from
		ang = to_t.angle()
		dist = minf(max_len, to_t.length() + 10.0)
	var dir := Vector2.from_angle(ang)
	var length := _free_len(from, dir, dist)
	var to := from + dir * length
	_move_player(to)
	var w := _wid(s, DASH_WIDTH)
	var seen := PackedInt32Array()
	var n := Combat.each_in_circle((from + to) * 0.5, length * 0.5 + w, _foes)
	for k in n:
		var ref := _foes[k]
		var reach_ := w * 0.5 + Combat.radius(ref)
		if ShotSystem._seg_dist2(from, to, Combat.pos(ref)) <= reach_ * reach_:
			seen.append(ref)
			Combat.strike(ref, dmg * TRAIL_PATH_MUL, _names[s], _prof[s])
	var r := _rad(s, 60.0)
	var hits := seen.size()
	n = Combat.each_in_circle(to, r, _foes)
	for k in n:
		var ref := _foes[k]
		if seen.has(ref):
			continue
		var rr := r + Combat.radius(ref)
		if to.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, dmg, _names[s], _prof[s])
			hits += 1
	# Evoluído: um acúmulo de escudo de folhas por inimigo atingido (o companheiro não tem o escudo).
	if hits > 0 and _num(s, "leafShield", 0.0) > 0.0 and _player.has_method("add_leaf_shield"):
		_player.call("add_leaf_shield", hits)
	# Visual próprio (T3 de visual-agua-planta-fogo): cópias fantasmas no avanço, grama pisada que
	# fica no chão, tufo de grama que explode no fim e folhas no ar.
	if _player.has_method("afterimage"):
		_player.call("afterimage", from, to, 3)
	Fx.spawn(get_tree(), Fx.M_GRASS, (from + to) * 0.5, Vector2(maxf(length, 8.0), w * 1.2), 2.5, 0.0, dir.angle())
	Fx.spawn(get_tree(), Fx.G_BURST, to - Vector2(0, LIFT * 0.5), Vector2(r, r) * 2.4, 0.5)
	Parts.burst(get_tree(), Parts.LEAF, to - Vector2(0, LIFT), 5, 120.0, -PI * 0.5, 2.6, LEAF, 7.0, 1.1)


## combat-normal.js tackle: a cada `combo` toques, um Derribo (×1,8 de dano, arco ×1,2).
func _tackle(s: int, aim: float, dmg: float, col: Color) -> void:
	var n := _combo[s] + 1
	var big := n >= int(_num(s, "combo", 3.0))
	_combo[s] = 0 if big else n
	if big:
		_melee(s, aim, dmg * COMBO_DMG, col, COMBO_ARC)
		if _num(s, "shock", 0.0) > 0.0:
			# Evoluído: uma onda de choque logo à frente.
			var ahead := _player.global_position + Vector2.from_angle(aim) * float(Balance.evo["shock_ahead"])
			_queue(PEND_SHOCK, ahead, dmg * float(Balance.evo["shock_dmg"]), float(Balance.evo["shock_delay"]), float(s))
	else:
		_melee(s, aim, dmg, col)


func _tackle_shock(s: int, center: Vector2, dmg: float) -> void:
	var r := float(Balance.evo["shock_radius"]) * Combat.area_mul(_player)
	_blast(center, r, dmg, s)
	_shock_fx(center, r)


## Golpe Corporal evoluído (combat-normal.js gigaImpact): há Revancha para gastar? Só quem a acumula (o jogador).
func _grit_full() -> bool:
	return _player.has_method("spend_grit") and int(_player.get("grit")) >= int(Balance.evo["giga_grit"])


## Gasta toda a Revancha num golpe em volta, mais forte e maior, que atordoa.
func _giga(s: int, aim: float, dmg: float, col: Color) -> void:
	_rage_fx()
	_giga_now = true
	_melee(s, aim, dmg * float(Balance.evo["giga_dmg"]), col, TAU, 0, float(Balance.evo["giga_radius"]), float(Balance.evo["giga_stun"]))
	_giga_now = false
	_player.call("spend_grit")


## Superdente (combat-normal.js superFang): morde só o de mais vida no arco (no empate, o mais perto). Evoluído, morde
## de novo logo depois.
func _super_fang(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var r := _rad(s, 50.0)
	var half := minf(_num(s, "arc", 1.13), TAU) * 0.5
	var best := Combat.NONE
	var best_hp := -1.0
	var best_d := INF
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		if absf(angle_difference(aim, to.angle())) > half and to.length() > Combat.radius(ref):
			continue
		var life_ := Combat.hp(ref)
		var d := to.length_squared()
		if life_ > best_hp + 0.000001 or (absf(life_ - best_hp) <= 0.000001 and d < best_d):
			best = ref
			best_hp = life_
			best_d = d
	var dir := Vector2.from_angle(aim)
	_pose(PoseKind.LUNGE, dir * 8.0, 0.18)
	if best == Combat.NONE:
		# Desenho: mordida no ar, à frente, menor e sem pedaço.
		Fx.spawn(get_tree(), Fx.NE_FANG, origin + Vector2(dir.x, dir.y * 0.85) * r * 0.7 - Vector2(0, LIFT), Vector2(34, 34), 0.3)
		return
	if _num(s, "bite2", 0.0) > 0.0:
		var before := _pend_n
		_queue(PEND_BITE, origin, dmg, float(Balance.evo["bite_delay"]), float(s))
		if _pend_n > before:
			_pend_ref[_pend_n - 1] = best
	_bite(s, best, dmg)


## Uma mordida: o dano do golpe mais um pedaço da vida atual do alvo, com teto (menor nos chefes).
## `second` só muda o desenho (a segunda mordida do evoluído).
func _bite(s: int, ref: int, dmg: float, second: bool = false) -> void:
	var cap := dmg * _num(s, "fangCap", 3.0) * (float(Balance.evo["fang_boss"]) if Combat.is_heavy(ref) else 1.0)
	var before := Combat.hp(ref)
	var piece := minf(_num(s, "fang", 0.0) * before, cap)
	var spot := Combat.pos(ref)
	var body := Combat.radius(ref)
	Combat.strike(ref, dmg + piece, _names[s], _prof[s])
	_bite_fx(spot, body, piece / maxf(before, 1.0), second)


## Explosão (combat-normal.js boom): paga uma parte da vida (nunca mata), ganha Revancha e solta o anel.
func _explode(s: int, dmg: float) -> void:
	if _player.has_method("pay_boom"):
		var hp0 := float(_player.get("hp"))
		_player.call("pay_boom", _num(s, "hpCost", 0.0), int(_num(s, "gritGain", 0.0)))
		_boom_cost_fx(hp0 - float(_player.get("hp")))
	_pulse(s, dmg, _tints[s])
	_boom_fx(s)
	Cam.kick_in(get_tree(), 5.0)


## Reação em cadeia (Explosão evoluída): quem morre no estouro estoura pequeno. Uma geração só.
func _chain_boom(s: int, center: Vector2, dmg: float) -> void:
	var r := float(Balance.evo["chain_radius"]) * Combat.area_mul(_player)
	_blast(center, r, dmg * float(Balance.evo["chain_dmg"]), s)
	# Desenho: estouro pequeno, com teto por tique (pode haver dezenas no mesmo quadro).
	if _pops_left > 0:
		_pops_left -= 1
		Fx.spawn(get_tree(), Fx.NE_POP, center - Vector2(0, LIFT * 0.5), Vector2.ONE * r * 2.4, 0.38)
		Parts.burst(get_tree(), Parts.SPARK, center - Vector2(0, LIFT * 0.5), 3, 130.0, -PI * 0.5, TAU, SPARK_HOT, 2.0, 0.3, center.y + 4.0)


## Hiper-raio evoluído (combat-normal.js prism): no fim do alcance o raio se abre em três raios curtos.
func _prism(s: int, from: Vector2, aim: float, dmg: float, w: float) -> void:
	var e: Dictionary = Balance.evo
	var length := float(e["prism_len"])
	var wide := maxf(float(e["prism_min_width"]), w * float(e["prism_width"]))
	for k in 3:
		var a := aim + float(k - 1) * float(e["prism_angle"])
		var dir := Vector2.from_angle(a)
		var to := from + dir * length
		var n := Combat.each_in_circle(from + dir * length * 0.5, length * 0.5 + wide, _foes)
		for q in n:
			var ref := _foes[q]
			var reach_ := wide * 0.5 + Combat.radius(ref)
			if ShotSystem._seg_dist2(from, to, Combat.pos(ref)) <= reach_ * reach_:
				Combat.strike(ref, dmg * float(e["prism_dmg"]), _names[s], _prof[s])
	# O desenho sai com o do raio (_prism_fx), na ponta do raio desenhado.
	_prism_due = true


## combat.js chain: acerta o mais perto (até 280 px) e salta `count` vezes para o mais perto ainda não
## atingido a até `radius` do último, com 85% do dano a cada salto.
func _chain(s: int, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var carry := _num(s, "carry", 0.0) > 0.0
	# Psicocolisão (psyChain): começa no mais confuso e a cadeia passa a confusão.
	var cur := _most_confused(origin, CHAIN_REACH, 0) if carry else Combat.nearest_ref(origin, CHAIN_REACH)
	var prev_conf := 1
	if cur == Combat.NONE:
		return
	var n := mini(maxi(1, int(_num(s, "count", 1.0))), CHAIN_MAX)
	var jump := _rad(s, 140.0)
	var hex_fx := _type(s) == "ghost" ## só o desenho (golpes-fantasma, T6): o Feitiço deixa o raio elétrico
	var hex_evo := hex_fx and _num(s, "curse", 0.0) > 0.0
	Cam.kick_in(get_tree(), 2.0)
	var k := 1.0
	var from := origin
	var done := 0
	for i in n:
		if cur == Combat.NONE:
			break
		_done[done] = cur
		done += 1
		var to := Combat.pos(cur)
		if carry:
			prev_conf = _chain_hit(s, cur, dmg * k, prev_conf)
		else:
			Combat.strike(cur, dmg * k, _names[s], _prof[s])
		if hex_fx:
			# Feitiço (golpes-fantasma, T6): fios de maldição de alvo em alvo e o olho que abre em cada um.
			GhostFx.hex(get_tree(), from, to, float(i) * STRIKE_GAP, hex_evo)
		elif not carry:
			# fx.js arcBolt (spread 0,72, 0,32 s) do jogador ao 1º alvo e de alvo em alvo.
			_strike(from - Vector2(0, LIFT), to - Vector2(0, LIFT), float(i) * STRIKE_GAP, 2.0 if i == 0 else 1.5, to.y)
		else:
			# Psicocolisão (T3): fita que ondula de alvo a alvo e estalo em cada um.
			var gap := to - from
			var dl := float(i) * STRIKE_GAP
			Fx.spawn(get_tree(), Fx.P_LINK, (from + to) * 0.5 - Vector2(0, LIFT), Vector2(gap.length() + 16.0, 16.0), 0.4, 0.0, gap.angle(), null, 0.0, dl)
			Fx.spawn(get_tree(), Fx.P_SNAP, to - Vector2(0, LIFT), Vector2(40, 40), 0.3, 0.0, 0.0, null, 0.0, dl + 0.12)
		k *= CHAIN_FALL
		from = to
		var best := Combat.NONE
		var bd := jump * jump
		var m := Combat.each_in_circle(to, jump, _foes)
		for j in m:
			var ref := _foes[j]
			if _was_done(ref, done):
				continue
			var d := to.distance_squared_to(Combat.pos(ref))
			if d < bd:
				bd = d
				best = ref
		cur = best
	if done == 0:
		return
	var last := _done[done - 1]
	# Psicocolisão evoluída: a cadeia volta ao primeiro (laço) e o último entra em Desvarío na hora.
	if _num(s, "loop", 0.0) > 0.0 and done > 1 and Combat.is_alive(_done[0]):
		var back := Combat.pos(_done[0])
		_chain_hit(s, _done[0], dmg * k, prev_conf)
		var gap := back - from
		var dl := float(done) * STRIKE_GAP
		Fx.spawn(get_tree(), Fx.P_LINK, (from + back) * 0.5 - Vector2(0, LIFT), Vector2(gap.length() + 16.0, 16.0), 0.4, 0.0, gap.angle(), null, 0.0, dl)
		# O laço: a fita dá a volta no primeiro e aperta quando a cadeia chega de volta.
		Fx.spawn(get_tree(), Fx.PE_LOOP, back - Vector2(0, LIFT), Vector2.ONE * LOOP_FX_PX, 0.6, 0.0, 0.0, null, 0.0, dl + 0.1)
	if _num(s, "forceDesv", 0.0) > 0.0 and Combat.is_alive(last):
		Combat.force_desv(last, dmg)
		# Desvarío na hora: olho em espiral com rachaduras sobre o último da cadeia.
		var spot := Combat.pos(last) - Vector2(0, LIFT + 6.0)
		var dl := float(done - 1) * STRIKE_GAP + 0.12
		Fx.spawn(get_tree(), Fx.PE_DESV, spot, Vector2.ONE * DESV_FX_PX, 0.6, 0.0, 0.0, null, 0.0, dl)
		Fx.spawn(get_tree(), Fx.L_FLASH, spot, Vector2.ONE * DESV_FX_PX, 0.25, Fx.LIGHT_PSYCHIC, 0.0, null, 0.0, dl)


## Um salto da Psicocolisão: fere e leva a confusão do anterior menos 1 (o golpe já põe 1). Devolve a que ficou no alvo.
func _chain_hit(s: int, ref: int, dmg: float, prev_conf: int) -> int:
	Combat.strike(ref, dmg, _names[s], _prof[s])
	var need := maxi(1, prev_conf - 1)
	if Combat.is_alive(ref) and need > 1:
		Combat.confuse(ref, need - 1, dmg)
	return maxi(1, Combat.conf_stacks(ref))


## Raio que cai de `a` até `b` (T3b): líder, clarão de retorno, piscadas e brasa; luz ao longo
## do canal, clarão e luz no chão no alvo, e faíscas que quicam (no chão `floor_y`).
func _strike(a: Vector2, b: Vector2, delay: float, thick: float, floor_y: float, halo: bool = true) -> void:
	var len := a.distance_to(b)
	if len < 4.0:
		return
	var ang := (b - a).angle()
	var mid := (a + b) * 0.5
	Fx.spawn(get_tree(), Fx.E_STRIKE, mid, Vector2(len + BOLT_MARGIN * 2.0, 2.0 * (16.0 * 1.45 + 22.0 + 12.0)), STRIKE_LIFE, thick, ang, null, 0.0, delay)
	if halo:
		Fx.spawn(get_tree(), Fx.L_STREAK, mid, Vector2(len, 44.0), 0.3, Fx.LIGHT_ELECTRIC, ang, null, 0.0, delay + 0.09)
	Fx.spawn(get_tree(), Fx.L_FLASH, b, Vector2(64, 64), 0.25, Fx.LIGHT_WHITE, 0.0, null, 0.0, delay + 0.09)
	Fx.spawn(get_tree(), Fx.L_GROUND, Vector2(b.x, floor_y), Vector2(70, 30), 0.35, Fx.LIGHT_ELECTRIC, 0.0, null, 0.0, delay + 0.09)
	_queue_sparks(b, floor_y, delay + 0.09)


func _queue_sparks(at_: Vector2, floor_y: float, delay: float) -> void:
	_queue(PEND_SPARKS, at_, floor_y, delay, 0.0)


func _queue(kind_: int, at_: Vector2, floor_y: float, delay: float, par: float) -> void:
	if delay <= 0.0:
		_fire_pending(kind_, at_, floor_y, par)
		return
	if _pend_n >= PEND:
		return
	_pend_t[_pend_n] = delay
	_pend_at[_pend_n] = at_
	_pend_floor[_pend_n] = floor_y
	_pend_kind[_pend_n] = kind_
	_pend_par[_pend_n] = par
	_pend_n += 1


func _fire_pending(kind_: int, at_: Vector2, floor_y: float, par: float, ref: int = Combat.NONE) -> void:
	match kind_:
		PEND_WELL:
			if _player and is_instance_valid(_player):
				_well_twin(int(par), at_, floor_y)
		PEND_DIG:
			if _player and is_instance_valid(_player):
				_dig_emerge(int(par), at_, floor_y)
		PEND_SHOCK:
			if _player and is_instance_valid(_player):
				_tackle_shock(int(par), at_, floor_y)
		PEND_BITE:
			if _player and is_instance_valid(_player) and Combat.is_alive(ref):
				_bite(int(par), ref, floor_y, true)
		PEND_BOOM:
			if _player and is_instance_valid(_player):
				_explode(int(par), floor_y)
		PEND_PULL:
			if _player and is_instance_valid(_player):
				_psy_pull(int(par), floor_y)
		PEND_STOMP:
			if _player and is_instance_valid(_player):
				_stomp_wave(int(par), at_, floor_y)
		PEND_TWIN:
			if _player and is_instance_valid(_player):
				_dynamic_twin(int(par), at_, floor_y)
		PEND_CRACK:
			if _player and is_instance_valid(_player):
				_crack(int(par), at_, floor_y)
		PEND_WRECK:
			if _player and is_instance_valid(_player):
				_wreck_blast(int(par), at_, floor_y, _rad(int(par), 90.0) * float(Balance.rock["wreck_redo_r"]), true)
		PEND_CAGE:
			if _player and is_instance_valid(_player):
				_cage_burst(int(par), at_, floor_y)
		PEND_MACH:
			if _player and is_instance_valid(_player):
				var ms := int(par)
				_mach_leg(ms, at_.x, at_.y, _tints[ms], int(floor_y), maxi(1, int(_num(ms, "burst", 1.0))))
		PEND_REDASH:
			if _player and is_instance_valid(_player):
				_redash(int(par), floor_y)
		PEND_BRAVE:
			if _player and is_instance_valid(_player):
				_brave_go(int(par), floor_y)
		PEND_SHARD:
			# O fragmento do Meteoro do Dragão chega: fere o alvo (que pode ter morrido no caminho) e, evoluído, estoura.
			if _player and is_instance_valid(_player) and Combat.is_alive(ref):
				var sh := int(par)
				var landed := Combat.pos(ref)
				Combat.strike(ref, floor_y, _names[sh], _prof[sh])
				var br := _num(sh, "fragBlast", 0.0)
				DragonFx.shard_hit(get_tree(), landed, br)
				if br > 0.0:
					_frag_blast(sh, landed, br, floor_y, ref)
		PEND_TAIL:
			if _player and is_instance_valid(_player):
				_tail_back(int(par), at_, floor_y)
		PEND_ROLL:
			if _player and is_instance_valid(_player):
				_roll_cloud(int(par), float(_player.get("aim")), at_.x)
		PEND_BACK:
			if _player and is_instance_valid(_player):
				_spirit_back(at_, int(par))
		PEND_ECHO:
			if _player and is_instance_valid(_player):
				_echo_ring(int(par), int(at_.x), int(at_.y), floor_y)
		PEND_MELEE:
			if _player and is_instance_valid(_player):
				var s := int(par)
				_melee(s, float(_player.get("aim")), at_.x, _tints[s], 1.0, int(at_.y))
		PEND_SPARKS:
			Parts.burst(get_tree(), Parts.SPARK, at_, 10, 170.0, -PI * 0.5, 2.8, SPARK_HOT, 2.0, 0.45, floor_y)
		PEND_SLAM:
			# Aterrissagem da Pancada: rachadura, onda no chão, poeira em anel, detritos e tremor.
			var r := floor_y
			var red := par > 0.5
			Fx.spawn(get_tree(), Fx.N_CRACK, at_, Vector2.ONE * (r * 1.8 + 8.0), 1.2, 1.0 if red else 0.0)
			Fx.spawn(get_tree(), Fx.N_SHOCK, at_, Vector2.ONE * (r * 2.0 + 8.0), 0.45)
			Fx.spawn(get_tree(), Fx.L_GROUND, at_, Vector2(r * 2.0, r * 0.9), 0.3, Fx.LIGHT_WARM)
			for k in 8:
				var a := float(k) * TAU / 8.0
				Parts.burst(get_tree(), Parts.DUST, at_ + Vector2(cos(a), sin(a) * 0.45) * 8.0, 1, 90.0, a, 0.4, DUST_RED if red else DUST, 12.0, 0.6)
			Parts.burst(get_tree(), Parts.DEBRIS, at_ - Vector2(0, 4), 10, 190.0, -PI * 0.5, 2.4, DEBRIS, 2.0, 0.7, at_.y + 6.0)
			Cam.kick_in(get_tree(), 5.0)
			if par > 1.5:
				_giga_land_fx(at_, r)


func _tick_pending(delta: float) -> void:
	var i := _pend_n - 1
	while i >= 0:
		_pend_t[i] -= delta
		if _pend_t[i] <= 0.0:
			_fire_pending(_pend_kind[i], _pend_at[i], _pend_floor[i], _pend_par[i], _pend_ref[i])
			var last := _pend_n - 1
			_pend_t[i] = _pend_t[last]
			_pend_at[i] = _pend_at[last]
			_pend_floor[i] = _pend_floor[last]
			_pend_kind[i] = _pend_kind[last]
			_pend_par[i] = _pend_par[last]
			_pend_ref[i] = _pend_ref[last]
			_pend_n = last
		i -= 1


## Descarga (T3b): o corpo crepita, arcos saltam do Pokémon até os atingidos (em tempos um pouco
## diferentes) e até pontos soltos no ar; luz no chão em volta.
func _discharge_fx(origin: Vector2, r: float, arcs: int) -> void:
	var body := origin - Vector2(0, LIFT)
	for k in arcs:
		var d := fmod(float(k) * 0.037 + _clock_fx * 0.31, 0.1)
		_strike(body, _arc_to[k] - Vector2(0, LIFT), d, 1.0, _arc_to[k].y, false)
	for k in DISCHARGE_LOOSE:
		var a := fmod(_clock_fx * 2.3 + float(k) * 2.1, TAU)
		var to := body + Vector2.from_angle(a) * r * (0.55 + 0.15 * float(k))
		Fx.spawn(get_tree(), Fx.E_STRIKE, (body + to) * 0.5, Vector2(body.distance_to(to) + BOLT_MARGIN * 2.0, 70.0), 0.3, 1.0, (to - body).angle(), null, 0.0, float(k) * 0.05)
	Fx.spawn(get_tree(), Fx.L_GROUND, origin, Vector2(r, r * 0.45) * 2.0, 0.45, Fx.LIGHT_ELECTRIC)
	Fx.spawn(get_tree(), Fx.L_FLASH, body, Vector2(56, 56), 0.2, Fx.LIGHT_ELECTRIC)
	Parts.burst(get_tree(), Parts.EMBER, body, 10, 60.0, 0.0, TAU, SPARK_HOT, 2.0, 0.4)


## Hidrocorte (T2 de visual-agua-planta-fogo): o Pokémon avança e a lâmina solta gotas pela
## tangente do arco.
func _aqua_fx(origin: Vector2, aim: float, r: float, half: float) -> void:
	if not _aqua_both:
		_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 8.0, 0.2)
	for k in 5:
		var a := aim - half + half * 2.0 * float(k) / 4.0
		var at_ := origin - Vector2(0, LIFT) + Vector2.from_angle(a) * r * 0.78
		Parts.burst(get_tree(), Parts.DROP, at_, 2, 150.0, a + PI * 0.5, 0.6, WATER, 3.0, 0.6, origin.y + sin(a) * r * 0.78)


## Hidrocorte evoluído (desenho das evoluções): o corpo dá um pulo curto e se encolhe (as duas lâminas saem dele
## ao mesmo tempo, sem estocada para um lado), com o lampejo azul no meio, a onda no chão e um anel de gotas.
func _aqua_both_fx(origin: Vector2, aim: float, r: float) -> void:
	_pose(PoseKind.HOP, Vector2.ZERO, 0.26, 5.0)
	Fx.spawn(get_tree(), Fx.L_FLASH, origin - Vector2(0, LIFT), Vector2.ONE * r * 1.6, 0.22, Fx.LIGHT_PARALYSIS)
	Fx.spawn(get_tree(), Fx.W_RIPPLE, origin, Vector2(r * 2.2, r * 1.2), 0.45)
	for k in 6:
		var a := aim + PI * 0.5 + float(k) * PI / 3.0
		Parts.burst(get_tree(), Parts.DROP, origin - Vector2(0, LIFT) + Vector2.from_angle(a) * 10.0, 1, 110.0, a, 0.4, WATER, 2.0, 0.4, origin.y + 3.0)


## Hidrobomba (T2): torrente animada, recuo e tremor, borrifo e ondas na ponta, névoa e um rastro
## de chão molhado ao longo do jato.
## `origin` é a boca no chão (`_mouth`); o jato desenha de lá até a ponta.
func _hydro_fx(origin: Vector2, aim: float, length: float, w: float) -> void:
	var dir := Vector2.from_angle(aim)
	Fx.spawn(get_tree(), Fx.W_BEAM, origin + dir * length * 0.5 - Vector2(0, LIFT), Vector2(length, w * 2.2), 0.4, 0.0, aim)
	# Bico (T2 de colisao-e-origem-dos-golpes): a água espirra da boca num leque curto para a frente,
	# com um pouco de névoa, e cai no chão logo à frente do Pokémon.
	var lip := origin - Vector2(0, LIFT)
	Parts.burst(get_tree(), Parts.DROP, lip, 7, 150.0, aim, 0.9, WATER, 2.0, 0.45, origin.y + 6.0)
	Parts.burst(get_tree(), Parts.DUST, lip, 2, 30.0, aim, 0.8, MIST, 8.0, 0.4)
	var tip := origin + dir * length
	Parts.burst(get_tree(), Parts.DROP, tip - Vector2(0, LIFT), 12, 220.0, aim, 1.6, WATER, 3.0, 0.7, tip.y)
	Parts.burst(get_tree(), Parts.DUST, tip - Vector2(0, LIFT), 3, 40.0, aim, 1.2, MIST, 12.0, 0.6)
	Fx.spawn(get_tree(), Fx.W_RIPPLE, tip, Vector2.ONE * w * 2.6, 0.55)
	# Um rastro molhado só, do pé até a ponta, girado no jato.
	Fx.spawn(get_tree(), Fx.M_WET, origin + dir * length * 0.5, Vector2(length + 16.0, w * 1.1), 3.0, 0.0, aim)
	_pose(PoseKind.RECOIL, -dir * 7.0, 0.3)
	Cam.kick_in(get_tree(), 3.0)


## Investida (T3b): o Pokémon avança e volta; clarão e faíscas no contato e poeira chutada dos pés.
## Derribo: avanço maior, onda no chão, detritos e tremor.
func _tackle_fx(center: Vector2, aim: float, r: float, arc: float, big: bool) -> void:
	var dir := Vector2.from_angle(aim)
	var feet := _player.global_position
	var hit := center + dir * r * 0.7
	_pose(PoseKind.LUNGE, dir * (16.0 if big else 9.0), 0.3 if big else 0.2)
	Fx.spawn(get_tree(), Fx.L_FLASH, hit, Vector2.ONE * (76.0 if big else 40.0), 0.18, Fx.LIGHT_WARM)
	Parts.burst(get_tree(), Parts.SPARK, hit, 10 if big else 5, 150.0, aim, 1.6, Color(1, 1, 1), 2.0, 0.25, feet.y + dir.y * r * 0.7)
	Parts.burst(get_tree(), Parts.DUST, feet - dir * 6.0, 4 if big else 2, 50.0, aim + PI, 1.4, DUST, 10.0, 0.5)
	if not big:
		return
	var ground := feet + dir * r * 0.7
	Fx.spawn(get_tree(), Fx.N_SHOCK, ground, Vector2.ONE * (r * 1.6 + 8.0), 0.45)
	Parts.burst(get_tree(), Parts.DEBRIS, hit, 8, 180.0, -PI * 0.5 + dir.x * 0.6, 2.2, DEBRIS, 2.0, 0.6, ground.y + 4.0)
	Cam.kick_in(get_tree(), 4.0)


## Pancada (T3b): o Pokémon pula e cai; a aterrissagem chega depois do pulo (fila de atrasados).
func _slam_fx(center: Vector2, aim: float, r: float, arc: float) -> void:
	var grit := int(_player.get("grit")) if _player.get("grit") != null else 0
	if _giga_now:
		# Gigaimpacto: pulo mais alto e a queda no lugar, em 360°.
		_pose(PoseKind.HOP, Vector2.ZERO, SLAM_AIR + 0.08, SLAM_HOP * 1.6)
		_queue(PEND_SLAM, _player.global_position, r, SLAM_AIR, 2.0)
		return
	_pose(PoseKind.HOP, Vector2.ZERO, SLAM_AIR + 0.08, SLAM_HOP)
	var land := _player.global_position + Vector2.from_angle(aim) * r * 0.35
	_queue(PEND_SLAM, land, r, SLAM_AIR, 1.0 if grit >= 3 else 0.0)


## Ataque Rápido (T3b): rastro de cópias fantasmas do Pokémon, linhas de velocidade, poeira na saída
## e na chegada, e o corte no fim.
func _quick_fx(from: Vector2, aim: float, length: float) -> void:
	var dir := Vector2.from_angle(aim)
	var to := from + dir * length
	if _player.has_method("afterimage"):
		_player.call("afterimage", from, to, 4)
	var side := Vector2(-dir.y, dir.x)
	var d := 0.0
	var k := 0
	while d <= length:
		var off := side * (float((k * 5) % 7) - 3.0) * 4.0
		Fx.spawn(get_tree(), Fx.N_STREAK, from + dir * d + off - Vector2(0, LIFT * 0.8), Vector2(38, 10), 0.22, 0.0, aim)
		d += STREAK_EVERY
		k += 1
	Parts.burst(get_tree(), Parts.DUST, from, 3, 60.0, aim + PI, 1.2, DUST, 10.0, 0.45)
	Parts.burst(get_tree(), Parts.DUST, to, 2, 40.0, aim, 1.6, DUST, 8.0, 0.4)
	Fx.spawn(get_tree(), Fx.L_STREAK, (from + to) * 0.5 - Vector2(0, LIFT * 0.6), Vector2(length + 8.0, 26.0), 0.2, Fx.LIGHT_WHITE, aim)
	var cut := (34.0 + NORMAL_SLASH_PAD) * 2.0
	Fx.spawn(get_tree(), Fx.N_SLASH, to - Vector2(0, LIFT * 0.5), Vector2(cut, cut), 0.22, 2.2, aim)


## Hiper-raio (T3b): feixe com halo laranja, trilha queimada no chão que esfria, brasas nas bordas,
## clarão na boca e na ponta, recuo do Pokémon e tremor.
func _hyper_beam_fx(mouth: Vector2, aim: float, length: float, w: float) -> void:
	var a := roundf(aim / BEAM_SNAP) * BEAM_SNAP
	var dir := Vector2.from_angle(a)
	var hw := maxf(6.0, w * 0.5)
	var mid := mouth + dir * length * 0.5
	Fx.spawn(get_tree(), Fx.N_BEAM, mid, Vector2(length, hw * 2.8 + 8.0), 0.3, hw, a)
	Fx.spawn(get_tree(), Fx.L_STREAK, mid, Vector2(length, hw * 6.0), 0.4, Fx.LIGHT_HYPER, a)
	Fx.spawn(get_tree(), Fx.N_SCORCH, mid + Vector2(0, LIFT), Vector2(length, hw * 2.0 + 8.0), 1.8, hw * 0.8, a)
	Fx.spawn(get_tree(), Fx.L_FLASH, mouth, Vector2(80, 80), 0.22, Fx.LIGHT_HYPER)
	Fx.spawn(get_tree(), Fx.L_FLASH, mouth + dir * length, Vector2(96, 96), 0.3, Fx.LIGHT_HYPER)
	var side := Vector2(-dir.y, dir.x)
	for k in 6:
		var at_ := mouth + dir * length * (0.15 + 0.15 * float(k))
		var sgn := 1.0 if k % 2 == 0 else -1.0
		Parts.burst(get_tree(), Parts.EMBER, at_ + side * sgn * hw, 3, 80.0, (side * sgn).angle(), 0.8, HYPER, 2.0, 0.5)
	if _prism_due:
		_prism_fx(mouth + dir * length, a, w)
	_pose(PoseKind.RECOIL, -dir * 8.0, 0.3)
	Cam.kick_in(get_tree(), 6.0)


## Hiper-raio carregando: brasas puxadas de até 44 px para a boca.
func _charge_suck(aim: float) -> void:
	var mouth := _player.global_position + Vector2(cos(aim) * 26.0, -14.0 + sin(aim) * 14.0)
	for k in 2:
		var a := fmod(_clock_fx * 7.3 + float(k) * 3.1, TAU)
		var start := mouth + Vector2.from_angle(a) * 44.0
		Parts.burst(get_tree(), Parts.EMBER, start, 1, 170.0, a + PI, 0.15, HYPER, 2.0, 0.25)


func _pose(kind_: int, vec: Vector2, dur: float, h: float = 0.0) -> void:
	if _player.has_method("pose"):
		_player.call("pose", kind_, vec, dur, h)


func _was_done(ref: int, n: int) -> bool:
	for i in n:
		if _done[i] == ref:
			return true
	return false


## combat.js thunderWave: leque de 0,72 rad à frente; o alcance cai para 62% nas pontas. Fere e
## paralisa `stun` s (chefe: 35%).
func _thunder_wave(s: int, aim: float, dmg: float, col: Color) -> void:
	var r := _rad(s, 102.0)
	var origin := _player.global_position
	var stun_s := _num(s, "stun", 1.0)
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var p := Combat.pos(ref)
		if not in_wave(origin, p, aim, r, Combat.radius(ref)):
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		if Combat.is_alive(ref):
			Combat.stun(ref, stun_s * (BOSS_STUN if Combat.is_heavy(ref) else 1.0))
	# Visual próprio (T3b): frentes de estática correndo pelo leque e um clarão na boca.
	var o := origin - Vector2(0, LIFT * 0.5)
	var side := (r + PULSE_PAD) * 2.0
	Fx.spawn(get_tree(), Fx.E_WAVE, o, Vector2(side, side), 0.45, 0.0, aim)
	Fx.spawn(get_tree(), Fx.L_FLASH, o + Vector2.from_angle(aim) * 12.0, Vector2(48, 48), 0.18, Fx.LIGHT_PARALYSIS)
	Parts.burst(get_tree(), Parts.SPARK, o + Vector2.from_angle(aim) * 10.0, 8, 170.0, aim, WAVE_ARC, Color(0.6, 0.8, 1.0), 2.0, 0.3, origin.y)


## inWave do web: dentro do leque e do alcance, que encolhe para as pontas.
static func in_wave(origin: Vector2, p: Vector2, aim: float, r: float, body: float) -> bool:
	var to := p - origin
	var dist := to.length()
	if dist > r + body:
		return false
	var off := absf(angle_difference(aim, to.angle()))
	var half := WAVE_ARC * 0.5
	if off > half:
		return false
	var u := minf(1.0, off / half)
	return dist <= r * (0.62 + 0.38 * cos(u * PI * 0.5)) + body


## combat.js spin: `count` giros em volta do jogador, um a cada 0,13 s. Giro Rápido (spinSpd)
## também acelera o jogador (combat-normal.js rapidSpin).
func _spin(s: int, aim: float, dmg: float, col: Color) -> void:
	# Girobola (`inertia`): dano × giroMul (a Defesa de Ferro sobe, a Troca de Marcha desce).
	if _num(s, "inertia", 0.0) > 0.0:
		dmg *= Combat.steel_giro_mul()
	if _num(s, "spinSpd", 0.0) > 0.0 and _player.has_method("rapid_spin"):
		_player.call("rapid_spin", _num(s, "spinSpd", 0.15))
	var i := _add(SPIN, s)
	if i < 0:
		return
	if _id(s) == "rapid-spin":
		# vfx-normal.js shellSpin: casco girando no jogador enquanto os giros duram (+0,3 s).
		var rs := clampf(_rad(s, 62.0) * 0.62, 26.0, 46.0)
		var dur := float(maxi(1, int(_num(s, "count", 1.0)))) * _num(s, "gap", SPIN_GAP) + 0.3
		# O casco é desenhado a cada tique na camada viva (_draw_live) enquanto os giros durarem, mais SHELL_TAIL:
		# segue quem lançou e estica com as voltas extras do evoluído.
		fix_aim[i] = rs
		_shell_tail = 0.0
		_pose(PoseKind.SPIN, Vector2.ZERO, dur - 0.2)
	if _id(s) != "rapid-spin":
		fix_aim[i] = 0.0 ## Enfado: golpes já dados (o crescendo soma por golpe)
	age[i] = 0.0
	tick[i] = 0.0
	every[i] = _num(s, "gap", SPIN_GAP)
	firing[i] = maxi(1, int(_num(s, "count", 1.0)))
	pull[i] = aim ## ângulo do corte
	ghost_vel[i] = _player.global_position ## Giro Rápido evoluído: último lugar,
	width[i] = 0.0 ## px andados desde a última volta extra
	reach[i] = 0.0 ## e voltas extras já dadas
	power[i] = dmg
	tint[i] = col
	_vis[i] = 0.0 ## só o desenho: brilho do casco ao ganhar uma volta


## combat-normal.js bestLine: entre 16 direções e as dos 10 inimigos mais perto, a fileira com mais
## inimigos dentro do raio; no empate, a do inimigo mais perto.
func best_line(origin: Vector2, aim: float, r: float, w: float) -> float:
	var n := Combat.each_in_circle(origin, r + w, _foes)
	if n == 0:
		return aim
	var c := 0
	for k in LINE_ANGLES:
		_cands[c] = float(k) * TAU / float(LINE_ANGLES)
		c += 1
	for k in n:
		_near_d[k] = origin.distance_squared_to(Combat.pos(_foes[k]))
	# Os 10 mais perto, em ordem (seleção simples: n é pequeno e isto roda uma vez por carga).
	var picked := 0
	while picked < LINE_NEAREST and picked < n:
		var bi := -1
		for k in n:
			if _near_d[k] >= 0.0 and (bi < 0 or _near_d[k] < _near_d[bi]):
				bi = k
		_cands[c] = (Combat.pos(_foes[bi]) - origin).angle()
		c += 1
		_near_d[bi] = -1.0
		picked += 1
	var best := aim
	var bs := 0
	var bd := INF
	for ci in c:
		var dir := Vector2.from_angle(_cands[ci])
		var side := Vector2(-dir.y, dir.x)
		var hits := 0
		var md := INF
		for k in n:
			var p := Combat.pos(_foes[k]) - origin
			var rr := Combat.radius(_foes[k])
			var along := p.dot(dir)
			if along < -rr or along > r + rr:
				continue
			if absf(p.dot(side)) > w * 0.5 + rr:
				continue
			hits += 1
			md = minf(md, p.length())
		if hits > bs or (hits == bs and hits > 0 and md < bd):
			bs = hits
			bd = md
			best = _cands[ci]
	return best


# ---------------------------------------------------------------- kinds do T2 (golpes-psiquico-veneno)

## Fere todos a até `r` de `center` com o perfil do golpe; `k` multiplica o dano. (combat.js blast)
## Explosão Lunar (combat-fairy.js moonImpact): +`n` de Fraqueza em todos os que a lua pegou.
func _weak_burst(center: Vector2, r: float, n: int) -> void:
	var m := Combat.each_in_circle(center, r, _burst_foes)
	for k in m:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.weak_apply(ref, n)


## Explosão Lunar evoluída (`shards`): a lua se parte em lascas que saem em X e atravessam um inimigo (40% do dano).
func _moon_shards(i: int) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var s := slot[i]
	var n := int(_num(s, "shards", 0.0))
	var lance: Dictionary = _moves[s].duplicate()
	lance["id"] = _id(s) + "#shard"
	lance["kind"] = "projectile"
	lance["speed"] = SHARD_SPEED
	lance["life"] = SHARD_LIFE
	lance["pierce"] = 1
	lance["homing"] = 0.0
	lance["knock"] = 0.0
	lance["tick"] = 0.0
	for k in n:
		var a := PI * 0.25 + float(k) / float(n) * TAU
		shots.dart(lance, at[i] + Vector2.from_angle(a) * 6.0, a, power[i] * SHARD_DMG, 6.0, tint[i])


## P4/P5: fechadura (mina de Fada) armada mais perto de `p` (índice) ou -1. Só com o golpe equipado.
func _lock_near(p: Vector2) -> int:
	if not has_move("fairy-lock"):
		return -1
	var best := -1
	var best_d := INF
	for j in count:
		if kind[j] != MINE or _id(slot[j]) != "fairy-lock":
			continue
		var d := at[j].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = j
	return best


## P4: a lua que cai numa fechadura a dispara, e quem já estava preso leva +30% de dano.
func _moon_lock(spot: Vector2, r: float, dmg: float, s: int) -> void:
	if not has_move("fairy-lock"):
		return
	var lk := _lock_near(spot)
	if lk >= 0 and at[lk].distance_squared_to(spot) <= 900.0:
		tick[lk] = 0.0
		FairyFx.lock_cross(get_tree(), at[lk], true) # só o desenho (T6): a lua dispara a fechadura
	var m := Combat.each_in_circle(spot, r, _burst_foes)
	for k in m:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if Combat.is_stunned(ref) and spot.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, dmg * float(Balance.fairy["lock_moon_mul"]), _names[s], _prof[s])


## P5: atravessar uma fechadura (a investida ou o inimigo lançado) a dispara.
func _lock_cross(a: Vector2, b: Vector2) -> void:
	if not has_move("fairy-lock"):
		return
	for j in count:
		if kind[j] == MINE and _id(slot[j]) == "fairy-lock" and ShotSystem._seg_dist2(a, b, at[j]) <= reach[j] * reach[j]:
			tick[j] = 0.0
			FairyFx.lock_cross(get_tree(), at[j], false) # só o desenho (T6): a investida dispara a fechadura


## Fechadura evoluída (`lockPull`): antes de estourar, puxa para o anel quem está num raio 1,6× maior (chefes, pouco).
func _lock_pull(center: Vector2, r: float) -> void:
	var m := Combat.each_in_circle(center, r * LOCK_PULL_R, _burst_foes)
	for k in m:
		var ref := _burst_foes[k]
		var to := center - Combat.pos(ref)
		var d := to.length()
		if d < 4.0:
			continue
		Combat.displace(ref, to * LOCK_PULL_K * (0.25 if Combat.is_heavy(ref) else 1.0))


## Fechadura de Fada (combat-fairy.js fairyLock): quem está dentro do anel fica preso `stun` s (chefes ×0,35).
func _lock_stun(center: Vector2, r: float, secs: float) -> void:
	var m := Combat.each_in_circle(center, r, _burst_foes)
	for k in m:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr and Combat.is_alive(ref):
			Combat.stun(ref, secs * (LOCK_BOSS if Combat.is_heavy(ref) else 1.0))


## Limite de 3 s por inimigo do clarão que atordoa: lembra os últimos `DAZZLE_MEM` atordoados (anel de capacidade fixa).
func _dazzle_ok(ref: int) -> bool:
	for k in DAZZLE_MEM:
		if _dazzle_ref[k] == ref and _clock_fx - _dazzle_at[k] < DAZZLE_GAP:
			return false
	_dazzle_ref[_dazzle_next] = ref
	_dazzle_at[_dazzle_next] = _clock_fx
	_dazzle_next = (_dazzle_next + 1) % DAZZLE_MEM
	return true


## Brincadeira Brutal evoluída (combat-fairy.js rollCloud): a nuvem sai rolando 150 px para a frente, 80% do dano, ferindo a cada 0,2 s
## tudo o que cruza.
func _roll_cloud(s: int, aim: float, dmg: float) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var cloud: Dictionary = _moves[s].duplicate()
	cloud["id"] = _id(s) + "#roll"
	cloud["kind"] = "projectile"
	cloud["speed"] = ROLL_SPEED
	cloud["life"] = ROLL_REACH / ROLL_SPEED
	cloud["pierce"] = 999
	cloud["homing"] = 0.0
	cloud["tick"] = 0.2
	cloud["knock"] = 0.0
	var r := _rad(s, 55.0) * 0.55
	shots.dart(cloud, _player.global_position + Vector2.from_angle(aim) * _rad(s, 55.0) * 0.6, aim, dmg * ROLL_DMG, r, _tints[s])
	FairyFx.roll_start(get_tree(), _player.global_position + Vector2.from_angle(aim) * _rad(s, 55.0) * 0.6, aim) # só o desenho (T6)


func _blast(center: Vector2, r: float, dmg: float, s: int, prof: int = -2) -> void:
	var p := _prof[s] if prof == -2 else prof
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, dmg, _names[s], p)


## combat.js shove: fere todos em volta e empurra para fora (`knock`, padrão 300). O port não tem
## empurrão amortecido: aplica de uma vez o deslocamento total, knock ÷ ln(1/0,0015). Chefe não.
func _shove(s: int, dmg: float, col: Color) -> void:
	var base_dmg := dmg ## só o desenho (golpes-sombrio, T6): quanto a Retaliação devolveu além do mínimo
	# Retaliação (`payback`): devolve `payK` do dano sofrido nos últimos `payWindow` s (no mínimo o dano do golpe).
	if _num(s, "payback", 0.0) > 0.0:
		dmg = maxf(dmg, Combat.recent_hurt(_num(s, "payWindow", 4.0)) * _num(s, "payK", 0.5))
		# Par Retaliação + Afiar Garras: cada acúmulo do potenciador soma 10% ao dano devolvido.
		dmg *= 1.0 + float(Balance.dark["pair_payback_claws"]) * float(_stacks(&"hone-claws"))
		_pose(PoseKind.HOP, Vector2.ZERO, 0.3)
	if _num(s, "vacuum", 0.0) > 0.0:
		_vacuum(s, dmg, col)
		return
	if _num(s, "echo", 0.0) > 0.0 and _type(s) == "fairy":
		_echo(s, dmg)
		return
	var r := _rad(s, 90.0)
	# Corpo Pesado: a Defesa de Ferro soma dano (`lastroDmg`) e alcance (`lastroR`) por acúmulo.
	if _num(s, "lastroDmg", 0.0) > 0.0:
		dmg *= 1.0 + _num(s, "lastroDmg", 0.0) * float(Combat.steel_lastro())
		r *= Combat.steel_spike_mul(_num(s, "lastroR", 0.0))
		_pose(PoseKind.HOP, Vector2.ZERO, 0.3)
	var origin := _player.global_position
	var push := _num(s, "knock", 300.0) / KNOCK_DECAY
	if _num(s, "deflect", 0.0) > 0.0:
		Combat.clear_shots(origin, r) ## Remoinho: desfaz os tiros inimigos comuns no raio
		_cleared_fx(PUFF_CAP)
	if _num(s, "windWall", 0.0) > 0.0:
		_wind_wall(s, r, col)
	var n := Combat.each_in_circle(origin, r, _foes)
	var struck := 0
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		var rr := r + Combat.radius(ref)
		if to.length_squared() > rr * rr:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		_struck[struck] = ref
		struck += 1
		if Combat.is_alive(ref) and not Combat.is_heavy(ref) and to.length_squared() > 0.01:
			Combat.displace(ref, to.normalized() * push * Combat.knock_mul(ref))
	if _num(s, "shock", 0.0) > 0.0:
		_shock_add(s, origin, r, dmg * SHOCK_MUL)
	if _num(s, "pullBack", 0.0) > 0.0:
		_queue(PEND_PULL, origin, dmg * float(Balance.evo["pull_dmg"]), float(Balance.evo["pull_delay"]), float(s))
	if _num(s, "equalize", 0.0) > 0.0:
		_equalize(struck)
		# Extrassensorial (T3): anel duplo que abre ondulando e luz rosa.
		Fx.spawn(get_tree(), Fx.P_WAVE, origin, Vector2(r * 2.0, r * 2.0 / 1.6), 0.45)
		Fx.spawn(get_tree(), Fx.L_FLASH, origin - Vector2(0, LIFT), Vector2(r * 1.6, r * 1.6), 0.25, Fx.LIGHT_PSYCHIC)
	elif _type(s) == "flying":
		_gale_fx(origin, r)
	elif _type(s) == "fighting":
		FightFx.vacuum_wave(get_tree(), origin, r)
	elif _id(s) == "heavy-slam":
		# Corpo Pesado (golpes-aco, T6): a queda racha o chão; maior com o lastro.
		SteelFx.slam(get_tree(), origin, r, clampf(float(Combat.steel_lastro()) / 5.0, 0.0, 1.0))
	elif _id(s) == "payback":
		# Retaliação (golpes-sombrio, T6): espinhos de sombra em volta; mais altos e rubros quanto mais devolve.
		DarkFx.payback(get_tree(), origin, r, clampf((dmg / maxf(base_dmg, 1.0) - 1.0) / 2.0, 0.0, 1.0))
	elif _id(s) == "avalanche":
		# Avalanche (golpes-gelo, T6): muralha de neve com blocos de gelo que rolam para fora.
		IceFx.avalanche(get_tree(), origin, r, _evolved(s))
	else:
		_mark(M_RING, origin, origin, r, 0.0, 0.0, 0.35, col)


## Voz Desarmante (combat-fairy.js voiceEcho): `echo` anéis, o 1º já e os outros a cada 0,18 s, de 50% a 100% do raio; cada um
## fere e empurra quem está dentro.
func _echo(s: int, dmg: float) -> void:
	var n := maxi(1, int(_num(s, "echo", 1.0)))
	_echo_hits.clear()
	_echo_ring(s, 0, n, dmg)
	for k in range(1, n):
		_queue(PEND_ECHO, Vector2(float(k), float(n)), dmg, float(k) * VOICE_GAP, float(s))


func _echo_ring(s: int, idx: int, n: int, dmg: float) -> void:
	if has_move("play-rough"):
		# P3 Brincadeira + Voz: cada anel incha a nuvem da briga por 1 s (+20% de raio, até +60%).
		_swell = mini(int(Balance.fairy["voice_cloud_max"]), _swell + 1)
		_swell_t = float(Balance.fairy["voice_cloud_dur"])
	var frac := 1.0 if n <= 1 else 0.5 + 0.5 * float(idx) / float(n - 1)
	var r := _rad(s, 90.0) * frac
	var origin := _player.global_position
	var push := _num(s, "knock", 140.0) / KNOCK_DECAY
	var m := Combat.each_in_circle(origin, r, _foes)
	for k in m:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		var rr := r + Combat.radius(ref)
		if to.length_squared() > rr * rr:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		# Voz evoluída (`charmMax`): quem recebe 3 anéis fica com a Fraqueza no máximo (chefes só +2).
		if _num(s, "charmMax", 0.0) > 0.0 and Combat.is_alive(ref):
			var got := int(_echo_hits.get(ref, 0)) + 1
			_echo_hits[ref] = got
			if got == 3:
				Combat.weak_apply(ref, 2 if Combat.is_heavy(ref) else Balance.weak_cap)
				FairyFx.charm_max(get_tree(), Combat.pos(ref)) # só o desenho (T6)
		if Combat.is_alive(ref) and not Combat.is_heavy(ref) and to.length_squared() > 0.01:
			Combat.displace(ref, to.normalized() * push * Combat.knock_mul(ref))
	# Voz Desarmante (golpes-fada, T6): anel sonoro lavanda com notas; evoluída, corações.
	FairyFx.echo_ring(get_tree(), origin, r, idx, n, _num(s, "charmMax", 0.0) > 0.0)


## Fúria do Dragão evoluída (combat-dragon.js dragonFork): do raio saem `fork` chamas que se curvam até os mais feridos a até
## 80 px da linha a→b, cada uma com 60% do dano do raio.
func _fork(s: int, a: Vector2, b: Vector2, hit: float) -> void:
	var want := mini(int(_num(s, "fork", 0.0)), Combat.PREY_MAX)
	var half := a.distance_to(b) * 0.5 + 90.0
	var m := Combat.each_in_circle((a + b) * 0.5, half, _burst_foes)
	var got := 0
	for k in m:
		var ref := _burst_foes[k]
		var p := Combat.pos(ref)
		var rr := 80.0 + Combat.radius(ref)
		if _seg_near(a, b, p).distance_squared_to(p) > rr * rr:
			continue
		var lost := Combat.dragon_lost(ref)
		var at_ := got
		while at_ > 0 and lost > _fork_key[at_ - 1]:
			at_ -= 1
		if at_ >= want:
			continue
		var j := mini(got, want - 1)
		while j > at_:
			_fork_key[j] = _fork_key[j - 1]
			_prey_out[j] = _prey_out[j - 1]
			j -= 1
		_fork_key[at_] = lost
		_prey_out[at_] = ref
		if got < want:
			got += 1
	for k in got:
		var p := Combat.pos(_prey_out[k])
		DragonFx.fork(get_tree(), _seg_near(a, b, p), p)
		Combat.strike(_prey_out[k], hit * 0.6, _names[s], _prof[s])


## Extrassensorial (mindWave): com 2 ou mais atingidos, quem está abaixo da média (arredondada)
## da confusão do grupo sobe até ela.
func _equalize(n: int) -> void:
	var live := 0
	var sum := 0
	for k in n:
		if Combat.is_alive(_struck[k]):
			live += 1
			sum += Combat.conf_stacks(_struck[k])
	if live < 2:
		return
	var want := roundi(float(sum) / float(live))
	for k in n:
		var ref := _struck[k]
		if not Combat.is_alive(ref):
			continue
		var c := Combat.conf_stacks(ref)
		if c < want:
			Combat.confuse(ref, want - c, 0.0)


## O mais confuso a até `reach` (empate: o mais perto). Sem confuso: o mais perto. (mostConf)
func _most_confused(center: Vector2, reach_: float, skip_n: int) -> int:
	var n := Combat.each_in_circle(center, reach_, _foes)
	var best := Combat.NONE
	var bc := -1
	var bd := INF
	for k in n:
		var ref := _foes[k]
		if _was_done(ref, skip_n):
			continue
		var c := Combat.conf_stacks(ref)
		var d := center.distance_squared_to(Combat.pos(ref))
		if c > bc or (c == bc and d < bd):
			bc = c
			bd = d
			best = ref
	return best


## Psicorraio (mindAim): o mais confuso a até ±1,05 rad da mira; sem confuso, a mira não muda.
func _focus_aim(origin: Vector2, aim: float, reach_: float) -> float:
	var n := Combat.each_in_circle(origin, reach_, _foes)
	var best := Combat.NONE
	var bc := 0
	var bd := INF
	for k in n:
		var ref := _foes[k]
		var c := Combat.conf_stacks(ref)
		if c <= 0:
			continue
		var to := Combat.pos(ref) - origin
		if absf(angle_difference(aim, to.angle())) > FOCUS_ARC:
			continue
		var d := to.length_squared()
		if c > bc or (c == bc and d < bd):
			bc = c
			bd = d
			best = ref
	return (Combat.pos(best) - origin).angle() if best != Combat.NONE else aim


## Puxa o alvo `d` px para o centro, parando a `gap` px; chefe 20% (combat-psychic.js tug).
func _tug(ref: int, center: Vector2, d: float, gap: float) -> void:
	var to := center - Combat.pos(ref)
	var len := to.length()
	if len < gap:
		return
	var k := minf(d * (TUG_BOSS if Combat.is_heavy(ref) else 1.0), len - gap)
	if k > 0.0:
		Combat.displace(ref, to / len * k)


## Bola de Névoa (mistDrop): névoa no ponto do acerto (raio `radius`, `dur` s), com `mistDmg` (em
## proporção ao dano da bola) a cada 0,5 s; confunde quem tem menos de 4. No máximo 6.
func mist(at_: Vector2, ball_dmg: float, move: Dictionary) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var s := _slot(move)
	var i := _add(FOG, s)
	if i < 0:
		return
	at[i] = at_
	age[i] = 0.0
	life[i] = _num(s, "dur", 2.0)
	tick[i] = MIST_FIRST
	reach[i] = _rad(s, 40.0)
	power[i] = ball_dmg * _num(s, "mistDmg", 3.0) / maxf(_num(s, "dmg", 1.0), 0.001)
	width[i] = ball_dmg ## o colapso da evolução bate com o dano da bola
	tint[i] = Color(0.6, 0.53, 0.77)
	_cap_kind(FOG, s, MIST_CAP)
	# A bola se desfaz numa bruma que fica girando no lugar.
	var r := reach[i]
	Fx.spawn(get_tree(), Fx.P_MIST, at_ - Vector2(0, 4), Vector2(r * 2.1, r * 1.7), life[i])
	Fx.spawn(get_tree(), Fx.P_SNAP, at_ - Vector2(0, LIFT), Vector2(44, 44), 0.3)
	Parts.burst(get_tree(), Parts.MOTE, at_ - Vector2(0, LIFT), 4, 50.0, -PI * 0.5, TAU, PSY_PALE, 3.0, 0.8)


## Sopro do Dragão evoluído (combat-dragon.js dragonEmber): a baforada que chega ao fim do alcance fica `curtain` s como brasa
## flutuante, que fere com 40% do dano dela a cada 0,3 s (até 24 brasas por golpe).
func ember(move: Dictionary, at_: Vector2, puff_dmg: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var s := _slot(move)
	var i := _add(EMBER, s)
	if i < 0:
		return
	at[i] = at_
	age[i] = 0.0
	life[i] = _num(s, "curtain", 1.2)
	tick[i] = EMBER_TICK
	reach[i] = EMBER_R
	power[i] = puff_dmg * EMBER_DMG
	tint[i] = _tints[s]
	_cap_kind(EMBER, s, EMBER_CAP)
	DragonFx.ember_born(get_tree(), at_)


## Visão do Futuro (futureSight): marca os n mais confusos (+1 de confusão) e cai `fall` s depois
## onde cada um vai estar (anda até o jogador por `predict` s, até 240 px/s); sem alvo, à frente.
func _future_sight(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var rain := _upgrade("meteor_add")
	var n := maxi(1, int(_num(s, "count", 1.0)) + rain)
	var taken := 0
	for k in n:
		var e := _most_confused(origin, FUTURE_REACH, taken)
		var spot: Vector2
		if e != Combat.NONE:
			_done[taken] = e
			taken += 1
			var ep := Combat.pos(e)
			var to := origin - ep
			var v := minf(Combat.speed_of(e), FUTURE_SPEED_CAP)
			spot = ep + to.normalized() * v * _num(s, "predict", 0.8) if to.length_squared() > 0.01 else ep
			if _get_map() and bool(_get_map().call("solid", spot)):
				spot = ep
			Combat.confuse(e, 1, 0.0)
		else:
			var a := aim + Rng.combat.randf_range(-0.2, 0.2)
			spot = origin + Vector2(cos(a) * 140.0, sin(a) * 110.0)
		var i := _add(FUTURE, s)
		if i < 0:
			return
		at[i] = spot
		age[i] = -float(k) * FUTURE_GAP
		life[i] = _num(s, "fall", 1.4) * (float(Balance.syn["meteor_fall"]) if rain > 0 else 1.0)
		# Um olho abre sobre onde vai cair e fica olhando até a queda.
		Fx.spawn(get_tree(), Fx.P_EYE, spot - Vector2(0, EYE_LIFT), Vector2(28, 16), life[i] + float(k) * FUTURE_GAP)
		reach[i] = _rad(s, 62.0)
		power[i] = dmg
		tint[i] = col


## Teletransporte (blink): salta `radius` px na direção em que anda (parado: para longe do grupo a
## até 220 px), tentando ângulos de desvio; invulnerável 0,35 s; deixa um eco no ponto de saída.
func _blink(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var far := _rad(s, 170.0)
	var dir: Vector2 = _player.get("velocity")
	if dir.length() < BLINK_STILL:
		var sum := Vector2.ZERO
		var n := Combat.each_in_circle(origin, BLINK_AWAY, _foes)
		for k in n:
			sum += Combat.pos(_foes[k]) - origin
		dir = -sum if n > 0 else -Vector2.from_angle(aim)
	var base := dir.angle()
	var dest := origin
	for off in BLINK_TRIES:
		var d := Vector2.from_angle(base + off)
		var len := _free_len(origin, d, far)
		if len >= minf(60.0, far * 0.4) or off == 2.0:
			dest = origin + d * len
			break
	_move_player(dest)
	# Fenda que fecha na saída e abre no destino, rastro do corpo e luz.
	Fx.spawn(get_tree(), Fx.P_BLINK, origin - Vector2(0, LIFT), Vector2(28, 48), 0.3)
	Fx.spawn(get_tree(), Fx.P_BLINK, dest - Vector2(0, LIFT), Vector2(28, 48), 0.35)
	Fx.spawn(get_tree(), Fx.L_FLASH, dest - Vector2(0, LIFT), Vector2(64, 64), 0.22, Fx.LIGHT_PSYCHIC)
	if _player.has_method("afterimage"):
		_player.call("afterimage", origin, dest, 3)
	if _player.get("_hurt_cd") != null:
		_player.set("_hurt_cd", maxf(float(_player.get("_hurt_cd")), _num(s, "invuln", BLINK_INVULN)))
	_drop_echo(s, origin, dmg, col)
	# Evoluído: outro eco no ponto de chegada, ligado ao primeiro por um fio que arrebenta quando os dois implodem.
	if _num(s, "twinEcho", 0.0) > 0.0:
		_drop_echo(s, dest, dmg, col)
		var gap := dest - origin
		if gap.length_squared() > 1.0:
			Fx.spawn(get_tree(), Fx.PE_TWIN, (origin + dest) * 0.5, Vector2(gap.length(), 20.0), _num(s, "echo", 0.9), 0.0, gap.angle())


func _drop_echo(s: int, spot: Vector2, dmg: float, col: Color) -> void:
	var i := _add(ECHO, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = _num(s, "echo", 0.9)
	reach[i] = _num(s, "echoPull", 90.0)
	power[i] = dmg
	tint[i] = col
	_cap_kind(ECHO, s, ECHO_CAP)
	Fx.spawn(get_tree(), Fx.P_ECHO, spot, Vector2(reach[i] * 2.0, reach[i] * 2.0 / 1.4), life[i])


## Eco que implode: puxa (80% da distância) e fere todos a até `echoPull` px.
func _echo_end(i: int) -> void:
	var center := at[i]
	var n := Combat.each_in_circle(center, reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var rr := reach[i] + Combat.radius(ref)
		var p := Combat.pos(ref)
		if center.distance_squared_to(p) > rr * rr:
			continue
		_tug(ref, center, center.distance_to(p) * ECHO_PULL, ECHO_GAP)
		Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
	Fx.spawn(get_tree(), Fx.P_SNAP, center - Vector2(0, LIFT), Vector2(reach[i] * 1.4, reach[i] * 1.4), 0.35)
	Fx.spawn(get_tree(), Fx.L_FLASH, center - Vector2(0, LIFT), Vector2(reach[i] * 2.0, reach[i] * 2.0), 0.25, Fx.LIGHT_PSYCHIC)
	Parts.burst(get_tree(), Parts.MOTE, center - Vector2(0, LIFT), 6, 90.0, -PI * 0.5, TAU, PSY, 3.0, 0.6)
	Cam.kick_in(get_tree(), 2.0)


## Névoa Encantada (combat-fairy.js mistyTerrain, proposta do plano): névoa no grupo mais denso a até `ZONE_SPOT`; segue o
## jogador devagar (`follow` px/s) e, a cada `every` s, fere e soma `weakTick` de Fraqueza em quem está dentro. No máximo 3.
func _mist_terrain(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var r := _rad(s, 80.0)
	var spot := _dense_spot(origin, ZONE_SPOT, r)
	if spot == Vector2.INF:
		spot = origin + Vector2(cos(aim) * 110.0, sin(aim) * 90.0)
	var i := _add(ZONE, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = _num(s, "dur", 5.0)
	tick[i] = 0.0
	firing[i] = 0
	reach[i] = r
	power[i] = dmg
	tint[i] = col
	_cap_kind(ZONE, s, ZONE_CAP)


## P7: +1 de Fraqueza em quem está dentro de qualquer Névoa Encantada.
func _mist_weak() -> void:
	for z in count:
		if kind[z] != ZONE or _num(slot[z], "weakTick", 0.0) <= 0.0:
			continue
		FairyFx.mist_glow(get_tree(), at[z], reach[z]) # só o desenho (T6): a onda rosa do par
		var m := Combat.each_in_circle(at[z], reach[z], _burst_foes)
		for k in m:
			var ref := _burst_foes[k]
			var rr := reach[z] + Combat.radius(ref)
			if at[z].distance_squared_to(Combat.pos(ref)) <= rr * rr:
				Combat.weak_apply(ref, 1)


func _mist_step(i: int, delta: float) -> bool:
	var s := slot[i]
	at[i] = at[i].move_toward(_player.global_position, _num(s, "follow", 60.0) * delta)
	tick[i] -= delta
	if tick[i] <= 0.0:
		tick[i] += _num(s, "every", 0.5)
		var n := int(_num(s, "weakTick", 1.0))
		var m := Combat.each_in_circle(at[i], reach[i], _foes)
		for k in m:
			var ref := _foes[k]
			var rr := reach[i] + Combat.radius(ref)
			if at[i].distance_squared_to(Combat.pos(ref)) > rr * rr:
				continue
			Combat.strike(ref, power[i], _names[s], _prof[s])
			if Combat.is_alive(ref):
				Combat.weak_apply(ref, n)
	if age[i] >= life[i]:
		# Névoa Densa (`mistBurst`): ao se dissipar, estoura em quem ficou com essa fração do dano que a névoa deu no total (desvio: o plano diz "quem sai").
		if _num(s, "mistBurst", 0.0) > 0.0:
			_blast(at[i], reach[i], power[i] * (age[i] / _num(s, "every", 0.5)) * _num(s, "mistBurst", 0.5), s)
			FairyFx.mist_burst(get_tree(), at[i], reach[i]) # só o desenho (T6)
		return true
	return false


## Sala Invertida (mindZone): zona no grupo mais denso a até 220 px; a cada 0,4 s fere, segura o
## relógio da confusão (0,6 s) e freia (`slow`, 0,8 s); a cada 0,8 s põe +1 de confusão em quem tem
## menos de `holdConf`. No máximo 3.
func _mind_zone(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var r := _rad(s, 105.0)
	var spot := _dense_spot(origin, ZONE_SPOT, r)
	if spot == Vector2.INF:
		spot = origin + Vector2(cos(aim) * 110.0, sin(aim) * 90.0)
	var i := _add(ZONE, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = _num(s, "dur", 5.0)
	tick[i] = 0.0
	firing[i] = 0
	reach[i] = r
	width[i] = _num(s, "beatEvery", 0.0) ## s até a próxima batida (evolução)
	power[i] = dmg
	tint[i] = col
	_cap_kind(ZONE, s, ZONE_CAP)
	# Piso em xadrez que gira ao contrário, com luz rosa no chão ao abrir.
	Fx.spawn(get_tree(), Fx.P_ZONE, spot, Vector2(r * 2.0 + 4.0, r * 2.0 / 1.6 + 4.0), life[i], life[i])
	Fx.spawn(get_tree(), Fx.L_GROUND, spot, Vector2(r * 2.4, r * 1.2), 0.6, Fx.LIGHT_PSYCHIC)
	_pose(PoseKind.HOP, Vector2.ZERO, 0.25, 6.0)


## denseSpot: entre até 40 inimigos a até `max_d`, o que tem mais vizinhos a até `cr` (empate: o
## mais perto); devolve o centro desses vizinhos, ou INF.
## Inimigo escolhido pela última `_dense_spot` (Cavar sai nele se o centro do grupo for parede).
var _dense_foe := Vector2.INF


func _dense_spot(center: Vector2, max_d: float, cr: float) -> Vector2:
	_dense_foe = Vector2.INF
	var n := mini(Combat.each_in_circle(center, max_d, _foes), 40)
	var best := Vector2.INF
	var bn := 0
	var bd := INF
	for a in n:
		var pa := Combat.pos(_foes[a])
		var cnt := 0
		var sum := Vector2.ZERO
		for b in n:
			var pb := Combat.pos(_foes[b])
			if pa.distance_squared_to(pb) <= cr * cr:
				cnt += 1
				sum += pb
		var d := pa.distance_squared_to(center)
		if cnt > bn or (cnt == bn and d < bd):
			bn = cnt
			bd = d
			best = sum / float(cnt)
			_dense_foe = pa
	return best


## combat.js pulse: anel que segue o jogador e abre até `radius` em 0,62 s; cada um leva 1 acerto.
func _pulse(s: int, dmg: float, col: Color) -> void:
	var i := _add(PULSE, s)
	if i < 0:
		return
	age[i] = 0.0
	life[i] = PULSE_LIFE
	reach[i] = _rad(s, 100.0)
	width[i] = 0.0 ## frente do passo anterior
	power[i] = dmg
	tint[i] = col
	if str(_moves[s].get("type", "")) == "poison":
		# Onda de Lama (T4): anel de lodo que abre com o pulso e anda com o jogador.
		var side := reach[i] * 2.0 + 8.0
		Fx.spawn(get_tree(), Fx.V_WAVE, _player.global_position, Vector2(side, side * 0.6), PULSE_LIFE)
		Cam.kick_in(get_tree(), 2.0)


## pulseGrow do web: abre rápido e desacelera.
static func pulse_grow(u: float) -> float:
	var e := 1.0 - pow(1.0 - u, 2.35)
	return e * (0.3 + 0.7 * e)


## Golpe equipado pelo jogador (os pares do Dragão só valem com o outro golpe na mão). Roda em eventos, não por entidade.
func has_move(id: String) -> bool:
	var bag: Node = _player.get_node_or_null("MoveBag") if _player != null else null
	return bag != null and bag.call("has", id)


## Acúmulos do potenciador `id` do jogador (0 sem ele).
func _stacks(id: StringName) -> int:
	var b: Variant = _player.get("buffs") if _player != null else null
	return int(b.call("stacks_of", id)) if b != null else 0


## Fenda aberta mais recente (índice) ou -1 (par Fenda Espacial + Meteoro).
func _open_rift_index() -> int:
	for j in range(count - 1, -1, -1):
		if kind[j] == VORTEX and _num(slot[j], "rift", 0.0) > 0.0 and age[j] < life[j]:
			return j
	return -1


func _upgrade(prop: String) -> int:
	var v: Variant = _player.get(prop) if _player != null else null
	return int(v) if v != null else 0


## combat.js meteors: n meteoros sobre inimigos sorteados a até 340 px (±8 / ±6 px), ou num lugar
## sorteado em volta sem inimigos; cada um cai `fall` s depois, 0,09 s após o anterior.
func _meteors(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var rain := _upgrade("meteor_add") # Chuva extra: +1 meteoro e queda 20% mais rápida
	var n := maxi(1, int(_num(s, "count", 1.0)) + rain)
	var near := Combat.each_in_circle(origin, METEOR_REACH, _foes)
	# Soco Meteoro (`magnetSeek`): os punhos caem primeiro em quem tem mais Ímã (empate: o mais perto), sem sorteio.
	var by_magnet := _num(s, "magnetSeek", 0.0) > 0.0
	if by_magnet and near > 1:
		_magnet_order(origin, near)
	# Meteoro do Dragão (`dense`): cai nos grupos mais densos, não nos inimigos sorteados.
	var dense := 0
	if _num(s, "dense", 0.0) > 0.0 and near > 0:
		dense = _dense_pick(origin, _rad(s, 50.0), mini(n, Combat.PREY_MAX), near)
	# Par Fenda Espacial + Meteoro: com uma fenda aberta, o meteoro do Dragão cai na linha dela, maior e mais forte.
	var rift_j := _open_rift_index() if _num(s, "dense", 0.0) > 0.0 else -1
	var pr: Dictionary = Balance.dragon
	# Explosão Lunar (`aimed`): a primeira lua cai no inimigo mais perto, não num sorteado.
	var aimed_ref := Combat.nearest_ref(origin, METEOR_REACH) if _num(s, "aimed", 0.0) > 0.0 else Combat.NONE
	var on_lock := false ## só o desenho (golpes-fada, T6): a lua desta vez cai numa fechadura (P4)
	for k in n:
		var spot: Vector2
		if aimed_ref != Combat.NONE and k == 0:
			spot = Combat.pos(aimed_ref)
			var lk := _lock_near(spot) if _num(s, "aimed", 0.0) > 0.0 else -1
			if lk >= 0:
				spot = at[lk] # P4: a lua cai na fechadura mais perto do alvo
				on_lock = true
		elif rift_j >= 0:
			var along := Vector2.from_angle(fix_aim[rift_j]) * minf(width[rift_j], 40.0) * (float(k) - float(n - 1) * 0.5)
			spot = at[rift_j] + along
		elif k < dense:
			spot = _dense_spots[k]
		elif dense > 0:
			spot = origin + Vector2(Rng.combat.randf_range(-140.0, 140.0), Rng.combat.randf_range(-110.0, 110.0))
		elif k < near:
			if not by_magnet:
				var j := k + Rng.combat.randi_range(0, near - 1 - k)
				var tmp := _foes[k]
				_foes[k] = _foes[j]
				_foes[j] = tmp
			spot = Combat.pos(_foes[k]) + Vector2(Rng.combat.randf_range(-8.0, 8.0), Rng.combat.randf_range(-6.0, 6.0))
		else:
			spot = origin + Vector2(Rng.combat.randf_range(-140.0, 140.0), Rng.combat.randf_range(-110.0, 110.0))
		var i := _add(METEOR, s)
		if i < 0:
			return
		at[i] = spot
		age[i] = -float(k) * METEOR_GAP
		life[i] = _num(s, "fall", METEOR_FALL) * (float(Balance.syn["meteor_fall"]) if rain > 0 else 1.0)
		reach[i] = _rad(s, 50.0)
		power[i] = dmg
		if rift_j >= 0:
			reach[i] *= 1.0 + float(pr["pair_rift_reach"])
			power[i] *= 1.0 + float(pr["pair_rift_dmg"])
		tint[i] = col
		if _type(s) == "dragon":
			# Só o desenho (golpes-dragao, T6): o meteoro que cai na fenda (par P2) tem alvo e impacto dourados.
			_vis[i] = 1.0 if rift_j >= 0 else 0.0
		elif _type(s) == "fairy":
			# Só o desenho (golpes-fada, T6): a primeira lua que cai numa fechadura (P4) tem alvo e impacto dourados.
			_vis[i] = 1.0 if on_lock and k == 0 else 0.0
		elif _type(s) == "steel":
			# Só o desenho (golpes-aco, T6): o punho que cai num imantado tem a mira e o pouso em azul-magenta.
			_vis[i] = 1.0 if by_magnet and k < near and Combat.magnet_stacks(_foes[k]) > 0 else 0.0
	if rift_j >= 0:
		DragonFx.rift_call(get_tree(), at[rift_j], fix_aim[rift_j], width[rift_j] * 2.0)


## Canhão de Clarão evoluído (combat-steel.js steelRail): o feixe fica no chão `rail` s e imanta (`magnet`) quem o cruza, uma vez por
## inimigo; quem o raio já marcou entra na lista dos vistos. Sem dano.
func _rail_add(s: int, a: Vector2, b: Vector2, w: float, hit_n: int) -> void:
	var i := _add(RAIL, s)
	if i < 0:
		return
	at[i] = a
	ghost_vel[i] = b
	width[i] = maxf(4.0, w * 0.5)
	age[i] = 0.0
	life[i] = _num(s, "rail", 1.2)
	tick[i] = RAIL_SCAN
	tint[i] = _tints[s]
	var base := i * ORB_RING
	for q in ORB_RING:
		_orb_ref[base + q] = Combat.NONE
	var seen := mini(hit_n, ORB_RING)
	for q in seen:
		_orb_ref[base + q] = _struck[q]
	firing[i] = seen


func _rail_scan(i: int) -> void:
	var a := at[i]
	var b := ghost_vel[i]
	var base := i * ORB_RING
	var n := Combat.each_in_circle((a + b) * 0.5, a.distance_to(b) * 0.5 + width[i] + RAIL_PAD, _foes)
	for k in n:
		var ref := _foes[k]
		var reach_ := width[i] + Combat.radius(ref)
		if ShotSystem._seg_dist2(a, b, Combat.pos(ref)) > reach_ * reach_:
			continue
		var seen := false
		for q in ORB_RING:
			if _orb_ref[base + q] == ref:
				seen = true
				break
		if seen:
			continue
		_orb_ref[base + (firing[i] % ORB_RING)] = ref
		firing[i] += 1
		Combat.magnet_apply(ref, maxi(1, int(_num(slot[i], "magnet", 1.0))))
		SteelFx.magnet_pop(get_tree(), Combat.pos(ref)) # só o desenho (T6; teto por tique)


## Soco Meteoro evoluído (combat-steel.js crush): se caiu sobre alguém imantado, puxa os marcados a até 80 px, gasta 1 Ímã de quem
## foi atingido e dá uma 2ª onda com 50%.
func _crush(s: int, center: Vector2, r: float, dmg: float) -> void:
	var primary := Combat.NONE
	var best := INF
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		var ref := _foes[k]
		if Combat.magnet_stacks(ref) < 1:
			continue
		var d2 := center.distance_squared_to(Combat.pos(ref))
		if d2 < best:
			best = d2
			primary = ref
	if primary == Combat.NONE:
		return
	Combat.magnet_pull(center, CRUSH_PULL, CRUSH_PULL)
	Combat.magnet_apply(primary, -1)
	_blast(center, r, dmg * CRUSH_WAVE, s)
	SteelFx.crush(get_tree(), center, CRUSH_PULL) # só o desenho (golpes-aco, T6)


## Espinhos de Aço evoluídos (combat-steel.js steelBed): o estouro deixa um canteiro de 70% do raio, `bed` s, que fere 25% a cada 0,5 s.
func _bed_add(m: int) -> void:
	var s := slot[m]
	var i := _add(BED, s)
	if i < 0:
		return
	at[i] = at[m]
	age[i] = 0.0
	life[i] = _num(s, "bed", 2.0)
	tick[i] = BED_TICK
	reach[i] = reach[m] * BED_R
	power[i] = power[m] * BED_DMG
	tint[i] = tint[m]


## Bomba Ímã evoluída: grudada `stick` s puxando os marcados (160 px/s) e depois estoura (o `magnet` do golpe marca quem estava dentro).
func stick_bomb(move: Dictionary, at_: Vector2, dmg: float, r: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var s := _slot(move)
	var i := _add(STICK, s)
	if i < 0:
		return
	at[i] = at_
	age[i] = 0.0
	life[i] = _num(s, "stick", 0.35)
	power[i] = dmg
	reach[i] = r
	tint[i] = _tints[s]


## Cabeçada de Ferro evoluída: o 2º cabeçada (`bashK` do dano) acerta o mesmo traço `BASH_AT` s depois; o jogador não volta.
func _bash_add(s: int, a: Vector2, b: Vector2, w: float, dmg: float, col: Color) -> void:
	var i := _add(BASH, s)
	if i < 0:
		return
	at[i] = a
	ghost_vel[i] = b
	width[i] = w
	age[i] = 0.0
	life[i] = BASH_AT
	power[i] = dmg
	tint[i] = col


## Vento Sinistro evoluído (combat.js vortexEnd): ao acabar, estoura (raio × 1,15) com ×(2,2 + 0,28 por inimigo preso, até 14) do dano do tique.
func _vortex_end(i: int) -> void:
	var r := reach[i]
	var n := mini(14, Combat.each_in_circle(at[i], r, _foes))
	var big := r * VORTEX_END_R
	_blast(at[i], big, power[i] * (VORTEX_END_BASE + VORTEX_END_PER * float(n)), slot[i])
	GhostFx.wind_end(get_tree(), at[i], big, n) # só o desenho (golpes-fantasma, T6)


## Rancor evoluído (`spawnOnKill`): a névoa fere como sempre e, onde um inimigo morre dentro dela, nasce uma névoa menor (60% do raio, 2 s, até 2 por tique).
## As filhas têm `width` 1 e não geram mais névoas.
func _grudge_tick(i: int) -> void:
	var born := 0
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var rr := reach[i] + Combat.radius(ref)
		var spot := Combat.pos(ref)
		if at[i].distance_squared_to(spot) > rr * rr:
			continue
		Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
		if not Combat.is_alive(ref) and born < 2:
			_grudge_child(i, spot)
			GhostFx.grudge_birth(get_tree(), spot, reach[i] * 0.6) # só o desenho (golpes-fantasma, T6): a alma sobe
			born += 1


func _grudge_child(m: int, spot: Vector2) -> void:
	var j := _add(PATCH, slot[m])
	if j < 0:
		return
	at[j] = spot
	age[j] = 0.0
	life[j] = 2.0
	tick[j] = 0.0
	reach[j] = reach[m] * 0.6
	power[j] = power[m]
	width[j] = 1.0
	tint[j] = tint[m]


## Estouro com atraso (Bola Sombria evoluída, 2ª pancada do Ladrão): fere em `r` ao redor de `at_` depois de `delay` s.
func blast_later(move: Dictionary, at_: Vector2, r: float, dmg: float, delay: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var s := _slot(move)
	var i := _add(LEAP, s)
	if i < 0:
		return
	at[i] = at_
	age[i] = 0.0
	life[i] = maxf(delay, 0.001)
	reach[i] = r
	power[i] = dmg
	tint[i] = _tints[s]
	width[i] = 0.0 # sem Frio extra (o LEAP de Gelo lê `width` como Frio a mais)


## Onda de frio do Vento Gelado: quem está além do raio da aura leva `wave_dmg` do pulso; todos até `wave_r` × o raio ganham `wave` de Frio a mais.
func _frost_wave(s: int, origin: Vector2, r: float, dmg: float) -> void:
	var e: Dictionary = Balance.ice
	var wr := r * float(e["wave_r"])
	var n := Combat.each_in_circle(origin, wr, _foes)
	for k in n:
		var ref := _foes[k]
		var d2 := origin.distance_squared_to(Combat.pos(ref))
		var rw := wr + Combat.radius(ref)
		var ri := r + Combat.radius(ref)
		if d2 <= rw * rw and d2 > ri * ri:
			Combat.strike(ref, dmg * float(e["wave_dmg"]), _names[s], _prof[s])
	_cold_ring(origin, wr, int(_num(s, "wave", 0.0)))
	IceFx.frost_wave(get_tree(), origin, wr) # só o desenho (golpes-gelo, T6)


## Alude (Granizo evoluído): onde a bola cai fica um campo de gelo, que atrasa e põe Frio a cada tique.
func _ice_field(s: int, spot: Vector2, dmg: float) -> void:
	var e: Dictionary = Balance.ice
	var j := _add(PATCH, s)
	if j < 0:
		return
	at[j] = spot
	age[j] = 0.0
	life[j] = float(e["field_life"])
	tick[j] = 0.0
	reach[j] = float(e["field_r"])
	power[j] = dmg * float(e["field_dmg"])
	width[j] = 1.0
	tint[j] = _tints[s]
	_cap_kind(PATCH, s, PATCH_CAP)


## Estouro de gelo com atraso (cristal da Nevasca, Frio Polar): como `blast_later`, mais `extra` de Frio em quem pega.
func _ice_later(s: int, at_: Vector2, r: float, dmg: float, delay: float, extra: int) -> void:
	var i := _add(LEAP, s)
	if i < 0:
		return
	at[i] = at_
	age[i] = 0.0
	life[i] = maxf(delay, 0.001)
	reach[i] = r
	power[i] = dmg
	width[i] = float(extra)
	tint[i] = _tints[s]


## Frio a mais em todos dentro de `r` (o golpe já pôs 1 pelo próprio acerto).
func _cold_ring(center: Vector2, r: float, n: int) -> void:
	if n <= 0:
		return
	var cnt := Combat.each_in_circle(center, r, _burst_foes)
	for k in cnt:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.cold(ref, n)


## Mordida evoluída (`leapBite`): se alguém fugiu de medo a até `leapBite` px, 0,2 s depois uma segunda mordida cai em cima dele.
func _leap_bite(s: int, origin: Vector2, r: float, dmg: float) -> void:
	var prey := Combat.afraid_pick(origin, r + _num(s, "leapBite", 110.0))
	if prey == Combat.NONE:
		return
	var i := _add(LEAP, s)
	if i < 0:
		return
	at[i] = Combat.pos(prey)
	age[i] = 0.0
	life[i] = LEAP_AT
	reach[i] = r * LEAP_R
	power[i] = dmg
	tint[i] = _tints[s]
	DarkFx.leap(get_tree(), at[i], reach[i], LEAP_AT) # só o desenho (golpes-sombrio, T6): a sombra com olhos cai sobre quem fugiu


## Corpo Pesado evoluído: 0,25 s depois, uma onda de choque (50% do dano) fere o anel entre o raio do golpe e 1,6 × o raio.
func _shock_add(s: int, center: Vector2, r: float, dmg: float) -> void:
	var i := _add(SHOCK, s)
	if i < 0:
		return
	at[i] = center
	age[i] = 0.0
	life[i] = SHOCK_AT
	width[i] = r
	reach[i] = r * SHOCK_R
	power[i] = dmg
	tint[i] = _tints[s]
	SteelFx.shock_warn(get_tree(), center, reach[i], SHOCK_AT) # só o desenho (golpes-aco, T6)


func _shock_hit(i: int) -> void:
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var d := at[i].distance_to(Combat.pos(ref))
		if d - Combat.radius(ref) > width[i] and d <= reach[i] + Combat.radius(ref):
			Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
	SteelFx.shock(get_tree(), at[i], reach[i]) # só o desenho (golpes-aco, T6)


func _bash_hit(i: int) -> void:
	var a := at[i]
	var b := ghost_vel[i]
	var dir := (b - a).normalized()
	var n := Combat.each_in_circle((a + b) * 0.5, a.distance_to(b) * 0.5 + width[i], _foes)
	for k in n:
		var ref := _foes[k]
		var reach_ := width[i] * 0.5 + Combat.radius(ref)
		if ShotSystem._seg_dist2(a, b, Combat.pos(ref)) <= reach_ * reach_:
			Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
			Combat.push_hit(ref, dir, _prof[slot[i]])
	if _type(slot[i]) == "dark":
		DarkFx.dash(get_tree(), a, b, width[i], DarkFx.DASH_SECOND) # só o desenho (golpes-sombrio, T6): a 2.ª corrida da Perseguição
	else:
		SteelFx.dash(get_tree(), a, b, width[i], true) # só o desenho (golpes-aco, T6): o eco frio da 2.ª cabeçada


## Ordena `_foes[0..n)` por Ímã (mais primeiro) e, no empate, pela distância a `origin` (combat-steel.js magnetOrder). Inserção, sem alocar.
func _magnet_order(origin: Vector2, n: int) -> void:
	for a in range(1, n):
		var ref := _foes[a]
		var m := Combat.magnet_stacks(ref)
		var d2 := origin.distance_squared_to(Combat.pos(ref))
		var b := a
		while b > 0:
			var prev := _foes[b - 1]
			var pm := Combat.magnet_stacks(prev)
			if pm > m or (pm == m and origin.distance_squared_to(Combat.pos(prev)) <= d2):
				break
			_foes[b] = prev
			b -= 1
		_foes[b] = ref


## Cada fragmento evoluído do Meteoro estoura ao chegar: fere em volta (`fragBlast` px) com o dano do fragmento, sem repetir o alvo.
func _frag_blast(s: int, center: Vector2, r: float, dmg: float, skip: int) -> void:
	var n := Combat.each_in_circle(center, r, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		if ref == skip:
			continue
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, dmg, _names[s], _prof[s])


## Cauda do Dragão evoluída (combat-dragon.js tailReturn): 0,15 s depois, a cauda volta pela frente com `tailBack` do dano e
## 60% do empurrão (perfil próprio, trocado só durante o golpe).
func _tail_back(s: int, _at: Vector2, dmg: float) -> void:
	var back: Dictionary = _moves[s].duplicate()
	var knock := float(back.get("knock", 0.0)) * 0.6
	back["id"] = _id(s) + "#back" + str(roundi(knock))
	back["knock"] = knock
	var keep := _prof[s]
	_prof[s] = Combat.profile(back)
	_melee(s, float(_player.get("aim")), dmg, _tints[s], 1.0, 1)
	_prof[s] = keep


## Garra do Dragão evoluída (combat-dragon.js pounce): se um inimigo do arco ficou com menos de 30% da vida, o jogador salta (até
## 110 px) sobre o mais ferido a até 150 px e rasga outra vez; recarga de 1,2 s.
func _pounce(s: int, aim: float, dmg: float, col: Color) -> void:
	if _clock_fx < _pounce_ready:
		return
	var origin := _player.global_position
	var r := _rad(s, 60.0)
	var half := minf(_num(s, "arc", 1.2), TAU) * 0.5
	var low := false
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		if to.length_squared() > (r + Combat.radius(ref)) * (r + Combat.radius(ref)):
			continue
		if absf(angle_difference(aim, to.angle())) > half and to.length() > Combat.radius(ref):
			continue
		if Combat.hp_ratio(ref) < 0.3 and Combat.is_alive(ref):
			low = true
			break
	if not low:
		return
	if Combat.prey_pick(origin, 150.0, 1, _prey_out) == 0:
		return
	var tg := _prey_out[0]
	var gap := Combat.pos(tg) - origin
	var go := minf(110.0, maxf(0.0, gap.length() - (BODY_R + Combat.radius(tg)) * 0.7))
	var dir := gap.normalized()
	_move_player(origin + dir * _free_len(origin, dir, go))
	DragonFx.pounce(get_tree(), origin, _player.global_position, _stacks(&"dragon-dance") > 0)
	var pd: Dictionary = Balance.dragon
	_pounce_ready = _clock_fx + maxf(float(pd["pair_pounce_min"]), 1.2 - float(pd["pair_pounce_cut"]) * float(_stacks(&"dragon-dance"))) # par Dança do Dragão + Garra
	_melee(s, (Combat.pos(tg) - _player.global_position).angle(), dmg, col, 1.0, 1)


## Rugido do Enfado evoluído (combat-dragon.js outrageEnd): ao fim da fúria, onda de 90 px com `roar` do dano de um golpe que
## empurra 160 px e fere (Ferida) todos em volta.
func _roar(i: int, roar: float) -> void:
	var s := slot[i]
	var origin := _player.global_position
	var r := 90.0 * _rad(s, 62.0) / maxf(1.0, _num(s, "radius", 62.0))
	var hit := power[i] * roar
	var push := 160.0 / KNOCK_DECAY
	DragonFx.roar(get_tree(), origin, r)
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		var rr := r + Combat.radius(ref)
		if to.length_squared() > rr * rr:
			continue
		Combat.strike(ref, hit, _names[s], _prof[s])
		if Combat.is_alive(ref):
			Combat.wound_apply(ref)
			if not Combat.is_heavy(ref) and to.length() > 0.001:
				Combat.displace(ref, to.normalized() * push)


## Grupo mais denso (combat-dragon.js dracoMeteor): para cada candidato conta os vizinhos a `r` e tira o centro deles; o de mais
## vizinhos vence, no empate o mais perto do jogador; os seguintes ficam a mais de 1,2 × `r` dos já escolhidos. Escreve os
## centros em `_dense_spots` e devolve quantos achou (até `want`). Só olha os primeiros DENSE_MAX candidatos (custo fixo).
func _dense_pick(origin: Vector2, r: float, want: int, near: int) -> int:
	var m := mini(near, DENSE_MAX)
	for k in m:
		_dense_pos[k] = Combat.pos(_foes[k])
	var r2 := r * r
	var apart := (r * 1.2) * (r * 1.2)
	var got := 0
	while got < want:
		var best_c := -1
		var best_d := INF
		var best_sum := Vector2.ZERO
		for a in m:
			var pa := _dense_pos[a]
			var far := true
			for g in got:
				if _dense_spots[g].distance_squared_to(pa) <= apart:
					far = false
					break
			if not far:
				continue
			var c := 0
			var sum := Vector2.ZERO
			for b in m:
				var pb := _dense_pos[b]
				if pa.distance_squared_to(pb) <= r2:
					c += 1
					sum += pb
			var d := origin.distance_squared_to(pa)
			if c > best_c or (c == best_c and d < best_d):
				best_c = c
				best_d = d
				best_sum = sum
		if best_c <= 0:
			break
		_dense_spots[got] = best_sum / float(best_c)
		got += 1
	return got


## Meteoro do Dragão (`frags`, combat-dragon.js cometShards): ao cair, `frags` fragmentos voam até os mais feridos a até
## `frag_reach` do impacto, cada um com `frag_dmg` do dano, e chegam depois de d/520 s (0,14 a 0,34 s).
func _comet_shards(i: int) -> void:
	var d: Dictionary = Balance.dragon
	var s := slot[i]
	# Par Dracoflechas + Meteoro: quem as flechas em voo caçam fica de fora dos fragmentos.
	var skipped := 0
	if has_move("dragon-darts"):
		var shots := ShotSystem.of(get_tree())
		if shots != null:
			skipped = shots.dart_targets(_dart_skip)
	var n := Combat.prey_pick(at[i], float(d["frag_reach"]), int(_num(s, "frags", 0.0)), _prey_out, _dart_skip, skipped)
	for k in n:
		var ref := _prey_out[k]
		var fly := clampf(at[i].distance_to(Combat.pos(ref)) / float(d["frag_fly_speed"]), float(d["frag_fly_min"]), float(d["frag_fly_max"]))
		_queue_ref(PEND_SHARD, at[i], power[i] * float(d["frag_dmg"]), fly, float(s), ref)
		DragonFx.shard(get_tree(), at[i], Combat.pos(ref), fly)
	# Desenho do par Dracoflechas + Meteoro: marca nas presas das flechas que os fragmentos deixaram (no alcance).
	if n > 0:
		var reach2 := float(d["frag_reach"]) * float(d["frag_reach"])
		for k in skipped:
			if Combat.is_alive(_dart_skip[k]) and at[i].distance_squared_to(Combat.pos(_dart_skip[k])) <= reach2:
				DragonFx.dodge(get_tree(), Combat.pos(_dart_skip[k]))


## Como `_queue`, com o alvo guardado (Superdente e fragmentos do Dragão).
func _queue_ref(kind_: int, at_: Vector2, floor_y: float, delay: float, par: float, ref: int) -> void:
	if _pend_n >= PEND:
		return
	_queue(kind_, at_, floor_y, delay, par)
	_pend_ref[_pend_n - 1] = ref


## combat.js mines: n minas no jogador (uma) ou espalhadas a 18–46 px; armam em 0,35 s, disparam com
## um inimigo a 14 px e estouram com 50% se acabarem; no máximo 4 + 2n por golpe (as mais velhas
## somem sem estourar).
func _mines(s: int, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var n := maxi(1, int(_num(s, "count", 1.0)))
	var ahead := _num(s, "ahead", 0.0) > 0.0 or _num(s, "scatter", 0.0) > 0.0
	for k in n:
		var spot := origin
		if ahead:
			spot = _spike_ahead(k, n)
		elif n > 1:
			var a := Rng.combat.randf() * TAU
			var d := Rng.combat.randf_range(18.0, 46.0)
			spot = origin + Vector2(cos(a) * d, sin(a) * d * 0.8)
		var i := _add(MINE, s)
		if i < 0:
			break
		at[i] = spot
		age[i] = 0.0
		life[i] = _num(s, "dur", MINE_LIFE)
		reach[i] = _rad(s, 20.0)
		# Espinhos de Aço (`lastroR`): o raio cresce 6% por acúmulo de Defesa de Ferro.
		if _num(s, "lastroR", 0.0) > 0.0:
			reach[i] *= Combat.steel_spike_mul(_num(s, "lastroR", 0.0))
		power[i] = dmg
		tint[i] = col
		_vis[i] = 1.0 if _evolved(s) else 0.0 ## só o desenho: teia evoluída (_draw_webs)
		tick[i] = -1.0 ## pavio da cadeia dos Espinhos (-1 = sem)
		firing[i] = -1 ## grupo da cadeia (-1 = nenhum)
	_cap_kind(MINE, s, 4 + n * 2)


## Espinhos (combat-ground.js spikeAhead): caem em leque à frente da mira, mais perto se houver parede.
func _spike_ahead(k: int, n: int) -> Vector2:
	var b: Dictionary = Balance.ground
	var jitter := float(b["spike_jitter"])
	var fan := 0.0 if n == 1 else (float(k) / float(n - 1) - 0.5) * minf(float(b["spike_fan_max"]), float(b["spike_fan_per"]) * float(n))
	var dir := Vector2.from_angle(float(_player.get("aim")) + fan + Rng.combat.randf_range(-jitter, jitter))
	var d := Rng.combat.randf_range(float(b["spike_near"]), float(b["spike_far"]))
	var origin := _player.global_position
	var map := _get_map()
	while d > float(b["spike_min"]) and map and bool(map.call("solid", origin + dir * d)):
		d -= float(b["spike_back"])
	return origin + dir * d


## Um Espinho estoura (combat-ground.js minePop): fere em volta (pela cadeia, com Ancorado 2), deixa o chão rachado e,
## evoluído, acende o pavio dos que estão perto, até `chain` por cadeia.
func _spike_pop(i: int, trig: bool) -> void:
	var b: Dictionary = Balance.ground
	var s := slot[i]
	var center := at[i]
	var r := reach[i]
	var chained := tick[i] > -1.0
	var dmg := power[i] * (1.0 if trig else MINE_EXPIRE_MUL)
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, dmg, _names[s], _prof[s], false, int(b["chain_root"]) if chained else 0)
	Combat.terrain.add(center, float(b["spike_pool_r"]), float(b["spike_pool_life"]), 1, 0.0, 0.0, _prof[s], _names[s], Combat.GroundTerrain.ROCK)
	var most := int(_num(s, "chain", 0.0))
	if most <= 0:
		return
	var g := firing[i]
	if g < 0:
		g = _chain_next
		_chain_next = (_chain_next + 1) % SPIKE_CHAINS
		_chain_n[g] = 1
		firing[i] = g
	var link := float(b["chain_r"])
	var lit := 0
	for j in count:
		if _chain_n[g] >= most:
			break
		if j == i or kind[j] != MINE or slot[j] != s or tick[j] > -1.0 or center.distance_squared_to(at[j]) > link * link:
			continue
		tick[j] = float(b["chain_fuse"]) + float(b["chain_gap"]) * float(lit)
		_chain_link_fx(center, at[j], tick[j])
		firing[j] = g
		lit += 1
		_chain_n[g] += 1


## Espinhos Tóxicos (spikeThrow): `count` espinhos em leque a 70–130 px à frente (com parede, mais
## perto); voam 0,25 s, ficam `dur` s e não explodem: ferem e envenenam quem pisa, cada inimigo no
## máximo a cada 0,8 s. No máximo 12 + 2n por golpe.
func _spikes(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var n := maxi(1, int(_num(s, "count", 1.0)))
	var map := _get_map()
	for k in n:
		var a := aim + (0.0 if n == 1 else (float(k) / float(n - 1) - 0.5) * SPIKE_FAN) + Rng.combat.randf_range(-SPIKE_JIT, SPIKE_JIT)
		var d := Rng.combat.randf_range(SPIKE_NEAR, SPIKE_FAR)
		var spot := origin + Vector2(cos(a) * d, sin(a) * d * 0.85)
		while d > SPIKE_BACK and map and bool(map.call("solid", spot)):
			d -= SPIKE_BACK
			spot = origin + Vector2(cos(a) * d, sin(a) * d * 0.85)
		var i := _add(SPIKE, s)
		if i < 0:
			break
		at[i] = spot
		age[i] = 0.0
		life[i] = SPIKE_FLY + _num(s, "dur", 6.0)
		tick[i] = 0.0 ## procura logo ao pousar (scan 0 no web)
		every[i] = SPIKE_REHIT
		reach[i] = _rad(s, 20.0)
		power[i] = dmg
		tint[i] = col
		for q in ORB_RING:
			_orb_ref[i * ORB_RING + q] = Combat.NONE
		_spike_fx(origin, spot, life[i])
	_cap_kind(SPIKE, s, SPIKE_KEEP + 2 * n)


## Um espinho no chão: procura a cada 0,1 s; fere quem pisou e ainda não levou nos últimos 0,8 s.
func _spike_step(i: int, delta: float) -> void:
	if age[i] < SPIKE_FLY:
		return
	tick[i] -= delta
	if tick[i] > 0.0:
		return
	tick[i] = SPIKE_SCAN
	var now := age[i]
	var ring := i * ORB_RING
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var rr := reach[i] + Combat.radius(ref)
		if at[i].distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		var free := -1
		var seen := false
		for q in ORB_RING:
			var r_ := _orb_ref[ring + q]
			if r_ == ref and now - _orb_t[ring + q] < every[i]:
				seen = true
				break
			if free < 0 and (r_ == Combat.NONE or now - _orb_t[ring + q] >= every[i]):
				free = q
		if seen:
			continue
		_orb_ref[ring + maxi(free, 0)] = ref
		_orb_t[ring + maxi(free, 0)] = now
		Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
		_spike_hit_fx(at[i])


## Espinho (T4): voa girando num arco até o chão e fica cravado, brilhando, até afundar.
func _spike_fx(from: Vector2, to: Vector2, life_: float) -> void:
	Fx.spawn(get_tree(), Fx.V_SPIKE_AIR, from - Vector2(0, LIFT), Vector2(24, 24), SPIKE_FLY, 0.0, 0.0, to - Vector2(0, 4), SPIKE_ARC)
	Fx.spawn(get_tree(), Fx.V_SPIKE, to - Vector2(0, 4), Vector2(24, 28), life_ - SPIKE_FLY, 1.0, 0.0, null, 0.0, SPIKE_FLY)


func _spike_hit_fx(at_: Vector2) -> void:
	Fx.spawn(get_tree(), Fx.V_BURST, at_ - Vector2(0, 8), Vector2(30, 30), 0.3)
	Parts.burst(get_tree(), Parts.DROP, at_ - Vector2(0, 8), 2, 70.0, -PI * 0.5, 2.0, SLUDGE, 2.0, 0.4, at_.y)


## combat.js trailPatch: poça onde o jogador está (parado, não põe outra em cima da última enquanto
## ela tem menos de 1 s); fere a cada 0,5 s; dura `dur`; no máximo 18 por golpe (Veneno 30).
func _trail_patch(s: int, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var r := _rad(s, 30.0)
	var last := _last_patch[s]
	if last >= 0 and last < count and kind[last] == PATCH and slot[last] == s and age[last] < 1.0 \
			and at[last].distance_squared_to(origin) < (r * 0.9) * (r * 0.9):
		return
	var i := _add(PATCH, s)
	if i < 0:
		return
	at[i] = origin
	age[i] = 0.0
	life[i] = _num(s, "dur", PATCH_LIFE)
	tick[i] = 0.0
	reach[i] = r
	power[i] = dmg
	tint[i] = col
	width[i] = 0.0 # 1 = névoa filha do Rancor evoluído (não gera outras)
	_last_patch[s] = i
	var poison := str(_moves[s].get("type", "")) == "poison"
	_cap_kind(PATCH, s, PATCH_CAP_POISON if poison else PATCH_CAP)
	if poison:
		# Tóxico (T4): poça de lodo que borbulha; com Gravemente envenenado, brilhos de ácido.
		var side := r * 2.0 + 4.0
		Fx.spawn(get_tree(), Fx.V_PUDDLE, origin, Vector2(side, side * 0.6), life[i], 1.0 if _num(s, "badPoison", 0.0) > 0.0 else 0.0)


## combat.js orbit: orbes em volta do jogador. Um registro por golpe, renovado a cada lançamento
## (o golpe é lançado a cada `cd`): some se o golpe sair da bolsa.
func _orbit(s: int, dmg: float, col: Color) -> void:
	var i := _find(ORBIT, s)
	if i < 0:
		i = _add(ORBIT, s)
		if i < 0:
			return
		age[i] = 0.0
		tick[i] = float(Balance.evo["fling_every"]) ## só a Rajada evoluída usa
		for k in ORB_RING:
			_orb_ref[i * ORB_RING + k] = Combat.NONE
			_orb_t[i * ORB_RING + k] = 0.0
	life[i] = age[i] + maxf(_num(s, "cd", 0.5) * 2.0, 0.6)
	var before := firing[i] if age[i] > 0.0 else 0 ## só o desenho: orbes que já estavam à vista
	firing[i] = maxi(1, int(_num(s, "count", 1.0)) + int(_player.get("orbit_add")))
	_vis[i] = 0.0 ## só o desenho: orbes extras + força extra (ver _draw_orbs)
	reach[i] = _rad(s, 60.0)
	width[i] = _sz(s, 8.0)
	pull[i] = _num(s, "speed", 3.0)
	every[i] = maxf(ORBIT_REHIT_MIN, _num(s, "cd", 0.5))
	power[i] = dmg
	tint[i] = col
	if _type(s) == "fire":
		return # Giro de Fogo: regras próprias em _fire_orbit_step
	# Poder Armazenado (storedOrbs): os acúmulos dos potenciadores dão orbes e dano a mais.
	var per := int(_num(s, "storedStacks", 0.0))
	if per > 0:
		var buffs: Variant = _player.get("buffs")
		var stacks := mini(int(Balance.evo["stored_cap"]), (buffs as Buffs).total_stacks()) if buffs is Buffs else 0
		@warning_ignore("integer_division")
		var more := mini(int(Balance.evo["stored_extra"]), stacks / per)
		firing[i] += more
		var mul_cap := float(Balance.evo["stored_mul_cap"])
		var gain := minf(mul_cap, _num(s, "storedDmg", 0.04) * float(stacks))
		power[i] = dmg * (1.0 + gain)
		_vis[i] = float(more) + (minf(0.99, gain / mul_cap) if mul_cap > 0.0 else 0.0)
	if firing[i] > before and _type(s) == "flying":
		# Rajada: cada redemoinho que entra nasce com um sopro (o redemoinho em si é desenhado a cada tique).
		for o in range(before, firing[i]):
			var a := age[i] * pull[i] + float(o) / float(firing[i]) * TAU
			Fx.spawn(get_tree(), Fx.FL_PUFF, _player.global_position + Vector2(cos(a), sin(a)) * orbit_radius(i) - Vector2(0, LIFT), Vector2.ONE * width[i] * 4.0, 0.3, 2.0)
	if firing[i] > before and _type(s) == "psychic":
		# Os orbes que entram agora (no primeiro lançamento, todos; depois, os extras que os acúmulos dão) nascem com
		# um brilho no lugar (os orbes em si são desenhados a cada tique em _draw_orbs).
		var host := _player.global_position - Vector2(0, LIFT)
		for o in range(before, firing[i]):
			var a := age[i] * pull[i] + float(o) / float(firing[i]) * TAU
			Fx.spawn(get_tree(), Fx.PE_ORB_BORN, host + Vector2(cos(a), sin(a)) * reach[i], Vector2.ONE * width[i] * 5.0, 0.3)


## Mantém no máximo `keep` entradas do tipo `k` do golpe `s`: tira as mais velhas.
func _cap_kind(k: int, s: int, keep: int) -> void:
	var n := 0
	for j in count:
		if kind[j] == k and slot[j] == s:
			n += 1
	while n > keep:
		var oldest := -1
		for j in count:
			if kind[j] == k and slot[j] == s and (oldest < 0 or age[j] > age[oldest]):
				oldest = j
		if oldest < 0:
			return
		_remove(oldest)
		n -= 1


## Raio da órbita agora: a Rajada respira ±`breathe`, num ciclo de `breathe_period` (combat.js orbit).
func orbit_radius(i: int) -> float:
	var breathe := _num(slot[i], "breathe", 0.0)
	if breathe <= 0.0:
		return reach[i]
	return reach[i] * (1.0 + breathe * sin(age[i] * TAU / float(Balance.shapes["breathe_period"])))


func _orbit_step(i: int, delta: float) -> void:
	if _type(slot[i]) == "fire":
		_fire_orbit_step(i)
		return
	var origin := _player.global_position
	var n := firing[i]
	var base := age[i] * pull[i]
	var hit_r := width[i]
	var now := age[i]
	var ring := i * ORB_RING
	var radius_now := orbit_radius(i)
	var bursts := _num(slot[i], "orbBurst", 0.0) > 0.0
	var flings := _num(slot[i], "fling", 0.0) > 0.0
	if flings:
		_fling_tick(i, delta, origin, radius_now)
	for o in n:
		if (bursts or flings) and orb_gone(slot[i], o):
			continue
		var a := base + float(o) / float(n) * TAU
		var orb := origin + Vector2(cos(a), sin(a)) * radius_now
		var m := Combat.each_in_circle(orb, hit_r, _foes)
		for k in m:
			var ref := _foes[k]
			var rr := hit_r + Combat.radius(ref)
			if orb.distance_squared_to(Combat.pos(ref)) > rr * rr:
				continue
			# Já acertado há menos de `every`?
			var free := -1
			var seen := false
			for q in ORB_RING:
				var r_ := _orb_ref[ring + q]
				if r_ == ref and now - _orb_t[ring + q] < every[i]:
					seen = true
					break
				if free < 0 and (r_ == Combat.NONE or now - _orb_t[ring + q] >= every[i]):
					free = q
			if seen:
				continue
			if free < 0:
				free = 0
			_orb_ref[ring + free] = ref
			_orb_t[ring + free] = now
			Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
			Combat.push_hit(ref, Combat.pos(ref) - origin, _prof[slot[i]])
			# Evoluído: o orbe que toca alguém em Desvarío se solta, estoura e se refaz depois.
			if bursts and o < ORB_MAX and Combat.in_desv(ref):
				_orb_burst(i, o, orb)
				break


## O orbe `o` do golpe do slot `s` está estourado, esperando se refazer?
func orb_gone(s: int, o: int) -> bool:
	if o >= ORB_MAX or not _orb_back.has(s):
		return false
	return (_orb_back[s] as PackedFloat32Array)[o] > _clock_fx


## O orbe `o` do golpe `s` some por `secs` s.
func _hide_orb(s: int, o: int, secs: float) -> void:
	if not _orb_back.has(s):
		var fresh := PackedFloat32Array()
		fresh.resize(ORB_MAX)
		_orb_back[s] = fresh
	var back: PackedFloat32Array = _orb_back[s]
	back[o] = _clock_fx + secs
	_orb_back[s] = back


## Rajada evoluída (gustFling): a cada `fling_every` s um redemoinho sai teleguiado no inimigo mais próximo e o lugar
## dele se refaz depois do mesmo tempo.
func _fling_tick(i: int, delta: float, origin: Vector2, radius_now: float) -> void:
	tick[i] -= delta
	if tick[i] > 0.0:
		return
	var e: Dictionary = Balance.evo
	var tgt := Combat.nearest_ref(origin, float(e["fling_reach"]))
	var shots := ShotSystem.of(get_tree())
	if tgt == Combat.NONE or shots == null:
		tick[i] = float(e["fling_retry"])
		return
	var s := slot[i]
	var n := firing[i]
	for o in mini(n, ORB_MAX):
		if orb_gone(s, o):
			continue
		tick[i] = float(e["fling_every"])
		_hide_orb(s, o, float(e["fling_every"]))
		var a := age[i] * pull[i] + float(o) / float(n) * TAU
		var from := origin + Vector2(cos(a), sin(a)) * radius_now
		var move := {"id": _id(s) + "#fling", "name": _names[s], "type": _type(s), "kind": "homing",
			"speed": float(e["fling_speed"]) * _shot_speed_mul(), "life": e["fling_life"], "homing": e["fling_homing"],
			"pierce": int(_num(s, "flingPierce", 0.0)), "knock": _num(s, "knock", 0.0)}
		shots.dart(move, from, (Combat.pos(tgt) - from).angle(), power[i], width[i], tint[i])
		# Desenho: o redemoinho se solta com um sopro no lugar dele (o diamante da Pedra, com um brilho).
		if _type(s) == "rock":
			RockFx.chip(get_tree(), from, RockFx.CHIP_DIAMOND)
		else:
			Fx.spawn(get_tree(), Fx.FL_PUFF, from - Vector2(0, LIFT), Vector2.ONE * width[i] * 4.0, 0.3, 2.0)
		return


func _orb_burst(i: int, o: int, spot: Vector2) -> void:
	var s := slot[i]
	_hide_orb(s, o, float(Balance.evo["orb_back"]))
	var r := float(Balance.evo["orb_burst_r"]) * Combat.area_mul(_player)
	var dmg := power[i] * float(Balance.evo["orb_burst_dmg"])
	var n := Combat.each_in_circle(spot, r, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if spot.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, dmg, _names[s], _prof_evo[s])
	# O orbe se parte: cacos, onda até o raio do estouro, luz e motas.
	var fx_at := spot - Vector2(0, LIFT)
	Fx.spawn(get_tree(), Fx.PE_ORB_POP, fx_at, Vector2.ONE * (r * 2.0 + 8.0), 0.42)
	Fx.spawn(get_tree(), Fx.L_FLASH, fx_at, Vector2.ONE * r * 2.2, 0.22, Fx.LIGHT_PSYCHIC)
	Parts.burst(get_tree(), Parts.MOTE, fx_at, 5, 110.0, 0.0, TAU, PSY_PALE, 2.0, 0.5)
	Cam.kick_in(get_tree(), 2.0)


# ---------------------------------------------------------------- evoluções de Psíquico e Veneno

## Psicorraio evoluído: de cada atingido em Desvarío o raio salta (no máximo `bounce_max`) para o mais perto ainda não
## atingido, com parte do dano.
func _beam_bounce(s: int, marked: int, dmg: float) -> void:
	var e: Dictionary = Balance.evo
	var reach_ := float(e["bounce_reach"])
	var total := marked
	var jumps := 0
	for k in marked:
		if jumps >= int(e["bounce_max"]) or total >= _struck.size():
			return
		var from_ref := _struck[k]
		if not Combat.is_alive(from_ref) or not Combat.in_desv(from_ref):
			continue
		var from := Combat.pos(from_ref)
		var n := Combat.each_in_circle(from, reach_, _burst_foes)
		var best := Combat.NONE
		var bd := reach_ * reach_
		for j in n:
			var ref := _burst_foes[j]
			var d := from.distance_squared_to(Combat.pos(ref))
			if d >= bd:
				continue
			var seen := false
			for q in total:
				if _struck[q] == ref:
					seen = true
					break
			if not seen:
				bd = d
				best = ref
		if best == Combat.NONE:
			continue
		jumps += 1
		_struck[total] = best
		total += 1
		var to := Combat.pos(best)
		# Ricochete: raio fino em zigue-zague que corre de quem estava em Desvarío ao próximo, com estrela no salto.
		Fx.spawn(get_tree(), Fx.PE_RICO, (from + to) * 0.5 - Vector2(0, LIFT), Vector2(from.distance_to(to) + 48.0, 44.0), 0.34, 0.0, (to - from).angle(), null, 0.0, float(jumps - 1) * 0.06)
		Combat.strike(best, dmg * float(e["bounce_dmg"]), _names[s], _prof[s])


## Extrassensorial evoluído: o pulso volta, puxa todos até perto de quem lançou e gasta a Confusão deles.
func _psy_pull(s: int, dmg: float) -> void:
	var e: Dictionary = Balance.evo
	var origin := _player.global_position
	var r := _rad(s, 90.0)
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		var p := Combat.pos(ref)
		if origin.distance_squared_to(p) > rr * rr:
			continue
		_tug(ref, origin, origin.distance_to(p) * float(e["pull_frac"]), PLAYER_R + Combat.radius(ref) + float(e["pull_gap"]))
		Combat.strike(ref, dmg, _names[s], _prof_evo[s])
	# O pulso volta: anel que fecha no Pokémon com riscos de sucção e clarão no fim (quad achatado como o P_WAVE).
	Fx.spawn(get_tree(), Fx.PE_IMPLODE, origin, Vector2(r * 2.0, r * 2.0 / 1.6), 0.4)
	Fx.spawn(get_tree(), Fx.L_GROUND, origin, Vector2(r * 1.6, r * 0.8), 0.35, Fx.LIGHT_PSYCHIC)
	Cam.kick_in(get_tree(), 2.0)


## Bola de Névoa evoluída: ao se dissipar, a névoa implode, puxa e fere gastando a Confusão.
func _mist_collapse(i: int) -> void:
	var e: Dictionary = Balance.evo
	var s := slot[i]
	var center := at[i]
	var r := reach[i] * float(e["collapse_r"])
	var dmg := width[i] * float(e["collapse_dmg"])
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		_tug(ref, center, float(e["collapse_tug"]), float(e["collapse_gap"]))
		Combat.strike(ref, dmg, _names[s], _prof_evo[s])
	# A bruma gira em espiral, fecha no centro e estoura.
	Fx.spawn(get_tree(), Fx.PE_MIST, center - Vector2(0, 4), Vector2(r * 2.1, r * 1.7), 0.55)
	Fx.spawn(get_tree(), Fx.L_FLASH, center - Vector2(0, LIFT), Vector2.ONE * r * 1.4, 0.2, Fx.LIGHT_PSYCHIC, 0.0, null, 0.0, 0.42)
	Cam.kick_in(get_tree(), 2.0)


## Sala Invertida evoluída: puxa devagar quem está dentro.
func _zone_pull(i: int, delta: float) -> void:
	var center := at[i]
	var step := float(Balance.evo["zone_pull"]) * delta
	var gap := float(Balance.evo["zone_gap"])
	var n := Combat.each_in_circle(center, reach[i], _foes)
	for k in n:
		_tug(_foes[k], center, step, gap)


## Sala Invertida evoluída: a batida fere mais forte e gasta a Confusão.
func _zone_beat(i: int) -> void:
	var s := slot[i]
	var center := at[i]
	var n := Combat.each_in_circle(center, reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var rr := reach[i] + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, power[i] * float(Balance.evo["beat_dmg"]), _names[s], _prof_evo[s])
	# Batida: o anel fecha no centro e volta forte até a borda, com luz no chão e tranco.
	var r := reach[i]
	Fx.spawn(get_tree(), Fx.PE_BEAT, center, Vector2(r * 2.0 + 8.0, r * 2.0 / 1.6 + 8.0), 0.5)
	Fx.spawn(get_tree(), Fx.L_GROUND, center, Vector2(r * 2.4, r * 1.2), 0.4, Fx.LIGHT_PSYCHIC, 0.0, null, 0.0, 0.08)
	Cam.kick_in(get_tree(), 1.5)


## Psicocorte evoluído: um ponto do corte residual que fica no caminho de volta (não fere: confunde e atrasa).
## `vel` (px/s da lâmina) só orienta o desenho: cada ponto vira um trecho de fenda no rumo da volta.
func cut_trail(at_: Vector2, move: Dictionary, vel: Vector2 = Vector2.ZERO) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var e: Dictionary = Balance.evo
	var s := _slot(move)
	var i := _add(CUT, s)
	if i < 0:
		return
	at[i] = at_
	age[i] = 0.0
	life[i] = float(e["trail_life"])
	tick[i] = float(e["trail_first"])
	reach[i] = float(e["trail_r"])
	tint[i] = Color(1.0, 0.84, 0.93)
	_vis[i] = vel.angle() ## só o desenho: rumo do trecho de fenda (_draw_live_t6)
	width[i] = vel.length() * float(e["trail_every"]) ## só o desenho: comprimento do trecho
	_cap_kind(CUT, s, int(e["trail_cap"]))


func _cut_step(i: int, delta: float) -> void:
	tick[i] -= delta
	if tick[i] > 0.0:
		return
	var e: Dictionary = Balance.evo
	tick[i] = float(e["trail_tick"])
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var rr := reach[i] + Combat.radius(ref)
		if at[i].distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.confuse(ref, 1, 0.0)
		Combat.slow(ref, float(e["trail_slow"]), float(e["trail_slow_dur"]))


## Poça filha de uma evolução (Lama Tóxica, fosso da Onda de Lama): poça comum que envenena 1 acúmulo.
func puddle(at_: Vector2, parent: Dictionary, r: float, dur: float, dmg: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var parent_s := _slot(parent)
	if not _child_of.has(parent_s):
		_child_of[parent_s] = {"id": str(parent.get("id", "")) + "#puddle", "name": parent.get("name", ""), "type": "poison",
			"kind": "trail", "poison": 1}
	var s := _slot(_child_of[parent_s])
	var i := _add(PATCH, s)
	if i < 0:
		return
	r *= Combat.area_of(_player, parent)
	at[i] = at_
	age[i] = 0.0
	life[i] = dur
	tick[i] = float(Balance.evo["puddle_tick"])
	reach[i] = r
	power[i] = dmg
	tint[i] = Color(0.71, 0.36, 0.84)
	_cap_kind(PATCH, s, PATCH_CAP_POISON)
	var side := r * 2.0 + 4.0
	Fx.spawn(get_tree(), Fx.V_PUDDLE, at_, Vector2(side, side * 0.6), dur, 0.0)


## Tóxico evoluído: a poça que seca sobe numa nuvem de gás maior, que fere e envenena.
func _gas_puff(i: int) -> void:
	var e: Dictionary = Balance.evo
	var s := slot[i]
	var center := at[i]
	var r := reach[i] * float(e["gas_r"])
	var dmg := power[i] * float(e["gas_dmg"])
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		if Combat.is_alive(ref):
			Combat.poison(ref, 1)
	# Nuvem de gás do tamanho do acerto (r), que sobe e se desfaz; com muitas poças secando juntas, no máximo uma a
	# cada GAS_FX_GAP s.
	if _clock_fx - _gas_fx_t >= GAS_FX_GAP:
		_gas_fx_t = _clock_fx
		Fx.spawn(get_tree(), Fx.VE_GAS, center - Vector2(0, LIFT), Vector2(r * 2.0, r * 1.7), 1.1, 0.0, 0.0, center - Vector2(0, LIFT + 10.0))


## Onda de Lama evoluída: quando a onda acaba, um anel de poças na borda.
func _moat(i: int) -> void:
	var e: Dictionary = Balance.evo
	var s := slot[i]
	var n := maxi(1, int(_num(s, "moat", 1.0)))
	var center := at[i]
	var r := reach[i] * float(e["moat_at"])
	var dmg := power[i] * float(e["moat_dmg"])
	var move: Dictionary = _moves[s]
	var a0 := Rng.combat.randf() * TAU
	for k in n:
		puddle(center + Vector2.from_angle(a0 + float(k) / float(n) * TAU) * r, move, float(e["moat_r"]), float(e["moat_dur"]), dmg)
	# A onda vira uma muralha de lodo no raio do anel, com bojos onde nascem as poças, e cada poça respinga.
	var side := r * 2.0 / MOAT_RING_UV
	Fx.spawn(get_tree(), Fx.VE_MOAT, center, Vector2(side, side), 0.6, float(n), a0)
	for k in n:
		var spot := center + Vector2.from_angle(a0 + float(k) / float(n) * TAU) * r
		Parts.burst(get_tree(), Parts.DROP, spot - Vector2(0, 6), 3, 110.0, -PI * 0.5, 2.0, SLUDGE, 3.0, 0.5, spot.y)


## Espinhos Tóxicos evoluídos: o espinho que acaba salta no inimigo mais perto com o dano inteiro.
func _spike_jump(i: int) -> void:
	var e: Dictionary = Balance.evo
	var best := Combat.nearest_ref(at[i], float(e["jump_reach"]))
	var shots := ShotSystem.of(get_tree())
	if best == Combat.NONE or shots == null:
		return
	var s := slot[i]
	var move := {"id": _id(s) + "#jump", "name": _names[s], "type": "poison", "kind": "projectile",
		"speed": e["jump_speed"], "life": e["jump_life"], "pierce": 0, "poison": _moves[s].get("poison", 1)}
	shots.dart(move, at[i], (Combat.pos(best) - at[i]).angle(), power[i], float(e["jump_r"]), tint[i])


## Corte Venenoso evoluído: depois do segundo corte, o X sai voando e atravessa todos.
func _cross_fly(s: int, aim: float, dmg: float, col: Color) -> void:
	var e: Dictionary = Balance.evo
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var r := _rad(s, 58.0)
	var sp := float(e["cross_speed"])
	var move := {"id": _id(s) + "#fly", "name": _names[s], "type": "poison", "kind": "projectile", "speed": sp,
		"life": float(e["cross_range"]) / sp, "pierce": 999, "poison": _moves[s].get("poison", 1),
		"crit": _moves[s].get("crit", 0.0), "critVsPoison": _moves[s].get("critVsPoison", 0.0)}
	var from := _player.global_position + Vector2.from_angle(aim) * r * float(e["cross_ahead"])
	shots.dart(move, from, aim, dmg * float(e["cross_dmg"]), r * float(e["cross_r"]), col)


# ---------------------------------------------------------------- que duram

## jet: chorro na mira que segue o jogador por `dur` s e fere a cada `rate` s. Um por golpe: lançar
## de novo renova.
func _jet(s: int, dmg: float, col: Color) -> void:
	var i := _find(JET, s)
	var fresh := i < 0
	if i < 0:
		i = _add(JET, s)
		if _num(s, "ramp", 0.0) > 0.0:
			_drill_ref.fill(Combat.NONE)
	if i < 0:
		return
	if _num(s, "rush", 0.0) > 0.0 and _player.has_method("rush"):
		# Combate Corpo a Corpo: a defesa cai enquanto dura e um tempo depois.
		# Par P5: cada acúmulo de potenciador de Lutador alivia `rush_per` da perda de defesa.
		var cut := _num(s, "rush", 0.3)
		var held: Variant = _player.get("buffs")
		if held != null:
			cut *= maxf(0.0, 1.0 - float(Balance.fight["rush_per"]) * float(held.call("stacks_of_type", &"fighting")))
		_player.call("rush", cut, _num(s, "dur", 0.45) + _num(s, "rushTail", 1.5))
		FightFx.rush_aura(_player)
	age[i] = 0.0
	life[i] = _num(s, "dur", 0.45)
	every[i] = _num(s, "rate", 0.085)
	tick[i] = 0.0
	power[i] = dmg
	# jetMetrics (combat.js:1075): o comprimento cresce com o fator mesmo sem a marca de área (Drill
	# Run); a largura só com ela.
	reach[i] = _num(s, "radius", 118.0) * Combat.area_mul(_player)
	width[i] = _wid(s, 22.0)
	tint[i] = col
	_vis[i] = reach[i] ## só o desenho: ponta da broca e rampa (_drill_fx)
	if _type(s) == "fire":
		_fire_jet(i, s, fresh)


## chargeUp: carrega `charge` s parado na boca e dispara um raio. O Raio Solar segue `dur` s
## acertando a cada 0,12 s com 45%. Um por golpe.
func _charge(s: int, dmg: float, col: Color) -> void:
	if _find(CHARGE, s) >= 0:
		return
	var i := _add(CHARGE, s)
	if i < 0:
		return
	age[i] = 0.0
	life[i] = _num(s, "charge", CHARGE_DEFAULT)
	power[i] = dmg
	firing[i] = 0
	fix_aim[i] = NAN
	tint[i] = col
	if _id(s) == "solar-beam":
		# vfx-grass.js sunCharge: o halo quente se fecha durante a carga.
		# Visual próprio (T3): uma coluna de sol desce sobre o Pokémon e acende o chão.
		Fx.spawn(get_tree(), Fx.G_CHARGE, _player.global_position - Vector2(0, SUN_COLUMN * 0.5 - 4.0), Vector2(48, SUN_COLUMN), life[i])
		Fx.spawn(get_tree(), Fx.L_HOLD, _player.global_position - Vector2(0, LIFT), Vector2(96, 96), life[i], Fx.LIGHT_SUN)
	elif _id(s) == "hyper-beam":
		# vfx-normal.js hyperCharge: partículas sugadas para o orbe na boca (26 px à frente).
		var aim := float(_player.get("aim"))
		var mouth := _player.global_position + Vector2(cos(aim) * 26.0, -14.0 + sin(aim) * 14.0)
		Fx.spawn(get_tree(), Fx.N_CHARGE, mouth, Vector2(NORMAL_CHARGE_PX, NORMAL_CHARGE_PX), life[i] + 0.05)
		# Luz que cresce na boca e no chão durante a carga (T3b).
		Fx.spawn(get_tree(), Fx.L_HOLD, mouth, Vector2(110, 110), life[i] + 0.05, Fx.LIGHT_HYPER)
	elif _id(s) == "focus-blast":
		FightFx.focus_charge(get_tree(), _player.global_position, life[i])


## vortex: redemoinho no inimigo mais perto (alcance 300) ou 120 px à frente; dura `dur`, puxa
## `pull` px/s e fere a cada 0,4 s. No máximo 2 por jogador: o mais velho some.
func _vortex(s: int, aim: float, dmg: float, col: Color) -> void:
	var origin := _player.global_position
	var tgt := Combat.nearest_ref(origin, VORTEX_REACH)
	var spot := Combat.pos(tgt) if tgt != Combat.NONE else origin + Vector2(cos(aim) * 120.0, sin(aim) * 100.0)
	var extra := _upgrade("vortex_add") # Redemoinho extra: mais um sobre os próximos inimigos, puxando mais
	_open_vortex(s, spot, dmg, col, extra)
	if extra <= 0 or tgt == Combat.NONE:
		return
	var near := Combat.each_in_circle(origin, VORTEX_REACH, _foes)
	for want in extra:
		var best := -1
		var best_d := INF
		for k in near:
			var ref := _foes[k]
			if ref == tgt or ref == Combat.NONE:
				continue
			var d := origin.distance_squared_to(Combat.pos(ref))
			if d < best_d:
				best_d = d
				best = k
		if best < 0:
			return
		_open_vortex(s, Combat.pos(_foes[best]), dmg, col, extra)
		_foes[best] = Combat.NONE


func _open_vortex(s: int, spot: Vector2, dmg: float, col: Color, extra: int, twin_ok := true) -> void:
	var twin := _num(s, "collapse", 0.0) > 0.0 and _num(s, "twin", 0.0) > 0.0 ## Tumba de Areia evoluída: dois poços
	var cross := _num(s, "rift", 0.0) > 0.0 and _num(s, "cross", 0.0) > 0.0 ## Fenda Espacial evoluída: duas fendas em X
	var keep := (VORTEX_KEEP + extra) * (2 if (twin or cross) else 1)
	var mine := 0
	var oldest := -1
	for j in count:
		if kind[j] == VORTEX:
			mine += 1
			if oldest < 0 or age[j] > age[oldest]:
				oldest = j
	if mine >= keep and oldest >= 0:
		_remove(oldest)
	var i := _add(VORTEX, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = _num(s, "dur", 2.6)
	tick[i] = 0.0
	power[i] = dmg
	reach[i] = _rad(s, 72.0)
	pull[i] = _num(s, "pull", 140.0) * (1.0 + float(Balance.syn["vortex_pull"]) * float(extra))
	tint[i] = col
	_vis[i] = fposmod(_clock_fx * 0.618 + spot.x * 0.013, 1.0) ## só o desenho: semente do funil do Furacão
	width[i] = 0.0
	if _num(s, "rift", 0.0) > 0.0:
		_open_rift(i, s, spot, dmg, col, extra, cross)
		return
	if twin and twin_ok:
		_queue(PEND_WELL, spot, dmg, _num(s, "twin", 0.8), float(s))
	if _id(s) == "sand-tomb":
		if Weather.kind == "sand":
			reach[i] *= 1.25 # com tempestade de areia o poço é maior e dura mais (combat-ground.js:298)
			life[i] *= 1.5
		_tomb_open_fx(spot, reach[i])
	if _id(s) == "whirlpool":
		Fx.spawn(get_tree(), Fx.W_WHIRL, spot, Vector2(reach[i] * 2.2, reach[i] * 1.3), life[i])
		Fx.spawn(get_tree(), Fx.W_WHIRL_TOP, spot, Vector2(reach[i] * 2.4, reach[i] * 1.9), life[i], reach[i] * WHIRL_RIM)
		Fx.spawn(get_tree(), Fx.W_RIPPLE, spot, Vector2(reach[i] * 3.0, reach[i] * 1.8), 0.7)
		Parts.burst(get_tree(), Parts.DROP, spot - Vector2(0, 4), 12, 130.0, -PI * 0.5, TAU, WATER, 3.0, 0.7, spot.y + 6.0)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	_clock_fx += delta
	if _fh_n > 0:
		_fire_hold_tick(delta)
	if _thief_t > 0.0:
		_thief_t -= delta
		if _thief_t <= 0.0:
			_thief_stk = 0
	if _swell > 0:
		_swell_t -= delta
		if _swell_t <= 0.0:
			_swell = 0
	# Área de companheiro: o que ela fere não usa a chance de crítico do jogador.
	Combat.by_ally = _player != null and _player.has_method("attack_factor")
	Combat.ally_kit = Combat.kit_of(_player) if Combat.by_ally else 0
	if _pend_n > 0:
		_tick_pending(delta)
	_loop_wait -= delta
	if _nitro > 0:
		_nitro_t -= delta
		if _nitro_t <= 0.0 and _player != null:
			_set_nitro(0)
	var i := count - 1
	while i >= 0:
		if _step(i, delta):
			_remove(i)
		i -= 1
	Combat.by_ally = false
	var m := mark_n - 1
	while m >= 0:
		mark_age[m] += delta
		if mark_age[m] >= mark_life[m]:
			_remove_mark(m)
		m -= 1
	if _mag_t > 0.0:
		_mag_t -= delta
	if count > 0 or mark_n > 0 or _mag_t > -delta:
		queue_redraw()
	_draw_beams(delta)
	_draw_actors(delta)
	_draw_vines(delta)
	_draw_live(delta)
	_pops_left = POP_CAP


func _step(i: int, delta: float) -> bool:
	age[i] += delta
	if _player == null:
		return true
	match kind[i]:
		STING:
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] += float(Balance.shapes["sting_gap"])
				_sting_hit(i)
				width[i] += 1.0
			return int(width[i]) >= firing[i]
		SWEEP:
			return _step_sweep(i, delta)
		VINE:
			return _step_vine(i, delta)
		STUNZONE:
			if age[i] >= life[i]:
				_stun_zone_burst(i)
				return true
			return false
		VACUUM:
			_vacuum_pull(i, delta)
			if age[i] >= life[i]:
				_vacuum_burst(i)
				return true
			return false
		GHOST:
			return _step_ghost(i, delta)
		HAZE:
			return _haze_step(i)
		TORCH:
			return _torch_step(i, delta)
		THROW:
			return _throw_step(i, delta)
		WISP:
			return _wisp_step(i, delta)
		DECOY:
			if age[i] >= life[i]:
				_pop_decoy(i)
				return true
			return false
		QUAKE:
			return _step_quake(i, delta)
		JET:
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] = every[i]
				_jet_strike(i)
			if age[i] < life[i]:
				return false
			if _num(slot[i], "lastPunch", 0.0) > 0.0:
				_last_punch(i)
			elif _num(slot[i], "finale", 0.0) > 0.0:
				_drill_end(i)
			return true
		CHARGE:
			var aim := float(_player.get("aim"))
			if firing[i] == 0:
				if _num(slot[i], "bestLine", 0.0) > 0.0:
					# Hiper-raio: fixa a fileira com mais inimigos nos últimos 0,2 s da carga.
					if is_nan(fix_aim[i]) and age[i] >= life[i] - LINE_PICK:
						fix_aim[i] = best_line(_player.global_position, aim, _num(slot[i], "radius", 200.0), _num(slot[i], "width", 24.0))
						# A seta da fileira escolhida pisca até o disparo.
						Fx.spawn(get_tree(), Fx.N_ARROW, _player.global_position - Vector2(0, 14), Vector2(140, 40), LINE_PICK + 0.02, 0.0, fix_aim[i])
					if not is_nan(fix_aim[i]):
						aim = fix_aim[i]
				if age[i] < life[i]:
					if _id(slot[i]) == "hyper-beam" and floorf(age[i] * 20.0) != floorf((age[i] - delta) * 20.0):
						_charge_suck(aim)
					return false
				if _id(slot[i]) == "rock-wrecker":
					_wreck(slot[i], aim, power[i], tint[i])
					return true
				if _type(slot[i]) == "fire":
					_overheat_fire(i)
					return true
				if _id(slot[i]) == "focus-blast":
					_focus_ball(slot[i], aim, power[i], tint[i])
					return true
				_beam(slot[i], aim, power[i], tint[i], false)
				if str(_moves[slot[i]].get("id", "")) != "solar-beam":
					return true
				firing[i] = 1
				age[i] = 0.0
				life[i] = _num(slot[i], "dur", 0.4)
				tick[i] = SOLAR_TICK
				return false
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] += SOLAR_TICK
				_beam(slot[i], aim, power[i], tint[i], true)
			return age[i] >= life[i]
		SPIN:
			var roll := _num(slot[i], "roll", 0.0)
			if roll > 0.0:
				# Evoluído: cada trecho andado dá mais uma volta.
				width[i] += ghost_vel[i].distance_to(_player.global_position)
				ghost_vel[i] = _player.global_position
				var laps := reach[i]
				while width[i] >= roll and int(reach[i]) < int(Balance.evo["roll_max"]):
					width[i] -= roll
					reach[i] += 1.0
					firing[i] += 1
				if reach[i] > laps:
					_lap_fx(i)
			tick[i] -= delta
			if tick[i] > 0.0:
				return false
			tick[i] = every[i]
			_spin_hit(i)
			firing[i] -= 1
			if firing[i] <= 0 and _id(slot[i]) == "rapid-spin":
				# Desenho: o casco ainda fica um pouco depois do último giro.
				_shell_tail = every[i] + SHELL_TAIL
				_shell_tail_r = fix_aim[i]
			if firing[i] <= 0:
				_spin_end(i)
			return firing[i] <= 0
		PULSE:
			at[i] = _player.global_position
			var front := pulse_grow(minf(1.0, age[i] / life[i])) * reach[i]
			# Acerta quem entrou na faixa entre a frente anterior e a atual (cada um uma vez, se não
			# andar para dentro da parte já varrida; o web guarda um Set de atingidos).
			var n := Combat.each_in_circle(at[i], front, _foes)
			for k in n:
				var ref := _foes[k]
				var d := at[i].distance_to(Combat.pos(ref)) - Combat.radius(ref)
				if d > width[i] and d <= front:
					var fell := Combat.pos(ref)
					Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
					if _num(slot[i], "chain", 0.0) > 0.0 and not Combat.is_alive(ref):
						_chain_at.append(fell)
			width[i] = front
			if age[i] >= life[i] and _num(slot[i], "moat", 0.0) > 0.0:
				_moat(i)
			# Depois da varredura: o estouro pequeno reaproveita o buffer de alvos.
			if not _chain_at.is_empty():
				for fell: Vector2 in _chain_at:
					_chain_boom(slot[i], fell, power[i])
				_chain_at.clear()
			return age[i] >= life[i]
		METEOR:
			if age[i] < life[i]:
				return false
			if _type(slot[i]) == "fire":
				_rock_land(i)
				return true
			_blast(at[i], reach[i], power[i], slot[i])
			if _num(slot[i], "field", 0.0) > 0.0 and _type(slot[i]) == "ice":
				_ice_field(slot[i], at[i], power[i])
			# Par Neve em Pó + Granizo: a bola que cai dentro do raio da Neve soma Frio a mais.
			if _id(slot[i]) == "hail" and has_move("powder-snow") and _player.global_position.distance_squared_to(at[i]) <= float(Balance.ice["pair_snow_r"]) * float(Balance.ice["pair_snow_r"]):
				_cold_ring(at[i], reach[i], int(Balance.ice["pair_hail_snow_cold"]))
			if _num(slot[i], "crush", 0.0) > 0.0:
				_crush(slot[i], at[i], reach[i], power[i])
			if _num(slot[i], "aimed", 0.0) > 0.0:
				_moon_lock(at[i], reach[i], power[i], slot[i])
			if _num(slot[i], "weakAdd", 0.0) > 0.0:
				_weak_burst(at[i], reach[i], int(_num(slot[i], "weakAdd", 0.0)))
			if _num(slot[i], "shards", 0.0) > 0.0:
				_moon_shards(i)
			if _num(slot[i], "frags", 0.0) > 0.0:
				_comet_shards(i)
			if _num(slot[i], "rubble", 0.0) > 0.0:
				_rubble(i)
			if _num(slot[i], "stoneBoom", 0.0) > 0.0:
				_pop_stones(at[i], reach[i])
			if _num(slot[i], "line", 0.0) > 0.0:
				_arrow_land(i)
			elif _type(slot[i]) == "rock":
				RockFx.slide_land(get_tree(), at[i], reach[i])
			elif _type(slot[i]) == "dragon":
				DragonFx.meteor_land(get_tree(), at[i], reach[i], _vis[i] > 0.5)
			elif _type(slot[i]) == "fairy":
				FairyFx.moon_land(get_tree(), at[i], reach[i], _vis[i] > 0.5)
			elif _type(slot[i]) == "steel":
				SteelFx.meteor_land(get_tree(), at[i], reach[i], _vis[i] > 0.5)
			elif _type(slot[i]) == "ice":
				IceFx.hail_land(get_tree(), at[i], reach[i], _num(slot[i], "field", 0.0) > 0.0) # Granizo (golpes-gelo, T6)
			else:
				_mark(M_RING, at[i], at[i], reach[i], 0.0, 0.0, 0.35, tint[i])
			return true
		MINE:
			var armed := age[i] >= MINE_ARM
			var trig := armed and Combat.first_in_circle(at[i], MINE_TRIGGER) != Combat.NONE
			if tick[i] > -1.0:
				tick[i] = maxf(0.0, tick[i] - delta)
				trig = trig or tick[i] <= 0.0
			if _num(slot[i], "ahead", 0.0) > 0.0:
				if not trig and age[i] < life[i]:
					return false
				_spike_pop(i, trig)
				_spike_pop_fx(i, trig)
				return true
			if trig or age[i] >= life[i]:
				if trig and _num(slot[i], "lockPull", 0.0) > 0.0:
					_lock_pull(at[i], reach[i])
				_blast(at[i], reach[i], power[i] * (1.0 if trig else MINE_EXPIRE_MUL), slot[i])
				if _num(slot[i], "bed", 0.0) > 0.0:
					_bed_add(i)
				if trig and _num(slot[i], "stun", 0.0) > 0.0 and _type(slot[i]) == "fairy":
					_lock_stun(at[i], reach[i], _num(slot[i], "stun", 1.0))
				if trig and firing[i] != -9 and _num(slot[i], "fieldSplit", 0.0) > 0.0:
					_field_split(i)
				if _type(slot[i]) == "bug":
					_web_pop_fx(i, trig)
				elif _type(slot[i]) == "rock":
					RockFx.stone_pop(get_tree(), at[i], reach[i], trig)
				elif _type(slot[i]) == "fairy":
					# Fechadura de Fada (golpes-fada, T6): as fadas se fecham, o cadeado acende e o anel prende enquanto dura.
					var lock_s := _num(slot[i], "stun", 1.0)
					FairyFx.lock_pop(get_tree(), at[i], reach[i], trig, _num(slot[i], "lockPull", 0.0) > 0.0, reach[i] * LOCK_PULL_R, lock_s)
				elif _type(slot[i]) == "steel":
					SteelFx.spikes_pop(get_tree(), at[i], reach[i], trig) # Espinhos de Aço (golpes-aco, T6)
				else:
					_mark(M_RING, at[i], at[i], reach[i], 0.0, 0.0, 0.3, tint[i])
				return true
			return false
		RAIL:
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] = RAIL_SCAN
				_rail_scan(i)
			return age[i] >= life[i]
		BED:
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] = BED_TICK
				_blast(at[i], reach[i], power[i], slot[i])
			return age[i] >= life[i]
		STICK:
			Combat.magnet_pull(at[i], _num(slot[i], "pull", 64.0), STICK_PULL * delta)
			if age[i] < life[i]:
				return false
			_blast(at[i], reach[i], power[i], slot[i])
			SteelFx.bomb_boom(get_tree(), at[i], reach[i], true) # só o desenho (golpes-aco, T6)
			return true
		BASH:
			if age[i] < life[i]:
				return false
			_bash_hit(i)
			return true
		SHOCK:
			if age[i] < life[i]:
				return false
			_shock_hit(i)
			return true
		LEAP:
			if age[i] < life[i]:
				return false
			_blast(at[i], reach[i], power[i], slot[i])
			if _type(slot[i]) == "ice":
				_cold_ring(at[i], reach[i], int(width[i]))
				# Só o desenho (golpes-gelo, T6): o cristal da Ventisca, o congelado do Frio Polar ou a avalanche menor do par P5.
				var look_ := IceFx.BURST_CRYSTAL if _id(slot[i]) == "ice-beam" else (IceFx.BURST_POLAR if _id(slot[i]) == "freeze-dry" else IceFx.BURST_AVALANCHE)
				IceFx.burst(get_tree(), at[i], reach[i], look_)
			elif _id(slot[i]) == "shadow-ball":
				GhostFx.ball_pop(get_tree(), at[i], reach[i]) # só o desenho (golpes-fantasma, T6): explosão no fim do alcance
			elif _id(slot[i]) == "spectral-thief":
				GhostFx.thief_pop(get_tree(), at[i], reach[i], true) # só o desenho (golpes-fantasma, T6): a cópia sombria
			else:
				DarkFx.leap_hit(get_tree(), at[i]) # só o desenho (golpes-sombrio, T6): as fauces fecham
			return true
		EMBER:
			# Brasa do Sopro evoluído: a cada 0,3 s fere (e deixa Ferida) em 24 px.
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] = EMBER_TICK
				_blast(at[i], reach[i], power[i], slot[i])
			return age[i] >= life[i]
		PATCH:
			tick[i] -= delta
			if tick[i] <= 0.0 and _type(slot[i]) == "fire":
				tick[i] = FIRE_PATCH_TICK
				_fire_blast(at[i], reach[i], power[i] * FIRE_PATCH_MUL, slot[i], int(_num(slot[i], "burn", 1.0)))
			elif tick[i] <= 0.0:
				tick[i] = PATCH_TICK
				if _num(slot[i], "spawnOnKill", 0.0) > 0.0 and width[i] == 0.0:
					_grudge_tick(i)
				else:
					_blast(at[i], reach[i], power[i], slot[i])
			if age[i] >= life[i] and _num(slot[i], "gasCloud", 0.0) > 0.0:
				_gas_puff(i)
			return age[i] >= life[i]
		ORBIT:
			_orbit_step(i, delta)
			return age[i] >= life[i]
		WIND:
			_wind_step(i, delta)
			return age[i] >= life[i]
		SPIKE:
			_spike_step(i, delta)
			if age[i] >= life[i] and _num(slot[i], "spikeJump", 0.0) > 0.0:
				_spike_jump(i)
			return age[i] >= life[i]
		CUT:
			_cut_step(i, delta)
			return age[i] >= life[i]
		FOG:
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] = MIST_EVERY
				var n := Combat.each_in_circle(at[i], reach[i], _foes)
				for k in n:
					var ref := _foes[k]
					var rr := reach[i] + Combat.radius(ref)
					if at[i].distance_squared_to(Combat.pos(ref)) > rr * rr:
						continue
					var p := _prof_one[slot[i]] if Combat.conf_stacks(ref) < MIST_CONF_BELOW else _prof_alt[slot[i]]
					Combat.strike(ref, power[i], _names[slot[i]], p)
			if age[i] >= life[i] and _num(slot[i], "mistCollapse", 0.0) > 0.0:
				_mist_collapse(i)
			return age[i] >= life[i]
		ECHO:
			if age[i] < life[i]:
				return false
			_echo_end(i)
			return true
		FUTURE:
			if age[i] < life[i]:
				return false
			# A queda não põe confusão (a marca já pôs); a Colheita e o k do golpe valem.
			_blast(at[i], reach[i], power[i], slot[i], _prof_alt[slot[i]])
			# Coluna de luz que desce do alto e anel de impacto.
			var fr := reach[i]
			Fx.spawn(get_tree(), Fx.P_FALL, at[i] - Vector2(0, FALL_TOP * 0.5), Vector2(fr * 2.0, fr + FALL_TOP), 0.65)
			Fx.spawn(get_tree(), Fx.L_FLASH, at[i] - Vector2(0, LIFT), Vector2(fr * 2.4, fr * 2.4), 0.3, Fx.LIGHT_PSYCHIC)
			Fx.spawn(get_tree(), Fx.L_GROUND, at[i], Vector2(fr * 2.4, fr * 1.2), 0.5, Fx.LIGHT_PSYCHIC)
			Parts.burst(get_tree(), Parts.MOTE, at[i] - Vector2(0, LIFT), 8, 120.0, -PI * 0.5, 2.4, PSY, 3.0, 0.7)
			Cam.kick_in(get_tree(), 3.0)
			return true
		ZONE:
			if _num(slot[i], "weakTick", 0.0) > 0.0:
				return _mist_step(i, delta)
			if _num(slot[i], "zonePull", 0.0) > 0.0:
				_zone_pull(i, delta)
			if _num(slot[i], "beatEvery", 0.0) > 0.0:
				width[i] -= delta
				if width[i] <= 0.0:
					width[i] = _num(slot[i], "beatEvery", 1.5)
					_zone_beat(i)
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] += ZONE_EVERY
				firing[i] += 1
				var sow := firing[i] % 2 == 1
				var cap := int(_num(slot[i], "holdConf", 4.0))
				var slow_ := minf(Balance.slow_hit_cap, _num(slot[i], "slow", 0.4))
				var n := Combat.each_in_circle(at[i], reach[i], _foes)
				for k in n:
					var ref := _foes[k]
					var rr := reach[i] + Combat.radius(ref)
					if at[i].distance_squared_to(Combat.pos(ref)) > rr * rr:
						continue
					Combat.hold_conf(ref, ZONE_HOLD)
					var p := _prof_one[slot[i]] if sow and Combat.conf_stacks(ref) < cap else _prof_alt[slot[i]]
					Combat.strike(ref, power[i], _names[slot[i]], p)
					if Combat.is_alive(ref):
						Combat.slow(ref, slow_, ZONE_SLOW_DUR)
			return age[i] >= life[i]
		VORTEX:
			if width[i] > 0.0:
				# Fenda Espacial: a fenda puxa para a linha, fere a cada tique e corta ao fechar.
				_rift_pull(i, delta)
				tick[i] -= delta
				if tick[i] <= 0.0:
					tick[i] = VORTEX_TICK
					_rift_hit(i)
				if age[i] >= life[i]:
					_rift_close(i)
				return age[i] >= life[i]
			if _num(slot[i], "drift", 0.0) > 0.0:
				_vortex_drift(i, delta)
			_vortex_pull(i, delta)
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] = VORTEX_TICK
				_vortex_hit(i)
			if _id(slot[i]) == "whirlpool":
				_whirl_fx(i, delta)
			if age[i] >= life[i] and _num(slot[i], "endBlast", 0.0) > 0.0:
				_vortex_end(i)
			if age[i] >= life[i] and _num(slot[i], "toss", 0.0) > 0.0:
				_vortex_toss(i)
			if age[i] >= life[i] and _num(slot[i], "collapse", 0.0) > 0.0:
				_sand_collapse(i)
			if age[i] >= life[i] and _id(slot[i]) == "whirlpool":
				# O redemoinho esvazia num esguicho e deixa o chão molhado.
				Fx.spawn(get_tree(), Fx.M_WET, at[i], Vector2(reach[i] * 2.0, reach[i] * 1.0), 3.5)
				Fx.spawn(get_tree(), Fx.W_RIPPLE, at[i], Vector2(reach[i] * 3.0, reach[i] * 1.8), 0.7)
				Parts.burst(get_tree(), Parts.DROP, at[i] - Vector2(0, 6), 18, 170.0, -PI * 0.5, 1.6, WATER, 3.0, 0.8, at[i].y + 6.0)
			return age[i] >= life[i]
	return true


## Tumba de Areia evoluída: o segundo poço abre um pouco ao lado do primeiro (combat-ground.js sandTomb2).
func _well_twin(s: int, spot: Vector2, dmg: float) -> void:
	var b: Dictionary = Balance.ground
	var jitter := Vector2(Rng.combat.randf_range(-float(b["tomb_jx"]), float(b["tomb_jx"])), Rng.combat.randf_range(-float(b["tomb_jy"]), float(b["tomb_jy"])))
	_open_vortex(s, spot + jitter, dmg, _tints[s], _upgrade("vortex_add"), false)


## Tumba de Areia (combat-ground.js sandCollapse): ao se fechar, o poço desaba com ×collapse do dano; evoluída, deixa
## terreno.
func _sand_collapse(i: int) -> void:
	var s := slot[i]
	var b: Dictionary = Balance.ground
	_blast(at[i], reach[i], power[i] * _num(s, "collapse", 2.5), s)
	_tomb_collapse_fx(i)
	var secs := _num(s, "collapseTerrain", 0.0)
	if secs > 0.0:
		Combat.terrain.add(at[i], reach[i] * float(b["tomb_terrain_r"]), secs, 1, 0.0, power[i] * float(b["tomb_terrain_dmg"]), _prof[s], _names[s], Combat.GroundTerrain.SAND)


## Campo de Areia (combat-ground.js sandField): zona de terreno no grupo mais denso; evoluída, uma segunda que segue o
## jogador e, nas duas, o desabamento final.
func _sand_field(s: int, dmg: float, _col: Color) -> void:
	var b: Dictionary = Balance.ground
	var origin := _player.global_position
	var aim := float(_player.get("aim"))
	var spot := _dense_spot(origin, float(b["field_range"]), float(b["field_cr"]))
	if spot == Vector2.INF:
		spot = origin + Vector2(cos(aim) * float(b["field_ahead_x"]), sin(aim) * float(b["field_ahead_y"]))
	var r := _rad(s, 96.0)
	var secs := _num(s, "dur", 5.0)
	var gap := _num(s, "every", 0.4)
	var collapse_ := _num(s, "collapse", 0.0)
	var slow_ := float(b["field_slow"])
	Combat.terrain.add(spot, r, secs, 1, slow_, dmg, _prof[s], _names[s], Combat.GroundTerrain.SAND, -1.0, Combat.GroundTerrain.MAIN, gap, collapse_)
	_field_fx(spot, r)
	if _num(s, "twin", 0.0) > 0.0:
		_field_fx(origin, r * float(b["field_twin_r"]))
		Combat.terrain.add(origin, r * float(b["field_twin_r"]), secs, 1, slow_, dmg, _prof[s], _names[s], Combat.GroundTerrain.SAND, -1.0,
			Combat.GroundTerrain.MAIN, gap, collapse_, _player)


## Cavar (combat-ground.js dig): mergulha, invulnerável, e sai 0,3 s depois no centro do grupo mais denso (ou à frente);
## evoluído, estoura também na entrada e solta rochas ao sair.
func _dig(s: int, aim: float, dmg: float, _col: Color) -> void:
	var b: Dictionary = Balance.ground
	var origin := _player.global_position
	var max_d := _num(s, "radius", 200.0) + float(b["dig_pad"])
	if _player.get("_hurt_cd") != null:
		_player.set("_hurt_cd", maxf(float(_player.get("_hurt_cd")), float(b["dig_invuln"])))
	if _player.get("hide_t") != null:
		_player.set("hide_t", float(b["dig_hide"]))
	var map := _get_map()
	var dest := Vector2.INF
	var spot := _dense_spot(origin, max_d, float(b["dig_cr"]))
	if spot != Vector2.INF:
		for c: Vector2 in [spot, _dense_foe]:
			if map == null or not bool(map.call("solid", c)):
				dest = c
				break
	if dest == Vector2.INF:
		var dir := Vector2.from_angle(aim)
		var d := 0.0
		var k := float(b["dig_step"])
		while k <= minf(max_d, float(b["dig_forward"])):
			if map and bool(map.call("solid", origin + dir * k)):
				break
			d = k
			k += float(b["dig_step"])
		dest = origin + dir * d
	if _num(s, "entry", 0.0) > 0.0:
		_dig_blast(s, origin, dmg * float(b["dig_entry"]), false)
	_dig_in_fx(origin, dest, float(b["dig_delay"]))
	_queue(PEND_DIG, dest, dmg, float(b["dig_delay"]), float(s))


## `emerge` só escolhe o desenho (saída ou entrada).
func _dig_blast(s: int, center: Vector2, dmg: float, emerge := true) -> void:
	var r := _num(s, "hitR", 60.0) * Combat.area_mul(_player)
	_blast(center, r, dmg, s)
	_dig_blast_fx(s, center, r, emerge)


func _dig_emerge(s: int, dest: Vector2, dmg: float) -> void:
	var b: Dictionary = Balance.ground
	_move_player(dest)
	if _player.get("hide_t") != null:
		_player.set("hide_t", 0.0)
	var spot := _player.global_position
	_dig_blast(s, spot, dmg)
	Cam.kick_in(get_tree(), 3.0)
	var rocks := int(_num(s, "rocks", 0.0))
	if rocks <= 0:
		return
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var rock := _piece(s, "rock")
	var jitter := float(b["rock_jitter"])
	for k in rocks:
		shots.dart(rock, spot, float(k) / float(rocks) * TAU + Rng.combat.randf_range(-jitter, jitter), dmg * float(b["rock_dmg"]), float(b["rock_r"]), _tints[s])


## Mil Flechas (combat-ground.js arrowRain): estacas em fila à frente, uma a cada 0,07 s; evoluída, duas filas.
func _arrows(s: int, aim: float, dmg: float) -> void:
	var b: Dictionary = Balance.ground
	var rain := _upgrade("meteor_add")
	var n := maxi(1, int(_num(s, "count", 1.0)) + rain)
	var rows := maxi(1, int(_num(s, "rows", 1.0)))
	var fall := _num(s, "fall", 0.6) * (float(Balance.syn["meteor_fall"]) if rain > 0 else 1.0)
	var dir := Vector2.from_angle(aim)
	var side := Vector2(-dir.y, dir.x)
	var origin := _player.global_position
	var map := _get_map()
	for row in rows:
		var off := 0.0 if rows == 1 else (1.0 if row > 0 else -1.0) * float(b["arrow_off"])
		for k in n:
			var d := float(b["arrow_one"]) if n == 1 else float(b["arrow_near"]) + float(b["arrow_span"]) * float(k) / float(n - 1)
			var spot := origin + dir * d + side * off
			if map and bool(map.call("solid", spot)):
				continue
			var i := _add(METEOR, s)
			if i < 0:
				return
			at[i] = spot
			age[i] = -(float(k) * float(b["arrow_gap"]) + float(row) * float(b["arrow_row"]))
			life[i] = fall
			reach[i] = _rad(s, 26.0)
			power[i] = dmg
			tint[i] = _tints[s]
			_vis[i] = 1.0 if _num(s, "linger", 0.0) > 0.0 else 0.0 ## só o desenho: estaca evoluída


## Uma estaca cai: aturde quem está no raio (chefe menos) e, evoluída, fica cravada prendendo.
func _arrow_land(i: int) -> void:
	var s := slot[i]
	var b: Dictionary = Balance.ground
	var secs := _num(s, "stun", 0.4)
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var rr := reach[i] + Combat.radius(ref)
		if at[i].distance_squared_to(Combat.pos(ref)) <= rr * rr and Combat.is_alive(ref):
			Combat.stun(ref, secs * (float(Balance.shapes["stun_boss"]) if Combat.is_heavy(ref) else 1.0))
	var linger := _num(s, "linger", 0.0)
	_arrow_land_fx(i, linger > 0.0)
	if linger > 0.0:
		Combat.terrain.add(at[i], reach[i] * float(b["arrow_linger_r"]), linger, 1, 0.0, 0.0, _prof[s], _names[s], Combat.GroundTerrain.ROCK, -1.0, Combat.GroundTerrain.STAKE)


## jetStrike: faixa a partir da boca (r + 14 px), cortada na parede.
func _jet_strike(i: int) -> void:
	if _type(slot[i]) == "fire":
		_fire_jet_strike(i)
		return
	var aim := float(_player.get("aim"))
	var dir := Vector2.from_angle(aim)
	var mouth := _mouth(dir, JET_LEAD)
	var length := _clear_len(mouth, dir, reach[i])
	var w := width[i]
	var mid := mouth + dir * length * 0.5
	var n := Combat.each_in_circle(mid, length * 0.5 + w, _foes)
	var drill := _num(slot[i], "ramp", 0.0) > 0.0
	var keep := mini(DRILL_MEM, 1 + int(_num(slot[i], "pierce", 0.0)))
	var got := 0
	for k in n:
		var ref := _foes[k]
		var p := Combat.pos(ref) - mouth
		var rr := Combat.radius(ref)
		var along := p.dot(dir)
		if along < -2.0 or along > length + rr:
			continue
		if absf(p.dot(Vector2(-dir.y, dir.x))) > w * 0.5 + rr:
			continue
		if not drill:
			Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
			continue
		# Broca: guarda só os `keep` mais perto da boca, em ordem.
		var q := got
		while q > 0 and _drill_along[q - 1] > along:
			q -= 1
		if q >= keep:
			continue
		for m in range(mini(got, keep - 1), q, -1):
			_drill_along[m] = _drill_along[m - 1]
			_drill_best[m] = _drill_best[m - 1]
		_drill_along[q] = along
		_drill_best[q] = ref
		got = mini(keep, got + 1)
	for q in got:
		_drill_hit(i, _drill_best[q])
	if drill:
		_drill_fx(i, mouth, dir, length, got)
		return
	if _id(slot[i]) == "bubble-beam":
		Fx.spawn(get_tree(), Fx.W_JET, mouth + dir * length * 0.5 - Vector2(0, LIFT), Vector2(length, w * 1.8), every[i] * 1.8, 0.0, aim)
	elif _id(slot[i]) == "close-combat":
		FightFx.barrage(get_tree(), mouth, aim, length, w, every[i] * 1.7)
	else:
		_mark(M_LINE, mouth, mouth + dir * length, w, 0.0, 0.0, 0.1, tint[i])


## Corrida Perfurante (combat-ground.js drillStrike): o dano no mesmo alvo sobe 12% por tique, até ×2,2.
func _drill_hit(i: int, ref: int) -> void:
	var b: Dictionary = Balance.ground
	var m := -1
	var free := -1
	var weakest := 0
	for q in DRILL_MEM:
		if _drill_ref[q] == ref:
			m = q
			break
		if free < 0 and (_drill_ref[q] == Combat.NONE or not Combat.is_alive(_drill_ref[q])):
			free = q
		if _drill_n[q] < _drill_n[weakest]:
			weakest = q
	if m < 0:
		m = free if free >= 0 else weakest
		_drill_ref[m] = ref
		_drill_n[m] = 0
	var mul := minf(float(b["drill_max"]), 1.0 + float(b["drill_per"]) * float(_drill_n[m]))
	_drill_n[m] += 1
	Combat.strike(ref, power[i] * mul, _names[slot[i]], _prof[slot[i]])
	if not Combat.is_alive(ref):
		_drill_ref[m] = Combat.NONE


## Broca evoluída (drillEnd): ao acabar, estoura em cada alvo que ainda vive e o ancora de vez.
func _drill_end(i: int) -> void:
	var b: Dictionary = Balance.ground
	var s := slot[i]
	var r := float(b["finale_r"])
	var anchor_ := int(_num(s, "finale", 3.0))
	for q in DRILL_MEM:
		var target := _drill_ref[q]
		_drill_ref[q] = Combat.NONE
		if target == Combat.NONE or not Combat.is_alive(target):
			continue
		var center := Combat.pos(target)
		var n := Combat.each_in_circle(center, r, _foes)
		for k in n:
			var rr := r + Combat.radius(_foes[k])
			if center.distance_squared_to(Combat.pos(_foes[k])) <= rr * rr:
				Combat.strike(_foes[k], power[i] * float(b["finale_dmg"]), _names[s], _prof[s], false, anchor_)
		_drill_end_fx(center, r)


## Um giro: fere todos a até `radius` (× área) em volta do jogador, onde ele estiver agora.
## Fim da fúria do Enfado: `tire` s de cansaço (−15% de velocidade); o evoluído (tire 0) não cansa (combat-dragon.js outrageEnd).
func _spin_end(i: int) -> void:
	var tire := _num(slot[i], "tire", 0.0)
	if tire > 0.0:
		# Par Alma Estrondosa + Enfado: cada acúmulo da alma encurta o cansaço.
		tire = maxf(0.0, tire - float(Balance.dragon["pair_tire_cut"]) * float(_stacks(&"clangorous-soul")))
		if _stacks(&"clangorous-soul") > 0:
			DragonFx.soul(get_tree(), _player.global_position)
	if tire > 0.0 and _player.has_method("tire"):
		_player.call("tire", tire)
	var roar := _num(slot[i], "roar", 0.0)
	if roar > 0.0:
		_roar(i, roar)


func _spin_hit(i: int) -> void:
	var s := slot[i]
	var r := _rad(s, 62.0)
	var heavy_turn := _num(s, "slam", 0.0) > 0.0 and firing[i] <= 1 ## Girobola evoluída: a última volta é um corpo pesado
	if heavy_turn:
		r *= SLAM_R
	var origin := _player.global_position
	var cut_fx := pull[i] ## Enfado (golpes-dragao, T6): o desenho sai depois do acerto, com o crescendo e o par Cauda
	var cresc_fx := fix_aim[i]
	if _id(s) == "rolling-kick":
		FightFx.spin_kick(get_tree(), origin, r, pull[i], every[i])
	elif _id(s) == "outrage":
		pass
	elif _id(s) == "gyro-ball":
		# Girobola (golpes-aco, T6): anel de engrenagem girando; a volta pesada da evoluída é maior e solta faíscas.
		SteelFx.gyro(get_tree(), origin, r, heavy_turn, every[i] + 0.12)
	elif _id(s) == "night-slash":
		# Talho Noturno (golpes-sombrio, T6): a lâmina de sombra gira na cintura a partir do ângulo desta volta.
		DarkFx.slash(get_tree(), origin, r, pull[i], every[i] + 0.12)
	elif _id(s) != "rapid-spin":
		_mark(M_ARC, origin - Vector2(0, LIFT * 0.5), origin, r, pull[i], SPIN_ARC, 0.2, tint[i])
	else:
		# Giro Rápido (T3b): poeira levantada em espiral em volta dos pés.
		for k in 4:
			var a := pull[i] + float(k) * TAU / 4.0
			Parts.burst(get_tree(), Parts.DUST, origin + Vector2(cos(a), sin(a) * 0.45) * r * 0.5, 1, 110.0, a + PI * 0.5, 0.3, DUST, 9.0, 0.45)
	pull[i] += SPIN_TURN
	# Enfado (`crescendo`): cada golpe bate +k mais forte que o anterior (o 8º faz ×1,56 com k 0,08).
	var hit_dmg := power[i] * (SLAM_MUL if heavy_turn else 1.0)
	var cresc := _num(s, "crescendo", 0.0)
	if cresc > 0.0 and _id(s) != "rapid-spin":
		hit_dmg *= 1.0 + cresc * fix_aim[i]
		fix_aim[i] += 1.0
	# Par Talho Noturno + Trama Maldosa: cada volta soma 1 de Anticura por acúmulo da Trama (até 3) em quem acerta.
	var plot := mini(int(Balance.dark["pair_slash_plot_max"]), _stacks(&"nasty-plot")) if _id(s) == "night-slash" else 0
	var n := Combat.each_in_circle(origin, r, _foes)
	var wounded := 0
	var tail := cresc > 0.0 and has_move("dragon-tail")
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if origin.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			if tail and Combat.is_wounded(ref):
				wounded += 1
			Combat.strike(ref, hit_dmg, _names[s], _prof[s])
			if plot > 0 and Combat.is_alive(ref):
				Combat.curse_apply(ref, plot)
			if _num(s, "inertia", 0.0) > 0.0 and not Combat.is_heavy(ref) and Combat.is_alive(ref):
				var away := Combat.pos(ref) - origin
				if away.length_squared() > 1.0:
					Combat.displace(ref, away.normalized() * ((SLAM_KNOCK if heavy_turn else GYRO_KNOCK) / KNOCK_DECAY))
	if _num(s, "xslash", 0.0) > 0.0 and firing[i] <= 1:
		# Talho Noturno evoluído: a última volta é um talho em cruz, um segundo corte (50%) com raio ×1,25.
		var xr := r * XSLASH_R
		var xn := Combat.each_in_circle(origin, xr, _foes)
		for k in xn:
			var xref := _foes[k]
			var xrr := xr + Combat.radius(xref)
			if origin.distance_squared_to(Combat.pos(xref)) <= xrr * xrr:
				Combat.strike(xref, hit_dmg * XSLASH_MUL, _names[s], _prof[s])
		DarkFx.xslash(get_tree(), origin, xr) # só o desenho (golpes-sombrio, T6): o corte em cruz
	if wounded > 0:
		# Par Cauda + Enfado: cada Ferido dentro da fúria soma ao crescendo (até `pair_cresc_max`).
		fix_aim[i] += float(mini(wounded, int(Balance.dragon["pair_cresc_max"])))
		DragonFx.cresc(get_tree(), origin, mini(wounded, int(Balance.dragon["pair_cresc_max"])))
	if _id(s) == "outrage":
		var total := maxf(1.0, _num(s, "count", 8.0) - 1.0)
		DragonFx.outrage_hit(get_tree(), origin, r, cut_fx, cresc_fx / total, wounded > 0)
	if _num(s, "ring", 0.0) > 0.0:
		_spin_ring(i, s, r, origin)
	if _num(s, "kick", 0.0) > 0.0 and firing[i] <= 1:
		_spin_kick(i, s, r, origin)


## Chute Giratório evoluído (Patada Salto Alta): cada volta solta um anel de choque além do raio do giro, que fere e empurra
## quem está fora dele.
func _spin_ring(i: int, s: int, r: float, origin: Vector2) -> void:
	var f: Dictionary = Balance.fight
	var big := r * float(f["ring_r"])
	var push := float(f["ring_push"])
	var n := Combat.each_in_circle(origin, big, _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		var rr := r + Combat.radius(ref)
		if to.length_squared() <= rr * rr:
			continue
		var reach_ := big + Combat.radius(ref)
		if to.length_squared() > reach_ * reach_:
			continue
		Combat.strike(ref, power[i] * _num(s, "ring", 0.0), _names[s], _prof[s])
		if Combat.is_alive(ref) and not Combat.is_heavy(ref) and to.length_squared() > 0.01:
			Combat.displace(ref, to.normalized() * push * Combat.knock_mul(ref))
	FightFx.spin_ring(get_tree(), origin, big)


## ...e a última volta fecha com um chute descendente no centro, mais forte, que atordoa.
func _spin_kick(i: int, s: int, r: float, origin: Vector2) -> void:
	var f: Dictionary = Balance.fight
	var rad := r * float(f["kick_r"])
	var n := Combat.each_in_circle(origin, rad, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := rad + Combat.radius(ref)
		if origin.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, power[i] * _num(s, "kick", 1.0), _names[s], _prof[s])
		if Combat.is_alive(ref) and not Combat.is_heavy(ref):
			Combat.stun(ref, float(f["kick_stun"]))
	FightFx.axe_kick(get_tree(), origin, rad)


## Par Deslize de Pedras + Pedras Furtivas: um meteoro que cai em cima das pedras furtivas as faz estourar (como se tivessem
## acabado: 50% do dano delas, com as Astilhas).
func _pop_stones(spot: Vector2, r: float) -> void:
	for j in count:
		if kind[j] == MINE and _id(slot[j]) == "stealth-rock" and age[j] < life[j]:
			var rr := r + reach[j]
			if spot.distance_squared_to(at[j]) <= rr * rr:
				age[j] = life[j]
				RockFx.detonate(get_tree(), at[j])


## Par Rolamento + Pedras Furtivas: o matacão engole as pedras furtivas que atravessa. Devolve quantas.
func eat_stones(spot: Vector2, r: float) -> int:
	var n := 0
	for j in range(count - 1, -1, -1):
		if kind[j] == MINE and _id(slot[j]) == "stealth-rock":
			var rr := r + 10.0
			if spot.distance_squared_to(at[j]) <= rr * rr:
				RockFx.eat(get_tree(), at[j], spot)
				_remove(j)
				n += 1
	return n


## Par Poder Ancestral + Gema do Poder: devolve o número do orbe das rochas orbitais que está tocando `spot` (raio `r`), ou -1.
func orbit_touch(spot: Vector2, r: float) -> int:
	if _player == null:
		return -1
	var origin := _player.global_position
	for i in count:
		if kind[i] != ORBIT or _id(slot[i]) != "ancient-power":
			continue
		var n := firing[i]
		var base := age[i] * pull[i]
		var rad := orbit_radius(i)
		var hit := width[i] + r
		for o in n:
			if orb_gone(slot[i], o):
				continue
			var a := base + float(o) / float(n) * TAU
			if spot.distance_squared_to(origin + Vector2(cos(a), sin(a)) * rad) <= hit * hit:
				return o
	return -1


## Pedras Furtivas evoluídas (Campo Rochoso): a pedra pisada se parte em `fieldSplit` menores, que ficam no chão e não se partem de novo.
func _field_split(i: int) -> void:
	var s := slot[i]
	var b: Dictionary = Balance.rock
	var n := int(_num(s, "fieldSplit", 2.0))
	RockFx.field_split(get_tree(), at[i])
	for k in n:
		var j := _add(MINE, s)
		if j < 0:
			return
		var a := 0.6 + float(k) * TAU / float(n)
		at[j] = at[i] + Vector2(cos(a), sin(a) * 0.8) * reach[i] * 0.5
		age[j] = 0.0
		life[j] = float(b["field_child_life"])
		reach[j] = reach[i] * float(b["field_child_r"])
		power[j] = power[i] * float(b["field_child_dmg"])
		tint[j] = tint[i]
		_vis[j] = 0.0
		tick[j] = -1.0
		firing[j] = -9 ## filha: não se parte


## Detonação Rochosa: estouro em área à frente que detona o poço e as Astilhas de todos e bate mais forte por Astilha gasta.
func _wreck(s: int, aim: float, dmg: float, col: Color) -> void:
	var spot := _player.global_position + Vector2.from_angle(aim) * float(Balance.rock["wreck_dist"])
	_wreck_blast(s, spot, dmg, _rad(s, 90.0), false)
	if _num(s, "redo", 0.0) > 0.0:
		_queue(PEND_WRECK, spot, dmg * _num(s, "redo", 0.6), float(Balance.rock["wreck_redo_gap"]), float(s))


func _wreck_blast(s: int, spot: Vector2, dmg: float, r: float, only_shattered: bool) -> void:
	var per := float(Balance.rock["wreck_stack_mul"])
	var n := Combat.each_in_circle(spot, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if spot.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		if only_shattered and Combat.shatter_stacks(ref) <= 0:
			continue
		var spent := Combat.shatter_detonate(ref)
		# Par Rajada de Pedras: cada pedrinha cravada estoura junto (+25% por pedra).
		var stones := Combat.stick_take(ref)
		if stones > 0:
			RockFx.rip(get_tree(), Combat.pos(ref), stones)
		Combat.strike(ref, dmg * (1.0 + per * float(spent)) * (1.0 + float(Balance.rock["wreck_stick"]) * float(stones)), _names[s], _prof[s])
	RockFx.wreck_boom(get_tree(), spot, r, only_shattered)


## Deslize de Pedras evoluído (Armadilha de Pedras): a rocha fica onde caiu, atrasando quem passa, e no fim racha em área.
func _rubble(i: int) -> void:
	var s := slot[i]
	var secs := _num(s, "rubbleSecs", 3.0)
	Combat.terrain.add(at[i], reach[i] * float(Balance.rock["rubble_r"]), secs, 0, _num(s, "rubbleSlow", 0.4), 0.0, _prof[s], _names[s],
		Combat.GroundTerrain.ROCK)
	_queue(PEND_CRACK, at[i], power[i] * _num(s, "rubbleDmg", 0.5), secs, float(s))
	RockFx.rubble(get_tree(), at[i], reach[i] * float(Balance.rock["rubble_r"]), secs)


## ...e a rachadura: dano em área e mais 1 Astilha além da do acerto comum (2 no total).
func _crack(s: int, spot: Vector2, dmg: float) -> void:
	var crack: Dictionary = _moves[s].duplicate()
	crack["id"] = _id(s) + "#crack"
	crack["shard"] = 2
	crack["rubble"] = 0
	var prof := Combat.profile(crack)
	_blast(spot, _rad(s, 46.0), dmg, s, prof)
	RockFx.crack(get_tree(), spot, _rad(s, 46.0))


## Tumba de Rochas evoluída (Cabeçada): `cage` pilares em volta do alvo; `cageSecs` depois estouram para fora.
func _cage(i: int) -> void:
	var s := slot[i]
	var ring := reach[i]
	_queue(PEND_CAGE, at[i], power[i] * _num(s, "cageDmg", 0.6), _num(s, "cageSecs", 1.2), float(s))
	for k in int(_num(s, "cage", 3.0)):
		var a := float(Balance.rock["cage_base"]) + float(k) * TAU / _num(s, "cage", 3.0)
		var p := at[i] + Vector2(cos(a), sin(a)) * ring
		RockFx.cage_pillar(get_tree(), p, _num(s, "cageSecs", 1.2))


func _cage_burst(s: int, center: Vector2, dmg: float) -> void:
	var b: Dictionary = Balance.rock
	var ring := _rad(s, 54.0)
	var n_p := int(_num(s, "cage", 3.0))
	var blast := float(b["cage_blast"])
	for k in n_p:
		var a := float(b["cage_base"]) + float(k) * TAU / float(n_p)
		var p := center + Vector2(cos(a), sin(a)) * ring
		var m := Combat.each_in_circle(p, blast, _foes)
		for q in m:
			var ref := _foes[q]
			var rr := blast + Combat.radius(ref)
			if p.distance_squared_to(Combat.pos(ref)) > rr * rr:
				continue
			Combat.strike(ref, dmg, _names[s], _prof[s])
			var out := Combat.pos(ref) - center
			if Combat.is_alive(ref) and not Combat.is_heavy(ref) and out.length_squared() > 0.01:
				Combat.displace(ref, out.normalized() * float(b["cage_push"]) * Combat.knock_mul(ref))
		RockFx.cage_pop(get_tree(), p, center, blast)


## Soco Mach: arranque em linha que fere quem cruza, invulnerável no começo. Evoluído (`burst`), são vários socos seguidos,
## cada um andando uma parte do alcance; o último atordoa quem pegou.
func _mach(s: int, aim: float, dmg: float, col: Color) -> void:
	var legs := maxi(1, int(_num(s, "burst", 1.0)))
	var gap := _num(s, "burstGap", 0.1)
	_player.set("_hurt_cd", maxf(float(_player.get("_hurt_cd")), _num(s, "invuln", 0.25) + float(legs - 1) * gap))
	_mach_leg(s, aim, dmg, col, 0, legs)
	for k in range(1, legs):
		_queue(PEND_MACH, Vector2(aim, dmg), float(k), float(k) * gap, float(s))


func _mach_leg(s: int, aim: float, dmg: float, col: Color, k: int, legs: int) -> void:
	var dir := Vector2.from_angle(aim)
	var from := _player.global_position
	var length := _free_len(from, dir, _rad(s, 140.0) / float(legs))
	var to := from + dir * length
	_move_player(to)
	var w := _wid(s, DASH_WIDTH)
	if w <= 0.0:
		w = DASH_WIDTH
	var last := k >= legs - 1 and legs > 1
	var n := Combat.each_in_circle((from + to) * 0.5, length * 0.5 + w, _foes)
	for q in n:
		var ref := _foes[q]
		var reach_ := w * 0.5 + Combat.radius(ref)
		if ShotSystem._seg_dist2(from, to, Combat.pos(ref)) > reach_ * reach_:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		Combat.push_hit(ref, dir, _prof[s])
		if last and Combat.is_alive(ref) and not Combat.is_heavy(ref):
			Combat.stun(ref, _num(s, "burstStun", 0.5))
	FightFx.mach(get_tree(), from, to, w, last)


## Combate Corpo a Corpo evoluído: o Último Soco, na frente, consome o Vulnerável de todos e bate mais forte quanto mais havia.
func _last_punch(i: int) -> void:
	var s := slot[i]
	var aim := float(_player.get("aim"))
	var dir := Vector2.from_angle(aim)
	var mouth := _mouth(dir, JET_LEAD)
	var length := _clear_len(mouth, dir, reach[i])
	var w := width[i]
	var eat: Dictionary = _moves[s].duplicate()
	eat["id"] = _id(s) + "#last"
	eat["eat"] = _num(s, "lastEat", 0.15)
	eat["vuln"] = 0
	var prof := Combat.profile(eat)
	var n := Combat.each_in_circle(mouth + dir * length * 0.5, length * 0.5 + w, _foes)
	for k in n:
		var ref := _foes[k]
		var p := Combat.pos(ref) - mouth
		var rr := Combat.radius(ref)
		var along := p.dot(dir)
		if along < -2.0 or along > length + rr:
			continue
		if absf(p.dot(Vector2(-dir.y, dir.x))) > w * 0.5 + rr:
			continue
		Combat.strike(ref, power[i] * _num(s, "lastPunch", 3.0), _names[s], prof)
		Combat.push_hit(ref, dir, prof)
	FightFx.last_punch(get_tree(), mouth, aim, length, w)


## Explosão Focal: a bola lenta e grande que sai depois da carga e explode em área (o tiro tem `blast`).
func _focus_ball(s: int, aim: float, dmg: float, col: Color) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var ball: Dictionary = _moves[s].duplicate()
	ball["kind"] = "projectile"
	ball["speed"] = _num(s, "speed", 200.0) * _shot_speed_mul()
	ball["homing"] = 0.0
	ball["pierce"] = 0
	shots.dart(ball, _player.global_position, aim, dmg, _sz(s, 13.0), col)


## Quebra-Telha evoluído: a pancada parte o chão numa onda em linha que atravessa e também consome o Vulnerável.
func _brick_wave(s: int, aim: float, dmg: float, col: Color) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var f: Dictionary = Balance.fight
	var wave: Dictionary = _moves[s].duplicate()
	wave["id"] = _id(s) + "#wave"
	wave["kind"] = "projectile"
	wave["speed"] = float(f["wave_speed"]) * _shot_speed_mul()
	wave["life"] = float(f["wave_life"])
	wave["pierce"] = int(f["wave_pierce"])
	wave["homing"] = 0.0
	wave.erase("radius")
	shots.dart(wave, _player.global_position, aim, dmg * _num(s, "wave", 0.8), float(f["wave_size"]), col)
	var run := float(f["wave_life"])
	FightFx.rift(get_tree(), _player.global_position, aim, float(wave["speed"]) * run, run, run + 0.5)


## Soco Crescente + Fortalecer / Dança da Vitória (par P3): a cada `feed_every` socos que acertaram, o potenciador de Lutador
## equipado ganha acúmulo e tempo.
func _feed_buffs(s: int) -> void:
	if _melee_hits <= 0:
		return
	var f: Dictionary = Balance.fight
	_feed[s] += 1
	if _feed[s] < int(f["feed_every"]):
		return
	_feed[s] = 0
	var b: Variant = _player.get("buffs")
	if b != null and b.call("boost_type", &"fighting", int(f["feed_n"]), float(f["feed_secs"])):
		FightFx.feed(get_tree(), _player.global_position)


## Soco Crescente evoluído: a cada `surge` socos sai um Soco Poderoso, em cone amplo e com `surgeMul` do dano.
func _surge(s: int, aim: float, dmg: float, col: Color) -> void:
	var n := _combo[s] + 1
	if n >= int(_num(s, "surge", 5.0)):
		_combo[s] = 0
		_melee(s, aim, dmg * _num(s, "surgeMul", 3.0), col, float(Balance.fight["surge_arc"]), 0, float(Balance.fight["surge_r"]))
	else:
		_combo[s] = n
		_melee(s, aim, dmg, col)


## Golpe de Caratê evoluído: a cada `xchop` golpes sai um Corte Cruzado, duas ondas que partem dos lados e se cruzam à
## frente (um X) atravessando a horda; cada uma deixa `xchopVuln` de Vulnerável.
func _karate_cross(s: int, aim: float, dmg: float, col: Color) -> void:
	var n := _combo[s] + 1
	if n < int(_num(s, "xchop", 3.0)):
		_combo[s] = n
		return
	_combo[s] = 0
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var f: Dictionary = Balance.fight
	var wave: Dictionary = _moves[s].duplicate()
	wave["id"] = _id(s) + "#xchop"
	wave["kind"] = "projectile"
	wave["speed"] = float(f["x_speed"]) * _shot_speed_mul()
	wave["life"] = float(f["x_life"])
	wave["pierce"] = int(f["x_pierce"])
	wave["homing"] = 0.0
	wave["vuln"] = int(_num(s, "xchopVuln", 2.0))
	wave.erase("radius")
	var origin := _player.global_position
	var dir := Vector2.from_angle(aim)
	var side := Vector2(-dir.y, dir.x)
	for sign_ in [-1.0, 1.0]:
		shots.dart(wave, origin + side * float(sign_) * float(f["x_off"]), aim - float(sign_) * float(f["x_angle"]),
			dmg * _num(s, "xchopDmg", 0.6), float(f["x_size"]), col)
	FightFx.cross(get_tree(), origin, aim)


## Onda de Vácuo evoluída: puxa todos para o centro durante `vacuum` s e só então estoura.
func _vacuum(s: int, dmg: float, col: Color) -> void:
	var i := _add(VACUUM, s)
	if i < 0:
		return
	at[i] = _player.global_position
	age[i] = 0.0
	life[i] = _num(s, "vacuum", 0.35)
	power[i] = dmg * float(Balance.fight["vac_burst"])
	reach[i] = _rad(s, 90.0)
	tint[i] = col
	FightFx.vacuum_pull(get_tree(), at[i], reach[i] * float(Balance.fight["vac_catch"]), life[i])


func _vacuum_pull(i: int, delta: float) -> void:
	var f: Dictionary = Balance.fight
	var catch_ := reach[i] * float(f["vac_catch"])
	var step := float(f["vac_speed"]) * delta
	var hold := float(f["vac_hold"])
	var n := Combat.each_in_circle(at[i], catch_, _foes)
	for k in n:
		var ref := _foes[k]
		if Combat.is_heavy(ref):
			continue
		var to := at[i] - Combat.pos(ref)
		var d := to.length()
		if d > hold:
			Combat.displace(ref, to / d * minf(d - hold, step))
		Combat.group_mark(ref, float(f["grouped_secs"]))


func _vacuum_burst(i: int) -> void:
	var s := slot[i]
	var push := _num(s, "knock", 300.0) / KNOCK_DECAY
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - at[i]
		var rr := reach[i] + Combat.radius(ref)
		if to.length_squared() > rr * rr:
			continue
		Combat.strike(ref, power[i], _names[s], _prof[s])
		if Combat.is_alive(ref) and not Combat.is_heavy(ref) and to.length_squared() > 0.01:
			Combat.displace(ref, to.normalized() * push * Combat.knock_mul(ref))
	FightFx.vacuum_burst(get_tree(), at[i], reach[i])


## Soco Dinâmico evoluído (Megasoco): a cratera atinge de novo, maior e com parte do dano.
func _dynamic_twin(s: int, spot: Vector2, dmg: float) -> void:
	var i := _add(STUNZONE, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = float(Balance.fight["twin_warn"])
	power[i] = dmg
	reach[i] = _rad(s, 54.0) * float(Balance.fight["twin_r"])
	width[i] = 0.0
	firing[i] = 0
	tint[i] = _tints[s]
	_vis[i] = 1.0
	_stun_zone_fx(i)


## ...e solta estilhaços de chão em roda, cada um com parte do dano.
func _shards(s: int, center: Vector2, dmg: float, col: Color) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var f: Dictionary = Balance.fight
	var shard: Dictionary = _moves[s].duplicate()
	shard["id"] = _id(s) + "#shard"
	shard["kind"] = "projectile"
	shard["speed"] = float(f["shard_speed"]) * _shot_speed_mul()
	shard["life"] = float(f["shard_life"])
	shard["pierce"] = 0
	shard["homing"] = 0.0
	shard.erase("radius")
	var n := int(_num(s, "shards", 6.0))
	var turn := Rng.combat.randf() * TAU
	for k in n:
		shots.dart(shard, center, turn + float(k) * TAU / float(n), dmg * _num(s, "shardDmg", 0.3), float(f["shard_size"]), col)


## Muro de vento (Remoinho evoluído; combat-flying.js tickWindWall): um por quem lança, segue o dono, desfaz os tiros
## comuns que o cruzam e afasta quem o toca.
func _wind_wall(s: int, r: float, col: Color) -> void:
	for k in range(count - 1, -1, -1):
		if kind[k] == WIND:
			_remove(k)
	var i := _add(WIND, s)
	if i < 0:
		return
	var e: Dictionary = Balance.evo
	at[i] = _player.global_position
	age[i] = 0.0
	life[i] = _num(s, "windWall", 2.5)
	reach[i] = maxf(float(e["wall_r_min"]), r * float(e["wall_r_k"]))
	width[i] = float(e["wall_band"])
	tint[i] = col


func _wind_step(i: int, delta: float) -> void:
	var center := _player.global_position
	at[i] = center
	var edge := reach[i] + width[i]
	Combat.clear_shots(center, edge)
	_cleared_fx(WALL_PUFFS)
	var e: Dictionary = Balance.evo
	var push := float(e["wall_push"]) * delta
	var heavy := float(e["wall_heavy"])
	var n := Combat.each_in_circle(center, edge + WIND_LOOK, _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - center
		var d := maxf(to.length(), 0.01)
		var want := edge + Combat.radius(ref)
		if d < want:
			Combat.displace(ref, to / d * minf(want - d, push * (heavy if Combat.is_heavy(ref) else 1.0)))


## Furacão evoluído (vortexDrift): o olho vai atrás do inimigo mais próximo, sem entrar em parede.
func _vortex_drift(i: int, delta: float) -> void:
	var e: Dictionary = Balance.evo
	var tgt := Combat.nearest_ref(at[i], float(e["drift_reach"]))
	if tgt == Combat.NONE:
		return
	var to := Combat.pos(tgt) - at[i]
	var d := to.length()
	if d < float(e["drift_stop"]):
		return
	var next := at[i] + to / d * minf(d, _num(slot[i], "drift", 0.0) * delta)
	var map := _get_map()
	if map == null or not bool(map.call("solid", next)):
		at[i] = next


## Furacão (combat-flying.js vortexToss): ao acabar, atira para o alto quem está no olho (atordoa `toss` s; chefe não).
func _vortex_toss(i: int) -> void:
	var s := slot[i]
	var center := at[i]
	var r := reach[i]
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if not Combat.is_heavy(ref) and center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.stun(ref, _num(s, "toss", 0.0))
			_toss_add(ref, _num(s, "toss", 0.0))
	_toss_fx(center, r)


## Fenda Espacial (combat-dragon.js spaceRift): o vórtice vira uma fenda de `rift` px, perpendicular à direção do jogador ao
## alvo, que puxa para a LINHA. `fix_aim` = ângulo da fenda e `width` = meio comprimento (0 = vórtice comum). Evoluída
## (`cross`), uma segunda fenda cruza a primeira (±0,7 rad).
func _open_rift(i: int, s: int, spot: Vector2, dmg: float, col: Color, extra: int, cross: bool) -> void:
	var base := 70.0
	var len_ := _num(s, "rift", 150.0) * reach[i] / base
	var a0 := (spot - _player.global_position).angle() + PI * 0.5
	fix_aim[i] = a0 + (0.7 if cross else 0.0)
	width[i] = len_ * 0.5
	DragonFx.rift_open(get_tree(), spot, fix_aim[i], len_)
	if cross:
		DragonFx.rift_open(get_tree(), spot, a0 - 0.7, len_)
	if cross:
		var j := _add(VORTEX, s)
		if j < 0:
			return
		at[j] = spot
		age[j] = 0.0
		life[j] = life[i]
		tick[j] = 0.0
		power[j] = dmg
		reach[j] = reach[i]
		pull[j] = pull[i]
		tint[j] = col
		_vis[j] = _vis[i]
		fix_aim[j] = a0 - 0.7
		width[j] = width[i]


static func _seg_near(a: Vector2, b: Vector2, p: Vector2) -> Vector2:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return a
	return a + ab * clampf((p - a).dot(ab) / len2, 0.0, 1.0)


## Puxa para a linha quem está a até `reach` dela (chefe 4× mais devagar), como o tique do web.
func _rift_pull(i: int, delta: float) -> void:
	var d := Vector2.from_angle(fix_aim[i]) * width[i]
	var a := at[i] - d
	var b := at[i] + d
	var n := Combat.each_in_circle(at[i], width[i] + reach[i] * VORTEX_GRAB, _foes)
	for k in n:
		var ref := _foes[k]
		var to := _seg_near(a, b, Combat.pos(ref)) - Combat.pos(ref)
		var dist := to.length()
		if dist > reach[i] or dist < 3.0:
			continue
		var step_ := minf(dist, pull[i] * delta * (HEAVY_PULL if Combat.is_heavy(ref) else 1.0))
		Combat.displace(ref, to / dist * step_)


## Tique da fenda: fere quem está a até 0,7 × o raio da linha.
func _rift_hit(i: int) -> void:
	var d := Vector2.from_angle(fix_aim[i]) * width[i]
	var a := at[i] - d
	var b := at[i] + d
	var r := reach[i] * 0.7
	var n := Combat.each_in_circle(at[i], width[i] + r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if _seg_near(a, b, Combat.pos(ref)).distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])


## Ao fechar, o corte fere tudo sobre a linha com `closeDmg` vezes o dano do tique (padrão 4).
func _rift_close(i: int) -> void:
	var d := Vector2.from_angle(fix_aim[i]) * width[i]
	var a := at[i] - d
	var b := at[i] + d
	var n := Combat.each_in_circle(at[i], width[i] + 40.0, _foes)
	var cut := power[i] * _num(slot[i], "closeDmg", 4.0)
	DragonFx.rift_close(get_tree(), at[i], fix_aim[i], width[i] * 2.0)
	for k in n:
		var ref := _foes[k]
		var rr := 30.0 + Combat.radius(ref)
		if _seg_near(a, b, Combat.pos(ref)).distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, cut, _names[slot[i]], _prof[slot[i]])


func _vortex_pull(i: int, delta: float) -> void:
	var center := at[i]
	var n := Combat.each_in_circle(center, reach[i] * VORTEX_GRAB, _foes)
	for k in n:
		var ref := _foes[k]
		var to := center - Combat.pos(ref)
		var d := to.length()
		if d < 4.0:
			continue
		var step_ := minf(d, pull[i] * delta * (HEAVY_PULL if Combat.is_heavy(ref) else 1.0))
		Combat.displace(ref, to / d * step_)


func _vortex_hit(i: int) -> void:
	var center := at[i]
	var r := reach[i]
	var n := Combat.each_in_circle(center, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
	if _id(slot[i]) != "whirlpool" and _type(slot[i]) != "flying":
		_mark(M_RING, center, center, r, 0.0, 0.0, 0.3, tint[i])


## Partículas do redemoinho, em cadência fixa pela idade (sem estado por golpe): gotas que saem da borda na
## direção do giro e sobem e bolhas que nascem dentro e sobem balançando. Tudo no FxParticles
## (lote, capacidade fixa); no máximo 2 redemoinhos vivos, cerca de 40 partículas por segundo cada.
func _whirl_fx(i: int, delta: float) -> void:
	var t := age[i]
	var rx := reach[i] * WHIRL_RIM
	var ry := rx * WHIRL_FLAT
	var c := at[i]
	if floorf(t / 0.04) != floorf((t - delta) / 0.04):
		var th := t * 6.0
		var rim := c + Vector2(cos(th) * rx, sin(th) * ry)
		var v := Vector2(-sin(th) * rx, cos(th) * ry).normalized() * 80.0 + Vector2(0, -120.0)
		Parts.burst(get_tree(), Parts.DROP, rim - Vector2(0, 3), 1, v.length(), v.angle(), 0.5, WATER, 3.0, 0.8, rim.y + 5.0)
	if floorf(t / 0.07) != floorf((t - delta) / 0.07):
		var h1 := fposmod(sin(t * 91.7) * 437.1, 1.0)
		var h2 := fposmod(sin(t * 53.3 + 1.7) * 291.3, 1.0)
		var th2 := h1 * TAU
		var rad := sqrt(h2) * 0.85
		var pos := c + Vector2(cos(th2) * rx * rad, sin(th2) * ry * rad)
		Parts.burst(get_tree(), Parts.BUBBLE, pos, 1, 8.0, -PI * 0.5, 0.6, WHIRL_BUBBLE, 4.0 + float(int(h2 * 3.0)) * 2.0, 1.1)


# ---------------------------------------------------------------- apoio

## Comprimento livre na direção, testando a cada 8 px (beam/jetStrike: World.isWall). Usa a grade de
## tiro do mapa: para no muro e também no tronco (o web só para no muro; o port já parava na árvore,
## e um raio atravessando um tronco parece errado), e passa sobre líquido, como no web.
func _clear_len(from: Vector2, dir: Vector2, max_len: float) -> float:
	var map := _get_map()
	if map == null:
		return max_len
	var d := WALL_STEP
	while d < max_len:
		if int(map.call("shot_block", from + dir * d)) != 0:
			return d
		d += WALL_STEP
	return max_len


## Avanço do dash: o último passo livre antes da parede (World.isFree).
func _free_len(from: Vector2, dir: Vector2, max_len: float) -> float:
	var map := _get_map()
	if map == null:
		return max_len
	var length := 0.0
	var d := WALL_STEP
	while d <= max_len:
		if bool(map.call("solid", from + dir * d)):
			break
		length = d
		d += WALL_STEP
	return length


func _move_player(to: Vector2) -> void:
	var map := _get_map()
	_player.global_position = map.call("push_out", to, BODY_R) if map else to
	# invuln 0,3 s do web: o jogador do port usa _hurt_cd como janela sem dano.
	if _player.get("_hurt_cd") != null:
		_player.set("_hurt_cd", maxf(float(_player.get("_hurt_cd")), DASH_INVULN))


func _get_map() -> Node:
	if _map == null or not is_instance_valid(_map):
		_map = get_tree().get_first_node_in_group("clearing_map")
	return _map


func _find(k: int, s: int) -> int:
	for i in count:
		if kind[i] == k and slot[i] == s:
			return i
	return -1


func _add(k: int, s: int) -> int:
	if count >= CAP:
		return -1
	var i := count
	count += 1
	kind[i] = k
	slot[i] = s
	at[i] = _player.global_position if _player else Vector2.ZERO
	return i


func _remove(i: int) -> void:
	var last := count - 1
	if i != last:
		kind[i] = kind[last]
		at[i] = at[last]
		age[i] = age[last]
		life[i] = life[last]
		tick[i] = tick[last]
		every[i] = every[last]
		power[i] = power[last]
		reach[i] = reach[last]
		width[i] = width[last]
		pull[i] = pull[last]
		firing[i] = firing[last]
		slot[i] = slot[last]
		ghost_vel[i] = ghost_vel[last]
		ghost_scan[i] = ghost_scan[last]
		tint[i] = tint[last]
		fix_aim[i] = fix_aim[last]
		_vis[i] = _vis[last]
		for q in ORB_RING:
			_orb_ref[i * ORB_RING + q] = _orb_ref[last * ORB_RING + q]
			_orb_t[i * ORB_RING + q] = _orb_t[last * ORB_RING + q]
	# A última poça de cada golpe é lembrada por índice: acompanha a troca com o último.
	for q in _last_patch.size():
		if _last_patch[q] == i:
			_last_patch[q] = -1
		elif _last_patch[q] == last:
			_last_patch[q] = i
	count = last


# ---------------------------------------------------------------- formas do plano de erros (T3)

## combat.js gust: golpe instantâneo no arco à frente. Surpresa (`fresh`): ×fresh em quem está com a vida cheia (chefe
## ×1,5) e atordoa quem não é chefe.
func _gust(s: int, aim: float, dmg: float, col: Color, move: Dictionary) -> void:
	var origin := _player.global_position
	var r := _rad(s, 100.0)
	var arc := minf(_num(s, "arc", 2.4), TAU)
	var fresh := _num(s, "fresh", 0.0)
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		var to := Combat.pos(ref) - origin
		if to.length_squared() > 1.0 and absf(angle_difference(aim, to.angle())) > arc * 0.5:
			continue
		var mul := 1.0
		var boss: bool = Combat.is_heavy(ref)
		if fresh > 0.0 and Combat.hp_ratio(ref) >= 0.999:
			mul = float(Balance.shapes["fresh_boss"]) if boss else fresh
		Combat.strike(ref, dmg * mul, _names[s], _prof[s])
		if mul > 1.0 and not boss and _num(s, "stun", 0.0) > 0.0 and Combat.is_alive(ref):
			Combat.stun(ref, _num(s, "stun", 0.0))
	_gust_fx(s, origin, aim, r, arc, col)


## combat.js sting: `hitsMin..hitsMax` golpes curtos, um a cada 0,12 s, alternando os lados à frente.
func _sting(s: int, aim: float, dmg: float, col: Color) -> void:
	var low := maxi(1, int(_num(s, "hitsMin", 1.0)))
	var high := maxi(low, int(_num(s, "hitsMax", float(low))))
	var i := _add(STING, s)
	if i < 0:
		return
	firing[i] = Rng.combat.randi_range(low, high)
	pull[i] = aim
	age[i] = 0.0
	tick[i] = 0.0
	width[i] = 0.0 ## golpes já dados
	power[i] = dmg
	reach[i] = float(Balance.shapes["sting_radius"])
	tint[i] = col


func _sting_hit(i: int) -> void:
	var done := int(width[i])
	var aim := pull[i]
	var side := -1.0 if done % 2 == 0 else 1.0
	var spot := _player.global_position + Vector2.from_angle(aim) * float(Balance.shapes["sting_fwd"]) \
		+ Vector2.from_angle(aim + PI * 0.5) * float(Balance.shapes["sting_side"]) * side
	at[i] = spot
	var n := Combat.each_in_circle(spot, reach[i], _foes)
	for k in n:
		Combat.strike(_foes[k], power[i], _names[slot[i]], _prof[slot[i]])
	_sting_fx(i, spot, aim)


# ---------------------------------------------------------------- formas do plano de erros (T4)

## combat.js stunZone (e combat-ground.js stompZone): zona sobre o inimigo mais perto, com aviso; ao cair, fere e
## atordoa (chefe ×0,35). Pataleta: aviso mais curto e a cada 3ª pisada ×1,6 de dano.
func _stun_zone(s: int, dmg: float, col: Color, move: Dictionary) -> void:
	var tgt := Combat.nearest_ref(_player.global_position, float(Balance.shapes["stun_reach"]))
	if tgt == Combat.NONE:
		return
	var stomp := float(move.get("stomp", 0.0)) > 0.0
	var power_ := dmg
	var big := false
	if stomp:
		var id := str(move.get("id", ""))
		var n := int(_beats.get(id, 0)) + 1
		_beats[id] = n
		big = n % int(Balance.shapes["stomp_every"]) == 0
		if big:
			power_ *= float(Balance.shapes["stomp_big"])
	var i := _add(STUNZONE, s)
	if i < 0:
		return
	at[i] = Combat.pos(tgt)
	age[i] = 0.0
	life[i] = float(Balance.shapes["stomp_delay"] if stomp else Balance.shapes["stun_delay"])
	power[i] = power_
	reach[i] = _rad(s, 55.0)
	width[i] = 1.0 if big else 0.0
	firing[i] = 1 if stomp else 0
	tint[i] = col
	_vis[i] = 0.0 ## só o desenho: 1 = segunda onda da Pataleta evoluída
	_stun_zone_fx(i)
	# Pataleta evoluída: uma segunda onda, maior, no mesmo lugar (com o mesmo dano desta).
	if stomp and float(move.get("twin", 0.0)) > 0.0:
		_queue(PEND_STOMP, at[i], power_, float(Balance.shapes["stomp_twin_at"]), float(s))
	# Soco Dinâmico evoluído: a cratera atinge de novo (PEND_TWIN).
	elif float(move.get("twin", 0.0)) > 0.0:
		_queue(PEND_TWIN, at[i], power_ * float(move.get("twinDmg", 0.7)), float(Balance.fight["twin_at"]), float(s))


## combat-ground.js stompWave2.
func _stomp_wave(s: int, spot: Vector2, dmg: float) -> void:
	var i := _add(STUNZONE, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = float(Balance.shapes["stomp_twin_warn"])
	power[i] = dmg
	reach[i] = _rad(s, 55.0) * float(Balance.shapes["stomp_twin_r"])
	width[i] = 0.0
	firing[i] = 1
	tint[i] = _tints[s]
	_vis[i] = 1.0 ## só o desenho: aviso e impacto próprios da segunda pisada (look 6)
	_stun_zone_fx(i)


func _stun_zone_burst(i: int) -> void:
	var s := slot[i]
	var secs := _num(s, "stun", 1.0)
	# Par Velo Aurora + Liofilização: cada acúmulo do potenciador soma 0,1 s ao congelamento.
	if _id(s) == "freeze-dry":
		secs += float(Balance.ice["pair_veil_freeze"]) * float(_stacks(&"aurora-veil"))
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	var polar := 0
	for k in n:
		var ref := _foes[k]
		Combat.strike(ref, power[i], _names[s], _prof[s])
		if Combat.is_alive(ref):
			var hold := secs * (float(Balance.shapes["stun_boss"]) if Combat.is_heavy(ref) else 1.0)
			Combat.stun(ref, hold)
			# Frio Polar (Liofilização evoluída): o congelado explode em estilhaços quando o atordoamento acaba (no máximo `polar_max` por golpe).
			if _num(s, "polar", 0.0) > 0.0 and polar < int(Balance.ice["polar_max"]):
				polar += 1
				_ice_later(s, Combat.pos(ref), float(Balance.ice["polar_r"]), power[i] * float(Balance.ice["polar_dmg"]), hold, 0)
			if _id(s) == "freeze-dry":
				IceFx.freeze(get_tree(), Combat.pos(ref), hold) # só o desenho (golpes-gelo, T6): o bloco de gelo (teto por tique)
	if _num(s, "shards", 0.0) > 0.0 and _vis[i] < 0.5 and firing[i] == 0:
		_shards(s, at[i], power[i], tint[i])
	if _num(s, "cage", 0.0) > 0.0:
		_cage(i)
	_stun_burst_fx(i)


## combat.js summonGhostlings: `count` fantasmas atrás do jogador; cada um vive `dur` s, persegue o inimigo mais perto e
## lambe. No máximo 24 (os mais velhos saem).
func _summon_ghosts(s: int, aim: float, dmg: float, col: Color) -> void:
	# Par Últimas Honras + Maldição (potenciador): cada acúmulo soma 10% ao dano dos fantasmas.
	dmg *= 1.0 + float(Balance.ghost["pair_ghosts_curse"]) * float(_stacks(&"curse"))
	var n := maxi(1, int(_num(s, "count", 1.0)) + _upgrade("turret_add"))
	var spread: Array = Balance.shapes["ghost_spawn"]
	var jitter := float(Balance.shapes["ghost_jitter"])
	for k in n:
		var a := aim + PI + (float(k) - float(n - 1) * 0.5) * float(Balance.shapes["ghost_fan"]) + Rng.combat.randf_range(-jitter, jitter)
		var i := _add(GHOST, s)
		if i < 0:
			break
		at[i] = _player.global_position + Vector2(cos(a) * float(spread[0]), sin(a) * float(spread[1]))
		age[i] = 0.0
		life[i] = _num(s, "dur", 7.0)
		tick[i] = 0.35 + float(k) * 0.12 ## recarga da lambida
		every[i] = _num(s, "rate", 0.85)
		power[i] = dmg
		reach[i] = _rad(s, 38.0)
		pull[i] = _num(s, "speed", 125.0)
		firing[i] = Combat.NONE
		width[i] = -1.0 ## tempo da lambida em curso (< 0 = nenhuma)
		fix_aim[i] = Rng.combat.randf() * TAU ## fase da órbita sem alvo
		ghost_vel[i] = Vector2.ZERO
		ghost_scan[i] = 0.0
		tint[i] = col
		_vis[i] = 1.0 if cos(a) <= 0.0 else -1.0 ## só o desenho: lado para onde o fantasma olha
		GhostFx.summon(get_tree(), at[i]) # só o desenho (golpes-fantasma, T6): névoa de túmulo onde o fantasma nasce
	_cap_ghosts()


func _cap_ghosts() -> void:
	while true:
		var n := 0
		var oldest := -1
		for i in count:
			if kind[i] == GHOST:
				n += 1
				if oldest < 0 or age[i] > age[oldest]:
					oldest = i
		if n <= int(Balance.shapes["ghost_cap"]):
			return
		_remove(oldest)


func _step_ghost(i: int, delta: float) -> bool:
	var player := _player.global_position
	var tgt := firing[i]
	ghost_scan[i] -= delta
	if tgt == Combat.NONE or not Combat.is_alive(tgt) or ghost_scan[i] <= 0.0:
		ghost_scan[i] = float(Balance.shapes["ghost_scan"])
		tgt = Combat.nearest_ref(at[i], float(Balance.shapes["ghost_sight"]))
		if tgt != Combat.NONE and Combat.pos(tgt).distance_to(player) > float(Balance.shapes["ghost_leash"]):
			tgt = Combat.NONE
		firing[i] = tgt
	var want := Vector2.ZERO
	var dist := 0.0
	var radius_ := 0.0
	if tgt != Combat.NONE:
		var to := Combat.pos(tgt) - at[i]
		dist = to.length()
		radius_ = Combat.radius(tgt)
		if dist > reach[i] * float(Balance.shapes["ghost_stand"]) + radius_:
			want = to / maxf(dist, 0.001) * pull[i]
	else:
		var orbit: Array = Balance.shapes["ghost_orbit"]
		var phase := fix_aim[i] + age[i] * 0.7
		var home := player + Vector2(cos(phase) * float(orbit[0]), sin(phase) * float(orbit[1])) - at[i]
		var d := home.length()
		if d > 8.0:
			want = home / d * minf(pull[i] * float(Balance.shapes["ghost_idle_speed"]), d * 3.0)
	ghost_vel[i] = ghost_vel[i].lerp(want, minf(1.0, delta * float(Balance.shapes["ghost_steer"])))
	at[i] += ghost_vel[i] * delta
	tick[i] -= delta
	if width[i] >= 0.0:
		var before := width[i]
		width[i] += delta
		var hit_at := float(Balance.shapes["ghost_lash_hit"])
		if before < hit_at and width[i] >= hit_at and tgt != Combat.NONE and Combat.is_alive(tgt):
			if _num(slot[i], "splash", 0.0) > 0.0:
				GhostFx.hit(get_tree(), Combat.pos(tgt), GhostFx.HIT_SPLASH, 0.36) # só o desenho (golpes-fantasma, T6): o respingo da evoluída
			Combat.strike(tgt, power[i], _names[slot[i]], _prof[slot[i]])
		if width[i] >= float(Balance.shapes["ghost_lash"]):
			width[i] = -1.0
	elif tgt != Combat.NONE and tick[i] <= 0.0 and dist <= reach[i] + radius_:
		tick[i] = every[i]
		width[i] = 0.0 # a língua é desenhada em _draw_actors
	return age[i] >= life[i]


## combat-normal.js substitute: um boneco atrás do jogador que puxa quem está a até `lure` e estoura no fim (ou quando o
## seguinte passa do limite de `count`, +Torreta extra).
func _substitute(s: int, aim: float, dmg: float, col: Color) -> void:
	# Evoluído (`pair`): dois bonecos, um de cada lado, e cabem o dobro.
	var pair := _num(s, "pair", 0.0) > 0.0
	var away := float(Balance.evo["pair_away"]) if pair else float(Balance.shapes["decoy_behind"])
	for k in (2 if pair else 1):
		var angle := aim + (PI * 0.5 if k == 0 else -PI * 0.5) if pair else aim + PI
		_drop_decoy(s, _player.global_position + Vector2.from_angle(angle) * away * Vector2(1.0, 0.8), dmg, col)
	var keep := maxi(1, int(_num(s, "count", 1.0)) + _upgrade("turret_add"))
	_cap_decoys(s, keep * (2 if pair else 1))


func _drop_decoy(s: int, spot: Vector2, dmg: float, col: Color) -> void:
	var map := _get_map()
	if map and map.has_method("push_out"):
		spot = map.call("push_out", spot, 8.0)
	var i := _add(DECOY, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = _num(s, "dur", 3.5)
	power[i] = dmg
	reach[i] = _rad(s, 64.0)
	tint[i] = col
	var horde := Combat.get_horde()
	_lure_horde = horde
	firing[i] = horde.lure_add(spot, _num(s, "lure", 150.0)) if horde else -1
	width[i] = _num(s, "lure", 150.0)
	_vis[i] = 0.0 ## só o desenho: tremor do boneco
	_decoy_birth_fx(i)


func _cap_decoys(s: int, keep: int) -> void:
	while true:
		var n := 0
		var oldest := -1
		for i in count:
			if kind[i] == DECOY and slot[i] == s and age[i] < life[i]:
				n += 1
				if oldest < 0 or age[i] > age[oldest]:
					oldest = i
		if n <= keep:
			return
		age[oldest] = life[oldest] # estoura no próximo tique


func _pop_decoy(i: int) -> void:
	var horde := Combat.get_horde()
	if horde:
		horde.lure_remove(firing[i])
	firing[i] = -1
	var s := slot[i]
	var n := Combat.each_in_circle(at[i], reach[i], _foes)
	for k in n:
		Combat.strike(_foes[k], power[i], _names[s], _prof[s])
		if _num(s, "boomStun", 0.0) > 0.0 and not Combat.is_heavy(_foes[k]) and Combat.is_alive(_foes[k]):
			Combat.stun(_foes[k], _num(s, "boomStun", 0.0))
	_decoy_pop_fx(i)


## Há um raio giratório deste golpe ainda ligado? (o web não lança outro enquanto dura)
func has_sweep(move: Dictionary) -> bool:
	var id := str(move.get("id", ""))
	for i in count:
		if kind[i] == SWEEP and _id(slot[i]) == id:
			return true
	return false


## combat.js sweep: raio que trava no inimigo mais perto (alcance `range` + 24) e gira até o próximo se ele cair.
func _sweep(s: int, aim: float, dmg: float, col: Color) -> void:
	var length := _num(s, "range", 300.0)
	var tgt := Combat.nearest_ref(_player.global_position, length + float(Balance.shapes["sweep_pick_pad"]))
	var i := _add(SWEEP, s)
	if i < 0:
		return
	pull[i] = (Combat.pos(tgt) - _player.global_position).angle() if tgt != Combat.NONE else aim
	firing[i] = tgt
	age[i] = 0.0
	life[i] = _num(s, "dur", 1.4)
	every[i] = _num(s, "rate", 0.12)
	tick[i] = every[i]
	power[i] = dmg
	reach[i] = length
	width[i] = _num(s, "width", 18.0) * Combat.area_of(_player, _moves[s])
	tint[i] = col
	_vis[i] = 1.0 if _evolved(s) else 0.0 ## só o desenho: Feixe Sinal evoluído (_draw_beams)
	_sweep_strike(i)


func _step_sweep(i: int, delta: float) -> bool:
	var origin := _player.global_position
	var tgt := firing[i]
	if tgt == Combat.NONE or not Combat.is_alive(tgt):
		tgt = Combat.nearest_ref(origin, reach[i] + float(Balance.shapes["sweep_pick_pad"]))
		firing[i] = tgt
	if tgt != Combat.NONE:
		var want := (Combat.pos(tgt) - origin).angle()
		var step := float(Balance.shapes["sweep_turn"]) * delta
		pull[i] += clampf(angle_difference(pull[i], want), -step, step)
	at[i] = origin
	tick[i] -= delta
	if tick[i] <= 0.0:
		tick[i] = every[i]
		_sweep_strike(i)
	return age[i] >= life[i]


## Fim do raio: na parede mais perto ou no alcance.
func sweep_end(i: int) -> Vector2:
	var origin := _player.global_position + Vector2.from_angle(pull[i]) * float(Balance.shapes["sweep_lead"])
	var map := _get_map()
	var length: float = map.call("ray_len", origin, pull[i], reach[i]) if map and map.has_method("ray_len") else reach[i]
	return origin + Vector2.from_angle(pull[i]) * length


func _sweep_strike(i: int) -> void:
	var from := _player.global_position + Vector2.from_angle(pull[i]) * float(Balance.shapes["sweep_lead"])
	var to := sweep_end(i)
	var along := to - from
	var length := along.length()
	if length <= 0.0:
		return
	var dir := along / length
	var half := width[i] * 0.5
	var n := Combat.each_in_circle(from + along * 0.5, length * 0.5 + width[i], _foes)
	for k in n:
		var ref := _foes[k]
		var rel := Combat.pos(ref) - from
		var r := Combat.radius(ref)
		var t := rel.dot(dir)
		if t < -r or t > length + r or absf(rel.cross(dir)) > half + r:
			continue
		Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])


## combat.js quake: `count` explosões em linha, uma a cada 0,07 s e 34 px, até a parede. Magnitude (combat-ground.js)
## sorteia 4 a 10: mais ondas e mais dano.
func _quake(s: int, aim: float, dmg: float, col: Color) -> void:
	var waves := maxi(1, int(_num(s, "count", 1.0)))
	var power_ := dmg
	last_magnitude = 0
	if _num(s, "magnitude", 0.0) > 0.0:
		last_magnitude = 4 + AllyRoll.pick_weighted(PackedFloat32Array(Balance.shapes["mag_weights"]), Rng.combat)
		var u := float(last_magnitude - 4) / 6.0
		var more: Array = Balance.shapes["mag_waves"]
		var stronger: Array = Balance.shapes["mag_dmg"]
		waves = maxi(1, roundi(float(waves) * (float(more[0]) + float(more[1]) * u)))
		power_ *= float(stronger[0]) + float(stronger[1]) * u
	var i := _quake_line(s, aim, waves, power_, _rad(s, 30.0), col, false)
	if i < 0:
		return
	_quake_label(i)
	# Evoluída (`fan`): duas linhas laterais, mais curtas, mais fracas e mais estreitas.
	var fan := _num(s, "fan", 0.0)
	if fan > 0.0:
		var e: Dictionary = Balance.shapes
		var side := mini(int(e["quake_side_max"]), maxi(1, roundi(float(waves) * float(e["quake_side_waves"]))))
		for k in 2:
			_quake_line(s, aim + (-fan if k == 0 else fan), side, power_ * float(e["quake_side_dmg"]),
				_rad(s, 30.0) * float(e["quake_side_r"]), col, true)


func _splinter(i: int, from: Vector2) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null:
		return
	var b: Dictionary = Balance.ground
	Fx.spawn(get_tree(), Fx.GR_POP, from - Vector2(0, LIFT), Vector2(32, 32), 0.3, 1.0)
	shots.dart(_piece(slot[i], "lasca"), from, Rng.combat.randf() * TAU, power[i] * float(b["lasca_dmg"]), float(b["lasca_r"]), tint[i])


## Uma linha de explosões do tremor. `every` marca a lateral (para o desenho).
func _quake_line(s: int, aim: float, waves: int, dmg: float, r: float, col: Color, side: bool) -> int:
	var i := _add(QUAKE, s)
	if i < 0:
		return -1
	pull[i] = aim
	firing[i] = waves
	width[i] = 0.0 ## ondas já dadas
	age[i] = 0.0
	tick[i] = 0.0
	every[i] = 1.0 if side else 0.0
	fix_aim[i] = 0.0 ## lascas já soltas por esta linha
	power[i] = dmg
	reach[i] = r
	tint[i] = col
	_vis[i] = float(last_magnitude)
	return i


## Magnitude sorteada no último tremor (0 se o golpe não é Magnitude).
var last_magnitude := 0


func _step_quake(i: int, delta: float) -> bool:
	tick[i] -= delta
	var step := float(Balance.shapes["quake_step"])
	while tick[i] <= 0.0 and int(width[i]) < firing[i]:
		tick[i] += float(Balance.shapes["quake_gap"])
		width[i] += 1.0
		var dist := width[i] * step
		var map := _get_map()
		if map and map.has_method("ray_len") and map.call("ray_len", at[i], pull[i], dist) < dist - 1.0:
			return true
		var spot := at[i] + Vector2.from_angle(pull[i]) * dist
		var n := Combat.each_in_circle(spot, reach[i], _foes)
		var splinters := _num(slot[i], "lasca", 0.0) > 0.0
		for k in n:
			var ref := _foes[k]
			var was := splinters and Combat.root_stacks(ref) > 0
			var where := Combat.pos(ref)
			Combat.strike(ref, power[i], _names[slot[i]], _prof[slot[i]])
			# Gume de Pedra evoluído: o último gume de cada linha atordoa.
			var edge_stun := _num(slot[i], "edgeStun", 0.0)
			if edge_stun > 0.0 and int(width[i]) >= firing[i] and Combat.is_alive(ref) and not Combat.is_heavy(ref):
				Combat.stun(ref, edge_stun)
			# Magnitude evoluída: a onda que atinge um ancorado solta uma lasca (até `lasca_max` por linha).
			if was and fix_aim[i] < float(Balance.ground["lasca_max"]):
				fix_aim[i] += 1.0
				_splinter(i, where)
		_quake_fx(i, spot)
	return int(width[i]) >= firing[i]


func _mark(shape: int, a: Vector2, b: Vector2, r: float, ang: float, arc: float, dur: float, col: Color) -> void:
	if mark_n >= MARKS:
		return
	var m := mark_n
	mark_n += 1
	mark_kind[m] = shape
	mark_a[m] = a
	mark_b[m] = b
	mark_r[m] = r
	mark_ang[m] = ang
	mark_arc[m] = arc
	mark_age[m] = 0.0
	mark_life[m] = dur
	mark_col[m] = col


func _remove_mark(m: int) -> void:
	var last := mark_n - 1
	if m != last:
		mark_kind[m] = mark_kind[last]
		mark_a[m] = mark_a[last]
		mark_b[m] = mark_b[last]
		mark_r[m] = mark_r[last]
		mark_ang[m] = mark_ang[last]
		mark_arc[m] = mark_arc[last]
		mark_age[m] = mark_age[last]
		mark_life[m] = mark_life[last]
		mark_col[m] = mark_col[last]
	mark_n = last


## Desenho provisório (T2): arco, faixa e anel na cor do tipo, sumindo com a idade.
func _draw() -> void:
	if _mag_t > 0.0:
		_draw_quake_label()
	for m in mark_n:
		var c := mark_col[m]
		c.a = 0.75 * (1.0 - mark_age[m] / mark_life[m])
		match mark_kind[m]:
			M_ARC:
				draw_arc(mark_a[m], mark_r[m], mark_ang[m] - mark_arc[m] * 0.5, mark_ang[m] + mark_arc[m] * 0.5, 18, c, 6.0)
			M_LINE:
				draw_line(mark_a[m], mark_b[m], c, maxf(2.0, mark_r[m]))
			M_RING:
				draw_arc(mark_a[m], mark_r[m], 0.0, TAU, 36, c, 3.0)
	for i in count:
		# Marcas provisórias dos kinds do T2 (o visual de cada golpe entra no T3/T4).
		match kind[i]:
			PULSE when _type(slot[i]) != "poison" and _type(slot[i]) != "normal":
				var c := tint[i]
				c.a = 0.6 * (1.0 - age[i] / life[i])
				draw_arc(at[i], maxf(2.0, width[i]), 0.0, TAU, 32, c, 3.0)
			METEOR when _type(slot[i]) != "fire" and _type(slot[i]) != "ground" and _type(slot[i]) != "rock" and _type(slot[i]) != "dragon" and _type(slot[i]) != "fairy" \
					and _type(slot[i]) != "steel" and _type(slot[i]) != "ice":
				if age[i] >= 0.0:
					var c := tint[i]
					c.a = 0.45
					draw_arc(at[i], reach[i] * (1.0 - age[i] / life[i] * 0.6), 0.0, TAU, 24, c, 2.0)
			MINE when _type(slot[i]) != "bug" and _type(slot[i]) != "ground" and _type(slot[i]) != "rock" and _type(slot[i]) != "fairy" \
					and _type(slot[i]) != "steel":
				var c := tint[i]
				c.a = 0.9 if age[i] >= MINE_ARM else 0.4
				draw_circle(at[i], 4.0, c)
			PATCH when _type(slot[i]) != "fire" and _type(slot[i]) != "poison" and _type(slot[i]) != "ghost" and _type(slot[i]) != "ice":
				var c := tint[i]
				c.a = 0.25 * (1.0 - age[i] / life[i])
				draw_circle(at[i], reach[i], c)
			ORBIT when _type(slot[i]) != "fire" and _type(slot[i]) != "psychic" and _type(slot[i]) != "flying" and _id(slot[i]) != "ancient-power":
				var c := tint[i]
				c.a = 0.85
				for o in firing[i]:
					if orb_gone(slot[i], o):
						continue
					var a := age[i] * pull[i] + float(o) / float(firing[i]) * TAU
					draw_circle(_player.global_position + Vector2(cos(a), sin(a)) * orbit_radius(i) - Vector2(0, LIFT), width[i], c)
		if kind[i] == SWEEP and _player and _type(slot[i]) != "bug":
			draw_line(_player.global_position - Vector2(0, LIFT), sweep_end(i) - Vector2(0, LIFT), Color(tint[i], 0.6), width[i])
		if kind[i] == VORTEX and _id(slot[i]) != "whirlpool" and _type(slot[i]) != "flying" and _type(slot[i]) != "ground" \
				and _type(slot[i]) != "ghost" and width[i] <= 0.0:
			var c := tint[i]
			c.a = 0.35
			draw_arc(at[i], reach[i], age[i] * 4.0, age[i] * 4.0 + PI * 1.5, 24, c, 3.0)
		elif kind[i] == CHARGE and firing[i] == 0 and _player and _type(slot[i]) != "fire" and _id(slot[i]) != "solar-beam" and _id(slot[i]) != "hyper-beam" \
				and _id(slot[i]) != "rock-wrecker":
			var c := tint[i]
			c.a = 0.6
			draw_arc(_player.global_position, BODY_R * 3.2 * (1.0 - age[i] / life[i]) + BODY_R * 0.8, 0.0, TAU, 24, c, 2.0)


# ---------------------------------------------------------------- visual das formas do T3

const BEAM_ITEMS := 4 ## raios giratórios desenhados ao mesmo tempo (um por golpe; folga para companheiros)
const BEAM_OPEN := 0.1 ## o Raio Sinal se estende da boca à ponta em 0,1 s
const BEAM_CLOSE := 0.15 ## e afina nos últimos 0,15 s
const BEAM_HIT_EVERY := 0.12 ## estalo na ponta do raio (só o desenho; o ritmo dos acertos é `rate`)
const SILVER := Color(0.875, 0.902, 0.918)
const BUG_LIME := Color(0.737, 0.835, 0.271)
const BUG_PALE := Color(0.914, 0.961, 0.604)
const OCHRE := Color(0.769, 0.569, 0.29)
const OCHRE_DARK := Color(0.361, 0.231, 0.102)
const OCHRE_PALE := Color(0.91, 0.78, 0.533)
const GOLD := Color(1.0, 0.847, 0.29)
const MAG_FONT := preload("res://assets/fonts/Silkscreen-Bold.ttf")
const MAG_SIZE := 8 ## "MAGNITUDE 7" discreto, em pixel art
const MAG_SHOW := 1.1
const MAG_RISE := 10.0
const MAG_LIFT := 44.0 ## acima da cabeça do Pokémon

var _vis := PackedFloat32Array() ## por golpe vivo, só do desenho: magnitude sorteada (tremor)
var _beam_ci: Array[RID] = []
var _beam_mat: ShaderMaterial
var _beam_used := 0
var _beam_warm := 3 ## tiques de física com o quad de aquecimento à vista
var _mag_t := 0.0
var _mag_at := Vector2.ZERO
var _mag_text := ""
var _mag_gold := false


## Golpe em arco: Inseto = vento prateado que abre no arco; Normal = as palmas da Surpresa.
func _gust_fx(s: int, origin: Vector2, aim: float, r: float, arc: float, col: Color) -> void:
	match _type(s):
		"bug":
			# Vento com escamas prateadas que brilham (fx_bug.gdshader, modo 3), no raio e no arco do acerto.
			var at_ := origin - Vector2(0, LIFT)
			Fx.spawn(get_tree(), Fx.F_GUST, at_, Vector2.ONE * (r * 2.0 + 16.0), 0.42, arc, aim)
			Parts.burst(get_tree(), Parts.EMBER, at_, 6, r * 1.6, aim, arc * 0.8, SILVER, 2.0, 0.45)
			Parts.burst(get_tree(), Parts.MOTE, at_ + Vector2.from_angle(aim) * r * 0.5, 3, r * 0.9, aim, arc * 0.6, BUG_PALE, 2.0, 0.5)
		"normal":
			var at_ := origin + Vector2.from_angle(aim) * (r * 0.5) - Vector2(0, LIFT)
			var side := maxf(80.0, r * 1.1)
			Fx.spawn(get_tree(), Fx.F_CLAP, at_, Vector2(side, side), 0.4, 0.0, aim)
			# Clarão no estalo (as mãos se encontram em 30% da vida do desenho).
			Fx.spawn(get_tree(), Fx.L_FLASH, at_, Vector2(44, 44), 0.14, Fx.LIGHT_WHITE, 0.0, null, 0.0, 0.12)
			Cam.kick_in(get_tree(), 1.5)
		_:
			_mark(M_ARC, origin - Vector2(0, LIFT), origin, r, aim, arc, 0.22, col)


## Golpe alternado: o ferrão sai do Pokémon até o ponto do golpe e estrela no acerto.
func _sting_fx(i: int, spot: Vector2, aim: float) -> void:
	if _type(slot[i]) != "bug":
		_mark(M_ARC, spot - Vector2(0, LIFT), spot, reach[i], aim, 2.4, 0.16, tint[i])
		return
	# Ferrão que entra até o ponto do golpe; o veneno espirra e a borda do raio que acerta acende (fx_bug.gdshader, 4).
	var ang := (spot - _player.global_position).angle()
	var at_ := spot - Vector2(0, LIFT)
	Fx.spawn(get_tree(), Fx.F_STAB, at_, Vector2.ONE * (reach[i] + 16.0) * 2.0, 0.3, reach[i], ang)
	Parts.burst(get_tree(), Parts.DROP, at_, 3, 90.0, ang, 1.8, VENOM, 2.0, 0.4, spot.y + 4.0)


## Uma onda do tremor: rachaduras, cratera e anel no chão, torrões e poeira; tudo cresce com a
## magnitude (4 → 10), e a 10 é dourada (vfx-ground.js quakeStep: só a estrutura).
func _quake_fx(i: int, spot: Vector2) -> void:
	if _id(slot[i]) == "stone-edge":
		# Gume de Pedra (plano golpes-pedra, T5): lâminas e fenda; o último gume da evoluída atordoa.
		var variant := 2 if every[i] == 1.0 else (1 if _num(slot[i], "edgeStun", 0.0) > 0.0 and int(width[i]) >= firing[i] else 0)
		RockFx.edge(get_tree(), spot, pull[i], float(Balance.shapes["quake_step"]), variant)
		return
	if _type(slot[i]) != "ground":
		_mark(M_RING, spot, spot, reach[i], 0.0, TAU, 0.3, tint[i])
		return
	var mag := _vis[i]
	var m := (mag - 4.0) / 6.0 if mag > 0.0 else 0.35
	if every[i] == 1.0:
		# Linha lateral da Magnitude evoluída: rachadura rasa e apagada (z < 0 no shader), sem cratera
		# nem ouro, poucos torrões e quase sem tremor (as três linhas batem no mesmo tique; quem sacode
		# a câmera é a principal).
		var low := reach[i] * (0.95 + 0.35 * m)
		Fx.spawn(get_tree(), Fx.F_QUAKE, spot, Vector2(low * 2.4, low * 1.7), 0.5 + 0.15 * m, -(0.02 + 0.5 * m))
		# Terra (T5): pedras pequenas rompem o chão da lateral.
		var side_s := reach[i] * 1.6
		Fx.spawn(get_tree(), Fx.GR_ERUPT, spot - Vector2(0, side_s * 0.5 - 8.0), Vector2(side_s, side_s), 0.5, -(0.02 + 0.5 * m))
		Parts.burst(get_tree(), Parts.DEBRIS, spot - Vector2(0, 3), 1 + roundi(m * 1.5), 80.0 + 50.0 * m, -PI * 0.5, 1.4, OCHRE_DARK, 2.0, 0.45, spot.y + 4.0)
		if int(width[i]) % 2 == 1:
			Parts.burst(get_tree(), Parts.DUST, spot, 1, 25.0, -PI * 0.5, 2.0, OCHRE, 7.0 + 3.0 * m, 0.45)
		Cam.kick_in(get_tree(), 0.1 + 0.2 * m)
		return
	var gold := mag >= 10.0
	var big := reach[i] * (1.1 + 0.7 * m)
	Fx.spawn(get_tree(), Fx.F_QUAKE, spot, Vector2(big * 2.6, big * 1.9), 0.8 + 0.3 * m, 1.0 if gold else minf(m, 0.98))
	# Terra (T5): o chão rompe em pedras pontudas, mais altas e em maior número com a magnitude (veios de ouro na 10).
	var rock_s := reach[i] * (1.7 + 0.6 * m)
	Fx.spawn(get_tree(), Fx.GR_ERUPT, spot - Vector2(0, rock_s * 0.5 - 8.0), Vector2(rock_s, rock_s), 0.6 + 0.2 * m, 1.0 if gold else minf(m, 0.98))
	var chunk := GOLD if gold and int(width[i]) % 2 == 0 else OCHRE_DARK
	Parts.burst(get_tree(), Parts.DEBRIS, spot - Vector2(0, 4), 2 + roundi(m * 4.0), 120.0 + 110.0 * m, -PI * 0.5, 1.6, chunk, 2.0 + m * 2.0, 0.6, spot.y + 4.0)
	Parts.burst(get_tree(), Parts.DUST, spot, 1 + roundi(m * 2.0), 40.0, -PI * 0.5, 2.4, OCHRE, 10.0 + 6.0 * m, 0.55)
	Cam.kick_in(get_tree(), 0.4 + 1.4 * m)


## Magnitude: guarda o texto uma vez por lançamento (o desenho não monta string por quadro).
func _quake_label(i: int) -> void:
	if last_magnitude <= 0:
		return
	_mag_text = "MAGNITUDE %d" % last_magnitude
	_mag_gold = last_magnitude >= 10
	_mag_at = at[i] - Vector2(0, MAG_LIFT)
	_mag_t = MAG_SHOW


func _draw_quake_label() -> void:
	var u := 1.0 - _mag_t / MAG_SHOW
	var a := clampf(_mag_t / 0.3, 0.0, 1.0) * clampf(u / 0.08, 0.0, 1.0)
	var w := MAG_FONT.get_string_size(_mag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, MAG_SIZE).x
	var p := (_mag_at - Vector2(w * 0.5, MAG_RISE * u)).round()
	draw_string_outline(MAG_FONT, p, _mag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, MAG_SIZE, 4, Color(0.18, 0.11, 0.05, a))
	draw_string(MAG_FONT, p, _mag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, MAG_SIZE, Color(GOLD if _mag_gold else OCHRE_PALE, a))


## Raio Sinal: um retângulo por raio ligado, no item de canvas próprio, com o shader do raio. A
## transformação leva o quad unitário da boca (com folga atrás para o brilho) até a ponta.
func _draw_beams(delta: float) -> void:
	if _beam_warm > 0:
		_beam_warm -= 1
		if _beam_warm > 0:
			return
		RenderingServer.canvas_item_set_visible(_beam_ci[0], false)
	var used := 0
	if _player:
		for i in count:
			if kind[i] != SWEEP or used >= _beam_ci.size() or _type(slot[i]) != "bug":
				continue
			var ci := _beam_ci[used]
			used += 1
			var dir := Vector2.from_angle(pull[i])
			var from := _player.global_position + dir * float(Balance.shapes["sweep_lead"]) - Vector2(0, LIFT)
			var to := sweep_end(i) - Vector2(0, LIFT)
			var pad := width[i] * 0.6
			RenderingServer.canvas_item_clear(ci)
			RenderingServer.canvas_item_set_transform(ci, Transform2D(pull[i], Vector2(from.distance_to(to) + pad, width[i] * 2.2), 0.0, from - dir * pad))
			var open := clampf(age[i] / BEAM_OPEN, 0.0, 1.0)
			var close := clampf((life[i] - age[i]) / BEAM_CLOSE, 0.0, 1.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(0.0, -0.5, 1.0, 1.0), Color(open, close, _vis[i], 1.0))
			RenderingServer.canvas_item_set_visible(ci, true)
			if open >= 1.0 and floorf(age[i] / BEAM_HIT_EVERY) != floorf((age[i] - delta) / BEAM_HIT_EVERY):
				Fx.spawn(get_tree(), Fx.F_SIGNAL, to, Vector2(40, 40), 0.2, 0.0, age[i] * 7.0)
				Parts.burst(get_tree(), Parts.SPARK, to, 2, 90.0, pull[i] + PI, 2.0, BUG_LIME, 2.0, 0.25, to.y + LIFT + 4.0)
	for b in range(used, _beam_used):
		RenderingServer.canvas_item_set_visible(_beam_ci[b], false)
	_beam_used = used


# ---------------------------------------------------------------- visual das formas do T4

const ZONE_FALL := 60.0 ## o punho, as pedras e o pé caem desta altura (fx_forms.gdshader ZONE_FALL)
const ZONE_LAND := 0.1 ## e pousam 0,1 s depois de nascer, no instante do estouro
const ZONE_HIT_LIFE := 0.6 ## vida do impacto (fx_forms.gdshader ZONE_LAND_U = 0,1 / 0,6)
const ICE := Color(0.66, 0.94, 0.94)
const ICE_DEEP := Color(0.37, 0.77, 0.83)
const GLOVE := Color(0.88, 0.33, 0.24)
const STONE := Color(0.54, 0.46, 0.34)
const STRAW := Color(0.91, 0.7, 0.23)
const BURLAP := Color(0.81, 0.66, 0.42)
const ECTO := Color(0.85, 0.82, 1.0)
const GHOST_RISE := 0.45 ## o fantasma sobe da sombra em 0,45 s
const GHOST_FADE := 0.5 ## e se desfaz nos últimos 0,5 s de vida
const GHOST_QUAD := Vector2(56, 76)
const GHOST_FLOOR := 28.0 ## o chão fica 28 px abaixo do centro do quad (fx_forms.gdshader GHOST_FLOOR)
const GHOST_BODY := 24.0 ## o meio do corpo fica 24 px acima do chão (fx_forms.gdshader GHOST_BODY)
const GHOST_BOB := 2.0
const GHOST_SPREAD := 9.0
const DOLL_QUAD := Vector2(40, 56)
const ACTOR_FLOOR := 20.0 ## boneco: o chão fica 20 px abaixo do centro do quad
const ACTOR_CAP := 64 ## 24 fantasmas + 24 línguas + bonecos (de sobra para companheiros)
const ACTOR_FLOATS := 12

var _actor_mm: MultiMesh
var _actor_node: MultiMeshInstance2D
var _actor_buf := PackedFloat32Array()
var _actor_n := 0
var _actor_warm := 3
## Cipós do Chicote de Vinha evoluído (desenho das evoluções): uma camada própria com o shader de Planta, escrita
## a cada tique a partir do estado da regra (ângulo do giro), dois quads por chicote.
const VINE_CAP := 8
var _vine_mm: MultiMesh
var _vine_node: MultiMeshInstance2D
var _vine_buf := PackedFloat32Array()
var _vine_n := 0
var _vine_leaf_t := 0.0
var _aqua_both := false


## Golpe de zona → desenho: 0 punho, 1 gelo, 2 pedras, 3 pisada, 4 pisada grande, 5 genérico,
## 6 segunda pisada (Pataleta evoluída: racha o chão a partir da primeira e cai maior).
func _zone_look(i: int) -> int:
	if _vis[i] > 0.5:
		return ZONE_TWIN if _id(slot[i]) == "dynamic-punch" else 6
	match _id(slot[i]):
		"dynamic-punch":
			return 0
		"freeze-dry":
			return 1
		"rock-tomb":
			return 2
		"stomping-tantrum":
			return 4 if width[i] > 0.0 else 3
	match _type(slot[i]):
		"fighting":
			return 0
		"ice":
			return 1
		"rock":
			return 2
		"ground":
			return 4 if width[i] > 0.0 else 3
	return 5


## Aviso no chão durante a espera e o impacto, que começa a cair ZONE_LAND antes do estouro.
func _stun_zone_fx(i: int) -> void:
	var look := _zone_look(i)
	var r := reach[i]
	if look == ZONE_TWIN:
		FightFx.twin_warn(get_tree(), at[i], r, life[i])
		return
	if look == 1:
		IceFx.dry_warn(get_tree(), at[i], r, life[i]) # Liofilização (golpes-gelo, T6): o chão cristaliza
		return
	Fx.spawn(get_tree(), Fx.F_ZONE_WARN, at[i], Vector2.ONE * (r * 2.0 + 12.0), life[i], float(look))
	Fx.spawn(get_tree(), Fx.F_ZONE_HIT, at[i] - Vector2(0, ZONE_FALL * 0.5),
		Vector2(r * 2.0 + 40.0, r * 2.0 + 40.0 + ZONE_FALL), ZONE_HIT_LIFE, float(look), 0.0, null, 0.0,
		maxf(0.0, life[i] - ZONE_LAND))


## No estouro: marca no chão, lascas e tremor da câmera de cada tipo.
func _stun_burst_fx(i: int) -> void:
	var look := _zone_look(i)
	var p := at[i]
	var r := reach[i]
	var tree := get_tree()
	match look:
		0:
			Fx.spawn(tree, Fx.F_QUAKE, p, Vector2(r * 2.2, r * 1.6), 0.9, 0.2)
			Parts.burst(tree, Parts.SPARK, p - Vector2(0, 6), 6, 160.0, -PI * 0.5, 2.6, GLOVE, 2.0, 0.3, p.y + 6.0)
			Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 4), 4, 150.0, -PI * 0.5, 1.8, OCHRE_DARK, 3.0, 0.55, p.y + 4.0)
			Parts.burst(tree, Parts.DUST, p, 3, 50.0, -PI * 0.5, 2.6, OCHRE, 10.0, 0.5)
			Cam.kick_in(tree, 2.4)
		1:
			# Liofilização (golpes-gelo, T6): espinhos de gelo, vapor que sobe e geada no chão.
			IceFx.dry_burst(tree, p, r, _evolved(slot[i]))
		2:
			Fx.spawn(tree, Fx.F_QUAKE, p, Vector2(r * 2.3, r * 1.7), 0.9, 0.1)
			RockFx.tomb(tree, p, r, _num(slot[i], "stun", 0.9))
			Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 6), 7, 160.0, -PI * 0.5, 2.2, STONE, 3.0, 0.6, p.y + 6.0)
			Parts.burst(tree, Parts.DUST, p, 4, 60.0, -PI * 0.5, 3.0, DUST, 12.0, 0.6)
			Cam.kick_in(tree, 2.0)
		3, 4:
			var big := look == 4
			var m := 0.9 if big else 0.5
			var s := r * (1.35 if big else 1.1)
			Fx.spawn(tree, Fx.F_QUAKE, p, Vector2(s * 2.6, s * 1.9), 0.9 + 0.3 * m, m)
			_stomp_wave_fx(p, r, 1 if big else 0)
			Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 4), 8 if big else 5, 150.0 + 90.0 * m, -PI * 0.5, 1.8, OCHRE_DARK, 3.0, 0.6, p.y + 4.0)
			Parts.burst(tree, Parts.DUST, p, 4 if big else 2, 55.0, -PI * 0.5, 2.6, OCHRE, 12.0, 0.55)
			Cam.kick_in(tree, 4.0 if big else 2.0)
		6:
			# Segunda pisada: cratera mais larga e anel de poeira em volta (sem luz: com a poeira, a
			# luz de chão lavava a tela). O tremor fica entre a pisada comum (2) e a grande (4) para não
			# estourar a tela quando segue a grande.
			var s := r * 1.15
			Fx.spawn(tree, Fx.F_QUAKE, p, Vector2(s * 2.6, s * 1.9), 1.25, 0.95)
			_stomp_wave_fx(p, r, 2)
			for k in 6:
				var a := float(k) * TAU / 6.0 + 0.5
				Parts.burst(tree, Parts.DUST, p + Vector2(cos(a), sin(a) * 0.5) * r * 0.6, 1, 60.0, a, 0.5, OCHRE, 11.0, 0.55)
			Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 4), 9, 230.0, -PI * 0.5, 2.0, OCHRE_DARK, 3.0, 0.65, p.y + 4.0)
			Cam.kick_in(tree, 3.0)
		ZONE_TWIN:
			FightFx.twin_burst(tree, p, r)
		_:
			Cam.kick_in(tree, 1.0)


func _decoy_birth_fx(i: int) -> void:
	Fx.spawn(get_tree(), Fx.F_LURE, at[i], Vector2.ONE * (width[i] * 2.3 + 8.0), 0.9)
	Parts.burst(get_tree(), Parts.DUST, at[i], 3, 40.0, -PI * 0.5, 3.0, Color(0.93, 0.9, 0.82), 9.0, 0.45)


func _decoy_pop_fx(i: int) -> void:
	var p := at[i]
	var tree := get_tree()
	Fx.spawn(tree, Fx.F_DOLL_POP, p - Vector2(0, 14), Vector2.ONE * (reach[i] * 2.0 + 24.0), 0.55)
	Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 16), 7, 170.0, -PI * 0.5, 2.6, STRAW, 2.0, 0.7, p.y + 4.0)
	Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 16), 3, 140.0, -PI * 0.5, 2.6, BURLAP, 3.0, 0.7, p.y + 4.0)
	Parts.burst(tree, Parts.DUST, p - Vector2(0, 10), 4, 60.0, -PI * 0.5, 3.0, Color(0.93, 0.9, 0.82), 12.0, 0.5)
	Cam.kick_in(tree, 1.6)
	if _num(slot[i], "boomStun", 0.0) > 0.0:
		# Evoluído: o estouro atordoa; anel amarelo com estrelas girando e luz de paralisia.
		Fx.spawn(tree, Fx.NE_STUN, p - Vector2(0, 14), Vector2.ONE * (reach[i] * 2.0 + 24.0), 0.65)
		Fx.spawn(tree, Fx.L_FLASH, p - Vector2(0, 14), Vector2.ONE * (reach[i] * 1.6), 0.25, Fx.LIGHT_PARALYSIS)


## Fantasmas, línguas e bonecos vivos: uma camada só (um MultiMesh com o shader das formas), escrita
## a partir dos arrays de jogo a cada tique. Sem nó por fantasma (CLAUDE.md 1.2).
func _make_actor_layer() -> void:
	_actor_buf.resize(ACTOR_CAP * ACTOR_FLOATS)
	_actor_mm = MultiMesh.new()
	_actor_mm.transform_format = MultiMesh.TRANSFORM_2D
	_actor_mm.use_custom_data = true
	_actor_mm.mesh = Fx.quad_mesh()
	_actor_mm.instance_count = ACTOR_CAP
	_actor_mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	_actor_node = MultiMeshInstance2D.new()
	_actor_node.multimesh = _actor_mm
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/fx_forms.gdshader") as Shader
	_actor_node.material = material
	add_child(_actor_node)
	# Aquecimento: uma instância de tamanho zero nos primeiros quadros (o shader compila no carregamento).
	RenderingServer.multimesh_set_buffer(_actor_mm.get_rid(), _actor_buf)
	_actor_mm.visible_instance_count = 1


func _make_vine_layer() -> void:
	_vine_buf.resize(VINE_CAP * ACTOR_FLOATS)
	_vine_mm = MultiMesh.new()
	_vine_mm.transform_format = MultiMesh.TRANSFORM_2D
	_vine_mm.use_custom_data = true
	_vine_mm.mesh = Fx.quad_mesh()
	_vine_mm.instance_count = VINE_CAP
	_vine_mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	_vine_node = MultiMeshInstance2D.new()
	_vine_node.multimesh = _vine_mm
	_vine_node.z_as_relative = false
	_vine_node.z_index = 3
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/fx_grass.gdshader") as Shader
	_vine_node.material = material
	add_child(_vine_node)


## Dois cipós por chicote: saem dos lados do bulbo e varrem de ±vine_spread até a mira com a curva da regra
## (k = 1 − (1 − u/vine_close)³); depois do encontro encolhem até o ponto de foco (puxão) e recolhem.
func _draw_vines(delta: float) -> void:
	var n := 0
	var up := false
	var e: Dictionary = Balance.evo
	for i in count:
		if kind[i] != VINE or n + 2 > VINE_CAP:
			continue
		if _vine_mm == null:
			_make_vine_layer()
		var u := clampf(age[i] / life[i], 0.0, 1.0)
		var close := float(e["vine_close"])
		var until := float(e["vine_pull_until"])
		var spread := float(e["vine_spread"])
		var focus := float(e["vine_focus"])
		var t := clampf(u / close, 0.0, 1.0)
		var k := 1.0 - pow(1.0 - t, 3.0)
		var rate := 3.0 * (1.0 - t) * (1.0 - t) if u < close else 0.0
		var r := reach[i]
		var length := r * minf(1.0, u / 0.08)
		if u >= close and u < until:
			length = lerpf(r, r * focus, (u - close) / maxf(until - close, 0.001))
		elif u >= until:
			length = lerpf(r * focus, 0.0, (u - until) / maxf(1.0 - until, 0.001))
		var crack := clampf(1.0 - absf(u - close) / 0.07, 0.0, 1.0)
		var aim := pull[i]
		var dir := Vector2.from_angle(aim)
		var side_axis := Vector2(-dir.y, dir.x)
		up = up or dir.y < -0.35
		for side: float in [-1.0, 1.0]:
			var swing := aim + side * spread * (1.0 - k)
			var root_ := at[i] + Vector2(dir.x, dir.y * 0.85) * VINE_FRONT + Vector2(side_axis.x, side_axis.y * 0.5) * side * VINE_SIDE
			var tip := at[i] + Vector2.from_angle(swing) * maxf(length, 4.0)
			var span := root_.distance_to(tip)
			var w := maxf(width[i] * 2.4, 44.0)
			var mid := (root_ + tip) * 0.5 - Vector2(0, LIFT * 0.5)
			var o := n * ACTOR_FLOATS
			var rot := (tip - root_).angle()
			var c := cos(rot)
			var s := sin(rot)
			var sx := (span + 8.0) / Fx.QUAD_PX
			var sy := w / Fx.QUAD_PX
			_vine_buf[o] = c * sx
			_vine_buf[o + 1] = -s * sy
			_vine_buf[o + 2] = 0.0
			_vine_buf[o + 3] = mid.x
			_vine_buf[o + 4] = s * sx
			_vine_buf[o + 5] = c * sy
			_vine_buf[o + 6] = 0.0
			_vine_buf[o + 7] = mid.y
			_vine_buf[o + 8] = side * minf(rate * 0.8, 1.0) * (1.0 if span > 6.0 else 0.0)
			_vine_buf[o + 9] = fmod(float(firing[i]) * 0.618034 + (0.5 if side > 0.0 else 0.0), 1.0)
			_vine_buf[o + 10] = crack
			_vine_buf[o + 11] = 9.0
			n += 1
			if u < close:
				_vine_leaf_t -= delta
				if _vine_leaf_t <= 0.0:
					_vine_leaf_t = 0.05
					Parts.burst(get_tree(), Parts.LEAF, tip - Vector2(0, LIFT * 0.5), 1, 40.0, swing + PI * 0.5 * side, 1.0, LEAF, 5.0, 0.6)
	if _vine_mm == null or (n == 0 and _vine_n == 0):
		return
	_vine_node.z_index = -1 if up else 3
	RenderingServer.multimesh_set_buffer(_vine_mm.get_rid(), _vine_buf)
	_vine_mm.visible_instance_count = n
	_vine_node.visible = n > 0
	_vine_n = n


func _put_actor(n: int, pos: Vector2, size: Vector2, rot: float, x: float, y: float, z: float, mode: float) -> void:
	var o := n * ACTOR_FLOATS
	var sx := size.x / Fx.QUAD_PX
	var sy := size.y / Fx.QUAD_PX
	var c := cos(rot)
	var s := sin(rot)
	_actor_buf[o] = c * sx
	_actor_buf[o + 1] = -s * sy
	_actor_buf[o + 2] = 0.0
	_actor_buf[o + 3] = pos.x
	_actor_buf[o + 4] = s * sx
	_actor_buf[o + 5] = c * sy
	_actor_buf[o + 6] = 0.0
	_actor_buf[o + 7] = pos.y
	_actor_buf[o + 8] = x
	_actor_buf[o + 9] = y
	_actor_buf[o + 10] = z
	_actor_buf[o + 11] = mode


func _draw_actors(delta: float) -> void:
	if _actor_mm == null:
		return
	if _actor_warm > 0:
		_actor_warm -= 1
		if _actor_warm > 0:
			return
	var n := 0
	for i in count:
		if n >= ACTOR_CAP - 1:
			break
		if kind[i] == GHOST:
			n = _ghost_actor(i, n, delta)
		elif kind[i] == DECOY:
			_vis[i] = move_toward(_vis[i], 1.0 if Combat.nearest_ref(at[i], reach[i]) != Combat.NONE else 0.0, delta * 6.0)
			_put_actor(n, at[i] - Vector2(0, ACTOR_FLOOR), DOLL_QUAD, 0.0, age[i], life[i] - age[i], _vis[i], 12.0)
			n += 1
	if n == 0 and _actor_n == 0:
		_actor_mm.visible_instance_count = 0
		_actor_node.visible = false
		return
	RenderingServer.multimesh_set_buffer(_actor_mm.get_rid(), _actor_buf)
	_actor_mm.visible_instance_count = n
	_actor_node.visible = n > 0
	_actor_n = n


## Um fantasma (e a língua, se estiver lambendo). Olha para o alvo; sem alvo, para onde anda.
func _ghost_actor(i: int, n: int, delta: float) -> int:
	var tgt := firing[i]
	var has := tgt != Combat.NONE and Combat.is_alive(tgt)
	if has:
		var dx := Combat.pos(tgt).x - at[i].x
		if absf(dx) > 3.0:
			_vis[i] = signf(dx)
	elif absf(ghost_vel[i].x) > 10.0:
		_vis[i] = signf(ghost_vel[i].x)
	var face := -1.0 if _vis[i] < 0.0 else 1.0
	var app := 1.0
	if age[i] < GHOST_RISE:
		app = age[i] / GHOST_RISE
	var left := life[i] - age[i]
	if left < GHOST_FADE:
		app = 2.0 - maxf(left, 0.0) / GHOST_FADE
	var lash := float(Balance.shapes["ghost_lash"])
	var mouth := 0.0
	if width[i] >= 0.0:
		mouth = sin(clampf(width[i] / lash, 0.0, 1.0) * PI)
	var phase := fix_aim[i] / TAU
	var bob := sin(_clock_fx * 3.2 + fix_aim[i]) * GHOST_BOB if app >= 1.0 else 0.0
	# Fantasmas que rondam o mesmo alvo param no mesmo ponto: o desenho se afasta um pouco (só visual).
	var spot := at[i] + Vector2(cos(fix_aim[i]) * GHOST_SPREAD, sin(fix_aim[i]) * GHOST_SPREAD * 0.5)
	_put_actor(n, spot - Vector2(0, GHOST_FLOOR - bob), GHOST_QUAD, 0.0, app, phase, face * (1.0 + mouth), 10.0)
	n += 1
	if width[i] >= 0.0 and has and n < ACTOR_CAP:
		var mouth_at := spot + Vector2(face * 3.0, -GHOST_BODY + bob + 2.0)
		var to := Combat.pos(tgt) - Vector2(0, LIFT)
		var d := mouth_at.distance_to(to)
		_put_actor(n, (mouth_at + to) * 0.5, Vector2(d + 8.0, 12.0), (to - mouth_at).angle(), width[i] / lash, 0.0, 0.0, 11.0)
		n += 1
		var hit_at := float(Balance.shapes["ghost_lash_hit"])
		if width[i] >= hit_at and width[i] - delta < hit_at:
			Parts.burst(get_tree(), Parts.SPARK, to, 3, 70.0, -PI * 0.5, 2.6, ECTO, 2.0, 0.3, to.y + LIFT + 4.0)
	return n


# ---------------------------------------------------------------- visual das regras de Normal

## Desenho das regras de Normal (base que faltava e evoluções), com shaders/fx_normal_evo.gdshader nas camadas NE_* do
## FireFx. O que segue quem lançou e muda a cada tique (carga da Explosão, anel do pulso, casco do Giro Rápido) vai numa
## camada viva deste sistema: o sistema de um companheiro tem o próprio `_player`, então segue o companheiro.
const LIVE_CAP := 8
const NE_PULSE_PAD := 14.0 ## fx_normal_evo.gdshader PULSE_PAD
const WINDUP_QUAD := 120.0
const SHELL_TAIL := 0.3 ## vfx-normal.js shellSpin: o casco dura os giros + 0,3 s
const SHELL_FADE := 0.1
const LAP_GLOW := 0.3 ## s de brilho do casco ao ganhar uma volta
const POP_CAP := 6 ## estouros pequenos da reação em cadeia desenhados por tique
const RAGE := Color(1.0, 0.32, 0.26)
const BOOM_COST := Color("ff9a3d") ## a mesma cor do custo de vida do Tambor (charmander.gd pay_buff_cost)
const PRISM_COLS: Array[Color] = [Color(1.0, 0.35, 0.4), Color(0.55, 1.0, 0.45), Color(0.45, 0.6, 1.0)]

var _live_ne: LiveLayer
var _live_shell: LiveLayer
var _shell_tail := 0.0
var _shell_tail_r := 0.0
var _pops_left := POP_CAP
var _prism_due := false
var _giga_now := false


## Um MultiMesh escrito do zero a cada tique (até `cap` quads), com o quad de ±32 px do FireFx.
class LiveLayer:
	var mm: MultiMesh
	var node: MultiMeshInstance2D
	var buf := PackedFloat32Array()
	var cap := 0
	var n := 0
	var shown := 0

	func _init(parent: Node, shader: String, c: int, z: int) -> void:
		cap = c
		buf.resize(c * 12)
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_custom_data = true
		mm.mesh = Fx.quad_mesh()
		mm.instance_count = c
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
		node = MultiMeshInstance2D.new()
		node.multimesh = mm
		node.z_as_relative = false
		node.z_index = z
		var material := ShaderMaterial.new()
		material.shader = load(shader) as Shader
		node.material = material
		node.visible = false
		parent.add_child(node)

	func put(pos: Vector2, size: Vector2, x: float, y: float, z: float, mode: float) -> void:
		if n >= cap:
			return
		var o := n * 12
		buf[o] = size.x / Fx.QUAD_PX
		buf[o + 1] = 0.0
		buf[o + 2] = 0.0
		buf[o + 3] = pos.x
		buf[o + 4] = 0.0
		buf[o + 5] = size.y / Fx.QUAD_PX
		buf[o + 6] = 0.0
		buf[o + 7] = pos.y
		buf[o + 8] = x
		buf[o + 9] = y
		buf[o + 10] = z
		buf[o + 11] = mode
		n += 1

	## Como `put`, com o quad girado em `rot` (rad).
	func put_rot(pos: Vector2, size: Vector2, rot: float, x: float, y: float, z: float, mode: float) -> void:
		if n >= cap:
			return
		var o := n * 12
		var c := cos(rot)
		var s := sin(rot)
		var sx := size.x / Fx.QUAD_PX
		var sy := size.y / Fx.QUAD_PX
		buf[o] = c * sx
		buf[o + 1] = -s * sy
		buf[o + 2] = 0.0
		buf[o + 3] = pos.x
		buf[o + 4] = s * sx
		buf[o + 5] = c * sy
		buf[o + 6] = 0.0
		buf[o + 7] = pos.y
		buf[o + 8] = x
		buf[o + 9] = y
		buf[o + 10] = z
		buf[o + 11] = mode
		n += 1

	func flush() -> void:
		if n == 0 and shown == 0:
			return
		if n > 0:
			RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)
		mm.visible_instance_count = n
		node.visible = n > 0
		shown = n
		n = 0


## Carga da Explosão no corpo, anel do pulso que acerta e casco do Giro Rápido, a partir do estado dos golpes.
func _draw_live(delta: float) -> void:
	if _shell_tail > 0.0:
		_shell_tail -= delta
	if _player == null or not is_instance_valid(_player):
		return
	var host := _player.global_position
	for k in _pend_n:
		if _pend_kind[k] == PEND_BOOM:
			var total := maxf(_num(int(_pend_par[k]), "windup", 0.35), 0.01)
			_ne_layer().put(host - Vector2(0, LIFT + 2.0), Vector2.ONE * WINDUP_QUAD, clampf(1.0 - _pend_t[k] / total, 0.0, 1.0), 0.37, 0.0, 21.0)
	for i in count:
		if kind[i] == PULSE and _type(slot[i]) == "normal":
			var side := (maxf(width[i], 2.0) + NE_PULSE_PAD) * 2.0
			_ne_layer().put(at[i] - Vector2(0, LIFT * 0.5), Vector2(side, side), age[i] / life[i], 0.61, 0.0, 22.0)
		elif kind[i] == SPIN and _id(slot[i]) == "rapid-spin":
			var side := (fix_aim[i] + NORMAL_SHELL_PAD) * 2.0
			_shell_layer().put(host - Vector2(0, 6), Vector2(side, side), 0.5, 0.3, _vis[i], 4.0)
			_vis[i] = maxf(0.0, _vis[i] - delta / LAP_GLOW)
	if _shell_tail > 0.0:
		var side := (_shell_tail_r + NORMAL_SHELL_PAD) * 2.0
		var u := 0.5 if _shell_tail > SHELL_FADE else 0.85 + 0.15 * (1.0 - _shell_tail / SHELL_FADE)
		_shell_layer().put(host - Vector2(0, 6), Vector2(side, side), u, 0.3, 0.0, 4.0)
	_draw_live_t6(delta)
	_draw_live_fly(delta)
	_draw_webs()
	_draw_earth()
	_draw_rock()
	_draw_dragon()
	_draw_fairy()
	_draw_steel()
	_draw_ghost()
	_draw_ice()
	if _live_ne:
		_live_ne.flush()
	if _live_shell:
		_live_shell.flush()
	if _live_t6_ground:
		_live_t6_ground.flush()
	if _live_t6_air:
		_live_t6_air.flush()


func _ne_layer() -> LiveLayer:
	if _live_ne == null:
		_live_ne = LiveLayer.new(self, "res://shaders/fx_normal_evo.gdshader", LIVE_CAP, 4)
	return _live_ne


func _shell_layer() -> LiveLayer:
	if _live_shell == null:
		_live_shell = LiveLayer.new(self, "res://shaders/fx_normal.gdshader", LIVE_CAP, 3)
	return _live_shell


# ---------------------------------------------------------------- visual das regras de Psíquico e Veneno

## Desenho das evoluções de Psíquico e Veneno (shaders/fx_psy_venom_evo.gdshader, camadas PE_*/VE_* do FireFx). O que
## muda a cada tique ou segue quem lançou fica em duas camadas vivas deste sistema (o companheiro tem o próprio): no
## chão, o corte residual do Corte Psíquico (um quad por ponto, que vive o mesmo que o ponto) e a sucção da Sala
## Invertida evoluída; no ar, os orbes do Poder Guardado (um quad por orbe: o estourado some e se refaz à vista).
const T6_GROUND_CAP := 96 ## pontos do corte residual (trail_cap 70 por golpe) e salas
const T6_AIR_CAP := 32 ## orbes
const CUT_SCAR_H := 18.0 ## px de altura do quad do corte residual
const CUT_SCAR_OVER := 1.6 ## o trecho cobre 1,6 passo do caminho: os vizinhos se fundem numa fenda só
const ZONE_FADE := 0.3 ## s em que a sucção aparece e some
const ORB_QUAD := 6.0 ## lado do quad do orbe, em raios do orbe (halo e cauda)
const ORB_REGROW := 0.4 ## s finais da espera em que o orbe estourado se refaz à vista
const GAS_FX_GAP := 0.06 ## s entre duas nuvens de gás desenhadas (muitas poças secando juntas)
const MOAT_RING_UV := 0.7 ## fx_psy_venom_evo.gdshader, modo 21: raio da muralha em meios-lados do quad
const LOOP_FX_PX := 64.0
const DESV_FX_PX := 84.0
var _live_t6_ground: LiveLayer
var _live_t6_air: LiveLayer
var _gas_fx_t := -1.0
var _no_back := PackedFloat32Array() ## nenhum orbe estourado (sem alocar a cada tique)


func _draw_live_t6(delta: float) -> void:
	for i in count:
		match kind[i]:
			CUT:
				var side := Vector2(width[i] * CUT_SCAR_OVER + 10.0, CUT_SCAR_H)
				var grain := fposmod(at[i].x * 0.013 + at[i].y * 0.007, 1.0)
				_t6_ground().put_rot(at[i] - Vector2(0, LIFT * 0.5), side, _vis[i], age[i] / life[i], grain, 0.0, 3.0)
			ZONE:
				var every_ := _num(slot[i], "beatEvery", 0.0)
				if every_ > 0.0 or _num(slot[i], "zonePull", 0.0) > 0.0:
					var charge := 1.0 - clampf(width[i] / every_, 0.0, 1.0) if every_ > 0.0 else 0.0
					var shown := clampf(minf(age[i], life[i] - age[i]) / ZONE_FADE, 0.0, 1.0)
					var r := reach[i]
					_t6_ground().put(at[i], Vector2(r * 2.0 + 4.0, r * 2.0 / 1.6 + 4.0), fmod(age[i], 100.0), charge, shown, 10.0)
			ORBIT:
				if _type(slot[i]) == "psychic":
					_draw_orbs(i, delta)


## Orbes do Poder Guardado no ângulo da lógica (_orbit_step). `_vis` = orbes extras do Poder Armazenado + força extra
## (0..1, na parte fracionária). O orbe estourado não aparece; nos últimos ORB_REGROW s a luz se junta e ele volta com
## um brilho.
func _draw_orbs(i: int, delta: float) -> void:
	var host := _player.global_position - Vector2(0, LIFT)
	var n := firing[i]
	var extras := int(_vis[i])
	var boost := _vis[i] - float(extras)
	var s := slot[i]
	var back: PackedFloat32Array = _orb_back[s] if _orb_back.has(s) else _no_back
	var side := Vector2.ONE * width[i] * ORB_QUAD
	var turn := PI * 0.5 if pull[i] >= 0.0 else -PI * 0.5
	for o in n:
		var a := age[i] * pull[i] + float(o) / float(n) * TAU
		var spot := host + Vector2(cos(a), sin(a)) * reach[i]
		var regrow := 1.0
		if o < back.size():
			var left := back[o] - _clock_fx
			if left > ORB_REGROW:
				continue
			if left > 0.0:
				regrow = 1.0 - left / ORB_REGROW
			elif left > -delta:
				Fx.spawn(get_tree(), Fx.PE_ORB_BORN, spot, Vector2.ONE * width[i] * 5.0, 0.3)
		var extra := 2.0 if o >= n - extras else 0.0
		_t6_air().put_rot(spot, side, a + turn, fmod(_clock_fx, 100.0), boost, regrow + extra, 12.0)


func _t6_ground() -> LiveLayer:
	if _live_t6_ground == null:
		_live_t6_ground = LiveLayer.new(self, "res://shaders/fx_psy_venom_evo.gdshader", T6_GROUND_CAP, -2)
	return _live_t6_ground


func _t6_air() -> LiveLayer:
	if _live_t6_air == null:
		_live_t6_air = LiveLayer.new(self, "res://shaders/fx_psy_venom_evo.gdshader", T6_AIR_CAP, 4)
	return _live_t6_air


## Derribo evoluído: onda de choque no chão, golpe de ar para a frente, poeira e detritos.
func _shock_fx(center: Vector2, r: float) -> void:
	var tree := get_tree()
	var dir := center - _player.global_position
	dir = dir.normalized() if dir.length_squared() > 1.0 else Vector2.RIGHT
	Fx.spawn(tree, Fx.NE_WAVE, center, Vector2(r * 2.0 + 16.0, r + 8.0), 0.45)
	Fx.spawn(tree, Fx.NE_PUNCH, center - dir * r * 0.2 - Vector2(0, LIFT * 0.6), Vector2(r * 2.2, r * 2.0), 0.3, 0.0, dir.angle())
	Fx.spawn(tree, Fx.L_GROUND, center, Vector2(r * 2.2, r), 0.3, Fx.LIGHT_WARM)
	for k in 6:
		var a := float(k) * TAU / 6.0
		Parts.burst(tree, Parts.DUST, center + Vector2(cos(a), sin(a) * 0.45) * r * 0.5, 1, 80.0, a, 0.4, DUST, 11.0, 0.5)
	Parts.burst(tree, Parts.DEBRIS, center - Vector2(0, 4), 6, 160.0, -PI * 0.5, 2.2, DEBRIS, 2.0, 0.6, center.y + 5.0)
	Cam.kick_in(tree, 2.5)


## Gigaimpacto: a Revancha se solta do corpo (as veias somem neste quadro, com o spend_grit).
func _rage_fx() -> void:
	var tree := get_tree()
	var body := _player.global_position - Vector2(0, 16)
	Fx.spawn(tree, Fx.NE_RAGE, body, Vector2(100, 112), 0.55)
	Fx.spawn(tree, Fx.L_FLASH, body, Vector2(70, 70), 0.25, Fx.LIGHT_WARM)
	Parts.burst(tree, Parts.EMBER, body, 12, 130.0, -PI * 0.5, 2.6, RAGE, 2.0, 0.55)


## Gigaimpacto na queda: raios de impacto em volta, onda vermelha no chão, luz forte e brasas.
func _giga_land_fx(at_: Vector2, r: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.NE_IMPACT, at_ - Vector2(0, LIFT), Vector2.ONE * r * 2.5, 0.55)
	Fx.spawn(tree, Fx.NE_WAVE, at_, Vector2(r * 2.4, r * 1.2), 0.6, 1.0)
	Fx.spawn(tree, Fx.L_FLASH, at_ - Vector2(0, LIFT), Vector2.ONE * r * 2.2, 0.3, Fx.LIGHT_WARM)
	Fx.spawn(tree, Fx.L_GROUND, at_, Vector2(r * 2.4, r * 1.1), 0.45, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.EMBER, at_ - Vector2(0, 10), 12, 170.0, 0.0, TAU, RAGE, 2.0, 0.5)
	Cam.kick_in(tree, 4.0)


## Superdente: arcadas fecham no alvo e o pedaço de vida arrancado voa (maior quanto maior a fração tirada).
func _bite_fx(spot: Vector2, body_r: float, frac: float, second: bool) -> void:
	var tree := get_tree()
	var at_ := spot - Vector2(0, LIFT)
	var side := maxf(60.0, body_r * 3.6 + 26.0)
	Fx.spawn(tree, Fx.NE_FANG, at_, Vector2(side, side), 0.42, 1.0 if second else 0.0)
	var k := clampf(sqrt(frac / 0.25), 0.3, 1.0)
	var away := 1.0 if second else -1.0
	var land := at_ + Vector2(away * (20.0 + 12.0 * k), 12.0)
	var bar := 14.0 + 14.0 * k
	Fx.spawn(tree, Fx.NE_CHUNK, at_ - Vector2(0, 12), Vector2(bar, bar * 0.5), 0.6, 0.0, 0.0, land - Vector2(0, 12), 18.0 + 8.0 * k, 0.11)
	Fx.spawn(tree, Fx.L_FLASH, at_, Vector2(48, 48), 0.16, Fx.LIGHT_WHITE, 0.0, null, 0.0, 0.1)


## Explosão: o custo de vida aparece como número, como o do Tambor.
func _boom_cost_fx(lost: float) -> void:
	if lost < 0.5:
		return
	DamageNumbers.emit(get_tree(), _player.global_position + Vector2(-6.0, -44.0), "-%d" % roundi(lost), 14, BOOM_COST, true)


## Explosão: clarão, bola de fogo que vira fumaça, chão queimado, luz e detritos (o anel que acerta é o da camada viva).
func _boom_fx(s: int) -> void:
	var tree := get_tree()
	var o := _player.global_position
	var r := _rad(s, 100.0)
	Fx.spawn(tree, Fx.NE_BOOM, o - Vector2(0, LIFT), Vector2.ONE * r * 1.3, 0.9)
	Fx.spawn(tree, Fx.NE_SCAR, o, Vector2(r * 1.2, r * 0.6), 3.0)
	Fx.spawn(tree, Fx.L_FLASH, o - Vector2(0, LIFT), Vector2.ONE * r * 2.0, 0.35, Fx.LIGHT_HYPER)
	Fx.spawn(tree, Fx.L_GROUND, o, Vector2(r * 2.0, r * 0.9), 0.5, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.DEBRIS, o - Vector2(0, 6), 12, 240.0, -PI * 0.5, 2.6, DEBRIS, 2.0, 0.8, o.y + 6.0)
	Parts.burst(tree, Parts.EMBER, o - Vector2(0, LIFT), 12, 200.0, 0.0, TAU, HYPER, 2.0, 0.6)
	for k in 8:
		var a := float(k) * TAU / 8.0
		Parts.burst(tree, Parts.DUST, o + Vector2(cos(a), sin(a) * 0.45) * 14.0, 1, 150.0, a, 0.3, DUST, 14.0, 0.7)


## Hiper-raio evoluído: na ponta do raio desenhado, um clarão de prisma e três raios coloridos que abrem.
func _prism_fx(end: Vector2, a: float, w: float) -> void:
	_prism_due = false
	var tree := get_tree()
	var e: Dictionary = Balance.evo
	var length := float(e["prism_len"])
	var wide := maxf(float(e["prism_min_width"]), w * float(e["prism_width"]))
	for k in 3:
		var ak := a + float(k - 1) * float(e["prism_angle"])
		var dir := Vector2.from_angle(ak)
		Fx.spawn(tree, Fx.NE_PRISM, end + dir * length * 0.5, Vector2(length + 8.0, wide * 2.6), 0.42, float(k), ak, null, 0.0, 0.03)
		Parts.burst(tree, Parts.SPARK, end + dir * length, 2, 90.0, ak, 0.8, PRISM_COLS[k], 2.0, 0.3)
	Fx.spawn(tree, Fx.NE_SPLIT, end, Vector2(76, 76), 0.36)
	Fx.spawn(tree, Fx.L_FLASH, end, Vector2(84, 84), 0.22, Fx.LIGHT_WHITE)


## Giro Rápido evoluído ganhou uma volta: redemoinho de poeira no pé, o casco acende e o giro do corpo continua.
func _lap_fx(i: int) -> void:
	var tree := get_tree()
	var o := _player.global_position
	var side := (fix_aim[i] + NORMAL_SHELL_PAD) * 2.0 + 24.0
	Fx.spawn(tree, Fx.NE_LAP, o, Vector2(side, side * 0.5), 0.45, reach[i])
	Fx.spawn(tree, Fx.L_FLASH, o - Vector2(0, 6), Vector2(52, 52), 0.18, Fx.LIGHT_WHITE)
	for k in 3:
		var a := pull[i] + float(k) * TAU / 3.0
		Parts.burst(tree, Parts.DUST, o + Vector2(cos(a), sin(a) * 0.45) * fix_aim[i] * 0.7, 1, 120.0, a + PI * 0.5, 0.3, DUST, 9.0, 0.45)
	_vis[i] = 1.0
	_pose(PoseKind.SPIN, Vector2.ZERO, float(firing[i]) * every[i] + 0.1)


# ---------------------------------------------------------------- visual dos golpes Voadores (plano golpes-voador, T5)

## Desenho dos golpes Voadores (shaders/fx_flying.gdshader): o que é curto vai nas camadas FL_* do FireFx; o que segue a
## lógica a cada tique (redemoinhos da Rajada, muro de vento, funil do Furacão) fica em duas camadas vivas deste sistema
## (o companheiro tem o próprio), e o ar que treme num nó só do mundo (WindHaze). Nada aqui muda estado de jogo nem
## sorteia nas RNG de gameplay; o arremesso do Furacão só ergue o desenho (Combat.lift_to, lido só pelo HordeRender).
const WindHaze := preload("res://scripts/wind_haze.gd")
const FLY_AIR_CAP := 24 ## redemoinhos da Rajada (até ~6), funis (2 + extras) e o muro
const FLY_GROUND_CAP := 8
const SKY := Color(0.81, 0.91, 1.0) ## fiapos de vento (paleta Voador, #cfe8ff)
const BRAVE_BLUE := Color(0.36, 0.62, 1.0)
const TORNADO_W := 4.0 ## redemoinho da Rajada: largura e altura do quad, em raios do orbe
const TORNADO_H := 5.6
const TORNADO_REGROW := 0.4 ## s finais da espera em que o redemoinho solto se refaz à vista
const FUNNEL_UP := 1.5 ## fx_flying.gdshader FUNNEL_UP: altura do funil em raios
const FUNNEL_FADE := 0.3 ## s em que o ar que treme do funil aparece e some
const FUNNEL_DUST_EVERY := 0.08 ## s entre dois grãos de poeira levantados na borda do funil
const TOSS_COLUMN := 110.0 ## fx_flying.gdshader TOSS_COLUMN
const TOSS_CAP := 48 ## inimigos da horda erguidos ao mesmo tempo no fim do Furacão (por sistema)
const TOSS_UP := 30.0 ## px que o desenho sobe no arremesso
const PUFF_CAP := 8 ## tiros desfeitos desenhados por Remoinho
const WALL_PUFFS := 2 ## e por tique do muro de vento
const WALL_FADE_IN := 0.2
const WALL_FADE_OUT := 0.4
const FINISH_FX_CAP := 3 ## golpes finais desenhados por investida do Pássaro Bravo
const RESET_LIFT := 46.0 ## a seta da recarga fica acima da cabeça
const ACE_CUT_DELAY := 0.05
var _live_fly_air: LiveLayer
var _live_fly_ground: LiveLayer
var _ace_at := Vector2.ZERO
var _toss_ref := PackedInt32Array()
var _toss_t := PackedFloat32Array()
var _toss_life := PackedFloat32Array()
var _toss_n := 0


## Ataque de Asa: a asa varre o arco (cada batida para um lado), solta penugem e fiapos.
func _wing_fx(origin: Vector2, aim: float, r: float, arc: float, step: int) -> void:
	var tree := get_tree()
	var body := origin - Vector2(0, LIFT)
	var sweep := 1.0 if step % 2 == 0 else -1.0
	var dir := Vector2.from_angle(aim)
	Fx.spawn(tree, Fx.FL_WING, body, Vector2.ONE * (r * 2.0 + 16.0), 0.3, minf(arc, TAU) * sweep, aim)
	Parts.burst(tree, Parts.FEATHER, body + dir * r * 0.55, 2, 70.0, aim, 1.6, SKY, 7.0, 0.9)
	Parts.burst(tree, Parts.SPARK, body + dir * r * 0.5, 3, 170.0, aim + sweep * 0.8, 0.8, SKY, 2.0, 0.2)
	_pose(PoseKind.LUNGE, dir * 6.0, 0.16)


## Investidas Voadoras: Ás dos Ares = túnel de vento e linhas de velocidade, com o corte marcado no crítico; Pássaro
## Bravo = rastro largo de fogo azul, clarão e estouro da aura na chegada.
func _fly_dash_fx(s: int, from: Vector2, to: Vector2, w: float, crit_first: bool) -> void:
	var tree := get_tree()
	var d := to - from
	var length := d.length()
	var aim := d.angle() if length > 0.5 else float(_player.get("aim"))
	var mid := (from + to) * 0.5
	var brave := _num(s, "windup", 0.0) > 0.0
	if length > 8.0 and _player.has_method("afterimage"):
		_player.call("afterimage", from, to, 3 if brave else 4)
	Parts.burst(tree, Parts.DUST, from, 3, 60.0, aim + PI, 1.2, DUST, 10.0, 0.45)
	if brave:
		Fx.spawn(tree, Fx.FL_BRAVE, mid - Vector2(0, LIFT), Vector2(length + 40.0, w + 16.0), 0.42, 0.0, aim)
		Fx.spawn(tree, Fx.FL_G_DASH, mid, Vector2(length + 16.0, w + 8.0), 1.4, 1.0, aim)
		Fx.spawn(tree, Fx.FL_AURA, to - Vector2(0, LIFT), Vector2(96, 96), 0.35, 1.0)
		Fx.spawn(tree, Fx.L_FLASH, to - Vector2(0, LIFT), Vector2(90, 90), 0.25, Fx.LIGHT_PARALYSIS)
		for k in 4:
			var at_ := from + d * ((float(k) + 0.5) / 4.0) - Vector2(0, LIFT)
			Parts.burst(tree, Parts.EMBER, at_, 2, 70.0, -PI * 0.5, 1.8, BRAVE_BLUE, 2.0, 0.5)
		Parts.burst(tree, Parts.FEATHER, to - Vector2(0, LIFT), 2, 90.0, aim + PI, 1.6, SKY, 7.0, 0.9)
		Cam.kick_in(tree, 5.0)
		return
	Fx.spawn(tree, Fx.FL_DASH, mid - Vector2(0, LIFT), Vector2(length + 24.0, w + 8.0), 0.28, w, aim)
	Fx.spawn(tree, Fx.FL_G_DASH, mid, Vector2(length + 16.0, w * 0.8), 0.6, 0.0, aim)
	Parts.burst(tree, Parts.SPARK, to - Vector2(0, LIFT), 4, 150.0, aim, 1.2, SKY, 2.0, 0.22)
	if crit_first:
		# O primeiro cruzado leva o crítico garantido: corte diagonal com estrela dourada e clarão, logo depois do
		# rastro (ACE_CUT_DELAY), para não sumir dentro dele.
		Fx.spawn(tree, Fx.FL_ACE, _ace_at - Vector2(0, LIFT), Vector2(104, 104), 0.45, 1.0, aim + 0.6, null, 0.0, ACE_CUT_DELAY)
		Fx.spawn(tree, Fx.L_FLASH, _ace_at - Vector2(0, LIFT), Vector2(64, 64), 0.16, Fx.LIGHT_WARM, 0.0, null, 0.0, ACE_CUT_DELAY + 0.04)
		Cam.kick_in(tree, 2.5)


## Ás dos Ares evoluído: o Pokémon gira no ar antes de se lançar de novo.
func _spin_fx(dur: float) -> void:
	var body := _player.global_position - Vector2(0, LIFT)
	Fx.spawn(get_tree(), Fx.FL_SPIN, body, Vector2(76, 76), dur + 0.08)
	Parts.burst(get_tree(), Parts.FEATHER, body, 2, 80.0, 0.0, TAU, SKY, 6.0, 0.8)
	_pose(PoseKind.SPIN, Vector2.ZERO, dur + 0.04)


## Pássaro Bravo parado: chamas azuis sobem do corpo, o vento é sugado para ele e a luz cresce até a investida.
func _brace_fx(windup: float) -> void:
	var tree := get_tree()
	var body := _player.global_position - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.FL_AURA, body, Vector2(108, 108), windup + 0.04, 0.0)
	if _player.is_in_group("player"):
		# A luz que cresce segue o jogador (FireFx.FOLLOWS); o companheiro fica só com a aura.
		Fx.spawn(tree, Fx.L_HOLD, body, Vector2(84, 84), windup, Fx.LIGHT_PARALYSIS)
	_pose(PoseKind.RECOIL, -Vector2.from_angle(float(_player.get("aim"))) * 5.0, windup)


## Recuo do Pássaro Bravo: o corpo tranca para trás e solta brasas azuis (o número azul continua).
func _recoil_fx() -> void:
	var body := _player.global_position - Vector2(0, LIFT)
	Parts.burst(get_tree(), Parts.EMBER, body, 6, 90.0, -PI * 0.5, 2.6, BRAVE_BLUE, 2.0, 0.45)
	_pose(PoseKind.RECOIL, -Vector2.from_angle(float(_player.get("aim"))) * 10.0, 0.3)


## Execução do Pássaro Bravo: estrela de fogo azul, anel de choque e penas que voam do remate.
func _finish_fx(spot: Vector2) -> void:
	var tree := get_tree()
	var at_ := spot - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.FL_FINISH, at_, Vector2(100, 100), 0.5)
	Fx.spawn(tree, Fx.L_FLASH, at_, Vector2(100, 100), 0.25, Fx.LIGHT_PARALYSIS)
	Parts.burst(tree, Parts.FEATHER, at_, 3, 120.0, -PI * 0.5, 2.6, SKY, 7.0, 1.0)
	Cam.kick_in(tree, 3.0)


## Pássaro Bravo evoluído: a recarga caiu (seta circular discreta sobre a cabeça).
func _reset_fx() -> void:
	Fx.spawn(get_tree(), Fx.FL_RESET, _player.global_position - Vector2(0, RESET_LIFT), Vector2(36, 36), 0.7)


## Remoinho: braços de vento em espiral abrem até o raio, o chão é varrido, folhas e fiapos saem girando.
func _gale_fx(origin: Vector2, r: float) -> void:
	var tree := get_tree()
	var side := r * 2.0 + 24.0
	Fx.spawn(tree, Fx.FL_WHIRL, origin - Vector2(0, LIFT * 0.5), Vector2(side, side), 0.5)
	Fx.spawn(tree, Fx.FL_G_WHIRL, origin, Vector2(side, side / 1.6), 0.7)
	for k in 6:
		var a := float(k) * TAU / 6.0 + _clock_fx * 3.0
		var at_ := origin + Vector2(cos(a), sin(a)) * r * 0.45 - Vector2(0, LIFT)
		Parts.burst(tree, Parts.SPARK, at_, 1, 240.0, a + 0.7, 0.3, SKY, 2.0, 0.3)
		Parts.burst(tree, Parts.DUST, origin + Vector2(cos(a), sin(a) * 0.45) * r * 0.5, 1, 110.0, a + 0.5, 0.4, DUST, 9.0, 0.45)
	Parts.burst(tree, Parts.LEAF, origin - Vector2(0, LIFT), 3, 200.0, _clock_fx * 5.0, TAU, LEAF, 6.0, 0.8)
	Cam.kick_in(tree, 1.5)


## Tiros inimigos desfeitos pelo último Combat.clear_shots (EnemyShots.cleared): um sopro em até `cap` deles.
func _cleared_fx(cap: int) -> void:
	var h := Combat.horde()
	if h == null or h.shots == null:
		return
	var n := h.shots.cleared_n
	if n <= 0:
		return
	var step := maxi(1, ceili(float(n) / float(cap)))
	var k := 0
	while k < n:
		Fx.spawn(get_tree(), Fx.FL_PUFF, h.shots.cleared[k], Vector2(24, 24), 0.3, 0.0)
		k += step


## Fim do Furacão: coluna de vento que sobe do olho, anel de poeira e clarão.
func _toss_fx(center: Vector2, r: float) -> void:
	var tree := get_tree()
	var hq := TOSS_COLUMN + 30.0 + r * 0.9
	Fx.spawn(tree, Fx.FL_TOSS, center - Vector2(0, hq * 0.5 - r * 0.45), Vector2(r * 2.0 + 16.0, hq), 0.6)
	Fx.spawn(tree, Fx.FL_G_TOSS, center, Vector2(r * 2.4, r * 2.4 / 1.8), 0.5)
	Fx.spawn(tree, Fx.L_FLASH, center - Vector2(0, LIFT * 2.0), Vector2.ONE * r * 1.6, 0.22, Fx.LIGHT_WHITE)
	for k in 8:
		var a := float(k) * TAU / 8.0
		Parts.burst(tree, Parts.DUST, center + Vector2(cos(a), sin(a) * 0.45) * r * 0.6, 1, 90.0, a, 0.4, DUST, 11.0, 0.55)
	Parts.burst(tree, Parts.LEAF, center - Vector2(0, LIFT), 4, 260.0, -PI * 0.5, 1.2, LEAF, 6.0, 1.2)
	Cam.kick_in(tree, 3.0)


## Guarda um inimigo da horda lançado para o alto (só o desenho; nós e chefes não sobem).
func _toss_add(ref: int, secs: float) -> void:
	if ref < 0 or secs <= 0.0:
		return
	if _toss_ref.is_empty():
		_toss_ref.resize(TOSS_CAP)
		_toss_t.resize(TOSS_CAP)
		_toss_life.resize(TOSS_CAP)
	if _toss_n >= TOSS_CAP:
		return
	_toss_ref[_toss_n] = ref
	_toss_t[_toss_n] = 0.0
	_toss_life[_toss_n] = secs
	_toss_n += 1


## Arco do arremesso no tempo do atordoamento: sobe rápido, cai, e levanta poeira ao pousar.
func _toss_tick(delta: float) -> void:
	var k := _toss_n - 1
	while k >= 0:
		_toss_t[k] += delta
		var u := _toss_t[k] / _toss_life[k]
		var ref := _toss_ref[k]
		if u >= 1.0 or not Combat.is_alive(ref):
			Combat.lift_to(ref, 0.0)
			if Combat.is_alive(ref):
				Parts.burst(get_tree(), Parts.DUST, Combat.pos(ref), 1, 40.0, -PI * 0.5, 2.4, DUST, 9.0, 0.4)
			var last := _toss_n - 1
			_toss_ref[k] = _toss_ref[last]
			_toss_t[k] = _toss_t[last]
			_toss_life[k] = _toss_life[last]
			_toss_n = last
		else:
			Combat.lift_to(ref, TOSS_UP * sin(PI * sqrt(u)))
		k -= 1


## Camadas vivas dos Voadores, a partir do estado da lógica neste tique.
func _draw_live_fly(delta: float) -> void:
	if _toss_n > 0:
		_toss_tick(delta)
	for i in count:
		match kind[i]:
			ORBIT:
				if _type(slot[i]) == "flying":
					_draw_tornados(i)
			WIND:
				_draw_wall(i)
			VORTEX:
				if _type(slot[i]) == "flying":
					_draw_funnel(i, delta)
	if _live_fly_air:
		_live_fly_air.flush()
	if _live_fly_ground:
		_live_fly_ground.flush()


## Redemoinhos da Rajada em pé, no ponto de cada orbe da lógica (raio que respira); o que saiu volta crescendo.
func _draw_tornados(i: int) -> void:
	var s := slot[i]
	var n := firing[i]
	var host := _player.global_position
	var rad := orbit_radius(i)
	var base := age[i] * pull[i]
	var back: PackedFloat32Array = _orb_back[s] if _orb_back.has(s) else _no_back
	var side := Vector2(width[i] * TORNADO_W, width[i] * TORNADO_H)
	var lift_ := side.y * 0.5 - 4.0
	for o in n:
		var grown := 1.0
		if o < back.size():
			var left := back[o] - _clock_fx
			if left > TORNADO_REGROW:
				continue
			if left > 0.0:
				grown = 1.0 - left / TORNADO_REGROW
		var a := base + float(o) / float(n) * TAU
		var spot := host + Vector2(cos(a), sin(a)) * rad
		_fly_air().put(spot - Vector2(0, lift_), side, fmod(_clock_fx, 100.0), float(o) * 0.37, grown, 30.0)


## Muro de vento: correntes de ar em volta do dono, com o ar tremendo na faixa.
func _draw_wall(i: int) -> void:
	var outer := reach[i] + width[i]
	var shown := clampf(minf(age[i] / WALL_FADE_IN, (life[i] - age[i]) / WALL_FADE_OUT), 0.0, 1.0)
	var side := (outer + 12.0) * 2.0
	var c := at[i] - Vector2(0, LIFT * 0.5)
	_fly_air().put(c, Vector2(side, side), fmod(_clock_fx, 100.0), shown, width[i], 31.0)
	WindHaze.put(get_tree(), c, Vector2(side, side), fmod(_clock_fx, 100.0), shown, 1.0, (outer - width[i] * 0.5) / (side * 0.5))


## Furacão: funil no ar, espiral no chão, ar tremendo no corpo do funil e poeira levantada na borda.
func _draw_funnel(i: int, delta: float) -> void:
	var r := reach[i]
	var lf := clampf(age[i] / life[i], 0.0, 1.0)
	var c := at[i]
	var hq := r * (0.7 + FUNNEL_UP) + 8.0
	var clock := fmod(_clock_fx, 100.0)
	_fly_air().put(c - Vector2(0, hq * 0.5 - r * 0.35), Vector2(r * 2.0, hq), clock, lf, _vis[i], 32.0)
	_fly_ground().put(c, Vector2(r * 2.8, r * 2.8 / 1.7), clock, lf, _vis[i], 33.0)
	var shown := clampf(minf(age[i], life[i] - age[i]) / FUNNEL_FADE, 0.0, 1.0)
	WindHaze.put(get_tree(), c - Vector2(0, r * FUNNEL_UP * 0.5), Vector2(r * 1.8, r * (FUNNEL_UP + 0.6)), clock, shown, 0.0, 0.0)
	var t := age[i]
	if floorf(t / FUNNEL_DUST_EVERY) != floorf((t - delta) / FUNNEL_DUST_EVERY):
		var a := t * 7.0 + _vis[i] * TAU
		var rim := c + Vector2(cos(a), sin(a) * 0.6) * r
		var tang := Vector2(-sin(a), cos(a) * 0.6)
		Parts.burst(get_tree(), Parts.DUST, rim, 1, 70.0, tang.angle(), 0.4, DUST, 9.0, 0.5)
		if int(t / FUNNEL_DUST_EVERY) % 3 == 0:
			Parts.burst(get_tree(), Parts.LEAF, rim - Vector2(0, LIFT), 1, 120.0, -PI * 0.5 + (0.6 if cos(a) > 0.0 else -0.6), 0.4, LEAF, 5.0, 0.9)


func _fly_air() -> LiveLayer:
	if _live_fly_air == null:
		_live_fly_air = LiveLayer.new(self, "res://shaders/fx_flying.gdshader", FLY_AIR_CAP, 4)
	return _live_fly_air


func _fly_ground() -> LiveLayer:
	if _live_fly_ground == null:
		_live_fly_ground = LiveLayer.new(self, "res://shaders/fx_flying.gdshader", FLY_GROUND_CAP, -2)
	return _live_fly_ground


# ---------------------------------------------------------------- visual dos golpes de Inseto (plano golpes-inseto, T4)

## Golpes de Inseto (shaders/fx_bug.gdshader): o que é curto vai nas camadas BG_* do FireFx (e F_GUST/F_STAB, do Vento
## Prateado e da Agulha Dupla); as teias, que seguem a lógica a cada tique, numa camada viva. Cada desenho usa os números
## do acerto: raio e arco da Picada, faixa do chifre, raio do Zumbido, largura e distância da investida, raio do estouro.
## As evoluções são só números; o desenho delas muda pelo campo "evolved" do golpe.
const VENOM := Color(0.776, 0.91, 0.416) ## #c6e86a, a cor do número repartido (Infestation.COLOR)
const BITE_PAD := 10.0 ## fx_bug.gdshader, modo 0: quad = 2 × (raio + 10)
const HORN_PAD_X := 12.0 ## modo 1: quad = (comprimento + 24) × 2 × (meia largura + 8)
const HORN_PAD_Y := 8.0
const BUZZ_PAD := 10.0 ## modo 2: quad = 2 × (raio + 10)
const UTURN_H := 2.6 ## modo 5: altura do quad em larguras da investida
const WEB_PAD := 6.0 ## modo 30: quad = 2 × (raio do estouro + 6)
const WEB_POP_PAD := 10.0 ## modo 6: quad = 2 × (raio do estouro + 10)
const WEB_CAP := 48 ## teias vivas desenhadas (até 4 + 2n por golpe; folga para companheiros)
var _live_bug_ground: LiveLayer


func _evolved(s: int) -> bool:
	return bool(_moves[s].get("evolved", false))


## Picada: mandíbulas que abrem e fecham num estalo no arco do golpe; em 360°, três pares em volta; evoluída, quatro
## pares e o corte em X da Tesoura X.
func _jaws_fx(s: int, origin: Vector2, aim: float, r: float, half: float) -> void:
	var tree := get_tree()
	var evo := _evolved(s)
	var at_ := origin - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.BG_BITE, at_, Vector2.ONE * (r + BITE_PAD) * 2.0, 0.34 if evo else 0.3, half + (10.0 if evo else 0.0), aim)
	Parts.burst(tree, Parts.SPARK, at_ + Vector2.from_angle(aim) * r * 0.95, 3, 100.0, aim, 1.4, VENOM, 2.0, 0.25, origin.y + 4.0)
	if evo:
		Cam.kick_in(tree, 1.0)
	_pose(PoseKind.LUNGE, Vector2.from_angle(aim) * 3.0, 0.1)


## Megachifre: o chifre investe dentro de uma bainha do tamanho exato da faixa que acerta (horn_metrics), e o chão
## fica marcado com a mesma faixa.
func _horn_fx(mouth: Vector2, dir: Vector2, aim: float, length: float, base: float, taper: float) -> void:
	var tree := get_tree()
	var mid := mouth + dir * length * 0.5
	var quad := Vector2(length + HORN_PAD_X * 2.0, (base + HORN_PAD_Y) * 2.0)
	Fx.spawn(tree, Fx.BG_HORN, mid - Vector2(0, LIFT), quad, 0.42, taper, aim)
	Fx.spawn(tree, Fx.BG_G_HORN, mid, quad, 0.9, taper, aim)
	var tip := mouth + dir * length
	Parts.burst(tree, Parts.DEBRIS, tip - Vector2(0, 4), 4, 140.0, aim, 1.2, OCHRE_DARK, 2.0, 0.45, tip.y + 4.0)
	Parts.burst(tree, Parts.DUST, mouth + dir * length * 0.3, 2, 40.0, aim + PI, 1.0, DUST, 9.0, 0.5)
	Cam.kick_in(tree, 1.2)
	_pose(PoseKind.LUNGE, dir * 6.0, 0.16)


## Zumbido: ondas sonoras que vibram até a borda do alcance; evoluído, um enxame dá voltas dentro dele.
func _buzz_fx(s: int, origin: Vector2, r: float) -> void:
	Fx.spawn(get_tree(), Fx.BG_BUZZ, origin - Vector2(0, 4), Vector2.ONE * (r + BUZZ_PAD) * 2.0, 0.42, 1.0 if _evolved(s) else 0.0)


## Ida e Volta: rastro na faixa da investida (largura do acerto), batidas de asa no caminho e a curva da volta na
## chegada; marcas de arrasto no chão. Evoluída: mais longa (a regra) e com duas fitas trançadas (só o desenho).
func _uturn_fx(s: int, from: Vector2, aim: float, length: float, w: float) -> void:
	var tree := get_tree()
	var evo := _evolved(s)
	var dir := Vector2.from_angle(aim)
	var mid := from + dir * length * 0.5
	var quad := Vector2(length + w * 2.0, w * UTURN_H)
	Fx.spawn(tree, Fx.BG_UTURN, mid - Vector2(0, LIFT), quad, 0.42 if evo else 0.36, 1.0 if evo else 0.0, aim)
	Fx.spawn(tree, Fx.BG_G_UTURN, mid, quad, 0.8, 0.0, aim)
	var to := from + dir * length
	Parts.burst(tree, Parts.DUST, from, 2, 50.0, aim + PI, 1.2, DUST, 8.0, 0.45)
	Parts.burst(tree, Parts.SPARK, to - Vector2(0, LIFT), 3, 120.0, aim + PI, 1.6, VENOM, 2.0, 0.25, to.y + 4.0)


## Teia que estoura (pisada ou no fim do prazo, mais fraca): os fios arrebentam até o raio do estouro.
func _web_pop_fx(i: int, trig: bool) -> void:
	var tree := get_tree()
	var evo := _vis[i] > 0.5
	Fx.spawn(tree, Fx.BG_WEB_POP, at[i], Vector2.ONE * (reach[i] + WEB_POP_PAD) * 2.0, 0.5, (0.0 if trig else 1.0) + (2.0 if evo else 0.0))
	if trig:
		Parts.burst(tree, Parts.SPARK, at[i] - Vector2(0, 6), 4 if evo else 3, 120.0, -PI * 0.5, TAU, BUG_PALE, 2.0, 0.3, at[i].y + 2.0)


## Teias vivas no chão, a partir do estado das minas: tecendo, armadas e se desfazendo no fim do prazo. O último anel é
## o raio do estouro. A semente vem do lugar (estável na troca com o último).
func _draw_webs() -> void:
	for i in count:
		if kind[i] != MINE or _type(slot[i]) != "bug":
			continue
		var p := at[i]
		_bug_ground().put(p, Vector2.ONE * (reach[i] + WEB_PAD) * 2.0, age[i], fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0),
			maxf(0.0, life[i] - age[i]) + (100.0 if _vis[i] > 0.5 else 0.0), 30.0)
	if _live_bug_ground:
		_live_bug_ground.flush()


func _bug_ground() -> LiveLayer:
	if _live_bug_ground == null:
		_live_bug_ground = LiveLayer.new(self, "res://shaders/fx_bug.gdshader", WEB_CAP, -1)
	return _live_bug_ground


# ---------------------------------------------------------------- visual dos golpes de Terra (plano golpes-terra, T5)

## Golpes de Terra (shaders/fx_earth.gdshader): o que é curto vai nas camadas GR_* do FireFx; o que segue a lógica a cada
## tique (poço da Tumba de Areia, Espinhos armados, estacas caindo das Mil Flechas e a broca) fica em duas camadas vivas
## deste sistema (o companheiro tem as próprias). Os terrenos são do TerrainFx. Nada aqui muda estado de jogo nem sorteia
## nas RNG de gameplay; cada anel no chão é desenhado no raio que acerta. As evoluções mudam o desenho pelo campo
## "evolved" do golpe (ou pela regra que só a evolução tem).
const TerrainFx := preload("res://scripts/terrain_fx.gd")
const EARTH_GROUND_CAP := 48 ## poços (até 4 + extras) e sombras das estacas (até ~20)
const EARTH_AIR_CAP := 64 ## Espinhos (até 4 + 2n por golpe), estacas caindo e a broca
const GROUND_FLAT := 0.8 ## TerrainFx.FLAT: o chão achatado da perspectiva
const ARROW_FALL_H := 110.0 ## fx_earth.gdshader FALL_H
const ARROW_QUAD := Vector2(30.0, ARROW_FALL_H + 50.0) ## modo 42: chão 10 px acima da base
const SPIKE_QUAD := Vector2(36, 44) ## modo 41: chão 8 px acima da base
const STAKE_QUAD := Vector2(32, 64) ## modo 14: chão 10 px acima da base
const PIT_PAD := 8.0 ## modo 40: quad = 2 × (raio + 8)
const QUAKE_PAD := 10.0 ## modo 0: quad = 2 × (raio + 10)
const CRATER_PAD := 8.0 ## modo 1: quad = 2 × (raio + 8)
const BURST_PAD := 16.0 ## modo 10: quad = 2 × (raio + 16)
const CLUB_PAD := 14.0 ## modo 12: quad = 2 × (raio + 14)
const DRILL_OPEN := 0.08 ## a broca abre e fecha em 0,08 / 0,1 s
const DRILL_CLOSE := 0.1
const EA_DIRT := Color(0.48, 0.32, 0.19)
const EA_SAND := Color(0.86, 0.73, 0.45)
const EA_ROCK := Color(0.52, 0.49, 0.44)
const EA_BONE := Color(0.91, 0.87, 0.77)
const EA_EMBER := Color(1.0, 0.6, 0.25)
var _live_earth_ground: LiveLayer
var _live_earth_air: LiveLayer


## Quad de chão achatado de raio `r` com folga `pad` (o shader desfaz o achatamento para medir o raio).
static func _flat(r: float, pad: float) -> Vector2:
	return Vector2(r + pad, (r + pad) * GROUND_FLAT) * 2.0


## Clava de Osso: o osso varre o arco do golpe (cada martelada da evoluída para um lado) e levanta poeira.
func _club_fx(s: int, origin: Vector2, aim: float, r: float, arc: float, step: int) -> void:
	var tree := get_tree()
	var evo := _evolved(s)
	var sweep := 1.0 if step % 2 == 0 else -1.0
	var dir := Vector2.from_angle(aim)
	Fx.spawn(tree, Fx.GR_CLUB, origin - Vector2(0, LIFT), Vector2.ONE * (r + CLUB_PAD) * 2.0, 0.36,
		(minf(arc, TAU) + (10.0 if evo else 0.0)) * sweep, aim)
	Parts.burst(tree, Parts.DUST, origin + dir * r * 0.6, 2, 60.0, aim + sweep * 1.2, 0.6, EA_SAND, 9.0, 0.45)
	_pose(PoseKind.LUNGE, dir * 6.0, 0.14)


## Estalo sísmico na ponta da Clava: o chão racha até o raio do estalo, pedras e tremor; evoluída, em brasa.
func _tip_fx(s: int, at_: Vector2, r: float, step: int) -> void:
	var tree := get_tree()
	var evo := _evolved(s)
	var hit := 0.06 ## o osso chega à ponta do arco um pouco depois do golpe
	Fx.spawn(tree, Fx.GR_CRATER, at_, _flat(r, CRATER_PAD), 0.7, 30.6 if evo else 0.5, 0.0, null, 0.0, hit)
	Fx.spawn(tree, Fx.GR_BURST, at_ - Vector2(0, 4), Vector2.ONE * (r * 0.6 + BURST_PAD) * 2.0, 0.5, 10.6 if evo else 0.4, 0.0, null, 0.0, hit)
	Parts.burst(tree, Parts.DEBRIS, at_ - Vector2(0, 4), 5, 150.0, -PI * 0.5, 2.0, EA_ROCK, 2.0, 0.55, at_.y + 4.0)
	Parts.burst(tree, Parts.DUST, at_, 3, 45.0, -PI * 0.5, 2.6, EA_SAND, 11.0, 0.5)
	if evo and step > 0:
		Parts.burst(tree, Parts.SPARK, at_ - Vector2(0, 6), 5, 140.0, -PI * 0.5, 2.4, EA_EMBER, 2.0, 0.3, at_.y + 4.0)
	Cam.kick_in(tree, 2.2 if evo else 1.6)


## Tremor: pulso = anel de poeira até o raio; Sacudida = dois anéis, rachaduras e cratera, mais poeira e tremor de
## câmera; evoluída, as rachaduras acendem (os estilhaços são tiros, ShotSystem).
func _bulldoze_fx(s: int, origin: Vector2, r: float, big: bool) -> void:
	var tree := get_tree()
	var evo := _evolved(s)
	var par := (2.0 if evo else 1.0) if big else 0.0
	Fx.spawn(tree, Fx.GR_PULSE, origin, _flat(r, QUAKE_PAD), 0.6 if big else 0.42, par)
	var n := 8 if big else 4
	for k in n:
		var a := float(k) * TAU / float(n) + _clock_fx * 1.7
		Parts.burst(tree, Parts.DUST, origin + Vector2(cos(a), sin(a) * GROUND_FLAT) * r * 0.9, 1, 40.0 if big else 25.0, a, 0.5, EA_SAND,
			10.0 if big else 8.0, 0.5)
	if big:
		Parts.burst(tree, Parts.DEBRIS, origin - Vector2(0, 4), 8, 190.0, -PI * 0.5, 2.6, EA_DIRT, 2.0, 0.6, origin.y + 6.0)
		if evo:
			Fx.spawn(tree, Fx.L_GROUND, origin, Vector2(r * 1.6, r * 0.8), 0.35, Fx.LIGHT_WARM)
		Cam.kick_in(tree, 3.5)
	else:
		Cam.kick_in(tree, 0.5)


## Espinho que estoura: cratera e chão rachado até o raio do estouro, pedras que voam; pela cadeia, a rachadura vem acesa.
func _spike_pop_fx(i: int, trig: bool) -> void:
	var tree := get_tree()
	var p := at[i]
	var r := reach[i]
	var chained := tick[i] > -1.0
	var force := 0.8 if trig else 0.4
	Fx.spawn(tree, Fx.GR_CRATER, p, _flat(r, CRATER_PAD), 0.6, force + (30.0 if chained else 0.0))
	Fx.spawn(tree, Fx.GR_BURST, p - Vector2(0, 6), Vector2.ONE * (r * 0.6 + BURST_PAD) * 2.0, 0.55, 10.0 + force)
	Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 6), 4 if trig else 2, 170.0, -PI * 0.5, 2.2, EA_ROCK, 2.0, 0.55, p.y + 4.0)
	if chained:
		Parts.burst(tree, Parts.SPARK, p - Vector2(0, 6), 3, 120.0, -PI * 0.5, 2.4, EA_EMBER, 2.0, 0.3, p.y + 4.0)
	Cam.kick_in(tree, 1.4 if trig else 0.5)


## Espinhos evoluídos: no instante em que o pavio acende, a rachadura corre do que estourou até o próximo.
func _chain_link_fx(from: Vector2, to: Vector2, fuse: float) -> void:
	var d := to - from
	var length := d.length()
	if length < 2.0:
		return
	var life_ := fuse + 0.45
	Fx.spawn(get_tree(), Fx.GR_LINK, (from + to) * 0.5, Vector2(length + 16.0, 16.0), life_, fuse / life_, d.angle())


## Tumba de Areia abre: a areia espirra do chão onde o poço nasce.
func _tomb_open_fx(spot: Vector2, r: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.GR_BURST, spot - Vector2(0, 4), Vector2.ONE * (r * 0.5 + BURST_PAD) * 2.0, 0.5, 20.3)
	for k in 6:
		var a := float(k) * TAU / 6.0 + spot.x * 0.01
		Parts.burst(tree, Parts.DUST, spot + Vector2(cos(a), sin(a) * GROUND_FLAT) * r * 0.7, 1, 40.0, a, 0.5, EA_SAND, 10.0, 0.5)


## Tumba de Areia fecha: o poço desaba.
func _tomb_collapse_fx(i: int) -> void:
	TerrainFx.collapse_fx(get_tree(), at[i], reach[i])


## Campo de Areia: a areia brota do chão no lugar da zona (a zona em si é o terreno).
func _field_fx(spot: Vector2, r: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.GR_BURST, spot - Vector2(0, 4), Vector2.ONE * (r * 0.45 + BURST_PAD) * 2.0, 0.55, 20.2)
	for k in 8:
		var a := float(k) * TAU / 8.0 + spot.y * 0.01
		Parts.burst(tree, Parts.DUST, spot + Vector2(cos(a), sin(a) * GROUND_FLAT) * r * 0.8, 1, 30.0, a + PI * 0.5, 0.5, EA_SAND, 11.0, 0.6)


## Cavar: a terra espirra onde o Pokémon mergulha, o sulco e o montinho correm até a saída (o corpo some pelo `hide_t`).
func _dig_in_fx(origin: Vector2, dest: Vector2, delay: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.GR_BURST, origin - Vector2(0, 4), Vector2.ONE * (18.0 + BURST_PAD) * 2.0, 0.4, 0.3)
	Parts.burst(tree, Parts.DEBRIS, origin - Vector2(0, 4), 6, 130.0, -PI * 0.5, 2.2, EA_DIRT, 2.0, 0.5, origin.y + 4.0)
	Parts.burst(tree, Parts.DUST, origin, 3, 40.0, -PI * 0.5, 2.6, EA_SAND, 10.0, 0.45)
	var d := dest - origin
	var length := d.length()
	if length > 4.0:
		var keep := 0.9 ## o sulco fica depois que o montinho chega
		Fx.spawn(tree, Fx.GR_FURROW, (origin + dest) * 0.5, Vector2(length + 16.0, 22.0), delay + keep, delay / (delay + keep), d.angle())
	Fx.spawn(tree, Fx.GR_MOUND, origin, Vector2(40, 30), delay, 0.0, 0.0, dest)


## Estouro do Cavar (`emerge`: a saída; senão a entrada da evoluída): cratera até o raio do acerto e terra para todo lado;
## a saída da evoluída ainda rompe o chão em pedras pontudas (as rochas que voam são tiros).
func _dig_blast_fx(s: int, center: Vector2, r: float, emerge: bool) -> void:
	var tree := get_tree()
	var force := 0.9 if emerge else 0.5
	Fx.spawn(tree, Fx.GR_CRATER, center, _flat(r, CRATER_PAD), 0.75, force)
	Fx.spawn(tree, Fx.GR_BURST, center - Vector2(0, 6), Vector2.ONE * (r * 0.8 + BURST_PAD) * 2.0, 0.6, force)
	Parts.burst(tree, Parts.DEBRIS, center - Vector2(0, 6), 10 if emerge else 5, 220.0, -PI * 0.5, 2.6, EA_DIRT, 3.0, 0.7, center.y + 6.0)
	for k in 6:
		var a := float(k) * TAU / 6.0
		Parts.burst(tree, Parts.DUST, center + Vector2(cos(a), sin(a) * GROUND_FLAT) * r * 0.5, 1, 90.0, a, 0.4, EA_SAND, 12.0, 0.55)
	if emerge and _evolved(s):
		Fx.spawn(tree, Fx.GR_ERUPT, center - Vector2(0, r * 0.5), Vector2(r * 1.6, r + 16.0), 0.7, 0.6)
	if not emerge:
		Cam.kick_in(tree, 1.5)


## Mil Flechas: a estaca crava no raio do acerto, racha o chão e levanta poeira; a base fica um instante e se desfaz (a
## evoluída fica cravada como terreno).
func _arrow_land_fx(i: int, linger: bool) -> void:
	var tree := get_tree()
	var p := at[i]
	var r := reach[i]
	Fx.spawn(tree, Fx.GR_CRATER, p, _flat(r, CRATER_PAD), 0.5, 0.5)
	if not linger:
		Fx.spawn(tree, Fx.GR_STAKE, p - Vector2(0, STAKE_QUAD.y * 0.5 - 10.0), STAKE_QUAD, 0.7)
	Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 4), 3, 130.0, -PI * 0.5, 2.0, EA_ROCK, 2.0, 0.45, p.y + 4.0)
	Parts.burst(tree, Parts.DUST, p, 2, 50.0, -PI * 0.5, 2.6, EA_SAND, 10.0, 0.45)
	Cam.kick_in(tree, 0.7)


## Corrida Perfurante, a cada tique: guarda onde a broca morde (o primeiro da linha, ou a ponta da faixa) e a rampa do
## dano nele (0..1), e solta faíscas e cascalho ali.
func _drill_fx(i: int, mouth: Vector2, dir: Vector2, length: float, got: int) -> void:
	var b: Dictionary = Balance.ground
	var tip := length
	var ramp := 0.0
	if got > 0:
		tip = clampf(_drill_along[0], 10.0, length)
		var first := _drill_best[0]
		for q in DRILL_MEM:
			if _drill_ref[q] == first:
				ramp = clampf(float(_drill_n[q] - 1) * float(b["drill_per"]) / (float(b["drill_max"]) - 1.0), 0.0, 1.0)
				break
		var at_ := mouth + dir * tip - Vector2(0, LIFT)
		var tree := get_tree()
		Parts.burst(tree, Parts.SPARK, at_, 1 + int(ramp * 2.0), 160.0, dir.angle() + PI, 1.8, EA_EMBER if ramp > 0.4 else EA_BONE, 2.0, 0.25,
			at_.y + LIFT + 4.0)
		Parts.burst(tree, Parts.DEBRIS, at_, 1, 120.0, dir.angle() + PI, 1.4, EA_ROCK, 2.0, 0.4, at_.y + LIFT + 4.0)
	_vis[i] = floorf(tip) + minf(ramp, 0.99)


## Corrida Perfurante evoluída: o estouro final em cada alvo, com a rachadura acesa até o raio do estouro.
func _drill_end_fx(center: Vector2, r: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.GR_CRATER, center, _flat(r, CRATER_PAD), 0.6, 30.8)
	Fx.spawn(tree, Fx.GR_BURST, center - Vector2(0, 6), Vector2.ONE * (r * 0.8 + BURST_PAD) * 2.0, 0.5, 10.8)
	Parts.burst(tree, Parts.SPARK, center - Vector2(0, 8), 5, 150.0, -PI * 0.5, 2.6, EA_EMBER, 2.0, 0.35, center.y + 4.0)
	Cam.kick_in(tree, 1.6)


## Birra: anel de poeira no raio da pisada (look 0 comum, 1 a terceira, 2 a segunda onda da evoluída, maior e com areia).
func _stomp_wave_fx(p: Vector2, r: float, look: int) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.GR_PULSE, p, _flat(r, QUAKE_PAD), 0.5, 0.0)
	if look > 0:
		Fx.spawn(tree, Fx.GR_BURST, p - Vector2(0, 6), Vector2.ONE * (r * 0.6 + BURST_PAD) * 2.0, 0.55, 0.8 if look == 1 else 20.6)
	if look == 2:
		Fx.spawn(tree, Fx.GR_COLUMN, p - Vector2(0, r * 0.4), Vector2(r + 16.0, r * 0.8 + 16.0), 0.6, 1.0)


## Camadas vivas de Terra, a partir do estado da lógica neste tique.
func _draw_earth() -> void:
	for i in count:
		match kind[i]:
			VORTEX:
				if _id(slot[i]) == "sand-tomb":
					var left := maxf(0.0, life[i] - age[i])
					_earth_ground().put(at[i], _flat(reach[i], PIT_PAD), age[i], _vis[i], left + (100.0 if _evolved(slot[i]) else 0.0), 40.0)
			MINE:
				if _type(slot[i]) == "ground":
					var p := at[i]
					var left := minf(maxf(0.0, life[i] - age[i]), 99.0)
					var code := left + (100.0 if tick[i] > -1.0 else 0.0) + (200.0 if _vis[i] > 0.5 else 0.0)
					_earth_air().put(p - Vector2(0, SPIKE_QUAD.y * 0.5 - 8.0), SPIKE_QUAD, age[i], fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0), code, 41.0)
			METEOR:
				if age[i] >= 0.0 and _type(slot[i]) == "ground":
					var p := at[i]
					var u := clampf(age[i] / life[i], 0.0, 1.0)
					var sd := fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0)
					_earth_ground().put(p, _flat(reach[i], 6.0), u, sd, 0.0, 43.0)
					_earth_air().put(p - Vector2(0, ARROW_QUAD.y * 0.5 - 10.0), ARROW_QUAD, u, sd, _vis[i], 42.0)
			JET:
				if _player and _num(slot[i], "ramp", 0.0) > 0.0:
					var aim := float(_player.get("aim"))
					var dir := Vector2.from_angle(aim)
					var mouth := _mouth(dir, JET_LEAD)
					var tip := maxf(8.0, floorf(_vis[i]))
					var ramp := _vis[i] - floorf(_vis[i])
					var shown := clampf(minf(age[i] / DRILL_OPEN, (life[i] - age[i]) / DRILL_CLOSE), 0.15, 1.0)
					_earth_air().put_rot(mouth + dir * tip * 0.5 - Vector2(0, LIFT), Vector2(tip + 16.0, width[i] + 20.0), aim,
						fmod(_clock_fx, 100.0), ramp, width[i] * shown, 44.0)
	if _live_earth_ground:
		_live_earth_ground.flush()
	if _live_earth_air:
		_live_earth_air.flush()


func _earth_ground() -> LiveLayer:
	if _live_earth_ground == null:
		_live_earth_ground = LiveLayer.new(self, "res://shaders/fx_earth.gdshader", EARTH_GROUND_CAP, -1)
	return _live_earth_ground


func _earth_air() -> LiveLayer:
	if _live_earth_air == null:
		_live_earth_air = LiveLayer.new(self, "res://shaders/fx_earth.gdshader", EARTH_AIR_CAP, 4)
	return _live_earth_air


# ---------------------------------------------------------------- visual de Pedra (plano golpes-pedra, T5)

const ROCK_GROUND_CAP := 32 ## sombras das rochas que caem (até 7 por Deslize, folga para companheiros)
const ROCK_AIR_CAP := 96 ## pedras furtivas (até 4 + 2n por golpe, filhas do Campo Rochoso), rochas em órbita, rochas caindo e a carga
const STONE_QUAD := Vector2(32, 44) ## fx_rock_type.gdshader modo 60: chão 8 px acima da base
const SLIDE_QUAD_H := 170.0 ## modo 62: a rocha cai de FALL_H (120) px; chão 10 px acima da base
const WRECK_CHARGE_QUAD := Vector2(96, 112) ## modo 64: o matacão se forma 50 px acima dos pés
const WRECK_CHARGE_LIFT := 44.0
var _live_rock_ground: LiveLayer
var _live_rock_air: LiveLayer


## Camadas vivas de Pedra, a partir do estado da lógica neste tique: pedras furtivas, rochas do Poder Ancestral (ou
## diamantes), rochas do Deslize caindo com a sombra e a carga da Detonação.
func _draw_rock() -> void:
	for i in count:
		match kind[i]:
			MINE:
				if _type(slot[i]) == "rock":
					var p := at[i]
					var left := minf(maxf(0.0, life[i] - age[i]), 99.0)
					_rock_air().put(p - Vector2(0, STONE_QUAD.y * 0.5 - 8.0), STONE_QUAD, age[i], fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0),
						left + (100.0 if firing[i] == -9 else 0.0), 60.0)
			METEOR:
				if age[i] >= 0.0 and _type(slot[i]) == "rock":
					var p := at[i]
					var u := clampf(age[i] / life[i], 0.0, 1.0)
					var sd := fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0)
					var rock_r := clampf(reach[i] * 0.3, 9.0, 16.0)
					_rock_ground().put(p, _flat(reach[i], 6.0), u, sd, 0.0, 63.0)
					_rock_air().put(p - Vector2(0, SLIDE_QUAD_H * 0.5 - 10.0), Vector2(rock_r * 2.0 + 12.0, SLIDE_QUAD_H), u, sd, 0.0, 62.0)
			ORBIT:
				if _id(slot[i]) == "ancient-power" and _player:
					var n := firing[i]
					var base := age[i] * pull[i]
					var rad := orbit_radius(i)
					var host := _player.global_position - Vector2(0, LIFT)
					var evo := 1.0 if _evolved(slot[i]) else 0.0
					for o in n:
						if orb_gone(slot[i], o):
							continue
						var a := base + float(o) / float(n) * TAU
						_rock_air().put(host + Vector2(cos(a), sin(a)) * rad, Vector2.ONE * width[i] * 4.0, fmod(_clock_fx, 100.0),
							float(o) * 0.37, evo, 61.0)
			CHARGE:
				if firing[i] == 0 and _player and _id(slot[i]) == "rock-wrecker":
					_rock_air().put(_player.global_position - Vector2(0, WRECK_CHARGE_LIFT), WRECK_CHARGE_QUAD, clampf(age[i] / life[i], 0.0, 1.0),
						0.3, 0.0, 64.0)
	if _live_rock_ground:
		_live_rock_ground.flush()
	if _live_rock_air:
		_live_rock_air.flush()


func _rock_ground() -> LiveLayer:
	if _live_rock_ground == null:
		_live_rock_ground = LiveLayer.new(self, "res://shaders/fx_rock_type.gdshader", ROCK_GROUND_CAP, -1)
	return _live_rock_ground


func _rock_air() -> LiveLayer:
	if _live_rock_air == null:
		_live_rock_air = LiveLayer.new(self, "res://shaders/fx_rock_type.gdshader", ROCK_AIR_CAP, 4)
	return _live_rock_air


# ---------------------------------------------------------------- visual de Dragão (plano golpes-dragao, T6)

const DRAGON_GROUND_CAP := 16 ## alvos do meteoro (1 a 3 por golpe, folga para companheiros)
const DRAGON_AIR_CAP := 64 ## brasas do Sopro (até 24 por golpe), meteoros caindo, fendas, aura do Enfado, Muda e cansaço
const EMBER_QUAD := Vector2(32, 44) ## fx_dragon_type.gdshader modo 60: chão 4 px acima da base
const DRACO_QUAD := Vector2(44, 170) ## modo 61: chão 10 px acima da base
const RIFT_QUAD_H := 56.0 ## modo 63
const OUTRAGE_QUAD := 96.0 ## modo 64
const SHED_QUAD := 56.0 ## modo 65
const TIRE_QUAD := Vector2(36, 30) ## modo 66
const TIRE_LIFT := 44.0 ## acima da cabeça
var _live_dragon_ground: LiveLayer
var _live_dragon_air: LiveLayer


## Camadas vivas de Dragão, a partir do estado da lógica neste tique: brasas do Sopro evoluído, meteoros caindo com o alvo,
## fendas abertas, a aura do Enfado durante a fúria e, no jogador, a Muda e o cansaço.
func _draw_dragon() -> void:
	for i in count:
		match kind[i]:
			EMBER:
				var p := at[i]
				_dragon_air().put(p - Vector2(0, EMBER_QUAD.y * 0.5 - 4.0), EMBER_QUAD, _clock_fx, fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0),
					clampf((life[i] - age[i]) / maxf(life[i], 0.01), 0.0, 1.0), 60.0)
			METEOR:
				if age[i] >= 0.0 and _type(slot[i]) == "dragon":
					var p := at[i]
					var u := clampf(age[i] / life[i], 0.0, 1.0)
					var sd := fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0)
					_dragon_ground().put(p, _flat(reach[i], 6.0), u, sd, _vis[i], 62.0)
					_dragon_air().put(p - Vector2(0, DRACO_QUAD.y * 0.5 - 10.0), DRACO_QUAD, u, sd, 0.0, 61.0)
			VORTEX:
				if width[i] > 0.0 and _type(slot[i]) == "dragon":
					_dragon_air().put_rot(at[i] - Vector2(0, 6), Vector2(width[i] * 2.0 + 24.0, RIFT_QUAD_H), fix_aim[i],
						clampf(age[i] / life[i], 0.0, 1.0), _vis[i], 0.0, 63.0)
			SPIN:
				if _id(slot[i]) == "outrage" and _player:
					var k := clampf(fix_aim[i] / maxf(1.0, _num(slot[i], "count", 8.0) - 1.0), 0.0, 1.0)
					_dragon_air().put(_player.global_position - Vector2(0, LIFT), Vector2.ONE * OUTRAGE_QUAD, _clock_fx, 0.43, k, 64.0)
	if _player:
		var shed_v: Variant = _player.get("shed_n")
		if shed_v != null and int(shed_v) > 0:
			_dragon_air().put(_player.global_position - Vector2(0, 14), Vector2.ONE * SHED_QUAD, _clock_fx, 0.2, float(int(shed_v)), 65.0)
		var tire_v: Variant = _player.get("tire_t")
		if tire_v != null and float(tire_v) > 0.0:
			_dragon_air().put(_player.global_position - Vector2(0, TIRE_LIFT), TIRE_QUAD, _clock_fx, 0.7, 0.0, 66.0)
	if _live_dragon_ground:
		_live_dragon_ground.flush()
	if _live_dragon_air:
		_live_dragon_air.flush()


func _dragon_ground() -> LiveLayer:
	if _live_dragon_ground == null:
		_live_dragon_ground = LiveLayer.new(self, "res://shaders/fx_dragon_type.gdshader", DRAGON_GROUND_CAP, -1)
	return _live_dragon_ground


func _dragon_air() -> LiveLayer:
	if _live_dragon_air == null:
		_live_dragon_air = LiveLayer.new(self, "res://shaders/fx_dragon_type.gdshader", DRAGON_AIR_CAP, 4)
	return _live_dragon_air


# ---------------------------------------------------------------- visual de Fada (plano golpes-fada, T6)

const FAIRY_GROUND_CAP := 40 ## fechaduras armadas (até ~15 por golpe), névoas (3) e alvos da lua; folga para companheiros
const FAIRY_AIR_CAP := 16 ## luas caindo
const MOON_QUAD := Vector2(56, 180) ## fx_fairy_type.gdshader modo 60: chão 10 px acima da base
const MIST_FADE_IN := 0.3 ## s em que a névoa aparece
const MIST_FADE_OUT := 0.5 ## e some
var _live_fairy_ground: LiveLayer
var _live_fairy_air: LiveLayer


## Camadas vivas de Fada, a partir do estado da lógica neste tique: a lua caindo com o alvo no chão, as fechaduras armadas (anel de
## fadas) e a Névoa Encantada (com o pulso de cada tique).
func _draw_fairy() -> void:
	for i in count:
		match kind[i]:
			METEOR:
				if age[i] >= 0.0 and _type(slot[i]) == "fairy":
					var p := at[i]
					var u := clampf(age[i] / life[i], 0.0, 1.0)
					var sd := fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0)
					_fairy_ground().put(p, _fairy_flat(reach[i]), u, sd, _vis[i], 61.0)
					_fairy_air().put(p - Vector2(0, MOON_QUAD.y * 0.5 - 10.0), MOON_QUAD, u, sd, 0.0, 60.0)
			MINE:
				if _type(slot[i]) == "fairy":
					var evo := _num(slot[i], "lockPull", 0.0) > 0.0
					var armed := clampf(age[i] / MINE_ARM, 0.0, 1.0)
					var sd := fposmod(at[i].x * 0.0137 + at[i].y * 0.0071, 1.0)
					_fairy_ground().put(at[i], _fairy_flat(reach[i] * (LOCK_PULL_R if evo else 1.0)), fmod(_clock_fx, 100.0), sd,
						armed + (10.0 if evo else 0.0), 62.0)
			ZONE:
				if _num(slot[i], "weakTick", 0.0) > 0.0:
					var shown := clampf(minf(age[i] / MIST_FADE_IN, (life[i] - age[i]) / MIST_FADE_OUT), 0.0, 1.0)
					var pulse := clampf(tick[i] / maxf(_num(slot[i], "every", 0.5), 0.01), 0.0, 1.0)
					var evo := _num(slot[i], "mistBurst", 0.0) > 0.0
					_fairy_ground().put(at[i], _fairy_flat(reach[i]), fmod(_clock_fx, 100.0), pulse, shown + (10.0 if evo else 0.0), 63.0)
	if _live_fairy_ground:
		_live_fairy_ground.flush()
	if _live_fairy_air:
		_live_fairy_air.flush()


## Quad de chão do fx_fairy_type.gdshader (FY_PAD 1,2, achatado 0,8).
func _fairy_flat(r: float) -> Vector2:
	return Vector2(r * FairyFx.PAD * 2.0, r * FairyFx.PAD * 2.0 * FairyFx.FLAT)


func _fairy_ground() -> LiveLayer:
	if _live_fairy_ground == null:
		_live_fairy_ground = LiveLayer.new(self, "res://shaders/fx_fairy_type.gdshader", FAIRY_GROUND_CAP, -1)
	return _live_fairy_ground


func _fairy_air() -> LiveLayer:
	if _live_fairy_air == null:
		_live_fairy_air = LiveLayer.new(self, "res://shaders/fx_fairy_type.gdshader", FAIRY_AIR_CAP, 4)
	return _live_fairy_air


# ---------------------------------------------------------------- visual de Aço (plano golpes-aco, T6)

const STEEL_GROUND_CAP := 48 ## estrepes armados (até ~10 por golpe), miras do punho, trilhos e canteiros; folga para companheiros
const STEEL_AIR_CAP := 16 ## punhos caindo e bombas grudadas
const FIST_QUAD := Vector2(56, 180) ## fx_steel_type.gdshader modo 60: chão 10 px acima da base
const STEEL_FADE_IN := 0.2 ## s em que o canteiro aparece
const STEEL_FADE_OUT := 0.35 ## e some
var _live_steel_ground: LiveLayer
var _live_steel_air: LiveLayer


## Camadas vivas de Aço, a partir do estado da lógica neste tique: o punho caindo com a mira no chão, os estrepes armados, o trilho do
## Canhão evoluído, o canteiro dos Espinhos evoluídos e a Bomba Ímã grudada.
func _draw_steel() -> void:
	for i in count:
		match kind[i]:
			METEOR:
				if age[i] >= 0.0 and _type(slot[i]) == "steel":
					var p := at[i]
					var u := clampf(age[i] / life[i], 0.0, 1.0)
					var sd := fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0)
					_steel_ground().put(p, _steel_flat(reach[i]), u, sd, _vis[i], 61.0)
					_steel_air().put(p - Vector2(0, FIST_QUAD.y * 0.5 - 10.0), FIST_QUAD, u, sd, 0.0, 60.0)
			MINE:
				if _type(slot[i]) == "steel":
					var sd := fposmod(at[i].x * 0.0137 + at[i].y * 0.0071, 1.0)
					_steel_ground().put(at[i], _steel_flat(reach[i]), fmod(_clock_fx, 100.0), sd, clampf(age[i] / MINE_ARM, 0.0, 1.0), 62.0)
			RAIL:
				var a := at[i]
				var b := ghost_vel[i]
				var left := clampf((life[i] - age[i]) / maxf(life[i], 0.01), 0.0, 1.0)
				_steel_ground().put_rot((a + b) * 0.5, Vector2(a.distance_to(b) + 24.0, width[i] * 2.0 + 24.0), (b - a).angle(),
					fmod(_clock_fx, 100.0), left, 0.0, 63.0)
			BED:
				var shown := clampf(minf(age[i] / STEEL_FADE_IN, (life[i] - age[i]) / STEEL_FADE_OUT), 0.0, 1.0)
				_steel_ground().put(at[i], _steel_flat(reach[i]), fmod(_clock_fx, 100.0), clampf(tick[i] / BED_TICK, 0.0, 1.0), shown, 64.0)
			STICK:
				var side := (_num(slot[i], "pull", 64.0) + 8.0) * 2.0
				_steel_air().put(at[i] - Vector2(0, LIFT), Vector2(side, side), clampf(age[i] / maxf(life[i], 0.01), 0.0, 1.0),
					fposmod(at[i].x * 0.0137, 1.0), 0.0, 65.0)
	if _live_steel_ground:
		_live_steel_ground.flush()
	if _live_steel_air:
		_live_steel_air.flush()


## Quad de chão do fx_steel_type.gdshader (ST_PAD 1,2, achatado 0,8).
func _steel_flat(r: float) -> Vector2:
	return Vector2(r * SteelFx.PAD * 2.0, r * SteelFx.PAD * 2.0 * SteelFx.FLAT)


func _steel_ground() -> LiveLayer:
	if _live_steel_ground == null:
		_live_steel_ground = LiveLayer.new(self, "res://shaders/fx_steel_type.gdshader", STEEL_GROUND_CAP, -1)
	return _live_steel_ground


func _steel_air() -> LiveLayer:
	if _live_steel_air == null:
		_live_steel_air = LiveLayer.new(self, "res://shaders/fx_steel_type.gdshader", STEEL_AIR_CAP, 4)
	return _live_steel_air


# ---------------------------------------------------------------- visual de Fantasma (plano golpes-fantasma, T6)

const GHOST_GROUND_CAP := 24 ## redemoinhos do Vento Sinistro e névoas do Rancor (com as filhas); folga para companheiros
const GHOST_AIR_CAP := 24
const GHOST_FADE_IN := 0.25 ## s em que o redemoinho e a névoa aparecem
const GHOST_FADE_OUT := 0.45 ## e somem
var _live_ghost_ground: LiveLayer
var _live_ghost_air: LiveLayer


## Camadas vivas de Fantasma, a partir do estado da lógica neste tique: o redemoinho do Vento Sinistro (névoa no chão, fiapos e rostos
## no ar) e a névoa do Rancor (e as filhas da evoluída).
func _draw_ghost() -> void:
	for i in count:
		match kind[i]:
			VORTEX:
				if width[i] <= 0.0 and _id(slot[i]) == "ominous-wind":
					var shown := clampf(minf(age[i] / GHOST_FADE_IN, (life[i] - age[i]) / GHOST_FADE_OUT), 0.0, 1.0)
					var z := shown + (10.0 if _num(slot[i], "endBlast", 0.0) > 0.0 else 0.0)
					var r := reach[i]
					var sd := fposmod(at[i].x * 0.0137 + at[i].y * 0.0071, 1.0)
					_ghost_ground().put(at[i], _ghost_flat(r), fmod(_clock_fx, 100.0), sd, z, 60.0)
					_ghost_air().put(at[i] - Vector2(0, GhostFx.WIND_AIR_FOOT), Vector2(r * 2.0, r * 1.6 + 60.0), fmod(_clock_fx, 100.0), sd, z, 61.0)
			PATCH:
				if _type(slot[i]) == "ghost":
					var shown := clampf(minf(age[i] / GHOST_FADE_IN, (life[i] - age[i]) / GHOST_FADE_OUT), 0.0, 1.0)
					var z := shown + (10.0 if width[i] > 0.0 else 0.0)
					var r := reach[i]
					var sd := fposmod(at[i].x * 0.0137 + at[i].y * 0.0071, 1.0)
					_ghost_ground().put(at[i], _ghost_flat(r), fmod(_clock_fx, 100.0), sd, z, 62.0)
					_ghost_air().put(at[i] - Vector2(0, GhostFx.GRUDGE_AIR_FOOT), Vector2(r * 2.0, r + 50.0), fmod(_clock_fx, 100.0), sd, z, 63.0)
	if _live_ghost_ground:
		_live_ghost_ground.flush()
	if _live_ghost_air:
		_live_ghost_air.flush()


## Quad de chão do fx_ghost_type.gdshader (GH_PAD 1,2, achatado 0,8).
func _ghost_flat(r: float) -> Vector2:
	return Vector2(r * GhostFx.PAD * 2.0, r * GhostFx.PAD * 2.0 * GhostFx.FLAT)


func _ghost_ground() -> LiveLayer:
	if _live_ghost_ground == null:
		_live_ghost_ground = LiveLayer.new(self, "res://shaders/fx_ghost_type.gdshader", GHOST_GROUND_CAP, -1)
	return _live_ghost_ground


func _ghost_air() -> LiveLayer:
	if _live_ghost_air == null:
		_live_ghost_air = LiveLayer.new(self, "res://shaders/fx_ghost_type.gdshader", GHOST_AIR_CAP, 4)
	return _live_ghost_air


# ---------------------------------------------------------------- visual de Gelo (plano golpes-gelo, T6)

const ICE_GROUND_CAP := 40 ## alvos do Granizo e campos do Alude (até 8 bolas por golpe evoluído, 18 campos); folga para companheiros
const ICE_AIR_CAP := 24 ## pedras de granizo caindo
const ICE_FADE_IN := 0.2 ## s em que o campo de gelo aparece
const ICE_FADE_OUT := 0.4 ## e some
var _live_ice_ground: LiveLayer
var _live_ice_air: LiveLayer


## Camadas vivas de Gelo, a partir do estado da lógica neste tique: o Granizo caindo (alvo no chão e a pedra no ar) e o campo de gelo do
## Alude.
func _draw_ice() -> void:
	for i in count:
		match kind[i]:
			METEOR:
				if age[i] >= 0.0 and _type(slot[i]) == "ice":
					var p := at[i]
					var u := clampf(age[i] / life[i], 0.0, 1.0)
					var sd := fposmod(p.x * 0.0137 + p.y * 0.0071, 1.0)
					_ice_ground().put(p, _ice_flat(reach[i]), u, sd, 0.0, 60.0)
					# A pedra cai em diagonal: de HAIL_SLANT px ao lado e HAIL_DROP px acima até o alvo.
					var br := 5.0 + reach[i] * 0.08
					var drop := Vector2(-IceFx.HAIL_SLANT, -IceFx.HAIL_DROP)
					var ball := p - Vector2(0, LIFT) + drop * (1.0 - u * u)
					var rot := (-drop).angle()
					var qx := IceFx.HAIL_TRAIL + br * 2.0 + 8.0
					_ice_air().put_rot(ball - Vector2.from_angle(rot) * (qx * 0.5 - br - 4.0), Vector2(qx, br * 2.0 + 10.0), rot, u, sd, br, 61.0)
			PATCH:
				if _type(slot[i]) == "ice":
					var shown := clampf(minf(age[i] / ICE_FADE_IN, (life[i] - age[i]) / ICE_FADE_OUT), 0.0, 1.0)
					var sd := fposmod(at[i].x * 0.0137 + at[i].y * 0.0071, 1.0)
					_ice_ground().put(at[i], _ice_flat(reach[i]), fmod(_clock_fx, 100.0), sd, shown, 62.0)
	if _live_ice_ground:
		_live_ice_ground.flush()
	if _live_ice_air:
		_live_ice_air.flush()


## Quad de chão do fx_ice_type.gdshader (IC_PAD 1,2, achatado 0,8).
func _ice_flat(r: float) -> Vector2:
	return Vector2(r * IceFx.PAD * 2.0, r * IceFx.PAD * 2.0 * IceFx.FLAT)


func _ice_ground() -> LiveLayer:
	if _live_ice_ground == null:
		_live_ice_ground = LiveLayer.new(self, "res://shaders/fx_ice_type.gdshader", ICE_GROUND_CAP, -1)
	return _live_ice_ground


func _ice_air() -> LiveLayer:
	if _live_ice_air == null:
		_live_ice_air = LiveLayer.new(self, "res://shaders/fx_ice_type.gdshader", ICE_AIR_CAP, 4)
	return _live_ice_air


# ---------------------------------------------------------------- Fogo (plano 2026-12-09-fogo-no-sistema-comum)

## Vista própria de um golpe de Fogo (só desenho), filha de quem lança: criada na primeira vez e guardada.
func _fire_view(node_name: String, script: Script) -> Node2D:
	var v := _player.get_node_or_null(node_name) as Node2D
	if v == null:
		v = Node2D.new()
		v.name = node_name
		v.set_script(script)
		_player.add_child(v)
	return v


## Lança-chamas (era o flame_cone.gd): o tique segue a recarga de quem lança (`rate` × `cd_mul`), a vista `FlameJet`
## desenha o jato e, evoluído, o calor (×dano) sobe a cada tique que acerta.
func _fire_jet(i: int, s: int, fresh: bool) -> void:
	every[i] = _num(s, "rate", 0.085) * float(_player.get("cd_mul"))
	if fresh:
		pull[i] = 1.0
	if not is_instance_valid(_jet_view):
		_jet_view = _fire_view("FlameJet", FLAME_JET)
	_jet_view.call("start", life[i], width[i] * 0.5, _evolved(s), _num(s, "heatMax", 2.0))
	# Luz laranja no chão da ponta (pontilhada). A faixa de luz ao longo do jato saiu (plano 2026-12-10-fogo-pixel-art:
	# brilho largo e contínuo fora do estilo; o jato tem os grãos do próprio shader).
	var aim := float(_player.get("aim"))
	var dir := Vector2.from_angle(aim)
	var origin := _player.global_position
	Fx.spawn(get_tree(), Fx.L_GROUND, origin + dir * reach[i] * 0.85, Vector2(80, 34), 0.5, Fx.LIGHT_HYPER)


## Um tique do Lança-chamas: retângulo da boca até a parede; evoluído, o calor sobe `heat` por tique que acerta (até
## `heatMax`) e o jato não se apaga enquanto acerta; um tique sem acerto esfria.
func _fire_jet_strike(i: int) -> void:
	var s := slot[i]
	var aim := float(_player.get("aim"))
	var dir := Vector2.from_angle(aim)
	var mouth := _mouth(dir, JET_LEAD)
	var length := _clear_len(mouth, dir, reach[i])
	var w := width[i]
	var jet_burn := int(_num(s, "burn", 1.0))
	var n := Combat.each_in_circle(mouth + dir * length * 0.5, length * 0.5 + w, _foes)
	var hit := false
	for k in n:
		var ref := _foes[k]
		var p := Combat.pos(ref) - mouth
		var rr := Combat.radius(ref)
		var along := p.dot(dir)
		if along < -rr or along > length + rr:
			continue
		if absf(p.dot(Vector2(-dir.y, dir.x))) > w * 0.5 + rr:
			continue
		Combat.strike(ref, power[i] * pull[i], _names[s], _prof[s])
		if Combat.is_alive(ref):
			Combat.ignite(ref, jet_burn)
		hit = true
	if is_instance_valid(_jet_view):
		_jet_view.set("max_len", length)
	if not _evolved(s):
		return
	if hit:
		pull[i] = minf(_num(s, "heatMax", 2.0), pull[i] + _num(s, "heat", 0.12))
		age[i] = minf(age[i], life[i] * 0.5)
	else:
		pull[i] = 1.0
	if is_instance_valid(_jet_view):
		_jet_view.call("hold", age[i], pull[i])


## Giro de Fogo (era o fire_spin.gd): cada orbe acerta um alvo a até 12 px e espera 0,34 s × `cd_mul`; evoluído, o anel
## fere quem cruza a borda (±18 px), cada um uma vez a cada 0,34 s × `cd_mul`. A vista `FireSpin` desenha.
func _fire_orbit_step(i: int) -> void:
	var s := slot[i]
	var origin := _player.global_position
	var n := firing[i]
	var base := age[i] * pull[i]
	if not is_instance_valid(_spin_view):
		_spin_view = _fire_view("FireSpin", FIRE_SPIN)
	_spin_view.call("feed", base, n, reach[i], _evolved(s))
	var gap := FIRE_ORB_CD * float(_player.get("cd_mul"))
	if _evolved(s):
		_fire_ring(i, origin, gap)
		return
	var ring := i * ORB_RING
	for o in mini(n, ORB_RING):
		if _orb_t[ring + o] > _clock_fx:
			continue
		var a := base + float(o) / float(n) * TAU
		var ref := Combat.first_in_circle(origin + Vector2(cos(a), sin(a)) * reach[i], FIRE_ORB_R)
		if ref != Combat.NONE:
			Combat.strike(ref, power[i], _names[s], _prof[s])
			_fire_burn_hold(ref, i, o)
			_orb_t[ring + o] = _clock_fx + gap


## Giro de Fogo: o toque queima (`burn`) e, com `hold`, prende o alvo na chama `o` (-1 = anel).
func _fire_burn_hold(ref: int, i: int, o: int) -> void:
	if not Combat.is_alive(ref):
		return
	var s := slot[i]
	Combat.ignite(ref, int(_num(s, "burn", 1.0)))
	var secs := _num(s, "hold", 0.0)
	if secs <= 0.0 or _fh_n >= FIRE_HOLD_MAX or Combat.is_heavy(ref):
		return
	if float(_hold_next.get(ref, -1.0)) > _clock_fx:
		return
	_hold_next[ref] = _clock_fx + FIRE_HOLD_GAP
	if _fh_ref.size() == 0:
		_fh_ref.resize(FIRE_HOLD_MAX)
		_fh_end.resize(FIRE_HOLD_MAX)
		_fh_slot.resize(FIRE_HOLD_MAX)
		_fh_orb.resize(FIRE_HOLD_MAX)
	_fh_ref[_fh_n] = ref
	_fh_end[_fh_n] = _clock_fx + secs
	_fh_slot[_fh_n] = i
	_fh_orb[_fh_n] = o
	_fh_n += 1


## Arrasta os agarrados atrás da chama; ao fim (ou se o golpe sumiu) solta com um empurrão para fora.
func _fire_hold_tick(delta: float) -> void:
	var k := minf(1.0, delta * FIRE_HOLD_FOLLOW)
	var j := 0
	while j < _fh_n:
		var ref := _fh_ref[j]
		var i := _fh_slot[j]
		var live := Combat.is_alive(ref) and kind[i] == ORBIT and _type(slot[i]) == "fire" and _player != null
		if not live:
			_fh_n -= 1
			_fh_ref[j] = _fh_ref[_fh_n]
			_fh_end[j] = _fh_end[_fh_n]
			_fh_slot[j] = _fh_slot[_fh_n]
			_fh_orb[j] = _fh_orb[_fh_n]
			continue
		var origin := _player.global_position
		var at := Combat.pos(ref)
		var anchor: Vector2
		var o := _fh_orb[j]
		if o >= 0:
			var a := age[i] * pull[i] + float(o) / float(maxi(1, firing[i])) * TAU
			anchor = origin + Vector2(cos(a), sin(a)) * reach[i]
		else:
			var out := at - origin
			anchor = origin + (out.normalized() if out.length_squared() > 0.0001 else Vector2.RIGHT) * reach[i]
		Combat.displace(ref, (anchor - at) * k)
		if _clock_fx >= _fh_end[j]:
			var away := Combat.pos(ref) - origin
			if away.length_squared() > 0.0001:
				Combat.displace(ref, away.normalized() * FIRE_HOLD_TOSS)
			_fh_n -= 1
			_fh_ref[j] = _fh_ref[_fh_n]
			_fh_end[j] = _fh_end[_fh_n]
			_fh_slot[j] = _fh_slot[_fh_n]
			_fh_orb[j] = _fh_orb[_fh_n]
			continue
		j += 1


## Anel do Giro de Fogo evoluído: recarga por alvo (ref → instante em que pode levar de novo), limpa de vez em quando.
func _fire_ring(i: int, origin: Vector2, gap: float) -> void:
	var s := slot[i]
	var r := reach[i]
	var n := Combat.each_in_circle(origin, r + FIRE_RING_BAND, _foes)
	for k in n:
		var ref := _foes[k]
		if absf(origin.distance_to(Combat.pos(ref)) - r) > FIRE_RING_BAND:
			continue
		if float(_ring_next.get(ref, -1.0)) > _clock_fx:
			continue
		Combat.strike(ref, power[i], _names[s], _prof[s])
		_fire_burn_hold(ref, i, -1)
		_ring_next[ref] = _clock_fx + gap
	if _clock_fx >= _ring_prune:
		_ring_prune = _clock_fx + 1.0
		for ref: int in _ring_next.keys():
			if float(_ring_next[ref]) <= _clock_fx:
				_ring_next.erase(ref)
		for ref: int in _hold_next.keys():
			if float(_hold_next[ref]) <= _clock_fx:
				_hold_next.erase(ref)


## Golpes de Fogo com regras próprias nas formas pulse, turret, trail, dash, melee, meteor e charge (antes no fire_cast.gd;
## combat-fire.js). Devolve false nas formas em que o Fogo segue o caminho de todos (jet e orbit têm ramos lá dentro).
func _fire_cast(s: int, aim: float, dmg: float, col: Color) -> bool:
	match str(_moves[s].get("kind", "")):
		"pulse":
			_heat_wave(s, dmg)
		"turret":
			_summon_wisps(s, aim, dmg)
		"trail":
			_fire_patch(s, dmg)
		"dash":
			_flame_charge(s, aim, dmg)
		"melee":
			_fire_punch(s, aim, dmg)
		"meteor":
			_eruption(s, dmg)
		"charge":
			_overheat_charge(s, dmg, col)
		_:
			return false
	return true


## Fere todo alvo com o centro a até `r` + raio dele e põe `burn` queimaduras (o Combat.hit_circle, com o acerto do
## sistema comum). `nome` vazio = o nome do golpe.
func _fire_blast(center: Vector2, r: float, dmg: float, s: int, burn: int, nome: String = "") -> int:
	var label := _names[s] if nome == "" else nome
	var n := Combat.each_in_circle(center, r, _foes)
	var hits := 0
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if center.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, dmg, label, _prof[s])
		if burn > 0:
			Combat.ignite(ref, burn)
		hits += 1
	return hits


func _fire_body() -> Node2D:
	if not is_instance_valid(_body_view):
		_body_view = _fire_view("FireBody", FIRE_BODY)
	return _body_view


## Onda de Calor: fere na hora quem está a até `radius` (centro) e aviva a queimadura (`stoke` em quem já queima, 1 nos
## outros). Evoluída (`haze`), deixa o ar em chamas.
func _heat_wave(s: int, dmg: float) -> void:
	var origin := _player.global_position
	var r := _rad(s, 95.0)
	FireTypeFx.ring(get_tree(), origin, r)
	var stoke := int(_num(s, "stoke", 3.0))
	var n := Combat.each_in_circle(origin, r, _foes)
	for k in n:
		var ref := _foes[k]
		if origin.distance_squared_to(Combat.pos(ref)) > r * r:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		Combat.ignite(ref, stoke if Combat.burn_stacks(ref) > 0 else 1)
	if _num(s, "haze", 0.0) > 0.0:
		_haze(s, origin, r, _num(s, "haze", 0.0))


## Ar em chamas (combat-fire.js hazeStart): outra onda quase no mesmo lugar só prolonga a zona, em vez de empilhar.
## `tick` guarda a idade do próximo pulso.
func _haze(s: int, spot: Vector2, r: float, seconds: float) -> void:
	var e: Dictionary = Balance.evo
	var span := float(e["haze_delay"]) + seconds
	var merge := float(e["haze_merge"])
	for j in count:
		if kind[j] == HAZE and slot[j] == s and absf(at[j].x - spot.x) < merge and absf(at[j].y - spot.y) < merge:
			life[j] = maxf(life[j], age[j] + span)
			reach[j] = r
			FireTypeFx.haze_stoke(get_tree(), at[j])
			return
	var i := _add(HAZE, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = 0.0
	life[i] = span
	reach[i] = r
	tick[i] = float(e["haze_first"])
	# Desenho: o ar acende do centro para a borda durante `haze_delay` e fica até o primeiro tique.
	var first := minf(float(e["haze_first"]), span)
	FireTypeFx.haze(get_tree(), spot, r, first + FireTypeFx.HAZE_FADE, float(e["haze_delay"]) / (first + FireTypeFx.HAZE_FADE))


## Um passo do ar em chamas: a cada `haze_every` s, quem queima lá dentro ganha uma queimadura.
func _haze_step(i: int) -> bool:
	if age[i] >= tick[i]:
		var every_ := float(Balance.evo["haze_every"])
		tick[i] += every_
		var n := Combat.each_in_circle(at[i], reach[i], _foes)
		for k in n:
			if Combat.burn_stacks(_foes[k]) > 0:
				Combat.ignite(_foes[k], 1)
		var rest := life[i] - age[i]
		if rest > 0.05:
			FireTypeFx.haze(get_tree(), at[i], reach[i], minf(every_, rest) + FireTypeFx.HAZE_FADE, 0.0)
	return age[i] >= life[i]


## Roda de Fogo: uma poça de chamas a cada lançamento, onde quem lança está; fere a cada 0,35 s com 35% (× rolamento) e
## queima. Evoluída (`loopBurst`), fechar um laço com o rastro estoura o que está dentro.
func _fire_patch(s: int, dmg: float) -> void:
	var origin := _player.global_position
	var hot := 1.0 + _num(s, "rolling", 1.0) * 0.35
	var r := _rad(s, 28.0)
	var dur := _num(s, "dur", 2.6)
	var i := _add(PATCH, s)
	if i >= 0:
		at[i] = origin
		age[i] = 0.0
		life[i] = dur
		tick[i] = 0.0
		reach[i] = r
		power[i] = dmg * hot
		width[i] = 0.0
	if _num(s, "loopBurst", 0.0) > 0.0:
		_fire_loop(s, origin, dmg * hot * _num(s, "loopBurst", 0.0))
	FireTypeFx.patch(get_tree(), origin, r, dur)
	_fire_body().call("wheel_feed")


## Roda de Fogo evoluída (combat-fire.js rollLoop): voltar a menos de `loop_close` px de uma poça de mais de `loop_min_age` s,
## fechando um laço grande, estoura tudo o que está dentro (`dmg` e `loop_burn` queimaduras).
func _fire_loop(s: int, spot: Vector2, dmg: float) -> void:
	var e: Dictionary = Balance.evo
	_loop_p.append(spot)
	_loop_t.append(_clock_fx)
	while not _loop_t.is_empty() and _clock_fx - _loop_t[0] > float(e["loop_keep"]):
		_loop_p.remove_at(0)
		_loop_t.remove_at(0)
	if _loop_p.size() < 4 or _loop_wait > 0.0:
		return
	var from := -1
	var close := float(e["loop_close"])
	for k in _loop_p.size() - 3:
		if _clock_fx - _loop_t[k] > float(e["loop_min_age"]) and spot.distance_squared_to(_loop_p[k]) < close * close:
			from = k
			break
	if from < 0:
		return
	var poly := _loop_p.slice(from)
	var area_ := 0.0
	var center := Vector2.ZERO
	for k in poly.size():
		area_ += poly[k].cross(poly[(k + 1) % poly.size()])
		center += poly[k]
	center /= float(poly.size())
	if absf(area_) * 0.5 < float(e["loop_area"]):
		return
	_loop_wait = float(e["loop_cd"])
	_loop_p.resize(1)
	_loop_p[0] = spot
	_loop_t.resize(1)
	_loop_t[0] = _clock_fx
	var far := 0.0
	for p in poly:
		far = maxf(far, p.distance_to(center))
	FireTypeFx.loop(get_tree(), poly, center, far)
	var n := Combat.each_in_circle(center, far + 20.0, _foes)
	for k in n:
		var ref := _foes[k]
		if not Geometry2D.is_point_in_polygon(Combat.pos(ref), poly):
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		Combat.ignite(ref, int(e["loop_burn"]))


## Ataque de Chamas: investida até `radius` (parando na parede, como as outras investidas) que fere a faixa de meia largura
## `width` (sem o raio do alvo) e queima; cada atingido dá Nitro (+`nitro_dmg` de dano na próxima, até `nitro`), que acaba
## em `nitro_dur` s sem acertar. Evoluído (`combust`), quem já queimava na faixa tem a queimadura estourada.
func _flame_charge(s: int, aim: float, dmg: float) -> void:
	var dir := Vector2.from_angle(aim)
	var start := _player.global_position
	var dest := start + dir * _free_len(start, dir, _rad(s, 115.0))
	_move_player(dest)
	var w := _wid(s, 36.0)
	FireTypeFx.dash(get_tree(), _player, start, dest, aim, w)
	var combust := _num(s, "combust", 0.0)
	var burning := 0
	if combust > 0.0:
		var m := Combat.each_in_circle((start + dest) * 0.5, start.distance_to(dest) * 0.5 + w, _foes)
		for k in m:
			var ref := _foes[k]
			if Combat.burn_stacks(ref) > 0 and ShotSystem._seg_dist2(start, dest, Combat.pos(ref)) <= w * w:
				_struck[burning] = ref
				burning += 1
	var hit := _fire_capsule(start, dest, w, dmg * (1.0 + float(_nitro) * float(Balance.evo["nitro_dmg"])), s)
	for k in burning:
		Combat.combust(_struck[k], combust)
	if hit > 0:
		_nitro_t = float(Balance.evo["nitro_dur"])
		_set_nitro(mini(int(_num(s, "nitro", 5.0)), _nitro + hit))


## Faixa de `a` a `b` com meia largura `half` (sem o raio do alvo, como a investida do fire_cast antigo): fere e queima. Devolve quantos.
func _fire_capsule(a: Vector2, b: Vector2, half: float, dmg: float, s: int) -> int:
	var seg := b - a
	var length := seg.length()
	var burn := int(_num(s, "burn", 1.0))
	if length < 0.001:
		return _fire_blast(a, half, dmg, s, burn)
	var dir := seg / length
	var n := Combat.each_in_circle((a + b) * 0.5, length * 0.5 + half, _foes)
	var hits := 0
	for k in n:
		var ref := _foes[k]
		var rel := Combat.pos(ref) - a
		var along := rel.dot(dir)
		if along < 0.0 or along > length or (rel - dir * along).length_squared() > half * half:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		Combat.ignite(ref, burn)
		hits += 1
	return hits


## Nitro (player.js nitroN: o jogador anda 5% mais rápido por acúmulo; o companheiro não tem o campo) e o desenho dele.
func _set_nitro(n: int) -> void:
	_nitro = n
	_player.set("nitro_n", n)
	_player.set("nitro_t", _nitro_t if n > 0 else 0.0) # só o painel de buffs da HUD lê (o jogador conta para baixo)
	_fire_body().set("nitro", n)


## Soco de Fogo: arco de ±0,7 rad até `radius` (+ raio do alvo) que fere e queima (`burn`); cada atingido vira uma tocha
## que queima em volta (`torchR`) a cada 0,4 s por `torch` s. Evoluído (`torchThrow`), as últimas tochas voam para o grupo
## mais denso por perto.
func _fire_punch(s: int, aim: float, dmg: float) -> void:
	var origin := _player.global_position
	var radius_ := _rad(s, 36.0)
	var stacks := int(_num(s, "burn", 2.0))
	var torch_r := _num(s, "torchR", 44.0) * Combat.area_of(_player, _moves[s])
	FireTypeFx.punch(get_tree(), _player, aim, radius_)
	var n := Combat.each_in_circle(origin, radius_, _foes)
	var struck := 0
	for k in n:
		var ref := _foes[k]
		var rel := Combat.pos(ref) - origin
		if rel.length() > radius_ + Combat.radius(ref):
			continue
		if absf(wrapf(rel.angle() - aim, -PI, PI)) > FIRE_PUNCH_ARC:
			continue
		Combat.strike(ref, dmg, _names[s], _prof[s])
		Combat.ignite(ref, stacks)
		_struck[struck] = ref
		struck += 1
	for k in struck:
		_torch_add(s, _struck[k], _num(s, "torch", 3.0), torch_r)
	if _num(s, "torchThrow", 0.0) <= 0.0:
		return
	# Só voam as tochas que sobrariam (as `torch_throws` últimas), para não procurar o grupo à toa.
	var flying := 0
	for k in range(struck - 1, -1, -1):
		if flying >= int(Balance.evo["torch_throws"]):
			break
		if Combat.is_alive(_struck[k]) and not Combat.is_heavy(_struck[k]):
			_throw(s, _struck[k], dmg * float(Balance.evo["torch_blast_dmg"]))
			flying += 1


## Tocha (TORCH): segue o alvo pela ref do Combat; `width` = tiques que faltam. Para se ele morrer.
func _torch_add(s: int, ref: int, seconds: float, r: float) -> void:
	var ticks := int(seconds / FIRE_TORCH_TICK)
	if ticks <= 0:
		return
	var i := _add(TORCH, s)
	if i < 0:
		return
	firing[i] = ref
	age[i] = 0.0
	life[i] = INF
	tick[i] = FIRE_TORCH_TICK
	width[i] = float(ticks)
	reach[i] = r


func _torch_step(i: int, delta: float) -> bool:
	tick[i] -= delta
	if tick[i] > 0.0:
		return false
	tick[i] += FIRE_TORCH_TICK
	width[i] -= 1.0
	var ref := firing[i]
	if not Combat.is_alive(ref):
		return true
	var spot := Combat.pos(ref)
	FireTypeFx.torch(get_tree(), spot)
	_fire_blast(spot, reach[i], FIRE_TORCH_DMG, slot[i], 1, FIRE_TORCH_NAME)
	return width[i] <= 0.0


## Soco de Fogo evoluído (combat-fire.js throwTorch): o inimigo em chamas voa para o meio do grupo mais denso por perto e
## explode ao cair (THROW: `at` = de onde, `ghost_vel` = para onde, `width` = andamento 0..1). Chefes ficam; no máximo
## `torch_throws` tochas no ar (a mais velha cai onde está).
func _throw(s: int, ref: int, dmg: float) -> void:
	if not Combat.is_alive(ref) or Combat.is_heavy(ref):
		return
	var e: Dictionary = Balance.evo
	var from := Combat.pos(ref)
	var n := Combat.each_in_circle(from, float(e["torch_reach"]), _foes)
	var to := Combat.densest_center(_foes, n, float(e["torch_group"]), ref)
	if to == Vector2.INF:
		return
	var flying := 0
	for j in count:
		if kind[j] == THROW:
			if firing[j] == ref:
				return
			flying += 1
	var i := _add(THROW, s)
	if i < 0:
		return
	firing[i] = ref
	at[i] = from
	ghost_vel[i] = to
	width[i] = 0.0
	age[i] = 0.0
	life[i] = INF
	power[i] = dmg
	flying += 1
	while flying > int(e["torch_throws"]):
		var oldest := -1
		for j in count:
			if kind[j] == THROW and (oldest < 0 or age[j] > age[oldest]):
				oldest = j
		# Desenho: a tocha que sai da fila cai onde está (o sprite volta ao chão).
		Combat.lift_to(firing[oldest], 0.0)
		_remove(oldest)
		flying -= 1
	FireTypeFx.throw_start(get_tree(), from, to, float(e["torch_flight"]))


func _throw_step(i: int, delta: float) -> bool:
	var ref := firing[i]
	if not Combat.is_alive(ref):
		return true
	var u := minf(1.0, width[i] + delta / float(Balance.evo["torch_flight"]))
	width[i] = u
	var spot := at[i].lerp(ghost_vel[i], u)
	Combat.displace(ref, spot - Combat.pos(ref))
	# Desenho: o sprite sobe no arco (4·h·u·(1−u), o mesmo do cometa no FireFx).
	var up := 4.0 * FireTypeFx.TORCH_ARC * u * (1.0 - u)
	Combat.lift_to(ref, up)
	if u < 1.0:
		if Engine.get_physics_frames() % 3 == 0:
			FireTypeFx.throw_trail(get_tree(), spot, up)
		return false
	var r := float(Balance.evo["torch_blast"])
	FireTypeFx.torch_land(get_tree(), spot, r)
	_fire_blast(spot, r, power[i], slot[i], 1)
	return true


## Erupção (combat-fire.js eruption): a vida manda na quantidade de rochas e, em parte, no dano. Mira manual: à frente, na
## mira; automática: num sorteado entre os mais próximos (RNG da run). Cada rocha cai `fall` s depois, `erupt_gap` s após a
## anterior (METEOR). Evoluída (`giant`), com a vida quase cheia, cai também uma rocha gigante no maior grupo.
func _eruption(s: int, dmg: float) -> void:
	var e: Dictionary = Balance.evo
	var origin := _player.global_position
	var frac := 1.0
	var max_hp := float(_player.get("max_hp"))
	if max_hp > 0.0:
		frac = clampf(float(_player.get("hp")) / max_hp, 0.0, 1.0)
	var power_ := dmg * (float(e["erupt_dmg_base"]) + float(e["erupt_dmg_hp"]) * frac)
	var rain := _upgrade("meteor_add")
	var n := maxi(1, int(round(_num(s, "count", 4.0) * frac)) + rain)
	var fall := _num(s, "fall", 0.7) * (float(Balance.syn["meteor_fall"]) if rain > 0 else 1.0)
	var rock_r := _rad(s, 48.0)
	var manual: bool = _player.get("aim_mouse") == true
	if _num(s, "giant", 0.0) > 0.0 and frac >= float(e["giant_hp"]):
		_giant_rock(s, rock_r, power_, fall, n, manual)
	var near := 0 if manual else _nearest_few(origin, float(e["erupt_reach"]), int(e["erupt_near"]))
	var gap := float(e["erupt_gap"])
	for k in n:
		var spot := _rock_spot(origin, manual, near)
		var i := _add(METEOR, s)
		if i < 0:
			return
		at[i] = spot
		age[i] = -float(k) * gap
		life[i] = fall
		reach[i] = rock_r
		power[i] = power_
		_vis[i] = 0.0
		FireTypeFx.rock_throw(get_tree(), origin, spot, rock_r, fall, float(k) * gap)


## Deixa em `_erupt_refs` os até `want` inimigos mais próximos de `spot` ao alcance (em ordem) e devolve quantos são.
func _nearest_few(spot: Vector2, reach_: float, want: int) -> int:
	if _erupt_refs.size() < want:
		_erupt_refs.resize(want)
		_erupt_d.resize(want)
	var n := Combat.each_in_circle(spot, reach_, _foes)
	var got := 0
	for k in n:
		var ref := _foes[k]
		var d := spot.distance_squared_to(Combat.pos(ref))
		if got == want and d >= _erupt_d[got - 1]:
			continue
		var j := mini(got, want - 1)
		while j > 0 and _erupt_d[j - 1] > d:
			_erupt_d[j] = _erupt_d[j - 1]
			_erupt_refs[j] = _erupt_refs[j - 1]
			j -= 1
		_erupt_d[j] = d
		_erupt_refs[j] = ref
		got = mini(got + 1, want)
	return got


func _rock_spot(origin: Vector2, manual: bool, near: int) -> Vector2:
	var e: Dictionary = Balance.evo
	if manual:
		var arc := float(e["erupt_manual_arc"])
		var a := float(_player.get("aim")) + Rng.combat.randf_range(-arc, arc)
		var d := float(e["erupt_manual_dist"]) + Rng.combat.randf_range(-float(e["erupt_manual_near"]), float(e["erupt_manual_far"]))
		return origin + Vector2.from_angle(a) * d
	var spread: Array = e["erupt_jitter"] if near > 0 else e["erupt_spread"]
	var base := Combat.pos(_erupt_refs[Rng.combat.randi_range(0, near - 1)]) if near > 0 else origin
	return base + Vector2(Rng.combat.randf_range(-float(spread[0]), float(spread[0])), Rng.combat.randf_range(-float(spread[1]), float(spread[1])))


## Rocha gigante: no centro do grupo mais denso à vista (na mira manual, à frente), depois das outras; `_vis` = 1 só muda
## o desenho da queda.
func _giant_rock(s: int, radius_: float, dmg: float, fall: float, n: int, manual: bool) -> void:
	var e: Dictionary = Balance.evo
	var origin := _player.global_position
	var wide := radius_ * float(e["giant_radius"])
	var m := 0 if manual else Combat.each_in_circle(origin, float(e["giant_sight"]), _foes)
	var spot := Combat.densest_center(_foes, m, wide)
	if spot == Vector2.INF:
		var ahead: Array = e["giant_ahead"]
		var aim := float(_player.get("aim"))
		spot = origin + Vector2(cos(aim) * float(ahead[0]), sin(aim) * float(ahead[1]))
	var wait := fall + float(n) * float(e["erupt_gap"]) + float(e["giant_wait"])
	var i := _add(METEOR, s)
	if i < 0:
		return
	at[i] = spot
	age[i] = fall - wait
	life[i] = fall
	reach[i] = wide
	power[i] = dmg * float(e["giant_dmg"])
	_vis[i] = 1.0
	FireTypeFx.giant_throw(get_tree(), origin, spot, wide, wait, float(n) * float(e["erupt_gap"]))


## Queda de uma rocha da Erupção: fere e queima (`burn`) no raio.
func _rock_land(i: int) -> void:
	FireTypeFx.rock_land(get_tree(), at[i], reach[i], _vis[i] > 0.5)
	_fire_blast(at[i], reach[i], power[i], slot[i], int(_num(slot[i], "burn", 2.0)))


## Superaquecimento: carrega `charge` s (CHARGE; a vista OverheatFx desenha) e solta uma labareda (_overheat_fire).
func _overheat_charge(s: int, dmg: float, col: Color) -> void:
	if _find(CHARGE, s) >= 0:
		return
	var i := _add(CHARGE, s)
	if i < 0:
		return
	age[i] = 0.0
	life[i] = _num(s, "charge", 0.6)
	power[i] = dmg
	firing[i] = 0
	fix_aim[i] = NAN
	tint[i] = col
	if not is_instance_valid(_heat_view):
		_heat_view = _fire_view("OverheatFx", OVERHEAT_FX)
	_heat_view.call("charge", life[i], float(_player.get("aim")))


## Labareda: cone de ±0,45 rad até `radius` que fere e queima 1; quem já queimava tem a queimadura estourada (`combust`).
## Evoluído (`combustAll`), antes do raio estoura a queimadura de todos em volta, com línguas de fogo até quem lança.
func _overheat_fire(i: int) -> void:
	var s := slot[i]
	var aim := float(_player.get("aim"))
	var origin := _player.global_position
	var reach_ := _rad(s, 170.0)
	if is_instance_valid(_heat_view):
		_heat_view.call("fire", aim, reach_, _wid(s, 56.0))
	var combust := _num(s, "combust", 0.0)
	if _num(s, "combustAll", 0.0) > 0.0:
		_combust_all(origin, _num(s, "combustAll", 0.0), _num(s, "combust", 1.0))
	FireTypeFx.overheat_blast(get_tree(), _player, aim)
	var dir := Vector2.from_angle(aim)
	var n := Combat.each_in_circle(origin, reach_, _foes)
	for k in n:
		var ref := _foes[k]
		var rel := Combat.pos(ref) - origin
		var along := rel.dot(dir)
		if along < 0.0 or along > reach_:
			continue
		if absf(wrapf(rel.angle() - aim, -PI, PI)) > FIRE_CONE_ARC:
			continue
		var burning := Combat.burn_stacks(ref) > 0
		Combat.strike(ref, power[i], _names[s], _prof[s])
		Combat.ignite(ref, int(_num(s, "burn", 1.0)))
		if burning and combust > 0.0:
			Combat.combust(ref, combust)


func _combust_all(spot: Vector2, radius_: float, k: float) -> void:
	var n := Combat.each_in_circle(spot, radius_, _foes)
	var tongues := 0
	for j in n:
		# Desenho: língua de fogo do queimado até quem lança (lida antes da combustão zerar a queimadura).
		if tongues < FIRE_TONGUE_CAP and Combat.burn_stacks(_foes[j]) > 0:
			FireTypeFx.tongue(get_tree(), Combat.pos(_foes[j]), spot, tongues)
			tongues += 1
		Combat.combust(_foes[j], k)
	if tongues > 0:
		FireTypeFx.tongues_end(get_tree(), spot)


## Fogo-fátuo (turret; js turret e combat-fire.js wispRoam): `count` fantasmas (WISP) nascem atrás de quem lança e
## disparam a Brasa dele (nível, melhorias, Saraivada, evolução) com o dano × `wisp_ember_mul` × (dano do Fogo-fátuo / dano
## base dele), pelo ShotSystem. Os mais velhos além de `count` somem aos poucos.
func _summon_wisps(s: int, aim: float, dmg: float) -> void:
	var shot := wisp_shot(s)
	if shot.is_empty():
		return
	_wisp_shots[s] = shot
	var bag: Node = _player.get_node_or_null("MoveBag")
	var defs: Dictionary = bag.get("_defs") if bag != null else {}
	var ember_def: Dictionary = defs.get("ember", {})
	# Intervalo: o do Fogo-fátuo, com a recarga da Brasa (-25% no nível 4) e a de quem lança.
	var ember_cd := float(shot.get("cd", 0.52)) / maxf(0.01, float(ember_def.get("cd", 0.52)))
	var interval := _num(s, "rate", 0.45) * ember_cd * float(_player.get("cd_mul"))
	# Dano final de uma brasa: o da rajada × os multiplicadores de quem lança (dmg ÷ dano do golpe).
	var power_ := float(shot["dmg"]) * dmg / maxf(0.001, _num(s, "dmg", 1.0))
	var want := maxi(1, int(_num(s, "count", 1.0)) + _upgrade("turret_add"))
	var origin := _player.global_position
	for k in want:
		# Web (turret): nasce atrás de quem lança, a 26 px, com ±0,6 rad de variação.
		var back := aim + PI + Rng.combat.randf_range(-0.6, 0.6)
		var i := _add(WISP, s)
		if i < 0:
			break
		_wisp_serial += 1
		at[i] = origin + Vector2(cos(back) * 26.0, sin(back) * 20.0)
		age[i] = 0.0
		life[i] = _num(s, "dur", 4.5)
		tick[i] = WISP_FIRST
		every[i] = interval
		power[i] = power_
		reach[i] = _num(s, "range", 150.0)
		pull[i] = _num(s, "roam", 45.0)
		width[i] = _num(s, "lure", 0.0)
		fix_aim[i] = 0.0 ## coice do disparo (só o desenho)
		ghost_scan[i] = 0.0 ## 1 = dispensado (some aos poucos)
		_vis[i] = fmod(float(_wisp_serial) * 0.618034, 1.0)
		firing[i] = _wisp_view_take(_vis[i], width[i] > 0.0)
		FireTypeFx.wisp_born(get_tree(), at[i])
	# Web: mantém `count` fantasmas; os mais velhos somem.
	while true:
		var alive_n := 0
		var oldest := -1
		for j in count:
			if kind[j] == WISP and slot[j] == s and ghost_scan[j] == 0.0:
				alive_n += 1
				if oldest < 0 or age[j] > age[oldest]:
					oldest = j
		if alive_n <= want:
			break
		ghost_scan[oldest] = 1.0
		life[oldest] = minf(life[oldest], age[oldest] + WISP_FADE)


## Rajada do Fogo-fátuo do slot `s`: a Brasa de quem lança como está agora (a base se não a tem), mais a Saraivada
## (`count_add`), com o dano × wisp_ember_mul × (dano do Fogo-fátuo / dano base dele).
func wisp_shot(s: int) -> Dictionary:
	var bag: Node = _player.get_node_or_null("MoveBag")
	if bag == null:
		return {}
	var defs: Dictionary = bag.get("_defs")
	var ember: Dictionary = bag.call("get_move", "ember")
	if ember.is_empty():
		ember = defs.get("ember", {})
	var shot := ember.duplicate(true)
	var wisp_base := maxf(1.0, float((defs.get("will-o-wisp", {}) as Dictionary).get("dmg", 14.0)))
	shot["dmg"] = float(ember.get("dmg", 18.0)) * Balance.wisp_ember_mul * _num(s, "dmg", wisp_base) / wisp_base
	shot["count"] = int(ember.get("count", 1)) + _upgrade("count_add")
	shot["id"] = "will-o-wisp#ember"
	shot["name"] = _names[s]
	shot["palette"] = "wisp"
	return shot


## Um passo do fantasma: flutua até o inimigo mais próximo (para a HOVER px), puxa os próximos (evoluído) e dispara a cada
## `every` s no mais próximo ao alcance (sem alvo, tenta de novo em WISP_RETRY s).
func _wisp_step(i: int, delta: float) -> bool:
	if age[i] >= life[i]:
		_wisp_view_drop(firing[i])
		return true
	var target_ := Combat.nearest_ref(at[i], WISP_SIGHT)
	var look := Vector2.ZERO
	if target_ != Combat.NONE:
		var step := Combat.pos(target_) - at[i]
		var dist := step.length()
		if dist > 1.0:
			look = step / dist
		if dist > WISP_HOVER:
			at[i] += look * minf(dist - WISP_HOVER, pull[i] * delta)
	if width[i] > 0.0:
		_wisp_pull(i, delta)
	tick[i] -= delta
	if tick[i] <= 0.0:
		tick[i] = WISP_RETRY
		if target_ != Combat.NONE and at[i].distance_squared_to(Combat.pos(target_)) <= reach[i] * reach[i]:
			tick[i] = every[i]
			_wisp_shoot(i, Combat.pos(target_))
	fix_aim[i] = maxf(0.0, fix_aim[i] - delta / WISP_KICK)
	_wisp_views[firing[i]].call("place", at[i], look, age[i], life[i], fix_aim[i])
	return false


## combat-fire.js wispRoam: com `lure`, quem está a até `lure_radius` px (menos os chefes) é puxado para o fantasma.
func _wisp_pull(i: int, delta: float) -> void:
	var e: Dictionary = Balance.evo
	var radius_ := float(e["lure_radius"])
	var n := Combat.each_in_circle(at[i], radius_, _foes)
	for k in n:
		var ref := _foes[k]
		if Combat.is_heavy(ref):
			continue
		var to := at[i] - Combat.pos(ref)
		var dist := to.length()
		if dist < float(e["lure_min"]) or dist > radius_:
			continue
		Combat.displace(ref, to / dist * minf(dist, width[i] * delta))


func _wisp_shoot(i: int, spot: Vector2) -> void:
	var shots := ShotSystem.of(get_tree())
	if shots == null or not _wisp_shots.has(slot[i]):
		return
	# A bola é desenhada 18 px acima do tiro: nasce na boca do fantasma.
	var mouth := at[i] + Vector2(0, -WISP_LIFT + 4.0 + 18.0)
	shots.fire(_wisp_shots[slot[i]], mouth, (spot - at[i]).angle(), power[i], WISP_TINT)
	fix_aim[i] = 1.0


## Vistas dos fantasmas (fire_wisp.gd): poucas, reaproveitadas, filhas deste sistema.
func _wisp_view_take(seed_value: float, lure: bool) -> int:
	var v := -1
	for k in _wisp_views.size():
		if not _wisp_views[k].visible:
			v = k
			break
	if v < 0:
		var node := Node2D.new()
		node.set_script(FIRE_WISP)
		add_child(node)
		_wisp_views.append(node)
		v = _wisp_views.size() - 1
	_wisp_views[v].call("setup", seed_value, lure)
	return v


func _wisp_view_drop(v: int) -> void:
	if v >= 0 and v < _wisp_views.size():
		_wisp_views[v].call("release")
