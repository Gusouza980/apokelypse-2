extends Node

## Arena do Pryce, final do Ginásio de Mahogany (plano docs/plans/2026-12-24-johto.md, J11; números em data/legend_finales.json
## `arenas.mahogany`). O pátio da casa de inverno, com quatro braseiros. A regra do mapa volta: quem para gela, e o estouro da casca
## perto de um Pokémon o congela, Exposto. Em volta de um braseiro aceso o gelo do pátio está fino: a investida do Piloswine e a do
## Mamoswine que passam ali afundam. O pelo do Mamoswine ignora o estouro em piso seco; afundado, ele fica preso no gelo, e a janela é
## a mais longa da luta. Todos os golpes são daqui (`cast: "arena"`), em arrays: pontos que caem ou brotam, coisas que voam ou rolam,
## investidas do corpo e o floco. O desenho é do MahoganyMoves e do MahoganyFrost.

enum { NONE, ICICLES, HORN, SNOWBALL, KISSES, FANS, FLAKE, TUSKS, FUR, CHARGE, MAMMOTH, AVALANCHE, BOULDER, CROWN }
const IDS: Array[String] = ["", "icicle-rain", "horn-slide", "snowball", "sweet-kiss", "fan-dance", "giant-flake", "ground-tusks", "fur-shake",
	"pilo-charge", "mammoth-charge", "avalanche", "ice-boulder", "stalagmite-crown"]
enum { ICICLE, TUSK, SPIKE, BLOCK } ## pontos
enum { BALL, KISS, FAN, CLUMP, MOUND, SHARD } ## o que voa ou rola
const PLAYER_R := 12.0
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SNOW := Color("e4eef6")
const ICE := Color("a4e0ea")
const POOL_R := MahoganyLayout.WARM_R
const MOUND_HALF := Vector2(50, 28) ## metade do rolo da avalanche que fere, como no desenho
const FLAKE_TWIGS: Array[float] = [88.0, 132.0] ## px do meio aos galhos do floco; eles vão mais 30 px e abrem 34
const FLAKE_LEN := 190.0
const ACE := 473

var arena: GymArena
var shell := MahoganyShell.new()
var frost: MahoganyFrost
## Braseiros: meio (e da poça), s até reacender (0: aceso), gelo da poça, s com o jogador perto.
var pit := PackedVector2Array()
var out := PackedFloat32Array()
var ice := PackedFloat32Array()
var sunk := 0.0 ## s que o corpo segue afundado
var sunk_at := Vector2.ZERO
var locked := false ## afundado e já preso pelo estouro
var iced := 0.0 ## s do bloco de gelo em volta do corpo Exposto
var again := 0.0 ## s até o estouro valer de novo
var shrug := 0.0 ## s do aviso de que o pelo aguentou
## Golpe em curso.
var what := NONE
var t := 0.0
var tele := 1.0
var act := 1.0
var beat := 0.0
var at := Vector2.ZERO
var spot := PackedVector2Array()
var spot_t := PackedFloat32Array() ## instante em que fere
var spot_r := PackedFloat32Array()
var spot_kind := PackedByteArray()
var spot_done := PackedByteArray()
var shot := PackedVector2Array()
var shot_v := PackedVector2Array()
var shot_t := PackedFloat32Array() ## instante em que sai
var shot_r := PackedFloat32Array()
var shot_kind := PackedByteArray()
var shot_run := PackedFloat32Array() ## px que faltam
var shot_len := PackedFloat32Array()
var dash_from := Vector2.ZERO
var dash_dir := Vector2.RIGHT
var dash_len := 0.0
var dash_free := 0.0 ## px até a beira ou o primeiro braseiro
var dash_t := 0.0
var dash_s := 0.3
var dash_left := 0
var width := 40.0
var ball_r := Vector2(18, 54) ## raio da bola de neve ao sair e no fim
## Checks.
var hits := 0
var stuns := 0
var sinks := 0
var locks := 0
var shrugs := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _touch := PackedFloat32Array()
var _posts: Array[ArenaBlock] = []
var _stopped := false
var _hud: MahoganyHud
var _art: MahoganyMoves
var _lamps := PackedVector4Array()
var _count := 8
var _spin := 0.0
var _shape := -1


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	casts.resize(IDS.size())
	shell.setup(cfg["shell"])
	for p: Array in cfg["pillars"]:
		pit.append(a.center + Vector2(float(p[0]) + 1.0, float(p[1]) + 1.0) * 32.0)
	var n := pit.size()
	out.resize(n)
	ice.resize(n)
	_touch.resize(n)
	_lamps.resize(n)
	for p in pit:
		for b in a.blocks:
			if b.style == "mahoganypost" and b.position.distance_squared_to(p + Vector2(0, 32)) < 40.0 * 40.0 and not _posts.has(b):
				_posts.append(b)
				break
	var mat := a.floor_material()
	mat.set_shader_parameter("art", preload("res://assets/arena/mahogany/crest.png"))
	mat.set_shader_parameter("maho_house", MahoganyArt.HOUSE)
	_art = MahoganyMoves.new()
	a.add_child(_art)
	_art.setup(self, a)
	_hud = MahoganyHud.new()
	_hud.name = "MahoganyHud"
	add_child(_hud)
	_hud.setup(self)
	_paint()
	_build.call_deferred()


func _build() -> void:
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if world == null:
		return
	frost = MahoganyFrost.new()
	frost.name = "MahoganyArenaFrost"
	var feet := PackedVector2Array()
	for b in _posts:
		feet.append(b.position)
	frost.burst_r[2] = float(_c["burst"]["r"][0])
	frost.burst_r[3] = float(_c["burst"]["r"][1])
	add_child(frost)
	frost.setup(shell, feet, 66.0, world)


func set_rage(_on: bool) -> void:
	pass


func stop() -> void:
	_stopped = true
	shell.drop()
	clear_attack()
	if frost != null:
		frost.on = false


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


func _ace(b: Node) -> bool:
	return b != null and int(b.get("index")) == 3


## Quadro do painel: o que fazer agora.
func tip() -> String:
	if sunk > 0.0 and not locked:
		return "ELE AFUNDOU!|estoure a casca ali para prendê-lo"
	if shrug > 0.0:
		return "O PELO AGUENTOU O GELO|atraia a investida para um braseiro aceso"
	if _ace(battle()) and sinks == 0:
		return "FIQUE ATRÁS DE UM BRASEIRO ACESO|o gelo fino cede sob a investida"
	return ""


func _physics_process(delta: float) -> void:
	SiteBoon.tick(delta)
	if _stopped or frost == null:
		return
	var b := battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")):
		shell.drop()
		clear_attack()
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	again = maxf(0.0, again - delta)
	sunk = maxf(0.0, sunk - delta)
	iced = maxf(0.0, iced - delta)
	shrug = maxf(0.0, shrug - delta)
	if _shape != int(player.get("species")):
		_shape = int(player.get("species"))
		shell.tough = MahoganyShell.is_tough(player)
	var warm := _tend(delta, player.global_position)
	if b == null:
		shell.drop()
		clear_attack()
		_paint()
		return
	shell.tick(delta, player, warm, false)
	var body := b.get("body") as Node2D
	_shell_event(player, body, b)
	if is_instance_valid(body) and sunk > 0.0:
		body.global_position = sunk_at
	if what != NONE and is_instance_valid(body):
		t += delta
		_attack_tick(delta, player, body, b)
	_paint()


# ---------------------------------------------------------------- frio, braseiros e gelo fino

func _tend(delta: float, p: Vector2) -> bool:
	var warm := false
	for i in pit.size():
		ice[i] = maxf(0.0, ice[i] - delta / 3.0)
		var near := pit[i].distance_squared_to(p) < POOL_R * POOL_R
		if out[i] > 0.0:
			out[i] -= delta
			_touch[i] = _touch[i] + delta if near and ice[i] <= 0.0 and sunk <= 0.0 else 0.0
			if _touch[i] >= float(_c["touch_s"]) or out[i] <= 0.0:
				light(i)
		elif near:
			warm = true
	return warm


func light(i: int) -> void:
	out[i] = 0.0
	ice[i] = 0.0
	_touch[i] = 0.0
	Sfx.at(Sfx.SELECT, pit[i])
	if i < _posts.size():
		_posts[i].set_frame(0)
		Parts.burst(get_tree(), Parts.SPARK, _posts[i].position - Vector2(0, 74), 8, 110.0, -PI * 0.5, 2.0, Color("ffc04c"), 2.0, 0.4)


func put_out(i: int) -> void:
	out[i] = float(_c["relight_s"])
	_touch[i] = 0.0
	if i < _posts.size():
		_posts[i].set_frame(1)
		Parts.burst(get_tree(), Parts.DUST, _posts[i].position - Vector2(0, 74), 8, 70.0, -PI * 0.5, 1.4, SNOW, 9.0, 0.9)


func _shell_event(player: Node2D, body: Node2D, b: Node) -> void:
	var p := player.global_position
	match shell.event:
		MahoganyShell.GROW:
			if shell.stage >= 2:
				Sfx.ui(Sfx.TEMPLE_CREAK if shell.stage == 3 else Sfx.SELECT)
		MahoganyShell.SHED:
			shatter(p, shell.shed, body, b)
		MahoganyShell.FROZEN:
			Sfx.ui(Sfx.BREAK)
			Cam.kick_in(get_tree(), 5.0)
		MahoganyShell.THAW:
			Sfx.ui(Sfx.BREAK)
			frost.burst(p, 60.0)
			player.call("grace", 0.8)


## O estouro da casca. Alcança o corpo direto ou pela poça de um braseiro que ele toca.
func shatter(p: Vector2, stage: int, body: Node2D, b: Node) -> void:
	var r := frost.radius_of(stage)
	frost.burst(p, r)
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 3.0 if stage == 2 else 6.0)
	Parts.burst(get_tree(), Parts.DUST, p, 14, r * 1.6, -PI * 0.5, TAU, SNOW, 8.0, 0.5)
	var o := body.global_position
	var room := float(body.get("radius"))
	var hit := p.distance_to(o) < r + room
	for i in pit.size():
		if out[i] <= 0.0 and pit[i].distance_squared_to(p) < pow(r + float(_c["reach"]), 2.0):
			hit = hit or pit[i].distance_to(o) < POOL_R + room * 0.5
			ice[i] = 1.0
			put_out(i)
			frost.burst(pit[i], POOL_R)
	if hit:
		freeze(stage, body, b)


## O gelo pega o Pokémon: Exposto. O Mamoswine só se estiver afundado, e aí por muito mais tempo.
func freeze(stage: int, body: Node2D, b: Node) -> void:
	var c: Dictionary = _c["burst"]
	if sunk > 0.0:
		if locked:
			return
		locked = true
		locks += 1
		_harm(body, float(c["lock_k"]))
		_expose(b, float(c["lock_s"]))
		sunk = float(c["lock_s"])
		return
	if _ace(b):
		shrug = 2.6
		shrugs += 1
		Parts.burst(get_tree(), Parts.DUST, body.global_position - Vector2(0, 24), 10, 150.0, -PI * 0.5, 2.6, SNOW, 6.0, 0.5)
		return
	if again > 0.0:
		return
	again = float(c["again_s"])
	stuns += 1
	_harm(body, float(c["boss_k"][stage - 2]))
	_expose(b, float(c["expose_s"][stage - 2]))


func _harm(body: Node2D, k: float) -> void:
	body.call("hurt_share", k, "Casca de gelo")


func _expose(b: Node, secs: float) -> void:
	clear_attack()
	var body := b.get("body") as Node2D
	if not is_instance_valid(body) or float(body.get("hp")) <= 0.0:
		return
	var brain := b.get("brain") as Node
	if bool(brain.call("exposed")): # já no chão: a janela nova vale por inteiro
		brain.call("halt")
	brain.call("stagger", secs)
	iced = secs


## O gelo fino cede sob a investida: ele afunda e o braseiro se apaga.
func sink(i: int, body: Node2D, b: Node) -> void:
	sinks += 1
	locked = false
	sunk = float(_c["burst"]["sink_s"])
	sunk_at = body.global_position
	put_out(i)
	Sfx.ui(Sfx.FLOOD)
	Cam.kick_in(get_tree(), 9.0)
	Parts.burst(get_tree(), Parts.DEBRIS, sunk_at, 22, 300.0, -PI * 0.5, 2.8, ICE, 6.0, 0.9, sunk_at.y + 10.0)
	Parts.burst(get_tree(), Parts.DUST, sunk_at, 14, 180.0, -PI * 0.5, TAU, SNOW, 9.0, 0.6)
	_expose(b, sunk)
	iced = 0.0


func _paint() -> void:
	for i in pit.size():
		var h := 0.0 if out[i] > 0.0 else 1.0
		if frost != null and i < frost.fires.size():
			frost.fires[i].heat = h
		_lamps[i] = Vector4(pit[i].x, pit[i].y, h, ice[i])
	arena.floor_material().set_shader_parameter("maho_pit", _lamps)


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if what != NONE or sunk > 0.0 or player == null:
		return -1.0
	var kind := IDS.find(mv.id)
	if kind <= NONE:
		return -1.0
	clear_attack()
	var rng := Rng.elite
	var p := player.global_position
	var o := body.global_position
	var to_p := (p - o).normalized() if p.distance_squared_to(o) > 4.0 else Vector2.DOWN
	var n := maxi(1, mv.n)
	_dmg = dmg
	_ty = ty
	_k_id = mv.name
	_count = n
	tele = tele_s
	beat = mv.beat
	act = mv.act
	width = mv.width
	match kind:
		ICICLES: # um no jogador, os outros em espiral em volta
			for k in n:
				var q := p if k == 0 else p + Vector2.from_angle(TAU * float(k) / float(n) * 2.0 + 0.7) * (92.0 + 26.0 * float(k % 4))
				_spot(_inside(q, 40.0), tele + beat * float(k), mv.r, ICICLE)
			act = beat * float(n - 1) + 0.3
		HORN, CHARGE, MAMMOTH:
			dash_left = n
			dash_len = mv.len
			dash_s = mv.len / mv.speed
			_aim_dash(o, to_p, tele)
			act = dash_s + (beat + dash_s) * float(n - 1)
		SNOWBALL: # rola no rumo do jogador e cresce; a segunda vem de lado
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			ball_r = Vector2(mv.r0, mv.r1)
			for w in mv.waves:
				_shot(o, to_p.rotated(side * mv.spread * float(w)) * mv.speed, tele + beat * float(w), mv.r0, BALL, mv.len)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		KISSES: # leques desencontrados
			for w in mv.waves:
				for k in n:
					var a := to_p.angle() + (float(k) - float(n - 1) * 0.5) * mv.spread + (mv.spread * 0.5 if w % 2 == 1 else 0.0)
					_shot(o + Vector2(0, -14), Vector2.from_angle(a) * mv.speed, tele + beat * float(w), mv.r, KISS, mv.len)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		FANS: # vão e voltam pela mesma pista
			for k in n:
				_shot(o + Vector2(0, -10), to_p.rotated((float(k) - float(n - 1) * 0.5) * mv.spread) * mv.speed, tele, mv.r, FAN, mv.len * 2.0)
			act = mv.len * 2.0 / mv.speed
		FLAKE:
			at = _inside(p, 60.0)
			_spin = 0.0
			act = 0.4 + beat * float(n - 1)
		TUSKS: # três fileiras que correm para o jogador
			for j in 3:
				var d := to_p.rotated((float(j) - 1.0) * mv.spread)
				for k in n:
					var q := o + d * (74.0 + 56.0 * float(k))
					if q.distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(q, 8.0):
						_spot(q, tele + beat * float(k), mv.r, TUSK)
			act = beat * float(n - 1) + 0.35
		FUR:
			for w in mv.waves:
				for k in n:
					var a := TAU * (float(k) + 0.5 * float(w % 2)) / float(n) + to_p.angle() + PI / float(n)
					_shot(o + Vector2(0, -16), Vector2.from_angle(a) * mv.speed, tele + beat * float(w), mv.r, CLUMP, mv.len)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		AVALANCHE: # do norte ao sul, em colunas, com dois vãos
			var gap_a := rng.randi_range(1, n / 2 - 2)
			var gap_b := rng.randi_range(n / 2 + 1, n - 3)
			for k in n:
				if k == gap_a or k == gap_a + 1 or k == gap_b or k == gap_b + 1:
					continue
				var x := (float(k) - float(n - 1) * 0.5) * mv.spread
				var half := sqrt(maxf(0.0, pow(arena.radius - 44.0, 2.0) - x * x))
				if half < 70.0:
					continue
				_shot(arena.center + Vector2(x, -half), Vector2(0, mv.speed), tele, 40.0, MOUND, half * 2.0)
			act = arena.radius * 2.0 / mv.speed
		BOULDER: # cai no jogador e se parte em lascas
			at = _inside(p, 70.0)
			_spot(at, tele, mv.r, BLOCK)
			for k in n:
				_shot(at + Vector2.from_angle(TAU * (float(k) + 0.5) / float(n)) * 30.0, Vector2.from_angle(TAU * (float(k) + 0.5) / float(n)) * mv.speed, tele + 0.05, 15.0, SHARD, mv.len)
			act = 0.1 + mv.len / mv.speed
		CROWN: # anéis que se abrem em volta do corpo, cada um com dois vãos girados
			var turn := to_p.angle()
			for w in mv.waves:
				var ring := mv.r0 + mv.gap * float(w)
				var m := int(TAU * ring / (mv.r * 2.1))
				turn += 0.9 if w % 2 == 0 else -1.3
				for k in m:
					var a := TAU * float(k) / float(m)
					if absf(angle_difference(a, turn)) < 62.0 / ring or absf(angle_difference(a, turn + PI)) < 62.0 / ring:
						continue
					var q := o + Vector2.from_angle(a) * ring
					if q.distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(q, 8.0):
						_spot(q, tele + beat * float(w), mv.r, SPIKE)
			act = beat * float(mv.waves - 1) + 0.5
	what = kind
	t = 0.0
	casts[kind] += 1
	Sfx.ui(Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	what = NONE
	t = 0.0
	spot.clear()
	spot_t.clear()
	spot_r.clear()
	spot_kind.clear()
	spot_done.clear()
	shot.clear()
	shot_v.clear()
	shot_t.clear()
	shot_r.clear()
	shot_kind.clear()
	shot_run.clear()
	shot_len.clear()
	dash_left = 0


func _spot(p: Vector2, when: float, r: float, kind: int) -> void:
	spot.append((p * 0.5).round() * 2.0)
	spot_t.append(when)
	spot_r.append(r)
	spot_kind.append(kind)
	spot_done.append(0)


func _shot(p: Vector2, v: Vector2, when: float, r: float, kind: int, run: float) -> void:
	shot.append(p)
	shot_v.append(v)
	shot_t.append(when)
	shot_r.append(r)
	shot_kind.append(kind)
	shot_run.append(run)
	shot_len.append(run)


func _aim_dash(o: Vector2, d: Vector2, when: float) -> void:
	dash_from = o
	dash_dir = d
	dash_t = when
	var free := 20.0
	while free < dash_len and (o + d * free).distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(o + d * free, 16.0):
		free += 12.0
	dash_free = free


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


func _attack_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	var p := player.global_position
	for i in spot.size():
		if spot_done[i] == 0 and t >= spot_t[i]:
			spot_done[i] = 1
			_land(i)
			if p.distance_squared_to(spot[i]) < pow(spot_r[i] + PLAYER_R * 0.6, 2.0):
				_hurt(player)
	for i in range(shot.size() - 1, -1, -1):
		if t < shot_t[i]:
			continue
		var step := shot_v[i] * delta
		var was_out := shot_run[i] > shot_len[i] * 0.5
		shot[i] += step
		shot_run[i] -= step.length()
		if shot_kind[i] == FAN and was_out and (shot_run[i] <= shot_len[i] * 0.5 or ArenaGrid.blocks(shot[i], 10.0)):
			shot_v[i] = -shot_v[i] # volta à mão da Jynx
			shot_run[i] = minf(shot_run[i], shot_len[i] - shot_run[i])
		if shot_kind[i] == BALL:
			shot_r[i] = lerpf(ball_r.x, ball_r.y, 1.0 - shot_run[i] / shot_len[i])
		if shot_kind[i] == MOUND:
			if absf(p.x - shot[i].x) < MOUND_HALF.x + PLAYER_R * 0.3 and absf(p.y - shot[i].y) < MOUND_HALF.y + PLAYER_R * 0.3:
				_hurt(player)
		elif p.distance_squared_to(shot[i]) < pow(shot_r[i] + PLAYER_R * 0.6, 2.0):
			_hurt(player)
		if shot_run[i] <= 0.0 or (shot_kind[i] != FAN and ArenaGrid.blocks(shot[i], 10.0)):
			_break_shot(i)
	match what:
		HORN, CHARGE, MAMMOTH:
			_dash_tick(player, body, b)
		FLAKE:
			_flake_tick(player)
	if what != NONE and t >= tele + act:
		clear_attack()


func _land(i: int) -> void:
	var o := spot[i]
	if spot_kind[i] == TUSK or spot_kind[i] == SPIKE:
		if i % 4 == 0:
			Sfx.at(Sfx.SHAKE, o)
			Cam.kick_in(get_tree(), 2.0)
		Parts.burst(get_tree(), Parts.DEBRIS, o, 3, 130.0, -PI * 0.5, 1.6, SNOW if spot_kind[i] == TUSK else ICE, 3.0, 0.4, o.y + 4.0)
		return
	var big := spot_kind[i] == BLOCK
	Sfx.at(Sfx.BREAK if big else Sfx.LAND, o)
	Cam.kick_in(get_tree(), 7.0 if big else 2.0)
	Parts.burst(get_tree(), Parts.DUST, o, 14 if big else 6, 150.0, -PI * 0.5, TAU, SNOW, 8.0, 0.5)
	Parts.burst(get_tree(), Parts.DEBRIS, o, 16 if big else 5, 220.0, -PI * 0.5, 2.6, ICE, 5.0, 0.6, o.y + 6.0)


func _break_shot(i: int) -> void:
	var soft := shot_kind[i] in [BALL, CLUMP, MOUND]
	if shot_kind[i] == BALL:
		Sfx.at(Sfx.LAND, shot[i])
	if shot_kind[i] != FAN:
		Parts.burst(get_tree(), Parts.DUST if soft else Parts.SPARK, shot[i], 8 if shot_kind[i] == BALL else 4, 130.0, -PI * 0.5, TAU, SNOW if soft else ICE, 7.0 if soft else 2.0, 0.4)
	shot.remove_at(i)
	shot_v.remove_at(i)
	shot_t.remove_at(i)
	shot_r.remove_at(i)
	shot_kind.remove_at(i)
	shot_run.remove_at(i)
	shot_len.remove_at(i)


## Investidas: avisa, corre, e se faltam corridas mira de novo. Os dois peludos afundam no gelo fino de um braseiro aceso.
func _dash_tick(player: Node2D, body: Node2D, b: Node) -> void:
	if dash_left <= 0:
		return
	if t < dash_t:
		body.global_position = dash_from
		return
	var u := minf(1.0, (t - dash_t) / dash_s)
	var ran := minf(dash_free, dash_len * u)
	var was := body.global_position
	body.global_position = dash_from + dash_dir * ran
	var room := width * 0.5 + PLAYER_R * 0.6
	if Geometry2D.get_closest_point_to_segment(player.global_position, was, body.global_position).distance_squared_to(player.global_position) < room * room:
		_hurt(player)
	if what != HORN:
		for i in pit.size():
			if out[i] <= 0.0 and Geometry2D.get_closest_point_to_segment(pit[i], was, body.global_position).distance_squared_to(pit[i]) < pow(float(_c["thin_r"]), 2.0):
				sink(i, body, b)
				return
	if u >= 1.0 or ran >= dash_free:
		dash_left -= 1
		if dash_left > 0:
			var d := (player.global_position - body.global_position).normalized()
			_aim_dash(body.global_position, d if d != Vector2.ZERO else dash_dir, t + beat)


# --- floco gigante

## Giro em curso (0, 1...) do floco: cada um avisa e depois se forma.
func flake_at() -> int:
	return clampi(int(maxf(0.0, t - tele + 0.001) / maxf(beat, 0.01)), 0, _count - 1) if t >= tele else 0


## O floco está formado (fere)?
func flake_on() -> bool:
	return what == FLAKE and t >= tele and t - tele - beat * float(flake_at()) < 0.34


func _flake_tick(player: Node2D) -> void:
	var k := flake_at()
	if t >= tele and spot_done.size() <= k:
		spot_done.append(1)
		Sfx.ui(Sfx.BREAK)
		Cam.kick_in(get_tree(), 4.0)
	_spin = PI / 6.0 * float(k % 2)
	if flake_on() and on_flake(player.global_position, _spin):
		_hurt(player)


## Em cima de um braço, de um galho ou do miolo do floco?
func on_flake(p: Vector2, spin: float) -> bool:
	var off := p - at
	var r := off.length()
	if r < 34.0:
		return true
	if r > FLAKE_LEN + 8.0:
		return false
	var a := fposmod(off.angle() - spin + PI / 6.0, PI / 3.0) - PI / 6.0
	var q := Vector2(cos(a), absf(sin(a))) * r
	if q.y < 10.0 + PLAYER_R * 0.5:
		return true
	for u: float in FLAKE_TWIGS:
		if Geometry2D.get_closest_point_to_segment(q, Vector2(u, 0), Vector2(u + 30.0, 34)).distance_squared_to(q) < pow(8.0 + PLAYER_R * 0.5, 2.0):
			return true
	return false


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.6
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)
