extends Node

## Arena do Falkner, final do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2; números em data/legend_finales.json
## `arenas.violet`). Terraço redondo com quatro vãos e duas correntes de ar em cruz por cima deles. A regra do mapa volta: na
## corrente acesa o jogador atravessa o vão montado na pena (VioletRide); sem ela, o vão derruba. Se o voo passa pelo Pokémon do
## Falkner, ele cai e fica Exposto. Na fúria as duas correntes sopram juntas. No Voo Alto o Pidgeot sobe sobre um vão, quase não
## sente dano e solta penas: a corrente aponta para ele, e só ela o derruba antes do mergulho. O desenho é do VioletArenaArt.

enum { CALM, WARN, BLOW, EASE } ## a mesma ordem do VioletWind (VioletHud lê `phase`)
enum { H_NONE, H_RISE, H_HOVER, H_DIVE }
const PLAYER_R := 12.0
const LIFT := 58.0 ## px que o Pidgeot sobe no Voo Alto
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")

var arena: GymArena
var art: VioletArenaArt
var ride: VioletRide
var phase := CALM
var axis := VioletLayout.H
var both := false ## fúria: as duas correntes na mesma rajada
var dir := Vector2.RIGHT
var level := 0.0
var rects: Array[Rect2] = [] ## as duas correntes, px de mundo
var voids: Array[Rect2] = [] ## leste, oeste, sul, norte
var high := H_NONE
var gusts := 0 ## checks
var knocks := 0 ## checks
var highs := 0 ## checks

var _c: Dictionary = {}
var _t := 6.0
var _warn_s := 1.7
var _blow_s := 4.0
var _ramp_s := 0.35
var _ease_s := 0.6
var _sign: Array[float] = [1.0, -1.0]
var _run_px: Array[float] = [0.0, 0.0]
var _rage := false
var _stopped := false
var _boss_cd := 0.0
var _swept := 0.0 ## s em que o jogador ainda vem no embalo do voo
var _high_t := 0.0
var _high_act := 4.0
var _high_tele := 1.0
var _high_from := Vector2.ZERO
var _high_at := Vector2.ZERO
var _beat := 0.0
var _dmg := 10.0
var _hud: VioletHud


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	_t = float(cfg["first"])
	_warn_s = float(cfg["warn_s"])
	_blow_s = float(cfg["blow_s"])
	_ramp_s = float(cfg["ramp_s"])
	_ease_s = float(cfg["ease_s"])
	var v: Dictionary = cfg["void"]
	var near := float(v["near"])
	var far := float(v["far"])
	var half := float(v["half"])
	var end := a.radius - ArenaGrid.RING
	rects = [Rect2(a.center + Vector2(-end, -half), Vector2(end, half) * 2.0), Rect2(a.center + Vector2(-half, -end), Vector2(half, end) * 2.0)]
	var deep := far - near
	voids = [Rect2(a.center + Vector2(near, -half), Vector2(deep, half * 2.0)), Rect2(a.center + Vector2(-far, -half), Vector2(deep, half * 2.0)),
		Rect2(a.center + Vector2(-half, near), Vector2(half * 2.0, deep)), Rect2(a.center + Vector2(-half, -far), Vector2(half * 2.0, deep))]
	ride = VioletRide.new()
	ride.name = "VioletRide"
	get_tree().get_first_node_in_group("world").add_child(ride)
	ride.setup(self, cfg["player"], rects, [VioletLayout.H, VioletLayout.V], a.center + Vector2(160, 224))
	art = VioletArenaArt.new()
	a.add_child(art)
	art.begin(self, a, near, far, half)
	_hud = VioletHud.new()
	_hud.name = "VioletHud"
	add_child(_hud)
	_hud.setup(self)
	_paint()


func _exit_tree() -> void:
	if is_instance_valid(ride):
		if ride.falling:
			ride.back()
		ride.queue_free()


func playing() -> bool:
	return not _stopped and _battle() != null


func set_rage(on: bool) -> void:
	_rage = on


func stop() -> void:
	_stopped = true
	if ride.falling:
		ride.back()
	ride.reset()
	_rest()
	_high_off()


## O Pokémon em campo e o cérebro dele, só durante a luta (nem cartão, nem troca).
func _battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null and arena != null: # o piso conta px de arte a partir do meio da arena
		arena.floor_material().set_shader_parameter("aerie_cam", ((cam.get_screen_center_position() - arena.center) * 0.5).floor())


func _physics_process(delta: float) -> void:
	if _stopped:
		return
	var battle := _battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if battle == null or player == null or bool(player.get("down")):
		if phase != CALM or high != H_NONE:
			_rest()
			_high_off()
		if player != null and not bool(player.get("down")) and not ride.falling:
			_no_void(player)
		ride.reset()
		return
	_boss_cd = maxf(0.0, _boss_cd - delta)
	_t -= delta
	match phase:
		CALM:
			if _t <= 0.0:
				_sign[1 - axis] = 1.0 if Rng.elite.randf() < 0.5 else -1.0
				if _rage:
					_sign[axis] = 1.0 if Rng.elite.randf() < 0.5 else -1.0
				start(1 - axis, _rage, _warn_s, _blow_s)
		WARN:
			if _t <= 0.0:
				phase = BLOW
				_t = _blow_s
				gusts += 1
		BLOW:
			level = minf(1.0, level + delta / _ramp_s)
			if _t <= 0.0:
				phase = EASE
				_t = _ease_s
		EASE:
			level = maxf(0.0, _t / _ease_s)
			if _t <= 0.0:
				_rest()
	for k in 2:
		_run_px[k] += gust(k) * 330.0 * delta
	ride.step(delta, player)
	_high_tick(delta, player, battle)
	_catch(delta, player, battle)
	_paint()


# ---------------------------------------------------------------- vento

func start(which: int, two: bool, warn: float, blow: float) -> void:
	phase = WARN
	axis = which
	both = two
	level = 0.0
	_warn_s = warn
	_blow_s = blow
	_t = warn
	dir = Vector2(_sign[0], 0) if which == VioletLayout.H else Vector2(0, _sign[1])
	Sfx.ui(Sfx.WIND_GUST)


func _rest() -> void:
	phase = CALM
	level = 0.0
	both = false
	_warn_s = float(_c["warn_s"])
	_blow_s = float(_c["blow_s"])
	_t = Rng.elite.randf_range(float(_c["calm"][0]), float(_c["calm"][1])) * (float(_c["rage_calm_k"]) if _rage else 1.0)
	_paint()


## Vento no eixo agora: −1 a 1, com o rumo.
func gust(which: int) -> float:
	return _sign[which] * level if (both or which == axis) and (phase == BLOW or phase == EASE) else 0.0


func soon(which: int) -> float:
	return clampf((_warn_s - _t) / 0.3, 0.05, 1.0) * _sign[which] if phase == WARN and (both or which == axis) else 0.0


## O que as birutas do eixo mostram.
func sense(which: int) -> float:
	return soon(which) if phase == WARN else gust(which)


func run_px(which: int) -> float:
	return _run_px[which]


## 0 fora da arena, 1 piso, 2 vão.
func cell(p: Vector2) -> int:
	var end := arena.radius - ArenaGrid.RING
	if p.distance_squared_to(arena.center) > end * end:
		return 0
	for v in voids:
		if v.has_point(p):
			return 2
	return 1


## Troca de Pokémon ou cartão no meio do voo: quem ficou sobre um vão volta ao piso, sem dano.
func _no_void(player: Node2D) -> void:
	if ride.riding >= 0 or (cell(player.global_position) == 2 and not VioletRide.flies(player)):
		player.global_position = ride.safe


# ---------------------------------------------------------------- o golpe do jogador

## O voo do jogador passou pelo Pokémon: ele despenca e fica Exposto.
func _catch(delta: float, player: Node2D, battle: Node) -> void:
	var on := ride.riding >= 0 or (level > 0.35 and cell(player.global_position) == 2 and ride.push != Vector2.ZERO)
	_swept = float(_c["knock"]["carry_s"]) if on else maxf(0.0, _swept - delta)
	if _swept <= 0.0 or _boss_cd > 0.0:
		return
	var body := battle.get("body") as Node2D
	var lim := float(body.get("radius")) + PLAYER_R + float(_c["knock"]["reach"])
	if not body.visible or player.global_position.distance_squared_to(body.global_position) > lim * lim:
		return
	var up := high != H_NONE
	if not bool((battle.get("brain") as Node).call("stagger", float(_c["knock"]["high_s" if up else "expose_s"]))):
		return
	knocks += 1
	_boss_cd = float(_c["knock"]["again_s"])
	_swept = 0.0
	if up:
		_high_off()
		_t = minf(_t, 0.4)
	player.call("grace", 1.0)
	var at := body.global_position - Vector2(0, 24)
	Sfx.at(Sfx.SHAKE, at)
	Cam.kick_in(get_tree(), 4.0)
	Parts.burst(get_tree(), Parts.DUST, at, 16, 220.0, dir.angle(), TAU, Color(1, 1, 1, 0.9), 8.0, 0.55)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 14, 240.0, -PI * 0.5, 3.0, Color("e6cca2"), 5.0, 0.8, body.global_position.y + 20.0)


# ---------------------------------------------------------------- Voo Alto

func cast_move(mv: Gyms.Move, body: Node2D, tele: float, dmg: float, _ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if phase == WARN or phase == BLOW or player == null:
		return -1.0
	var best := 0
	for i in range(1, 4): # o vão mais perto do jogador, para dar tempo de chegar
		if voids[i].get_center().distance_squared_to(player.global_position) < voids[best].get_center().distance_squared_to(player.global_position):
			best = i
	var which := best / 2
	_high_at = voids[best].get_center()
	var off := (_high_at - player.global_position)[which]
	_sign[which] = signf(off) if off != 0.0 else 1.0 # do lado do jogador para o vão
	highs += 1
	high = H_RISE
	_high_t = tele
	_high_tele = tele
	_high_act = mv.act
	_high_from = body.global_position
	_dmg = dmg
	_beat = 0.0
	start(which, false, tele + float(_c["high"]["wind_after_s"]), mv.act - float(_c["high"]["wind_after_s"]))
	return tele + mv.act + float(_c["high"]["dive_s"]) + 0.1


func _high_tick(delta: float, player: Node2D, battle: Node) -> void:
	if high == H_NONE:
		return
	var body := battle.get("body") as Node2D
	var brain := battle.get("brain") as GymMon
	_high_t -= delta
	match high:
		H_RISE:
			var k := clampf(1.0 - _high_t / _high_tele, 0.0, 1.0)
			body.global_position = _high_from.lerp(_high_at, smoothstep(0.0, 1.0, k))
			brain.art_lift = snappedf(LIFT * k, 2.0)
			if _high_t <= 0.0:
				high = H_HOVER
				_high_t = _high_act
				body.set("taken_k", float(_c["high"]["taken"]) * float(brain.get("_taken_base")))
		H_HOVER:
			body.global_position = _high_at
			_beat -= delta
			if _beat <= 0.0 and _high_t > 0.6:
				_beat = float(_c["high"]["beat"])
				var p := player.global_position
				for k in int(_c["high"]["plumes"]):
					var at := p if k == 0 else p + Vector2.from_angle(Rng.elite.randf() * TAU) * Rng.elite.randf_range(90.0, 210.0)
					_mark(brain, at, float(_c["high"]["r"]), float(_c["high"]["tele"]), _dmg, "@plume")
			if _high_t <= 0.0:
				high = H_DIVE
				_high_t = float(_c["high"]["dive_s"])
				_high_at = arena.center + (player.global_position - arena.center).limit_length(arena.radius - 150.0)
				_mark(brain, _high_at, float(_c["high"]["dive_r"]), _high_t, _dmg * float(_c["high"]["dive_k"]), "@dive")
		H_DIVE:
			# Some no alto; quem cai é o desenho do golpe. Reaparece no baque.
			brain.art_lift += delta * 900.0
			if brain.art_lift > 240.0 and body.visible:
				brain.call("_hide", true)
			if _high_t <= 0.0:
				body.global_position = _high_at
				_high_off()
				brain.call("_hide", false)
				Cam.kick_in(get_tree(), 5.0)
				Sfx.at(Sfx.LAND, _high_at)


func _mark(brain: GymMon, at: Vector2, r: float, tele: float, dmg: float, key: String) -> void:
	var i := brain.hazards.add_circle(at, r, 0.0, tele, 0.3, dmg, Color("7269c4"))
	if i >= 0:
		brain.hazards.skin[i] = brain.call("_e4_skin", key)


func _high_off() -> void:
	high = H_NONE
	var b := get_tree().get_first_node_in_group("gym_fight") if is_inside_tree() else null
	var brain: Variant = b.get("brain") if b != null else null
	if is_instance_valid(brain):
		(brain as GymMon).art_lift = 0.0


# ---------------------------------------------------------------- piso

func _paint() -> void:
	var mat := arena.floor_material()
	mat.set_shader_parameter("aerie_wind", Vector4(gust(0), gust(1), soon(0), soon(1)))
	mat.set_shader_parameter("aerie_run", Vector2(_run_px[0], _run_px[1]) * 0.5)
