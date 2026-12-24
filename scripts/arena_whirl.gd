extends Node

## Arena das Ilhas Redemoinho: o Lugia (plano docs/plans/2026-12-24-johto.md, J14; números em data/legend_finales.json `arenas.whirl`).
## O disco é o fundo do Poço da Tempestade, com quatro redemoinhos ligados dois a dois pelo mesmo símbolo. A regra é a do mapa: o que
## entra num sai no outro. Vale para o jogador e para tudo que é do Lugia:
## - o Aeroblasto que pega um redemoinho no caminho sai pelo par, virado para o Lugia: ele se acerta e fica Exposto;
## - o Mergulho que persegue o jogador até a beira de um redemoinho o joga dentro dele: sai tonto no par, Exposto;
## - a Ressaca é engolida por cada redemoinho: atrás dele há uma faixa calma.
## O redemoinho que engoliu um golpe engasga por alguns segundos (parado, sem símbolo aceso). De tempos em tempos os pares trocam, com o
## mesmo aviso do mapa. As três penas voltam, uma por vez, girando num redemoinho: viajar por ele a solta (choque, gelo ou chama). As
## apanhadas no mapa vêm primeiro e tiram vida do Lugia (`hp_factor`). Todos os golpes são daqui (`cast: "arena"`), em arrays; o
## desenho dos golpes é do WhirlMoves e o do lugar, do WhirlArenaArt.

enum { NONE, AERO, BLADES, DIVE, SURGE, SONG, SPOUTS, EYE }
const IDS: Array[String] = ["", "aeroblast", "silver-feathers", "abyss-dive", "surge", "abyss-song", "waterspouts", "storm-eye"]
enum { RUN, FADE, STILL }
const PLAYER_R := 12.0
const SPOTS: Array[Vector2] = [Vector2(-392, -256), Vector2(392, -256), Vector2(392, 256), Vector2(-392, 256)] ## a partir do centro
## Par de cada redemoinho nas três ligações, e o símbolo (WhirlArt.EMBLEMS) de cada um dos dois pares.
const LINKS: Array[Array] = [[1, 0, 3, 2], [2, 3, 0, 1], [3, 2, 1, 0]]
const SIGNS: Array[Array] = [[5, 2], [3, 4], [0, 5]]
const GAPS := 5 ## aberturas de cada onda do Canto
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const STRIKE := preload("res://assets/audio/zapdos/strike.wav")
const BURST := preload("res://assets/audio/moltres/eruption.wav")
const FOAM := Color("dceaf4")

var arena: GymArena
var art: WhirlArenaArt
var fury := false
## Redemoinhos (mesma leitura do WhirlTide para o painel).
var part := RUN
var left := 0.0
var turn := 0
var angle := 0.0
var choke := PackedFloat32Array([0.0, 0.0, 0.0, 0.0]) ## s que cada um ainda fica engasgado
var riding := -1
var ride_t := 0.0
## Penas: s até cada uma voltar, a que está na água e onde.
var feather_t := PackedFloat32Array([0.0, 0.0, 0.0])
var feather := -1
var feather_at := -1
var fx_k := -1 ## pena solta agora (desenho)
var fx_t := 9.0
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
## Aeroblasto: até dois trechos (o segundo sai do par).
var aim_a := 0.0
var from := PackedVector2Array()
var goal := PackedVector2Array()
var gulp := -1 ## redemoinho que o engole
var back_hits := false ## o trecho de volta chega nele
var lock_s := 0.35
## Penas de Prata.
var blade_o := Vector2.ZERO
var blade_a := PackedFloat32Array()
var blade_t := PackedFloat32Array()
## Mergulho.
var under := false
var shade := Vector2.ZERO
var shade_a := 0.0
var land_t := 0.0
var caught := -1 ## redemoinho que o pegou
var dizzy := 0.0 ## s que ainda fica tonto (desenho)
## Ressaca.
var wall_a := PackedFloat32Array()
var wall_t := PackedFloat32Array()
var wall_g := PackedFloat32Array() ## meio da abertura, ao longo da parede
## Canto.
var ring_t := PackedFloat32Array()
var ring_a := PackedFloat32Array()
var song_o := Vector2.ZERO
## Trombas.
var spout_a := PackedFloat32Array()
var life := 6.0
## Olho da tempestade.
var eye := PackedVector2Array()
var body_at := Vector2.ZERO
## Checks.
var hits := 0
var rides := 0
var returns := 0
var catches := 0
var used := 0
var swaps := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _w: Dictionary = {}
var _f: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _cool := 0.0
var _burn_n := 0
var _burn_t := 0.0
var _stopped := false
var _moves: WhirlMoves
var _hud: WhirlHud
var _spots := PackedVector4Array()
var _ride_to := Vector2.ZERO
var _voice: AudioStreamPlayer
var _warm: LegendHazardArt


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	_w = cfg["whirl"]
	_f = cfg["feather"]
	a.own_warn = true
	casts.resize(IDS.size())
	lock_s = float(cfg["lock_s"])
	left = float(_w["run_s"])
	_spots.resize(4)
	for k in 3: # as apanhadas no mapa vêm logo, uma atrás da outra
		var n := WhirlTide.feathers.find(k)
		feather_t[k] = float(_f["ready_s"]) * float(n + 1) if n >= 0 else float(_f["late_s"]) + float(_f["ready_s"]) * float(k)
	art = WhirlArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	_moves = WhirlMoves.new()
	a.add_child(_moves)
	_moves.setup(self, a)
	_hud = WhirlHud.new()
	_hud.name = "WhirlHud"
	add_child(_hud)
	_hud.setup(self)
	# Os sombreadores comuns de perigo compilam no cartão, e não no meio do primeiro golpe (eram 0,7 s de travada).
	_warm = LegendHazardArt.new()
	_warm.set_elite_stage(0)
	_warm.prewarm(_hud.get("_root") as CanvasItem, PackedInt32Array([LegendHazardArt.GYM_FAMILY, LegendHazardArt.ELITE_FAMILY]))
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Sfx"
	_voice.volume_db = -7.0
	add_child(_voice)
	_show()


## A entrada esconde o painel (intro_whirl.gd): o aquecimento dos sombreadores de perigo passa para `host`, que está à vista.
func warm_on(host: CanvasItem) -> void:
	_warm = LegendHazardArt.new()
	_warm.set_elite_stage(0)
	_warm.prewarm(host, PackedInt32Array([LegendHazardArt.GYM_FAMILY, LegendHazardArt.ELITE_FAMILY]))


## Cada pena apanhada no mapa enfraquece o Lugia.
func hp_factor() -> float:
	return 1.0 - float(_f["boss_k"]) * float(WhirlTide.feathers.size())


func set_rage(on: bool) -> void:
	fury = on
	art.set_rage(on)


func stop() -> void:
	_stopped = true
	riding = -1
	feather = -1
	_burn_n = 0
	clear_attack()
	art.set_rage(false)


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


func at(k: int) -> Vector2:
	return arena.center + SPOTS[k]


func pair(k: int) -> int:
	return LINKS[turn % 3][k]


## Símbolo aceso no redemoinho `k` (índice de WhirlArt.EMBLEMS).
func symbol(k: int) -> int:
	return SIGNS[turn % 3][0 if k == 0 or pair(k) == 0 else 1]


## Gira, puxa e engole?
func open(k: int) -> bool:
	return part != STILL and choke[k] <= 0.0


func power() -> float:
	return clampf(left / float(_w["fade_s"]), 0.0, 1.0) if part == FADE else (0.0 if part == STILL else 1.0)


func way() -> float:
	return 1.0 if turn % 2 == 0 else -1.0


func until_swap() -> float:
	return left + (float(_w["fade_s"]) + float(_w["still_s"]) if part == RUN else (float(_w["still_s"]) if part == FADE else 0.0))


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
		_show()
		return
	_warm = null
	var body := b.get("body") as Node2D
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_cool = maxf(0.0, _cool - delta)
	dizzy = maxf(0.0, dizzy - delta)
	fx_t += delta
	_whirl_tick(delta)
	_feather_tick(delta)
	if _burn_n > 0: # a chama queima aos poucos: cada golpe num líder tem teto (Gyms.hit_cap_pct)
		_burn_t -= delta
		if _burn_t <= 0.0:
			_burn_t = 0.5
			_burn_n -= 1
			body.call("hurt", float(body.get("max_hp")) * float(_f["burn_k"]), "Pena da Chama")
			fx_k = 2
			fx_t = minf(fx_t, 0.45)
	_player_tick(delta, player, body, b)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, body, b)
	body_at = body.global_position
	_show()


func _show() -> void:
	for k in 4:
		_spots[k] = Vector4(SPOTS[k].x * 0.5, SPOTS[k].y * 0.5, float(symbol(k)), 1.0 if open(k) and not _stopped else 0.0)
	var m := arena.floor_material()
	m.set_shader_parameter(&"wl_spot", _spots)
	m.set_shader_parameter(&"wl_turn", angle)


# ---------------------------------------------------------------- redemoinhos

func _whirl_tick(delta: float) -> void:
	angle = fposmod(angle + delta * float(_w["spin"]) * power() * way(), TAU * 100.0)
	for k in 4:
		choke[k] = maxf(0.0, choke[k] - delta)
	if what == AERO or under or riding >= 0: # a troca espera o golpe que depende dela
		return
	left -= delta
	if left > 0.0:
		return
	part = (part + 1) % 3
	match part:
		FADE:
			left = float(_w["fade_s"])
			_announce("Os redemoinhos vão trocar de par", 1.8)
		STILL:
			left = float(_w["still_s"])
		RUN:
			left = float(_w["run_s"])
			turn += 1
			swaps += 1


func _player_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	var p := player.global_position
	if riding >= 0:
		var whole := float(_w["ride_s"])
		ride_t += delta
		var u := clampf(ride_t / whole, 0.0, 1.0)
		player.global_position = at(riding).lerp(_ride_to, u * u * (3.0 - 2.0 * u))
		player.set("velocity", Vector2.ZERO)
		if ride_t >= whole:
			var was := riding
			riding = -1
			_cool = 0.6
			player.global_position = _ride_to
			player.call("grace", float(_w["grace_s"]))
			Sfx.ui(Sfx.CONFIRM)
			Parts.burst(get_tree(), Parts.SPARK, _ride_to, 12, 240.0, -PI * 0.5, TAU, FOAM, 6.0, 0.5)
			if feather >= 0 and feather_at == was:
				_release(body, b)
		return
	if _cool > 0.0:
		return
	for k in 4:
		var off := at(k) - p
		var d := off.length()
		if d > float(_w["pull_r"]) or not open(k):
			continue
		if d < float(_w["core_r"]):
			riding = k
			ride_t = 0.0
			rides += 1
			_ride_to = exit_of(pair(k))
			player.call("grace", float(_w["ride_s"]) + float(_w["grace_s"]))
			player.set("hide_t", float(_w["ride_s"]))
			player.set("daze_t", float(_w["ride_s"]))
			Sfx.ui(Sfx.LAND)
		elif d > 1.0:
			var u := 1.0 - d / float(_w["pull_r"])
			var dir := off / d
			player.global_position = ArenaGrid.push(p + (dir * float(_w["pull_px"]) + Vector2(dir.y, -dir.x) * way() * float(_w["drag_px"])) * u * power() * delta, PLAYER_R)
		return


## Onde o redemoinho `k` larga quem chega: do lado do centro, fora do puxão.
func exit_of(k: int) -> Vector2:
	return ArenaGrid.nearest_free(at(k) - SPOTS[k].normalized() * (float(_w["pull_r"]) + 34.0), 16.0)


# ---------------------------------------------------------------- penas

func _feather_tick(delta: float) -> void:
	for k in 3:
		if k != feather:
			feather_t[k] = maxf(0.0, feather_t[k] - delta)
	if feather >= 0 or riding >= 0:
		return
	for k in 3:
		if feather_t[k] <= 0.0:
			feather = k
			feather_at = Rng.elite.randi_range(0, 3)
			_announce("A %s caiu num redemoinho: viaje por ele!" % WhirlTide.FEATHER_NAMES[k], 2.6)
			Sfx.ui(Sfx.LEVELUP)
			return


## Solta a pena: choque (larga tudo e fica Exposto), gelo (a água dos golpes congela e ele fica preso) ou chama (queima).
func _release(body: Node2D, b: Node) -> void:
	var k := feather
	used += 1
	feather = -1
	feather_at = -1
	feather_t[k] = float(_f["back_s"])
	fx_k = k
	fx_t = 0.0
	var brain := b.get("brain") as Node
	Cam.kick_in(get_tree(), 6.0)
	match k:
		0:
			clear_attack()
			brain.call("stagger", float(_f["shock_s"]))
			_say(STRIKE, 1.1)
			_announce("CHOQUE! Ataque agora", 2.0)
		1:
			clear_attack()
			brain.call("halt")
			brain.set("_rest", float(_f["ice_s"]) + 0.8)
			body.set("hold_t", float(_f["ice_s"]))
			body.set("taken_k", 1.0)
			Sfx.ui(Sfx.BREAK)
			_announce("GELO! A água para e ele fica preso", 2.0)
		2:
			_burn_n = int(_f["burn_n"])
			_burn_t = 0.0
			_say(BURST, 1.2)
			_announce("CHAMA! O Lugia perde %d%% de vida" % roundi(float(_f["burn_k"]) * float(_f["burn_n"]) * 100.0), 2.0)


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var k := IDS.find(mv.id)
	if what != NONE or player == null or k <= NONE or dizzy > 0.0 or riding >= 0:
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
	reach = mv.len
	life = mv.life
	spin = 1.0 if rng.randf() < 0.5 else -1.0
	match k:
		AERO:
			aim_a = to_p.angle()
			_trace(o)
		BLADES: # leques alternados: o vão de um é o rumo do outro
			blade_o = o
			for w in maxi(1, mv.waves):
				for i in n:
					blade_a.append(to_p.angle() + (float(i) - float(n - 1) * 0.5 + (0.5 if w % 2 == 1 else 0.0)) * mv.spread)
					blade_t.append(tele + beat * float(w))
			act = beat * float(maxi(1, mv.waves) - 1) + reach / speed
		DIVE:
			shade = o
			shade_a = to_p.angle()
			caught = -1
			land_t = tele + act
			act += 0.5
		SURGE: # paredes de água que atravessam o disco, uma de cada lado, com uma abertura
			var side := roundf(to_p.angle() / (PI * 0.5)) * PI * 0.5
			for i in n:
				var a := side + (PI * 0.5 * spin if i % 2 == 1 else 0.0)
				wall_a.append(a)
				wall_t.append(tele + beat * float(i))
				wall_g.append(clampf((p - arena.center).dot(Vector2.from_angle(a + PI * 0.5)) + (130.0 + rng.randf() * 60.0) * (1.0 if rng.randf() < 0.5 else -1.0), -520.0, 520.0))
			act = beat * float(n - 1) + arena.radius * 2.0 / speed
		SONG:
			song_o = o
			var base := to_p.angle() + TAU / float(GAPS) * 0.5
			for i in n:
				ring_t.append(tele + beat * float(i))
				ring_a.append(base + (mv.spread * spin if i % 2 == 1 else 0.0))
			act = beat * float(n - 1) + reach / speed
		SPOUTS:
			for i in n:
				spout_a.append(to_p.angle() + TAU * (float(i) + 0.5) / float(n))
			act = life
		EYE: # dois olhos de calma: um perto do jogador, outro na saída de um redemoinho longe dele
			var a := rng.randf() * TAU
			var near := p
			for q in 12:
				near = p + Vector2.from_angle(a + TAU * float(q) / 12.0) * 250.0
				if near.distance_to(arena.center) < arena.radius - 150.0 and not ArenaGrid.blocks(near, 60.0):
					break
			eye.append(near)
			var far := 0
			for q in range(1, 4):
				if at(q).distance_squared_to(near) > at(far).distance_squared_to(near):
					far = q
			eye.append(exit_of(far))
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
	from.clear()
	goal.clear()
	gulp = -1
	back_hits = false
	blade_a.clear()
	blade_t.clear()
	wall_a.clear()
	wall_t.clear()
	wall_g.clear()
	ring_t.clear()
	ring_a.clear()
	spout_a.clear()
	eye.clear()
	caught = -1


func _attack_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	var p := player.global_position
	match what:
		AERO:
			_aero_tick(delta, player, body, b)
		BLADES:
			for i in blade_a.size():
				if t >= blade_t[i] and p.distance_squared_to(blade_at(i)) < pow(width * 0.5 + PLAYER_R * 0.4, 2.0) and (t - blade_t[i]) * speed < reach:
					_hurt(player)
		DIVE:
			_dive_tick(delta, player, body, b)
		SURGE:
			for i in wall_a.size():
				if wall_hits(i, p):
					_hurt(player)
		SONG:
			for i in ring_t.size():
				if ring_hits(i, p):
					_hurt(player)
		SPOUTS:
			if t >= tele and t < tele + life:
				for i in spout_a.size():
					if p.distance_squared_to(spout_at(i, t)) < pow(width * 0.5 + PLAYER_R * 0.4, 2.0):
						_hurt(player)
		EYE:
			if t >= tele and t - delta < tele:
				Sfx.ui(Sfx.QUAKE)
				Cam.kick_in(get_tree(), 9.0)
			if t >= tele and t < tele + 0.35 and not calm(p):
				_hurt(player)
	if what != NONE and t >= tele + act:
		clear_attack()


func _say(sound: AudioStream, pitch: float) -> void:
	_voice.stream = sound
	_voice.pitch_scale = pitch
	_voice.play()


## Caminho do Aeroblasto a partir do corpo em `o`: para na pedra, na beira ou num redemoinho aberto; do par, volta para ele.
func _trace(o: Vector2) -> void:
	from.clear()
	goal.clear()
	gulp = -1
	back_hits = false
	var d := Vector2.from_angle(aim_a)
	var len_ := 60.0
	while len_ < reach:
		var q := o + d * len_
		if ArenaGrid.blocks(q, 6.0):
			break
		if len_ > 130.0:
			for k in 4:
				if open(k) and q.distance_squared_to(at(k)) < pow(float(_w["gulp_r"]), 2.0):
					gulp = k
		if gulp >= 0:
			break
		len_ += 10.0
	from.append(o)
	goal.append(o + d * len_)
	if gulp < 0:
		return
	goal[0] = at(gulp)
	var j := pair(gulp)
	var back := o - at(j)
	var whole := back.length()
	var bd := back / maxf(1.0, whole)
	var far := 40.0
	while far < whole and not ArenaGrid.blocks(at(j) + bd * far, 6.0):
		far += 10.0
	from.append(at(j))
	goal.append(at(j) + bd * minf(far, whole))
	back_hits = far >= whole


func on_beam(p: Vector2, extra := PLAYER_R * 0.4) -> bool:
	for i in from.size():
		var q := Geometry2D.get_closest_point_to_segment(p, from[i], goal[i])
		if q.distance_squared_to(p) < pow(width * 0.5 + extra, 2.0) and (i > 0 or p.distance_squared_to(from[0]) > 50.0 * 50.0):
			return true
	return false


func _aero_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	if t < tele - lock_s: # segue o jogador até travar
		aim_a = lerp_angle(aim_a, (player.global_position - body.global_position).angle(), 0.10)
		_trace(body.global_position)
		return
	if t < tele:
		return
	if t - delta < tele:
		_say(STRIKE, 0.55)
		Cam.kick_in(get_tree(), 5.0)
	if on_beam(player.global_position):
		_hurt(player)
	if gulp >= 0 and back_hits and t >= tele + 0.28:
		returns += 1
		var k := gulp
		var j := pair(gulp)
		clear_attack()
		choke[k] = float(_w["choke_s"])
		choke[j] = float(_w["choke_s"])
		_expose(b, float(_c["return_s"]), body.global_position)
		_announce("O AEROBLASTO VOLTOU NELE! Ataque agora", 2.4)


func _expose(b: Node, secs: float, where: Vector2) -> void:
	dizzy = secs
	(b.get("brain") as Node).call("stagger", secs)
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 8.0)
	Parts.burst(get_tree(), Parts.SPARK, where, 18, 300.0, -PI * 0.5, TAU, FOAM, 6.0, 0.7)


func blade_at(i: int) -> Vector2:
	return blade_o + Vector2.from_angle(blade_a[i]) * (46.0 + maxf(0.0, t - blade_t[i]) * speed)


## A frente da parede `i`, a partir do centro, ao longo do rumo dela.
func wall_front(i: int) -> float:
	return -arena.radius + (t - wall_t[i]) * speed


## A parede `i` tem água no ponto `s` (ao longo dela) quando a frente está em `front`?
func wall_solid(i: int, s: float, front: float) -> bool:
	if absf(s - wall_g[i]) < width * 0.5:
		return false
	var d := Vector2.from_angle(wall_a[i])
	var n := Vector2(-d.y, d.x)
	for k in 4: # atrás de um redemoinho, a faixa calma
		if SPOTS[k].dot(d) < front and absf(s - SPOTS[k].dot(n)) < float(_w["calm_w"]) * 0.5:
			return false
	return true


func wall_hits(i: int, p: Vector2) -> bool:
	if t < wall_t[i]:
		return false
	var off := p - arena.center
	var d := Vector2.from_angle(wall_a[i])
	var front := wall_front(i)
	return absf(off.dot(d) - front) < 20.0 + PLAYER_R * 0.4 and wall_solid(i, off.dot(Vector2(-d.y, d.x)), front)


func ring_r(i: int) -> float:
	return 60.0 + (t - ring_t[i]) * speed


## Ângulo de `a` até a abertura mais perto da onda `i`.
func ring_gap(i: int, a: float) -> float:
	var one := TAU / float(GAPS)
	return absf(fposmod(a - ring_a[i] + one * 0.5, one) - one * 0.5)


func ring_hits(i: int, p: Vector2) -> bool:
	if t < ring_t[i]:
		return false
	var off := p - song_o
	return absf(off.length() - ring_r(i)) < 13.0 + PLAYER_R * 0.4 and ring_r(i) < reach and ring_gap(i, off.angle()) > width


## Lugar da tromba `i` no instante `when`: roda e respira entre a beira e o meio.
func spout_at(i: int, when: float) -> Vector2:
	var u := maxf(0.0, when - tele)
	var r := lerpf(560.0, 170.0, 0.5 - 0.5 * cos(u * 1.05))
	return arena.center + Vector2.from_angle(spout_a[i] + spin * u * speed) * r


## `p` está dentro de um olho da tempestade?
func calm(p: Vector2) -> bool:
	for e in eye:
		if p.distance_squared_to(e) < pow(width - PLAYER_R * 0.4, 2.0):
			return true
	return false


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


## Mergulha no fim do aviso; o vulto persegue, para (`dive_lock_s`) e ele irrompe ali, ou é engolido.
func _dive_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	if t < tele:
		return
	if not under and t < land_t:
		under = true
		body.visible = false
		body.set("taken_k", 0.0)
		Sfx.ui(Sfx.LAND)
		Parts.burst(get_tree(), Parts.SPARK, body.global_position, 18, 280.0, -PI * 0.5, 2.4, FOAM, 6.0, 0.6)
	if t < land_t:
		if t < land_t - float(_c["dive_lock_s"]):
			var to := _inside(player.global_position, 60.0)
			if to.distance_squared_to(shade) > 16.0:
				shade_a = lerp_angle(shade_a, (to - shade).angle(), 0.12)
			shade = shade.move_toward(to, speed * delta)
		elif caught < 0:
			for k in 4: # parou na beira de um redemoinho aberto: a água o pega
				if open(k) and shade.distance_to(at(k)) < float(_w["catch_r"]):
					caught = k
		if caught >= 0:
			shade_a += delta * 9.0 * way()
			shade = shade.lerp(at(caught), 0.08)
		body.global_position = shade
		return
	if not under:
		return
	var k := caught
	_surface()
	if k >= 0:
		catches += 1
		var j := pair(k)
		choke[k] = float(_w["choke_s"])
		choke[j] = float(_w["choke_s"])
		body.global_position = exit_of(j)
		clear_attack()
		_expose(b, float(_c["catch_s"]), body.global_position)
		_announce("O REDEMOINHO O PEGOU! Ataque agora", 2.4)
		return
	body.global_position = ArenaGrid.nearest_free(shade, 18.0)
	_say(BURST, 0.75)
	Cam.kick_in(get_tree(), 9.0)
	Parts.burst(get_tree(), Parts.SPARK, shade, 22, 330.0, -PI * 0.5, TAU, FOAM, 7.0, 0.7)
	if player.global_position.distance_squared_to(shade) < pow(width + PLAYER_R * 0.4, 2.0):
		_hurt(player)


func _surface() -> void:
	under = false
	var b := battle()
	if b == null:
		return
	var body := b.get("body") as Node2D
	body.visible = true
	body.set("taken_k", 1.0)


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0 or riding >= 0:
		return
	_hit_cd = 0.6
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)
