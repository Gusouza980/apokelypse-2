class_name RunAlly
extends Node2D

## Companheiro da run (plano companheiros-captura, T2; web: run-ally.js). Ataca e lança potenciadores sozinho, anda com
## o jogador e não morre. Os golpes saem pelo `MoveCaster` (o mesmo do jogador); a IA tem três modos:
## Agressivo (caça o inimigo mais perto dele), Defensor (foca quem fere o jogador ou está mais perto dele) e Suporte
## (fica ao lado do jogador, dentro da aura, para entregar os potenciadores). Sem cartas de melhoria: só as traits (que
## vão para o jogador), o nível e os golpes. Um nó por companheiro (no máximo 2, CLAUDE.md 1.1).

enum Mode { AGGRESSIVE, DEFENDER, SUPPORT }
const MODE_NAMES: Array[String] = ["Agressivo", "Defensor", "Suporte"]
const BagScript := preload("res://scripts/move_bag.gd")
const BODY_R := 12.0
const FACE_MIN := 4.0
const SEPARATION := 34.0 ## distância mínima entre os dois companheiros (px)
const SCAN_EVERY := 0.25

var dex := 0
var _ty_a := -1
var _ty_b := -1
var mon: Dictionary = {}
var iv := PackedInt32Array()
var bond := 0 ## raridade do vínculo (0 Comum … 3 Lendário)
var traits: Array[AllyTrait] = []
var slot_index := 0
var mode := Mode.AGGRESSIVE
var level := 1
var xp := 0.0
var xp_next := 0
## Evoluções já feitas, por nível em que valem (como o jogador: evo_done).
var evo_done: Dictionary = {}

# Contrato do MoveCaster e dos sistemas de golpes (mesmos nomes do jogador).
var aim := PI * 0.5
var velocity := Vector2.ZERO
## Pássaro Bravo: parado enquanto se prepara.
var brace_t := 0.0
var bag: Node
var caster: MoveCaster
var buffs := Buffs.new()
var aura: BuffAura
var hp := 100.0
var max_hp := 100.0
var cd_mul := 1.0
var count_add := 0
var orbit_add := 0
var radius_mul := 1.0
var melee_reach_mul := 1.0
## Melhorias da linha dele: Multigolpe, Enxame e Elo.
var multi_add := 0
var infest_add := 0
var infest_link := 0
var grit := 0
var pinch_type := ""
var mono_fire := false
var down := false
## Eficiência dos potenciadores e dos golpes (0,5 + 0,1 por nível de "Treino de ajudantes").
var buff_potency := 0.5

var atk_mul := 1.0
var spd_mul := 1.0
var base_spd := 100.0
var _pa := 1.0
var _sa := 1.0
var _mode_atk := 1.0
var _sprite: PmdSprite
var _player: Node2D
var _target := Combat.NONE
var _scan := 0.0
var _wander := Vector2.ZERO
var _wander_t := 0.0
var _last_player := Vector2.ZERO
var _hovers := false
var _map: Node
var _single := ""
## O outro companheiro (AllyTeam), para os dois não ficarem um em cima do outro.
var mate: RunAlly
var _cfg: Dictionary = {}
## Marcador em campo (anel, seta e o modo ao trocar): run_ally_view.gd.
var _view: Node2D


## Monta o companheiro da espécie `species`: atributos pelo IV, golpes sorteados (2 ataques + 2 potenciadores do
## `poolFor` dele, vindos em `loadout`) e as melhorias permanentes da linha dele (Upgrades). 
func setup(species: int, iv_value: PackedInt32Array, bond_rarity: int, trait_list: Array[AllyTrait], loadout: Dictionary) -> void:
	dex = species
	iv = iv_value
	bond = bond_rarity
	traits = trait_list
	mon = Stats.mon_of(dex)
	var types: Array = mon.get("types", [])
	_single = str(types[0]) if types.size() == 1 else ""
	_cache_types(types)
	_cfg = AllyRoll.data()
	var st := Stats.play_stats(mon, iv)
	max_hp = float(st["hp"])
	hp = max_hp
	_pa = float(st["pa"])
	_sa = float(st["sa"])
	var run_cfg := get_node_or_null("/root/RunConfig")
	_mode_atk = float(run_cfg.call("atk_mul")) if run_cfg else 1.0
	var mode_spd := float(run_cfg.call("spd_mul")) if run_cfg else 1.0
	base_spd = float(st["spd"]) * mode_spd * 0.92 # run-ally.js: velocidade × 0,92
	var up := get_node_or_null("/root/Upgrades")
	if up:
		var perks = up.call("perks_for", dex)
		buff_potency = perks.ally_eff
		atk_mul = perks.atk_mul
		spd_mul = perks.spd_mul
		cd_mul = perks.cd_mul
		radius_mul = perks.radius_mul
		melee_reach_mul = perks.melee_reach_mul
		multi_add = perks.multi_add
		infest_add = perks.infest_add
		infest_link = perks.infest_link
	xp_next = _xp_for(level)
	_build_nodes()
	_equip(loadout["attacks"], loadout["buffs"])
	_hovers = _is_hover(dex)
	_sprite.set_hover_depth(_hovers)
	set_physics_process(true)


func _build_nodes() -> void:
	var shadow := Polygon2D.new()
	shadow.z_index = -1
	shadow.color = Color(0, 0, 0, 0.34)
	shadow.polygon = PackedVector2Array([Vector2(-16, 0), Vector2(-13.9, -3.4), Vector2(-8, -5.8), Vector2(0, -6.7), Vector2(8, -5.8), Vector2(13.9, -3.4), Vector2(16, 0), Vector2(13.9, 3.4), Vector2(8, 5.8), Vector2(0, 6.7), Vector2(-8, 5.8), Vector2(-13.9, 3.4)])
	add_child(shadow)
	_sprite = PmdSprite.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_sprite.use_relief(false, shadow)
	_view = (load("res://scripts/run_ally_view.gd") as GDScript).new()
	_view.name = "View"
	add_child(_view)
	_view.call("bind", self, _sprite)
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if dex != 4 and meta is Dictionary and (meta as Dictionary).has(str(dex)):
		_sprite.use_line(dex, (meta as Dictionary)[str(dex)])
	bag = BagScript.new()
	bag.name = "MoveBag"
	add_child(bag)
	(bag.get("moves") as Array).clear() # o MoveBag começa com a Brasa do jogador
	aura = BuffAura.new()
	aura.name = "BuffAura"
	add_child(aura)
	var area := AreaSystem.for_owner(get_tree(), self)
	caster = MoveCaster.new()
	caster.name = "MoveCaster"
	caster.host = self
	caster.is_player = false
	caster.area = area
	add_child(caster)
	buffs.aura_radius = float(_cfg["aura_radius"])


## Põe os golpes sorteados (ids) nas bolsas: ataques e potenciadores.
func _equip(attacks: Array[String], boosts: Array[String]) -> void:
	for id in attacks:
		bag.call("try_add", id)
	for id in boosts:
		bag.call("try_add_buff", id)


## Fração da barra de experiência do nível atual (0 a 1).
func xp_fraction() -> float:
	return clampf(xp / maxf(float(xp_next), 1.0), 0.0, 1.0)


## Ganha `amount` de experiência (a mesma curva do jogador, RunDirector.xp_for). Devolve quantos níveis subiu; a cada
## nível, 30% de chance de subir um golpe aleatório (run-ally.js gainXp).
func gain_xp(amount: float) -> int:
	if xp_next <= 0:
		xp_next = _xp_for(level)
	xp += amount
	var gained := 0
	while xp >= float(xp_next) and gained < 500:
		xp -= float(xp_next)
		level += 1
		xp_next = _xp_for(level)
		gained += 1
		if Rng.ally.randf() < _cfg["level"]["move_chance"]:
			_level_random_move()
	return gained


func _xp_for(rank: int) -> int:
	var run := get_tree().get_first_node_in_group("run")
	return int(run.call("xp_for", rank)) if run else 100


## Sobe um golpe aleatório que ainda tem melhora (ataque ou potenciador).
func _level_random_move() -> void:
	var options: Array[String] = []
	for list: Array in [bag.get("moves"), bag.get("buffs")]:
		for item in list:
			var move: Dictionary = item
			if not (BagScript.leveled(move) as Dictionary).is_empty():
				options.append(str(move.get("id", "")))
	if options.is_empty():
		return
	bag.call("level_up", options[Rng.ally.randi_range(0, options.size() - 1)])
	DamageNumbers.emit(get_tree(), global_position + Vector2(0.0, -40.0), "↑", 14, Color("ffd23f"), true)


## Linha de evolução da espécie atual em data/evo.json: {next: [dex], at: nível}; {} se não evolui mais.
func evolution_row() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
	if parsed is Dictionary and (parsed as Dictionary).has(str(dex)):
		return (parsed as Dictionary)[str(dex)]
	return {}


## Espécie para a qual evolui agora (nível atingido e ainda não feita), ou 0.
func evolution_ready() -> int:
	var row := evolution_row()
	var at := int(row.get("at", 0))
	var nxt: Array = row.get("next", [])
	if nxt.is_empty() or at <= 0 or level < at or evo_done.has(at):
		return 0
	return int(nxt[0])


## Passa para a espécie `to_dex` (a cena de evolução do RunDirector chama): atributos novos pelo mesmo IV, a vida atual
## em fração, o sprite novo; os golpes ficam.
func evolve_to(to_dex: int) -> void:
	var at := int(evolution_row().get("at", 0))
	if at > 0:
		evo_done[at] = true
	get_node("/root/RunConfig").note_seen(to_dex) # a forma nova entra na Pokédex
	var frac := hp / maxf(max_hp, 1.0)
	dex = to_dex
	mon = Stats.mon_of(dex)
	var types: Array = mon.get("types", [])
	_single = str(types[0]) if types.size() == 1 else ""
	_cache_types(types)
	var st := Stats.play_stats(mon, iv)
	max_hp = float(st["hp"])
	hp = max_hp * frac
	_pa = float(st["pa"])
	_sa = float(st["sa"])
	var run_cfg := get_node_or_null("/root/RunConfig")
	var mode_spd := float(run_cfg.call("spd_mul")) if run_cfg else 1.0
	base_spd = float(st["spd"]) * mode_spd * 0.92
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if dex != 4 and meta is Dictionary and (meta as Dictionary).has(str(dex)):
		_sprite.use_line(dex, (meta as Dictionary)[str(dex)])
	_hovers = _is_hover(dex)
	_sprite.set_hover_depth(_hovers)


## O sprite some durante a cena de evolução (a cena mostra a espécie por conta própria).
func set_sprite_visible(on: bool) -> void:
	_sprite.visible = on


func set_mode(next: int) -> void:
	mode = clampi(next, 0, MODE_NAMES.size() - 1) as Mode
	_target = Combat.NONE
	_scan = 0.0
	if _view:
		_view.call("mode_changed", mode)


func mode_name() -> String:
	return MODE_NAMES[mode]


func single_type() -> String:
	return _single


## Fator de dano (player.js atkFor): Ataque da espécie na categoria do golpe × melhorias × potenciadores, × a
## eficiência. O bônus de mesmo tipo (×1,2 em espécie de um tipo só) entra no MoveCaster.
func attack_factor(cat: int, type: String) -> float:
	var species_atk := (_pa if cat == Stats.PHYSICAL else _sa) if cat >= 0 else 1.0
	var m := _mode_atk * atk_mul * buffs.atk_factor * species_atk * buff_potency
	if cat >= 0:
		m *= buffs.cat_factor[cat]
	if type != "" and not buffs.type_boost.is_empty():
		m *= 1.0 + float(buffs.type_boost.get(type, 0.0))
	# Insígnia do tipo (plano kanto, K3; decisão do dono): o mesmo fator separado do jogador, por último.
	if type != "":
		m *= Regions.badge_mul(type)
		m *= SiteBoon.mul(type) # bênção de evento de local (Dança da Lua, Marowak fantasma; plano kanto K6)
	return m


func speed_now() -> float:
	var wx := Weather.sand_speed_of(_ty_a, _ty_b) if Weather.sand_boost_t > 0.0 else 1.0 # Tempestade de Areia (+10%)
	return base_spd * spd_mul * buffs.spd_factor * buffs.drag_factor * wx


## Tipos da forma atual como índices de Journal.types (-1 = nenhum), para o fator da Tempestade de Areia.
func _cache_types(types: Array) -> void:
	_ty_a = Journal.types.find(str(types[0])) if types.size() > 0 else -1
	_ty_b = Journal.types.find(str(types[1])) if types.size() > 1 else -1


func _has_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return false
		_last_player = _player.global_position
	return true


func _physics_process(delta: float) -> void:
	if not _has_player():
		return
	buffs.tick(delta)
	Combat.read_anchor(buffs, delta, global_position)
	if _player.global_position.distance_to(_last_player) > 200.0:
		teleport_to_player(true) # o jogador saltou (fenda, chefe, invasão): vai junto
	_last_player = _player.global_position
	var to_player := global_position.distance_to(_player.global_position)
	if to_player > float(_cfg["ai"]["teleport"]):
		teleport_to_player(false)
		to_player = global_position.distance_to(_player.global_position)
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN_EVERY + 0.06 * float(slot_index)
		_target = _pick_target()
	var moving := _steer(delta, to_player)
	if brace_t > 0.0:
		brace_t -= delta
		velocity = Vector2.ZERO
	global_position += velocity * delta
	_collide_map()
	_face_and_animate(delta, moving)
	caster.tick(delta)


## Alvo conforme o modo (web: pickTarget, com os modos novos). Sempre dentro da correia do jogador.
func _pick_target() -> int:
	if not _has_player():
		return Combat.NONE
	var ai: Dictionary = _cfg["ai"]
	var at := global_position
	var ref := Combat.NONE
	match mode:
		Mode.AGGRESSIVE:
			ref = Combat.nearest_ref(at, float(ai["acquire"]))
		Mode.DEFENDER:
			var horde := Combat.get_horde()
			var def: Dictionary = _cfg["defender"]
			if horde != null:
				ref = horde.threat_ref(_player.global_position, float(ai["target_leash"]), roundi(float(def["threat_window"]) * 60.0))
			if ref == Combat.NONE:
				ref = Combat.nearest_ref(_player.global_position, float(ai["target_leash"]))
		Mode.SUPPORT:
			ref = Combat.nearest_ref(at, float(ai["acquire"]) * 0.6)
	if ref != Combat.NONE:
		var spot := Combat.pos(ref)
		if spot.distance_to(_player.global_position) > float(ai["target_leash"]):
			return Combat.NONE
	return ref


## Anda para onde o modo pede. Devolve se está andando.
func _steer(delta: float, to_player: float) -> bool:
	var ai: Dictionary = _cfg["ai"]
	var leash := float(ai["leash"])
	var follow_k := maxf(_player_speed(), speed_now()) / maxf(1.0, speed_now())
	var want := Vector2.ZERO
	var speed_mul := 0.0
	var has_target := _target != Combat.NONE and Combat.is_alive(_target)
	var anchor := _formation()
	if mode == Mode.SUPPORT:
		# Fica ao lado do jogador: mais perto que a aura, sem perseguir ninguém.
		var stay := float(_cfg["support"]["stay"])
		var gap := global_position.distance_to(anchor)
		if gap > 16.0 or to_player > stay:
			want = anchor
			speed_mul = follow_k * (1.6 if to_player > stay * 1.5 else 1.15)
	elif to_player > leash:
		want = anchor
		speed_mul = follow_k * (1.6 if to_player > leash * 1.3 else 1.25)
	elif has_target:
		var spot := Combat.pos(_target)
		var d := global_position.distance_to(spot)
		var stand := maxf(24.0, _reach() * 0.75 + Combat.radius(_target) * 0.5)
		var limit := leash * 0.92 if mode == Mode.AGGRESSIVE else float(_cfg["defender"]["leash"])
		if d > stand:
			var goal := spot - (spot - global_position) / maxf(d, 0.001) * stand
			var from_player := goal.distance_to(_player.global_position)
			if from_player > limit:
				goal = _player.global_position + (goal - _player.global_position) / from_player * limit
			want = goal
			speed_mul = follow_k * 1.05
	else:
		_wander_t -= delta
		if _wander_t <= 0.0:
			var angle := Rng.ally.randf() * TAU
			var r := lerpf(float(ai["wander_min"]), float(ai["wander_max"]), Rng.ally.randf())
			if mode == Mode.DEFENDER:
				r = minf(r, float(_cfg["defender"]["leash"]) * 0.6)
			_wander = _player.global_position + Vector2.from_angle(angle) * r
			_wander_t = 1.5 + Rng.ally.randf() * 2.0
		want = _wander
		speed_mul = 0.6 * follow_k
	var moving := false
	var wish := Vector2.ZERO
	var dist := global_position.distance_to(want)
	if speed_mul > 0.0 and dist > 2.0:
		wish = (want - global_position) / dist * speed_now() * speed_mul * minf(1.0, dist / 24.0)
		moving = true
	if mate != null and is_instance_valid(mate):
		var apart := global_position - mate.global_position
		var gap := apart.length()
		if gap < SEPARATION:
			wish += (apart / maxf(gap, 0.001) if gap > 0.5 else Vector2.RIGHT.rotated(float(slot_index) * PI)) * speed_now() * 0.6 * (1.0 - gap / SEPARATION)
			moving = true
	velocity = velocity.lerp(wish, 1.0 - exp(-9.0 * delta))
	if has_target:
		aim = (Combat.pos(_target) - global_position).angle()
	elif velocity.length_squared() > FACE_MIN:
		aim = velocity.angle()
	return moving and velocity.length_squared() > 9.0


## Ponto ao lado do jogador, atrás: companheiro 1 à esquerda, 2 à direita.
func _formation() -> Vector2:
	var side := -38.0 if slot_index == 0 else 38.0
	return _player.global_position + Vector2(side, 22.0)


func _player_speed() -> float:
	var s: Variant = _player.call("speed_now") if _player.has_method("speed_now") else 120.0
	return float(s)


## Alcance do golpe de ataque mais curto (RunAlly.attackReach): a distância a que ele se planta diante do inimigo.
func _reach() -> float:
	var best := INF
	for item in bag.get("moves") as Array:
		var move: Dictionary = item
		if ["orbit", "aura", "nova", "pulse", "mine", "turret", "trail", "buff"].has(str(move.get("kind", ""))):
			continue
		var r := float(move.get("radius", 120.0)) * Combat.reach_of(self, move)
		if r > 0.0 and r < best:
			best = r
	return best if best < INF else 120.0


func teleport_to_player(quiet: bool) -> void:
	var at := _formation()
	if not quiet:
		aura.pulse(Color("7dffb0"))
	global_position = at
	velocity = Vector2.ZERO
	_target = Combat.NONE
	_scan = 0.1 + 0.07 * float(slot_index)


func _collide_map() -> void:
	if _hovers:
		return
	if _map == null or not is_instance_valid(_map):
		_map = get_tree().get_first_node_in_group("clearing_map")
		if _map == null or not _map.has_method("push_out"):
			_map = null
			return
	global_position = _map.call("push_out", global_position, BODY_R)


func _face_and_animate(delta: float, moving: bool) -> void:
	_sprite.facing = PmdSprite.dir_from_angle(aim)
	if not _sprite.is_busy():
		_sprite.loop("Walk" if moving else "Idle", maxf(0.6, velocity.length() / 110.0) if moving else 1.0)
	_sprite.advance(delta)


func _is_hover(species: int) -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hovers.json"))
	if parsed is Dictionary:
		var list: Array = (parsed as Dictionary).get("dex", [])
		return list.has(float(species)) or list.has(species)
	return false
