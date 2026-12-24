extends Node

## Arena da Jasmine, final do Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9; números em data/legend_finales.json
## `arenas.olivine`). O alto do farol: a lanterna no meio e quatro espelhos nas quinas. A regra do mapa volta: os fachos param numa dupla
## de espelhos por vez, o jogador vira os espelhos e a luz concentrada em cima do Pokémon enche o calor da armadura; cheia, ele fica
## Exposto. No facho cru ele fica polido e leva menos dano. O Steelix em fúria se enrola na lanterna: blindado, com a luz presa nos
## quatro espelhos; três deles apontados para o meio derretem a armadura e o Exposto é longo. Todos os golpes são daqui
## (`cast: "arena"`), em poucas formas guardadas em arrays: pontos que caem ou brotam, coisas que voam, investidas do corpo, e as formas
## únicas (triângulo, cauda, escavar, abraço, enrolar). O desenho é do OlivineMoves.

enum { NONE, MAGNET, TRI, VOLT, WING, RAIN, RETURN, SPIKES, SPIN, PLATES, TAIL, DIG, BIND, COIL }
const IDS: Array[String] = ["", "magnet-bomb", "tri-arc", "electro-ball", "steel-wing", "feather-rain", "feather-return", "spikes",
	"rapid-spin", "shell-plates", "iron-tail", "dig", "iron-bind", "coil-lens"]
enum { HORSESHOE, BLADE, PLATE, ROCK, SLAM } ## pontos
enum { BOLT, FEATHER } ## o que voa
const PLAYER_R := 12.0
const THORNS := 26 ## espinhos no chão ao mesmo tempo
const COIL_N := 12 ## gomos em volta da lanterna
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const GOLD := Color("ffe08a")
const STEEL := Color("aabeca")

var arena: GymArena
# --- luz (o que OlivineBeamView, OlivineMarks, OlivineMirrorView e OlivineHud leem) ---
var light := OlivineLight.new()
var lamp := OlivineLamp.new()
var grip := OlivineGrip.new()
var version := 0
var dim := 0.0
var raw_half := 28.0
var gold_half := 24.0
var spill := 0.0
var dial_r := 146.0
var lamp_drop := 14.0
var mirror_foot := Vector2(0, 32)
var mirror_mid := Vector2(0, -108)
# --- armadura ---
var heat := 0.0 ## 0 a 1
var heat_rest := 0.0 ## s até a armadura esquentar de novo
var on_lv := -1 ## nível da luz no Pokémon agora (0: facho cru, polido)
var melt := 0.0 ## Steelix enrolado: 0 a 1
var aimed := 0 ## espelhos apontados para a lanterna
# --- golpe em curso ---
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
var thorn := PackedVector2Array() ## espinhos: ficam depois do golpe
var thorn_t := PackedFloat32Array() ## s que faltam; acima de `thorn_len`, ainda no ar
var thorn_len := 10.0
var thorn_r := 17.0
var dash_from := Vector2.ZERO
var dash_dir := Vector2.RIGHT
var dash_len := 0.0
var dash_free := 0.0 ## px até a beira ou a primeira peça
var dash_t := 0.0 ## instante em que a corrida em curso sai
var dash_s := 0.3
var dash_left := 0
var width := 40.0
var size := 0.0 ## raio da forma única agora
var spin := 0.0 ## giro da forma única agora
var gap := 0.0 ## vão do abraço, em rad
# --- checks ---
var hits := 0
var melts := 0 ## Exposto pela luz
var coils := 0 ## armaduras derretidas com o Steelix enrolado
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _thorn_cd := 0.0
var _stopped := false
var _clock := 0.0
var _r0 := 0.0
var _r1 := 0.0
var _turn := 0.0
var _back := 0.0
var _slam := 0.0
var _hidden := false
var _views: Array[Node] = []
var _hud: OlivineHud


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	casts.resize(IDS.size())
	var at_ := PackedVector2Array()
	for p: Array in cfg["pillars"]:
		at_.append(a.center + Vector2(float(p[0]) + 1.0, float(p[1]) + 1.0) * 32.0 - Vector2(16, 16))
	# Na ordem dos `pillars`: sudeste, sudoeste, noroeste, nordeste. Cada um aponta para o vizinho; dois já formam uma corrente.
	light.core = a.center
	light.core_r = 74.0
	light.setup(at_, PackedInt32Array([6, 0, 2, 4]), _open)
	raw_half = float(cfg["lamp"]["raw_half"])
	gold_half = float(cfg["lamp"]["gold_half"])
	lamp.setup(cfg["lamp"], 2)
	grip.setup(light, cfg["mirror"], Vector2.ZERO)
	var mat := a.floor_material()
	mat.set_shader_parameter("art", preload("res://assets/arena/olivine/crest.png"))
	mat.set_shader_parameter("oliv_house", OlivineArt.HOUSE)
	retrace()
	for n: Node2D in [OlivineBeamView.new(), OlivineMarks.new(), OlivineMoves.new()]:
		a.add_child(n)
		n.call("setup", self)
	_hud = OlivineHud.new()
	_hud.name = "OlivineHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


## As peças que têm frente e trás vão no mundo, na ordem de Y dos corpos.
func _build() -> void:
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if world == null:
		return
	var tower := Sprite2D.new()
	tower.texture = OlivineArt.ART
	tower.region_enabled = true
	tower.region_rect = OlivineArt.region(OlivineArt.Piece.LANTERN)
	tower.centered = false
	tower.offset = -OlivineArt.FOOT
	tower.scale = Vector2(2, 2)
	tower.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tower.position = arena.center + Vector2(0, lamp_drop)
	world.add_child(tower)
	var lens := OlivineLampView.new()
	world.add_child(lens)
	lens.setup(self)
	_views.append(tower)
	_views.append(lens)
	for m in light.at.size():
		var v := OlivineMirrorView.new()
		world.add_child(v)
		v.setup(self, m)
		_views.append(v)


func _exit_tree() -> void:
	for v in _views:
		if is_instance_valid(v):
			v.queue_free()


func _open(p: Vector2) -> bool:
	return p.distance_squared_to(arena.center) < pow(arena.radius - ArenaGrid.RING, 2.0)


func set_rage(_on: bool) -> void:
	pass


func stop() -> void:
	_stopped = true
	grip.drop()
	thorn.clear()
	thorn_t.clear()
	clear_attack()


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


## Aviso do painel.
func tip() -> String:
	return "APONTE 3 ESPELHOS PARA A LANTERNA|%d de 3: a luz derrete o Steelix" % mini(aimed, 3) if coiled() else ""


func coiled() -> bool:
	return what == COIL and t >= tele


## Rumo do espelho `m` até a lanterna.
func to_core(m: int) -> int:
	return posmod(roundi((light.core - light.at[m]).angle() / (PI / 4.0)), 8)


func retrace() -> void:
	version += 1
	light.clear()
	if coiled(): # a luz ficou presa nos espelhos: cada um brilha sozinho
		for m in light.at.size():
			light.shine_from(m, 1)
		return
	if lamp.swing > 0.0:
		return
	light.shine(lamp.bearing)
	light.shine((lamp.bearing + 4) % 8)


func _physics_process(delta: float) -> void:
	SiteBoon.tick(delta)
	if _stopped:
		return
	_clock += delta
	var b := battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")):
		clear_attack()
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_lamp_tick(delta)
	if grip.tick(delta, player, version):
		var m := grip.near
		retrace()
		Sfx.at(Sfx.TEMPLE_CREAK, light.at[m])
		Parts.burst(get_tree(), Parts.SPARK, light.at[m] + Vector2(0, -70), 7, 150.0, float(light.dir[m]) * PI / 4.0, 1.0, GOLD, 3.0, 0.35)
	if b == null:
		clear_attack()
		heat = 0.0
		heat_rest = 0.0
		return
	var body := b.get("body") as Node2D
	_armor_tick(delta, body, b)
	_thorn_tick(delta, player)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, body, b)


func _lamp_tick(delta: float) -> void:
	var want := 1.0 if coiled() else 0.0
	if dim != want:
		dim = move_toward(dim, want, delta / 0.6)
		arena.floor_material().set_shader_parameter("dark", floorf(dim * 5.0) / 5.0)
	match lamp.tick(delta):
		OlivineLamp.WARN:
			Sfx.at(Sfx.CLICK, light.core)
		OlivineLamp.SWING, OlivineLamp.STOP:
			retrace()


# ---------------------------------------------------------------- a luz contra a armadura

func _armor_tick(delta: float, body: Node2D, b: Node) -> void:
	var brain := b.get("brain") as Node
	var c: Dictionary = _c["heat"]
	heat_rest = maxf(0.0, heat_rest - delta)
	var free := not bool(brain.call("exposed"))
	if coiled():
		on_lv = -1
		aimed = 0
		for m in light.at.size():
			if light.dir[m] == to_core(m):
				aimed += 1
		melt = clampf(melt + (delta / float(_c["coil"]["melt_s"]) if aimed >= 3 else -delta * 0.5), 0.0, 1.0)
		_taken(brain, body, float(_c["coil"]["armor"]))
		if melt >= 1.0:
			coils += 1
			_uncoil(body)
			_expose(b, body, float(_c["coil"]["expose_s"]))
		return
	on_lv = -1 if _hidden else light.lit(body.global_position + Vector2(0, -6), raw_half + float(body.get("radius")) * 0.5, gold_half + float(body.get("radius")) * 0.6)
	if not free:
		return
	_taken(brain, body, float(c["polish"]) if on_lv == 0 else 1.0)
	if on_lv > 0 and heat_rest <= 0.0:
		heat = minf(1.0, heat + delta * float(c["rate"][on_lv - 1]))
		if heat >= 1.0:
			melts += 1
			_expose(b, body, float(c["expose_s"]))
	else:
		heat = maxf(0.0, heat - delta * float(c["cool"]))


## Dano que o corpo leva fora do Exposto.
func _taken(brain: Node, body: Node2D, k: float) -> void:
	if float(brain.get("_taken_base")) != k:
		brain.set("_taken_base", k)
		body.set("taken_k", k)


func _expose(b: Node, body: Node2D, secs: float) -> void:
	clear_attack()
	heat = 0.0
	heat_rest = float(_c["heat"]["again_s"])
	var brain := b.get("brain") as Node
	brain.set("_taken_base", 1.0)
	brain.call("stagger", secs)
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 6.0)
	Parts.burst(get_tree(), Parts.SPARK, body.global_position + Vector2(0, -24), 22, 300.0, -PI * 0.5, TAU, Color("ff9a4a"), 4.0, 0.7)
	Parts.burst(get_tree(), Parts.DUST, body.global_position, 10, 120.0, -PI * 0.5, 2.0, Color("ffd9b0"), 9.0, 0.7)


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if what != NONE or player == null:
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
	tele = tele_s
	beat = mv.beat
	act = mv.act
	width = mv.width
	gap = mv.gap
	_turn = (1.0 if rng.randf() < 0.5 else -1.0) * maxf(mv.spin, mv.gap_spin)
	match kind:
		MAGNET: # um no jogador, os outros em espiral em volta
			for k in n:
				var q := p if k == 0 else p + Vector2.from_angle(TAU * float(k) / float(n) * 2.0 + 0.7) * (92.0 + 26.0 * float(k % 4))
				_spot(_inside(q, 40.0), tele + beat * float(k), mv.r, HORSESHOE, 0.0)
			act = beat * float(n - 1) + 0.25
		TRI:
			at = _inside(p, 60.0)
			size = mv.r
			spin = rng.randf() * TAU
		VOLT: # leques com um vão entre as bolas; o segundo cobre o vão do primeiro
			for w in mv.waves:
				for k in n:
					var a := to_p.angle() + (float(k) - float(n - 1) * 0.5) * mv.spread + (mv.spread * 0.5 if w % 2 == 0 else 0.0)
					_shot(o + Vector2(0, -14), Vector2.from_angle(a) * mv.speed, tele + beat * float(w), mv.r, BOLT, mv.len)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		WING, SPIN:
			dash_left = n
			dash_len = mv.len
			dash_s = mv.len / mv.speed
			_aim_dash(o, to_p, tele)
			act = dash_s + (beat + dash_s) * float(n - 1)
		RAIN: # fileiras de penas atravessadas, uma depois da outra; a do meio cai deslocada
			var side := Vector2(-to_p.y, to_p.x)
			for w in mv.waves:
				for k in n:
					var q := p + to_p * (float(w) - 1.0) * 92.0 + side * ((float(k) - float(n - 1) * 0.5) * mv.spread + (mv.spread * 0.5 if w % 2 == 1 else 0.0))
					if _free(q):
						_spot(q, tele + beat * float(w), mv.r, BLADE, 0.0)
			act = beat * float(mv.waves - 1) + 0.3
		RETURN:
			at = o + Vector2(0, -14)
			_back = act
			for k in n:
				var a := to_p.angle() + (float(k) - float(n - 1) * 0.5) * mv.spread
				_shot(at, Vector2.from_angle(a) * mv.speed, tele, mv.r, FEATHER, 1.0e6)
		SPIKES:
			at = o
			thorn_len = mv.life
			thorn_r = mv.r
			for k in n:
				var a := TAU * float(k) / float(n) + 0.3 * float(k % 2)
				var q := _inside(p + Vector2.from_angle(a) * (74.0 + 74.0 * float(k % 3)), 30.0)
				if not _free(q):
					continue
				if thorn.size() >= THORNS:
					thorn.remove_at(0)
					thorn_t.remove_at(0)
				thorn.append(q)
				thorn_t.append(thorn_len + tele + beat * float(k))
			act = beat * float(n)
		PLATES: # oito fileiras de lascas que correm do corpo para fora; a segunda leva sai entre as da primeira
			at = o
			for w in mv.waves:
				for d in 8:
					var a := TAU * (float(d) + 0.5 * float(w % 2)) / 8.0
					for k in n:
						var q := o + Vector2.from_angle(a) * (70.0 + mv.spread * float(k))
						if _free(q):
							_spot(q, tele + (tele * 0.8 + beat * float(n)) * float(w) + beat * float(k), mv.r, PLATE, a)
			act = (tele * 0.8 + beat * float(n)) * float(mv.waves - 1) + beat * float(n) + 0.3
		TAIL:
			dash_left = n
			dash_len = mv.len
			at = o
			dash_dir = to_p
			act = 0.35 + beat * float(n - 1)
		DIG:
			at = o
			_r0 = mv.speed
			_r1 = mv.r
			_slam = mv.spread
			dash_left = n
			act = 0.4 + 0.35
		BIND:
			at = _inside(p, 110.0)
			_r0 = mv.r0
			_r1 = mv.r1
			dash_left = n
			size = _r0
			spin = rng.randf() * TAU
		COIL:
			at = o
			_r0 = mv.r
			melt = 0.0
			_slam = tele + 0.9
	what = kind
	t = 0.0
	casts[kind] += 1
	Sfx.ui(Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	var was := what
	what = NONE
	t = 0.0
	melt = 0.0
	aimed = 0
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
	if _hidden:
		_show(true)
	if was == COIL and lamp.hold:
		lamp.hold = false
		lamp.rest()
		retrace()


## Some e volta (Escavar).
func _show(on: bool) -> void:
	_hidden = not on
	var b := battle()
	if b != null:
		(b.get("body") as Node2D).visible = on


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


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


func _free(p: Vector2) -> bool:
	return p.distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(p, 8.0)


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
		if shot_kind[i] == FEATHER: # vai, para no ar e volta para a mão dela
			var u := (t - shot_t[i]) / _back
			shot[i] = at + shot_v[i] * _back * 0.5 * 1.27 * sin(minf(1.0, u) * PI)
			if u >= 1.0:
				_break_shot(i)
				continue
		else:
			var step := shot_v[i] * delta
			shot[i] += step
			shot_run[i] -= step.length()
		if p.distance_squared_to(shot[i] + Vector2(0, 14)) < pow(shot_r[i] + PLAYER_R * 0.6, 2.0):
			_hurt(player)
		if shot_kind[i] == BOLT and (shot_run[i] <= 0.0 or ArenaGrid.blocks(shot[i], 10.0)):
			_break_shot(i)
	match what:
		TRI:
			spin += _turn * delta * (1.0 if t >= tele else 0.25)
			if t >= tele:
				for k in 3:
					if _near_line(p, corner(k), corner((k + 1) % 3), width * 0.5):
						_hurt(player)
		WING, SPIN:
			_dash_tick(player, body)
		TAIL:
			var k := tail_at()
			var u := t - tele - beat * float(k)
			if t >= tele and spot_done.size() <= k and k < dash_left:
				spot_done.append(1)
				Sfx.ui(Sfx.BREAK)
				Cam.kick_in(get_tree(), 6.0)
				for q in 5:
					Parts.burst(get_tree(), Parts.DUST, at + dash_dir * (90.0 + 84.0 * float(q)), 5, 170.0, -PI * 0.5, TAU, STEEL, 8.0, 0.5)
			if t >= tele and u < 0.14 and k < dash_left and _near_line(p, at + dash_dir * 40.0, at + dash_dir * dash_len, width * 0.5):
				_hurt(player)
			elif t >= tele and u > 0.3 and k + 1 < dash_left: # a cauda sobe e mira de novo
				dash_dir = (p - at).normalized()
		DIG:
			_dig_tick(delta, player, body)
		BIND:
			spin += _turn * delta
			size = lerpf(_r0, _r1, clampf((t - tele) / (act * 0.8), 0.0, 1.0))
			if t >= tele:
				var off := p - at
				if absf(off.length() - size) < width * 0.5 + PLAYER_R * 0.5 and absf(angle_difference(off.angle(), spin)) > gap * 0.5:
					_hurt(player)
		COIL:
			_coil_tick(player, body)
	if t >= tele + act:
		if what == COIL: # ninguém derreteu: ele se solta e estala os gomos para fora
			_uncoil(body)
		clear_attack()


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.6
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)


func _near_line(p: Vector2, a: Vector2, b: Vector2, half: float) -> bool:
	return p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < pow(half + PLAYER_R * 0.6, 2.0)


func _land(i: int) -> void:
	var o := spot[i]
	if spot_kind[i] == BLADE or spot_kind[i] == PLATE:
		if i % 4 == 0:
			Sfx.at(Sfx.SHAKE, o)
		Parts.burst(get_tree(), Parts.DEBRIS, o, 3, 130.0, -PI * 0.5, 1.6, STEEL, 3.0, 0.4, o.y + 4.0)
		return
	Sfx.at(Sfx.LAND, o)
	Cam.kick_in(get_tree(), 4.0 if spot_kind[i] == SLAM else 2.0)
	Parts.burst(get_tree(), Parts.DUST, o, 7, 150.0, -PI * 0.5, TAU, Color("a2b2bc"), 8.0, 0.5)
	Parts.burst(get_tree(), Parts.DEBRIS, o, 5, 200.0, -PI * 0.5, 2.6, STEEL, 4.0, 0.6, o.y + 6.0)


func _break_shot(i: int) -> void:
	Parts.burst(get_tree(), Parts.SPARK, shot[i], 4, 120.0, 0.0, TAU, GOLD, 2.0, 0.3)
	shot.remove_at(i)
	shot_v.remove_at(i)
	shot_t.remove_at(i)
	shot_r.remove_at(i)
	shot_kind.remove_at(i)
	shot_run.remove_at(i)


## Investidas: avisa, corre, e se faltam corridas mira de novo.
func _dash_tick(player: Node2D, body: Node2D) -> void:
	if dash_left <= 0:
		return
	if t < dash_t:
		body.global_position = dash_from
		return
	var u := minf(1.0, (t - dash_t) / dash_s)
	var ran := minf(dash_free, dash_len * u)
	var was := body.global_position
	body.global_position = dash_from + dash_dir * ran
	if _near_line(player.global_position, was, body.global_position, width * 0.5):
		_hurt(player)
	if u >= 1.0 or ran >= dash_free:
		dash_left -= 1
		if dash_left > 0:
			var d := (player.global_position - body.global_position).normalized()
			_aim_dash(body.global_position, d if d != Vector2.ZERO else dash_dir, t + beat)


## Ponta `k` do Triângulo Elétrico.
func corner(k: int) -> Vector2:
	return at + Vector2.from_angle(spin + TAU * float(k) / 3.0) * size


## Pancada em curso da Cauda de Ferro.
func tail_at() -> int:
	return int(maxf(0.0, t - tele) / maxf(beat, 0.01))


## Escavar: afunda, um monte de laje persegue o jogador, para (0,45 s) e ele brota ali, com pedras em volta.
func _dig_tick(delta: float, player: Node2D, body: Node2D) -> void:
	if t > 0.35 and not _hidden and t < tele:
		_show(false)
		Sfx.ui(Sfx.QUAKE)
	if _hidden:
		if t < tele - 0.45:
			at = _inside(at.move_toward(player.global_position, _r0 * delta), 50.0)
			body.global_position = at
		elif spot.is_empty():
			at = ArenaGrid.nearest_free(at, 20.0)
			body.global_position = at
			_spot(at, tele, _r1, SLAM, 0.0)
			for k in dash_left:
				var q := at + Vector2.from_angle(TAU * float(k) / float(dash_left) + 0.4) * _slam
				if _free(q):
					_spot(q, tele + 0.4, 34.0, ROCK, 0.0)
		if t >= tele:
			_show(true)


## Enrolado na lanterna: o corpo fica na frente dela e a cauda bate onde o jogador está.
func _coil_tick(player: Node2D, body: Node2D) -> void:
	var seat := arena.center + Vector2(0, 92)
	if t < tele:
		body.global_position = at.lerp(seat, smoothstep(0.35, 1.0, t / tele))
		return
	if not lamp.hold: # começou: a luz fica presa nos espelhos, que saltam para fora do alvo
		lamp.hold = true
		lamp.swing = 0.0
		for m in light.at.size():
			if light.dir[m] == to_core(m):
				light.dir[m] = (light.dir[m] + 1) % 8
		retrace()
		Sfx.ui(Sfx.BOSS)
		Cam.kick_in(get_tree(), 8.0)
	body.global_position = seat
	spin += get_physics_process_delta_time() * 0.5
	var ring := float(_c["coil"]["r"])
	var off := (player.global_position - arena.center) * Vector2(1.0, 1.25) # os gomos correm numa elipse
	if off.length() < ring + 16.0:
		_hurt(player)
	if t >= _slam and t < tele + act - 1.2:
		_slam = t + beat
		_spot(_inside(player.global_position, 40.0), t + 0.95, _r0, SLAM, 0.0)


## Gomo `k` do Steelix enrolado.
func coil_seg(k: int) -> Vector2:
	return arena.center + Vector2.from_angle(TAU * float(k) / float(COIL_N) + spin) * float(_c["coil"]["r"]) * Vector2(1.0, 0.8)


func _uncoil(body: Node2D) -> void:
	body.global_position = ArenaGrid.nearest_free(arena.center + Vector2(0, 120), 24.0)
	Cam.kick_in(get_tree(), 7.0)
	Parts.burst(get_tree(), Parts.DEBRIS, arena.center, 20, 300.0, -PI * 0.5, 2.8, STEEL, 6.0, 0.8, arena.center.y + 40.0)


func _thorn_tick(delta: float, player: Node2D) -> void:
	_thorn_cd = maxf(0.0, _thorn_cd - delta)
	for i in range(thorn.size() - 1, -1, -1):
		var was := thorn_t[i]
		thorn_t[i] -= delta
		if was > thorn_len and thorn_t[i] <= thorn_len and i % 3 == 0:
			Sfx.at(Sfx.SHAKE, thorn[i])
		if thorn_t[i] <= 0.0:
			thorn.remove_at(i)
			thorn_t.remove_at(i)
			continue
		if thorn_t[i] < thorn_len and _thorn_cd <= 0.0 and player.global_position.distance_squared_to(thorn[i]) < pow(thorn_r + PLAYER_R * 0.4, 2.0):
			_thorn_cd = 0.8
			hits += 1
			player.call("hurt", _dmg * 0.5, "Espinhos", Stats.SPECIAL, _ty)
			player.set("slow_t", maxf(float(player.get("slow_t")), 0.8))
			thorn_t[i] = minf(thorn_t[i], 0.01)
