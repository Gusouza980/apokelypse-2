class_name SproutSway
extends SiteEvent

## Balanço da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1; números em data/site_themes.json events.sprout_sway;
## terreno em SproutLayout). Dura a run toda, fora do calendário comum. Ciclo: calma -> aviso (os sinos do lado da queda tocam e o
## pilar já verga) -> piso inclinado -> volta. Inclinado, jogador, horda e coletáveis escorregam; quem está encostado no lado de
## cima de uma peça fixa se firma. Os rombos do assoalho engolem a horda e ferem o jogador; a ponte do rombo de baixo corre para o
## lugar e dá acesso ao prêmio. Peças pesadas (SproutLoose) deslizam e esmagam. Virada: o pilar racha, as lanternas apagam, os
## sinos soltam Gastly e a inclinação passa a girar.

enum { CALM, WARN, TILT, EASE }
const GROUP := "sprout_sway"
const GRAVITY_R := 12.0 ## raio do jogador
const ChestScript := preload("res://scripts/chest.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Gen := preload("res://scripts/world_gen.gd")
const DUST := Color(0.78, 0.62, 0.42, 0.75)
const NAMES: Array[String] = ["leste", "oeste", "norte", "sul"]
const VIEW := Vector2(700, 420) ## meia vista com folga: fora dela a peça não faz som nem poeira
const CRUSH_PHASES := 3 ## cada peça procura a horda a cada 3 passos

var phase := CALM
var dir := Vector2.RIGHT ## rumo da queda (unitário)
var lean := 0.0 ## 0 a 1: quanto o piso já pende
var firm := false ## o jogador está apoiado
var cracked := false
var loose: Array[SproutLoose] = []
var bridges: Array[SproutBridge] = []
var pillar: SproutPillar
var marks: SproutMarks
var chests: Array[Node2D] = []
## Checks.
var tilts := 0
var foe_falls := 0
var crushed := 0
var player_falls := 0
var ghosts_n := 0

var _t := 0.0
var _calm := Vector2(14, 20)
var _warn_s := 2.3
var _hold_s := 4.6
var _ramp_s := 0.5
var _ease_s := 0.6
var _v_player := 100.0
var _v_foe := 150.0
var _v_gem := 120.0
var _grip_room := 26.0
var _grip_dot := 0.35
var _fall_pct := 0.1
var _back_s := 3.0
var _loose: Dictionary = {}
var _twist: Dictionary = {}
var _dir0 := Vector2.RIGHT
var _turn := 1.0
var _last := -1
var _streak := 0
var _tick := 0
var _slide := Vector2.ZERO
var _safe := Vector2.ZERO
var _falling := false
var _stopped := false
var _gems: Array[Node] = []
var _cells := PackedByteArray() ## salão, 1 byte por tile: 0 parede, 1 chão, 2 rombo
var _dmg_k := 1.0
var _bell_t := 0.0
var _hud: SproutHud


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
	_hold_s = float(c["hold_s"])
	_ramp_s = float(c["ramp_s"])
	_ease_s = float(c["ease_s"])
	_v_player = float(c["player"])
	_v_foe = float(c["foe"])
	_v_gem = float(c["gem"])
	_grip_room = float(c["grip"]["room"])
	_grip_dot = float(c["grip"]["dot"])
	_fall_pct = float(c["fall_pct"])
	_back_s = float(c["bridge_back_s"])
	_loose = c["loose"]
	_twist = c["twist"]
	_dmg_k = float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat)
	_read_cells()
	_hud = SproutHud.new()
	_hud.name = "SproutHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	marks = SproutMarks.new()
	marks.name = "SproutMarks"
	host.add_child(marks)
	marks.setup(self)
	for g in SproutLayout.GAPS.size():
		var b := SproutBridge.new()
		b.name = "SproutBridge%d" % g
		host.add_child(b)
		b.setup(g)
		bridges.append(b)
		var chest := Node2D.new()
		chest.set_script(ChestScript)
		host.add_child(chest)
		var isle := SproutLayout.ISLANDS[g]
		chest.call("setup", ChestScript.BIG, isle.position + isle.size / 2)
		chests.append(chest)
	var stage := Node2D.new() # peças soltas e pilar entre si pela ordem do pé
	stage.name = "SproutStage"
	stage.y_sort_enabled = true
	host.add_child(stage)
	pillar = SproutPillar.new()
	stage.add_child(pillar)
	pillar.setup()
	for spot: Array in _loose["list"]:
		var piece := SproutLoose.new()
		stage.add_child(piece)
		piece.setup(int(spot[2]), Vector2(float(spot[0]), float(spot[1])))
		loose.append(piece)
	_tell_loose()


## O final começou (GymBattle): piso nivelado e tudo que era do salão sai do mapa.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	phase = CALM
	lean = 0.0
	firm = false
	_paint()
	_floor("set_tower", [&"tower_warn", Vector3.ZERO])
	_floor("set_tower", [&"bell_ring", Vector2.ZERO, true])
	_set_dark(-1.0, 0.0)
	_floor("set_loose", [PackedVector3Array()])
	if pillar != null:
		pillar.get_parent().queue_free() # leva as peças soltas junto
		pillar = null
	loose.clear()
	for b in bridges:
		b.queue_free()
	bridges.clear()
	for c in chests:
		if is_instance_valid(c):
			c.queue_free()
	chests.clear()
	if marks != null:
		marks.queue_free()
		marks = null
	_hud.visible = false


func _exit_tree() -> void:
	_camera(Vector2.ZERO)


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or marks == null:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		if phase != CALM: # fenda aberta ou jogador caído: o piso volta ao nível
			_level()
		return
	_tick += 1
	var time := float(_run.get("time"))
	if not cracked and phase == CALM and time >= float(_twist["at"]) and (not _any_boss() or time >= float(_twist["at"]) + float(_twist["wait_s"])):
		crack()
	_t -= delta
	match phase:
		CALM:
			if _t <= 0.0:
				if float(_run.get("run_s")) - time < _warn_s + _hold_s + 4.0: # o final começa com o piso no nível
					_t = 5.0
				else:
					start(_pick())
		WARN:
			_warn_tick(delta)
			if _t <= 0.0:
				_drop()
		TILT:
			_turn_tick()
			lean = minf(1.0, lean + delta / _ramp_s)
			_slide_all(delta, player)
			if _t <= 0.0:
				phase = EASE
				_t = _ease_s
				_floor("set_tower", [&"bell_ring", Vector2.ZERO, true])
		EASE:
			lean = maxf(0.0, _t / _ease_s)
			_slide_all(delta, player)
			if _t <= 0.0:
				_level()
	_bridge_tick(delta, player)
	_ground_tick(player)
	_paint()


func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


# ---------------------------------------------------------------- ciclo

## Lado da próxima queda: sorteado, nunca o mesmo três vezes.
func _pick() -> int:
	var d := Rng.elite.randi() % 4
	if d == _last and _streak >= 2:
		d = (d + 1 + Rng.elite.randi() % 3) % 4
	_streak = _streak + 1 if d == _last else 1
	_last = d
	return d


## Começa o aviso da queda para o lado `side` (calendário e checks).
func start(side: int) -> void:
	phase = WARN
	_t = _warn_s
	_dir0 = SproutLayout.DIRS[side]
	dir = _dir0
	_turn = 1.0 if Rng.elite.randf() < 0.5 else -1.0
	_bell_t = 0.0
	Sfx.ui(Sfx.TEMPLE_CREAK)
	_floor("set_tower", [&"bell_ring", dir, true])
	if tilts < 3 or cracked:
		_announce("Sinos a %s! O piso vai pender%s" % [NAMES[side], " e girar: ande em volta da viga" if cracked else ": firme-se atrás de uma viga"], _warn_s + 0.6)
	if cracked:
		_release_ghosts()


func _warn_tick(delta: float) -> void:
	_bell_t -= delta
	if _bell_t <= 0.0:
		_bell_t = 0.62
		# Um sino do lado da queda, à beira da vista: o som vem de lá.
		var p := _player().global_position + dir * 300.0
		Sfx.at(Sfx.TEMPLE_BELL, p)
	for piece in loose:
		piece.rattle(_tick)


## O piso pende.
func _drop() -> void:
	phase = TILT
	tilts += 1
	_t = float(_twist["hold_s"]) if cracked else _hold_s
	for piece in loose:
		piece.release()
	_tell_loose()
	_refresh_gems()
	Sfx.ui(Sfx.SHAKE)
	Cam.rumble_in(get_tree(), 2.0, 0.5)


func _turn_tick() -> void:
	if not cracked:
		return
	var hold := float(_twist["hold_s"])
	var k := clampf((hold - _t) / hold, 0.0, 1.0)
	dir = _dir0.rotated(_turn * deg_to_rad(float(_twist["turn"])) * k)
	if _tick % 6 == 0:
		_floor("set_tower", [&"bell_ring", dir, true])
	if _tick % 48 == 0:
		Sfx.at(Sfx.TEMPLE_BELL, _player().global_position + dir * 300.0)


func _level() -> void:
	phase = CALM
	lean = 0.0
	firm = false
	_t = Rng.elite.randf_range(_calm.x, _calm.y)
	for piece in loose:
		piece.settle()
	_tell_loose()
	_floor("set_tower", [&"bell_ring", Vector2.ZERO, true])
	_paint()


## Virada: o pilar racha, as lanternas viram fogo-fátuo e o piso passa a girar.
func crack() -> void:
	cracked = true
	_announce("O PILAR RACHOU! Os sinos acordaram os Gastly", 3.6, "boss")
	Sfx.ui(Sfx.TEMPLE_CREAK)
	Sfx.ui(Sfx.SHAKE)
	Cam.rumble_in(get_tree(), 6.0, 1.4)
	_set_dark(float(_twist["dark"]), float(_twist["light_r"]))
	_floor("set_tower", [&"tower_ghost", 1.0])
	_floor("set_tower", [&"lamp_ghost", 1.0, true])
	pillar.crack()
	Parts.burst(get_tree(), Parts.DEBRIS, SproutLayout.PILLAR + Vector2(0, -60), 26, 260.0, -PI * 0.5, 2.8, Color("a56c3e"), 6.0, 0.9, SproutLayout.PILLAR.y + 10.0)
	_t = minf(_t, 3.0)


## Gastly saem dos sinos que tocam, os mais perto do jogador primeiro.
func _release_ghosts() -> void:
	var horde := _horde()
	if horde == null:
		return
	var sid := horde.species_index(92)
	if sid < 0 or Combat.common_alive() > RunConfig.diff.alive_cap:
		return
	var p := _player().global_position
	var left := int(_twist["ghost_cap"])
	for spot in SproutArt.PLACED:
		if spot.z != SproutArt.Piece.BELL or left <= 0:
			continue
		var at := Vector2(spot.x, spot.y)
		if at.distance_squared_to(p) > 900.0 * 900.0 or at.distance_squared_to(p) < 130.0 * 130.0:
			continue
		for k in int(_twist["ghosts"]):
			if horde.spawn(sid, at + Vector2(-24 + 48 * k, 10)) >= 0:
				ghosts_n += 1
				left -= 1
		Parts.burst(get_tree(), Parts.DUST, at + Vector2(0, -30), 7, 90.0, -PI * 0.5, TAU, Color(0.52, 0.40, 0.86, 0.8), 7.0, 0.7)


# ---------------------------------------------------------------- escorregada

func _slide_all(delta: float, player: Node2D) -> void:
	_slide_player(delta, player)
	_slide_foes(delta)
	_slide_gems(delta)
	_slide_loose(delta, player)
	_slide += dir * lean * 170.0 * delta


## Apoiado: há uma base fixa logo abaixo do jogador no rumo da queda (dentro de `room` px, no cone `dot`).
func grips(p: Vector2, d: Vector2) -> bool:
	var relief := Obstacles.relief
	if relief == null:
		return false
	for i in relief.count:
		var off := relief.centers[i] - p
		var reach := relief.radii[i] + GRAVITY_R + _grip_room
		var d2 := off.length_squared()
		if d2 < reach * reach and off.dot(d) > _grip_dot * sqrt(d2):
			return true
	return false


func flies(player: Node2D) -> bool:
	return bool(player.get("hovers")) or MapFx.is_airborne(int(player.get("species")), player.call("types_now") as Array)


func _slide_player(delta: float, player: Node2D) -> void:
	if _falling or flies(player):
		firm = false
		return
	var was := firm
	firm = grips(player.global_position, dir)
	if firm:
		if not was and lean > 0.4:
			Parts.burst(get_tree(), Parts.DUST, player.global_position + dir * 12.0, 5, 60.0, dir.angle(), 1.6, DUST, 5.0, 0.35)
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	player.global_position = map.call("push_out", player.global_position + dir * _v_player * lean * delta, GRAVITY_R)
	if _tick % 7 == 0 and lean > 0.5:
		Parts.burst(get_tree(), Parts.DUST, player.global_position + Vector2(0, 4), 2, 40.0, (-dir).angle(), 0.9, DUST, 4.0, 0.4)


## Metade da horda por passo, com o passo dobrado. Quem encosta numa peça fica; quem chega ao rombo cai.
func _slide_foes(delta: float) -> void:
	var horde := _horde()
	if horde == null:
		return
	var step := dir * _v_foe * lean * delta * 2.0
	var sx := Vector2(step.x, 0)
	var sy := Vector2(0, step.y)
	var body := Balance.horde_radius
	for i in range(_tick & 1, horde.count, 2):
		if (horde.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE)) != 0:
			continue
		var p := horde.pos[i]
		var to := p + step
		var cell := _cell(to)
		if cell == 0 or Obstacles.blocks(to, body):
			to = p + sx
			cell = _cell(to)
			if cell == 0 or step.x == 0.0 or Obstacles.blocks(to, body):
				to = p + sy
				cell = _cell(to)
				if cell == 0 or step.y == 0.0 or Obstacles.blocks(to, body):
					continue
		if cell == 2:
			_drop_foe(horde, i, p)
		else:
			horde.pos[i] = to


## O corpo some no rombo; o cristal fica na beira, onde dá para pegar.
func _drop_foe(horde: HordeSystem, i: int, at: Vector2) -> void:
	marks.fall(horde.species_dex[horde.species[i]], at, dir)
	horde.hurt(i, horde.hp[i] + horde.shield[i] * 4.0 + 1.0, "Queda")
	if (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
		foe_falls += 1


func _refresh_gems() -> void:
	_gems = get_tree().get_nodes_in_group("pickup")


func _slide_gems(delta: float) -> void:
	if _tick % 15 == 0:
		_refresh_gems()
	var step := dir * _v_gem * lean * delta
	for g in _gems:
		if not is_instance_valid(g) or g.get("pulled") == true:
			continue
		var n := g as Node2D
		var to := n.position + step
		if _cell(to) == 1 and not Obstacles.blocks(to, 4.0):
			n.position = to


func _slide_loose(delta: float, player: Node2D) -> void:
	var horde := _horde()
	var accel := float(_loose["accel"])
	var top := float(_loose["max"])
	var p := player.global_position
	for k in loose.size():
		var piece := loose[k]
		var hit := piece.slide(dir, accel * lean, top, float(_loose["drag"]), delta, self)
		var seen := absf(piece.position.x - p.x) < VIEW.x and absf(piece.position.y - p.y) < VIEW.y
		piece.z_index = 1 if piece.position.y > p.y else -3
		if hit > 90.0 and seen:
			Sfx.at(Sfx.TEMPLE_BELL if piece.kind == 0 else Sfx.LAND, piece.position)
			Cam.kick_in(get_tree(), 2.0)
			Parts.burst(get_tree(), Parts.DUST, piece.position, 8, 120.0, -PI * 0.5, TAU, DUST, 6.0, 0.5)
		var v := piece.vel.length()
		if v < 60.0:
			continue
		if seen and _tick % 5 == 0:
			Parts.burst(get_tree(), Parts.DUST, piece.position - dir * 14.0, 2, 50.0, (-dir).angle(), 1.0, DUST, 5.0, 0.45)
		if piece.hurt_cd <= 0.0 and p.distance_squared_to(piece.position + Vector2(0, -8)) < (SproutLoose.R + GRAVITY_R) * (SproutLoose.R + GRAVITY_R):
			piece.hurt_cd = float(_loose["every_s"])
			player.call("hurt", float(_loose["dmg"]) * _dmg_k, SproutLoose.NAMES[piece.kind], Stats.PHYSICAL)
		if horde != null and (_tick + k) % CRUSH_PHASES == 0:
			_crush(horde, piece, SproutLoose.R + 10.0 + v * delta * CRUSH_PHASES * 0.5)


func _crush(horde: HordeSystem, piece: SproutLoose, reach: float) -> void:
	var at := piece.position + Vector2(0, -8)
	var r2 := reach * reach
	var k := float(_loose["foe_k"])
	for i in range(horde.count - 1, -1, -1):
		if at.distance_squared_to(horde.pos[i]) < r2 and (horde.flags[i] & HordeSystem.FLAG_DEAD) == 0:
			horde.hurt(i, horde.max_hp[i] * k, SproutLoose.NAMES[piece.kind])
			crushed += 1


func _read_cells() -> void:
	var h := SproutLayout.HALL
	_cells.resize(h.size.x * h.size.y)
	for j in h.size.y:
		for i in h.size.x:
			var t := SproutLayout.tile(h.position.x + i, h.position.y + j)
			_cells[j * h.size.x + i] = 1 if t == Gen.FLOOR else (2 if t == Gen.LIQUID else 0)


## 0 parede, 1 chão, 2 rombo.
func _cell(p: Vector2) -> int:
	var x := floori(p.x / 32.0) + 40
	var y := floori(p.y / 32.0) + 37
	return _cells[y * 80 + x] if x >= 0 and y >= 0 and x < 80 and y < 60 else 0


func cell(p: Vector2) -> int:
	return _cell(p)


# ---------------------------------------------------------------- rombos e pontes

func _ground_tick(player: Node2D) -> void:
	if _falling:
		return
	var p := player.global_position
	if _cell(p) == 2:
		if not flies(player):
			_fall_player(player)
		return
	if _tick % 6 == 0 and SproutLayout.gap_at(SproutLayout.tile_of(p)) < 0 and _cell(p) == 1:
		for d in SproutLayout.DIRS:
			if _cell(p + d * 40.0) == 2:
				return
		_safe = p


func _fall_player(player: Node2D) -> void:
	_falling = true
	player_falls += 1
	marks.fall(int(player.get("species")), player.global_position, dir if phase == TILT else Vector2.DOWN)
	Sfx.at(Sfx.TEMPLE_CREAK, player.global_position)
	player.visible = false
	player.call("hurt_area", float(player.get("max_hp")) * _fall_pct, "Queda")
	player.call("grace", 1.4) # depois do dano: a graça barra qualquer golpe
	_announce("Você caiu no rombo!", 1.6, "boss")
	ScreenFade.play(get_tree(), 0.32, 0.12, 0.3, _climb_back)


func _climb_back() -> void:
	var player := _player()
	_falling = false
	if player == null:
		return
	player.visible = true
	if _stopped:
		return
	player.global_position = _safe
	player.set("velocity", Vector2.ZERO)


func _bridge_tick(delta: float, player: Node2D) -> void:
	for b in bridges:
		var side := SproutLayout.DIRS[b.gap]
		var want := (phase == TILT and lean > 0.3 and dir.dot(side) > 0.72) or SproutLayout.beyond(b.gap, player.global_position)
		if b.step(delta, want, _back_s):
			SproutLayout.bridges[b.gap] = 1 if b.down else 0
			_read_cells()
			_floor("retile", [SproutLayout.GAPS[b.gap]])
			Sfx.at(Sfx.LAND, SproutLayout.px(SproutLayout.BRIDGES[b.gap]).get_center())


# ---------------------------------------------------------------- piso, luz e câmera

func _tell_loose() -> void:
	var list := PackedVector3Array()
	for piece in loose:
		if piece.resting:
			list.append(Vector3(piece.position.x, piece.position.y, SproutArt.Piece.BELL_LOOSE + piece.kind))
	_floor("set_loose", [list])


func _paint() -> void:
	_floor("set_tower", [&"tower_tilt", (dir * lean * 12.0).round() / 12.0])
	_floor("set_tower", [&"tower_slide", _slide])
	_floor("set_tower", [&"tower_warn", Vector3(dir.x, dir.y, clampf((_warn_s - _t) / 0.4, 0.0, 1.0) if phase == WARN else 0.0)])
	_camera((dir * lean * 26.0).round())
	if pillar != null:
		var sway := sin(_t * 9.0) * 0.35 * clampf((_warn_s - _t), 0.0, 1.0) if phase == WARN else 0.0
		pillar.lean(dir.x * lean + (dir.x if absf(dir.x) > 0.3 else 0.7) * sway)


func _camera(at: Vector2) -> void:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam != null and "lean" in cam:
		cam.set("lean", at)


func _floor(method: String, args: Array) -> void:
	if not is_inside_tree():
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and map.has_method(method):
		map.callv(method, args)


func _set_dark(goal: float, light: float) -> void:
	var air := get_tree().get_first_node_in_group("atmosphere") if is_inside_tree() else null
	if air != null:
		air.set("dark_goal", goal)
		air.set("player_light", light)
