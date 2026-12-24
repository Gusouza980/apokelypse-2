extends Node

## Arena do Lago da Fúria: o Gyarados vermelho, sozinho (plano docs/plans/2026-12-24-johto.md, J10; números em
## data/legend_finales.json `arenas.rage`). O disco é um pedaço do lago com a mesma regra do mapa: um monte no meio, a margem em
## volta, quatro línguas de areia sempre secas e, entre elas, o fosso que alaga na cheia (`height_at`, a mesma conta de
## shaders/rage_floor.gdshader). Aviso, subida e descida são os do mapa. O que a maré faz na luta:
## - na cheia ele nada pelo fosso e ganha os redemoinhos; quando a água desce com ele no fosso, ENCALHA e fica Exposto;
## - o Salto mergulha, mostra a sombra e cai onde ela parou: no seco, também encalha.
## Cada antena desligada no mapa tira vida dele (`hp_factor`). Todos os golpes são daqui (`cast: "arena"`), em arrays; o desenho é do
## RageMoves, o lugar é do RageArenaArt e a entrada, de intro_rage.gd.

enum { NONE, JET, JAWS, TAIL, WHIRLS, DRAGON, LEAP, HYPER }
const IDS: Array[String] = ["", "hydro-jet", "jaws", "tail-wave", "whirls", "dragon-rage", "lake-leap", "hyper-beam"]
enum { LOW, WARN_UP, RISE, HIGH, WARN_DOWN, FALL }
const PLAYER_R := 12.0
const MOUND_R := 230.0
const RING_R := 560.0
const BAR_W := 55.0 ## meia largura das línguas de areia (diagonais)
const SOFT := 34.0 ## px em que as três distâncias se misturam: o fosso fica sem quinas
const POOL_R := 395.0 ## a que distância do meio ficam as poças que nunca secam
const POOL_W := 130.0
const MOAT := 395.0
const SLOPE := RageLayout.SLOPE / 32.0
const HIT_S := 0.18
const SEGS := 7 ## gomos do dragão de fogo
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const FOAM := Color("ccdfe0")

var arena: GymArena
var art: RageArenaArt
## Maré da arena (mesma leitura do RageTide para o painel).
var phase := LOW
var left := 0.0
var level := RageLayout.LOW
var next_level := RageLayout.HIGH
var fury := false
## Golpe em curso.
var what := NONE
var t := 0.0
var tele := 1.0
var act := 1.0
var beat := 0.0
var width := 40.0
var speed := 300.0
var reach := 60.0
var spin := 1.0
var spot := PackedVector2Array()
var spot_t := PackedFloat32Array()
var spot_done := PackedByteArray()
var spot_a := PackedFloat32Array() ## para que lado a boca se fecha
## Jato e raio: de onde, para onde e até onde (a pedra corta).
var jet_from := Vector2.ZERO
var jet_a := 0.0
var jet_len := 0.0
var jet_n := 0
var jet_t := 0.0
var jet_goal := 0.0
## Ondas da cauda: origem, rumo, quando saem.
var wave_o := PackedVector2Array()
var wave_a := PackedFloat32Array()
var wave_t := PackedFloat32Array()
## Redemoinhos e dragões: o que anda.
var whirl := PackedVector2Array()
var whirl_left := PackedFloat32Array()
var head := PackedVector2Array()
var head_a := PackedFloat32Array()
var head_left := PackedFloat32Array()
var trail := PackedVector2Array() ## SEGS pontos por dragão
## Salto.
var under := false ## mergulhado: só a sombra
var shade := Vector2.ZERO
var land_t := 0.0
var lock_s := 1.0 ## s com a sombra já parada
var beached := 0.0 ## s que ainda fica encalhado (desenho)
var body_at := Vector2.ZERO
## Checks.
var hits := 0
var strands := 0
var swept := 0
var tides := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _t: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _stopped := false
var _dry := Vector2.ZERO
var _carried := false
var _to := Vector2.ZERO
var _from_level := 0.0
var _moves: RageMoves
var _hud: RageHud
var _dressed := false
var _splash := 0.0
var _voice: AudioStreamPlayer


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	_t = cfg["tide"]
	a.own_warn = true
	casts.resize(IDS.size())
	lock_s = float(cfg["lock_s"])
	left = float(_t["first_s"])
	_dry = a.center
	art = RageArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	_moves = RageMoves.new()
	a.add_child(_moves)
	_moves.setup(self, a)
	_hud = RageHud.new()
	_hud.name = "RageHud"
	add_child(_hud)
	_hud.setup(self)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Sfx"
	_voice.volume_db = -7.0
	add_child(_voice)
	_show()


## Cada antena desligada enfraquece o Gyarados.
func hp_factor() -> float:
	return 1.0 - float(_c["antenna_k"]) * float(RageTide.antennas_off.size())


func set_rage(on: bool) -> void:
	fury = on
	art.set_rage(on)


func stop() -> void:
	_stopped = true
	_carried = false
	clear_attack()
	art.set_rage(false)


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


# ---------------------------------------------------------------- o lugar

## Altura do chão a `p` do centro (px de mundo): a mesma conta de rage_floor.gdshader (ra_h).
static func height_of(p: Vector2) -> float:
	var r := p.length()
	var a := p.angle()
	var wob := 11.0 * sin(3.0 * a + 1.0) + 7.0 * sin(7.0 * a + 0.4) + 4.0 * sin(13.0 * a)
	var bar := minf(absf(p.x - p.y), absf(p.x + p.y)) * 0.70711
	var m := -SOFT * log(exp((MOUND_R - r + wob) / SOFT) + exp((r - RING_R + wob) / SOFT) + exp((BAR_W - bar + wob * 0.6) / SOFT))
	var h := 0.68 - SLOPE * m
	h = maxf(h, 0.43)
	var q := Vector2(absf(p.x), absf(p.y))
	var pool := minf(q.distance_to(Vector2(POOL_R, 0)), q.distance_to(Vector2(0, POOL_R))) + wob
	return maxf(0.05, minf(h, 0.43 + SLOPE * 1.7 * (pool - POOL_W)))


func height_at(p: Vector2) -> float:
	return height_of(p - arena.center)


## Quanto a água passa do que dá pé (maior que zero: funda).
func depth(p: Vector2, lv := level) -> float:
	return lv - RageLayout.WADE - height_at(p)


func dry_near(from: Vector2, lv: float) -> Vector2:
	var best := arena.center
	var best_d := INF
	for r in range(0, 14):
		for k in 24:
			var q := from + Vector2.from_angle(TAU * k / 24.0) * 28.0 * r
			var d := q.distance_squared_to(from)
			if d < best_d and depth(q, lv) < -0.03 and not ArenaGrid.blocks(q, 16.0):
				best_d = d
				best = q
		if best_d < INF:
			break
	return best


# ---------------------------------------------------------------- maré

func high_now() -> float:
	return RageLayout.FLOOD if fury else RageLayout.HIGH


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
	return phase <= RISE


func until_move() -> float:
	match phase:
		LOW:
			return left + float(_t["warn_up"])
		HIGH:
			return left + float(_t["warn_down"])
		WARN_UP, WARN_DOWN:
			return left
	return 0.0


func _tide_tick(delta: float, body: Node2D, b: Node) -> void:
	left -= delta
	if phase == RISE or phase == FALL:
		level = lerpf(_from_level, next_level, clampf(1.0 - left / float(_t["rise_s"] if phase == RISE else _t["fall_s"]), 0.0, 1.0))
	if left <= 0.0:
		phase = (phase + 1) % 6
		match phase:
			LOW:
				tides += 1
				left = float(_t["low_s"])
				next_level = high_now()
				_strand(body, b)
			WARN_UP:
				left = float(_t["warn_up"])
				next_level = high_now()
				_announce("A ÁGUA VAI SUBIR! Saia das listras", 2.4)
				Sfx.ui(Sfx.QUAKE)
			RISE:
				_from_level = level
				left = float(_t["rise_s"])
			HIGH:
				left = float(_t["high_s"])
			WARN_DOWN:
				left = float(_t["warn_down"])
				next_level = RageLayout.LOW
				_announce("A água vai baixar: ele encalha no fosso!", 2.4)
				Sfx.ui(Sfx.CONFIRM)
			FALL:
				_from_level = level
				left = float(_t["fall_s"])
	_show()


func _show() -> void:
	var m := arena.floor_material()
	m.set_shader_parameter(&"rg_level", level)
	m.set_shader_parameter(&"rg_next", next_level)
	m.set_shader_parameter(&"rg_tell", tell())


## A água desceu e ele estava no fosso: encalha.
func _strand(body: Node2D, b: Node) -> void:
	if body == null or under or height_at(body.global_position) > RageLayout.HIGH - RageLayout.WADE:
		return
	beach(b, float(_c["strand_s"]), body.global_position)
	_announce("ELE ENCALHOU! Ataque agora", 2.4)


func beach(b: Node, secs: float, at: Vector2) -> void:
	strands += 1
	clear_attack()
	beached = secs
	(b.get("brain") as Node).call("stagger", secs)
	Sfx.ui(Sfx.LAND)
	Cam.kick_in(get_tree(), 7.0)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 16, 260.0, -PI * 0.5, 2.8, Color("988768"), 5.0, 0.7, at.y + 10.0)


func _announce(text: String, secs: float) -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("announce"):
		run.call("announce", text, secs, "boss")


func _physics_process(delta: float) -> void:
	SiteBoon.tick(delta)
	if _stopped:
		return
	var b := battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")) or b == null:
		clear_attack()
		return
	var body := b.get("body") as Node2D
	if not _dressed:
		_dress(body)
	_hit_cd = maxf(0.0, _hit_cd - delta)
	beached = maxf(0.0, beached - delta)
	_tide_tick(delta, body, b)
	_water_tick(delta, player)
	_swim(delta, body, b, player)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, body, b)
	body_at = body.global_position


## A folha vermelha (a do brilhante).
func _dress(body: Node2D) -> void:
	_dressed = true
	var s := body.get_node_or_null("Sprite") as PmdSprite
	if s != null:
		s.shiny = true
	body_at = body.global_position


## Na cheia e sem golpe em curso, ele nada pelo fosso (e por cima das línguas de areia), sempre para o lado do jogador.
func _swim(delta: float, body: Node2D, b: Node, player: Node2D) -> void:
	if what != NONE or beached > 0.0 or phase < HIGH or bool((b.get("brain") as Node).call("exposed")):
		return
	var off := body.global_position - arena.center
	var goal := (player.global_position - arena.center).angle()
	if phase != HIGH: # a água vai baixar: sai das poças que nunca secam, para encalhar onde se veja
		var pool := roundf(goal / (PI * 0.5)) * PI * 0.5
		var away := angle_difference(pool, goal)
		if absf(away) < 0.42:
			goal = pool + (0.42 if away >= 0.0 else -0.42)
	var turn := angle_difference(off.angle(), goal)
	var a := off.angle() + clampf(turn, -1.0, 1.0) * delta * float(_c["swim_w"])
	body.set("hold_t", maxf(float(body.get("hold_t")), 0.1)) # quem o leva é a água, não o passo dele
	body.global_position = arena.center + Vector2.from_angle(a) * move_toward(off.length(), MOAT, delta * float(_c["swim_px"]))
	_splash -= delta
	if _splash <= 0.0:
		_splash = 0.22
		Parts.burst(get_tree(), Parts.SPARK, body.global_position + Vector2(0, 10), 4, 130.0, -PI * 0.5, 2.6, FOAM, 5.0, 0.45)


## A água funda para o jogador: a regra do mapa (RageTide).
func _water_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	if _carried:
		var next := p.move_toward(_to, float(_c["wave_px"]) * delta)
		player.global_position = next
		player.set("velocity", Vector2.ZERO)
		if next.distance_squared_to(_to) < 4.0:
			_carried = false
			_dry = _to
		return
	var types := player.call("types_now") as Array
	if depth(p) <= 0.0:
		_dry = p
		return
	if types.has("water") or MapFx.is_airborne(int(player.get("species")), types):
		return
	if depth(_dry) <= 0.0:
		for q: Vector2 in [Vector2(p.x, _dry.y), Vector2(_dry.x, p.y), _dry + (p - _dry).rotated(0.8), _dry + (p - _dry).rotated(-0.8), _dry]:
			if depth(q) <= 0.0:
				player.global_position = q
				_dry = q
				return
	swept += 1
	_carried = true
	_to = dry_near(p, maxf(level, next_level if phase == RISE else level))
	if not bool(player.get("dev_god")):
		player.set("hp", maxf(1.0, float(player.get("hp")) - float(player.get("max_hp")) * float(_c["wave_k"])))
	player.call("grace", 0.8 + p.distance_to(_to) / float(_c["wave_px"]))
	Sfx.ui(Sfx.HURT)
	Cam.kick_in(get_tree(), 5.0)


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var k := IDS.find(mv.id)
	if what != NONE or player == null or k <= NONE or beached > 0.0:
		return -1.0
	if k == WHIRLS and phase != HIGH:
		return -1.0 # só com água no fosso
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
	reach = mv.len
	spin = 1.0 if rng.randf() < 0.5 else -1.0
	match k:
		JET: # jatos seguidos: mira, trava e sai
			jet_n = n
			jet_t = tele
			_aim_jet(o, to_p.angle())
			act = (act + beat) * float(n) - beat
		JAWS: # a boca se fecha onde o jogador está e nos dois lados
			for i in n:
				var q := p if i % 3 == 0 else p + Vector2.from_angle(to_p.angle() + (PI * 0.5 if i % 3 == 1 else -PI * 0.5)) * 116.0
				_spot(_inside(q, 50.0), tele + beat * float(i / 3), 0.0)
			act = beat * float((n - 1) / 3) + 0.45
		TAIL: # leques de ondas em meia-lua, com vão entre elas
			for w in maxi(1, mv.waves):
				for i in n:
					wave_o.append(o)
					wave_a.append(to_p.angle() + (float(i) - float(n - 1) * 0.5) * mv.spread + (mv.spread * 0.5 if w % 2 == 1 else 0.0))
					wave_t.append(tele + beat * float(w))
			act = beat * float(maxi(1, mv.waves) - 1) + arena.radius * 1.3 / speed
		WHIRLS:
			for i in n:
				whirl.append(arena.center + Vector2.from_angle(to_p.angle() + TAU * (float(i) + 0.5) / float(n)) * MOAT)
				whirl_left.append(mv.life)
			act = 0.6
		DRAGON:
			for i in n:
				var a := to_p.angle() + (float(i) - float(n - 1) * 0.5) * mv.spread
				var q := o + Vector2.from_angle(a) * 60.0
				head.append(q)
				head_a.append(a)
				head_left.append(mv.life)
				for s in SEGS:
					trail.append(q)
			act = 0.7
		LEAP:
			shade = o
			under = false
			land_t = tele + act
			act += 0.5
		HYPER:
			jet_from = o + Vector2(0, -20)
			jet_a = to_p.angle() - spin * 0.9
			_measure()
	what = k
	t = 0.0
	casts[k] += 1
	Sfx.ui(Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	if under:
		_surface()
	what = NONE
	t = 0.0
	spot.clear()
	spot_t.clear()
	spot_done.clear()
	spot_a.clear()
	jet_n = 0
	wave_o.clear()
	wave_a.clear()
	wave_t.clear()
	whirl.clear()
	whirl_left.clear()
	head.clear()
	head_a.clear()
	head_left.clear()
	trail.clear()


func _spot(p: Vector2, when: float, a: float) -> void:
	spot.append((p * 0.5).round() * 2.0)
	spot_t.append(when)
	spot_done.append(0)
	spot_a.append(a)


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


func _aim_jet(o: Vector2, a: float) -> void:
	jet_from = o + Vector2(0, -20)
	jet_a = a
	_measure()


## Até onde o jato ou o raio vai: a pedra e a beira cortam.
func _measure() -> void:
	var d := Vector2.from_angle(jet_a)
	jet_len = 150.0
	while jet_len < reach:
		var q := jet_from + d * jet_len
		if ArenaGrid.blocks(q, 6.0):
			break
		jet_len += 12.0


func _attack_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	var p := player.global_position
	for i in spot.size():
		if t < spot_t[i]:
			continue
		if spot_done[i] == 0:
			spot_done[i] = 1
			Sfx.at(Sfx.BREAK, spot[i])
			Cam.kick_in(get_tree(), 2.4)
			Parts.burst(get_tree(), Parts.SPARK, spot[i], 7, 190.0, -PI * 0.5, 2.8, FOAM, 5.0, 0.45)
		if t < spot_t[i] + HIT_S and p.distance_squared_to(spot[i]) < pow(width + PLAYER_R * 0.4, 2.0):
			_hurt(player)
	match what:
		JET:
			_jet_tick(player, body)
		TAIL:
			for i in wave_o.size():
				if wave_hits(i, p):
					_hurt(player)
		WHIRLS:
			_whirl_tick(delta, player)
		DRAGON:
			_dragon_tick(delta, player)
		LEAP:
			_leap_tick(delta, player, body, b)
		HYPER:
			if t >= tele:
				if t - delta < tele:
					_say("zapdos/strike", 0.6)
				jet_a += spin * speed * delta
				_measure()
				if _on_line(p):
					_hurt(player)
				if int(t * 10.0) != int((t - delta) * 10.0):
					var e := jet_from + Vector2.from_angle(jet_a) * jet_len
					Parts.burst(get_tree(), Parts.DEBRIS, e, 2, 200.0, jet_a + PI, 2.0, Color("ffb49a"), 4.0, 0.4, e.y + 8.0)
	if t >= tele + act and whirl.is_empty() and head.is_empty() or t >= tele + act + 9.0:
		clear_attack()


func _say(path: String, pitch: float) -> void:
	var full := "res://assets/audio/%s.wav" % path
	if ResourceLoader.exists(full):
		_voice.stream = load(full)
		_voice.pitch_scale = pitch
		_voice.play()
	else:
		Sfx.ui(Sfx.QUAKE)


## O jato está saindo agora?
func jet_live() -> bool:
	return what == JET and t >= jet_t and t < jet_t + _jet_s()


func _jet_s() -> float:
	return float(_c["jet_s"])


func _jet_tick(player: Node2D, body: Node2D) -> void:
	if jet_n <= 0:
		return
	if t < jet_t - float(_c["jet_lock_s"]): # segue o jogador até travar
		_aim_jet(body.global_position, lerp_angle(jet_a, (player.global_position - body.global_position).angle(), 0.12))
	elif jet_live():
		if _on_line(player.global_position):
			_hurt(player)
	elif t >= jet_t + _jet_s():
		jet_n -= 1
		jet_t = t + beat
		if jet_n > 0:
			_aim_jet(body.global_position, (player.global_position - body.global_position).angle())


## `p` está dentro do jato ou do raio (o trecho que desce da boca até o chão, 110 px, não fere)?
func _on_line(p: Vector2) -> bool:
	var d := Vector2.from_angle(jet_a)
	var off := p - Vector2(0, 14) - jet_from
	var along := off.dot(d)
	return along > 110.0 and along < jet_len + 8.0 and absf(off.dot(Vector2(-d.y, d.x))) < width * 0.5 + PLAYER_R * 0.4


func wave_r(i: int) -> float:
	return 50.0 + (t - wave_t[i]) * speed


## Meia abertura da onda, em rad: ela cresce, mas menos que o vão.
func wave_half(i: int) -> float:
	return minf(0.5, width / maxf(60.0, wave_r(i)) + 0.10)


func wave_hits(i: int, p: Vector2) -> bool:
	if t < wave_t[i]:
		return false
	var off := p - wave_o[i]
	var r := off.length()
	return absf(r - wave_r(i)) < 22.0 + PLAYER_R * 0.4 and absf(angle_difference(off.angle(), wave_a[i])) < wave_half(i) and wave_r(i) < reach


func _whirl_tick(delta: float, player: Node2D) -> void:
	if t < tele:
		return
	var p := player.global_position
	for i in range(whirl.size() - 1, -1, -1):
		whirl_left[i] -= delta
		if whirl_left[i] <= 0.0:
			whirl.remove_at(i)
			whirl_left.remove_at(i)
			continue
		var off := whirl[i] - arena.center
		var a := off.angle() + spin * speed / MOAT * delta
		whirl[i] = arena.center + Vector2.from_angle(a) * MOAT
		var to := whirl[i] - p
		var d := to.length()
		if d < float(_c["pull_r"]) and d > 4.0 and not _carried: # puxa, sem nunca vencer quem anda para longe
			player.global_position = ArenaGrid.push(p + to / d * float(_c["pull_px"]) * delta * (1.0 - d / float(_c["pull_r"])), PLAYER_R)
		if d < width + PLAYER_R * 0.4:
			_hurt(player)


func _dragon_tick(delta: float, player: Node2D) -> void:
	if t < tele:
		return
	var p := player.global_position
	for i in range(head.size() - 1, -1, -1):
		head_left[i] -= delta
		var want := (p - head[i]).angle()
		head_a[i] += clampf(angle_difference(head_a[i], want), -1.0, 1.0) * delta * float(_c["dragon_turn"])
		var weave := sin(t * 7.0 + float(i) * 2.0) * 0.55
		head[i] += Vector2.from_angle(head_a[i] + weave) * speed * delta
		var base := i * SEGS
		var lead := head[i]
		for s in SEGS: # os gomos seguem a cabeça
			var q := trail[base + s]
			var off := q - lead
			if off.length_squared() > 26.0 * 26.0:
				q = lead + off.normalized() * 26.0
				trail[base + s] = q
			lead = q
			if s < SEGS - 1 and p.distance_squared_to(q) < pow(19.0 + PLAYER_R * 0.4, 2.0):
				_hurt(player)
		if p.distance_squared_to(head[i]) < pow(27.0 + PLAYER_R * 0.4, 2.0):
			_hurt(player)
		if head_left[i] <= 0.0 or ArenaGrid.blocks(head[i], 10.0): # pedra e beira apagam
			Parts.burst(get_tree(), Parts.SPARK, head[i], 12, 200.0, 0.0, TAU, Color("b08cff"), 4.0, 0.5)
			Sfx.at(Sfx.BREAK, head[i])
			head.remove_at(i)
			head_a.remove_at(i)
			head_left.remove_at(i)
			for s in SEGS:
				trail.remove_at(base)


## Mergulha no fim do aviso; a sombra persegue, para (`lock_s`) e ele cai ali.
func _leap_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	if t < tele:
		return
	if not under and t < land_t:
		under = true
		body.visible = false
		body.set("taken_k", 0.0)
		Sfx.ui(Sfx.LAND)
		Parts.burst(get_tree(), Parts.SPARK, body.global_position, 18, 280.0, -PI * 0.5, 2.4, FOAM, 6.0, 0.6)
	if t < land_t:
		if t < land_t - lock_s:
			shade = shade.move_toward(_inside(player.global_position, 60.0), speed * delta)
		body.global_position = shade
		return
	if under:
		_surface()
		body.global_position = ArenaGrid.nearest_free(shade, 18.0)
		var dry := depth(shade) <= 0.0
		_say("moltres/eruption", 0.7)
		Cam.kick_in(get_tree(), 9.0)
		Parts.burst(get_tree(), Parts.SPARK, shade, 22, 330.0, -PI * 0.5, TAU, FOAM, 7.0, 0.7)
		if player.global_position.distance_squared_to(shade) < pow(width + PLAYER_R * 0.4, 2.0):
			_hurt(player)
		if dry:
			beach(b, float(_c["leap_beach_s"]), shade)


func _surface() -> void:
	under = false
	var b := battle()
	if b == null:
		return
	var body := b.get("body") as Node2D
	body.visible = true
	body.set("taken_k", 1.0)


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0 or _carried:
		return
	_hit_cd = 0.6
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)
