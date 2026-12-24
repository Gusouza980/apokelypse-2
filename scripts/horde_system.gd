class_name HordeSystem
extends Node2D

## Horda comum em lote (CLAUDE.md 1.2; plano horda-em-lote, T5). Um nó para todos os inimigos
## comuns: estado em arrays paralelos, um _physics_process, swap-remove e handles com geração.
## Chefes, lendário e finale continuam sendo nós (wild_enemy.gd).
##
## Índice x handle: o índice `i` (0..count-1) muda quando alguém morre e o último ocupa a vaga.
## Quem guarda referência entre ticks guarda o handle (slot + geração) e o valida por index_of().
## Mortos ficam marcados com FLAG_DEAD até o fim do tick seguinte; só então são removidos e a grade
## é reconstruída. Assim os índices da grade continuam válidos entre um tick e outro.

const Wild := preload("res://scripts/wild_enemy.gd")
const FlowField := preload("res://scripts/flow_field.gd")

## Elenco fixo de teste: vale enquanto a cena não passa pelo RunLoader, que troca por um elenco sorteado
## (set_cast, plano horda-variada). As verificações e a stress_horde dependem dele ser sempre o mesmo.
const CAST_PATH := "res://data/wild_easy.json"
## As durações `d` das folhas estão em 1/60 s (CLAUDE.md 2.2).
const SHEET_TICKS_PER_SEC := 60.0
## Velocidade de referência da animação de andar: Walk toca a speed / 110 (wild_enemy, sem origem no web).
const WALK_ANIM_SPEED := 110.0
## Abaixo desta distância do jogador, o inimigo olha para baixo (wild_enemy).
const FACE_MIN_DIST := 4.0

const ANIM_IDLE := 0
const ANIM_WALK := 1
const ANIM_ATK := 2
const ANIMS_PER_SPECIES := 3
const ATK_ANIM_SPEED := 1.25
const FLAG_HOVERS := 1
const FLAG_WALK := 2  # anda neste tick (e toca a folha Walk)
const FLAG_DEAD := 4
const FLAG_PSYCHIC := 16  # tipo Psíquico: imune à confusão (type-status.js:43)
const FLAG_GRASS := 32  # tipo Planta: metade do Encharcado e do Drenado (type-status.js:38, 40)
const FLAG_ELECTRIC := 64  # tipo Elétrico: imune à Paralisia (type-status.js:39)
const FLAG_PACKED := 128 # nasceu com o campo cheio (reforçado: vida, dano e XP maiores)
const FLAG_FLYING := 256 # tipo Voador: metade da Cegueira (type-status.js:42)
const FLAG_GROUND := 512 # tipo Terra: imune ao Ancorado (type-status.js:41)
const FLAG_ROCK := 2048 # tipo Pedra: o poço do Fragmentado recebe metade (type-status.js noteDamage)
const FLAG_FAIRY := 4096 # tipo Fada: metade da Fraqueza (type-status.js:47)
const FLAG_STEEL := 8192 # tipo Aço: imune à Armadura rota (type-status.js:46)
const FLAG_DARK := 16384 # tipo Sombrio: metade da Anticura (type-status.js:45)
const FLAG_ICE := 32768 # tipo Gelo: metade do Frio (type-status.js FIELD cold)
const FLAG_FIGHT := 1024 # tipo Lutador: metade do Vulnerável (type-status.js:40)
const FLAG_AIRBORNE := 262144 # Voador ou Levitação (MapFx.is_airborne): ignora o chão do mapa (poças, água, lava)
const FLAG_SWIMS := 131072 # tipo Água ou Voador: anda na água sem perder velocidade
const FLAG_ATK := 65536 # tocando animação de ataque (Shoot ou Charge)
const FLAG_LOS := 8  # último teste de linha livre até o jogador deu livre (FlowField.LOS_EVERY)

## Personalidade da espécie (RunCast.behavior_of). Só as implementadas; o resto persegue (plano horda-variada).
const KIND_CHASE := 0
const KIND_CHARGER := 1
const KIND_BOMBER := 2
const KIND_JUMPER := 3
const KIND_RANGED := 4
const KIND_FAN := 5
const KIND_BEAMER := 6
const KIND_ZONER := 7
const KIND_RUNNER := 8
const KIND_SHIELDER := 9
const KIND_SUMMONER := 10
const KIND_OF := {"charger": KIND_CHARGER, "bomber": KIND_BOMBER, "jumper": KIND_JUMPER, "ranged": KIND_RANGED,
	"fan": KIND_FAN, "beamer": KIND_BEAMER, "zoner": KIND_ZONER, "runner": KIND_RUNNER, "shielder": KIND_SHIELDER,
	"summoner": KIND_SUMMONER}
## Papéis sorteados por indivíduo (RunCast.wild_role) e o nome que o RunCast usa para cada um.
const ROLE_NAMES: Array[String] = ["shielder", "summoner", "runner", "bomber"]
## Cor do marcador de apoio sobre a cabeça: escudeiro (azul) e invocador (roxo), como os ícones do web.
const SHIELDER_COLOR := Color("7fc8ff")
const SUMMONER_COLOR := Color("c47bff")
## Fases de quem tem personalidade (phase[i]): andando, mirando e investindo (charger), pavio aceso (bomber),
## agachando e no ar (jumper).
const PH_WALK := 0
const PH_AIM := 1
const PH_DASH := 2
const PH_FUSE := 3
const PH_WIND := 4
const PH_AIR := 5
## Resultado de _special: anda como sempre, fica parado mas ainda fere ao encostar, ou não anda nem fere.
const SP_NONE := 0
const SP_FROZEN := 1
const SP_SKIP := 2
const BOMB_COLOR := Color("ff7b3d")
const PLAYER_R := 12.0 # charmander.gd BODY_R
const TYPE_COLORS_PATH := "res://data/type_color.json"

const SLOT_BITS := 12  # até 4096 slots
const SLOT_MASK := (1 << SLOT_BITS) - 1
const GEN_MASK := 0x7FFFF  # handle cabe num int32 positivo

@export var capacity := 2048
## false = só simulação, sem HordeRender (para medir a simulação isolada).
@export var render := true

## Números dos comportamentos, lidos do elenco da run em set_cast (data/enemies.json "behaviors").
var _ch_trigger := 0.0
var _ch_aim := 0.0
var _ch_dash := 0.0
var _ch_dash_spd := 0.0
var _ch_rest := 0.0
var _bo_extra := 0.0
var _bo_fuse := 0.0
var _bo_r := 0.0
var _bo_dmg := 0.0
var _ju_trigger := 0.0
var _ju_first_lo := 0.0
var _ju_first_hi := 0.0
var _ju_cd_lo := 0.0
var _ju_cd_hi := 0.0
var _ju_retry := 0.0
var _ju_wind := 0.0
var _ju_air := 0.0
var _ju_r := 0.0
var _ju_delay := 0.0
var _ju_dmg := 0.0
var _ju_lift := 0.0
var _sh_first_lo := 0.0
var _sh_keep := 0.0
var _sh_retreat := 0.0
var _sh_retreat_spd := 0.0
var _sh_fan_k := 0.0
var _sh_spread_two := 0.0
var _sh_spread_three := 0.0
var _sh_spread_more := 0.0
var _sh_cap_one := 0.0
var _sh_cap_two := 0.0
var _sd_cd := 0.0
var _sd_first_lo := 0.0
var _sd_first_hi := 0.0
var _sd_count := 0
var _sd_radius := 0.0
var _sd_frac := 0.0
var _sd_dur := 0.0
var _su_cd := 0.0
var _su_range := 0.0
var _su_first_lo := 0.0
var _su_max := 0
var _su_per_cast := 0
var _su_cap_extra := 0
var _su_hp := 0.0
var _su_spd := 0.0
var _su_dmg := 0.0
var _su_spawn_x := 0.0
var _su_spawn_y := 0.0
var _rn_lead_max := 0.0
var _rn_lead_min_spd := 0.0
var _rn_hp := 0.0
var _rn_spd := 0.0
var _pl_vel := Vector2.ZERO
## Desvio para onde o jogador vai estar (corredor): _special devolve a mira adiantada.
var _sp_lead := Vector2.ZERO
var _shield_buf := PackedInt32Array()
var _beam_len := 0.0
var _beam_w := 0.0
var _beam_delay := 0.0
var _beam_dmg := 0.0
var _zone_r := 0.0
var _zone_delay := 0.0
var _zone_dmg := 0.0
var _zone_sx := 0.0
var _zone_sy := 0.0
## Tempo da run (RunDirector.time) no tick: o leque abre com o tempo.
var _run_time := 0.0
## Os que atacam de longe recuam em linha reta quando você chega perto: _special pede o passo mesmo encostado.
var _sp_retreat := false
var shots: EnemyShots
## Saída de _special para o passo normal de tick: direção e fator de velocidade da investida.
var _sp_dir := Vector2.ZERO
var _sp_spd := 1.0
var hazards: HazardSystem
var _type_colors: Dictionary

## Elenco sorteado da run (RunCast), ou null com o elenco fixo de teste. Quem sorteia a espécie e a escala é o EasyPhase.
var run_cast: RunCast

# --- Espécies, convertidas uma vez de wild_easy.json (ou do elenco da run, em set_cast) --------
var species_dex := PackedInt32Array()
var species_name: Array[String] = []
var species_hp := PackedFloat64Array()
var species_spd := PackedFloat64Array()
var species_dmg := PackedFloat64Array()
var species_xp := PackedInt32Array()
## Defesa da espécie contra golpes do jogador, 2 fatores por espécie [físico, especial] (Stats.guards_of_dex), e o
## lado forte dela (Stats.PHYSICAL ou Stats.SPECIAL) para o dano que ela causa ao jogador.
var species_guard := PackedFloat32Array()
var species_side := PackedInt32Array()
var species_flags := PackedInt32Array()
## Personalidade (KIND_*) e cor do tipo principal (cor dos avisos no chão) da espécie.
var species_kind := PackedInt32Array()
var species_color := PackedColorArray()
## Dos que atacam de longe (kind 4 a 7): dano do disparo, recarga (s), alcance (px), tiros do leque e zonas do zoner.
var species_shot_dmg := PackedFloat32Array()
var species_shot_cd := PackedFloat32Array()
var species_range := PackedFloat32Array()
var species_fan_n := PackedInt32Array()
var species_zones := PackedInt32Array()
## Espécie da cria do invocador (índice em species_*), ou -1: a própria espécie serve de cria.
var species_minion := PackedInt32Array()
## Tipos da espécie como índices do Journal (missões "derrote N do tipo X"); -1 = nenhum.
var species_type_a := PackedInt32Array()
var species_type_b := PackedInt32Array()
## Tipos da espécie em bits (MapFx.pair_mask): imunidades das mecânicas do chão do mapa (plano 2026-12-11-mapas-interativos).
var species_tmask := PackedInt32Array()
## Nome da folha de ataque da espécie ("Shoot" ou "Charge") e se ela foi carregada (1 = sim, 0 = só Idle/Walk).
var species_atk_anim: Array[String] = []
var species_has_atk := PackedByteArray()
## Autoload Journal, guardado uma vez (abates vão para as missões; plano diario-missoes, T2).
var _journal: Node
# Folhas: índice = espécie * ANIMS_PER_SPECIES + ANIM_*.
var sheet_w := PackedInt32Array()
var sheet_h := PackedInt32Array()
var sheet_n := PackedInt32Array()
var sheet_rows := PackedInt32Array()
var sheet_ax := PackedFloat32Array()
var sheet_ay := PackedFloat32Array()
var sheet_dur_start := PackedInt32Array()
var sheet_dur_count := PackedInt32Array()
var sheet_durs := PackedFloat64Array()

# --- Entidades (índices 0..count-1) -------------------------------------------------------------
var count := 0
var pos := PackedVector2Array()
# Tempos e vida em 64 bits, como o float do wild_enemy: o porte fica idêntico tick a tick.
var hp := PackedFloat64Array()
var max_hp := PackedFloat64Array()
var speed := PackedFloat64Array()
var touch := PackedFloat64Array()
var touch_cd := PackedFloat64Array()
## Quadro físico do último toque no jogador (-1 = nunca); o modo Defensor dos companheiros foca quem acabou de ferir.
var hit_frame := PackedInt32Array()
var _threat_buf := PackedInt32Array()
var _blaze_buf := PackedInt32Array()
## Iscas (Substituto): inimigos a até o raio de uma andam e atacam nela, sem ferir o jogador. Vagas fixas.
const LURES := 8
var _lure_at := PackedVector2Array()
var _lure_r2 := PackedFloat32Array()
var _lure_n := 0
var flash := PackedFloat64Array()
var burn_left := PackedFloat64Array()
## Paralisia restante (s): não anda nem fere enquanto > 0 (enemy.js applyStun; plano
## golpes-eletrico-normal, T1).
var stun := PackedFloat64Array()
## Estados de tipo (plano golpes-psiquico-veneno, T1; números em data/balance.json "status"):
## veneno (acúmulos, tempo, próximo tique, Gravemente envenenado, Corroído), resto fracionário dos
## danos ao longo do tempo (a horda fere em inteiros), confusão (acúmulos, tempo, passo e ângulo do
## andar torto) e Desvarío (tempo, próximo estalo, dano do estalo, carência).
var poison := PackedInt32Array()
var poison_left := PackedFloat64Array()
var poison_tick := PackedFloat64Array()
var bad_poison := PackedInt32Array()
var corrode_left := PackedFloat64Array()
var dot_acc := PackedFloat64Array()
var conf := PackedInt32Array()
var conf_left := PackedFloat64Array()
var conf_step := PackedFloat64Array()
var conf_ang := PackedFloat64Array()
var desv_left := PackedFloat64Array()
var desv_tick := PackedFloat64Array()
var desv_dmg := PackedFloat64Array()
var desv_cd := PackedFloat64Array()
## Lentidão (fator e tempo) e "segura a confusão" (Sala Invertida): plano golpes-psiquico-veneno, T3.
var slow := PackedFloat64Array()
var slow_left := PackedFloat64Array()
var conf_hold := PackedFloat64Array()
## Encharcado, Paralisia e Drenado (plano estados-de-tipo, T1): acúmulos e tempo; o Drenado tem o
## próximo tique (o resto fracionário do dano vai em dot_acc, como o veneno).
var soak := PackedInt32Array()
var soak_left := PackedFloat64Array()
## Ancorado (Terra): acúmulos e tempo (plano golpes-terra, T1).
var rooted := PackedInt32Array()
var rooted_left := PackedFloat64Array()
## Vulnerável (Lutador): acúmulos e tempo (plano golpes-lutador, T1).
## Fraqueza (Fada): acúmulos e tempo (plano golpes-fada, T1).
var weak := PackedInt32Array()
var weak_left := PackedFloat64Array()
## Ímã e Armadura rota (Aço): acúmulos e tempo (plano golpes-aco, T1).
var magnet := PackedInt32Array()
var magnet_left := PackedFloat64Array()
var brk := PackedInt32Array()
var brk_left := PackedFloat64Array()
## Anticura e Medo (Sombrio): acúmulos, tempo, medo restante e carência até o próximo susto (plano golpes-sombrio, T1).
## Maldição (Fantasma): acúmulos (até 4), tempo, próximo tique de 1 s, dano de cada acúmulo e o perfil do golpe (nome no resumo; plano golpes-fantasma, T1).
var hexc := PackedInt32Array()
var hexc_left := PackedFloat64Array()
var hexc_tick := PackedFloat64Array()
var hexc_pow := PackedFloat32Array()
var hexc_prof := PackedInt32Array()
var curse := PackedInt32Array()
var curse_left := PackedFloat64Array()
var fear_left := PackedFloat64Array()
var fear_cool := PackedFloat64Array()
var vuln := PackedInt32Array()
var vuln_left := PackedFloat64Array()
## Ferida (Dragão): tempo restante em s (0 = sem Ferida; cap 1, 4 s, plano golpes-dragao T1).
var wound_left := PackedFloat32Array()
## Agrupados (Onda de Vácuo evoluída): tempo restante; os golpes de área do Lutador batem mais forte (plano golpes-lutador, T4).
var group_t := PackedFloat32Array()
## Fragmentado (Pedra): acúmulos, tempo, poço de dano recebido e espera do estouro (plano golpes-pedra, T1).
var shat := PackedInt32Array()
var shat_left := PackedFloat32Array()
var shat_pool := PackedFloat32Array()
var shat_cd := PackedFloat32Array()
var stuck := PackedByteArray() ## pedras cravadas pela Rajada de Pedras
## Cegueira (Voador): os tiros do inimigo saem tortos.
var blind := PackedInt32Array()
var blind_left := PackedFloat64Array()
var para := PackedInt32Array()
var para_left := PackedFloat64Array()
## Frio (Gelo, golpes-gelo T1): acúmulos, tempo que falta e quebradiço (1 = o próximo golpe físico ou de Pedra bate mais forte).
var cold := PackedInt32Array()
var cold_left := PackedFloat64Array()
var brittle := PackedInt32Array()
var leech := PackedInt32Array()
var leech_left := PackedFloat64Array()
var leech_tick := PackedFloat64Array()
## Cura do jogador pelo Drenado somada no tique e aplicada uma vez no fim.
var _heal_acc := 0.0
var anim_t := PackedFloat64Array()
## Tempo desde o último teste de linha livre até o jogador; INF = nunca testou.
var los_age := PackedFloat64Array()
## Rezagado (plano 2026-12-08-mapa-infinito; web entities/enemy.js:1528-1541): tempo fora da vista ficando para trás.
var lag_t := PackedFloat32Array()
var species := PackedInt32Array()
## Personalidade em andamento: fase (PH_*), tempo da fase, recarga da habilidade, e dois vetores (investida: a
## direção em ai_a; salto: origem em ai_a e alvo em ai_b). `lift` ergue o sprite no salto (px de mundo).
var phase := PackedInt32Array()
var phase_t := PackedFloat64Array()
var skill_cd := PackedFloat64Array()
var ai_a := PackedVector2Array()
var ai_b := PackedVector2Array()
var lift := PackedFloat32Array()
## Personalidade deste inimigo (KIND_*): a da espécie, ou o papel sorteado no nascimento.
var kind := PackedInt32Array()
## Escudo que absorve dano antes da vida e o tempo que falta para ele cair (escudeiro, enemy.js:1078).
var shield := PackedFloat64Array()
var shield_t := PackedFloat64Array()
## Cria do invocador: handle do dono (-1 sem dono) e quantas crias vivas o invocador tem.
var summoner_of := PackedInt32Array()
var minions := PackedInt32Array()
var burn_stacks := PackedInt32Array()
## Grupo da Infestação (Combat.infest), 0 = fora.
var infest := PackedInt32Array()
var facing := PackedInt32Array()
var frame := PackedInt32Array()
var flags := PackedInt32Array()
var handle := PackedInt32Array()

var grid: SpatialGrid
## Lado da grade espacial (px): o tamanho do mapa antigo; quem estiver além cai na célula da borda (continua certo).
const GRID_SIZE := Vector2(4096, 3072)
## Guardada pela fenda: não anda, não aparece e o Combat não a enxerga.
var stashed := false
var renderer: HordeRender

# --- Slots dos handles ---------------------------------------------------------------------------
var _index_of_slot := PackedInt32Array()  # slot -> índice, -1 se livre
var _slot_gen := PackedInt32Array()
var _free_slots := PackedInt32Array()
var _free_top := 0
var _dead := 0

var _player: Node2D
## Visual da paralisia (plano golpes-eletrico-normal, T3b).
const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const RockFx := preload("res://scripts/rock_fx.gd")
const DragonFx := preload("res://scripts/dragon_fx.gd")
const FairyFx := preload("res://scripts/fairy_fx.gd")
const SteelFx := preload("res://scripts/steel_fx.gd")
const DarkFx := preload("res://scripts/dark_fx.gd")
const GhostFx := preload("res://scripts/ghost_fx.gd")
const IceFx := preload("res://scripts/ice_fx.gd")
const STUN_FX_EVERY := 12 ## medido: a cada 6 custava ~0,1 ms com a horda cheia de paralisados
const STUN_FX_LIFT := 14.0
## Tontura sobre o confuso (visual, golpes-psiquico-veneno T3); vive um pouco mais que o intervalo
## do indicador (STATUS_FX_EVERY) para não piscar.
const DAZE_LIFE := 0.22
const DAZE_LIFT := 30.0
const DAZE_SIZE := Vector2(24, 10)
const SNAP_PX := 64.0
## Indicador de estado (plano estados-de-tipo, T2): um por inimigo, o de maior prioridade (web DRAW:
## confusão > paralisia > drenado > veneno > cegueira > encharcado), renovado a cada 12 tiques, escalonado.
## Veneno, Cegueira e Encharcado têm animação mais longa: só a cada 3ª renovação.
const STATUS_FX_EVERY := 12
const STATUS_FX_SLOW := 3
const STATUS_LIFE := 0.22
var _fx_target := Vector2.ZERO ## só o desenho (golpes-sombrio, T6): o jogador neste tique, para a marca acompanhar quem anda
const DRIP_LIFE := 0.6
const SPARK_SIZE := Vector2(28, 28)
const SEED_SIZE := Vector2(24, 32)
const DRIP_SIZE := Vector2(22, 36)
const LEECH_MOTE := Color(0.6, 1.0, 0.5)
const LEECH_MOTE_EVERY := 3 ## fios de vida: 1 em cada 3 inimigos drenados, a cada tique do Drenado
const LOCK_COLOR := Color(1.0, 0.95, 0.5)
## Bolhas sobre o envenenado (visual, golpes-psiquico-veneno T4).
const BUBBLE_LIFE := 0.5
const BUBBLE_LIFT := 22.0
const BUBBLE_SIZE := Vector2(16, 24)
## Cegueira (visual, golpes-voador T5): faixa de vento girando na altura dos olhos, na vez das animações longas; vive um
## pouco mais que o intervalo (36 tiques) para não piscar. Prioridade do web: abaixo do veneno, acima do Encharcado.
const BLIND_LIFE := 0.66
const BLIND_LIFT := 26.0
const BLIND_SIZE := Vector2(30, 16)
## Ancorado (plano golpes-terra, T5): crosta de terra nos pés, entre a Cegueira e o Encharcado (root pri 35 no web);
## vive um pouco mais que a batida lenta (36 quadros) para não piscar.
const ROOT_LIFE := 0.62
const ROOT_LIFT := 4.0 ## os pés ficam 6 px abaixo do centro do quad (fx_earth.gdshader, modo 30)
const ROOT_SIZE := Vector2(40, 36)
## Vulnerável (plano golpes-lutador, T5): escudo rachado sobre a cabeça com um ponto por acúmulo (até 8), acima da Cegueira
## (vuln pri 50 no web); vive um pouco mais que a batida lenta para não piscar. Agrupados: anel que se fecha no pé, na batida
## lenta, fora da fila (marca curta, aparece junto do indicador).
const VULN_LIFE := 0.62
const VULN_LIFT := 44.0
const VULN_SIZE := Vector2(34, 18)
const GROUP_LIFE := 0.62
const GROUP_SIZE := Vector2(44, 24)
const STUN_FX_COLOR := Color(0.7, 0.85, 1.0)
var _fx_tick := 0
## Nível do jogador no tique (fórmula do veneno), lido uma vez por tique.
var _lvl := 1
## Buffer do estalo do Desvarío (consulta de vizinhos sem alocar).
var _snap_buf := PackedInt32Array()
const POISON_NAME := "Veneno"
const LEECH_NAME := "Drenado"
const DESV_NAME := "Desvarío"
var _field: FlowField
var _run: Node
var _world: Node


func _ready() -> void:
	add_to_group("horde")
	_load_cast()
	_allocate()
	# Grade de GRID_SIZE px re-centrada no jogador a cada tique (mapa infinito; plano 2026-12-08-mapa-infinito).
	grid = SpatialGrid.new(Rect2(-GRID_SIZE * 0.5, GRID_SIZE), capacity)
	_snap_buf.resize(Combat.MAX_REFS)
	_shield_buf.resize(512)
	Combat.desv_reset()
	Combat.infest.reset()
	Combat.terrain.reset()
	_refresh_refs()
	# Mesma camada do wild_enemy: acima do chão e das árvores, em ordem de Y entre si (Q1).
	z_index = 1
	hazards = HazardSystem.new()
	hazards.name = "Perigos"
	add_child(hazards)
	shots = EnemyShots.new()
	shots.name = "Tiros"
	add_child(shots)
	if render:
		renderer = HordeRender.new()
		renderer.name = "Render"
		renderer.setup(self)
		add_child(renderer)


func _physics_process(delta: float) -> void:
	if not stashed:
		tick(delta)


## A fenda guarda a horda comum enquanto o jogador luta na arena (rift_system._stash).
func set_stashed(value: bool) -> void:
	stashed = value
	visible = not value


## Remove todos sem loot nem abate (cinemática do Mewtwo). Handles antigos morrem.
func clear() -> void:
	for i in count:
		if (flags[i] & FLAG_DEAD) == 0:
			_leave_infest(i)
			var slot := handle[i] & SLOT_MASK
			_slot_gen[slot] = (_slot_gen[slot] + 1) & GEN_MASK
			flags[i] |= FLAG_DEAD
			_dead += 1
	_compact()
	_recenter_grid()
	grid.rebuild(pos, count)


## Rezagados (web entities/enemy.js:1528-1541 e systems/spawner.js ahead:303-312). Com o mapa infinito o jogador pode
## correr para longe da horda; quem fica a mais de STRAGGLER_FAR px, ou passa LAG_T s fora da vista ficando para trás
## (atrás do movimento do jogador, que anda a mais de 40 px/s), volta a nascer à frente dele, no anel fora da tela
## (EasyPhase.ring_point). Ninguém que esteja à vista some.
const STRAGGLER_FAR := 1400.0
const LAG_T := 2.5
const SEEN_PAD := 60.0


func _stragglers(delta: float, has_player: bool) -> void:
	if not has_player or count == 0:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var view := get_viewport().get_visible_rect().size / cam.zoom.x
	var center := cam.get_screen_center_position()
	var seen := Rect2(center - view * 0.5, view).grow(SEEN_PAD)
	var outer := view.length() * 0.5 + EasyPhase.RING_PAD + 40.0
	var me := _player.global_position
	var far2 := STRAGGLER_FAR * STRAGGLER_FAR
	var r2 := outer * outer
	var sp := _pl_vel.length()
	for i in count:
		if (flags[i] & FLAG_DEAD) != 0:
			continue
		var off := pos[i] - me
		var d2 := off.length_squared()
		if d2 <= far2:
			if d2 <= r2 or seen.has_point(pos[i]):
				lag_t[i] = 0.0
				continue
			if sp > 40.0 and off.dot(_pl_vel) < -0.2 * sqrt(d2) * sp:
				lag_t[i] += delta
		if lag_t[i] > LAG_T or d2 > far2:
			lag_t[i] = 0.0
			var flies := (flags[i] & FLAG_HOVERS) != 0
			var a0 := _pl_vel.angle() if sp > 20.0 else Rng.spawn.randf() * TAU
			pos[i] = EasyPhase.ring_point(get_tree(), Rng.spawn, flies, a0 + Rng.spawn.randf_range(-0.9, 0.9))
			phase[i] = PH_WALK
			phase_t[i] = 0.0
			lift[i] = 0.0
			los_age[i] = INF


## A grade espacial segue o jogador (a horda vive em volta dele).
func _recenter_grid() -> void:
	if _player != null and is_instance_valid(_player):
		grid.recenter(_player.global_position)


## Drenado: cura o jogador com metade do dano, sem passar da vida máxima.
func _heal_player(amount: float) -> void:
	if _player == null or not is_instance_valid(_player) or bool(_player.get("down")):
		return
	var cur := float(_player.get("hp"))
	_player.set("hp", minf(float(_player.get("max_hp")), cur + amount))


## Cancela o golpe que o inimigo está preparando (enemy.js cancelAttack; Tornado de Folhas evoluído): mira,
## investida, pavio e salto voltam ao passo, e os avisos dele no chão somem.
func cancel_special(i: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0:
		return
	var warned := hazards.count
	hazards.cancel_from(handle[i])
	var stopped := hazards.count < warned
	if phase[i] != PH_WALK:
		phase[i] = PH_WALK
		phase_t[i] = _ch_rest
		lift[i] = 0.0
		stopped = true
	# Desenho (visual das evoluções): marca curta sobre quem de fato teve o golpe interrompido; no máximo
	# CUT_FX_CAP por quadro de física.
	if stopped:
		var frame := Engine.get_physics_frames()
		if frame != _cut_frame:
			_cut_frame = frame
			_cut_n = 0
		if _cut_n < CUT_FX_CAP:
			_cut_n += 1
			Fx.spawn(get_tree(), Fx.E_CUT, pos[i] - Vector2(0, CUT_LIFT), Vector2(30, 30), 0.45)


const CUT_FX_CAP := 8
const CUT_LIFT := 34.0 ## acima da cabeça de um inimigo comum
var _cut_frame := -1
var _cut_n := 0


## Quantos estão vivos agora (os marcados como mortos saem no próximo tick).
func alive_count() -> int:
	return count - _dead


func species_count() -> int:
	return species_dex.size()


func species_index(dex: int) -> int:
	return species_dex.find(dex)


## Primeira recarga: saltador e escudeiro esperam 1 a 4 s; quem atira de longe, de 0,3 s até a recarga da espécie;
## o invocador, de 0,3 a 7 s.
func _first_cd(k: int, sid: int) -> float:
	if k == KIND_JUMPER:
		return Rng.horde.randf_range(_ju_first_lo, _ju_first_hi)
	if k == KIND_SHIELDER:
		return Rng.horde.randf_range(_sd_first_lo, _sd_first_hi)
	if k == KIND_SUMMONER:
		return Rng.horde.randf_range(_su_first_lo, _su_cd)
	if k >= KIND_RANGED and k <= KIND_ZONER:
		return Rng.horde.randf_range(_sh_first_lo, maxf(_sh_first_lo, species_shot_cd[sid]))
	return 0.0


## Cria um inimigo da espécie `sid` (índice em wild_easy.json). Devolve o handle, ou -1 se cheio.
## `hp_mul`, `dmg_mul` e `spd_mul`: escala do tempo da run (RunCast); 1 = valores da espécie.
## `role`: KIND_* sorteado para este indivíduo (RunCast.wild_role), ou -1 para a personalidade da espécie.
## `packed`: nasce reforçado (spawner.js:153): vida, dano e, ao morrer, XP maiores, e o contorno no desenho.
func spawn(sid: int, at: Vector2, hp_mul: float = 1.0, dmg_mul: float = 1.0, spd_mul: float = 1.0, role: int = -1, packed: bool = false) -> int:
	if count >= capacity or sid < 0 or sid >= species_dex.size():
		return -1
	_free_top -= 1
	var slot := _free_slots[_free_top]
	var i := count
	count += 1
	_index_of_slot[slot] = i
	handle[i] = (_slot_gen[slot] << SLOT_BITS) | slot
	pos[i] = at
	species[i] = sid
	max_hp[i] = species_hp[sid] * hp_mul
	hp[i] = max_hp[i]
	speed[i] = species_spd[sid] * spd_mul * RunConfig.enemy_spd_mul()
	touch[i] = species_dmg[sid] * dmg_mul
	touch_cd[i] = 0.0
	hit_frame[i] = -1
	flash[i] = 0.0
	burn_left[i] = 0.0
	stun[i] = 0.0
	poison[i] = 0
	poison_left[i] = 0.0
	poison_tick[i] = 0.0
	bad_poison[i] = 0
	corrode_left[i] = 0.0
	dot_acc[i] = 0.0
	conf[i] = 0
	conf_left[i] = 0.0
	conf_step[i] = 0.0
	conf_ang[i] = 0.0
	desv_left[i] = 0.0
	desv_tick[i] = 0.0
	desv_dmg[i] = 0.0
	desv_cd[i] = 0.0
	slow[i] = 0.0
	slow_left[i] = 0.0
	conf_hold[i] = 0.0
	soak[i] = 0
	soak_left[i] = 0.0
	rooted[i] = 0
	rooted_left[i] = 0.0
	vuln[i] = 0
	vuln_left[i] = 0.0
	weak[i] = 0
	weak_left[i] = 0.0
	magnet[i] = 0
	magnet_left[i] = 0.0
	brk[i] = 0
	brk_left[i] = 0.0
	curse[i] = 0
	curse_left[i] = 0.0
	hexc[i] = 0
	hexc_left[i] = 0.0
	hexc_tick[i] = 0.0
	hexc_pow[i] = 0.0
	hexc_prof[i] = -1
	fear_left[i] = 0.0
	fear_cool[i] = 0.0
	wound_left[i] = 0.0
	group_t[i] = 0.0
	shat[i] = 0
	shat_left[i] = 0.0
	shat_pool[i] = 0.0
	shat_cd[i] = 0.0
	stuck[i] = 0
	blind[i] = 0
	blind_left[i] = 0.0
	para[i] = 0
	para_left[i] = 0.0
	cold[i] = 0
	cold_left[i] = 0.0
	brittle[i] = 0
	leech[i] = 0
	leech_left[i] = 0.0
	leech_tick[i] = 0.0
	burn_stacks[i] = 0
	infest[i] = 0
	phase[i] = PH_WALK
	phase_t[i] = 0.0
	kind[i] = species_kind[sid] if role < 0 else role
	shield[i] = 0.0
	shield_t[i] = 0.0
	summoner_of[i] = -1
	minions[i] = 0
	if role == KIND_RUNNER:
		# Papel de corredor num indivíduo: velocidade 1,6x e vida 0,7x (enemy.js:225-228).
		speed[i] *= _rn_spd
		max_hp[i] = float(roundi(max_hp[i] * _rn_hp))
		hp[i] = max_hp[i]
	skill_cd[i] = _first_cd(kind[i], sid)
	lift[i] = 0.0
	anim_t[i] = 0.0
	los_age[i] = INF
	lag_t[i] = 0.0
	frame[i] = 0
	facing[i] = 0
	flags[i] = species_flags[sid]
	if packed:
		flags[i] |= FLAG_PACKED
		max_hp[i] = float(roundi(max_hp[i] * Balance.packed_hp))
		hp[i] = max_hp[i]
		touch[i] *= Balance.packed_dmg
	return handle[i]


## Índice atual do handle, ou -1 se ele morreu (ou nunca existiu).
## Inimigo a focar para defender `center` (o jogador): entre os de até `radius` px, o mais perto de `center` que tocou
## no jogador nos últimos `window` quadros; sem nenhum assim, o mais perto de `center`. Devolve o handle ou
## Combat.NONE. Modo Defensor dos companheiros (plano companheiros-captura, T2).
func threat_ref(center: Vector2, radius: float, window: int) -> int:
	if _threat_buf.is_empty():
		_threat_buf.resize(512)
	var n := grid.query_circle(center, radius, _threat_buf)
	var now := Engine.get_physics_frames()
	var best_hit := -1
	var best_hit_d := INF
	var best_any := -1
	var best_any_d := INF
	for k in n:
		var i := _threat_buf[k]
		if (flags[i] & FLAG_DEAD) != 0:
			continue
		var d := center.distance_squared_to(pos[i])
		if d < best_any_d:
			best_any_d = d
			best_any = i
		if hit_frame[i] >= 0 and now - hit_frame[i] <= window and d < best_hit_d:
			best_hit_d = d
			best_hit = i
	var pick := best_hit if best_hit >= 0 else best_any
	return handle[pick] if pick >= 0 else -1


func index_of(h: int) -> int:
	if h < 0:
		return -1
	var slot := h & SLOT_MASK
	if slot >= _slot_gen.size() or (h >> SLOT_BITS) != _slot_gen[slot]:
		return -1
	var i := _index_of_slot[slot]
	if i < 0 or (flags[i] & FLAG_DEAD) != 0:
		return -1
	return i


func is_alive(h: int) -> bool:
	return index_of(h) >= 0


## Empurrão radial (ondas do grito do elite, plano 2026-12-08-elites E3): afasta de `origin` os selvagens da horda a menos
## de `reach` px, `push` px × (1 − d / `radius`) cada (a força cai com a distância). Sem dano. Um laço sobre os arrays, sem
## alocação; a raiz só sai para quem está dentro do alcance (precisa da direção). Quem não voa não entra em muro: o passo
## cai pela metade ou não sai. Devolve quantos andaram.
func shockwave(origin: Vector2, reach: float, radius: float, push: float) -> int:
	var r2 := reach * reach
	var moved := 0
	for i in count:
		var f := flags[i]
		if (f & FLAG_DEAD) != 0:
			continue
		var p := pos[i]
		var d2 := origin.distance_squared_to(p)
		if d2 >= r2 or d2 < 0.25:
			continue
		var d := sqrt(d2)
		var k := push * (1.0 - d / radius)
		if k <= 0.0:
			continue
		var step := (p - origin) * (k / d)
		var hover := (f & FLAG_HOVERS) != 0
		var to := p + step
		if not Wild.can_step(to, hover):
			to = p + step * 0.5
			if not Wild.can_step(to, hover):
				continue
		pos[i] = to
		moved += 1
	return moved


## Mesma matemática de wild_enemy.hurt para um inimigo comum. `echo`: cópia da Infestação, que não se reparte
## de novo (a trava está em Combat.infest.share) e tem número próprio.
func hurt(i: int, amount: float, nome: String = "", echo: bool = false) -> void:
	# Lê e consome a marca de crítico já na entrada: uma morte em cadeia (explosão) não a herda.
	var crit := Combat.take_crit()
	var brown := Combat.take_root_hit()
	if (flags[i] & FLAG_DEAD) != 0:
		return
	# Vulnerável: todo dano recebido × (1 + 0,04 × acúmulos), menos a cópia da Infestação (enemy.js hurt).
	if vuln[i] > 0 and not echo:
		amount *= 1.0 + Balance.vuln_dmg_per * Mastery.vuln_mul * float(vuln[i])
	if OlivineBeacon.live != null: # Ginásio de Olivine: o Aço no facho do farol
		amount = maxf(1.0, amount * OlivineBeacon.live.guard(handle[i]))
	if amount < 1.0:
		return
	var dealt := maxi(1, int(amount))
	if shield[i] > 0.0:
		# O escudo absorve primeiro; o que passa dele fere a vida (enemy.js:313-320).
		var absorb_mul := brk_absorb(i) # Armadura rota: o escudo absorve menos
		var absorbed := minf(shield[i] * absorb_mul, float(dealt))
		shield[i] -= absorbed / absorb_mul
		if absorbed >= float(dealt):
			flash[i] = 0.05
			return
		dealt = maxi(1, dealt - int(absorbed))
	# Dano real para o resumo do fim de run (sem o excesso que mata; plano hud-fim-de-run, T2).
	var taken := minf(float(dealt), maxf(hp[i], 0.0))
	DamageMeter.add(nome, taken)
	var group := infest[i]
	hp[i] -= float(dealt)
	if shat[i] > 0 and not echo:
		_shat_note(i, taken)
	flash[i] = Balance.hit_flash
	if DamageNumbers.enabled:
		if echo:
			DamageNumbers.emit(get_tree(), pos[i] + Wild.FLOATER_OFFSET, "-%d" % int(taken), 14, Combat.Infestation.COLOR, true)
		elif crit:
			DamageNumbers.emit_crit(get_tree(), pos[i], pos[i] + Wild.FLOATER_OFFSET, "%s  -%d!" % [nome, dealt])
		elif brown:
			DamageNumbers.emit(get_tree(), pos[i] + Wild.FLOATER_OFFSET, "%s  -%d" % [nome, dealt], 16, Combat.ROOT_NUM_COLOR, true)
		else:
			# Golpe de Dragão com a regra do tipo acima de ×1,15: número violeta (golpes-dragao, T6; vida de antes do acerto).
			var lost := 1.0 - (hp[i] + float(dealt)) / maxf(max_hp[i], 1.0) + (Balance.wound_lost if wound_left[i] > 0.0 else 0.0)
			var violet := DragonFx.violet_num(nome, clampf(lost, 0.0, 1.0), Balance.dragon_lost_k)
			DamageNumbers.emit(get_tree(), pos[i] + Wild.FLOATER_OFFSET, "%s  -%d" % [nome, dealt], 16, DragonFx.NUM_COLOR if violet else Wild.FLOATER_COLOR, true)
	var own := handle[i]
	if hp[i] <= 0.0:
		_kill(i)
	# Depois da morte: quem morreu já saiu do grupo, e o golpe que mata ainda se reparte.
	if group != 0 and not echo:
		Combat.infest.share(group, own, taken, pos[i])


## Areia e neve (plano 2026-12-08-clima): cada inimigo comum que não é imune perde `frac` da vida máxima + `flat`. Percorre de
## trás para frente porque a morte troca o morto pelo último. Sem número flutuante nem resumo de dano (o web também não mostra).
func weather_chip(frac: float, flat: float) -> void:
	for i in range(count - 1, -1, -1):
		if (flags[i] & FLAG_DEAD) != 0:
			continue
		var sid := species[i]
		if not Weather.hurts(species_type_a[sid], species_type_b[sid]):
			continue
		hp[i] -= max_hp[i] * frac + flat
		flash[i] = 0.05
		if hp[i] <= 0.0:
			_kill(i)


func ignite(i: int, stacks: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0:
		return
	burn_stacks[i] += maxi(1, stacks)
	burn_left[i] = maxf(burn_left[i], Balance.burn_first_tick)


## Paralisa por `s` s (o maior tempo vence, como enemy.js applyStun).
func stun_for(i: int, s: float) -> void:
	if (flags[i] & FLAG_DEAD) != 0:
		return
	stun[i] = maxf(stun[i], s)


# ---------------------------------------------------------------- estados de tipo (T1)

## Envenena (enemy.js applyPoison): +n acúmulos até o teto, renova o tempo. O próximo tique não é
## reiniciado: o primeiro veneno fere no tique seguinte, como no web (poisonTick começa em 0).
func poison_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	poison[i] = mini(Balance.poison_cap, poison[i] + n)
	poison_left[i] = Balance.poison_dur * Mastery.poison_dur


## Gravemente envenenado (Tóxico): +10% por ponto no tique do veneno; some com o veneno.
func bad_poison_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	bad_poison[i] = mini(Balance.bad_poison_cap, bad_poison[i] + n)


## Corroído (Spray Ácido): o tique do veneno faz ×1,5 por `s` s.
func corrode(i: int, s: float) -> void:
	if (flags[i] & FLAG_DEAD) != 0:
		return
	corrode_left[i] = maxf(corrode_left[i], s)


## Confusão (type-status.js applyLocal): +n até o teto, renova o tempo; Psíquico é imune. Ao chegar
## ao teto, entra em Desvarío com metade de `dmg` (o golpe que fechou).
func conf_add(i: int, n: int, dmg: float, dur_add := 0.0) -> void:
	if (flags[i] & (FLAG_DEAD | FLAG_PSYCHIC)) != 0 or n <= 0:
		return
	var prev := conf[i]
	conf[i] = mini(Balance.conf_cap, prev + n)
	conf_left[i] = Balance.conf_dur * Mastery.conf_dur + dur_add
	if prev < Balance.conf_cap and conf[i] >= Balance.conf_cap:
		_desv_start(i, dmg)


## Lentidão (enemy.js applySlow): o maior fator e o maior tempo valem.
func slow_add(i: int, factor: float, s: float) -> void:
	if (flags[i] & FLAG_DEAD) != 0:
		return
	slow[i] = maxf(slow[i], factor)
	slow_left[i] = maxf(slow_left[i], s)


## Acúmulos de um estado de tipo depois da resistência (type-status.js resistStacks): imune = 0;
## metade = ceil(n / 2) (com n = 1, continua 1).
static func _resist(n: int, half: bool) -> int:
	return ceili(float(n) * 0.5) if half else n


## Encharcado (type-status.js applyLocal 'soak'): soma até 6 e renova 4 s.
func soak_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	soak[i] = mini(Balance.soak_cap, soak[i] + _resist(n, (flags[i] & FLAG_GRASS) != 0))
	soak_left[i] = Balance.soak_dur * Mastery.soak_dur


## Ancorado (type-status.js applyLocal 'root'): soma até 6 e renova 4 s. Terra é imune.
func root_add(i: int, n: int) -> void:
	if (flags[i] & (FLAG_DEAD | FLAG_GROUND)) != 0 or n <= 0:
		return
	rooted[i] = mini(Balance.root_cap, rooted[i] + n)
	rooted_left[i] = Balance.root_dur


## Vulnerável (type-status.js applyLocal 'vuln'): soma até 8 e renova 3 s. Lutador recebe metade.
func vuln_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	vuln[i] = mini(Balance.vuln_cap, vuln[i] + _resist(n, (flags[i] & FLAG_FIGHT) != 0))
	vuln_left[i] = Balance.vuln_dur


## Fraqueza (type-status.js applyLocal 'weak'): soma até 6 e renova 4 s. Fada recebe metade.
func weak_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	weak[i] = mini(Balance.weak_cap, weak[i] + _resist(n, (flags[i] & FLAG_FAIRY) != 0))
	weak_left[i] = Balance.weak_dur


## Quanto do dano o inimigo ainda causa (type-status.js outgoingMul): 1 sem Fraqueza, no mínimo `weak_floor`.
func weak_mul(i: int) -> float:
	return 1.0 if weak[i] <= 0 else maxf(Balance.weak_floor, 1.0 - Balance.weak_per * Mastery.weak_mul * float(weak[i]))


## Ladrão: solta uma gema extra do inimigo `i` com `thief_xp` do XP dele (a gema normal vem na morte).
func drop_stolen_gem(i: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0:
		return
	if _world == null or not is_instance_valid(_world):
		_world = get_tree().get_first_node_in_group("world")
	if _world == null:
		return
	Wild.drop_gem(_world, pos[i], maxi(1, roundi(float(species_xp[species[i]]) * float(Balance.dark["thief_xp"]))))
	DarkFx.steal_gem(get_tree(), pos[i]) # só o desenho (golpes-sombrio, T6)


## Maldição (combat.js addCurse): soma 1 acúmulo (teto `curse_cap`) com `secs` s e dano `pow` por acúmulo; renova o tempo.
func hexc_add(i: int, secs: float, pow_: float, prof: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or secs <= 0.0:
		return
	if hexc[i] <= 0:
		hexc_tick[i] = Balance.ghost["curse_tick"]
	hexc[i] = mini(int(Balance.ghost["curse_cap"]), hexc[i] + 1)
	hexc_left[i] = maxf(hexc_left[i], secs)
	hexc_pow[i] = maxf(hexc_pow[i], pow_)
	hexc_prof[i] = prof


## Dano contínuo (type-status.js hasDot): Queimadura, Veneno, Dreno ou Maldição. O Fantasma bate ×1,22 em quem tem.
func has_dot(i: int) -> bool:
	return burn_stacks[i] > 0 or poison[i] > 0 or leech[i] > 0 or hexc[i] > 0


## Anticura (type-status.js applyHealCut): soma até 8 e renova 5 s; Sombrio recebe metade. Ao chegar a `fear_at` acúmulos o inimigo se assusta (Medo).
func curse_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	curse[i] = mini(Balance.curse_cap, curse[i] + _resist(n, (flags[i] & FLAG_DARK) != 0))
	curse_left[i] = Balance.curse_dur
	if curse[i] >= Balance.fear_at:
		fear_add(i, Balance.fear_dur * Mastery.fear_dur)


## Medo (desvio do port, plano golpes-sombrio): foge do jogador por `secs` e não fere; carência de `fear_cool` s até o próximo susto
## (a Anticura cai para `fear_curse_after`). Só assusta quem está fora da carência.
func fear_add(i: int, secs: float) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or secs <= 0.0 or fear_cool[i] > 0.0:
		return
	if fear_left[i] <= 0.0:
		DarkFx.scared(get_tree(), pos[i]) # só o desenho (golpes-sombrio, T6): o estalo do susto
	fear_left[i] = maxf(fear_left[i], secs)
	fear_cool[i] = Balance.fear_cool + secs
	curse[i] = mini(curse[i], Balance.fear_curse_after)


## Quanto da cura o inimigo ainda recebe (type-status.js healMul): 1 sem Anticura, no mínimo 0,2 (inerte até haver curandeiro).
func heal_mul(i: int) -> float:
	return 1.0 if curse[i] <= 0 else maxf(Balance.curse_heal_floor, 1.0 - Balance.curse_heal_per * float(curse[i]))


## Ímã (combat-steel.js applyMagnet): soma até 4, renova 5 s. `n` < 0 gasta acúmulos (o Soco Meteoro evoluído gasta 1). Aço também se imanta.
func magnet_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n == 0:
		return
	magnet[i] = clampi(magnet[i] + n, 0, Balance.magnet_cap)
	if n > 0:
		magnet_left[i] = Balance.magnet_dur


## Armadura rota (type-status.js applyBreak): soma até 6 e renova 4 s; Aço é imune. Só encolhe o escudo.
func brk_add(i: int, n: int) -> void:
	if (flags[i] & (FLAG_DEAD | FLAG_STEEL)) != 0 or n <= 0:
		return
	brk[i] = mini(Balance.break_cap, brk[i] + n)
	brk_left[i] = Balance.break_dur


## Quanto do escudo ainda absorve (type-status.js shieldAbsorbMul): 1 sem Armadura rota.
func brk_absorb(i: int) -> float:
	return 1.0 if brk[i] <= 0 else maxf(Balance.break_absorb_floor, 1.0 - Balance.break_absorb_per * float(brk[i]))


## Quanto o escudo dura (type-status.js shieldDurMul): 1 sem Armadura rota.
func brk_dur(i: int) -> float:
	return 1.0 if brk[i] <= 0 else maxf(Balance.break_dur_floor, 1.0 - Balance.break_dur_per * float(brk[i]))


## Ferida (combat-dragon.js wound): 4 s, não acumula; não renova enquanto sobra mais de 3,4 s.
func wound_add(i: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or wound_left[i] > Balance.wound_refresh:
		return
	wound_left[i] = Balance.wound_dur


## Fragmentado (type-status.js applyLocal 'shatter'): soma até 6 e renova 5 s; ao chegar ao teto, estoura se há poço.
func shat_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	shat[i] = mini(Balance.shat_cap, shat[i] + n)
	shat_left[i] = Balance.shat_dur
	if shat[i] >= Balance.shat_cap:
		_shat_try(i)


## Detonação Rochosa: estoura o poço agora, sem esperar o limite, e zera o estado. Devolve os acúmulos que havia.
func shat_force(i: int) -> int:
	var had := shat[i]
	var dmg := minf(max_hp[i] * Balance.shat_cap_hp * Mastery.shat_cap, shat_pool[i])
	shat_pool[i] = 0.0
	shat[i] = 0
	shat_left[i] = 0.0
	if dmg >= 1.0 and Combat.shat_depth < Balance.shat_depth:
		RockFx.shatter(get_tree(), pos[i], Combat.shat_depth)
		Combat.shatter_burst(pos[i], handle[i], dmg)
	return had


## Poço (noteDamage): enquanto Fragmentado, parte do dano que o alvo apanha vira estilhaços.
func _shat_note(i: int, taken: float) -> void:
	var share := (Balance.shat_share_rock if (flags[i] & FLAG_ROCK) != 0 else Balance.shat_share) * Mastery.shat_share
	shat_pool[i] += taken * share
	_shat_try(i)


## tryShatter: com 6 acúmulos ou poço >= 8% da vida máxima, estoura nos vizinhos (o alvo não apanha) e zera o estado.
func _shat_try(i: int) -> void:
	if Combat.shat_depth >= Balance.shat_depth or shat_cd[i] > 0.0 or shat_pool[i] <= 0.0:
		return
	if shat[i] < Balance.shat_cap and shat_pool[i] < max_hp[i] * Balance.shat_pool_hp:
		return
	var dmg := minf(max_hp[i] * Balance.shat_cap_hp * Mastery.shat_cap, shat_pool[i])
	shat_pool[i] = 0.0
	shat[i] = 0
	shat_left[i] = 0.0
	shat_cd[i] = Balance.shat_cd
	RockFx.shatter(get_tree(), pos[i], Combat.shat_depth)
	Combat.shatter_burst(pos[i], handle[i], dmg)


## Agrupados: renova o tempo (só sobe, nunca encurta).
func group_add(i: int, secs: float) -> void:
	if (flags[i] & FLAG_DEAD) == 0:
		group_t[i] = maxf(group_t[i], secs)


## Cegueira (type-status.js applyLocal 'blind'): soma até 6 e renova 4 s. Voador recebe metade.
func blind_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	blind[i] = mini(Balance.blind_cap, blind[i] + _resist(n, (flags[i] & FLAG_FLYING) != 0))
	blind_left[i] = Balance.blind_dur


## Ângulo de um tiro do inimigo `i` depois da Cegueira (enemy.js shoot). Só sorteia com Cegueira.
func shot_angle(i: int, a: float) -> float:
	if blind[i] <= 0:
		return a
	a += (Rng.horde.randf() - 0.5) * Balance.blind_spread * Mastery.blind_mul * float(blind[i]) * 2.0
	if Rng.horde.randf() < Balance.blind_miss:
		a += Balance.blind_miss_ang if Rng.horde.randf() < 0.5 else -Balance.blind_miss_ang
	return a


## Paralisia: soma até 8 e renova 3,5 s; ao chegar a 8, trava 0,28 s. Elétrico é imune.
## Frio (type-status.js applyLocal): +n acúmulos (teto 8, 3 s; Gelo recebe metade, arredondada para cima). Ao chegar ao teto, congela
## `cold_freeze` s e deixa quebradiço. Um inimigo já congelado não é reposto no teto até o Frio acabar (só renova o tempo).
func cold_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	if (flags[i] & FLAG_ICE) != 0:
		n = (n + 1) >> 1
	var prev := cold[i]
	cold[i] = mini(Balance.cold_cap, prev + n)
	cold_left[i] = Balance.cold_dur
	if prev < Balance.cold_cap and cold[i] >= Balance.cold_cap:
		stun_for(i, Balance.cold_freeze * Mastery.cold_freeze)
		brittle[i] = 1
		IceFx.freeze(get_tree(), pos[i], Balance.cold_freeze * Mastery.cold_freeze) # só o desenho (golpes-gelo, T6): o bloco de gelo


## Quebradiço: gasta o estado e diz se havia (damageTakenMul: o próximo golpe físico ou de Pedra bate mais forte).
func brittle_take(i: int) -> bool:
	if brittle[i] == 0:
		return false
	brittle[i] = 0
	IceFx.brittle_snap(get_tree(), pos[i]) # só o desenho (golpes-gelo, T6): o gelo estala
	return true


func para_add(i: int, n: int) -> void:
	if (flags[i] & (FLAG_DEAD | FLAG_ELECTRIC)) != 0 or n <= 0:
		return
	var prev := para[i]
	para[i] = mini(Balance.para_cap, prev + n)
	para_left[i] = Balance.para_dur
	if prev < Balance.para_cap and para[i] >= Balance.para_cap:
		stun_for(i, Balance.para_stun * Mastery.para_stun)
		# Trava (T2): estalo amarelo e clarão.
		var body := pos[i] - Vector2(0, STUN_FX_LIFT)
		Fx.spawn(get_tree(), Fx.E_SPARK, body, Vector2(40, 40), 0.24)
		Fx.spawn(get_tree(), Fx.L_FLASH, body, Vector2(52, 52), 0.18, Fx.LIGHT_PARALYSIS)
		Parts.burst(get_tree(), Parts.SPARK, body, 4, 140.0, -PI * 0.5, TAU, LOCK_COLOR, 2.0, 0.3, pos[i].y)


## Drenado: soma até 6 e renova 4 s.
func leech_add(i: int, n: int) -> void:
	if (flags[i] & FLAG_DEAD) != 0 or n <= 0:
		return
	leech[i] = mini(Balance.leech_cap, leech[i] + _resist(n, (flags[i] & FLAG_GRASS) != 0))
	leech_left[i] = Balance.leech_dur


## Multiplicador do dano Elétrico no Encharcado (type-status.js soakElectricMul).
func soak_mul(i: int) -> float:
	return 1.0 + minf(Balance.soak_max, Balance.soak_per * float(soak[i])) if soak[i] > 0 else 1.0


## Sala Invertida: o relógio da confusão não corre por `s` s (type-status.js:299).
func hold_conf(i: int, s: float) -> void:
	conf_hold[i] = maxf(conf_hold[i], s)


## Colheita: gasta até `n` acúmulos e devolve quantos gastou.
func conf_spend(i: int, n: int) -> int:
	var sp := mini(n, conf[i])
	conf[i] -= sp
	if conf[i] <= 0:
		conf[i] = 0
		conf_left[i] = 0.0
	return sp


## combat-psychic.js forceDesv: ignora a carência e o teto de vítimas; quem já está em Desvarío segue como está.
func desv_force(i: int, dmg: float) -> void:
	if (flags[i] & (FLAG_DEAD | FLAG_PSYCHIC)) != 0 or desv_left[i] > 0.0:
		return
	_desv_begin(i, dmg)


func _desv_start(i: int, dmg: float) -> void:
	if desv_cd[i] > 0.0 or desv_left[i] > 0.0 or Combat.desv_count() >= Balance.desv_max:
		return
	_desv_begin(i, dmg)


func _desv_begin(i: int, dmg: float) -> void:
	var open := Combat.hero_int("mind_open") # Mente aberta: +1 s e +30% por melhoria
	desv_left[i] = Balance.desv_dur + float(Balance.syn["mind_dur"]) * float(open)
	desv_tick[i] = 0.0
	desv_dmg[i] = maxf(Balance.desv_dmg_min, dmg * Balance.desv_dmg_mul) * (1.0 + float(Balance.syn["mind_dmg"]) * float(open))
	Combat.desv_begin()


## Estalo do Desvarío: fere (e confunde) os vizinhos a até 44 px.
func _desv_snap(i: int) -> void:
	var at := pos[i]
	var own := handle[i]
	var reach := Balance.desv_radius
	var n := Combat.each_in_circle(at, reach, _snap_buf)
	Fx.spawn(get_tree(), Fx.P_SNAP, at - Vector2(0, STUN_FX_LIFT), Vector2(SNAP_PX, SNAP_PX), 0.3, 0.0, float(own % 7))
	for k in n:
		var ref := _snap_buf[k]
		if ref == own:
			continue
		var rr := reach + Combat.radius(ref)
		if at.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, desv_dmg[i], DESV_NAME, Combat.desv_prof)


## Tique do veneno (enemy.js:627-634).
func _poison_hit(i: int) -> void:
	var p := float(poison[i])
	var dmg := max_hp[i] * Balance.poison_hp_pct * p + Balance.poison_stack_flat * p * (1.0 + float(_lvl) * Balance.poison_level_scale)
	var state := (1.0 + Balance.bad_poison_per * float(bad_poison[i])) * (Balance.corrode_mul if corrode_left[i] > 0.0 else 1.0)
	_hurt_dot(i, dmg * minf(Balance.poison_state_cap, state) * Upgrades.run_dot_dmg * Mastery.poison_dmg, POISON_NAME)


## Dano ao longo do tempo com resto: a horda fere em inteiros, então a fração fica guardada para o
## próximo tique (1 acúmulo de veneno num inimigo fraco dá ~0,9 por tique).
func _hurt_dot(i: int, amount: float, nome: String) -> void:
	dot_acc[i] += amount
	if dot_acc[i] < 1.0:
		return
	var whole := floorf(dot_acc[i])
	dot_acc[i] -= whole
	hurt(i, whole, nome)


## Desvio da confusão (type-status.js confOff): a cada 0,35 s, ±(0,25 + 0,08 × acúmulos) rad; em
## Desvarío, direção inteira sorteada a cada 0,3 s. Sorteio com a RNG da horda (seed).
func _conf_off(i: int, delta: float) -> float:
	conf_step[i] -= delta
	if desv_left[i] > 0.0:
		if conf_step[i] <= 0.0:
			conf_step[i] = Balance.desv_step
			conf_ang[i] = Rng.horde.randf_range(-PI, PI)
		return conf_ang[i]
	if conf_step[i] <= 0.0:
		conf_step[i] = Balance.conf_step
		var mag := Balance.conf_base + Balance.conf_per * float(conf[i])
		conf_ang[i] = mag if Rng.horde.randf() < 0.5 else -mag
	return conf_ang[i]


## Indicador do estado de maior prioridade (T2). `slow_beat`: vez das animações longas.
func _status_fx(i: int, slow_beat: bool) -> void:
	var tree := get_tree()
	if slow_beat and group_t[i] > 0.0:
		Fx.spawn(tree, Fx.FT_GROUP, pos[i] + Vector2(0, 2), GROUP_SIZE, GROUP_LIFE)
	if slow_beat and wound_left[i] > 0.0:
		# Ferida (golpes-dragao, T6): fissura cobalto no corpo, fora da fila de um indicador por vez.
		DragonFx.wound(tree, pos[i])
	if slow_beat and weak[i] > 0:
		# Fraqueza (golpes-fada, T6): anel rosa-prata no pé e purpurina, fora da fila de um indicador por vez.
		FairyFx.weak(tree, pos[i], weak[i])
	if slow_beat and (magnet[i] > 0 or brk[i] > 0):
		# Ímã e Armadura rota (golpes-aco, T6): laços de campo e pontos; rachaduras no corpo. Fora da fila de um indicador por vez.
		SteelFx.status(tree, pos[i], magnet[i], brk[i])
	if fear_left[i] > 0.0:
		# Medo (golpes-sombrio, T6): arrepio e gotas de suor a cada batida, fora da fila; a marca acompanha a fuga (a horda treme no
		# horde_render.gd).
		var away := pos[i] - _fx_target
		DarkFx.fear(tree, pos[i], pos[i] + (away.normalized() * speed[i] * DarkFx.FEAR_LIFE if away.length_squared() > 1.0 else Vector2.ZERO))
	elif slow_beat and curse[i] > 0:
		# Anticura (golpes-sombrio, T6): selo de espinhos no pé, um aceso por acúmulo; acompanha quem anda para o jogador.
		var near := _fx_target - pos[i]
		var walk := near.normalized() * speed[i] * DarkFx.CURSE_LIFE if near.length_squared() > 900.0 and stun[i] <= 0.0 else Vector2.ZERO
		DarkFx.status(tree, pos[i], curse[i], pos[i] + walk)
	if slow_beat and hexc[i] > 0:
		# Maldição (golpes-fantasma, T6): uma chama fria por acúmulo sobre a cabeça, fora da fila; acompanha quem anda para o jogador.
		var near_g := _fx_target - pos[i]
		var walk_g := near_g.normalized() * speed[i] * GhostFx.CURSE_LIFE if near_g.length_squared() > 900.0 and stun[i] <= 0.0 else Vector2.ZERO
		GhostFx.status(tree, pos[i], hexc[i], pos[i] + walk_g)
	if slow_beat and (cold[i] > 0 or brittle[i] == 1):
		# Frio e quebradiço (golpes-gelo, T6): geada e cristais no corpo, mais fortes com os acúmulos; rachaduras claras no quebradiço.
		# Fora da fila; acompanha quem anda para o jogador.
		var near_c := _fx_target - pos[i]
		var walk_c := near_c.normalized() * speed[i] * IceFx.COLD_LIFE if near_c.length_squared() > 900.0 and stun[i] <= 0.0 else Vector2.ZERO
		IceFx.status(tree, pos[i], cold[i], brittle[i] == 1, pos[i] + walk_c)
	if conf[i] > 0:
		Fx.spawn(tree, Fx.P_DAZE, pos[i] - Vector2(0, DAZE_LIFT), DAZE_SIZE, DAZE_LIFE)
	elif para[i] > 0:
		Fx.spawn(tree, Fx.S_SPARK, pos[i] - Vector2(0, STUN_FX_LIFT), SPARK_SIZE, STATUS_LIFE)
	elif leech[i] > 0:
		Fx.spawn(tree, Fx.S_SEED, pos[i] - Vector2(0, 16), SEED_SIZE, STATUS_LIFE)
	elif not slow_beat:
		return
	elif poison[i] > 0:
		Fx.spawn(tree, Fx.V_BUBBLE, pos[i] - Vector2(0, BUBBLE_LIFT), BUBBLE_SIZE, BUBBLE_LIFE, 1.0 if corrode_left[i] > 0.0 else 0.0)
	elif vuln[i] > 0:
		Fx.spawn(tree, Fx.FT_VULN, pos[i] - Vector2(0, VULN_LIFT), VULN_SIZE, VULN_LIFE, float(vuln[i]))
	elif shat[i] > 0 or stuck[i] > 0:
		# Fragmentado e pedras cravadas (plano golpes-pedra, T5): cristais sobre a cabeça e pedrinhas no corpo.
		RockFx.status(tree, pos[i], shat[i], stuck[i], RockFx.SHAT_LIFE)
	elif blind[i] > 0:
		Fx.spawn(tree, Fx.FL_BLIND, pos[i] - Vector2(0, BLIND_LIFT), BLIND_SIZE, BLIND_LIFE)
	elif rooted[i] > 0:
		Fx.spawn(tree, Fx.GR_ROOT, pos[i] - Vector2(0, ROOT_LIFT), ROOT_SIZE, ROOT_LIFE, float(rooted[i]))
	elif soak[i] > 0:
		Fx.spawn(tree, Fx.S_DRIP, pos[i] - Vector2(0, DRIP_SIZE.y * 0.5), DRIP_SIZE, DRIP_LIFE)


## Ponto do corpo onde a estática aparece (um pouco acima dos pés).
func at_stun(i: int) -> Vector2:
	return pos[i] - Vector2(0, STUN_FX_LIFT)


func _stun_fx(body: Vector2, arc: bool) -> void:
	var tree := get_tree()
	Parts.burst(tree, Parts.SPARK, body, 2, 60.0, -PI * 0.5, TAU, STUN_FX_COLOR, 2.0, 0.25, body.y + STUN_FX_LIFT)
	if arc:
		var a := float((_fx_tick * 7) % 13) * 0.48
		Fx.spawn(tree, Fx.E_STRIKE, body, Vector2(14.0 + 16.0, 40.0), 0.24, 1.0, a)


## Um passo da horda. Porte de wild_enemy._process, na mesma ordem.
func tick(delta: float) -> void:
	_refresh_refs()
	_fx_tick += 1
	_lvl = int(_run.get("level")) if _run != null else 1
	var has_player := _player != null
	var target := _player.global_position if has_player else Vector2.ZERO
	var lake := WorldGen.lake
	_fx_target = target
	var stop := Balance.horde_radius + Balance.horde_stop_margin
	_run_time = float(_run.get("time")) if _run != null else 0.0
	_pl_vel = _player.get("velocity") if has_player else Vector2.ZERO
	for i in count:
		var f := flags[i]
		if (f & FLAG_DEAD) != 0:
			continue
		if burn_stacks[i] > 0:
			burn_left[i] -= delta
			if burn_left[i] <= 0.0:
				burn_left[i] = maxf(Balance.dot_floor, Balance.burn_tick * Upgrades.run_dot_cd * Mastery.burn_cd)
				hurt(i, float(burn_stacks[i]) * Balance.burn_damage_per_stack * Upgrades.run_dot_dmg * Mastery.burn_dmg, "Queimadura")
				burn_stacks[i] = maxi(0, burn_stacks[i] - 1)
				if (flags[i] & FLAG_DEAD) != 0:
					continue
		if hexc[i] > 0:
			# Maldição (Fantasma): arde 1 vez por segundo com o dano completo de cada acúmulo.
			hexc_left[i] -= delta
			hexc_tick[i] -= delta
			if hexc_tick[i] <= 0.0:
				hexc_tick[i] += Balance.ghost["curse_tick"]
				GhostFx.curse_tick(get_tree(), pos[i]) # só o desenho (golpes-fantasma, T6): a Maldição arde
				Combat.strike(handle[i], hexc_pow[i] * float(hexc[i]), Combat.prof_name(hexc_prof[i]), -1)
				if (flags[i] & FLAG_DEAD) != 0:
					continue
			if hexc_left[i] <= 0.0:
				hexc[i] = 0
		if poison[i] > 0:
			poison_left[i] -= delta
			poison_tick[i] -= delta
			if poison_tick[i] <= 0.0:
				poison_tick[i] = maxf(Balance.dot_floor, Balance.poison_every * Upgrades.run_dot_cd)
				_poison_hit(i)
				if (flags[i] & FLAG_DEAD) != 0:
					continue
			if poison_left[i] <= 0.0:
				poison[i] = 0
				bad_poison[i] = 0
		if corrode_left[i] > 0.0:
			corrode_left[i] -= delta
		# Estados de tipo (estados-de-tipo, T1): o tempo corre antes do tique (type-status.js tick).
		if rooted[i] > 0:
			rooted_left[i] -= delta
			if rooted_left[i] <= 0.0:
				rooted[i] = 0
		if shat_cd[i] > 0.0:
			shat_cd[i] -= delta
		if shat[i] > 0:
			shat_left[i] -= delta
			if shat_left[i] <= 0.0:
				shat[i] = 0
				shat_pool[i] = 0.0
		if group_t[i] > 0.0:
			group_t[i] -= delta
		if wound_left[i] > 0.0:
			wound_left[i] = maxf(0.0, wound_left[i] - float(delta))
		if weak[i] > 0:
			weak_left[i] -= delta
			if weak_left[i] <= 0.0:
				weak[i] = 0
		if magnet[i] > 0:
			magnet_left[i] -= delta
			if magnet_left[i] <= 0.0:
				magnet[i] = 0
		if brk[i] > 0:
			brk_left[i] -= delta
			if brk_left[i] <= 0.0:
				brk[i] = 0
		if curse[i] > 0:
			curse_left[i] -= delta
			if curse_left[i] <= 0.0:
				curse[i] = 0
		if fear_left[i] > 0.0:
			fear_left[i] -= delta
		if fear_cool[i] > 0.0:
			fear_cool[i] -= delta
		if vuln[i] > 0:
			vuln_left[i] -= delta
			if vuln_left[i] <= 0.0:
				vuln[i] = 0
		if blind[i] > 0:
			blind_left[i] -= delta
			if blind_left[i] <= 0.0:
				blind[i] = 0
		if soak[i] > 0:
			soak_left[i] -= delta
			if soak_left[i] <= 0.0:
				soak[i] = 0
		if para[i] > 0:
			para_left[i] -= delta
			if para_left[i] <= 0.0:
				para[i] = 0
		if cold[i] > 0:
			cold_left[i] -= delta
			if cold_left[i] <= 0.0:
				cold[i] = 0
		if leech[i] > 0:
			leech_left[i] -= delta
			if leech_left[i] <= 0.0:
				leech[i] = 0
			else:
				leech_tick[i] -= delta
				if leech_tick[i] <= 0.0:
					leech_tick[i] = Balance.leech_every
					var ld := Balance.leech_per * Mastery.leech_dmg * float(leech[i]) * (1.0 + Balance.leech_level * float(_lvl))
					_heal_acc += ld * Balance.leech_heal * Mastery.leech_heal
					if i % LEECH_MOTE_EVERY == 0:
						# Fio de vida: uma mota verde sai do inimigo e voa até o jogador (T2).
						Parts.burst(get_tree(), Parts.MOTE, pos[i] - Vector2(0, STUN_FX_LIFT), 1, 50.0, -PI * 0.5, 2.0, LEECH_MOTE, 3.0, 1.4)
					_hurt_dot(i, ld, LEECH_NAME)
					if (flags[i] & FLAG_DEAD) != 0:
						continue
		if slow_left[i] > 0.0:
			slow_left[i] -= delta
			if slow_left[i] <= 0.0:
				slow[i] = 0.0
		if desv_cd[i] > 0.0:
			desv_cd[i] -= delta
		if desv_left[i] > 0.0:
			# O relógio da confusão para durante o Desvarío (type-status.js:298-300).
			desv_left[i] -= delta
			desv_tick[i] -= delta
			if desv_tick[i] <= 0.0 and desv_left[i] > 0.0:
				desv_tick[i] = Balance.desv_every
				_desv_snap(i)
			if desv_left[i] <= 0.0:
				desv_left[i] = 0.0
				desv_cd[i] = Balance.desv_cd
				Combat.desv_end()
		elif conf_hold[i] > 0.0:
			conf_hold[i] -= delta
		elif conf[i] > 0:
			conf_left[i] -= delta
			if conf_left[i] <= 0.0:
				conf[i] = 0
				conf_left[i] = 0.0
		if (i + _fx_tick) % STATUS_FX_EVERY == 0:
			_status_fx(i, ((i + _fx_tick) / STATUS_FX_EVERY) % STATUS_FX_SLOW == 0)
		if not has_player:
			continue
		if touch_cd[i] > 0.0:
			# Encharcado: os ataques correm mais devagar (type-status.js atkRate; enemy.js atkDt).
			touch_cd[i] -= delta * (maxf(1.0 - Balance.soak_max, 1.0 - minf(Balance.soak_max, Balance.soak_per * float(soak[i]))) if soak[i] > 0 else 1.0)
		if flash[i] > 0.0:
			flash[i] -= delta
		if shield_t[i] > 0.0:
			shield_t[i] -= delta / brk_dur(i)
			if shield_t[i] <= 0.0:
				shield[i] = 0.0
		los_age[i] += delta
		# Paralisado: fica parado em Idle e não fere (enemy.js:654; combat.js:2531).
		if stun[i] > 0.0:
			stun[i] -= delta
			_animate(i, false, delta)
			# Estática sobre o paralisado (visual, T3b): a cada 12 tiques por inimigo, escalonado.
			if (i + _fx_tick) % STUN_FX_EVERY == 0:
				_stun_fx(at_stun(i), (i + _fx_tick) % (STUN_FX_EVERY * 2) == 0)
			continue
		if fear_left[i] > 0.0:
			# Medo: foge do jogador (vetor oposto, com a velocidade normal e as paredes de sempre); não ataca nem atira.
			var from_p := pos[i] - target
			var flee := from_p.normalized() if from_p.length_squared() > 1.0 else Vector2.RIGHT
			var flee_sl := slow[i] + Balance.para_slow_per * float(para[i]) + Balance.cold_slow_per * float(cold[i]) + Balance.root_slow_per * float(rooted[i])
			var flee_spd := speed[i] * (1.0 - minf(Balance.slow_cap, flee_sl)) if flee_sl > 0.0 else speed[i]
			var flee_step := Wild.free_step(pos[i], flee, flee_spd, (f & FLAG_HOVERS) != 0, delta, (f & FLAG_SWIMS) != 0, species_tmask[species[i]], (f & FLAG_AIRBORNE) != 0)
			if flee_step != Vector2.ZERO:
				pos[i] += flee_step
			facing[i] = PmdSprite.dir_from_angle(flee.angle() + PI)
			_animate(i, flee_step != Vector2.ZERO, delta)
			continue
		var at := pos[i]
		var goal := target
		var lured := false
		if _lure_n > 0:
			var lure := _lure_for(at)
			if lure >= 0:
				goal = _lure_at[lure]
				lured = true
		var aim := goal - at
		var dist := aim.length()
		var moving := false
		var sp := SP_NONE
		var k := kind[i]
		if k != KIND_CHASE:
			_sp_dir = Vector2.ZERO
			_sp_spd = 1.0
			_sp_retreat = false
			_sp_lead = Vector2.ZERO
			sp = _special(i, k, delta, goal, dist)
			if sp == SP_SKIP:
				_animate(i, false, delta)
				continue
		if dist > stop or _sp_retreat:
			if sp != SP_FROZEN:
				var wish := aim / dist if _sp_lead == Vector2.ZERO else (aim + _sp_lead).normalized()
				# Quem voa vai reto (pathing.js: "los que flotan no lo necesitan"); no Lago da Fúria, quem nada também, na água funda.
				if _field != null and (f & FLAG_HOVERS) == 0 and not lured and not (lake and (f & FLAG_SWIMS) != 0 and RageLayout.wet(at)):
					var tile := _field.path_tile(at)
					if tile >= 0:
						# Linha livre até o jogador: refeita a cada LOS_EVERY por inimigo (pathing.js:82).
						if los_age[i] > FlowField.LOS_EVERY:
							los_age[i] = 0.0
							if _field.clear_line(at, target, FlowField.LINE_RADIUS):
								f |= FLAG_LOS
							else:
								f &= ~FLAG_LOS
							flags[i] = f
						if (f & FLAG_LOS) == 0:
							var around := _field.next_dir(at, tile, FlowField.LINE_RADIUS)
							if around != Vector2.ZERO:
								wish = around
				if conf[i] > 0:
					wish = wish.rotated(_conf_off(i, delta))
				if _sp_dir != Vector2.ZERO:
					wish = _sp_dir # investida: reta na direção travada, sem flow field
				# Lentidão + 0,04 por acúmulo de Paralisia e 0,06 de Ancorado, teto 0,85 (enemy.js:681; type-status.js slowAdd).
				var sl := slow[i] + Balance.para_slow_per * float(para[i]) + Balance.cold_slow_per * float(cold[i]) + Balance.root_slow_per * float(rooted[i])
				var spd := (speed[i] * (1.0 - minf(Balance.slow_cap, sl)) if sl > 0.0 else speed[i]) * _sp_spd
				if Weather.slow_snow:
					spd *= Weather.speed_of(species_type_a[species[i]], species_type_b[species[i]]) # Nevada: −10% de velocidade (enemy.js:682)
				var step := Wild.free_step(at, wish, spd, (f & FLAG_HOVERS) != 0, delta, (f & FLAG_SWIMS) != 0, species_tmask[species[i]], (f & FLAG_AIRBORNE) != 0)
				if step != Vector2.ZERO:
					pos[i] = at + step
					moving = true
					wish = step.normalized()
				aim = wish * dist
		elif lured:
			if touch_cd[i] <= 0.0:
				touch_cd[i] = Balance.touch_cooldown # batem no boneco, que não é ferido
		elif touch_cd[i] <= 0.0 and not bool(_player.get("down")):
			if _player.has_method("note_foe"):
				_player.call("note_foe", handle[i]) # Desquite: quem bateu
			_player.call("hurt", touch[i] * weak_mul(i), species_name[species[i]], species_side[species[i]], species_type_a[species[i]], species_type_b[species[i]])
			touch_cd[i] = Balance.touch_cooldown
			_start_attack_anim(i, aim.angle())
			# Emblema do Espelho (combat.js bounce): devolve parte do toque que entrou. Só com a trait (um float estático).
			if Traits.reflect > 0.0 and int(_player.get("hit_frame")) == Engine.get_physics_frames():
				hurt(i, maxf(1.0, touch[i] * weak_mul(i) * Traits.reflect), "Espelho")
			hit_frame[i] = Engine.get_physics_frames()
		var face := aim.angle() if dist > FACE_MIN_DIST else 0.0
		if (flags[i] & FLAG_ATK) != 0 and dist > FACE_MIN_DIST:
			face = (goal - pos[i]).angle()
		facing[i] = PmdSprite.dir_from_angle(face)
		_animate(i, moving, delta)
	_stragglers(delta, has_player)
	_compact()
	_recenter_grid()
	grid.rebuild(pos, count)
	if _heal_acc > 0.0:
		_heal_player(_heal_acc)
		_heal_acc = 0.0


## Tempo de ataque da espécie no tick: o Encharcado atrasa os ataques (type-status.js atkRate; enemy.js atkDt).
func _atk_dt(i: int, delta: float) -> float:
	if soak[i] <= 0:
		return delta
	return delta * maxf(1.0 - Balance.soak_max, 1.0 - minf(Balance.soak_max, Balance.soak_per * float(soak[i])))


## Personalidade do inimigo `i` neste tick (enemy.js:700-780 e 1110-1136). Devolve SP_*; a investida deixa a
## direção em _sp_dir e o fator em _sp_spd para o passo normal.
func _special(i: int, k: int, delta: float, target: Vector2, dist: float) -> int:
	var atk := _atk_dt(i, delta)
	match k:
		KIND_CHARGER:
			# Perto: mira 0,55 s parado e investe 0,42 s a 3,4x; depois descansa 1,1 s (enemy.js:762-780).
			if phase[i] == PH_DASH:
				phase_t[i] -= delta
				if phase_t[i] <= 0.0:
					phase[i] = PH_WALK
					phase_t[i] = _ch_rest
					return SP_NONE
				_sp_dir = ai_a[i]
				_sp_spd = _ch_dash_spd
				return SP_NONE
			phase_t[i] -= atk
			if phase[i] == PH_AIM:
				if phase_t[i] <= 0.0:
					phase[i] = PH_DASH
					phase_t[i] = _ch_dash
					ai_a[i] = (target - pos[i]).normalized()
					_start_attack_anim(i, ai_a[i].angle())
				return SP_FROZEN
			if dist < _ch_trigger and phase_t[i] <= 0.0:
				phase[i] = PH_AIM
				phase_t[i] = _ch_aim
				return SP_FROZEN
		KIND_BOMBER:
			# Encostando, acende o pavio por 1 s e explode num círculo que avisa no chão (enemy.js:710-717, 1110-1114).
			if phase[i] == PH_FUSE:
				phase_t[i] -= delta
				flash[i] = 0.05 if int(floorf(phase_t[i] * 10.0)) % 2 == 1 else 0.0
				if phase_t[i] <= 0.0:
					hp[i] = 0.0
					_kill(i)
				return SP_SKIP
			if dist < Balance.horde_radius + PLAYER_R + _bo_extra:
				phase[i] = PH_FUSE
				phase_t[i] = _bo_fuse
				hazards.add_zone(pos[i], _bo_r, _bo_fuse, touch[i] * weak_mul(i) * _bo_dmg, BOMB_COLOR, HazardSystem.LABEL_BOMB, handle[i])
				return SP_SKIP
		KIND_JUMPER:
			# A cada 5 a 7 s, a menos de 250 px: agacha 0,45 s, voa 0,6 s e cai onde você estava; o aviso no chão
			# dura 1,05 s, o tempo exato do salto (enemy.js:718-725, 1115-1136).
			if phase[i] == PH_WIND:
				phase_t[i] -= delta
				if phase[i] == PH_WIND and phase_t[i] <= 0.0:
					phase[i] = PH_AIR
					phase_t[i] = 0.0
				return SP_SKIP
			if phase[i] == PH_AIR:
				phase_t[i] += delta
				var f := minf(1.0, phase_t[i] / _ju_air)
				pos[i] = ai_a[i].lerp(ai_b[i], f)
				lift[i] = sin(f * PI) * _ju_lift
				facing[i] = PmdSprite.dir_from_angle((ai_b[i] - ai_a[i]).angle())
				if f >= 1.0:
					phase[i] = PH_WALK
					lift[i] = 0.0
				return SP_SKIP
			skill_cd[i] -= atk
			if skill_cd[i] <= 0.0:
				if dist < _ju_trigger:
					skill_cd[i] = Rng.horde.randf_range(_ju_cd_lo, _ju_cd_hi)
					phase[i] = PH_WIND
					phase_t[i] = _ju_wind
					ai_a[i] = pos[i]
					ai_b[i] = target
					_start_attack_anim(i, (target - pos[i]).angle())
					hazards.add_zone(target, _ju_r, _ju_delay, touch[i] * weak_mul(i) * _ju_dmg, species_color[species[i]], HazardSystem.LABEL_JUMP, handle[i])
					return SP_SKIP
				skill_cd[i] = _ju_retry
		KIND_RUNNER:
			# Corredor: vai para onde você vai estar (enemy.js:701-707).
			var lead := clampf(dist / maxf(_rn_lead_min_spd, speed[i]), 0.0, _rn_lead_max)
			_sp_lead = _pl_vel * lead
		KIND_SHIELDER:
			# A cada 6 s, escudo de 35% da vida por 8 s nos 6 mais próximos num raio de 160 (enemy.js:718-721, 1078-1090).
			skill_cd[i] -= atk
			if skill_cd[i] <= 0.0:
				skill_cd[i] = _sd_cd
				_cast_shields(i)
		_:
			return _shoot_logic(i, k, delta, target, dist, atk)
	return SP_NONE


## Quem ataca de longe (ranged, fan, beamer, zoner; enemy.js:781-796): fica a 82% do alcance, recua em linha reta se
## você chegar a menos de 75% disso, e atira quando a recarga zera e você está no alcance.
func _shoot_logic(i: int, k: int, delta: float, target: Vector2, dist: float, atk: float) -> int:
	var sid := species[i]
	var reach := _su_range if k == KIND_SUMMONER else species_range[sid]
	var keep := reach * _sh_keep
	var stay := false
	if dist < keep * _sh_retreat and dist > 0.001:
		_sp_dir = (pos[i] - target) / dist
		_sp_spd = _sh_retreat_spd
		_sp_retreat = true
	elif dist < keep:
		stay = true
	skill_cd[i] -= atk
	if skill_cd[i] <= 0.0 and dist < reach:
		skill_cd[i] = _su_cd if k == KIND_SUMMONER else species_shot_cd[sid]
		_fire(i, k, target)
	return SP_FROZEN if stay else SP_NONE


## O ataque da espécie (enemy.js:1002-1050): tiro, leque, raio com aviso ou zonas com aviso. O dano do disparo
## cresce com o dano do inimigo na escala do tempo (shotDmg = def.shotDmg × dmg / def.dmg).
func _fire(i: int, k: int, target: Vector2) -> void:
	var sid := species[i]
	var at := pos[i]
	var dir := (target - at).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var shot_dmg := species_shot_dmg[sid] * touch[i] * weak_mul(i) / maxf(species_dmg[sid], 0.001)
	var tint := species_color[sid]
	match k:
		KIND_RANGED:
			if blind[i] > 0:
				dir = Vector2.from_angle(shot_angle(i, dir.angle()))
			_start_attack_anim(i, dir.angle())
			shots.add(at, dir, shot_dmg, tint, species_side[sid], species_type_a[sid])
			Parts.burst(get_tree(), Parts.SPARK, at - Vector2(0, 12.0) + dir * 10.0, 3, 75.0, dir.angle(), 0.55, tint, 2.0, 0.16)
		KIND_FAN:
			var n := maxi(1, mini(species_fan_n[sid], _fan_cap()))
			var spread := 0.0 if n <= 1 else (_sh_spread_two if n == 2 else (_sh_spread_three if n == 3 else _sh_spread_more))
			var base := dir.angle()
			_start_attack_anim(i, base)
			for q in n:
				var a := base if n == 1 else base + (float(q) / float(n - 1) - 0.5) * spread
				shots.add(at, Vector2.from_angle(shot_angle(i, a)), shot_dmg * _sh_fan_k, tint, species_side[sid], species_type_a[sid])
			Parts.burst(get_tree(), Parts.SPARK, at - Vector2(0, 12.0) + dir * 10.0, 4, 85.0, base, spread + 0.35, tint, 2.0, 0.18)
		KIND_BEAMER:
			_start_attack_anim(i, dir.angle())
			hazards.add_beam(at, dir.angle(), _beam_len, _beam_w, _beam_delay, shot_dmg * _beam_dmg, tint, HazardSystem.LABEL_BEAM, handle[i])
		KIND_SUMMONER:
			_start_attack_anim(i, dir.angle())
			_summon(i)
		KIND_ZONER:
			_start_attack_anim(i, dir.angle())
			var zones := Rng.horde.randi_range(1, maxi(1, species_zones[sid]))
			for q in zones:
				var zone_at := target
				if q > 0:
					zone_at += Vector2(Rng.horde.randf_range(-_zone_sx, _zone_sx), Rng.horde.randf_range(-_zone_sy, _zone_sy))
				hazards.add_zone(zone_at, _zone_r, _zone_delay, shot_dmg * _zone_dmg, tint, HazardSystem.LABEL_ZONE, handle[i])


## Escudo nos `_sd_count` mais próximos (ele inclui) dentro de `_sd_radius` (enemy.js:1078-1090).
func _cast_shields(i: int) -> void:
	_start_attack_anim(i, 0.0)
	Parts.burst(get_tree(), Parts.SPARK, pos[i] - Vector2(0, 12.0), 4, 70.0, -PI * 0.5, TAU, SHIELDER_COLOR, 2.0, 0.22)
	var n := grid.query_circle(pos[i], _sd_radius, _shield_buf)
	var from := pos[i]
	for pass_ in mini(_sd_count, n):
		var best := -1
		var best_d := INF
		for q in range(pass_, n):
			var e := _shield_buf[q]
			if (flags[e] & FLAG_DEAD) != 0:
				continue
			var d2 := pos[e].distance_squared_to(from)
			if d2 < best_d:
				best_d = d2
				best = q
		if best < 0:
			break
		var chosen := _shield_buf[best]
		_shield_buf[best] = _shield_buf[pass_]
		_shield_buf[pass_] = chosen
		shield[chosen] = maxf(shield[chosen], max_hp[chosen] * _sd_frac)
		shield_t[chosen] = maxf(shield_t[chosen], _sd_dur)


## Chama 2 crias ao redor, no máximo 4 vivas por invocador e só com folga no teto de vivos (enemy.js:1091-1109).
## A cria usa os stats do invocador na escala dele: vida 0,35x, velocidade 1,1x, dano 0,6x.
func _summon(i: int) -> void:
	if minions[i] >= _su_max or alive_count() > RunConfig.diff.alive_cap + _su_cap_extra:
		return
	var sid := species[i]
	var msid := species_minion[sid] if species_minion[sid] >= 0 else sid
	var hp_ratio := max_hp[i] / maxf(species_hp[sid], 0.001) * _su_hp
	var dmg_ratio := (run_cast.scale_dmg(_run_time) if run_cast != null else 1.0) * _su_dmg
	var spd_ratio := speed[i] / maxf(species_spd[sid] * RunConfig.enemy_spd_mul(), 0.001) * _su_spd
	for n in _su_per_cast:
		if minions[i] >= _su_max:
			break
		var a := Rng.horde.randf() * TAU
		var h := spawn(msid, pos[i] + Vector2(cos(a) * _su_spawn_x, sin(a) * _su_spawn_y), hp_ratio, dmg_ratio, spd_ratio)
		if h < 0:
			return
		var mi := index_of(h)
		summoner_of[mi] = handle[i]
		minions[i] += 1
		Parts.burst(get_tree(), Parts.EMBER, pos[mi] - Vector2(0, 8.0), 6, 90.0, 0.0, TAU, SUMMONER_COLOR, 3.0, 0.4)


## Quantos vivos de cada papel sorteado (ROLE_NAMES): os tetos do sorteio por indivíduo (spawner.js:196-216).
func role_counts() -> Dictionary:
	var out := {"shielder": 0, "summoner": 0, "runner": 0, "bomber": 0}
	for i in count:
		if (flags[i] & FLAG_DEAD) != 0:
			continue
		match kind[i]:
			KIND_SHIELDER: out["shielder"] += 1
			KIND_SUMMONER: out["summoner"] += 1
			KIND_RUNNER: out["runner"] += 1
			KIND_BOMBER: out["bomber"] += 1
	return out


## Tiros do leque que a partida deixa abrir: 1 até 4 min, 2 até 8 min, depois o da espécie; com wild.fan_one da
## dificuldade (o Fácil), sempre 1 (enemies.js:155-160).
func _fan_cap() -> int:
	if RunConfig.diff.fan_one:
		return 1
	if _run_time < _sh_cap_one:
		return 1
	return 2 if _run_time < _sh_cap_two else 99


## Inicia uma animação única de ataque (`Shoot` ou `Charge`) quando a espécie possui a folha.
func _start_attack_anim(i: int, face_angle: float) -> void:
	var sid := species[i]
	if species_has_atk[sid] == 0:
		return
	var atk_sheet := sid * ANIMS_PER_SPECIES + ANIM_ATK
	if sheet_n[atk_sheet] <= 0:
		return
	flags[i] |= FLAG_ATK
	frame[i] = 0
	anim_t[i] = 0.0
	facing[i] = PmdSprite.dir_from_angle(face_angle)


## Porte de PmdSprite.loop + play + advance: toca `ANIM_ATK` uma vez ao atacar e depois volta a Idle/Walk.
func _animate(i: int, moving: bool, delta: float) -> void:
	var f := flags[i]
	var walking := (f & FLAG_WALK) != 0
	var attacking := (f & FLAG_ATK) != 0
	if attacking:
		var atk_sheet := species[i] * ANIMS_PER_SPECIES + ANIM_ATK
		var d0 := sheet_dur_start[atk_sheet]
		var dn := sheet_dur_count[atk_sheet]
		var n := sheet_n[atk_sheet]
		var fr := frame[i]
		if dn == 0 or fr >= dn or sheet_durs[d0 + fr] <= 0.0:
			flags[i] = (f & ~FLAG_ATK & ~FLAG_WALK) | (FLAG_WALK if moving else 0)
			frame[i] = 0
			anim_t[i] = 0.0
			return
		var t := anim_t[i] + delta * SHEET_TICKS_PER_SEC * ATK_ANIM_SPEED
		var guard := 0
		while t >= sheet_durs[d0 + fr] and guard < 64:
			guard += 1
			t -= sheet_durs[d0 + fr]
			fr += 1
			if fr >= n:
				flags[i] = (f & ~FLAG_ATK & ~FLAG_WALK) | (FLAG_WALK if moving else 0)
				frame[i] = 0
				anim_t[i] = 0.0
				return
			if fr >= dn or sheet_durs[d0 + fr] <= 0.0:
				t = 0.0
				break
		anim_t[i] = t
		frame[i] = fr
		return
	if moving != walking:
		frame[i] = 0
		anim_t[i] = 0.0
		flags[i] = f ^ FLAG_WALK
	var sheet := species[i] * ANIMS_PER_SPECIES + (ANIM_WALK if moving else ANIM_IDLE)
	var d0 := sheet_dur_start[sheet]
	var dn := sheet_dur_count[sheet]
	var n := sheet_n[sheet]
	var fr := frame[i]
	if dn == 0 or sheet_durs[d0 + fr] <= 0.0:
		return
	var rate := speed[i] / WALK_ANIM_SPEED if moving else 1.0
	var t := anim_t[i] + delta * SHEET_TICKS_PER_SEC * rate
	var guard := 0
	while t >= sheet_durs[d0 + fr] and guard < 64:
		guard += 1
		t -= sheet_durs[d0 + fr]
		fr += 1
		if fr >= n:
			fr = 0
		if fr >= dn or sheet_durs[d0 + fr] <= 0.0:
			t = 0.0
			break
	anim_t[i] = t
	frame[i] = fr


## Põe uma isca em `at` com alcance `radius`; devolve a vaga (-1 se não há). Quem a põe tira com `lure_remove`.
func lure_add(at: Vector2, radius: float) -> int:
	if _lure_at.is_empty():
		_lure_at.resize(LURES)
		_lure_r2.resize(LURES)
		_lure_r2.fill(0.0)
	for k in LURES:
		if _lure_r2[k] <= 0.0:
			_lure_at[k] = at
			_lure_r2[k] = radius * radius
			_lure_n += 1
			return k
	return -1


func lure_remove(slot: int) -> void:
	if slot >= 0 and slot < _lure_r2.size() and _lure_r2[slot] > 0.0:
		_lure_r2[slot] = 0.0
		_lure_n -= 1


## Isca que puxa quem está em `from`: a mais perto dentro do alcance dela, ou -1.
func _lure_for(from: Vector2) -> int:
	var best := -1
	var best_d := INF
	for k in LURES:
		if _lure_r2[k] <= 0.0:
			continue
		var d := from.distance_squared_to(_lure_at[k])
		if d <= _lure_r2[k] and d < best_d:
			best_d = d
			best = k
	return best


## Incêndio (combat-fire.js blazeDeath): quem morre queimado passa metade dos acúmulos aos (1 + melhorias) mais perto.
func _blaze_death(i: int) -> void:
	var n := floori(float(burn_stacks[i]) / 2.0)
	var level := Combat.hero_int("blaze_add")
	if level <= 0 or n <= 0:
		return
	if _blaze_buf.is_empty():
		_blaze_buf.resize(256)
	var found := grid.query_circle(pos[i], float(Balance.syn["blaze_reach"]), _blaze_buf)
	for want in level + 1:
		var best := -1
		var best_d := INF
		for k in found:
			var j := _blaze_buf[k]
			if j < 0 or j == i or (flags[j] & FLAG_DEAD) != 0:
				continue
			var d := pos[i].distance_squared_to(pos[j])
			if d < best_d:
				best_d = d
				best = k
		if best < 0:
			return
		var target := _blaze_buf[best]
		_blaze_buf[best] = -1
		ignite(target, n)


func _kill(i: int) -> void:
	if burn_stacks[i] > 0:
		_blaze_death(i)
	_leave_infest(i)
	flags[i] |= FLAG_DEAD
	Sfx.at(Sfx.FAINT, pos[i]) # som da derrota: só conta (o AudioDirector agrega as mortes do quadro)
	if desv_left[i] > 0.0:
		desv_left[i] = 0.0
		Combat.desv_end()
	_dead += 1
	if summoner_of[i] >= 0:
		var oi := index_of(summoner_of[i])
		if oi >= 0:
			minions[oi] = maxi(0, minions[oi] - 1)
	var slot := handle[i] & SLOT_MASK
	_slot_gen[slot] = (_slot_gen[slot] + 1) & GEN_MASK
	# Busca preguiçosa: um golpe pode matar antes do primeiro tick (sem _refresh_refs ainda).
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")
	if _run != null:
		_run.call("note_kill", false, species_dex[species[i]])
	if _journal != null:
		var sid := species[i]
		_journal.call("note_kill", species_type_a[sid], species_type_b[sid], false, 0)
	if _world == null or not is_instance_valid(_world):
		_world = get_tree().get_first_node_in_group("world")
	if _world == null:
		return
	var at := pos[i]
	# Atordoamento (plano companheiros-captura): quem ainda não é cria de invocador pode ficar caído para captura.
	if summoner_of[i] < 0:
		var capture := AllyCapture.of(get_tree())
		if capture != null:
			capture.try_stun(species_dex[species[i]], species_name[species[i]], at)
	var xp := species_xp[species[i]]
	if (flags[i] & FLAG_PACKED) != 0:
		xp = roundi(float(xp) * Balance.packed_xp)
	Wild.drop_gem(_world, at, xp)
	Wild.drop_extra(_world, at)
	Wild.drop_ticket_roll(_world, at)


func _leave_infest(i: int) -> void:
	if infest[i] != 0:
		Combat.infest.leave(handle[i], infest[i])
		infest[i] = 0


## Remove os mortos por swap-remove. De trás para frente: quem vem do fim já foi visitado.
func _compact() -> void:
	if _dead == 0:
		return
	var i := count - 1
	while i >= 0:
		if (flags[i] & FLAG_DEAD) != 0:
			_remove_at(i)
		i -= 1
	_dead = 0


func _remove_at(i: int) -> void:
	var slot := handle[i] & SLOT_MASK
	_index_of_slot[slot] = -1
	_free_slots[_free_top] = slot
	_free_top += 1
	var last := count - 1
	count = last
	if i == last:
		return
	pos[i] = pos[last]
	hp[i] = hp[last]
	max_hp[i] = max_hp[last]
	speed[i] = speed[last]
	touch[i] = touch[last]
	touch_cd[i] = touch_cd[last]
	hit_frame[i] = hit_frame[last]
	flash[i] = flash[last]
	burn_left[i] = burn_left[last]
	stun[i] = stun[last]
	poison[i] = poison[last]
	poison_left[i] = poison_left[last]
	poison_tick[i] = poison_tick[last]
	bad_poison[i] = bad_poison[last]
	corrode_left[i] = corrode_left[last]
	dot_acc[i] = dot_acc[last]
	conf[i] = conf[last]
	conf_left[i] = conf_left[last]
	conf_step[i] = conf_step[last]
	conf_ang[i] = conf_ang[last]
	desv_left[i] = desv_left[last]
	desv_tick[i] = desv_tick[last]
	desv_dmg[i] = desv_dmg[last]
	desv_cd[i] = desv_cd[last]
	slow[i] = slow[last]
	slow_left[i] = slow_left[last]
	conf_hold[i] = conf_hold[last]
	soak[i] = soak[last]
	soak_left[i] = soak_left[last]
	rooted[i] = rooted[last]
	rooted_left[i] = rooted_left[last]
	vuln[i] = vuln[last]
	vuln_left[i] = vuln_left[last]
	weak[i] = weak[last]
	weak_left[i] = weak_left[last]
	magnet[i] = magnet[last]
	magnet_left[i] = magnet_left[last]
	brk[i] = brk[last]
	brk_left[i] = brk_left[last]
	curse[i] = curse[last]
	hexc[i] = hexc[last]
	hexc_left[i] = hexc_left[last]
	hexc_tick[i] = hexc_tick[last]
	hexc_pow[i] = hexc_pow[last]
	hexc_prof[i] = hexc_prof[last]
	curse_left[i] = curse_left[last]
	fear_left[i] = fear_left[last]
	fear_cool[i] = fear_cool[last]
	wound_left[i] = wound_left[last]
	group_t[i] = group_t[last]
	shat[i] = shat[last]
	shat_left[i] = shat_left[last]
	shat_pool[i] = shat_pool[last]
	shat_cd[i] = shat_cd[last]
	stuck[i] = stuck[last]
	blind[i] = blind[last]
	blind_left[i] = blind_left[last]
	para[i] = para[last]
	para_left[i] = para_left[last]
	cold[i] = cold[last]
	cold_left[i] = cold_left[last]
	brittle[i] = brittle[last]
	leech[i] = leech[last]
	leech_left[i] = leech_left[last]
	leech_tick[i] = leech_tick[last]
	anim_t[i] = anim_t[last]
	los_age[i] = los_age[last]
	lag_t[i] = lag_t[last]
	species[i] = species[last]
	phase[i] = phase[last]
	phase_t[i] = phase_t[last]
	skill_cd[i] = skill_cd[last]
	ai_a[i] = ai_a[last]
	ai_b[i] = ai_b[last]
	lift[i] = lift[last]
	kind[i] = kind[last]
	shield[i] = shield[last]
	shield_t[i] = shield_t[last]
	summoner_of[i] = summoner_of[last]
	minions[i] = minions[last]
	burn_stacks[i] = burn_stacks[last]
	infest[i] = infest[last]
	facing[i] = facing[last]
	frame[i] = frame[last]
	flags[i] = flags[last]
	handle[i] = handle[last]
	_index_of_slot[handle[i] & SLOT_MASK] = i


func _refresh_refs() -> void:
	# Uma busca por tick no máximo, e só quando a referência caiu (nunca por entidade).
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _field == null or not is_instance_valid(_field):
		_field = get_tree().get_first_node_in_group("path") as FlowField
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")


func _allocate() -> void:
	capacity = clampi(capacity, 1, SLOT_MASK + 1)
	pos.resize(capacity)
	hp.resize(capacity)
	max_hp.resize(capacity)
	speed.resize(capacity)
	touch.resize(capacity)
	touch_cd.resize(capacity)
	hit_frame.resize(capacity)
	flash.resize(capacity)
	burn_left.resize(capacity)
	stun.resize(capacity)
	poison.resize(capacity)
	poison_left.resize(capacity)
	poison_tick.resize(capacity)
	bad_poison.resize(capacity)
	corrode_left.resize(capacity)
	dot_acc.resize(capacity)
	conf.resize(capacity)
	conf_left.resize(capacity)
	conf_step.resize(capacity)
	conf_ang.resize(capacity)
	desv_left.resize(capacity)
	desv_tick.resize(capacity)
	desv_dmg.resize(capacity)
	desv_cd.resize(capacity)
	slow.resize(capacity)
	slow_left.resize(capacity)
	conf_hold.resize(capacity)
	soak.resize(capacity)
	soak_left.resize(capacity)
	rooted.resize(capacity)
	rooted_left.resize(capacity)
	vuln.resize(capacity)
	vuln_left.resize(capacity)
	weak.resize(capacity)
	weak_left.resize(capacity)
	magnet.resize(capacity)
	magnet_left.resize(capacity)
	brk.resize(capacity)
	brk_left.resize(capacity)
	curse.resize(capacity)
	hexc.resize(capacity)
	hexc_left.resize(capacity)
	hexc_tick.resize(capacity)
	hexc_pow.resize(capacity)
	hexc_prof.resize(capacity)
	curse_left.resize(capacity)
	fear_left.resize(capacity)
	fear_cool.resize(capacity)
	wound_left.resize(capacity)
	group_t.resize(capacity)
	shat.resize(capacity)
	shat_left.resize(capacity)
	shat_pool.resize(capacity)
	shat_cd.resize(capacity)
	stuck.resize(capacity)
	blind.resize(capacity)
	blind_left.resize(capacity)
	para.resize(capacity)
	para_left.resize(capacity)
	cold.resize(capacity)
	cold_left.resize(capacity)
	brittle.resize(capacity)
	leech.resize(capacity)
	leech_left.resize(capacity)
	leech_tick.resize(capacity)
	anim_t.resize(capacity)
	los_age.resize(capacity)
	lag_t.resize(capacity)
	species.resize(capacity)
	phase.resize(capacity)
	phase_t.resize(capacity)
	skill_cd.resize(capacity)
	ai_a.resize(capacity)
	ai_b.resize(capacity)
	lift.resize(capacity)
	kind.resize(capacity)
	shield.resize(capacity)
	shield_t.resize(capacity)
	summoner_of.resize(capacity)
	minions.resize(capacity)
	burn_stacks.resize(capacity)
	infest.resize(capacity)
	facing.resize(capacity)
	frame.resize(capacity)
	flags.resize(capacity)
	handle.resize(capacity)
	_index_of_slot.resize(capacity)
	_index_of_slot.fill(-1)
	_slot_gen.resize(capacity)
	_slot_gen.fill(0)
	_free_slots.resize(capacity)
	# Pilha de slots livres: o primeiro spawn pega o slot 0.
	for k in capacity:
		_free_slots[k] = capacity - 1 - k
	_free_top = capacity


func _load_cast() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAST_PATH))
	if not parsed is Array:
		push_error("HordeSystem: não foi possível ler %s" % CAST_PATH)
		return
	for info: Dictionary in parsed:
		_add_species(info)


## Troca o elenco por um sorteado (começo da run, sem ninguém vivo) e refaz o atlas do desenho.
func set_cast(cast: RunCast) -> void:
	run_cast = cast
	species_dex.clear()
	species_name.clear()
	species_hp.clear()
	species_spd.clear()
	species_dmg.clear()
	species_xp.clear()
	species_guard.clear()
	species_side.clear()
	species_flags.clear()
	species_kind.clear()
	species_color.clear()
	species_shot_dmg.clear()
	species_shot_cd.clear()
	species_range.clear()
	species_fan_n.clear()
	species_zones.clear()
	species_minion.clear()
	species_type_a.clear()
	species_type_b.clear()
	species_tmask.clear()
	species_atk_anim.clear()
	species_has_atk.clear()
	sheet_w.clear()
	sheet_h.clear()
	sheet_n.clear()
	sheet_rows.clear()
	sheet_ax.clear()
	sheet_ay.clear()
	sheet_dur_start.clear()
	sheet_dur_count.clear()
	sheet_durs.clear()
	_read_behaviors(cast.behaviors)
	for info in cast.defs:
		_add_species(info)
	if renderer:
		renderer.rebuild_atlas()


func _read_behaviors(cfg: Dictionary) -> void:
	var ch: Dictionary = cfg["charger"]
	_ch_trigger = float(ch["trigger"])
	_ch_aim = float(ch["aim"])
	_ch_dash = float(ch["dash"])
	_ch_dash_spd = float(ch["dash_spd"])
	_ch_rest = float(ch["rest"])
	var bo: Dictionary = cfg["bomber"]
	_bo_extra = float(bo["trigger_extra"])
	_bo_fuse = float(bo["fuse"])
	_bo_r = float(bo["zone_r"])
	_bo_dmg = float(bo["dmg"])
	var ju: Dictionary = cfg["jumper"]
	_ju_trigger = float(ju["trigger"])
	_ju_first_lo = float(ju["cd_first_lo"])
	_ju_first_hi = float(ju["cd_first_hi"])
	_ju_cd_lo = float(ju["cd_lo"])
	_ju_cd_hi = float(ju["cd_hi"])
	_ju_retry = float(ju["retry"])
	_ju_wind = float(ju["wind"])
	_ju_air = float(ju["air"])
	_ju_r = float(ju["zone_r"])
	_ju_delay = float(ju["zone_delay"])
	_ju_dmg = float(ju["dmg"])
	_ju_lift = float(ju["lift"])
	var sd: Dictionary = cfg["shielder"]
	_sd_cd = float(sd["cd"])
	_sd_first_lo = float(sd["first_lo"])
	_sd_first_hi = float(sd["first_hi"])
	_sd_count = int(sd["count"])
	_sd_radius = float(sd["radius"])
	_sd_frac = float(sd["frac"])
	_sd_dur = float(sd["dur"])
	var su: Dictionary = cfg["summoner"]
	_su_cd = float(su["cd"])
	_su_range = float(su["range"])
	_su_first_lo = float(su["first_lo"])
	_su_max = int(su["max"])
	_su_per_cast = int(su["per_cast"])
	_su_cap_extra = int(su["cap_extra"])
	_su_hp = float(su["hp"])
	_su_spd = float(su["spd"])
	_su_dmg = float(su["dmg"])
	_su_spawn_x = float(su["spawn_x"])
	_su_spawn_y = float(su["spawn_y"])
	var rn: Dictionary = cfg["runner"]
	_rn_lead_max = float(rn["lead_max"])
	_rn_lead_min_spd = float(rn["lead_min_spd"])
	var roles: Dictionary = cfg["roles"]
	_rn_hp = float(roles["runner_hp"])
	_rn_spd = float(roles["runner_spd"])
	var sh: Dictionary = cfg["shooters"]
	_sh_first_lo = float(sh["first_cd_lo"])
	_sh_keep = float(sh["keep"])
	_sh_retreat = float(sh["retreat"])
	_sh_retreat_spd = float(sh["retreat_spd"])
	var shot: Dictionary = sh["shot"]
	_sh_fan_k = float(shot["fan_k"])
	_sh_spread_two = float(shot["spread_two"])
	_sh_spread_three = float(shot["spread_three"])
	_sh_spread_more = float(shot["spread_more"])
	_sh_cap_one = float(shot["cap_one_until"])
	_sh_cap_two = float(shot["cap_two_until"])
	shots.shot_speed = float(shot["spd"])
	shots.shot_radius = float(shot["r"])
	shots.shot_life = float(shot["life"])
	var beam: Dictionary = sh["beam"]
	_beam_len = float(beam["len"])
	_beam_w = float(beam["w"])
	_beam_delay = float(beam["delay"])
	_beam_dmg = float(beam["dmg"])
	var zone: Dictionary = sh["zone"]
	_zone_r = float(zone["r"])
	_zone_delay = float(zone["delay"])
	_zone_dmg = float(zone["dmg"])
	_zone_sx = float(zone["spread_x"])
	_zone_sy = float(zone["spread_y"])


func _add_species(info: Dictionary) -> void:
	species_dex.append(int(info.get("dex", 19)))
	species_name.append(str(info.get("name", "Rattata")))
	species_hp.append(float(info.get("hp", 12)))
	species_spd.append(float(info.get("spd", 56)))
	species_dmg.append(float(info.get("dmg", 6)))
	species_xp.append(int(info.get("xp", 4)))
	species_guard.append_array(Stats.guards_of_dex(int(info.get("dex", 19))))
	species_side.append(Stats.side_of_dex(int(info.get("dex", 19))))
	var sflags := FLAG_HOVERS if bool(info.get("hovers", false)) else 0
	var kinds := Vector2i(-1, -1)
	if _journal == null:
		_journal = get_node_or_null("/root/Journal")
	if _journal:
		kinds = _journal.call("dex_types", int(info.get("dex", 19)))
		var psychic := (_journal.get("types") as Array).find("psychic")
		if psychic >= 0 and (kinds.x == psychic or kinds.y == psychic):
			sflags |= FLAG_PSYCHIC
		var grass := (_journal.get("types") as Array).find("grass")
		if grass >= 0 and (kinds.x == grass or kinds.y == grass):
			sflags |= FLAG_GRASS
		var electric := (_journal.get("types") as Array).find("electric")
		if electric >= 0 and (kinds.x == electric or kinds.y == electric):
			sflags |= FLAG_ELECTRIC
		var flying := (_journal.get("types") as Array).find("flying")
		if flying >= 0 and (kinds.x == flying or kinds.y == flying):
			sflags |= FLAG_FLYING
		var ground := (_journal.get("types") as Array).find("ground")
		if ground >= 0 and (kinds.x == ground or kinds.y == ground):
			sflags |= FLAG_GROUND
		var rock := (_journal.get("types") as Array).find("rock")
		if rock >= 0 and (kinds.x == rock or kinds.y == rock):
			sflags |= FLAG_ROCK
		var fight := (_journal.get("types") as Array).find("fighting")
		if fight >= 0 and (kinds.x == fight or kinds.y == fight):
			sflags |= FLAG_FIGHT
		var fairy := (_journal.get("types") as Array).find("fairy")
		if fairy >= 0 and (kinds.x == fairy or kinds.y == fairy):
			sflags |= FLAG_FAIRY
		var dark := (_journal.get("types") as Array).find("dark")
		if dark >= 0 and (kinds.x == dark or kinds.y == dark):
			sflags |= FLAG_DARK
		var steel := (_journal.get("types") as Array).find("steel")
		if steel >= 0 and (kinds.x == steel or kinds.y == steel):
			sflags |= FLAG_STEEL
		var water := (_journal.get("types") as Array).find("water")
		if water >= 0 and (kinds.x == water or kinds.y == water):
			sflags |= FLAG_SWIMS
		if flying >= 0 and (kinds.x == flying or kinds.y == flying):
			sflags |= FLAG_SWIMS
		var ice := (_journal.get("types") as Array).find("ice")
		if ice >= 0 and (kinds.x == ice or kinds.y == ice):
			sflags |= FLAG_ICE
	var tnames: Array = []
	if _journal and kinds.x >= 0:
		tnames.append((_journal.get("types") as Array)[kinds.x])
	if _journal and kinds.y >= 0:
		tnames.append((_journal.get("types") as Array)[kinds.y])
	if MapFx.is_airborne(int(info.get("dex", 19)), tnames):
		sflags |= FLAG_AIRBORNE
	species_flags.append(sflags)
	species_kind.append(int(KIND_OF.get(str(info.get("behavior", "chase")), KIND_CHASE)))
	species_color.append(_type_color(kinds.x))
	species_shot_dmg.append(float(info.get("shot_dmg", 0.0)))
	species_shot_cd.append(float(info.get("shot_cd", 0.0)))
	species_range.append(float(info.get("range", 0.0)))
	species_fan_n.append(int(info.get("fan_n", 0)))
	species_zones.append(int(info.get("zones", 0)))
	species_minion.append(int(info.get("minion_sid", -1)))
	species_type_a.append(kinds.x)
	species_type_b.append(kinds.y)
	species_tmask.append(MapFx.pair_mask(kinds.x, kinds.y))
	var beh := str(info.get("behavior", "chase"))
	var atk_name := "Shoot" if beh in ["ranged", "fan", "beamer", "zoner", "summoner", "shielder"] else "Charge"
	var atk_key := atk_name.to_lower()
	species_atk_anim.append(atk_name)
	var has_atk := info.has(atk_key) and (info.get(atk_key) is Dictionary) and not (info.get(atk_key) as Dictionary).is_empty()
	species_has_atk.append(1 if has_atk else 0)
	_add_sheet(info.get("idle", {}))
	_add_sheet(info.get("walk", {}))
	_add_sheet(info.get(atk_key, {}) if has_atk else {})


## Cor do primeiro tipo da espécie (data/type_color.json), a dos avisos no chão do salto.
func _type_color(type_index: int) -> Color:
	if _type_colors.is_empty():
		_type_colors = JSON.parse_string(FileAccess.get_file_as_string(TYPE_COLORS_PATH))
	if _journal != null and type_index >= 0:
		var names := _journal.get("types") as Array
		return Color(str(_type_colors.get(str(names[type_index]), "#ff7a9e")))
	return Color("ff7a9e")


func _add_sheet(meta: Dictionary) -> void:
	sheet_w.append(int(meta.get("w", 32)))
	sheet_h.append(int(meta.get("h", 32)))
	sheet_n.append(int(meta.get("n", 1)))
	sheet_rows.append(int(meta.get("r", 8)))
	sheet_ax.append(float(meta.get("ax", 0.0)))
	sheet_ay.append(float(meta.get("ay", 0.0)))
	var durs: Array = meta.get("d", [])
	sheet_dur_start.append(sheet_durs.size())
	sheet_dur_count.append(durs.size())
	for d: Variant in durs:
		sheet_durs.append(float(d))
