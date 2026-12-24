class_name VioletWind
extends SiteEvent

## Correntes de ar do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2; números em data/site_themes.json
## events.violet_wind; terreno em VioletLayout). Dura a run toda, fora do calendário comum. Ciclo: calma -> aviso (birutas esticam e
## divisas correm na corrente) -> rajada -> folga; as correntes deitadas e em pé se revezam. A corrente acesa leva o jogador por
## cima do vão (VioletRide), tira a horda que anda do piso e a joga no céu, e desvia quem voa. Cristais que caem no céu flutuam de
## volta até o jogador. Virada: o vento inverte de vez, as calmas encurtam e um bando entra em cada rajada.

enum { CALM, WARN, BLOW, EASE }
const GROUP := "violet_wind"
const ChestScript := preload("res://scripts/chest.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Gen := preload("res://scripts/world_gen.gd")
const NAMES: Array[String] = ["leste", "oeste", "sul", "norte"]
const FLOCK: Array[int] = [16, 21, 163, 17] ## Pidgey, Spearow, Hoothoot, Pidgeotto: o primeiro que estiver no elenco

var phase := CALM
var axis := VioletLayout.H ## eixo da rajada em curso
var dir := Vector2.RIGHT
var level := 0.0 ## 0 a 1: força da rajada em curso
var turned := false
var rects: Array[Rect2] = []
var ride: VioletRide
var flags: VioletFlags
var chests: Array[Node2D] = []
## Checks.
var gusts := 0
var foe_falls := 0
var flock_n := 0

var _t := 0.0
var _calm := Vector2(6, 9)
var _warn_s := 1.7
var _blow_s := 5.0
var _ramp_s := 0.35
var _ease_s := 0.6
var _v_foe := 230.0
var _v_flier := 90.0
var _v_gem := 110.0
var _twist: Dictionary = {}
var _sign: Array[float] = [1.0, -1.0] ## rumo de cada eixo; troca na virada
var _run_px: Array[float] = [0.0, 0.0]
var _tick := 0
var _stopped := false
var _cells := PackedByteArray() ## salão, 1 byte por tile: 0 fechado, 1 piso, 2 céu; + 4 × (corrida + 1)
var _gems: Array[Node] = []
var _hud: VioletHud


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_t = float(c["first"])
	_calm = Vector2(float(c["calm"][0]), float(c["calm"][1]))
	_warn_s = float(c["warn_s"])
	_blow_s = float(c["blow_s"])
	_ramp_s = float(c["ramp_s"])
	_ease_s = float(c["ease_s"])
	_v_foe = float(c["foe"])
	_v_flier = float(c["foe_flier"])
	_v_gem = float(c["gem"])
	_twist = c["twist"]
	for r in VioletLayout.LANES:
		rects.append(VioletLayout.px(r))
	_read_cells()
	_hud = VioletHud.new()
	_hud.name = "VioletHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	ride = VioletRide.new()
	ride.name = "VioletRide"
	host.add_child(ride)
	ride.setup(self, _cfg["player"], rects, VioletLayout.AXIS, Vector2(0, 40))
	ride.fell.connect(_announce.bind("Você caiu do terraço!", 1.6, "boss"))
	flags = VioletFlags.new()
	flags.name = "VioletFlags"
	host.add_child(flags)
	flags.setup(self)
	for isle in VioletLayout.ISLANDS:
		var chest := Node2D.new()
		chest.set_script(ChestScript)
		host.add_child(chest)
		chest.call("setup", ChestScript.BIG, isle.position + isle.size / 2)
		chests.append(chest)


## O final começou (GymBattle): o vento pára e tudo que era do mapa sai.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	phase = CALM
	level = 0.0
	_paint()
	for c in chests:
		if is_instance_valid(c):
			c.queue_free()
	chests.clear()
	if ride != null:
		if ride.falling: # o cartão do líder abriu no meio da queda
			ride.back()
		ride.queue_free()
		ride = null
		flags.queue_free()
		flags = null
	_hud.visible = false


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null and not _stopped:
		_floor(&"aerie_cam", (cam.get_screen_center_position() * 0.5).floor())


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or ride == null:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		if phase != CALM: # fenda aberta ou jogador caído: o vento pára
			_rest()
		ride.reset()
		return
	_tick += 1
	var time := float(_run.get("time"))
	if not turned and phase == CALM and time >= float(_twist["at"]) and (not _any_boss() or time >= float(_twist["at"]) + float(_twist["wait_s"])):
		turn()
	_t -= delta
	match phase:
		CALM:
			if _t <= 0.0:
				if float(_run.get("run_s")) - time < _warn_s + _blow_s + 4.0: # o final começa sem vento
					_t = 5.0
				else:
					start(1 - axis)
		WARN:
			if _t <= 0.0:
				_blow()
		BLOW:
			level = minf(1.0, level + delta / _ramp_s)
			_blow_foes(delta)
			if _t <= 0.0:
				phase = EASE
				_t = _ease_s
		EASE:
			level = maxf(0.0, _t / _ease_s)
			_blow_foes(delta)
			if _t <= 0.0:
				_rest()
	_run_px[axis] += _sign[axis] * level * 330.0 * delta
	ride.step(delta, player)
	_lift_gems(delta, player)
	_paint()


func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


# ---------------------------------------------------------------- ciclo

## Aviso da rajada do eixo `which` (calendário e checks).
func start(which: int) -> void:
	phase = WARN
	_t = _warn_s
	axis = which
	level = 0.0
	dir = Vector2(_sign[axis], 0) if axis == VioletLayout.H else Vector2(0, _sign[axis])
	Sfx.ui(Sfx.WIND_GUST)
	if gusts < 3 or (turned and gusts < 6):
		var to := NAMES[(0 if dir.x > 0.0 else 1) if axis == VioletLayout.H else (2 if dir.y > 0.0 else 3)]
		_announce("Vento para %s! Entre na corrente para atravessar" % to, _warn_s + 0.6)


func _blow() -> void:
	phase = BLOW
	gusts += 1
	_t = _blow_s
	if turned:
		_send_flock()


func _rest() -> void:
	phase = CALM
	level = 0.0
	_t = Rng.elite.randf_range(_calm.x, _calm.y) * (float(_twist["calm_k"]) if turned else 1.0)
	_paint()


## Virada: as correntes passam a soprar ao contrário. As birutas giram antes da primeira rajada.
func turn() -> void:
	turned = true
	_sign = [-_sign[0], -_sign[1]]
	_announce("O VENTO VIROU! As correntes agora vão ao contrário", 3.6, "boss")
	Sfx.ui(Sfx.WIND_GUST)
	Cam.rumble_in(get_tree(), 3.0, 0.9)
	gusts = maxi(gusts, 3)
	_t = float(_twist["tell_s"])


## Um bando entra pela ponta de trás das correntes perto do jogador.
func _send_flock() -> void:
	var horde := _horde()
	if horde == null or Combat.common_alive() > RunConfig.diff.alive_cap:
		return
	var sid := -1
	for dex in FLOCK:
		sid = horde.species_index(dex)
		if sid >= 0:
			break
	if sid < 0:
		return
	var p := _player().global_position
	var left := int(_twist["flock"])
	for l in rects.size():
		if VioletLayout.AXIS[l] != axis or left <= 0:
			continue
		var r := rects[l]
		var from := r.get_center() - dir * (r.size.x if axis == VioletLayout.H else r.size.y) * 0.5
		if from.distance_to(p) < 380.0 or r.get_center().distance_to(p) > 1100.0:
			continue
		for k in mini(left, 4):
			if horde.spawn(sid, from + dir.orthogonal() * (k - 1.5) * 34.0 - dir * absf(k - 1.5) * 26.0) >= 0:
				flock_n += 1
				left -= 1


# ---------------------------------------------------------------- força

## Vento no eixo agora: −1 a 1, com o rumo.
func gust(which: int) -> float:
	return _sign[which] * level if which == axis and (phase == BLOW or phase == EASE) else 0.0


## O que as birutas do eixo mostram: esticam já no aviso e, na virada, tremulam para o lado novo antes da rajada.
func sense(which: int) -> float:
	if which == axis and phase == WARN:
		return _sign[which] * clampf((_warn_s - _t) / 0.5, 0.0, 1.0)
	if turned and phase == CALM and gusts <= 3:
		return _sign[which] * 0.6
	return gust(which)


func run_px(which: int) -> float:
	return _run_px[which]


## Metade da horda por passo, com o passo dobrado. Quem anda e perde o piso cai; quem voa só é desviado.
func _blow_foes(delta: float) -> void:
	var horde := _horde()
	if horde == null:
		return
	var walk := dir * _v_foe * level * delta * 2.0
	var fly := dir * _v_flier * level * delta * 2.0
	var body := Balance.horde_radius
	var lanes := 0
	for l in rects.size():
		if VioletLayout.AXIS[l] == axis:
			lanes |= 1 << (l + 1)
	for i in range(_tick & 1, horde.count, 2):
		var p := horde.pos[i]
		var here := _code(p)
		if (lanes >> (here >> 2)) & 1 == 0 or here < 4:
			continue
		var f := horde.flags[i]
		if (f & HordeSystem.FLAG_DEAD) != 0:
			continue
		if (f & (HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE)) != 0:
			if _code(p + fly) != 0:
				horde.pos[i] = p + fly
			continue
		var to := p + walk
		var cell_ := _code(to) & 3
		if cell_ == 2:
			_drop_foe(horde, i, p)
		elif cell_ == 1 and not Obstacles.blocks(to, body):
			horde.pos[i] = to


## O corpo some no céu; o cristal fica na beira, onde dá para pegar.
func _drop_foe(horde: HordeSystem, i: int, at: Vector2) -> void:
	ride.fall(horde.species_dex[horde.species[i]], at, dir)
	horde.hurt(i, horde.hp[i] + horde.shield[i] * 4.0 + 1.0, "Queda")
	if (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
		foe_falls += 1


## Quem voa morre sobre o céu: o que ele larga flutua até ter piso embaixo.
func _lift_gems(delta: float, player: Node2D) -> void:
	if _tick % 15 == 0:
		_gems = get_tree().get_nodes_in_group("pickup")
	var p := player.global_position
	for g in _gems:
		if not is_instance_valid(g) or g.get("pulled") == true:
			continue
		var n := g as Node2D
		if _code(n.position) & 3 == 2:
			n.position += (p - n.position).normalized() * _v_gem * delta


func _read_cells() -> void:
	var h := VioletLayout.HALL
	_cells.resize(h.size.x * h.size.y)
	for j in h.size.y:
		for i in h.size.x:
			var t := Vector2i(h.position.x + i, h.position.y + j)
			_cells[j * h.size.x + i] = (1 if VioletLayout.tile(t.x, t.y) == Gen.FLOOR else 2) + 4 * (VioletLayout.lane(t.x, t.y) + 1)


func _code(p: Vector2) -> int:
	var x := floori(p.x / 32.0) + 44
	var y := floori(p.y / 32.0) + 36
	return _cells[y * 88 + x] if x >= 0 and y >= 0 and x < 88 and y < 72 else 0


## 0 fechado, 1 piso, 2 céu.
func cell(p: Vector2) -> int:
	return _code(p) & 3


# ---------------------------------------------------------------- desenho

func _paint() -> void:
	var soon := (clampf((_warn_s - _t) / 0.3, 0.0, 1.0) * _sign[axis]) if phase == WARN else 0.0
	_floor(&"aerie_wind", Vector4(gust(0), gust(1), soon if axis == 0 else 0.0, soon if axis == 1 else 0.0))
	_floor(&"aerie_run", Vector2(_run_px[0], _run_px[1]) * 0.5)


func _floor(name_: StringName, value: Variant) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map != null and map.has_method("set_tower"):
		map.call("set_tower", name_, value)
