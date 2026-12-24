extends Node2D

const Gen := preload("res://scripts/world_gen.gd")
const FlowField := preload("res://scripts/flow_field.gd")

## Selvagem real do elenco fácil: folha SpriteCollab e stats do tramo 0.

const WATER_SLOW := 0.55 ## velocidade na água para quem não nada nem voa (web enemy.js:677)
## Líquido do mapa do local (MapFx.configure, plano 2026-12-11-mapas-interativos): fator de velocidade de quem não é imune,
## máscara de tipos imunes (0 = vale o `swims` de sempre: Água e Voador), fator de quem nada (tipos `liquid_swim_types`) e a
## correnteza (px/s). Os padrões são os da água de sempre.
static var liquid_slow := WATER_SLOW
static var liquid_slow_imm := 0
static var liquid_swim := 1.0
static var liquid_swim_types := 0
static var liquid_push := Vector2.ZERO
## Correnteza cheia (Ilhas Espuma): quem não nada nem voa não entra na água; já dentro dela, sai.
static var liquid_wall := false
const FLOATER_OFFSET := Vector2(-28, -62)
const FLOATER_COLOR := Color(1.0, 0.9, 0.45)
const FLASH_TINT := Color(1.0, 0.45, 0.4)
# Barra de vida acima dos pés (compartilhada com horde_render.gd).
const HP_BAR_WIDTH := 32.0
const HP_BAR_Y := -46.0
const HP_BAR_HEIGHT := 5.0
const HP_BAR_BACK := Color(0.08, 0.05, 0.05, 0.85)
const HP_BAR_OK := Color(0.35, 0.85, 0.4)
const HP_BAR_LOW := Color(0.9, 0.28, 0.2)
const HP_BAR_LOW_AT := 0.35

var radius := 0.0
var dex := 19
## Defesa contra golpes do jogador [físico, especial] e lado forte dele (Stats), da espécie (setup).
var guard := PackedFloat32Array([1.0, 1.0])
var side := Stats.PHYSICAL
var mon_name := "Rattata"
var hp := 12.0
var max_hp := 12.0
var speed := 48.0
var orbit_radius := 0.0 ## Chefe de longa distância. Zero mantém a perseguição direta.
var touch := 6.0
var hovers := false
var airborne := false ## Voador ou Levitação (MapFx.is_airborne): ignora o chão do mapa
var swims := false ## tipo Água ou Voador: anda na água sem perder velocidade
var tmask := -1 ## tipos em bits (MapFx.pair_mask), para o líquido do local; -1 até saber a espécie
var xp_value := 4
## Brilhante (plano shinies, S3): vem de ShinyWild; ao morrer entra na coleção do jogador.
var shiny := false
var _touch_cd := 0.0
var _flash := 0.0
var burn_stacks := 0
## Grupo da Infestação (Combat.infest), 0 = fora.
var infest := 0
var _burn_left := 0.0
var legend_phase := 0
## Afixos do elite (plano 2026-12-08-elites); vazio fora do grupo "elite".
var affixes: Array[String] = []
## Paralisia restante (s); ver stun().
var stun_t := 0.0
## Parado de propósito (grito de entrada do elite, plano 2026-12-08-elites E3): não anda nem fere pelo toque, mas toma dano.
var hold_t := 0.0
## Dano recebido × isto, DEPOIS do teto de 1% por acerto dos Pokémon do líder: Exposto (× Gyms.exposed_k) e Guarda
## (× guard_k) dos kits da Liga (GymMon). 1 = normal.
var taken_k := 1.0
var on_lethal := Callable() ## chefe que pode não cair: true = a mecânica dele já cuidou da vida
## Ladrão (Meowth do Esconderijo Rocket, plano kanto K6; web enemy.js behavior 'thief'): foge em zigue-zague enquanto
## flee_t > 0 (longe do jogador, além de flee_r px, anda a flee_slow da velocidade). harmless: não fere pelo toque.
var flee_t := 0.0
var flee_r := 300.0
var flee_slow := 0.35
var harmless := false
var _zig := 0.0
var _stun_fx_t := 0.0
const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const RockFx := preload("res://scripts/rock_fx.gd")
const DragonFx := preload("res://scripts/dragon_fx.gd")
const FairyFx := preload("res://scripts/fairy_fx.gd")
const SteelFx := preload("res://scripts/steel_fx.gd")
const DarkFx := preload("res://scripts/dark_fx.gd")
const GhostFx := preload("res://scripts/ghost_fx.gd")
const IceFx := preload("res://scripts/ice_fx.gd")
const ShinyFx := preload("res://scripts/shiny_fx.gd")
var legend_lock := 0.0
var _touch0 := -1.0
var _spd0 := -1.0
var _shot0 := -1.0
var _map: Node
## Flow field, guardado no _ready (antes era buscado no grupo a cada quadro).
var _field: FlowField
## Cache da linha livre até o jogador (FlowField.LOS_EVERY): idade e último resultado.
var _los_age := INF
var _los := false
var _player: Node2D
var _sprite: PmdSprite
## Estados de tipo (plano golpes-psiquico-veneno, T1), os mesmos da horda (horde_system.gd):
## veneno, Gravemente envenenado, Corroído, resto dos danos ao longo do tempo, confusão e Desvarío.
var poison := 0
var _poison_left := 0.0
var _poison_tick := 0.0
var bad_poison := 0
var _corrode_left := 0.0
var _dot_acc := 0.0
var conf := 0
var _conf_left := 0.0
var _conf_step := 0.0
var _conf_ang := 0.0
var _desv_left := 0.0
var _desv_tick := 0.0
var _desv_dmg := 0.0
var _desv_cd := 0.0
var _psychic := false
var slow := 0.0
var _slow_left := 0.0
var _conf_hold := 0.0
## Encharcado, Paralisia e Drenado (plano estados-de-tipo, T1), como na horda.
var soak := 0
var _soak_left := 0.0
## Ancorado (Terra), como na horda; o tipo Terra é imune.
var rooted := 0
var _rooted_left := 0.0
var _earth := false
## Vulnerável (Lutador), como na horda; o tipo Lutador recebe metade.
var vuln := 0
var _vuln_left := 0.0
## Ferida (Dragão), como na horda: tempo restante em s.
var wound_left := 0.0
var _fighter := false
var weak := 0 ## Fraqueza (Fada): acúmulos; o dano que causa × weak_mul()
var _weak_left := 0.0
var magnet := 0 ## Ímã (Aço): acúmulos; cap 4, 5 s (plano golpes-aco, T1)
var _magnet_left := 0.0
var brk := 0 ## Armadura rota (Aço): sem escudo nos selvagens, só o estado (para os checks e o desenho)
var _brk_left := 0.0
var _steel := false
var hexc := 0 ## Maldição (Fantasma): acúmulos; até 4, 1 tique por segundo (plano golpes-fantasma, T1)
var _hexc_left := 0.0
var _hexc_tick := 0.0
var _hexc_pow := 0.0
var _hexc_prof := -1
var curse := 0 ## Anticura (Sombrio): acúmulos; cap 8, 5 s (plano golpes-sombrio, T1)
var _curse_left := 0.0
var _fear_left := 0.0 ## Medo: foge por este tempo (chefes só ficam mais lentos)
var _fear_cool := 0.0
var _dark := false
var _fairy := false
## Agrupados, como na horda.
var group_t := 0.0
## Fragmentado (Pedra), como na horda; o tipo Pedra recebe metade no poço.
var shat := 0
var shat_pool := 0.0
var _shat_left := 0.0
var _shat_cd := 0.0
var _rocky := false
var stuck := 0
## Cegueira (Voador). Os nós não atiram como a horda: o estado só aparece.
var blind := 0
var _blind_left := 0.0
var _flying := false
var para := 0
var _para_left := 0.0
## Frio (Gelo, golpes-gelo T1): acúmulos, tempo que falta e quebradiço.
var cold := 0
var _cold_left := 0.0
var brittle := false
var _ice := false
var leech := 0
var _leech_left := 0.0
var _leech_tick := 0.0
var _grass := false
var _electric := false
static var _snap_buf := PackedInt32Array()
static var _atk_meta_cache: Dictionary = {}


func setup(info: Dictionary) -> void:
	dex = int(info.get("dex", 19))
	guard = Stats.guards_of_dex(dex)
	side = Stats.side_of_dex(dex)
	mon_name = str(info.get("name", "Rattata"))
	max_hp = float(info.get("hp", 12))
	hp = max_hp
	speed = float(info.get("spd", 56)) * RunConfig.enemy_spd_mul()
	touch = float(info.get("dmg", 6))
	hovers = bool(info.get("hovers", false))
	var tk: Vector2i = Journal.dex_types(dex)
	var water_i := Journal.types.find("water")
	var fly_i := Journal.types.find("flying")
	swims = tk.x == water_i or tk.y == water_i or tk.x == fly_i or tk.y == fly_i
	tmask = MapFx.pair_mask(tk.x, tk.y)
	var tnames: Array = []
	if tk.x >= 0:
		tnames.append(Journal.types[tk.x])
	if tk.y >= 0:
		tnames.append(Journal.types[tk.y])
	airborne = MapFx.is_airborne(dex, tnames)
	xp_value = int(info.get("xp", 4))
	shiny = bool(info.get("shiny", false))
	if _sprite:
		_sprite.set_hover_depth(hovers)
		_sprite.shiny = shiny
		if info.has("shoot") or info.has("charge"):
			var book := {"Idle": info.get("idle", {}), "Walk": info.get("walk", {})}
			if info.has("shoot"):
				book["Shoot"] = info["shoot"]
			if info.has("charge"):
				book["Charge"] = info["charge"]
			_sprite.use_line(dex, book)
		else:
			_sprite.use_mon(dex, info.get("idle", {}), info.get("walk", {}))
	if shiny:
		ShinyFx.dress(self)
	# Psíquico é imune à confusão (type-status.js:43).
	var journal := get_node_or_null("/root/Journal")
	if journal:
		var kinds: Vector2i = journal.call("dex_types", dex)
		var psychic := (journal.get("types") as Array).find("psychic")
		_psychic = psychic >= 0 and (kinds.x == psychic or kinds.y == psychic)
		var flying := (journal.get("types") as Array).find("flying")
		_flying = flying >= 0 and (kinds.x == flying or kinds.y == flying)
		var ground := (journal.get("types") as Array).find("ground")
		_earth = ground >= 0 and (kinds.x == ground or kinds.y == ground)
		var rock := (journal.get("types") as Array).find("rock")
		_rocky = rock >= 0 and (kinds.x == rock or kinds.y == rock)
		var fight := (journal.get("types") as Array).find("fighting")
		_fighter = fight >= 0 and (kinds.x == fight or kinds.y == fight)
		var fairy := (journal.get("types") as Array).find("fairy")
		_fairy = fairy >= 0 and (kinds.x == fairy or kinds.y == fairy)
		var steel := (journal.get("types") as Array).find("steel")
		_steel = steel >= 0 and (kinds.x == steel or kinds.y == steel)
		var ice := (journal.get("types") as Array).find("ice")
		_ice = ice >= 0 and (kinds.x == ice or kinds.y == ice)
		var dark := (journal.get("types") as Array).find("dark")
		_dark = dark >= 0 and (kinds.x == dark or kinds.y == dark)
		var grass := (journal.get("types") as Array).find("grass")
		_grass = grass >= 0 and (kinds.x == grass or kinds.y == grass)
		var electric := (journal.get("types") as Array).find("electric")
		_electric = electric >= 0 and (kinds.x == electric or kinds.y == electric)


func _ready() -> void:
	set_physics_process(false)
	radius = Balance.horde_radius
	add_to_group("enemy")
	Combat.register(self)
	z_index = 1
	_map = get_tree().get_first_node_in_group("clearing_map")
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_field = get_tree().get_first_node_in_group("path") as FlowField
	_sprite = PmdSprite.new()
	_sprite.name = "Sprite"
	add_child(_sprite)
	_sprite.use_relief()
	_sprite.set_hover_depth(hovers)


func _exit_tree() -> void:
	Combat.unregister(self)
	if _desv_left > 0.0:
		_desv_left = 0.0
		Combat.desv_end()


## Toca a animação de ataque (`Shoot` ou `Charge`) uma vez no sprite deste inimigo, carregando a folha sob demanda.
func play_attack(anim := "Shoot", spd := 1.25) -> void:
	if _sprite == null or dex <= 0:
		return
	var book := _sprite.sheet_book()
	if not book.has(anim):
		if _atk_meta_cache.is_empty():
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
			if parsed is Dictionary:
				_atk_meta_cache = parsed
		var entry: Variant = _atk_meta_cache.get(str(dex), null)
		if entry is Dictionary and (entry as Dictionary).has(anim):
			book[anim] = (entry as Dictionary)[anim]
	if book.has(anim):
		_sprite.play(anim, spd)


# ---------------------------------------------------------------- estados de tipo (T1)

## Chefe, lendário ou chefe final: o veneno tem teto por tique e o Desvarío é um estalo só.
func _big() -> bool:
	return is_in_group("boss") or is_in_group("legend") or is_in_group("finale")


func poison_add(n: int) -> void:
	if n <= 0:
		return
	poison = mini(Balance.poison_cap, poison + n)
	_poison_left = Balance.poison_dur * Mastery.poison_dur


func bad_poison_add(n: int) -> void:
	if n > 0:
		bad_poison = mini(Balance.bad_poison_cap, bad_poison + n)


func corrode(s: float) -> void:
	_corrode_left = maxf(_corrode_left, s)


func conf_add(n: int, dmg: float, dur_add := 0.0) -> void:
	if n <= 0 or _psychic:
		return
	var prev := conf
	conf = mini(Balance.conf_cap, prev + n)
	_conf_left = Balance.conf_dur * Mastery.conf_dur + dur_add
	if prev < Balance.conf_cap and conf >= Balance.conf_cap:
		_desv_start(dmg)


## Fragmentado: soma até 6 e renova 5 s; ao chegar ao teto, estoura se há poço (type-status.js applyLocal 'shatter').
func shat_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	shat = mini(Balance.shat_cap, shat + n)
	_shat_left = Balance.shat_dur
	if shat >= Balance.shat_cap:
		_shat_try()


func shat_force() -> int:
	var had := shat
	var dmg := minf(max_hp * Balance.shat_cap_hp * Mastery.shat_cap, shat_pool)
	shat_pool = 0.0
	shat = 0
	_shat_left = 0.0
	if dmg >= 1.0 and Combat.shat_depth < Balance.shat_depth:
		RockFx.shatter(get_tree(), global_position, Combat.shat_depth)
		Combat.shatter_burst(global_position, Combat.ref_of(self), dmg)
	return had


func _shat_note(taken: float) -> void:
	shat_pool += taken * (Balance.shat_share_rock if _rocky else Balance.shat_share) * Mastery.shat_share
	_shat_try()


func _shat_try() -> void:
	if Combat.shat_depth >= Balance.shat_depth or _shat_cd > 0.0 or shat_pool <= 0.0:
		return
	if shat < Balance.shat_cap and shat_pool < max_hp * Balance.shat_pool_hp:
		return
	var dmg := minf(max_hp * Balance.shat_cap_hp * Mastery.shat_cap, shat_pool)
	shat_pool = 0.0
	shat = 0
	_shat_left = 0.0
	_shat_cd = Balance.shat_cd
	RockFx.shatter(get_tree(), global_position, Combat.shat_depth)
	Combat.shatter_burst(global_position, Combat.ref_of(self), dmg)


## Agrupados: renova o tempo (só sobe).
func group_add(secs: float) -> void:
	if hp > 0.0:
		group_t = maxf(group_t, secs)


## Fraqueza: soma até 6 e renova 4 s (type-status.js applyLocal 'weak'); Fada recebe metade.
func weak_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	weak = mini(Balance.weak_cap, weak + (ceili(float(n) * 0.5) if _fairy else n))
	_weak_left = Balance.weak_dur


## Ímã: soma até 4 e renova 5 s; `n` < 0 gasta acúmulos (combat-steel.js applyMagnet).
func magnet_add(n: int) -> void:
	if n == 0 or hp <= 0.0:
		return
	magnet = clampi(magnet + n, 0, Balance.magnet_cap)
	if n > 0:
		_magnet_left = Balance.magnet_dur


## Maldição: soma 1 acúmulo (teto 4) com `secs` s e dano `pow_` por acúmulo (combat.js addCurse).
func hexc_add(secs: float, pow_: float, prof: int) -> void:
	if secs <= 0.0 or hp <= 0.0:
		return
	if hexc <= 0:
		_hexc_tick = float(Balance.ghost["curse_tick"])
	hexc = mini(int(Balance.ghost["curse_cap"]), hexc + 1)
	_hexc_left = maxf(_hexc_left, secs)
	_hexc_pow = maxf(_hexc_pow, pow_)
	_hexc_prof = prof


## Dano contínuo (type-status.js hasDot): o Fantasma bate ×1,22 em quem tem.
func has_dot() -> bool:
	return burn_stacks > 0 or poison > 0 or leech > 0 or hexc > 0


## Anticura: soma até 8 e renova 5 s (Sombrio recebe metade); com `fear_at` acúmulos assusta (type-status.js applyHealCut).
func curse_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	curse = mini(Balance.curse_cap, curse + (ceili(float(n) * 0.5) if _dark else n))
	_curse_left = Balance.curse_dur
	if curse >= Balance.fear_at:
		fear_add(Balance.fear_dur * Mastery.fear_dur)


## Medo: foge por `secs` e não fere; chefe, lendário e final não fogem, só ficam 35% mais lentos pelo mesmo tempo.
func fear_add(secs: float) -> void:
	if secs <= 0.0 or hp <= 0.0 or _fear_cool > 0.0:
		return
	_fear_cool = Balance.fear_cool + secs
	curse = mini(curse, Balance.fear_curse_after)
	DarkFx.scared(get_tree(), global_position) # só o desenho (golpes-sombrio, T6)
	if _big():
		slow = maxf(slow, Balance.fear_heavy_slow)
		_slow_left = maxf(_slow_left, secs)
	else:
		_fear_left = maxf(_fear_left, secs)


## Armadura rota: soma até 6 e renova 4 s; Aço é imune (type-status.js applyBreak).
func brk_add(n: int) -> void:
	if n <= 0 or hp <= 0.0 or _steel:
		return
	brk = mini(Balance.break_cap, brk + n)
	_brk_left = Balance.break_dur


## Quanto do dano o inimigo ainda causa (type-status.js outgoingMul).
func weak_mul() -> float:
	return 1.0 if weak <= 0 else maxf(Balance.weak_floor, 1.0 - Balance.weak_per * Mastery.weak_mul * float(weak))


## Vulnerável: soma até 8 e renova 3 s (type-status.js applyLocal 'vuln'); Lutador recebe metade.
func vuln_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	vuln = mini(Balance.vuln_cap, vuln + (ceili(float(n) * 0.5) if _fighter else n))
	_vuln_left = Balance.vuln_dur


## Ferida: 4 s, não acumula; não renova enquanto sobra mais de 3,4 s (combat-dragon.js wound).
func wound_add() -> void:
	if hp <= 0.0 or wound_left > Balance.wound_refresh:
		return
	wound_left = Balance.wound_dur


## Ancorado: soma até 6 e renova 4 s (type-status.js applyLocal 'root').
func root_add(n: int) -> void:
	if n <= 0 or hp <= 0.0 or _earth:
		return
	rooted = mini(Balance.root_cap, rooted + n)
	_rooted_left = Balance.root_dur


func blind_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	blind = mini(Balance.blind_cap, blind + (ceili(float(n) * 0.5) if _flying else n))
	_blind_left = Balance.blind_dur


func soak_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	soak = mini(Balance.soak_cap, soak + (ceili(float(n) * 0.5) if _grass else n))
	_soak_left = Balance.soak_dur * Mastery.soak_dur


## Frio (type-status.js applyLocal): teto 8, 3 s, Gelo recebe metade; ao chegar ao teto congela 0,45 s (chefe, lendário e final × 0,35) e deixa quebradiço.
func cold_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	if _ice:
		n = (n + 1) >> 1
	var prev := cold
	cold = mini(Balance.cold_cap, prev + n)
	_cold_left = Balance.cold_dur
	if prev < Balance.cold_cap and cold >= Balance.cold_cap:
		stun(Balance.cold_freeze * Mastery.cold_freeze * (Balance.cold_freeze_heavy if _big() else 1.0))
		brittle = true
		IceFx.freeze(get_tree(), global_position, Balance.cold_freeze * Mastery.cold_freeze * (Balance.cold_freeze_heavy if _big() else 1.0)) # só o desenho (golpes-gelo, T6)


## Quebradiço: gasta o estado e diz se havia.
func brittle_take() -> bool:
	var b := brittle
	brittle = false
	if b:
		IceFx.brittle_snap(get_tree(), global_position) # só o desenho (golpes-gelo, T6): o gelo estala
	return b


## Paralisia: ao chegar a 8, trava 0,28 s (chefe, lendário e final × 0,35). Elétrico é imune.
func para_add(n: int) -> void:
	if n <= 0 or hp <= 0.0 or _electric:
		return
	var prev := para
	para = mini(Balance.para_cap, prev + n)
	_para_left = Balance.para_dur
	if prev < Balance.para_cap and para >= Balance.para_cap:
		stun(Balance.para_stun * Mastery.para_stun * (Balance.para_stun_heavy if _big() else 1.0))
		var body := global_position - Vector2(0, 16)
		Fx.spawn(get_tree(), Fx.E_SPARK, body, Vector2(48, 48), 0.24)
		Fx.spawn(get_tree(), Fx.L_FLASH, body, Vector2(64, 64), 0.18, Fx.LIGHT_PARALYSIS)


func leech_add(n: int) -> void:
	if n <= 0 or hp <= 0.0:
		return
	leech = mini(Balance.leech_cap, leech + (ceili(float(n) * 0.5) if _grass else n))
	_leech_left = Balance.leech_dur


func soak_mul() -> float:
	return 1.0 + minf(Balance.soak_max, Balance.soak_per * float(soak)) if soak > 0 else 1.0


func slow_add(factor: float, s: float) -> void:
	slow = maxf(slow, factor)
	_slow_left = maxf(_slow_left, s)


func hold_conf(s: float) -> void:
	_conf_hold = maxf(_conf_hold, s)


func conf_spend(n: int) -> int:
	var sp := mini(n, conf)
	conf -= sp
	if conf <= 0:
		conf = 0
		_conf_left = 0.0
	return sp


## combat-psychic.js forceDesv: ignora a carência (e, nos comuns, o teto de vítimas).
func desv_force(dmg: float) -> void:
	if _psychic or _desv_left > 0.0:
		return
	_desv_cd = 0.0
	if _big():
		_desv_start(dmg)
		return
	_desv_left = Balance.desv_dur
	_desv_tick = 0.0
	_desv_dmg = maxf(Balance.desv_dmg_min, dmg * Balance.desv_dmg_mul)
	Combat.desv_begin()


## combat-psychic.js desvario: chefe leva um estalo (máx(4, golpe)) e não perde o rumo, carência
## 6 s; os outros andam a esmo 2 s e estalam nos vizinhos.
func _desv_start(dmg: float) -> void:
	if _desv_cd > 0.0 or _desv_left > 0.0:
		return
	if _big():
		_desv_cd = Balance.desv_boss_cd
		hurt(maxf(Balance.desv_dmg_min, dmg), "Desvarío")
		return
	if Combat.desv_count() >= Balance.desv_max:
		return
	_desv_left = Balance.desv_dur
	_desv_tick = 0.0
	_desv_dmg = maxf(Balance.desv_dmg_min, dmg * Balance.desv_dmg_mul)
	Combat.desv_begin()


func _desv_snap() -> void:
	if _snap_buf.is_empty():
		_snap_buf.resize(Combat.MAX_REFS)
	var at := global_position
	var reach := Balance.desv_radius
	var n := Combat.each_in_circle(at, reach, _snap_buf)
	Fx.spawn(get_tree(), Fx.P_SNAP, at - Vector2(0, 14), Vector2(64, 64), 0.3)
	for k in n:
		var ref := _snap_buf[k]
		if Combat.node_of(ref) == self:
			continue
		var rr := reach + Combat.radius(ref)
		if at.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, _desv_dmg, "Desvarío", Combat.desv_prof)


func _tick_status(delta: float) -> void:
	if poison > 0:
		_poison_left -= delta
		_poison_tick -= delta
		if _poison_tick <= 0.0:
			_poison_tick = maxf(Balance.dot_floor, Balance.poison_every * Upgrades.run_dot_cd)
			var run := get_tree().get_first_node_in_group("run")
			var lvl := float(run.get("level")) if run else 1.0
			var p := float(poison)
			var dmg := (max_hp * Balance.poison_hp_pct * p + Balance.poison_stack_flat * p * (1.0 + lvl * Balance.poison_level_scale)) * Mastery.poison_dmg
			dmg *= minf(Balance.poison_state_cap, (1.0 + Balance.bad_poison_per * float(bad_poison)) * (Balance.corrode_mul if _corrode_left > 0.0 else 1.0))
			dmg *= Upgrades.run_dot_dmg # o teto de chefe vem depois (enemy.js:630)
			if is_in_group("boss"):
				dmg = minf(dmg, max_hp * Balance.poison_boss_tick_cap)
			_dot_acc += dmg
			if _dot_acc >= 1.0:
				var whole := floorf(_dot_acc)
				_dot_acc -= whole
				hurt(whole, "Veneno")
		if _poison_left <= 0.0:
			poison = 0
			bad_poison = 0
	if _corrode_left > 0.0:
		_corrode_left -= delta
	if rooted > 0:
		_rooted_left -= delta
		if _rooted_left <= 0.0:
			rooted = 0
	if _shat_cd > 0.0:
		_shat_cd -= delta
	if shat > 0:
		_shat_left -= delta
		if _shat_left <= 0.0:
			shat = 0
			shat_pool = 0.0
	if group_t > 0.0:
		group_t -= delta
	if wound_left > 0.0:
		wound_left = maxf(0.0, wound_left - delta)
	if weak > 0:
		_weak_left -= delta
		if _weak_left <= 0.0:
			weak = 0
	if hexc > 0:
		_hexc_left -= delta
		_hexc_tick -= delta
		if _hexc_tick <= 0.0:
			_hexc_tick += float(Balance.ghost["curse_tick"])
			GhostFx.curse_tick(get_tree(), global_position) # só o desenho (golpes-fantasma, T6)
			Combat.strike(Combat.ref_of(self), _hexc_pow * float(hexc), Combat.prof_name(_hexc_prof), -1)
		if _hexc_left <= 0.0:
			hexc = 0
	if curse > 0:
		_curse_left -= delta
		if _curse_left <= 0.0:
			curse = 0
	if _fear_cool > 0.0:
		_fear_cool -= delta
	if magnet > 0:
		_magnet_left -= delta
		if _magnet_left <= 0.0:
			magnet = 0
	if brk > 0:
		_brk_left -= delta
		if _brk_left <= 0.0:
			brk = 0
	if vuln > 0:
		_vuln_left -= delta
		if _vuln_left <= 0.0:
			vuln = 0
	if blind > 0:
		_blind_left -= delta
		if _blind_left <= 0.0:
			blind = 0
	if soak > 0:
		_soak_left -= delta
		if _soak_left <= 0.0:
			soak = 0
	if para > 0:
		_para_left -= delta
		if _para_left <= 0.0:
			para = 0
	if cold > 0:
		_cold_left -= delta
		if _cold_left <= 0.0:
			cold = 0
	if leech > 0:
		_leech_left -= delta
		if _leech_left <= 0.0:
			leech = 0
		else:
			_leech_tick -= delta
			if _leech_tick <= 0.0:
				_leech_tick = Balance.leech_every
				var run := get_tree().get_first_node_in_group("run")
				var lvl := float(run.get("level")) if run else 1.0
				var ld := Balance.leech_per * Mastery.leech_dmg * float(leech) * (1.0 + Balance.leech_level * lvl)
				if _player and is_instance_valid(_player) and not bool(_player.get("down")):
					_player.set("hp", minf(float(_player.get("max_hp")), float(_player.get("hp")) + ld * Balance.leech_heal * Mastery.leech_heal))
					Parts.burst(get_tree(), Parts.MOTE, global_position - Vector2(0, 16), 2, 50.0, -PI * 0.5, 2.0, Color(0.6, 1.0, 0.5), 3.0, 1.4)
				_dot_acc += ld
				if _dot_acc >= 1.0:
					var whole := floorf(_dot_acc)
					_dot_acc -= whole
					hurt(whole, "Drenado")
	if _slow_left > 0.0:
		_slow_left -= delta
		if _slow_left <= 0.0:
			slow = 0.0
	if _desv_cd > 0.0:
		_desv_cd -= delta
	if _desv_left > 0.0:
		_desv_left -= delta
		_desv_tick -= delta
		if _desv_tick <= 0.0 and _desv_left > 0.0:
			_desv_tick = Balance.desv_every
			_desv_snap()
		if _desv_left <= 0.0:
			_desv_left = 0.0
			_desv_cd = Balance.desv_cd
			Combat.desv_end()
	elif _conf_hold > 0.0:
		_conf_hold -= delta
	elif conf > 0:
		_conf_left -= delta
		if _conf_left <= 0.0:
			conf = 0
			_conf_left = 0.0
	# Indicador do estado de maior prioridade (plano estados-de-tipo, T2), como na horda: um por vez,
	# a cada 12 quadros; veneno e Encharcado a cada 36.
	var frame_ := Engine.get_physics_frames()
	if frame_ % 12 == 0:
		var slow_beat := frame_ % 36 == 0
		var at := global_position
		# Agrupados (plano golpes-lutador, T5): anel no pé, fora da fila de um indicador por vez.
		if slow_beat and group_t > 0.0:
			Fx.spawn(get_tree(), Fx.FT_GROUP, at + Vector2(0, 2), Vector2(48, 26), 0.62)
		if slow_beat and wound_left > 0.0:
			# Ferida (golpes-dragao, T6): fissura cobalto no corpo, fora da fila.
			DragonFx.wound(get_tree(), at)
		if slow_beat and weak > 0:
			# Fraqueza (golpes-fada, T6): anel rosa-prata no pé e purpurina, fora da fila.
			FairyFx.weak(get_tree(), at, weak)
		if slow_beat and (magnet > 0 or brk > 0):
			# Ímã e Armadura rota (golpes-aco, T6): fora da fila.
			SteelFx.status(get_tree(), at, magnet, brk)
		if _fear_left > 0.0:
			# Medo e Anticura (golpes-sombrio, T6): fora da fila, como na horda.
			DarkFx.fear(get_tree(), at, at)
		elif slow_beat and curse > 0:
			DarkFx.status(get_tree(), at, curse, at)
		if slow_beat and hexc > 0:
			# Maldição (golpes-fantasma, T6): chamas frias sobre a cabeça, fora da fila.
			GhostFx.status(get_tree(), at, hexc, at)
		if slow_beat and (cold > 0 or brittle):
			# Frio e quebradiço (golpes-gelo, T6): geada e cristais no corpo; rachaduras no quebradiço. Fora da fila.
			IceFx.status(get_tree(), at, cold, brittle, at)
		if conf > 0:
			Fx.spawn(get_tree(), Fx.P_DAZE, at - Vector2(0, 36), Vector2(28, 12), 0.22)
		elif para > 0:
			Fx.spawn(get_tree(), Fx.S_SPARK, at - Vector2(0, 16), Vector2(34, 34), 0.22)
		elif leech > 0:
			Fx.spawn(get_tree(), Fx.S_SEED, at - Vector2(0, 18), Vector2(28, 36), 0.22)
		elif slow_beat and poison > 0:
			Fx.spawn(get_tree(), Fx.V_BUBBLE, at - Vector2(0, 28), Vector2(18, 26), 0.5, 1.0 if _corrode_left > 0.0 else 0.0)
		elif slow_beat and vuln > 0:
			Fx.spawn(get_tree(), Fx.FT_VULN, at - Vector2(0, 48), Vector2(34, 18), 0.62, float(vuln))
		elif slow_beat and (shat > 0 or stuck > 0):
			# Fragmentado e pedras cravadas (plano golpes-pedra, T5), um pouco mais alto, como o Vulnerável.
			RockFx.status(get_tree(), at - Vector2(0, 4), shat, stuck, RockFx.SHAT_LIFE)
		elif slow_beat and blind > 0:
			Fx.spawn(get_tree(), Fx.FL_BLIND, at - Vector2(0, 30), Vector2(34, 16), 0.66)
		elif slow_beat and rooted > 0:
			Fx.spawn(get_tree(), Fx.GR_ROOT, at - Vector2(0, 3), Vector2(40, 36), 0.62, float(rooted))
		elif slow_beat and soak > 0:
			Fx.spawn(get_tree(), Fx.S_DRIP, at - Vector2(0, 20), Vector2(26, 40), 0.6)


func _conf_off(delta: float) -> float:
	_conf_step -= delta
	if _desv_left > 0.0:
		if _conf_step <= 0.0:
			_conf_step = Balance.desv_step
			_conf_ang = Rng.horde.randf_range(-PI, PI)
		return _conf_ang
	if _conf_step <= 0.0:
		_conf_step = Balance.conf_step
		var mag := Balance.conf_base + Balance.conf_per * float(conf)
		_conf_ang = mag if Rng.horde.randf() < 0.5 else -mag
	return _conf_ang


## Paralisa por `s` s. Porte de enemy.js applyStun: chefe final no máximo 0,15 s e lendário
## da fase 2 em diante no máximo 0,2 s.
func stun(s: float) -> void:
	if is_in_group("finale"):
		s = minf(s, 0.15)
	if is_in_group("legend") and legend_phase >= 2:
		s = minf(s, 0.2)
	stun_t = maxf(stun_t, s)


func ignite(stacks: int) -> void:
	burn_stacks += maxi(1, stacks)
	_burn_left = maxf(_burn_left, Balance.burn_first_tick)


var _by_map := false ## o golpe em curso vem do cenário (hurt_share)


## Golpe do cenário (viga, estátua, casca de gelo): fração da vida máxima, sem o teto por golpe dos líderes (Gyms.hit_cap_pct).
func hurt_share(k: float, nome: String) -> void:
	_by_map = true
	hurt(max_hp * k, nome)
	_by_map = false


## `echo`: cópia da Infestação (não se reparte de novo).
func hurt(amount: float, nome: String = "", echo: bool = false) -> void:
	# Lê e consome a marca de crítico já na entrada: uma morte em cadeia não a herda.
	var crit := Combat.take_crit()
	var brown := Combat.take_root_hit()
	var dealt_f := amount
	# Vulnerável: todo dano recebido × (1 + 0,04 × acúmulos), menos a cópia da Infestação (enemy.js hurt).
	if vuln > 0 and not echo:
		dealt_f *= 1.0 + Balance.vuln_dmg_per * Mastery.vuln_mul * float(vuln)
	if not affixes.is_empty() and not echo:
		dealt_f = (get_node("Affix") as EliteAffix).on_hurt(dealt_f, nome, crit)
	if is_in_group("legend") and legend_phase > 0:
		dealt_f = _legend_hit(amount)
	if is_in_group("gym_member") and max_hp > 0.0:
		Gyms.ensure()
		if Gyms.hit_cap_pct > 0.0 and not _by_map:
			dealt_f = minf(dealt_f, maxf(1.0, max_hp * Gyms.hit_cap_pct))
		if taken_k != 1.0:
			dealt_f *= taken_k
	if dealt_f < 1.0:
		return
	var dealt := maxi(1, int(dealt_f))
	var taken := minf(float(dealt), maxf(hp, 0.0))
	DamageMeter.add(nome, taken)
	var group := infest
	var own := Combat.ref_of(self) if group != 0 else Combat.NONE
	hp -= float(dealt)
	if shat > 0 and not echo:
		_shat_note(taken)
	_flash = Balance.hit_flash
	if echo:
		if DamageNumbers.enabled and taken >= 1.0:
			DamageNumbers.emit(get_tree(), global_position + FLOATER_OFFSET, "-%d" % int(taken), 14, Combat.Infestation.COLOR, true)
	else:
		_floater(dealt, nome, crit, brown)
	if hp <= 0.0 and on_lethal.is_valid() and bool(on_lethal.call()):
		return # renasceu (Moltres da Estrada Vitória)
	if hp <= 0.0:
		# Quem morre sai do grupo na hora; o golpe que mata ainda se reparte.
		if group != 0:
			Combat.infest.leave(own, group)
			infest = 0
		Sfx.at(Sfx.BOSS_DOWN if is_in_group("boss") or is_in_group("legend") or is_in_group("elite") else Sfx.FAINT, global_position)
		var run := get_tree().get_first_node_in_group("run")
		if run and run.has_method("note_kill"):
			run.note_kill(is_in_group("boss") or is_in_group("legend"), dex)
		if is_in_group("boss") and run and run.has_method("note_boss"):
			run.note_boss()
		var journal := get_node_or_null("/root/Journal")
		if journal:
			var kinds: Vector2i = journal.call("dex_types", dex)
			journal.call("note_kill", kinds.x, kinds.y, is_in_group("boss"), dex if is_in_group("legend") else 0)
		if is_in_group("finale") and run and run.has_method("win"):
			run.win()
		if shiny:
			ShinyWild.caught(self)
		_drop_loot()
		queue_free()
	if group != 0 and not echo:
		Combat.infest.share(group, own, taken, global_position)


func _drop_loot() -> void:
	var host: Node = get_tree().get_first_node_in_group("world")
	if host == null:
		return
	drop_gem(host, global_position, xp_value)
	if is_in_group("elite"):
		Elite.drop_loot(host, global_position, self)
		return
	if is_in_group("legend"):
		drop_item(host, "ticket", global_position + Vector2(18, -8))
		if Rng.loot.randf() < 1.0 / 12.0:
			drop_item(host, "ticket10", global_position + Vector2(0, -16))
		_drop_token(host, 1.0 / 4.0)
		drop_actives(host, "legend", global_position)
		return
	drop_extra(host, global_position)
	if is_in_group("finale"):
		drop_item(host, "ticket", global_position + Vector2(18, -8))
		if Rng.loot.randf() < 1.0 / 12.0:
			drop_item(host, "ticket10", global_position + Vector2(0, -16))
		_drop_token(host, 1.0 / 6.0)
	elif is_in_group("boss"):
		if Rng.loot.randf() < 0.2:
			drop_item(host, "ticket10", global_position + Vector2(0, -16))
		_drop_token(host, 1.0 / 6.0)
		drop_actives(host, "boss", global_position)
		drop_held(host, true, global_position + Vector2(0.0, 22.0))
	else:
		drop_ticket_roll(host, global_position)


## Loot comum, compartilhado com a horda em lote (horde_system.gd). A ordem dos sorteios no
## Rng.loot é a mesma do wild_enemy: gema (sem sorteio), extra, ticket.
static func drop_gem(host: Node, at: Vector2, xp: int) -> void:
	if xp <= 0:
		return
	var gem := Node2D.new()
	gem.set_script(preload("res://scripts/xp_gem.gd"))
	host.add_child(gem)
	gem.global_position = at
	gem.call("setup", xp)


## Cura, ímã ou bomba. Faixas acumuladas, como js/entities/pickup.js:99-101.
static func drop_extra(host: Node, at: Vector2) -> void:
	var roll := Rng.loot.randf()
	var heal_to := Balance.heal_chance
	var magnet_to := heal_to + Balance.magnet_chance
	if roll < heal_to:
		drop_item(host, "heal", at)
	elif roll < magnet_to:
		drop_item(host, "magnet", at)
	elif roll < magnet_to + Balance.bomb_chance:
		drop_item(host, "bomb", at)


static func drop_ticket_roll(host: Node, at: Vector2) -> void:
	# "Sorte de tickets" do treinador multiplica a chance comum (pickup.js:94, ticketMul).
	if Rng.loot.randf() < Balance.ticket_chance * Upgrades.run_ticket_mul * Traits.ticket_mul * RunConfig.diff.tickets: # Emblema do Ticket; × dificuldade
		drop_item(host, "ticket", at)


## Ficha de troca (verde) ou de veto (vermelha) de chefe: 1/6 (1/4 do lendário), metade e metade (pickup.js:90).
func _drop_token(host: Node, chance: float) -> void:
	if Rng.loot.randf() < chance + Traits.tokens: # Emblema do Sorteio (pickup.js:151 tokExtra)
		drop_item(host, "rrTok" if Rng.loot.randf() < 0.5 else "banTok", global_position + Vector2(0, -28))


## Moeda do baú (web pickup `coin`): soma `value` às moedas da run, que entram no pagamento do fim.
static func drop_coin(host: Node, at: Vector2, value: int) -> void:
	var drop := Node2D.new()
	drop.set_script(preload("res://scripts/pickups.gd"))
	host.add_child(drop)
	drop.global_position = at
	drop.call("setup", "coin")
	drop.set("value", value)


## Itens ativos de uma fonte ("legend" ou "boss"): quantos e quais saem de active_items.gd, com o Faro de tesouro e Rng.items.
static func drop_actives(host: Node, src: String, at: Vector2) -> int:
	var n := ActiveItems.roll_count(src, Upgrades.run_item_luck, Rng.items)
	# Master Ball (actives.js roll): antes do sorteio comum, se o jogador ainda não leva uma (nem acabou de cair outra).
	var bag := ActiveBag.of(host.get_tree()) if n > 0 else null
	var master := bag != null and bag.has_item(ActiveItems.index_of("masterball"))
	for k in n:
		var item := ActiveItems.roll_master(src, master, Rng.items)
		if item != ActiveItems.NONE:
			master = true
		else:
			item = ActiveItems.pick(src, Rng.items)
		if item != ActiveItems.NONE:
			drop_active(host, item, at + Vector2(Rng.items.randf_range(-34.0, 34.0), Rng.items.randf_range(-24.0, 24.0)))
	return n


## Objeto equipável (plano 2026-12-08-itens, B4): sorteia fora dos que o jogador já leva; lendário só de chefe.
## Sem jogador ou sem objeto sobrando, não solta nada.
static func drop_held(host: Node, boss: bool, at: Vector2) -> bool:
	var bag := HeldBag.of(host.get_tree())
	if bag == null:
		return false
	var item := HeldItems.roll(bag.owned, boss, bag.useful_types(), Rng.items)
	if item == HeldItems.NONE:
		return false
	var drop := Node2D.new()
	drop.set_script(preload("res://scripts/pickups.gd"))
	host.add_child(drop)
	drop.global_position = at
	drop.call("setup", "held")
	drop.set("value", item)
	return true


static func drop_active(host: Node, item: int, at: Vector2) -> void:
	var drop := Node2D.new()
	drop.set_script(preload("res://scripts/pickups.gd"))
	host.add_child(drop)
	drop.global_position = at
	drop.call("setup", "active")
	drop.set("value", item)


static func drop_item(host: Node, drop_kind: String, at: Vector2) -> void:
	var drop := Node2D.new()
	drop.set_script(preload("res://scripts/pickups.gd"))
	host.add_child(drop)
	drop.global_position = at
	drop.call("setup", drop_kind)


func _floater(dealt: int, nome: String, crit: bool = false, brown: bool = false) -> void:
	if not DamageNumbers.enabled:
		return
	if crit:
		DamageNumbers.emit_crit(get_tree(), global_position, global_position + FLOATER_OFFSET, "%s  -%d!" % [nome, dealt])
		return
	# Acerto de Terra que o Ancorado multiplicou acima de ×1,15: número marrom (plano golpes-terra, T5).
	# Golpe de Dragão com a regra do tipo acima de ×1,15: número violeta (golpes-dragao, T6; vida de antes do acerto).
	var col := Combat.ROOT_NUM_COLOR if brown else FLOATER_COLOR
	if not brown:
		var lost := 1.0 - (hp + float(dealt)) / maxf(max_hp, 1.0) + (Balance.wound_lost if wound_left > 0.0 else 0.0)
		if DragonFx.violet_num(nome, clampf(lost, 0.0, 1.0), Balance.dragon_lost_k):
			col = DragonFx.NUM_COLOR
	DamageNumbers.emit(get_tree(), global_position + FLOATER_OFFSET, "%s  -%d" % [nome, dealt], 16, col, true)


func _legend_hit(amount: float) -> float:
	if legend_lock > 0.0:
		amount *= 0.2
	amount = minf(maxf(0.0, amount), max_hp * 0.01)
	if legend_lock > 0.0:
		var hold := _legend_hold()
		if hp - amount < hold:
			return maxf(0.0, hp - hold)
		return amount
	if legend_phase >= 1 and legend_phase <= 2:
		var gate := 0.70 if legend_phase == 1 else 0.35
		var floor_hp: float = floor(max_hp * gate) + 1.0
		if hp - amount < floor_hp:
			var dealt := maxf(0.0, hp - floor_hp)
			_legend_advance()
			return dealt
	return amount


func _legend_hold() -> float:
	var gate := 0.70 if legend_phase <= 2 else 0.35
	return float(floor(max_hp * gate)) + 1.0


func _legend_advance() -> void:
	legend_phase += 1
	legend_lock = 1.4 if legend_phase >= 3 else 1.0
	if _touch0 < 0.0:
		_touch0 = touch
		_spd0 = speed
	var scale := 1.12 if legend_phase == 2 else 1.2
	touch = _touch0 * scale
	speed = _spd0 * (1.08 if legend_phase == 2 else 1.08)
	var brain := get_node_or_null("Brain")
	if brain:
		if _shot0 < 0.0:
			_shot0 = float(brain.get("power"))
		brain.set("power", _shot0 * scale)
	var rift := get_tree().get_first_node_in_group("rift")
	if rift and rift.has_method("note_phase"):
		rift.call("note_phase", self, legend_phase)


## O deslocamento orbital e os disparos compartilham o relógio de física do chefe.
func start_orbit(distance: float) -> void:
	orbit_radius = distance
	set_process(false)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_tick_body(delta)


func _process(delta: float) -> void:
	_tick_body(delta)


func _tick_body(delta: float) -> void:
	if legend_phase > 0 and legend_lock > 0.0:
		legend_lock = maxf(0.0, legend_lock - delta)
	if burn_stacks > 0:
		_burn_left -= delta
		if _burn_left <= 0.0:
			_burn_left = maxf(Balance.dot_floor, Balance.burn_tick * Upgrades.run_dot_cd * Mastery.burn_cd)
			hurt(float(burn_stacks) * Balance.burn_damage_per_stack * Upgrades.run_dot_dmg * Mastery.burn_dmg, "Queimadura")
			burn_stacks = maxi(0, burn_stacks - 1)
	_tick_status(delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		return
	if _touch_cd > 0.0:
		# Encharcado: os ataques correm mais devagar (type-status.js atkRate).
		_touch_cd -= delta * (maxf(1.0 - Balance.soak_max, 1.0 - minf(Balance.soak_max, Balance.soak_per * float(soak))) if soak > 0 else 1.0)
	if _flash > 0.0:
		_flash -= delta
		queue_redraw()
	_los_age += delta
	if hold_t > 0.0:
		hold_t -= delta
		if _sprite:
			var look := _player.global_position - global_position
			_sprite.facing = PmdSprite.dir_from_angle(look.angle())
			_sprite.loop("Idle", 1.6)
			_sprite.advance(delta)
			_sprite.modulate = Color(1, 1, 1) if _flash <= 0.0 else FLASH_TINT
		queue_redraw()
		return
	if stun_t > 0.0:
		stun_t -= delta
		# Estática sobre o paralisado (visual, T3b), a cada 0,1 s.
		_stun_fx_t -= delta
		if _stun_fx_t <= 0.0:
			_stun_fx_t = 0.1
			var body := global_position - Vector2(0, 14.0 + radius * 0.5)
			Parts.burst(get_tree(), Parts.SPARK, body, 3, 70.0, -PI * 0.5, TAU, Color(0.7, 0.85, 1.0), 2.0, 0.25, global_position.y)
		if _sprite:
			_sprite.loop("Idle", 1.0)
			_sprite.advance(delta)
			_sprite.modulate = Color(1, 1, 1) if _flash <= 0.0 else FLASH_TINT
		queue_redraw()
		return
	if flee_t > 0.0:
		# Ladrão: foge do jogador em zigue-zague (enemy.js: atan2(-dy, -dx) + sin(zig × 2,2) × 0,7; bateu, muda o rumo).
		flee_t -= delta
		_zig += delta
		var off := global_position - _player.global_position
		var ang := off.angle() + sin(_zig * 2.2) * 0.7
		var k := 1.0 if off.length_squared() < flee_r * flee_r else flee_slow
		var run_step := _free_step(Vector2.from_angle(ang), delta) * k
		if run_step != Vector2.ZERO:
			global_position += run_step
		else:
			_zig += 1.4
		if _sprite:
			_sprite.facing = PmdSprite.dir_from_angle(ang)
			_sprite.loop("Walk", 1.4)
			_sprite.advance(delta)
			_sprite.modulate = Color(1, 1, 1) if _flash <= 0.0 else FLASH_TINT
		queue_redraw()
		return
	if _fear_left > 0.0:
		# Medo: foge do jogador e não fere.
		_fear_left -= delta
		var away := global_position - _player.global_position
		var flee := away.normalized() if away.length_squared() > 1.0 else Vector2.RIGHT
		var flee_step := _free_step(flee, delta)
		if flee_step != Vector2.ZERO:
			global_position += flee_step
		if _sprite:
			_sprite.facing = PmdSprite.dir_from_angle(flee.angle() + PI)
			_sprite.loop("Walk", speed / 110.0)
			_sprite.advance(delta)
			_sprite.modulate = Color(1, 1, 1) if _flash <= 0.0 else FLASH_TINT
		queue_redraw()
		return
	var aim := _player.global_position - global_position
	var dist := aim.length()
	var stop := radius + Balance.horde_stop_margin
	var moving := false
	if dist > stop:
		var wish := aim / dist
		if _field == null or not is_instance_valid(_field):
			_field = get_tree().get_first_node_in_group("path") as FlowField
		# Quem voa vai reto (pathing.js: "los que flotan no lo necesitan").
		if _field and not hovers:
			var tile := _field.path_tile(global_position)
			if tile >= 0:
				# Linha livre até o jogador: refeita a cada LOS_EVERY (pathing.js:82).
				if _los_age > FlowField.LOS_EVERY:
					_los_age = 0.0
					_los = _field.clear_line(global_position, _player.global_position, FlowField.LINE_RADIUS)
				if not _los:
					var around := _field.next_dir(global_position, tile, FlowField.LINE_RADIUS)
					if around != Vector2.ZERO:
						wish = around
		# Sem espaço para ler o leque, a aproximação vira uma órbita de frente para o alvo.
		if orbit_radius > 0.0 and dist < orbit_radius * 1.5:
			var radial := clampf((dist / orbit_radius - 1.0) * 2.0, -1.0, 1.0)
			wish = (wish * radial + wish.orthogonal() * (1.0 - absf(radial))).normalized()
		if conf > 0:
			wish = wish.rotated(_conf_off(delta))
		var step := _free_step(wish, delta)
		if step != Vector2.ZERO:
			global_position += step
			moving = true
			wish = step.normalized()
		if orbit_radius <= 0.0:
			aim = wish * dist
	elif not harmless and _touch_cd <= 0.0 and _player.has_method("hurt") and not bool(_player.get("down")):
		_player.hurt(touch * weak_mul(), mon_name, side, -1, -1, Balance.boss_true_frac if _big() else 0.0) # chefe: parte é dano real
		_touch_cd = Balance.touch_cooldown
		# Emblema do Espelho (combat.js bounce): devolve parte do toque que entrou.
		if Traits.reflect > 0.0 and int(_player.get("hit_frame")) == Engine.get_physics_frames():
			hurt(maxf(1.0, touch * weak_mul() * Traits.reflect), "Espelho")
	if _sprite:
		var face := aim.angle() if dist > 4.0 else 0.0
		_sprite.facing = PmdSprite.dir_from_angle(face)
		_sprite.loop("Walk" if moving else "Idle", speed / 110.0 if moving else 1.0)
		_sprite.advance(delta)
		_sprite.modulate = Color(1, 1, 1) if _flash <= 0.0 else FLASH_TINT
	queue_redraw()


func _draw() -> void:
	if not affixes.is_empty():
		return # o elite tem a barra grande dele (elite_fx.gd)
	var fill := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	draw_rect(Rect2(-HP_BAR_WIDTH * 0.5, HP_BAR_Y, HP_BAR_WIDTH, HP_BAR_HEIGHT), HP_BAR_BACK)
	var tone := HP_BAR_OK if fill > HP_BAR_LOW_AT else HP_BAR_LOW
	draw_rect(Rect2(-HP_BAR_WIDTH * 0.5, HP_BAR_Y, HP_BAR_WIDTH * fill, HP_BAR_HEIGHT), tone)


func _free_step(wish: Vector2, delta: float) -> Vector2:
	var sl := slow + Balance.para_slow_per * float(para) + Balance.cold_slow_per * float(cold) + Balance.root_slow_per * float(rooted)
	var spd := speed * (1.0 - minf(Balance.slow_cap, sl)) if sl > 0.0 else speed
	if Weather.slow_snow:
		var kinds: Vector2i = Journal.dex_types(dex)
		spd *= Weather.speed_of(kinds.x, kinds.y) # Nevada (enemy.js:682)
	return free_step(global_position, wish, spd, hovers, delta, swims, tmask, airborne)


## Passo livre: tenta o desejo e depois desvios alternados de 0,55 rad (compartilhado com a horda).
## `swims`: quem nada ou voa (tipo Água, tipo Voador) não perde velocidade na água.
## `tmask`: máscara dos tipos (MapFx.pair_mask) para a imunidade e o nado do líquido do local; -1 = só o `swims`.
## `hover`: o sprite flutua (passa por cima de muro e árvore). `air`: Voador ou Levitação, ignora o líquido do chão.
static func free_step(at: Vector2, wish: Vector2, spd: float, hover: bool, delta: float, swims := false, tmask := -1, air := false) -> Vector2:
	var drift := Vector2.ZERO
	if not air and not ArenaGrid.active and Gen.terrain(int(floor(at.x / float(Gen.TILE))), int(floor(at.y / float(Gen.TILE)))) == Gen.LIQUID \
			and (MapFx.veil.z <= 0.0 or at.distance_squared_to(Vector2(MapFx.veil.x, MapFx.veil.y)) >= MapFx.veil.z * MapFx.veil.z):
		var immune := swims if tmask < 0 or liquid_slow_imm == 0 else (tmask & liquid_slow_imm) != 0
		if not immune:
			spd *= liquid_slow # web enemy.js:677: na água, ×0,55 (×0,45 no pântano)
		elif tmask >= 0 and (tmask & liquid_swim_types) != 0:
			spd *= liquid_swim
		drift = liquid_push * delta
	var full := wish * spd * delta + drift
	if liquid_wall and not swims and not air and not hover and not ArenaGrid.active and not _wet(at):
		return _dry_step(at, full)
	if can_step(at + full, hover):
		return full
	# Já está dentro de árvore, muro ou obstáculo (nasceu ali ou foi empurrado): sai em linha reta, senão fica preso.
	if not can_step(at, hover):
		return full
	var base := wish.angle()
	for k in 7:
		var sign := 1.0 if k % 2 == 0 else -1.0
		var ang := base + sign * (float(int(k / 2) + 1) * 0.55)
		var alt := Vector2.from_angle(ang) * spd * delta
		if can_step(at + alt, hover):
			return alt
	# Canto fechado: desliza por um eixo só.
	var gx := Vector2(full.x, 0.0)
	if gx != Vector2.ZERO and can_step(at + gx, hover):
		return gx
	var gy := Vector2(0.0, full.y)
	if gy != Vector2.ZERO and can_step(at + gy, hover):
		return gy
	return Vector2.ZERO


static func _wet(p: Vector2) -> bool:
	return Gen.terrain(int(floor(p.x / float(Gen.TILE))), int(floor(p.y / float(Gen.TILE)))) == Gen.LIQUID


## Passo de quem não entra na água: o desejo, os desvios alternados e, no fim, um eixo só (como o free_step).
static func _dry_step(at: Vector2, full: Vector2) -> Vector2:
	if not _wet(at + full) and can_step(at + full, false):
		return full
	if not can_step(at, false):
		return full
	for k in 7:
		var alt := full.rotated((1.0 if k % 2 == 0 else -1.0) * (float(int(k / 2) + 1) * 0.55))
		if not _wet(at + alt) and can_step(at + alt, false):
			return alt
	return Vector2.ZERO


static func can_step(point: Vector2, hover: bool) -> bool:
	# Quem voa passa por cima de muro, árvore e água (web: enemy.js, `if (!this.flying) collide`).
	if hover:
		return true
	# Arena do ginásio (ArenaGrid, plano kanto K3): pilares, muros e o anel do disco no lugar do terreno.
	if ArenaGrid.active:
		return not ArenaGrid.blocks(point, Balance.horde_radius)
	if Obstacles.relief != null and Obstacles.relief.sanctuary:
		# A gruta tem um piso próprio, sem muros ou árvores do mapa anterior.
		return not Obstacles.relief.blocks(point, Balance.horde_radius)
	var tx := int(floor(point.x / float(Gen.TILE)))
	var ty := int(floor(point.y / float(Gen.TILE)))
	var kind := Gen.terrain(tx, ty)
	if kind != Gen.FLOOR and kind != Gen.LIQUID: # água se atravessa (devagar, ver free_step); muro não
		return false
	for b in range(-1, 2):
		for a in range(-1, 2):
			if not Gen.is_tree(tx + a, ty + b):
				continue
			# Tronco no pé da árvore: raio 13 (ClearingMap.TREE_R, PROP.tree do web) mais o corpo do
			# inimigo (balance.json horde.radius), como o collide() do web (r + p.r).
			var foot := Vector2(float(tx + a) * float(Gen.TILE) + 16.0, float(ty + b) * float(Gen.TILE) + 28.0)
			var reach := 13.0 + Balance.horde_radius
			if point.distance_squared_to(foot) < reach * reach:
				return false
	if Obstacles.blocks(point, Balance.horde_radius):
		return false
	return true
