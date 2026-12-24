extends Node

## Arena da Whitney, final do Ginásio de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5; números em
## data/legend_finales.json `arenas.goldenrod`). Tatame redondo com quatro pilares espelhados. A regra do mapa volta: uma bola de
## corda entra pela beira, mira no jogador, desenha no chão o caminho com os ricochetes (GoldenrodPath) e rola. Ela fere o jogador
## e, se passa pelo Pokémon da Whitney, ele cai e fica Exposto: mais tempo quando vem de tabela. Também derruba a garrafa da Bebida
## de Leite. No Rolamento a própria Miltank vira a bola: se bate num pilar aceso, cai tonta. Fúria: duas bolas por vez e
## a Miltank mais rápida. O desenho é do GoldenrodArenaArt e do GoldenrodMarks.

const TOYS := 2
const HALF := 32.0 ## meio lado do pilar
const PLAYER_R := 12.0
const DUST := Color(0.93, 0.80, 0.90, 0.9)
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")

var arena: GymArena
var art: GoldenrodArenaArt
var marks: GoldenrodMarks
var toys: Array[GoldenrodBall] = []
var cow: GoldenrodBall
var post_at := PackedVector2Array()
var post_rest := PackedFloat32Array() ## s até o pilar rachado voltar a acender
var phase := 0 ## GoldenrodHud: 1 com bola fora da tela
var dir := Vector2.RIGHT
var kind := GoldenrodBall.TOY ## a bola do aviso de beira
## Checks.
var throws := 0
var toy_hits := 0
var bank_hits := 0
var milks := 0
var rolls := 0
var knocks := 0

var _c: Dictionary = {}
var _dmg_k := 1.0
var _t := 6.0
var _roll_t := 0.0
var _roll_s := 5.0
var _roll_dmg := 10.0
var _hits := 5
var _calm := PackedFloat32Array()
var _rage := false
var _stopped := false
var _boss_cd := 0.0
var _body: Node2D ## o corpo escondido no Rolamento
var _brain: GymMon
var _tick := 0
var _hud: GoldenrodHud
var _glow := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _posts := PackedVector4Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	_c = cfg
	_dmg_k = dmg_k
	_t = float(cfg["first"])
	_calm = PackedFloat32Array(cfg["calm"])
	for p: Array in cfg["pillars"]:
		post_at.append(a.center + Vector2((float(p[0]) + 0.5) * 32.0, (float(p[1]) + 0.5) * 32.0))
	post_rest.resize(post_at.size())
	_posts.resize(post_at.size())
	marks = GoldenrodMarks.new()
	a.add_child(marks)
	for k in TOYS:
		toys.append(_ball(GoldenrodBall.TOY, PackedFloat32Array(cfg["toy"]["speeds"])))
	cow = _ball(GoldenrodBall.COW, PackedFloat32Array(cfg["roll"]["speeds"]))
	art = GoldenrodArenaArt.new()
	a.add_child(art)
	art.begin(self, a)
	_hud = GoldenrodHud.new()
	_hud.name = "GoldenrodHud"
	add_child(_hud)
	_hud.setup(self)
	_paint()


func _ball(kind: int, speeds: PackedFloat32Array) -> GoldenrodBall:
	var b := GoldenrodBall.new()
	arena.add_child(b)
	b.setup(kind, arena.center, speeds)
	b.z_as_relative = false
	b.gone = true
	b.path.mid = arena.center
	b.path.round_r = arena.radius - ArenaGrid.RING
	for p in post_at:
		b.path.add(Rect2(p - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0))
	marks.balls.append(b)
	return b


func playing() -> bool:
	return not _stopped and _battle() != null


func set_rage(on: bool) -> void:
	_rage = on


func stop() -> void:
	_stopped = true
	_clear()
	_paint()


## O Pokémon em campo e o cérebro dele, só durante a luta (nem cartão, nem troca).
func _battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight") if is_inside_tree() else null
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func _clear() -> void:
	for b in toys:
		_put_away(b)
	_unroll()
	phase = 0


func _put_away(b: GoldenrodBall) -> void:
	b.rest(0.0, 0.0)
	b.gone = true


func _physics_process(delta: float) -> void:
	for i in post_rest.size():
		post_rest[i] = maxf(0.0, post_rest[i] - delta)
	if _stopped:
		return
	var battle := _battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if battle == null or player == null or bool(player.get("down")):
		_clear()
		_paint()
		return
	_tick += 1
	_boss_cd = maxf(0.0, _boss_cd - delta)
	var p := player.global_position
	_t -= delta
	if _t <= 0.0 and cow.state == GoldenrodBall.REST:
		_throw(p)
	for b in toys:
		_toy_tick(b, delta, player, battle)
	_cow_tick(delta, player)
	_watch(p)
	_paint()


# ---------------------------------------------------------------- bola de corda

## Entra pela beira, do lado mais longe do jogador (na fúria, a segunda vem de outro).
func _throw(p: Vector2) -> void:
	_t = Rng.elite.randf_range(_calm[0], _calm[1]) * (float(_c["rage_calm_k"]) if _rage else 1.0)
	throws += 1
	var away := (arena.center - p).angle() if p.distance_squared_to(arena.center) > 3600.0 else Rng.elite.randf() * TAU
	var side := 1.0 if Rng.elite.randf() < 0.5 else -1.0
	for k in (TOYS if _rage else 1):
		var b := toys[k]
		if b.state != GoldenrodBall.REST:
			continue
		var ang := away + side * (Rng.elite.randf_range(0.25, 0.8) - k * 1.5)
		b.position = b.path.nudge(arena.center + Vector2.from_angle(ang) * (b.path.round_r - b.path.ball - 1.0))
		b.gone = false
		b.locked = false
		b.t = float(_c["toy"]["warn_s"])
		b.aim(p)
		Sfx.at(Sfx.BALL, b.position)


func _toy_tick(b: GoldenrodBall, delta: float, player: Node2D, battle: Node) -> void:
	if b.state == GoldenrodBall.REST:
		return
	var p := player.global_position
	if b.state == GoldenrodBall.AIM:
		b.t -= delta
		if b.t > float(_c["toy"]["lock_s"]):
			b.aim(p)
		else:
			b.locked = true
		if b.t <= 0.0:
			b.launch()
			Sfx.at(Sfx.LAND, b.position)
		return
	var hit := b.step(delta)
	_trail(b, hit)
	if b.hurt_cd <= 0.0 and _meets(b, p, PLAYER_R):
		b.hurt_cd = float(_c["hurt_s"])
		player.call("hurt", float(_c["toy"]["dmg"]) * _dmg_k, "Bola de corda", Stats.PHYSICAL)
	if cow.state == GoldenrodBall.ROLL:
		if _meets(b, cow.position, cow.path.ball): # as duas se encontram, como na virada do mapa
			_pop(b)
			_end_roll(float(_c["toy"]["bank_s"]))
			bank_hits += 1
			return
	elif cow.state == GoldenrodBall.REST:
		var body := battle.get("body") as Node2D
		if body.visible and _meets(b, body.global_position, float(body.get("radius"))):
			_knock(b, battle.get("brain") as GymMon)
			return
	if b.level >= int(_c["toy"]["hits"]):
		_pop(b)


func _meets(b: GoldenrodBall, at: Vector2, r: float) -> bool:
	var lim := b.path.ball + r
	return b.position.distance_squared_to(at) < lim * lim


## A bola pegou o Pokémon: Exposto, mais tempo se veio de tabela. O leite que ela interrompe não cura.
func _knock(b: GoldenrodBall, brain: GymMon) -> void:
	var banked := b.level > 0
	var drinking := brain.op == GymMon.OP_CHANNEL
	if _boss_cd <= 0.0 and brain.stagger(float(_c["toy"]["bank_s" if banked else "direct_s"])):
		_boss_cd = float(_c["again_s"])
		toy_hits += 1
		bank_hits += int(banked)
		milks += int(drinking)
		Cam.kick_in(get_tree(), 4.0 if banked else 2.5)
		if banked:
			Parts.burst(get_tree(), Parts.SPARK, b.position, 16, 300.0, 0.0, TAU, Color("ffde5c"), 3.0, 0.5)
	_pop(b)


## A corda acaba: a bola estoura em pano e molas.
func _pop(b: GoldenrodBall) -> void:
	Sfx.at(Sfx.BREAK, b.position)
	Parts.burst(get_tree(), Parts.DEBRIS, b.position, 14, 240.0, -PI * 0.5, TAU, Color("66e6f2"), 5.0, 0.7, b.position.y + 20.0)
	Parts.burst(get_tree(), Parts.DUST, b.position, 8, 130.0, -PI * 0.5, TAU, DUST, 7.0, 0.5)
	marks.skid(b.position, b.dir, true)
	_put_away(b)


# ---------------------------------------------------------------- Rolamento

func cast_move(mv: Gyms.Move, body: Node2D, tele: float, dmg: float, _ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var battle := _battle()
	if battle == null or player == null or cow.state != GoldenrodBall.REST:
		return -1.0
	_body = body
	_brain = battle.get("brain") as GymMon
	_roll_s = mv.act
	_roll_dmg = dmg
	_hits = int(_c["roll"]["rage_hits" if _rage else "hits"])
	cow.speeds = PackedFloat32Array(_c["roll"]["rage_speeds" if _rage else "speeds"])
	cow.position = cow.path.nudge(body.global_position)
	cow.gone = false
	cow.locked = false
	cow.t = tele
	cow.aim(player.global_position)
	_brain._hide(true)
	rolls += 1
	Sfx.at(Sfx.SHAKE, cow.position)
	return tele + mv.act + 0.2


func _cow_tick(delta: float, player: Node2D) -> void:
	if cow.state == GoldenrodBall.REST:
		return
	if not is_instance_valid(_body):
		_unroll()
		return
	var p := player.global_position
	if cow.state == GoldenrodBall.AIM:
		cow.t -= delta
		if cow.t > float(_c["roll"]["lock_s"]):
			cow.aim(p)
		elif not cow.locked:
			cow.locked = true
			Sfx.at(Sfx.BALL, cow.position)
		if cow.t <= 0.0:
			_roll_t = 0.0
			cow.launch()
			Sfx.at(Sfx.LAND, cow.position)
		_body.global_position = cow.position
		return
	_roll_t += delta
	var before := cow.level
	var hit := cow.step(delta)
	_body.global_position = cow.position
	_trail(cow, hit)
	if cow.hurt_cd <= 0.0 and _meets(cow, p, PLAYER_R):
		cow.hurt_cd = float(_c["hurt_s"])
		player.call("hurt", _roll_dmg * (1.0 + float(_c["roll"]["dmg_grow"]) * before), "Miltank rolando", Stats.PHYSICAL)
	if hit and cow.last_hit >= 0 and post_rest[cow.last_hit] <= 0.0:
		var i := cow.last_hit
		post_rest[i] = float(_c["rest_s"])
		knocks += 1
		Sfx.at(Sfx.BREAK, post_at[i])
		Cam.kick_in(get_tree(), 5.0)
		Parts.burst(get_tree(), Parts.DEBRIS, post_at[i] - Vector2(0, 40), 22, 260.0, -PI * 0.5, 2.8, Color("bfe6ff"), 5.0, 0.8, post_at[i].y + 34.0)
		_end_roll(float(_c["knock_s"]))
	elif cow.level >= _hits or _roll_t >= _roll_s:
		_end_roll(float(_c["roll"]["tired_s"]))


## Ela se desenrola, tonta por `secs`.
func _end_roll(secs: float) -> void:
	var brain := _brain
	_unroll()
	if brain != null:
		brain.stagger(secs)


func _unroll() -> void:
	if cow.state != GoldenrodBall.REST and is_instance_valid(_body) and is_instance_valid(_brain):
		_brain._hide(false)
		# Fora do pilar: a bola cabe mais perto dele que o corpo em pé.
		var map := get_tree().get_first_node_in_group("clearing_map")
		if map != null:
			_body.global_position = map.call("push_out", cow.position, float(_body.get("radius")))
	_put_away(cow)
	_body = null
	_brain = null


# ---------------------------------------------------------------- comum

func _trail(b: GoldenrodBall, hit: bool) -> void:
	if _tick % 4 == 0:
		marks.skid(b.position, b.dir)
		Parts.burst(get_tree(), Parts.DUST, b.position + Vector2(0, 14) - b.dir * 20.0, 2, 70.0, (-b.dir).angle(), 1.1, DUST, 5.0, 0.45)
	if not hit:
		return
	marks.skid(b.position, b.dir, true)
	Sfx.at(Sfx.LAND, b.position)
	Cam.kick_in(get_tree(), 1.5 + b.level * 0.4)
	Parts.burst(get_tree(), Parts.SPARK, b.position, 8, 230.0, b.dir.angle(), 2.0, Color("ffde5c"), 2.0, 0.35)


## Bola fora da tela que mira ou rola: o aviso de beira aponta para ela.
func _watch(p: Vector2) -> void:
	phase = 0
	for b in marks.balls:
		if b.state != GoldenrodBall.REST and (absf(b.position.x - p.x) > 600.0 or absf(b.position.y - p.y) > 330.0):
			phase = GoldenrodRoll.WARN
			dir = (b.position - p).normalized()
			kind = b.kind


func _paint() -> void:
	for i in marks.balls.size():
		var b := marks.balls[i]
		_glow[i] = Vector4(b.position.x, b.position.y, 34.0 + b.level * 4.0, 0.5 if b.state == GoldenrodBall.AIM else 1.0) if b.state != GoldenrodBall.REST else Vector4.ZERO
	for i in post_at.size():
		_posts[i] = Vector4(post_at[i].x, post_at[i].y, 0.0 if post_rest[i] > 0.0 else 1.0, 0.0)
	var mat := arena.floor_material()
	mat.set_shader_parameter("gold_ball", _glow)
	mat.set_shader_parameter("gold_post", _posts)
