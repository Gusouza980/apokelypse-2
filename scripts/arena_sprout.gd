extends Node

## Arena do Ancião Li, final da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1; números em data/legend_finales.json
## `arenas.sprout`). A regra do salão volta: os sinos da beira tocam, o piso pende e o jogador escorrega, a não ser que esteja
## encostado num poste. Junto, sinos de bronze descem do teto e correm a pista marcada: ferem o jogador, param nos postes e, se
## acertam o Pokémon, ele fica Exposto. O rasante que bate num poste também o derruba. Na fúria o piso vai e volta; na Torre
## Curvada ele pende para o Victreebel. Os Pokémon do Ancião não escorregam. O desenho é do SproutArenaArt.

enum { CALM, WARN, TILT, EASE } ## a mesma ordem do SproutSway (SproutHud lê `phase`)
const HALF := 32.0
const PLAYER_R := 12.0
const BELL_R := 26.0
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")

var arena: GymArena
var art: SproutArenaArt
var phase := CALM
var dir := Vector2.RIGHT
var lean := 0.0
var firm := false
var post_at := PackedVector2Array()
var post_rest := PackedFloat32Array()
## Sinos em campo: posição, velocidade, começo da pista, altura (px; > 0 pendurado) e se já bateu.
var bell_at := PackedVector2Array()
var bell_v := PackedFloat32Array()
var bell_from := PackedVector2Array()
var bell_z := PackedFloat32Array()
var bell_done := PackedByteArray()
var tilts := 0 ## checks
var knocks := 0 ## checks
var bell_hits := 0 ## checks

var _c: Dictionary = {}
var _dmg := 15.0
var _t := 9.0
var _warn_len := 1.7
var _hold := 3.2
var _swings := 1
var _rage := false
var _stopped := false
var _slide := Vector2.ZERO
var _hurt_cd := 0.0
var _boss_cd := 0.0
var _ring_t := 0.0
var _hud: SproutHud


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	_c = cfg
	_dmg = float(cfg["bell"]["dmg"]) * dmg_k
	_t = float(cfg["first"])
	for p: Array in cfg["pillars"]:
		post_at.append(arena.center + Vector2((float(p[0]) + 0.5) * 32.0, (float(p[1]) + 0.5) * 32.0))
	post_rest.resize(post_at.size())
	art = SproutArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	_hud = SproutHud.new()
	_hud.name = "SproutHud"
	add_child(_hud)
	_hud.setup(self)


func _exit_tree() -> void:
	_camera(Vector2.ZERO)


func playing() -> bool:
	return not _stopped and _battle() != null


func set_rage(on: bool) -> void:
	_rage = on


func stop() -> void:
	_stopped = true
	phase = CALM
	lean = 0.0
	firm = false
	_clear_bells()
	_paint()


## O Pokémon em campo e o cérebro dele, só durante a luta (nem cartão, nem troca).
func _battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func _physics_process(delta: float) -> void:
	for i in post_rest.size():
		post_rest[i] = maxf(0.0, post_rest[i] - delta)
	if _stopped:
		return
	var battle := _battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if battle == null or player == null or bool(player.get("down")):
		if phase != CALM:
			_level()
		return
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	_boss_cd = maxf(0.0, _boss_cd - delta)
	_t -= delta
	match phase:
		CALM:
			if _t <= 0.0:
				_swings = 2 if _rage else 1
				_warn(Vector2.from_angle(float(Rng.elite.randi_range(0, 7)) * PI * 0.25), float(_c["warn_s"]), float(_c["hold_s"]))
		WARN:
			_warn_tick(delta)
			if _t <= 0.0:
				phase = TILT
				tilts += 1
				_t = _hold
				Sfx.ui(Sfx.SHAKE)
				Cam.rumble_in(get_tree(), 2.0, 0.4)
		TILT:
			lean = minf(1.0, lean + delta / 0.4)
			_push(player, delta)
			_bells_tick(delta, player, battle)
			if _t <= 0.0:
				phase = EASE
				_t = 0.45
		EASE:
			lean = maxf(0.0, _t / 0.45)
			_push(player, delta)
			for i in bell_z.size():
				bell_z[i] += delta * 700.0 # içados de volta
			if _t <= 0.0:
				_clear_bells()
				_swings -= 1
				if _swings > 0:
					_warn(-dir, float(_c["back_warn_s"]), _hold)
				else:
					_level()
	_paint()


# ---------------------------------------------------------------- ciclo

func _warn(d: Vector2, secs: float, hold: float) -> void:
	phase = WARN
	dir = d
	lean = 0.0
	_warn_len = secs
	_t = secs
	_hold = hold
	_ring_t = 0.0
	Sfx.ui(Sfx.TEMPLE_CREAK)
	_hang_bells()


## Um sino na pista do jogador; os outros, dos dois lados dela.
func _hang_bells() -> void:
	_clear_bells()
	var n := Vector2(-dir.y, dir.x)
	var room := arena.radius - 28.0 - 44.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var mine := (player.global_position - arena.center).dot(n)
	var gap := float(_c["bell"]["gap"])
	var side := 1.0 if Rng.elite.randf() < 0.5 else -1.0
	for k in int(_c["bell"]["rage_n" if _rage else "n"]):
		var off := mine + side * gap * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
		if absf(off) > room * 0.85: # fora do piso: do outro lado da pista do jogador
			off = mine - signf(off) * gap * float(k)
		off = clampf(off, -room * 0.85, room * 0.85)
		var from := arena.center + n * off - dir * sqrt(room * room - off * off)
		bell_at.append(from)
		bell_from.append(from)
		bell_v.append(0.0)
		bell_z.append(420.0)
		bell_done.append(0)


func _warn_tick(delta: float) -> void:
	_ring_t -= delta
	if _ring_t <= 0.0:
		_ring_t = 0.5
		Sfx.at(Sfx.TEMPLE_BELL, arena.center + dir * 300.0)
	var k := clampf((_warn_len - _t) / (_warn_len * 0.6), 0.0, 1.0)
	for i in bell_z.size():
		var was := bell_z[i]
		bell_z[i] = 420.0 * (1.0 - k * k)
		if was > 0.0 and bell_z[i] <= 0.0:
			Sfx.at(Sfx.TEMPLE_BELL, bell_at[i])
			Parts.burst(get_tree(), Parts.DUST, bell_at[i], 8, 110.0, -PI * 0.5, TAU, SproutSway.DUST, 7.0, 0.5)


func _level() -> void:
	phase = CALM
	lean = 0.0
	firm = false
	_clear_bells()
	_t = Rng.elite.randf_range(float(_c["calm"][0]), float(_c["calm"][1])) * (0.75 if _rage else 1.0)
	_paint()


func _clear_bells() -> void:
	bell_at.clear()
	bell_v.clear()
	bell_from.clear()
	bell_z.clear()
	bell_done.clear()


## Encostado no lado de cima de um poste.
func grips(p: Vector2, d: Vector2) -> bool:
	for at in post_at:
		var off := at - p
		var reach := HALF * 1.2 + PLAYER_R + float(_c["grip"]["room"])
		if off.length_squared() < reach * reach and off.dot(d) > float(_c["grip"]["dot"]) * off.length():
			return true
	return false


func _push(player: Node2D, delta: float) -> void:
	if bool(player.get("hovers")) or MapFx.is_airborne(int(player.get("species")), player.call("types_now") as Array):
		firm = false
		return
	firm = grips(player.global_position, dir)
	if firm:
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	player.global_position = map.call("push_out", player.global_position + dir * float(_c["player"]) * lean * delta, PLAYER_R)


func _bells_tick(delta: float, player: Node2D, battle: Node) -> void:
	_slide += dir * lean * 170.0 * delta
	var b: Dictionary = _c["bell"]
	var body := battle.get("body") as Node2D
	for i in bell_at.size():
		if bell_done[i] != 0:
			continue
		bell_v[i] = minf(float(b["max"]), bell_v[i] + float(b["accel"]) * lean * delta)
		var to := bell_at[i] + dir * bell_v[i] * delta
		if to.distance_to(arena.center) > arena.radius - 28.0 - BELL_R and (to - arena.center).dot(dir) > 0.0 or ArenaGrid.blocks(to, BELL_R * 0.7):
			_bang(i)
			continue
		bell_at[i] = to
		if Engine.get_physics_frames() % 5 == 0:
			Parts.burst(get_tree(), Parts.DUST, to - dir * 16.0, 2, 60.0, (-dir).angle(), 1.0, SproutSway.DUST, 5.0, 0.45)
		var mid := to + Vector2(0, -8)
		var lim := BELL_R + PLAYER_R
		if _hurt_cd <= 0.0 and bell_v[i] > 60.0 and mid.distance_squared_to(player.global_position) < lim * lim:
			_hurt_cd = 0.8
			player.call("hurt", _dmg, "Sino de bronze", Stats.PHYSICAL)
		lim = BELL_R + float(body.get("radius"))
		if mid.distance_squared_to(body.global_position) < lim * lim:
			if _boss_cd <= 0.0 and bool((battle.get("brain") as Node).call("stagger", float(b["expose_s"]))):
				_boss_cd = float(b["again_s"])
				bell_hits += 1
			_bang(i)


## O sino bate e fica onde está.
func _bang(i: int) -> void:
	bell_done[i] = 1
	bell_v[i] = 0.0
	Sfx.at(Sfx.TEMPLE_BELL, bell_at[i])
	Cam.kick_in(get_tree(), 2.5)
	Parts.burst(get_tree(), Parts.DUST, bell_at[i], 12, 150.0, -PI * 0.5, TAU, SproutSway.DUST, 8.0, 0.55)
	Parts.burst(get_tree(), Parts.SPARK, bell_at[i] - Vector2(0, 24), 8, 220.0, -PI * 0.5, TAU, Color("ffd880"), 2.0, 0.35)


# ---------------------------------------------------------------- golpes

## Torre Curvada: a torre inteira se dobra para o Victreebel, com três sinos vindo por trás do jogador.
func cast_move(mv: Gyms.Move, body: Node2D, tele: float, _dmg_in: float, _ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if phase != CALM or player == null:
		return -1.0
	var to := body.global_position - player.global_position
	_swings = 1
	_warn(Vector2.from_angle(snappedf(to.angle(), PI * 0.25)), tele, mv.act)
	return tele + mv.act


## Segundos de Exposto se o rasante bateu num poste inteiro (GymMon._hits_pillar).
func strike_pillar(at: Vector2, radius: float, landed: bool) -> float:
	if landed:
		return 0.0
	var lim := HALF + radius + float(_c["knock_pad"])
	for i in post_at.size():
		var d := at - post_at[i]
		if post_rest[i] <= 0.0 and absf(d.x) < lim and absf(d.y) < lim:
			post_rest[i] = float(_c["rest_s"])
			knocks += 1
			Parts.burst(get_tree(), Parts.DEBRIS, post_at[i] - Vector2(0, 40), 16, 220.0, -PI * 0.5, 2.8, Color("a56c3e"), 5.0, 0.8, post_at[i].y + 32.0)
			return float(_c["knock_s"])
	return 0.0


# ---------------------------------------------------------------- piso e câmera

func _paint() -> void:
	var mat := arena.floor_material()
	mat.set_shader_parameter("tower_tilt", (dir * lean * 12.0).round() / 12.0)
	mat.set_shader_parameter("tower_slide", _slide)
	mat.set_shader_parameter("tower_warn", Vector3(dir.x, dir.y, clampf((_warn_len - _t) / 0.4, 0.0, 1.0) if phase == WARN else 0.0))
	_camera((dir * lean * 26.0).round())


func _camera(at: Vector2) -> void:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam != null and "lean" in cam:
		cam.set("lean", at)
