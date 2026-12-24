class_name RageTide
extends SiteEvent

## O Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10; números em data/site_themes.json events.rage_tide; terreno em
## RageLayout). Dura a run toda, fora do calendário comum:
## - a maré: baixa, aviso, sobe, cheia, aviso, desce. A regra é uma só (há um nível, e o que está abaixo dele alaga) e aparece antes:
##   linha tracejada e hachura no chão, réguas de madeira, painel com seta e contagem, e som. Aos `turn_at` s a cheia fica maior;
## - quem não nada nem voa não entra na água funda: a beira segura o passo. Quem é pego pela subida é levado pela onda até a terra
##   firme mais perto, ao custo de uma fração da vida (nunca mata). A horda de terra que fica para trás se afoga em parte;
## - as três antenas da Equipe Rocket: o sinal acelera a horda por antena ligada. O painel de cada uma só se alcança na baixa;
##   parado nele por alguns segundos ela desliga: a horda perde o passo, quem está em volta leva o curto e o Gyarados do final
##   começa com menos vida (`antennas_off`, lido por arena_rage.gd).

const GROUP := "rage_tide"
const SITE := RageLayout.SITE
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const ChestScript := preload("res://scripts/chest.gd")
enum { LOW, WARN_UP, RISE, HIGH, WARN_DOWN, FALL }
const FOAM := Color("ccdfe0")
const SPARK := Color("ffd36a")

## Antenas desligadas nesta run, na ordem (a arena lê).
static var antennas_off: Array[int] = []

var phase := LOW
var left := 0.0 ## s que faltam da parte em curso
var turned := false
var next_level := RageLayout.HIGH ## para onde a água vai na próxima mudança
var hold := PackedFloat32Array([0.0, 0.0, 0.0]) ## s parado em cada painel
var signal_on := false
var near_antenna := -1
var chest: Node2D
var marks: RageMarks
## A onda levando o jogador.
var carried := false
## Checks.
var swept := 0
var drowned := 0
var turns := 0

var _c: Dictionary = {}
var _t: Dictionary = {}
var _w: Dictionary = {}
var _a: Dictionary = {}
var _hud: RageHud
var _rain: RageRain
var _stopped := false
var _tick := 0
var _dry := Vector2.ZERO
var _to := Vector2.ZERO
var _from_level := RageLayout.LOW
var _gems: Array[Node] = []
var _haste_px := 0.0
var _rise_done := false


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	_t = c["tide"]
	_w = c["wave"]
	_a = c["antenna"]
	antennas_off.clear()
	_haste_px = float(_a["haste"])
	left = float(_t["first_s"])
	_hud = RageHud.new()
	_hud.name = "RageHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if host == null or _stopped:
		return
	marks = RageMarks.new()
	marks.name = "RageMarks"
	host.add_child(marks)
	marks.setup(self)
	_rain = RageRain.new()
	_rain.name = "RageRain"
	host.add_child(_rain)
	chest = Node2D.new()
	chest.set_script(ChestScript)
	host.add_child(chest)
	chest.call("setup", ChestScript.BIG, Vector2i((RageLayout.CHEST / 32.0).floor()))
	_show()


## O final começou (GymBattle): a água volta à baixa e tudo que era do lago sai do mapa. As antenas ficam para a arena.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	carried = false
	for n in [marks, _rain, chest]: # o baú pode já ter sido aberto
		if is_instance_valid(n):
			n.queue_free()
	marks = null
	_rain = null
	chest = null
	_hud.visible = false
	left = 0.0
	phase = LOW
	RageLayout.set_level(RageLayout.LOW)
	_show()


func playing() -> bool:
	return not _stopped and marks != null and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func antennas_left() -> int:
	return 3 - antennas_off.size()


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	_tick += 1
	_tide_tick(delta)
	_water_tick(delta, player)
	_antenna_tick(delta, player)
	if signal_on and antennas_left() > 0:
		_haste(player.global_position)
	_drift_gems(delta)


# ---------------------------------------------------------------- maré

func high_now() -> float:
	return RageLayout.FLOOD if turned else RageLayout.HIGH


## Quanto do aviso já passou (0: sem aviso; no movimento, 1).
func tell() -> float:
	match phase:
		WARN_UP:
			return clampf(1.0 - left / float(_t["warn_up"]), 0.05, 1.0)
		WARN_DOWN:
			return clampf(1.0 - left / float(_t["warn_down"]), 0.05, 1.0)
		RISE, FALL:
			return 1.0
	return 0.0


func rising() -> bool:
	return phase == LOW or phase == WARN_UP or phase == RISE


## s até a água começar a se mexer (0 enquanto se mexe).
func until_move() -> float:
	match phase:
		LOW:
			return left + float(_t["warn_up"])
		HIGH:
			return left + float(_t["warn_down"])
		WARN_UP, WARN_DOWN:
			return left
	return 0.0


func _tide_tick(delta: float) -> void:
	left -= delta
	if phase == RISE or phase == FALL:
		var whole := float(_t["rise_s"] if phase == RISE else _t["fall_s"])
		RageLayout.set_level(lerpf(_from_level, next_level, clampf(1.0 - left / whole, 0.0, 1.0)))
	if left <= 0.0:
		_next_phase()
	_show()


func _next_phase() -> void:
	phase = (phase + 1) % 6
	match phase:
		LOW:
			turns += 1
			next_level = high_now()
			left = float(_t["low2_s"] if turned else _t["low_s"])
			_announce("MARÉ BAIXA: os bancos de areia abriram", 2.4)
		WARN_UP:
			if not turned and float(_run.get("time")) >= float(_t["turn_at"]):
				turned = true
				_announce("A CHUVA APERTA! A cheia agora cobre mais", 3.6, "boss")
			else:
				_announce("A ÁGUA VAI SUBIR! Saia das listras", 3.0, "boss")
			next_level = high_now()
			left = float(_t["warn_up"])
			Sfx.ui(Sfx.QUAKE)
			Cam.rumble_in(get_tree(), 2.0, 0.7)
		RISE:
			_from_level = RageLayout.level
			left = float(_t["rise_s"])
			Sfx.ui(Sfx.LAND)
		HIGH:
			left = float(_t["high_s"])
		WARN_DOWN:
			next_level = RageLayout.LOW
			left = float(_t["warn_down"])
			_announce("A água vai baixar", 2.0)
			Sfx.ui(Sfx.CONFIRM)
		FALL:
			_from_level = RageLayout.level
			left = float(_t["fall_s"])


func _show() -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map == null:
		return
	map.call("set_tower", &"rg_level", RageLayout.level)
	map.call("set_tower", &"rage_level", RageLayout.level, true)
	map.call("set_tower", &"rg_next", next_level)
	map.call("set_tower", &"rg_tell", tell() if not _stopped else 0.0)


# ---------------------------------------------------------------- água funda

func swims(player: Node2D) -> bool:
	var types := player.call("types_now") as Array
	return types.has("water") or MapFx.is_airborne(int(player.get("species")), types)


func _water_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	if carried:
		var step := float(_w["px"]) * delta
		var next := p.move_toward(_to, step)
		player.global_position = next
		player.set("velocity", Vector2.ZERO)
		if _tick % 4 == 0:
			Parts.burst(get_tree(), Parts.SPARK, next, 3, 120.0, (p - _to).angle(), 1.4, FOAM, 5.0, 0.4)
		if next.distance_squared_to(_to) < 4.0:
			carried = false
			_dry = _to
	elif swims(player) or RageLayout.depth(p) <= 0.0:
		if RageLayout.depth(p) <= 0.0:
			_dry = p
	elif phase == RISE and RageLayout.depth(_dry) > 0.0: # a subida o alcançou
		_sweep(player)
	else: # a beira do raso segura o passo: desliza por ela
		var at := _slide(p)
		player.global_position = at
		if RageLayout.depth(at) > 0.0:
			_sweep(player)
	if phase != RISE:
		_rise_done = false
	elif not _rise_done and left < float(_t["rise_s"]) * 0.45:
		_rise_done = true
		_drown()


## De `p` (água funda) de volta para onde dá pé, perto do último passo seco: um eixo de cada vez, senão o passo anterior.
func _slide(p: Vector2) -> Vector2:
	for q: Vector2 in [Vector2(p.x, _dry.y), Vector2(_dry.x, p.y)]:
		if RageLayout.depth(q) <= 0.0:
			return q
	var off := p - _dry
	for k: float in [0.7, -0.7, 1.2, -1.2]:
		var q := _dry + off.rotated(k)
		if RageLayout.depth(q) <= 0.0:
			return q
	return _dry


func _sweep(player: Node2D) -> void:
	swept += 1
	carried = true
	_to = RageLayout.dry_near(player.global_position, maxf(RageLayout.level, next_level if phase == RISE else RageLayout.level))
	if not bool(player.get("dev_god")):
		player.set("hp", maxf(1.0, float(player.get("hp")) - float(player.get("max_hp")) * float(_w["k"])))
	player.call("grace", float(_w["grace_s"]) + player.global_position.distance_to(_to) / float(_w["px"]))
	Sfx.ui(Sfx.HURT)
	Cam.kick_in(get_tree(), 6.0)
	_announce("A ONDA TE LEVOU! −%d%% de vida" % int(float(_w["k"]) * 100.0), 2.2, "boss")


## A subida alcança a horda de terra que ficou no baixo.
func _drown() -> void:
	var horde := _horde()
	if horde == null:
		return
	var immune := HordeSystem.FLAG_DEAD | HordeSystem.FLAG_SWIMS | HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE
	for i in range(horde.count - 1, -1, -1):
		if (horde.flags[i] & immune) != 0 or RageLayout.depth(horde.pos[i], next_level) <= 0.0:
			continue
		drowned += 1
		horde.stun_for(i, float(_w["stun_s"]))
		horde.hurt(i, horde.max_hp[i] * float(_w["foe_k"]), "Onda")


## A correnteza leva as gemas da água funda à margem: sobem a encosta do fundo.
func _drift_gems(delta: float) -> void:
	if _tick % 20 == 0:
		_gems = get_tree().get_nodes_in_group("pickup")
	var step := float(_c["gem"]) * delta * 4.0
	for k in range(_tick % 4, _gems.size(), 4):
		var g := _gems[k]
		if not is_instance_valid(g) or g.get("pulled") == true:
			continue
		var n := g as Node2D
		var p := n.position
		if RageLayout.depth(p) <= -0.02:
			continue
		var h := RageLayout.height_at(p)
		var up := Vector2(RageLayout.height_at(p + Vector2(24, 0)) - h, RageLayout.height_at(p + Vector2(0, 24)) - h)
		if up.length_squared() < 0.000004: # fundo plano: vai para a ilha
			up = -p
		n.position = p + up.normalized() * step


# ---------------------------------------------------------------- antenas

func console(i: int) -> Vector2:
	return RageLayout.ANTENNAS[i] + RageLayout.CONSOLE


## O painel da antena `i` está fora d'água?
func reachable(i: int) -> bool:
	return RageLayout.depth(console(i)) <= 0.0


func _antenna_tick(delta: float, player: Node2D) -> void:
	if not signal_on and float(_run.get("time")) >= float(_a["at"]):
		signal_on = true
		_announce("TRÊS ANTENAS ROCKET enfurecem a horda. Desligue na maré baixa", 4.4, "boss")
		Sfx.ui(Sfx.BOSS)
	near_antenna = -1
	if carried:
		return
	var p := player.global_position
	var r := float(_a["r"])
	for i in 3:
		if antennas_off.has(i):
			continue
		if p.distance_squared_to(console(i)) < r * r and reachable(i):
			near_antenna = i
			hold[i] += delta
			if hold[i] >= float(_a["hold_s"]):
				shut_down(i)
		else:
			hold[i] = maxf(0.0, hold[i] - delta * 0.7)


func shut_down(i: int) -> void:
	antennas_off.append(i)
	near_antenna = -1
	var at := RageLayout.ANTENNAS[i]
	Sfx.ui(Sfx.BREAK)
	Sfx.ui(Sfx.LEVELUP)
	Cam.kick_in(get_tree(), 7.0)
	Parts.burst(get_tree(), Parts.SPARK, at + Vector2(0, -90), 22, 300.0, PI * 0.5, 2.6, SPARK, 5.0, 0.8, at.y + 6.0)
	SiteBoon.grant("", 0.0, float(_a["boon"]), float(_a["boon_s"]), "SINAL CORTADO")
	var n := antennas_off.size()
	var cut := int(float(_a["boss_k"]) * 100.0) * n
	if n < 3:
		_announce("ANTENA %s DESLIGADA (%d de 3)! Horda mais lenta; Gyarados −%d%% de vida" % [RageLayout.ANTENNA_NAMES[i], n, cut], 4.2, "boss")
	else:
		_announce("SINAL MORTO! A horda se acalmou; Gyarados −%d%% de vida" % cut, 4.4, "boss")
	_hud.stamp(i)
	var horde := _horde()
	if horde == null:
		return
	var r := float(_a["shock_r"])
	for k in range(horde.count - 1, -1, -1):
		if horde.pos[k].distance_squared_to(at) < r * r and (horde.flags[k] & HordeSystem.FLAG_DEAD) == 0:
			horde.stun_for(k, float(_a["shock_s"]))
			horde.hurt(k, horde.max_hp[k] * 0.3, "Curto")


## O sinal: passo extra rumo ao jogador para quem está perto. Cada passada anda por um sexto da horda.
func _haste(p: Vector2) -> void:
	var horde := _horde()
	if horde == null:
		return
	var extra := _haste_px * float(antennas_left()) * 6.0 / 60.0
	var far := float(_a["near"])
	var body := Balance.horde_radius
	var skip := HordeSystem.FLAG_DEAD
	var wet := HordeSystem.FLAG_SWIMS | HordeSystem.FLAG_HOVERS
	for i in range(_tick % 6, horde.count, 6):
		if (horde.flags[i] & skip) != 0 or horde.stun[i] > 0.0:
			continue
		var off := p - horde.pos[i]
		var d2 := off.length_squared()
		if d2 > far * far or d2 < 48.0 * 48.0:
			continue
		var to := horde.pos[i] + off * (extra / sqrt(d2))
		var kind := WorldGen.terrain(floori(to.x / 32.0), floori(to.y / 32.0))
		if (kind == WorldGen.FLOOR or (kind == WorldGen.LIQUID and (horde.flags[i] & wet) != 0)) and not Obstacles.blocks(to, body):
			horde.pos[i] = to
