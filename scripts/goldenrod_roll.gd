class_name GoldenrodRoll
extends SiteEvent

## A Miltank que rola pela galeria de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5; números em data/site_themes.json
## events.goldenrod_roll; terreno em GoldenrodLayout). Dura a run toda, fora do calendário comum. Ciclo: ela mira no jogador e
## desenha no chão os três primeiros trechos do caminho; trava; rola, e a cada batida fica mais rápida e mais forte; na quinta,
## senta tonta. Quem está na pista apanha, a horda também. Uma batida direta só trinca a vitrine; de tabela, o vidro quebra e
## solta o prêmio. Virada: uma segunda Miltank; as duas rolam juntas e, se batem uma na outra, caem tontas e soltam leite.

const GROUP := "goldenrod_roll"
const WARN := 1 ## o `phase` que o aviso de beira de tela lê
const ChestScript := preload("res://scripts/chest.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const NAME_HIT := "Miltank rolando"
const DUST := Color(0.93, 0.80, 0.90, 0.9)
const PLAYER_R := 12.0

var balls: Array[GoldenrodBall] = []
var marks: GoldenrodMarks
var chests: Array[Node2D] = []
var bottles: Array[GoldenrodMilk] = []
var turned := false
var phase := 0 ## 1 quando há bola fora da tela mirando ou rolando
var dir := Vector2.RIGHT ## do jogador para ela
var kind := GoldenrodBall.COW ## a bola do aviso de beira
## Checks.
var rolls := 0
var bounces := 0
var crushed := 0
var crashes := 0

var _calm := Vector2(4, 6)
var _warn_s := 2.1
var _lock_s := 0.6
var _hits := 5
var _max_s := 9.0
var _dmg := 18.0
var _dmg_grow := 0.12
var _hurt_s := 0.9
var _dizzy_s := 2.6
var _trot_v := 130.0
var _trot_r := 420.0
var _foe_k := PackedFloat32Array()
var _speeds := PackedFloat32Array()
var _milk: Dictionary = {}
var _twist: Dictionary = {}
var _dmg_k := 1.0
var _roll_t := 0.0
var _tick := 0
var _stopped := false
var _hud: GoldenrodHud
var _first_case := 0 ## índice da primeira vitrine em GoldenrodPath.rects
var _glow := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_calm = Vector2(float(c["calm"][0]), float(c["calm"][1]))
	_warn_s = float(c["warn_s"])
	_lock_s = float(c["lock_s"])
	_hits = int(c["hits"])
	_max_s = float(c["max_s"])
	_dmg = float(c["dmg"])
	_dmg_grow = float(c["dmg_grow"])
	_hurt_s = float(c["hurt_s"])
	_dizzy_s = float(c["dizzy_s"])
	_trot_v = float(c["trot"]["speed"])
	_trot_r = float(c["trot"]["near"])
	_foe_k = PackedFloat32Array(c["foe_k"])
	_speeds = PackedFloat32Array(c["speeds"])
	_milk = c["milk"]
	_twist = c["twist"]
	_dmg_k = float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat)
	_hud = GoldenrodHud.new()
	_hud.name = "GoldenrodHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	marks = GoldenrodMarks.new()
	host.add_child(marks)
	_floor(&"gold_shop", GoldenrodArt.SHOP)
	_floor(&"gold_rush", 0.0)
	_add_ball(Vector2(float(_cfg["start"][0]), float(_cfg["start"][1])), float(_cfg["first"]))


## Tudo que segura a bola, na ordem: paredes, peças do mapa e vitrines.
func fill(path: GoldenrodPath) -> void:
	path.room = GoldenrodLayout.px(GoldenrodLayout.HALL)
	for group: Array[Rect2i] in [GoldenrodLayout.FRONTS, GoldenrodLayout.POSTS, GoldenrodLayout.KIOSKS]:
		for r in group:
			path.add(GoldenrodLayout.px(r))
	for r in GoldenrodArt.solids():
		path.add(r)
	_first_case = path.rects.size()
	for i in GoldenrodLayout.CASES.size():
		path.add(GoldenrodLayout.px(GoldenrodLayout.CASES[i]))
		path.on[_first_case + i] = 0 if GoldenrodLayout.broken[i] == GoldenrodLayout.OPEN else 1


func _add_ball(at: Vector2, wait: float) -> void:
	var b := GoldenrodBall.new()
	get_tree().get_first_node_in_group("world").add_child(b)
	b.setup(GoldenrodBall.COW, at, _speeds)
	fill(b.path)
	b.position = b.path.nudge(at)
	b.rest(0.0, wait)
	balls.append(b)
	marks.balls.append(b)


## O final começou (GymBattle): tudo que era do mapa sai.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	phase = 0
	for n: Node in balls + chests + bottles:
		if is_instance_valid(n):
			n.queue_free()
	balls.clear()
	chests.clear()
	bottles.clear()
	if marks != null:
		marks.queue_free()
		marks = null
	_paint()
	_hud.visible = false


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or marks == null:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		for b in balls: # fenda aberta ou jogador caído: ela pára onde está
			if b.state != GoldenrodBall.REST:
				b.rest(0.0, _calm.x)
		phase = 0
		_paint()
		return
	_tick += 1
	var time := float(_run.get("time"))
	if not turned and time >= float(_twist["at"]) and balls[0].state == GoldenrodBall.REST and (not _any_boss() or time >= float(_twist["at"]) + float(_twist["wait_s"])):
		turn()
	var p := player.global_position
	_cycle(delta, p, float(_run.get("run_s")) - time)
	for b in balls:
		match b.state:
			GoldenrodBall.REST:
				b.dizzy = maxf(0.0, b.dizzy - delta)
				b.walking = false
				if b.dizzy <= 0.0 and b.position.distance_squared_to(p) > _trot_r * _trot_r:
					b.trot(p, _trot_v, delta)
			GoldenrodBall.ROLL:
				_roll(b, player, delta)
	if balls.size() == 2 and balls[0].state == GoldenrodBall.ROLL and balls[1].state == GoldenrodBall.ROLL:
		var lim := GoldenrodBall.R * 2.0 + float(_twist["reach"])
		if balls[0].position.distance_squared_to(balls[1].position) < lim * lim:
			_crash(player)
	_drink(player)
	_watch(p)
	_paint()


## O relógio é um só: as duas Miltank miram, travam e saem juntas.
func _cycle(delta: float, p: Vector2, left: float) -> void:
	var lead := balls[0]
	lead.t -= delta
	match lead.state:
		GoldenrodBall.REST:
			if balls.size() == 2 and balls[1].state == GoldenrodBall.ROLL:
				lead.t = maxf(lead.t, _calm.x) # a outra ainda rola
			elif lead.t <= 0.0:
				if left < _warn_s + _max_s + 2.0: # o final começa com ela sentada
					lead.t = 5.0
				else:
					start(p)
		GoldenrodBall.AIM:
			if lead.t > _lock_s:
				for b in balls:
					b.aim(p)
			elif not lead.locked:
				for b in balls:
					b.locked = true
				Sfx.at(Sfx.BALL, lead.position)
			if lead.t <= 0.0:
				_roll_t = 0.0
				rolls += 1
				for b in balls:
					b.launch()
					Parts.burst(get_tree(), Parts.DUST, b.position, 12, 170.0, (-b.dir).angle(), 1.6, DUST, 8.0, 0.55)
				Sfx.at(Sfx.LAND, lead.position)


## Começa a mira (calendário e checks).
func start(p: Vector2) -> void:
	for b in balls:
		b.t = _warn_s
		b.dizzy = 0.0
		b.locked = false
		b.aim(p)
	Sfx.at(Sfx.SHAKE, balls[0].position)
	if rolls < 2:
		_announce("A Miltank vai rolar para onde você está! Saia da pista", _warn_s + 0.8)
	elif rolls == 2:
		_announce("De tabela ela quebra as vitrines: há um prêmio em cada uma", 3.6)


func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


## Virada: entra a segunda Miltank, do outro lado do jogador.
func turn() -> void:
	turned = true
	var p := _player().global_position
	var away := (p - balls[0].position).normalized()
	var at := p + away * 520.0
	for k in 12:
		var q := p + away.rotated(k * 0.5) * 520.0
		if balls[0].path.fits(q):
			at = q
			break
	_add_ball(at, _calm.x)
	balls[0].t = float(_twist["tell_s"])
	_floor(&"gold_rush", 1.0)
	_announce("LIQUIDAÇÃO! Duas Miltank: faça uma bater na outra e elas soltam leite", 4.2, "boss")
	Sfx.ui(Sfx.QUAKE)
	Cam.rumble_in(get_tree(), 3.0, 0.8)


# ---------------------------------------------------------------- rolar

func _roll(b: GoldenrodBall, player: Node2D, delta: float) -> void:
	if b == balls[0] or balls[0].state != GoldenrodBall.ROLL:
		_roll_t += delta
	var before := b.level
	var hit := b.step(delta)
	var p := player.global_position
	if _tick % 4 == 0:
		marks.skid(b.position, b.dir)
		if _near(b.position, p):
			Parts.burst(get_tree(), Parts.DUST, b.position + Vector2(0, 14) - b.dir * 20.0, 2, 70.0, (-b.dir).angle(), 1.1, DUST, 5.0, 0.45)
	var lim := GoldenrodBall.R + PLAYER_R
	if b.hurt_cd <= 0.0 and b.position.distance_squared_to(p) < lim * lim:
		b.hurt_cd = _hurt_s
		player.call("hurt", _dmg * _dmg_k * (1.0 + _dmg_grow * before), NAME_HIT, Stats.PHYSICAL)
	_plow(b, before)
	if hit:
		_bounced(b, before, p)
	if b.level >= _hits or _roll_t > _max_s:
		_sit(b)


func _near(at: Vector2, p: Vector2) -> bool:
	return absf(at.x - p.x) < 760.0 and absf(at.y - p.y) < 480.0


## A horda no caminho: cada corpo apanha uma vez ao entrar na bola.
func _plow(b: GoldenrodBall, level: int) -> void:
	var horde := _horde()
	if horde == null:
		return
	var lim := GoldenrodBall.R + Balance.horde_radius
	var r2 := lim * lim
	var k := _foe_k[mini(level, _foe_k.size() - 1)]
	for i in range(horde.count - 1, -1, -1):
		if b.struck(horde.pos[i], r2) and (horde.flags[i] & HordeSystem.FLAG_DEAD) == 0:
			horde.hurt(i, horde.max_hp[i] * k, "Miltank")
			crushed += 1


func _bounced(b: GoldenrodBall, before: int, p: Vector2) -> void:
	bounces += 1
	var at := b.position - b.dir * 6.0
	marks.skid(b.position, b.dir, true)
	var c := b.last_hit - _first_case
	if b.last_hit >= _first_case and GoldenrodLayout.broken[c] != GoldenrodLayout.OPEN:
		_strike_case(c, before > 0)
	if not _near(at, p):
		return
	Sfx.at(Sfx.LAND, at)
	Cam.kick_in(get_tree(), 2.0 + before * 0.5)
	Parts.burst(get_tree(), Parts.DUST, at, 9 + before * 2, 160.0 + before * 25.0, b.dir.angle(), 2.4, DUST, 8.0, 0.55)
	Parts.burst(get_tree(), Parts.SPARK, at, 6 + before * 2, 230.0, b.dir.angle(), 2.0, Color("ffde5c"), 2.0, 0.35)


## Batida na vitrine: direta, trinca; de tabela (ou já trincada), quebra e o prêmio fica no lugar.
func _strike_case(c: int, banked: bool) -> void:
	var r := GoldenrodLayout.CASES[c]
	var at := GoldenrodLayout.px(r).get_center()
	var open := banked or GoldenrodLayout.broken[c] == GoldenrodLayout.CRACKED
	GoldenrodLayout.broken[c] = GoldenrodLayout.OPEN if open else GoldenrodLayout.CRACKED
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and map.has_method("retile"):
		map.call("retile", r)
	Sfx.at(Sfx.BREAK, at)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 26 if open else 8, 260.0, -PI * 0.5, TAU, Color("bfe6ff"), 5.0, 0.9, at.y + 40.0)
	if not open:
		_announce("Batida direta só trinca o vidro. De tabela ele quebra!", 2.6)
		return
	for b in balls:
		b.path.on[_first_case + c] = 0
		if b.state != GoldenrodBall.REST: # o caminho pode passar por onde era vidro
			b.path.solve(b.position, b.dir, GoldenrodBall.SHOW)
	var chest := Node2D.new()
	chest.set_script(ChestScript)
	get_tree().get_first_node_in_group("world").add_child(chest)
	chest.call("setup", ChestScript.BIG, r.position + r.size / 2)
	chests.append(chest)
	_announce("De tabela! A vitrine quebrou: pegue o prêmio", 2.8, "tide")


func _sit(b: GoldenrodBall) -> void:
	var wait := _dizzy_s + Rng.elite.randf_range(_calm.x, _calm.y) * (float(_twist["calm_k"]) if turned else 1.0)
	b.rest(_dizzy_s, wait)
	Parts.burst(get_tree(), Parts.DUST, b.position, 10, 110.0, -PI * 0.5, TAU, DUST, 7.0, 0.6)


## As duas se encontraram: tontas, com leite para todo lado.
func _crash(player: Node2D) -> void:
	crashes += 1
	var at := (balls[0].position + balls[1].position) * 0.5
	for b in balls:
		_sit(b)
		b.dizzy = float(_twist["dizzy_s"])
		b.t = maxf(b.t, b.dizzy + 1.0)
	Sfx.at(Sfx.QUAKE, at)
	Cam.kick_in(get_tree(), 6.0)
	Parts.burst(get_tree(), Parts.SPARK, at, 22, 320.0, 0.0, TAU, Color("ffde5c"), 3.0, 0.5)
	Parts.burst(get_tree(), Parts.DROP, at, 20, 240.0, -PI * 0.5, 3.0, Color("fffaf0"), 5.0, 0.8, at.y + 30.0)
	var horde := _horde()
	if horde != null:
		var r2 := float(_twist["blast_r"]) * float(_twist["blast_r"])
		for i in range(horde.count - 1, -1, -1):
			if horde.pos[i].distance_squared_to(at) < r2 and (horde.flags[i] & HordeSystem.FLAG_DEAD) == 0:
				horde.hurt(i, horde.max_hp[i] * float(_twist["blast_k"]), "Miltank")
				crushed += 1
	for k in int(_milk["n"]):
		var spot := balls[0].path.nudge(at + Vector2.from_angle(TAU * (k + 0.3) / float(_milk["n"])) * float(_milk["spread"]))
		var m := GoldenrodMilk.new()
		get_tree().get_first_node_in_group("world").add_child(m)
		m.setup(at, spot, float(_milk["life_s"]))
		bottles.append(m)
	_announce("BATERAM! Beba o leite antes que derrame", 2.8, "tide")
	player.call("grace", 0.6)


func _drink(player: Node2D) -> void:
	for i in range(bottles.size() - 1, -1, -1):
		var m := bottles[i]
		if not is_instance_valid(m):
			bottles.remove_at(i)
		elif m.taken_by(player.global_position):
			var most := float(player.get("max_hp"))
			player.set("hp", minf(most, float(player.get("hp")) + most * float(_milk["heal"])))
			Sfx.at(Sfx.HEAL, m.position)
			Parts.burst(get_tree(), Parts.DROP, m.position, 8, 120.0, -PI * 0.5, 2.4, Color("fffaf0"), 4.0, 0.5, m.position.y + 12.0)
			m.queue_free()
			bottles.remove_at(i)


# ---------------------------------------------------------------- tela

## Bola fora da tela que mira ou rola: o aviso de beira aponta para ela.
func _watch(p: Vector2) -> void:
	phase = 0
	var best := INF
	for b in balls:
		if b.state == GoldenrodBall.REST or (absf(b.position.x - p.x) < 600.0 and absf(b.position.y - p.y) < 330.0):
			continue
		var d := b.position.distance_squared_to(p)
		if d < best:
			best = d
			phase = WARN
			dir = (b.position - p).normalized()


func _paint() -> void:
	for i in 2:
		var live := i < balls.size() and balls[i].state != GoldenrodBall.REST
		_glow[i] = Vector4(balls[i].position.x * 0.5, balls[i].position.y * 0.5, 34.0 + balls[i].level * 4.0, 0.5 if balls[i].state == GoldenrodBall.AIM else 1.0) if live else Vector4.ZERO
	_floor(&"gold_ball", _glow)


func _floor(name_: StringName, value: Variant) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map != null and map.has_method("set_tower"):
		map.call("set_tower", name_, value)
