extends Node

## Arena do Bugsy, final do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4; números em data/legend_finales.json
## `arenas.azalea`). A rotunda da estufa: quatro teias entre oito postes e um tronco caído ao norte. A regra do mapa volta: o
## jogador estica a teia (AzaleaSling) e se arremessa no Pokémon dele, que fica Exposto. Investida que cruza uma teia também
## acaba nela. O Scizor corta as teias; quando só resta uma, o arremesso dela o crava no tronco, o Exposto é longo e as teias
## voltam. Todos os golpes são daqui (`cast: "arena"`), em poucas formas guardadas em arrays: pontos que caem ou brotam, coisas
## que voam, investidas do corpo, e as quatro formas únicas (mandíbula, teia, X e dança). O desenho é do AzaleaMoves.

enum { NONE, FISTS, STARS, SWOOP, JAW, LOGS, CHARGE, ORB, STINGERS, LEGS, PUNCH, CROSS, CUT, DANCE }
const IDS: Array[String] = ["", "comet-fists", "swift", "ledian-swoop", "guillotine", "log-throw", "pinsir-charge", "orb-web",
	"stingers", "spider-leap", "bullet-punch", "x-scissor", "web-cut", "blade-dance"]
enum { FIST, STINGER, LEG } ## pontos
enum { STAR, LOG, BLADE } ## o que voa
const PLAYER_R := 12.0
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SILK := Color("e6eef2")
## A teia do Ariados: 8 raios e dois anéis (px de mundo do meio ao meio do fio), como em assets/arena/azalea/orb.png.
const ORB_R := 224.0
const ORB_RINGS := [112.0, 200.0]
const ORB_THREAD := 9.0
## A mandíbula: meia largura e meia altura do que os dois chifres varrem ao fechar.
const JAW_HALF := Vector2(92, 74)
const CROSS_HALF := 190.0
const CROSS_W := 26.0

var arena: GymArena
var sling := AzaleaSling.new()
var marks: AzaleaMarks
## Golpe em curso.
var what := NONE
var t := 0.0
var tele := 1.0
var act := 1.0
var beat := 0.0
var at := Vector2.ZERO ## meio da forma única
var spot := PackedVector2Array()
var spot_t := PackedFloat32Array() ## instante em que fere
var spot_r := PackedFloat32Array()
var spot_kind := PackedByteArray()
var spot_done := PackedByteArray()
var spot_a := PackedFloat32Array() ## giro do desenho
var shot := PackedVector2Array()
var shot_v := PackedVector2Array()
var shot_t := PackedFloat32Array() ## instante em que sai
var shot_r := PackedFloat32Array()
var shot_kind := PackedByteArray()
var shot_run := PackedFloat32Array() ## px que faltam
var dash_from := Vector2.ZERO
var dash_dir := Vector2.RIGHT
var dash_len := 0.0
var dash_t := 0.0 ## instante em que a corrida em curso sai
var dash_s := 0.3
var dash_left := 0
var width := 40.0
var blades := 0
var blade_r := 0.0
var blade_a := 0.0
## Corpo lançado pela teia: de, para, instante.
var toss := 0.0
var toss_len := 0.45
var _toss_from := Vector2.ZERO
var _toss_to := Vector2.ZERO
var _toss_trunk := false
var _ride_from := Vector2.ZERO ## o jogador vai junto até o tronco: a janela longa começa com ele do lado
var again := 0.0 ## s até o arremesso valer de novo
var wrapped := 0.0 ## s de seda em volta do corpo Exposto
var post_blocks: Array[ArenaBlock] = []
var trunk: ArenaBlock
var trunk_t := 0.0
## Checks.
var hits := 0
var smashes := 0
var trunk_hits := 0
var tangles := 0
var cuts := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _regrow := 0.0
var _rage := false
var _stopped := false
var _hud: AzaleaHud
var _views: Array[AzaleaWebView] = []
var _art: AzaleaMoves
var _cut_web := -1
var _spin := 1.0


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	casts.resize(IDS.size())
	sling.setup(cfg["sling"])
	var posts := PackedVector2Array()
	for p: Array in cfg["pillars"]:
		posts.append(a.center + Vector2(float(p[0]) + 1.0, float(p[1]) + 1.0) * 32.0 - Vector2(16, 0))
	for w in posts.size() / 2:
		sling.add(posts[w * 2], posts[w * 2 + 1])
	for p in posts:
		for b in a.blocks:
			if b.style == "azaleapost" and b.position.distance_squared_to(p + Vector2(0, 16)) < 40.0 * 40.0 and not post_blocks.has(b):
				post_blocks.append(b)
				break
	for b in a.blocks:
		if b.style == "azaleatrunk":
			trunk = b
	a.floor_material().set_shader_parameter("art", preload("res://assets/arena/azalea/crest.png"))
	marks = AzaleaMarks.new()
	a.add_child(marks)
	marks.setup(self)
	_art = AzaleaMoves.new()
	a.add_child(_art)
	_art.setup(self, a)
	_hud = AzaleaHud.new()
	_hud.name = "AzaleaHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if world == null:
		return
	for w in sling.size():
		var v := AzaleaWebView.new()
		world.add_child(v)
		v.setup(sling, w)
		_views.append(v)


func _exit_tree() -> void:
	for v in _views:
		if is_instance_valid(v):
			v.queue_free()


func set_rage(on: bool) -> void:
	_rage = on


func stop() -> void:
	_stopped = true
	sling.drop()
	clear_attack()


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


## Teias inteiras.
func whole() -> int:
	var n := 0
	for w in sling.size():
		n += 1 - sling.cut[w]
	return n


## Aviso do painel: a última teia crava o Scizor no tronco.
func tip() -> String:
	return "SÓ RESTA UMA TEIA|arremesse-se dela no Scizor" if whole() == 1 else ""


func _physics_process(delta: float) -> void:
	SiteBoon.tick(delta)
	if _stopped:
		return
	var b := battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")):
		sling.drop()
		clear_attack()
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	again = maxf(0.0, again - delta)
	wrapped = maxf(0.0, wrapped - delta)
	trunk_t = maxf(0.0, trunk_t - delta)
	if trunk != null:
		trunk.set_frame(1 if trunk_t > 0.0 else 0)
	sling.lure = (b.get("body") as Node2D).global_position if b != null and again <= 0.0 else Vector2.INF
	sling.tick(delta, player, get_tree().get_first_node_in_group("clearing_map"))
	_sling_event(player)
	if _regrow > 0.0:
		_regrow -= delta
		if _regrow <= 0.0:
			regrow()
	if b == null:
		clear_attack()
		toss = 0.0
		return
	var body := b.get("body") as Node2D
	if toss > 0.0:
		_toss_tick(delta, body, player)
	elif sling.flying or sling.event == AzaleaSling.LAND or sling.event == AzaleaSling.BUMP:
		var room := float(_c["smash"]["r"]) + float(body.get("radius"))
		if again <= 0.0 and player.global_position.distance_squared_to(body.global_position) < room * room:
			smash(player, body, b)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, body, b)


func _sling_event(player: Node2D) -> void:
	var p := player.global_position
	match sling.event:
		AzaleaSling.GRAB:
			Sfx.ui(Sfx.TEMPLE_CREAK)
		AzaleaSling.LAUNCH:
			Sfx.ui(Sfx.SURGE)
			Cam.kick_in(get_tree(), 3.5)
			Parts.burst(get_tree(), Parts.DUST, p, 10, 190.0, (-sling.fly_dir).angle(), 1.2, SILK, 7.0, 0.5)
		AzaleaSling.LAND, AzaleaSling.BUMP:
			Sfx.ui(Sfx.LAND)
			Parts.burst(get_tree(), Parts.DUST, p, 10, 150.0, -PI * 0.5, TAU, SILK, 7.0, 0.4)


# ---------------------------------------------------------------- o jogador vira o projétil

## Trombada: o golpe morre e o Pokémon é lançado no rumo do voo. Vindo da última teia, ele vai parar no tronco.
func smash(player: Node2D, body: Node2D, b: Node) -> void:
	var c: Dictionary = _c["smash"]
	var last := whole() == 1 and sling.cut[sling.fly_web] == 0
	var d := sling.fly_dir
	again = float(c["again_s"])
	smashes += 1
	sling.drop()
	sling.shake.fill(0.4)
	player.call("grace", 0.6)
	body.call("hurt", float(body.get("max_hp")) * float(c["boss_k"]), "Estilingue")
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 7.0)
	marks.burst_at(body.global_position, 120.0)
	Parts.burst(get_tree(), Parts.SPARK, body.global_position - Vector2(0, 20), 20, 320.0, d.angle(), 1.4, Color("ffe9a8"), 3.0, 0.5)
	if not is_instance_valid(body) or float(body.get("hp")) <= 0.0:
		return
	if last and trunk != null:
		trunk_hits += 1
		_ride_from = player.global_position
		_throw(body, trunk.position + Vector2(0, 26), true)
		expose(b, float(c["trunk_s"]))
		regrow()
	else:
		_throw(body, _inside(body.global_position + d * float(c["push"]), 50.0), false)
		expose(b, float(c["expose_s"]))


func _throw(body: Node2D, to: Vector2, into_trunk: bool) -> void:
	_toss_from = body.global_position
	_toss_to = to if into_trunk else ArenaGrid.nearest_free(to, 14.0)
	_toss_trunk = into_trunk
	toss = toss_len


func _toss_tick(delta: float, body: Node2D, player: Node2D) -> void:
	toss = maxf(0.0, toss - delta)
	var u := 1.0 - toss / toss_len
	body.global_position = _toss_from.lerp(_toss_to, u)
	if _toss_trunk:
		player.global_position = _ride_from.lerp(_toss_to + Vector2(0, 84), u)
		player.set("brace_t", maxf(float(player.get("brace_t")), delta * 1.5))
		player.call("grace", 0.4)
	if toss > 0.0:
		return
	Sfx.ui(Sfx.LAND)
	Cam.kick_in(get_tree(), 9.0 if _toss_trunk else 4.0)
	Parts.burst(get_tree(), Parts.DUST, _toss_to, 14, 180.0, -PI * 0.5, TAU, SILK, 9.0, 0.6)
	if _toss_trunk:
		trunk_t = 6.0
		trunk.jolt()
		Parts.burst(get_tree(), Parts.DEBRIS, _toss_to - Vector2(0, 30), 26, 330.0, -PI * 0.5, 2.8, Color("a06a3c"), 6.0, 0.9, _toss_to.y + 8.0)


func expose(b: Node, secs: float) -> void:
	clear_attack()
	(b.get("brain") as Node).call("stagger", secs)
	wrapped = secs


## As teias voltam a se esticar entre os postes.
func regrow() -> void:
	_regrow = 0.0
	for w in sling.size():
		if sling.cut[w] == 1:
			sling.cut[w] = 0
			sling.rest[w] = 1.0
	_posts()


func cut_web(w: int) -> void:
	if sling.cut[w] == 1 or whole() <= 1:
		return
	if sling.held == w:
		sling.drop()
	sling.cut[w] = 1
	cuts += 1
	_regrow = float(_c["regrow_s"])
	Sfx.at(Sfx.BREAK, sling.mid[w])
	Cam.kick_in(get_tree(), 4.0)
	Parts.burst(get_tree(), Parts.DUST, sling.mid[w], 16, 200.0, -PI * 0.5, TAU, SILK, 8.0, 0.6)
	_posts()


func _posts() -> void:
	for i in post_blocks.size():
		post_blocks[i].set_frame(sling.cut[i / 2])


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if what != NONE or toss > 0.0 or player == null:
		return -1.0
	var kind := IDS.find(mv.id)
	if kind <= NONE or (kind == CUT and (whole() <= 1 or toss > 0.0)):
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
	tele = tele_s
	beat = mv.beat
	act = mv.act
	width = mv.width
	_spin = 1.0 if rng.randf() < 0.5 else -1.0
	match kind:
		FISTS: # um no jogador, os outros em espiral em volta
			for k in n:
				var q := p if k == 0 else p + Vector2.from_angle(TAU * float(k) / float(n) * 2.0 + 0.7) * (90.0 + 26.0 * float(k % 4))
				_spot(_inside(q, 40.0), tele + beat * float(k), mv.r, FIST, 0.0)
			act = beat * float(n - 1) + 0.25
		STARS: # leques com um vão no meio
			for w in mv.waves:
				for k in n:
					var a := to_p.angle() + (float(k) - float(n - 1) * 0.5) * mv.spread + (mv.spread * 0.5 if w % 2 == 1 else 0.0)
					_shot(o + Vector2(0, -14), Vector2.from_angle(a) * mv.speed, tele + beat * float(w), mv.r, STAR, mv.len)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		SWOOP, CHARGE, PUNCH:
			dash_left = n
			dash_len = mv.len
			dash_s = mv.len / mv.speed
			_aim_dash(o, to_p, tele)
			act = dash_s + (beat + dash_s) * float(n - 1)
		JAW:
			at = _inside(p, 60.0)
			act = 0.35
		LOGS: # rolam para o sul ou para o norte, uma na linha do jogador
			var s := 1.0 if p.y >= o.y else -1.0
			for k in n:
				var x := p.x + (float(k) - float(n / 2)) * mv.spread
				var half := sqrt(maxf(0.0, pow(arena.radius - 60.0, 2.0) - pow(x - arena.center.x, 2.0)))
				if half < 80.0:
					continue
				var y := clampf(o.y, arena.center.y - half, arena.center.y + half)
				_shot(Vector2(x, y), Vector2(0, s * mv.speed), tele + beat * float((k * 2) % n), mv.r, LOG, absf(arena.center.y + s * half - y))
			act = beat * float(n - 1) + 1000.0 / mv.speed
		ORB:
			at = _inside(p + Vector2.from_angle(rng.randf() * TAU) * 60.0, 120.0)
		STINGERS:
			for j in 3:
				var d := to_p.rotated((float(j) - 1.0) * mv.spread)
				for k in n:
					var q := o + d * (70.0 + 50.0 * float(k))
					if q.distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(q, 8.0):
						_spot(q, tele + beat * float(k), mv.r, STINGER, 0.0)
			act = beat * float(n - 1) + 0.3
		LEGS: # o corpo cai no meio e as oito patas cravam em volta; depois, outras oito nos vãos
			at = _inside(p, 70.0)
			dash_from = o
			_spot(at, tele, 56.0, LEG, -1.0)
			for w in mv.waves:
				for k in 8:
					var a := TAU * (float(k) + 0.5 * float(w % 2)) / 8.0
					_spot(at + Vector2.from_angle(a) * (112.0 + 72.0 * float(w)), tele + 0.1 + beat * float(w), mv.r, LEG, a)
			act = 0.1 + beat * float(mv.waves - 1) + 0.3
		CROSS:
			at = _inside(p, 40.0)
			dash_left = n
			act = 0.3 + beat * float(n - 1)
		CUT:
			_cut_web = _pick_web(p)
			dash_from = o
			at = sling.mid[_cut_web]
			var nn := sling.normal(_cut_web)
			for s: float in [-1.0, 1.0]:
				for k in n:
					_shot(at, (nn * s).rotated((float(k) - float(n - 1) * 0.5) * mv.spread) * mv.speed, tele, mv.r, BLADE, mv.len)
			act = mv.len / mv.speed
		DANCE:
			at = o
			blades = n
			width = mv.r
			dash_len = mv.r1
			dash_s = mv.spin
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
	spot_a.clear()
	shot.clear()
	shot_v.clear()
	shot_t.clear()
	shot_r.clear()
	shot_kind.clear()
	shot_run.clear()
	dash_left = 0
	blades = 0
	_cut_web = -1


func _spot(p: Vector2, when: float, r: float, kind: int, a: float) -> void:
	spot.append((p * 0.5).round() * 2.0)
	spot_t.append(when)
	spot_r.append(r)
	spot_kind.append(kind)
	spot_done.append(0)
	spot_a.append(a)


func _shot(p: Vector2, v: Vector2, when: float, r: float, kind: int, run: float) -> void:
	shot.append(p)
	shot_v.append(v)
	shot_t.append(when)
	shot_r.append(r)
	shot_kind.append(kind)
	shot_run.append(run)


func _aim_dash(o: Vector2, d: Vector2, when: float) -> void:
	dash_from = o
	dash_dir = d
	dash_t = when
	var free := 20.0
	while free < dash_len and (o + d * free).distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(o + d * free, 16.0):
		free += 12.0
	dash_free = free


var dash_free := 0.0 ## px até a beira ou o primeiro poste


## A teia inteira mais perto do jogador.
func _pick_web(p: Vector2) -> int:
	var best := -1
	for w in sling.size():
		if sling.cut[w] == 0 and (best < 0 or sling.mid[w].distance_squared_to(p) < sling.mid[best].distance_squared_to(p)):
			best = w
	return best


func _inside(p: Vector2, margin: float) -> Vector2:
	var off := p - arena.center
	return arena.center + off.limit_length(arena.radius - ArenaGrid.RING - margin)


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
		shot[i] += step
		shot_run[i] -= step.length()
		if p.distance_squared_to(shot[i]) < pow(shot_r[i] + PLAYER_R * 0.6, 2.0) or (shot_kind[i] == LOG and absf(p.x - shot[i].x) < 46.0 and absf(p.y - shot[i].y) < 24.0):
			_hurt(player)
		if shot_run[i] <= 0.0 or ArenaGrid.blocks(shot[i], 10.0):
			_break_shot(i)
	match what:
		SWOOP, CHARGE, PUNCH:
			_dash_tick(player, body, b)
		JAW:
			if t >= tele and spot_done.is_empty():
				spot_done.append(1)
				Sfx.ui(Sfx.BREAK)
				Cam.kick_in(get_tree(), 6.0)
				Parts.burst(get_tree(), Parts.DEBRIS, at, 16, 260.0, -PI * 0.5, 2.8, Color("a9a596"), 5.0, 0.7, at.y + 10.0)
				var off := (p - at) / (JAW_HALF + Vector2(PLAYER_R, PLAYER_R) * 0.5)
				if off.length_squared() < 1.0:
					_hurt(player)
		ORB:
			if t >= tele and on_thread(p):
				player.set("slow_t", maxf(float(player.get("slow_t")), 1.2))
				_hurt(player)
		LEGS:
			if t < tele:
				if t > tele - 0.4:
					body.global_position = dash_from.lerp(at, (t - tele + 0.4) / 0.4)
			elif t < tele + delta * 1.5:
				body.global_position = ArenaGrid.nearest_free(at, 14.0)
		CROSS:
			_cross_tick(player)
		CUT:
			if t < tele and t > tele - 0.3:
				body.global_position = dash_from.lerp(at, (t - tele + 0.3) / 0.3)
			elif t >= tele and _cut_web >= 0:
				cut_web(_cut_web)
				_cut_web = -1
		DANCE:
			_dance_tick(player, body)
	if t >= tele + act:
		clear_attack()


func _land(i: int) -> void:
	var o := spot[i]
	if spot_kind[i] == STINGER:
		if i % 3 == 0:
			Sfx.at(Sfx.SHAKE, o)
		Parts.burst(get_tree(), Parts.DEBRIS, o, 3, 130.0, -PI * 0.5, 1.6, Color("8ea395"), 3.0, 0.4, o.y + 4.0)
		return
	Sfx.at(Sfx.LAND, o)
	Cam.kick_in(get_tree(), 2.0)
	Parts.burst(get_tree(), Parts.DUST, o, 7, 150.0, -PI * 0.5, TAU, Color("c8d2c2"), 8.0, 0.5)
	Parts.burst(get_tree(), Parts.DEBRIS, o, 5, 200.0, -PI * 0.5, 2.6, Color("8ea395"), 4.0, 0.6, o.y + 6.0)


func _break_shot(i: int) -> void:
	if shot_kind[i] == LOG:
		Sfx.at(Sfx.BREAK, shot[i])
		Parts.burst(get_tree(), Parts.DEBRIS, shot[i], 14, 260.0, -PI * 0.5, 2.8, Color("a06a3c"), 6.0, 0.8, shot[i].y + 10.0)
	else:
		Parts.burst(get_tree(), Parts.SPARK, shot[i], 4, 120.0, 0.0, TAU, Color("ffe9a8"), 2.0, 0.3)
	shot.remove_at(i)
	shot_v.remove_at(i)
	shot_t.remove_at(i)
	shot_r.remove_at(i)
	shot_kind.remove_at(i)
	shot_run.remove_at(i)


## Investidas: avisa, corre, e se faltam corridas mira de novo. Cruzar uma teia inteira prende o corpo; o Scizor a corta.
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
	for w in sling.size():
		if sling.cut[w] == 1 or sling.rest[w] > 0.0 or w == sling.held:
			continue
		var nn := sling.normal(w)
		var d0 := (was - sling.mid[w]).dot(nn)
		var d1 := (body.global_position - sling.mid[w]).dot(nn)
		if d0 * d1 > 0.0 or absf(d0 - d1) < 0.01 or absf((body.global_position - sling.mid[w]).dot(sling.along[w])) > sling.half[w] - 16.0:
			continue
		if what == PUNCH and whole() > 1:
			cut_web(w)
			continue
		tangles += 1
		sling.rest[w] = 5.0
		sling.shake[w] = 1.0
		Sfx.ui(Sfx.SURGE)
		marks.burst_at(sling.mid[w], 90.0)
		_throw(body, _inside(was - dash_dir * 110.0, 50.0), false)
		expose(b, float(_c["smash"]["tangle_s"]))
		return
	if u >= 1.0 or ran >= dash_free:
		dash_left -= 1
		if dash_left > 0:
			var d := (player.global_position - body.global_position).normalized()
			_aim_dash(body.global_position, d if d != Vector2.ZERO else dash_dir, t + beat)


## Em cima de um fio da teia do Ariados?
func on_thread(p: Vector2) -> bool:
	var off := p - at
	var r := off.length()
	if r > ORB_R + 4.0 or r < 1.0:
		return r < 1.0
	var a := fposmod(off.angle(), TAU / 8.0)
	a = minf(a, TAU / 8.0 - a)
	var room := ORB_THREAD + PLAYER_R * 0.4
	if r * sin(a) < room:
		return true
	var ap := r * cos(TAU / 16.0 - a) # distância ao lado do octógono
	for ring: float in ORB_RINGS:
		if absf(ap - ring) < room:
			return true
	return false


## X da tesoura: um corte de cada vez, e o seguinte mira de novo.
func cross_at() -> int:
	return int(maxf(0.0, t - tele) / maxf(beat, 0.01))


func _cross_tick(player: Node2D) -> void:
	if t < tele:
		return
	var k := cross_at()
	var u := t - tele - beat * float(k)
	if spot_done.size() <= k and k < dash_left:
		spot_done.append(1)
		Sfx.ui(Sfx.RIFT)
		Cam.kick_in(get_tree(), 4.0)
	if u < 0.2:
		var off := (player.global_position - at).abs()
		if maxf(off.x, off.y) < CROSS_HALF and absf(off.x - off.y) * 0.7071 < CROSS_W * 0.5 + PLAYER_R * 0.6:
			_hurt(player)
	elif u < 0.35 and k + 1 < dash_left:
		at = _inside(player.global_position, 40.0)


## Lâminas em volta do corpo: abrem, giram e voltam. Entre uma e outra há passagem.
func _dance_tick(player: Node2D, body: Node2D) -> void:
	at = body.global_position
	var u := clampf((t - tele) / act, 0.0, 1.0)
	blade_r = 58.0 if t < tele else lerpf(58.0, dash_len, sin(u * PI))
	blade_a += _spin * get_physics_process_delta_time() * dash_s * (0.4 if t < tele else 1.0) * (110.0 / maxf(90.0, blade_r))
	if t < tele:
		return
	for k in blades:
		if player.global_position.distance_squared_to(blade_at(k)) < pow(width + PLAYER_R * 0.6, 2.0):
			_hurt(player)


func blade_at(k: int) -> Vector2:
	return at + Vector2.from_angle(blade_a + TAU * float(k) / float(blades)) * blade_r


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.6
	hits += 1
	if sling.held >= 0:
		sling.drop()
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)
