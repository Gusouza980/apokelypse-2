extends Node

## Arena da Torre Queimada, a última luta contra a besta que sobrou da caçada (plano docs/plans/2026-12-24-johto.md, J6; números em
## data/legend_finales.json `arenas.burned`). Oito vigas em encaixes de pedra, em catavento: o jogador anda contra uma e ela cai na
## faixa marcada. A besta na faixa fica presa e Exposta; a que investe contra uma viga no chão se atordoa sozinha. A viga caída
## também é abrigo por alguns segundos. As marcas ganhas na caçada (BurnedHunt.marks_won) valem aqui.
## Todos os golpes são daqui (`cast: "arena"`), em poucas formas guardadas em arrays: pontos, coisas que andam, investidas com
## rastro, anel com brechas, corrente entre vigas, faixas, bandas e raios que giram. O desenho dos golpes é do BurnedMoves; o do
## lugar (piso de cada besta, ar, beira, fase final) é do BurnedArenaArt (`art`), e a entrada, de intro_burned.gd.

enum { NONE, FANGS, SPEARS, ORBS, CHAIN, RING, STORM, MAGMA, ERUPT, FISSURE, SACRED, TOPPLE, CATACLYSM, CREST, SPIKES, NORTH, WHIRL, FREEZE, WHEEL }
const IDS: Array[String] = ["", "thunder-fangs", "storm-spears", "static-orbs", "beam-chain", "thunder-ring", "storm-run",
	"magma-charge", "eruption", "fissure", "sacred-fire", "burn-beams", "cataclysm",
	"aurora-crest", "ice-spikes", "north-wind", "whirls", "freeze-beams", "crystal-wheel"]
enum { BOLT, PILLAR, SPIKE } ## pontos: raio, coluna de fogo, lança de gelo (a mesma ordem das bestas)
enum { ORB, GUST } ## o que anda
const PLAYER_R := 12.0
const SPOT_R := 46.0 ## raio do aviso desenhado; todo ponto usa este
const WHEEL_R := 430.0 ## alcance dos raios da roda de cristal
const HIT_S := 0.18 ## s em que um ponto fere depois de bater
const LETTERS := "ABCDEFGH"
const DIRS: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")

var arena: GymArena
var beams: BurnedBeams
var marks: BurnedMarks
var art: BurnedArenaArt
var kind := 0 ## índice da besta em BurnedBeast.DEX
## Golpe em curso.
var what := NONE
var t := 0.0
var tele := 1.0
var act := 1.0
var beat := 0.0
var width := 40.0
var at := Vector2.ZERO
var spot := PackedVector2Array()
var spot_t := PackedFloat32Array()
var spot_done := PackedByteArray()
var shot := PackedVector2Array()
var shot_v := PackedVector2Array()
var shot_t := PackedFloat32Array()
var shot_left := PackedFloat32Array()
var shot_kind := PackedByteArray()
var dash_from := Vector2.ZERO
var dash_dir := Vector2.RIGHT
var dash_len := 0.0
var dash_free := 0.0
var dash_t := 0.0
var dash_s := 0.3
var dash_left := 0
var trail := PackedVector2Array() ## rastro que fica: ponto e s de vida
var trail_t := PackedFloat32Array()
var trail_kind := 0
var trail_life := 2.4
var ring_n := 0
var ring_gap := PackedFloat32Array() ## rad do meio de cada brecha, por anel
var gaps := 3
var gap_half := 0.3
var speed := 300.0
var links := PackedInt32Array() ## corrente: pares de vigas
var band := 0
var crest_dir := Vector2.DOWN
var crest_gap := PackedFloat32Array()
var spin := 1.0
var wheel_a := 0.0
var spokes := 4
var picked := PackedInt32Array() ## vigas do golpe (TOPPLE, FREEZE)
## Checks.
var hits := 0
var pins := 0
var crashes := 0
var casts := PackedInt32Array()
var breath_used := false

var _c: Dictionary = {}
var _m: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _stopped := false
var _hud: BurnedHud
var _art: BurnedMoves
var _blessed := false
var _pin_cd := 0.0


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	_m = cfg["marks"]
	a.own_warn = true
	casts.resize(IDS.size())
	kind = maxi(0, BurnedBeast.DEX.find(a.gym.team[0].dex))
	trail_life = float(cfg["trail_s"])
	beams = BurnedBeams.new()
	beams.name = "BurnedBeams"
	add_child(beams)
	beams.setup(cfg["beam"])
	beams.moves_bosses = false
	beams.rise = 14.0
	beams.front = 34.0
	var walls: Dictionary = cfg["walls"]
	for i in LETTERS.length():
		var p: Array = cfg["pillars"][i]
		var w: Array = walls[LETTERS[i]]
		beams.add(a.center + Vector2(float(p[0]) + 1.0, float(p[1]) + 1.0) * 32.0 - Vector2(16, 16),
			DIRS[i], Rect2(a.center - Vector2(16, 16) + Vector2(float(w[0]), float(w[1])) * 32.0, Vector2(float(w[2]), float(w[3])) * 32.0))
	beams.fell.connect(_fell)
	beams.gone.connect(func(i: int) -> void: arena.set_group(LETTERS[i], false))
	marks = BurnedMarks.new()
	a.add_child(marks)
	marks.setup(self)
	_art = BurnedMoves.new()
	a.add_child(_art)
	_art.setup(self, a)
	_hud = BurnedHud.new()
	_hud.name = "BurnedHud"
	add_child(_hud)
	_hud.setup(self)
	art = BurnedArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	_dress.call_deferred()


func _dress() -> void:
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if world != null:
		beams.dress(world)


func set_rage(on: bool) -> void:
	art.set_rage(on)


func stop() -> void:
	_stopped = true
	art.set_rage(false)
	beams.locked = true
	clear_attack()
	trail.clear()
	trail_t.clear()


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


func _physics_process(delta: float) -> void:
	SiteBoon.tick(delta)
	if _stopped:
		return
	var b := battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")) or b == null:
		clear_attack()
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_pin_cd = maxf(0.0, _pin_cd - delta)
	beams.tick(delta, player)
	_bless(player)
	_trail_tick(delta, player)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, b.get("body") as Node2D, b)


## As marcas da caçada: velocidade (Raikou), dano (Entei) e um fôlego (Suicune).
func _bless(player: Node2D) -> void:
	if BurnedHunt.marks_won.has(0):
		player.call("ground_speed", 1.0 + float(_m["speed"]), 0.2)
	if not _blessed:
		_blessed = true
		if BurnedHunt.marks_won.has(1):
			SiteBoon.grant("", 0.0, float(_m["damage"]), 600.0, "MARCA")
	if BurnedHunt.marks_won.has(2) and not breath_used and float(player.get("hp")) < float(player.get("max_hp")) * float(_m["heal_below"]):
		breath_used = true
		player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(_m["heal"])))
		Sfx.ui(Sfx.LEVELUP)
		_hud.stamp(2)
		Parts.burst(get_tree(), Parts.SPARK, player.global_position - Vector2(0, 14), 16, 170.0, -PI * 0.5, TAU, BurnedBeast.TINT[2], 4.0, 0.7)


# ---------------------------------------------------------------- vigas

func _fell(i: int) -> void:
	var b := battle()
	var body := b.get("body") as Node2D if b != null else null
	var under := body != null and beams.strip[i].grow(float(body.get("radius")) * 0.6).has_point(body.global_position)
	arena.set_group(LETTERS[i], true) # empurra para fora quem estiver no vão
	if under and _pin_cd <= 0.0:
		pins += 1
		expose(b, float(_c["pin_s"]))
		_announce_pin(body)


func _announce_pin(body: Node2D) -> void:
	body.call("hurt_share", float(_c["pin_k"]), "Viga")
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 8.0)
	Parts.burst(get_tree(), Parts.DEBRIS, body.global_position - Vector2(0, 20), 18, 280.0, -PI * 0.5, 2.8, Color("6b7682"), 5.0, 0.8, body.global_position.y + 12.0)


func expose(b: Node, secs: float) -> void:
	clear_attack()
	_pin_cd = float(_c["pin_again_s"])
	(b.get("brain") as Node).call("stagger", secs)


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var k := IDS.find(mv.id)
	if what != NONE or player == null or k <= NONE:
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
	speed = mv.speed
	spin = 1.0 if rng.randf() < 0.5 else -1.0
	match k:
		FANGS, MAGMA, NORTH: # investidas seguidas, cada uma mira de novo; deixam rastro
			dash_left = n
			dash_len = mv.len
			dash_s = mv.len / mv.speed
			trail_kind = kind
			_aim_dash(o, to_p, tele)
			act = dash_s * float(n) + beat * float(n - 1)
		STORM: # corridas de ponta a ponta da arena, sem corpo no caminho
			dash_left = n
			dash_s = arena.radius * 2.0 / mv.speed
			trail_kind = kind
			_aim_lane(p, tele)
			act = dash_s * float(n) + beat * float(n - 1)
		SPEARS, ERUPT: # um no jogador, os outros em espiral em volta dele
			for i in n:
				var q := p if i % 4 == 0 else p + Vector2.from_angle(float(i) * 2.4) * (86.0 + 21.0 * float(i))
				_spot(_inside(q, 40.0), tele + beat * float(i))
			act = beat * float(n - 1) + 0.4
		FISSURE, SPIKES: # raios de pontos que correm para fora
			for w in mv.waves:
				var d := to_p.rotated((float(w) - float(mv.waves - 1) * 0.5) * mv.spread)
				for i in n:
					var q := o + d * (84.0 + 78.0 * float(i))
					if q.distance_to(arena.center) < arena.radius - 60.0 and not ArenaGrid.blocks(q, 6.0):
						_spot(q, tele + beat * float(i))
			act = beat * float(n - 1) + 0.4
		ORBS: # esferas que saem devagar e ficam no caminho
			for i in n:
				_shot(o + Vector2(0, -6), Vector2.from_angle(to_p.angle() + TAU * (float(i) + 0.5) / float(n)) * mv.speed, tele, mv.life, ORB)
			act = 0.5
		WHIRL: # redemoinhos que perseguem devagar
			for i in n:
				_shot(o + Vector2.from_angle(to_p.angle() + TAU * float(i) / float(n)) * 90.0, Vector2.from_angle(to_p.angle() + TAU * float(i) / float(n)) * mv.speed, tele, mv.life, GUST)
			act = 0.5
		RING, SACRED: # anéis com brechas, a do próximo ao lado da anterior
			at = o
			ring_n = mv.waves
			gaps = maxi(1, mv.n)
			gap_half = mv.gap
			for w in ring_n:
				ring_gap.append(to_p.angle() + (0.0 if w == 0 else spin * mv.spread * float(w)))
			act = beat * float(ring_n - 1) + arena.radius * 1.5 / speed
		CHAIN: # o raio pula entre as vigas de pé: a caída quebra a corrente
			for i in 4:
				_link(i, (i + 1) % 4)
				_link(4 + i, 4 + (i + 3) % 4)
				_link(i, 4 + i)
			if links.size() < 6:
				return -1.0
		TOPPLE: # queima o pé das vigas mais perto do jogador
			_pick_beams(p, n)
			if picked.is_empty():
				return -1.0
			act = beat * float(picked.size() - 1) + 0.5
		FREEZE: # as faixas das vigas congelam em lanças
			_pick_beams(p, n)
			for i in picked.size():
				var a := beams.strip[picked[i]]
				var q := a.get_center()
				for j in 4:
					_spot(q + beams.dir[picked[i]] * (float(j) - 1.5) * 64.0, tele + beat * float(i) + 0.05 * float(j))
			if spot.is_empty():
				return -1.0
			act = beat * float(maxi(0, picked.size() - 1)) + 0.6
		CATACLYSM:
			at = arena.center
			ring_n = maxi(3, mv.waves)
			act = beat * float(ring_n)
		CREST: # paredes de água atravessam a arena, com uma passagem
			crest_dir = Vector2.DOWN if absf(to_p.y) >= absf(to_p.x) else Vector2.RIGHT
			if to_p.dot(crest_dir) < 0.0:
				crest_dir = -crest_dir
			ring_n = mv.waves
			gap_half = mv.gap
			var side := Vector2(absf(crest_dir.y), absf(crest_dir.x))
			var mid := (p - arena.center).dot(side)
			for w in ring_n:
				crest_gap.append(clampf(mid + (120.0 if w % 2 == 0 else -120.0) * spin, -arena.radius * 0.55, arena.radius * 0.55))
			act = beat * float(ring_n - 1) + arena.radius * 2.0 / speed
		WHEEL:
			at = o
			spokes = n
			wheel_a = to_p.angle() + PI / float(n)
			width = mv.width
	what = k
	t = 0.0
	casts[k] += 1
	Sfx.ui(Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	what = NONE
	t = 0.0
	spot.clear()
	spot_t.clear()
	spot_done.clear()
	shot.clear()
	shot_v.clear()
	shot_t.clear()
	shot_left.clear()
	shot_kind.clear()
	dash_left = 0
	ring_n = 0
	ring_gap.clear()
	links.clear()
	crest_gap.clear()
	picked.clear()


func _spot(p: Vector2, when: float) -> void:
	spot.append((p * 0.5).round() * 2.0)
	spot_t.append(when)
	spot_done.append(0)


func _shot(p: Vector2, v: Vector2, when: float, life: float, k: int) -> void:
	shot.append(p)
	shot_v.append(v)
	shot_t.append(when)
	shot_left.append(life)
	shot_kind.append(k)


func _link(a: int, b: int) -> void:
	if beams.state[a] == BurnedBeams.STAND and beams.state[b] == BurnedBeams.STAND:
		links.append(a)
		links.append(b)


## As `n` vigas de pé mais perto de `p`.
func _pick_beams(p: Vector2, n: int) -> void:
	for _k in n:
		var best := -1
		for i in beams.size():
			if beams.state[i] == BurnedBeams.STAND and not picked.has(i) \
					and (best < 0 or beams.strip[i].get_center().distance_squared_to(p) < beams.strip[best].get_center().distance_squared_to(p)):
				best = i
		if best >= 0:
			picked.append(best)


func _aim_dash(o: Vector2, d: Vector2, when: float) -> void:
	dash_from = o
	dash_dir = d
	dash_t = when
	var free := 20.0
	while free < dash_len and (o + d * free).distance_to(arena.center) < arena.radius - 56.0 and not ArenaGrid.blocks(o + d * free, 16.0):
		free += 10.0
	dash_free = free


## Faixa da tempestade: passa pelo jogador, de beira a beira, girando o rumo a cada uma. O corpo salta para a ponta.
func _aim_lane(p: Vector2, when: float) -> void:
	var d := Vector2.from_angle(spin * 1.05 * float(dash_left) + 0.35)
	var off := p - arena.center
	var side := Vector2(-d.y, d.x) * off.dot(Vector2(-d.y, d.x))
	var half := sqrt(maxf(1.0, pow(arena.radius - 50.0, 2.0) - side.length_squared()))
	dash_dir = d
	dash_from = arena.center + side - d * half
	dash_len = half * 2.0
	dash_free = dash_len
	dash_t = when


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


func _attack_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	var p := player.global_position
	for i in spot.size():
		if t < spot_t[i]:
			continue
		if spot_done[i] == 0:
			spot_done[i] = 1
			_land(i)
		if t < spot_t[i] + HIT_S and p.distance_squared_to(spot[i]) < pow(SPOT_R + PLAYER_R * 0.4, 2.0):
			_hurt(player)
	for i in range(shot.size() - 1, -1, -1):
		if t < shot_t[i]:
			continue
		shot_left[i] -= delta
		if shot_kind[i] == GUST:
			shot_v[i] = shot_v[i].lerp((p - shot[i]).normalized() * speed, minf(1.0, delta * 1.1))
		else:
			shot_v[i] *= 1.0 - delta * 0.35
		var to := shot[i] + shot_v[i] * delta
		if to.distance_to(arena.center) > arena.radius - 50.0 or ArenaGrid.blocks(to, 14.0): # nas vigas e na beira, volta
			shot_v[i] = -shot_v[i]
		else:
			shot[i] = to
		if p.distance_squared_to(shot[i]) < pow(26.0 + PLAYER_R * 0.4, 2.0):
			_hurt(player)
		if shot_left[i] <= 0.0:
			Parts.burst(get_tree(), Parts.SPARK, shot[i], 5, 130.0, 0.0, TAU, BurnedBeast.TINT[kind], 3.0, 0.35)
			_drop_shot(i)
	match what:
		FANGS, MAGMA, NORTH, STORM:
			_dash_tick(player, body, b)
		RING, SACRED:
			_ring_tick(player)
		CHAIN:
			if t >= tele and chain_live():
				for i in links.size() / 2:
					var a := top(links[i * 2])
					var e := top(links[i * 2 + 1])
					if _linked(i) and Geometry2D.get_closest_point_to_segment(p, a, e).distance_squared_to(p) < pow(width * 0.5 + PLAYER_R * 0.4, 2.0):
						_hurt(player)
		TOPPLE:
			for i in picked.size():
				if t >= tele + beat * float(i) - 0.42 and beams.state[picked[i]] == BurnedBeams.STAND and spot_done.size() <= i:
					spot_done.append(1)
					beams.drop(picked[i])
				elif beams.state[picked[i]] == BurnedBeams.FALL and beams.left[picked[i]] <= delta and beams.strip[picked[i]].grow(8.0).has_point(p):
					_hurt(player)
		CATACLYSM:
			var w := int(floorf((t - tele) / beat)) if t >= tele else -1
			if w > band and w < ring_n:
				band = w
				Sfx.ui(Sfx.QUAKE)
				Cam.kick_in(get_tree(), 7.0)
			if w >= 0 and w < ring_n and t - tele - beat * float(w) < 0.3 and band_of(p) == band_hot(w):
				_hurt(player)
		CREST:
			for w in ring_n:
				if crest_hits(w, p):
					_hurt(player)
		WHEEL:
			if t < tele:
				band = -1
			else:
				wheel_a += spin * delta * (0.36 + 0.18 * minf(1.0, (t - tele) / act))
				if on_spoke(p):
					_hurt(player)
	if t >= tele + act and shot.is_empty() or t >= tele + act + 8.0:
		clear_attack()
		band = -1


## Alto do encaixe da viga `i`, de onde sai a corrente.
func top(i: int) -> Vector2:
	return beams.foot[i] + Vector2(0, -14)


func _linked(i: int) -> bool:
	return beams.state[links[i * 2]] == BurnedBeams.STAND and beams.state[links[i * 2 + 1]] == BurnedBeams.STAND


## A corrente pulsa: `beat` s ligada, 0,55 s apagada.
func chain_live() -> bool:
	return fmod(t - tele, beat + 0.55) < beat


## Banda do cataclismo em que `p` está: 0 no meio, 1, 2 na beira.
func band_of(p: Vector2) -> int:
	return clampi(int(p.distance_to(at) / band_w()), 0, 2)


func band_w() -> float:
	return arena.radius / 3.0


## Qual banda explode na onda `w`: a beira, o anel, o meio, e recomeça.
func band_hot(w: int) -> int:
	return [2, 1, 0, 2, 1][w % 5]


func ring_r(w: int) -> float:
	return (t - tele - beat * float(w)) * speed


func in_gap(w: int, a: float) -> bool:
	for g in gaps:
		if absf(angle_difference(a, ring_gap[w] + TAU * float(g) / float(gaps))) < gap_half:
			return true
	return false


func _ring_tick(player: Node2D) -> void:
	var off := player.global_position - at
	for w in ring_n:
		var r := ring_r(w)
		if r > 30.0 and absf(off.length() - r) < width * 0.5 + PLAYER_R * 0.4 and not in_gap(w, off.angle()) and not _sheltered(player.global_position):
			_hurt(player)


## Atrás de uma viga caída o anel não chega (e o BurnedMoves não o desenha ali).
func _sheltered(p: Vector2) -> bool:
	for i in beams.size():
		if beams.state[i] == BurnedBeams.DOWN and _cuts(beams.strip[i], at, p):
			return true
	return false


static func _cuts(a: Rect2, from: Vector2, to: Vector2) -> bool:
	var c := [a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(from, to, c[i], c[(i + 1) % 4]) != null:
			return true
	return false


## Meio da crista `w` no rumo dela, a partir do centro.
func crest_s(w: int) -> float:
	return -arena.radius + (t - tele - beat * float(w)) * speed


func crest_hits(w: int, p: Vector2) -> bool:
	if t < tele + beat * float(w) or crest_s(w) > arena.radius:
		return false
	var off := p - arena.center
	var side := Vector2(absf(crest_dir.y), absf(crest_dir.x))
	return absf(off.dot(crest_dir) - crest_s(w)) < width * 0.5 + PLAYER_R * 0.4 and absf(off.dot(side) - crest_gap[w]) > gap_half - PLAYER_R * 0.3


func on_spoke(p: Vector2) -> bool:
	var off := p - at
	var r := off.length()
	if r < 70.0 or r > WHEEL_R:
		return false # colado no corpo e longe dele, os raios não alcançam
	for k in spokes:
		var d := absf(angle_difference(off.angle(), wheel_a + TAU * float(k) / float(spokes)))
		if d < PI * 0.5 and r * sin(d) < width * 0.5 + PLAYER_R * 0.4:
			return true
	return false


func _land(i: int) -> void:
	var o := spot[i]
	Sfx.at([Sfx.BREAK, Sfx.LAND, Sfx.SHAKE][kind], o)
	Cam.kick_in(get_tree(), 1.8)
	Parts.burst(get_tree(), Parts.DEBRIS, o, 6, 200.0, -PI * 0.5, 2.6, [Color("ffe25a"), Color("46505b"), Color("c8f8fa")][kind], 4.0, 0.5, o.y + 6.0)


func _drop_shot(i: int) -> void:
	shot.remove_at(i)
	shot_v.remove_at(i)
	shot_t.remove_at(i)
	shot_left.remove_at(i)
	shot_kind.remove_at(i)


## Corre, deixa rastro e, se faltam corridas, mira de novo. Contra uma viga no chão, ela se atordoa.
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
	var room := width * 0.5 + PLAYER_R * 0.4
	if Geometry2D.get_closest_point_to_segment(player.global_position, was, body.global_position).distance_squared_to(player.global_position) < room * room:
		_hurt(player)
	if trail.is_empty() or trail[trail.size() - 1].distance_squared_to(body.global_position) > 46.0 * 46.0:
		trail.append(body.global_position)
		trail_t.append(trail_life)
	if what != STORM and ran >= dash_free and dash_free < dash_len:
		var nose := body.global_position + dash_dir * 24.0
		for i in beams.size():
			if beams.state[i] == BurnedBeams.DOWN and beams.strip[i].grow(18.0).has_point(nose):
				crashes += 1
				Sfx.ui(Sfx.BREAK)
				Cam.kick_in(get_tree(), 8.0)
				Parts.burst(get_tree(), Parts.DEBRIS, nose, 18, 280.0, (-dash_dir).angle(), 2.2, Color("6b7682"), 5.0, 0.8, nose.y + 12.0)
				beams.crumble(i)
				expose(b, float(_c["crash_s"]))
				return
	if u >= 1.0 or ran >= dash_free:
		dash_left -= 1
		if dash_left > 0:
			if what == STORM:
				_aim_lane(player.global_position, t + beat)
			else:
				var d := (player.global_position - body.global_position).normalized()
				_aim_dash(body.global_position, d if d != Vector2.ZERO else dash_dir, t + beat)
		elif what == STORM:
			body.global_position = ArenaGrid.nearest_free(_inside(body.global_position, 90.0), 14.0)


func _trail_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	for i in range(trail.size() - 1, -1, -1):
		trail_t[i] -= delta
		if trail_t[i] <= 0.0:
			trail.remove_at(i)
			trail_t.remove_at(i)
			continue
		if trail_t[i] > trail_life - 0.3 or p.distance_squared_to(trail[i]) > 26.0 * 26.0:
			continue
		if trail_kind == 2:
			player.set("slow_t", maxf(float(player.get("slow_t")), 0.5))
		elif _hit_cd <= 0.0:
			_hit_cd = 0.6
			player.call("hurt", _dmg * float(_c["trail_k"]), _k_id, Stats.SPECIAL, _ty)


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.6
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)
