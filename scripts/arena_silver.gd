extends Node

## Arena do Red, no cume do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15; números em data/legend_finales.json
## `arenas.silver`). O disco é neve acima das nuvens, sem nenhuma peça: a única arma do lugar são as pegadas do jogador. Fechar o rastro
## em volta do Pokémon solta a placa debaixo dele: corta o golpe e o deixa Exposto; depois ele fica firme por uns segundos. Cada um
## reage do seu jeito: o Snorlax dormindo leva mais, o Venusaur tem raízes (a primeira placa as arranca), o Blastoise vira de costas, o
## Charizard só pode ser pego pousado, e o Pikachu devolve a regra: ele corre um laço em volta do jogador, e o raio cai dentro. A rocha
## que a placa descobre aterra o raio e para os blocos de neve, mas ali não há pegada até a neve voltar.
## Todos os golpes são daqui (`cast: "arena"`), em poucas formas em arrays; o desenho é do SilverMoves.

enum { NONE, SLAM, GULP, REST, SONG, SURF, SHARDS, VINES, SEEDS, SOLAR, JETS, SPIN, GEYSERS, DIVE, SWEEP, RING, LOOP, STEPS, TACKLE, TAIL, STORM }
const IDS: Array[String] = ["", "body-slam", "gulp", "rest", "lapras-song", "surf", "ice-spires", "vine-whip", "leech-seed", "solar-beam", "twin-jets",
	"shell-spin", "geysers", "sky-dive", "flame-sweep", "fire-ring", "thunder-loop", "thunder-steps", "volt-tackle", "iron-tail", "summit-storm"]
enum { BELLY, JAW, SHARD, SEED, GEYSER, CRASH, FLAME, STRIKE, BOLT, STEEL } ## pontos
enum { CLOD, ZED, NOTE, CREST, SPARK } ## o que voa
enum { SNORLAX, LAPRAS, VENUSAUR, BLASTOISE, CHARIZARD, PIKACHU }
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const PLAYER_R := 12.0
const LOOP_N := 28 ## gomos do laço do Pikachu

var arena: GymArena
var field := SilverField.new()
var stage := SilverLayout.SUMMIT ## para o vento
# --- o Pokémon em campo ---
var member := -1
var firm := 0.0 ## s em que a placa não o derruba de novo
var roots := 0 ## raízes do Venusaur: placas que faltam para ele poder cair
var lift := 0.0 ## px acima do chão (salto e voo)
var aloft := false ## no ar: a placa passa por baixo
var need := 0 ## placas que faltam para acabar a tempestade
# --- golpe em curso ---
var what := NONE
var t := 0.0
var tele := 1.0
var act := 1.0
var beat := 0.0
var at := Vector2.ZERO
var spot := PackedVector2Array()
var spot_t := PackedFloat32Array()
var spot_r := PackedFloat32Array()
var spot_kind := PackedByteArray()
var spot_done := PackedByteArray() ## 1: caiu; 2: caiu na rocha, aterrado
var spot_stay := PackedFloat32Array() ## s em que continua ferindo depois de cair
var shot := PackedVector2Array()
var shot_v := PackedVector2Array()
var shot_t := PackedFloat32Array()
var shot_r := PackedFloat32Array()
var shot_kind := PackedByteArray()
var shot_run := PackedFloat32Array()
var line_a := PackedVector2Array() ## chicotes, jatos e rachaduras: começo, fim, instante e quanto dura
var line_b := PackedVector2Array()
var line_t := PackedFloat32Array()
var line_s := PackedFloat32Array()
var line_done := PackedByteArray()
var path := PackedVector2Array() ## investidas: os pontos por onde passa, já desenhados no aviso
var path_i := 0
var path_t := 0.0
var width := 40.0
var size := 0.0
var spin := 0.0
## Brotos do Venusaur: ficam no chão depois do golpe, até secar, virar comida da placa ou ele cair.
var bud := PackedVector2Array()
var bud_t := PackedFloat32Array()
var bud_dmg := 0.0
var bud_ty := -1
# --- checks ---
var hits := 0
var opens := 0
var wakes := 0
var cuts := 0
var missed := 0 ## placa com o alvo no ar ou firme
var grounded_n := 0
var rests := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _stopped := false
var _tick := 0
var _turn := 0.0
var _next := 0.0
var _r := 0.0
var _speed := 0.0
var _left := 0
var _hop_from := Vector2.ZERO
var _hop_to := Vector2.ZERO
var _seen := -1
var _fighting := false
var _hud: SilverHud
var _sprite: Node


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	casts.resize(IDS.size())
	field.setup(cfg["trail"])
	SilverLayout.stage = SilverLayout.SUMMIT
	var mat := a.floor_material()
	mat.set_shader_parameter("sv_house", SilverArt.HOUSE)
	mat.set_shader_parameter("sv_snow", field.snow.tex)
	var tracks := SilverTracks.new()
	a.add_child(tracks)
	tracks.setup(field)
	for n: Node2D in [SilverMoves.new(), SilverWind.new(), SilverWatch.new()]:
		a.add_child(n)
		n.call("setup", self)
	_hud = SilverHud.new()
	_hud.name = "SilverHud"
	add_child(_hud)
	_hud.setup(self)
	field.snow.follow(a.center)
	_sync()


func _sync() -> void:
	if _seen != field.snow.version:
		_seen = field.snow.version
		arena.floor_material().set_shader_parameter("sv_origin", field.snow.origin * 0.5)


func set_rage(_on: bool) -> void:
	pass


func stop() -> void:
	_stopped = true
	field.wipe()
	bud.clear()
	clear_attack()


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


## Faixa do painel: o que falta fazer com este Pokémon.
func tip() -> String:
	if need > 0:
		return "TEMPESTADE|a rocha à mostra aterra o raio; feche %d em volta dele" % need
	if firm > 0.0:
		return "ELE FIRMOU OS PÉS|espere antes de laçar de novo"
	match member:
		SNORLAX:
			return "ELE DORMIU|feche o rastro em volta: ele cai feio" if what == REST else "FECHE O RASTRO EM VOLTA DELE|a placa corta o golpe e o deixa Exposto"
		LAPRAS:
			return "FECHE O RASTRO EM VOLTA DELA|a canção tem um vão, a onda também"
		VENUSAUR:
			return "ELE JUNTA SOL|feche agora: ele não consegue parar" if what == SOLAR and t < tele else "PRESO PELAS RAÍZES|a primeira placa arranca, a segunda derruba" if roots > 0 else "RAÍZES CORTADAS|mais uma placa e ele cai"
		BLASTOISE:
			return "CASCO DURO|a placa vira ele de costas"
		CHARIZARD:
			return "ELE POUSOU|feche o rastro" if not aloft else "NO AR A PLACA PASSA POR BAIXO|espere o mergulho e o pouso"
		PIKACHU:
			return "AGORA O LAÇO É DELE|saia antes de fechar" if what == LOOP else "FECHE O RASTRO EM VOLTA DELE|cuidado: o raio segue as suas pegadas"
	return ""


func _physics_process(delta: float) -> void:
	SiteBoon.tick(delta)
	if _stopped:
		return
	_tick += 1
	var b := battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")):
		clear_attack()
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	var body := b.get("body") as Node2D if b != null else null
	var out := field.tick(delta, player.global_position)
	_sync()
	if out:
		Sfx.at(Sfx.QUAKE, field.slab_mid())
		Cam.kick_in(get_tree(), 4.0)
		_uproot()
		if b != null:
			_slab(b, body)
	if b == null:
		clear_attack()
		if _fighting:
			_fighting = false
			_breathe(player)
		return
	_fighting = true
	if int(b.get("index")) != member:
		_enter(int(b.get("index")), body)
	firm = maxf(0.0, firm - delta)
	_bud_tick(delta, player, body)
	_pose(delta, body, b)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, body, b)


func _enter(i: int, body: Node2D) -> void:
	member = i
	firm = 0.0
	bud.clear()
	bud_t.clear()
	need = 0
	roots = int(_c["roots"]) if i == VENUSAUR else 0
	aloft = i == CHARIZARD
	lift = float(_c["fly_px"]) if aloft else 0.0
	_sprite = body.get_node_or_null("Sprite")


## Entre um Pokémon e outro o vento para: um respiro, e um pouco de vida.
func _breathe(player: Node2D) -> void:
	var g := get_tree().get_first_node_in_group("gym_fight")
	if g == null or str(g.get("phase")) != "gap":
		return
	rests += 1
	g.set("_gap", float(_c["breath_s"]))
	player.set("hp", maxf(float(player.get("hp")), minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(_c["breath_heal"]))))
	Sfx.ui(Sfx.HEAL)


# ---------------------------------------------------------------- a placa contra eles

func _slab(b: Node, body: Node2D) -> void:
	if not body.visible or not field.in_slab(body.global_position):
		return
	var brain := b.get("brain") as Node
	var hit := float(body.get("max_hp")) * float(_c["hit_k"])
	if firm > 0.0 and bool(brain.call("exposed")): # já caído por uma placa: só o dano
		body.call("hurt", hit, "Placa de neve")
		return
	if aloft or lift > 24.0 or firm > 0.0:
		missed += 1
		Sfx.ui(Sfx.BACK)
		return
	body.call("hurt", hit, "Placa de neve")
	if not is_instance_valid(body) or float(body.get("hp")) <= 0.0:
		return
	var ex: Dictionary = _c["expose"]
	if what == STORM:
		need -= 1
		Sfx.ui(Sfx.CONFIRM)
		if need <= 0:
			_expose(b, body, float(ex["storm"]))
		return
	if what == REST:
		wakes += 1
		_expose(b, body, float(ex["asleep"]))
	elif member == VENUSAUR and what == SOLAR and t < tele:
		_expose(b, body, float(ex["solar"]))
	elif roots > 0:
		roots -= 1
		cuts += 1
		clear_attack()
		brain.call("stagger", float(ex["cut"]))
		Sfx.ui(Sfx.BREAK)
		Parts.burst(get_tree(), Parts.DEBRIS, body.global_position, 12, 200.0, -PI * 0.5, 2.6, Color("3ca04c"), 5.0, 0.7)
	else:
		_expose(b, body, float(ex["flip"] if member == BLASTOISE else ex["base"]))


func _expose(b: Node, body: Node2D, secs: float) -> void:
	opens += 1
	clear_attack()
	var brain := b.get("brain") as Node
	brain.set("_taken_base", 1.0)
	brain.call("halt")
	brain.call("stagger", secs)
	firm = secs + float(_c["firm_s"])
	if member == VENUSAUR:
		roots = int(_c["roots"])
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 6.0)
	Parts.burst(get_tree(), Parts.DUST, body.global_position, 14, 170.0, -PI * 0.5, 2.6, Color("fff0d8"), 11.0, 0.8)


## A placa arranca o que brotou em cima dela.
func _uproot() -> void:
	for i in range(bud.size() - 1, -1, -1):
		if field.in_slab(bud[i]):
			Parts.burst(get_tree(), Parts.DEBRIS, bud[i], 4, 150.0, -PI * 0.5, 2.6, Color("3ca04c"), 4.0, 0.6)
			bud.remove_at(i)
			bud_t.remove_at(i)


func _bud_tick(delta: float, player: Node2D, body: Node2D) -> void:
	for i in range(bud.size() - 1, -1, -1):
		bud_t[i] -= delta
		if bud_t[i] <= 0.0:
			bud.remove_at(i)
			bud_t.remove_at(i)
		elif player.global_position.distance_squared_to(bud[i]) < 26.0 * 26.0 and _hit_cd <= 0.0:
			_hit_cd = 0.6
			hits += 1
			player.call("hurt", bud_dmg, "Semente Sanguessuga", Stats.SPECIAL, bud_ty)
			body.set("hp", minf(float(body.get("max_hp")), float(body.get("hp")) + float(body.get("max_hp")) * float(_c["leech_k"]))) # a semente bebe


## Voo, salto e o casco: o corpo sobe e a carapaça segura o dano enquanto ele não está virado.
func _pose(delta: float, body: Node2D, b: Node) -> void:
	var brain := b.get("brain") as Node
	var open := bool(brain.call("exposed"))
	if member == CHARIZARD and what != DIVE:
		aloft = not open
		lift = move_toward(lift, float(_c["fly_px"]) if aloft else 0.0, delta * 220.0)
	if not open:
		var k := float(_c["shell_k"]) if member == BLASTOISE else 1.0
		if float(brain.get("_taken_base")) != k:
			brain.set("_taken_base", k)
			body.set("taken_k", k)
	if _sprite != null and is_instance_valid(_sprite) and (lift > 0.0 or member == CHARIZARD or what == SLAM):
		_sprite.call("set_pose", Vector2(0, -roundf(lift * 0.5) * 2.0), Vector2.ONE)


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
	var side := Vector2(-to_p.y, to_p.x)
	var n := maxi(1, mv.n)
	_dmg = dmg
	_ty = ty
	_k_id = mv.name
	tele = tele_s
	beat = mv.beat
	act = mv.act
	width = mv.width
	_r = mv.r
	_speed = mv.speed
	_turn = (1.0 if rng.randf() < 0.5 else -1.0) * mv.spin
	at = o
	match kind:
		SLAM: # salta sobre o jogador; da queda saem blocos de neve em roda
			_left = n - 1
			_hop(o, _inside(p, 60.0))
			_spot(_hop_to, tele, mv.r, BELLY)
			_next = tele
			size = mv.len
			act = beat * float(n - 1) + 0.4 + mv.len / mv.speed
		GULP: # puxa o ar, e quem estiver perto da boca no fim é mordido
			size = mv.spread
			_spot(o + to_p * 58.0, tele + act, mv.r, JAW)
			act += 0.35
		REST:
			_next = tele
		SONG: # três rodas de notas, cada uma com um vão, que anda
			for w in mv.waves:
				var hole := to_p.angle() + _turn * float(w)
				for k in n:
					var a := hole + TAU * (float(k) + 1.5) / float(n + 2)
					_shot(o + Vector2.from_angle(a) * 34.0, Vector2.from_angle(a) * mv.speed, tele + beat * float(w), mv.r, NOTE, mv.len)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		SURF: # uma parede de cristas com um vão de duas; a segunda traz o vão em outro lugar
			var back := arena.center - to_p * (arena.radius - 40.0)
			var hole := clampi(roundi((p - back).dot(side) / mv.spread + float(n - 1) * 0.5) + (2 if rng.randf() < 0.5 else -3), 1, n - 3)
			for w in mv.waves:
				for k in n:
					if k != hole and k != hole + 1:
						_shot(back + side * (float(k) - float(n - 1) * 0.5) * mv.spread, to_p * mv.speed, tele + beat * float(w), mv.r, CREST, mv.len)
				hole = clampi(hole + (2 if hole < n / 2 else -2), 1, n - 3)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		SHARDS: # três sulcos de cristal que crescem do corpo para fora, o do meio primeiro
			for k in n:
				var a: float = to_p.angle() + mv.spread * [0.0, 1.0, -1.0, 2.0, -2.0][k % 5]
				var d := 74.0
				var j := 0
				while d < mv.len and _free(o + Vector2.from_angle(a) * d):
					_spot(o + Vector2.from_angle(a) * d, tele + (beat if k > 0 else 0.0) + 0.045 * float(j), mv.r, SHARD, 0.55)
					d += 50.0
					j += 1
			act = beat + 0.045 * mv.len / 50.0 + 0.6
		VINES: # uma chicotada por vez, cada uma mirada de novo
			_left = n
			size = mv.len
			_next = tele - 0.62
			act = beat * float(n - 1) + 0.35
		SEEDS:
			for k in n:
				var q := p + Vector2.from_angle(TAU * float(k) / float(n) + to_p.angle()) * (mv.spread if k % 2 == 0 else mv.spread * 1.7)
				_spot(_inside(q, 34.0), tele + 0.09 * float(k), mv.r, SEED)
			bud_dmg = dmg
			bud_ty = ty
			size = mv.act
			act = 0.09 * float(n) + 0.3
		SOLAR:
			size = mv.len
			spin = to_p.angle()
		JETS: # dois jatos paralelos: o meio é seguro; depois um só, no meio
			spin = to_p.angle()
			size = mv.len
			o.y -= 14.0 # saem da altura dos canhões
			for s: float in [-1.0, 1.0]:
				_line(o + side * s * mv.spread + to_p * 30.0, o + side * s * mv.spread + to_p * mv.len, tele, act)
			_line(o + to_p * 30.0, o + to_p * mv.len, tele + act + beat, act * 0.8)
			act = act * 1.8 + beat
		SPIN: # o caminho inteiro do casco, com os ricochetes, já está no aviso
			_path(o, to_p, n, mv.len)
			act = _path_len() / mv.speed
		GEYSERS: # duas malhas que se revezam: o lugar de uma é o abrigo da outra
			var base := to_p.angle()
			for y in range(-2, 3):
				for x in range(-2, 3):
					var q := p + Vector2(float(x) + (0.5 if y % 2 != 0 else 0.0), float(y) * 0.86).rotated(base) * mv.spread
					if _free(q):
						_spot(q, tele + (beat if posmod(x + y, 2) == 1 else 0.0), mv.r, GEYSER)
			act = beat + 0.4
		DIVE: # sobe até sumir; a sombra persegue e trava antes do baque
			aloft = true
			_hop(o, _inside(p, 60.0))
			_spot(_hop_to, tele, mv.r, CRASH)
			size = mv.len
			act = 0.3
		SWEEP:
			size = mv.len
			spin = to_p.angle() - signf(_turn) * mv.spread * 0.55
			_speed = mv.spread * 1.1
		RING: # três rodas de fogo, uma dentro da outra, com a porta sempre no mesmo lado
			at = _inside(p, 50.0)
			spin = rng.randf() * TAU
			for w in mv.waves:
				var r := mv.r0 * (1.0 - 0.36 * float(w))
				var m := int(TAU * r / (mv.r * 1.55))
				for k in m:
					var a := spin + TAU * (float(k) + 0.5) / float(m)
					if absf(angle_difference(a, spin)) * r > mv.r1:
						_spot(at + Vector2.from_angle(a) * r, tele + beat * float(w), mv.r, FLAME, mv.act)
			act = beat * float(mv.waves - 1) + mv.act + 0.2
		LOOP: # o Pikachu fecha o rastro dele em volta do jogador
			at = _inside(p, mv.r0)
			size = mv.r0
			spin = (o - at).angle()
			_spot(at, tele + act, mv.r0 - 6.0, STRIKE)
			act += 0.35
		STEPS: # um raio por pegada do jogador, da mais velha para a mais nova
			var k := 0
			for i in range(maxi(0, field.pts.size() - n * 2), field.pts.size(), 2):
				_spot(field.pts[i], tele + beat * float(k), mv.r, BOLT)
				k += 1
			_spot(_inside(p, 30.0), tele + beat * float(k), mv.r, BOLT)
			act = beat * float(k) + 0.35
		TACKLE: # zigue-zague até passar do jogador
			path.append(o)
			var run := minf(mv.len, o.distance_to(p) + 170.0)
			for k in range(1, n + 1):
				var u := float(k) / float(n)
				path.append(_inside(o + to_p * run * u + side * (0.0 if k == n else mv.spread * (1.0 if k % 2 == 1 else -1.0)), 24.0))
			act = _path_len() / mv.speed
		TAIL: # cai de cauda; quatro rachaduras correm da batida
			_hop(o, _inside(p, 50.0))
			_spot(_hop_to, tele, mv.r, STEEL)
			for k in n:
				var d := Vector2.from_angle(to_p.angle() + PI * 0.25 + TAU * float(k) / float(n))
				_line(_hop_to + d * 30.0, _hop_to + d * mv.len, tele + beat, 0.22)
			act = beat + 0.4
		STORM:
			_hop(o, arena.center)
			need = int(_c["storm_need"])
			size = mv.len
			_next = tele
			_left = n
			spin = rng.randf() * TAU
	what = kind
	t = 0.0
	path_i = 0
	path_t = tele
	casts[kind] += 1
	Sfx.ui(Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	what = NONE
	t = 0.0
	need = 0
	if member != CHARIZARD:
		lift = 0.0
		if _sprite != null and is_instance_valid(_sprite):
			_sprite.call("set_pose", Vector2.ZERO, Vector2.ONE)
	spot.clear()
	spot_t.clear()
	spot_r.clear()
	spot_kind.clear()
	spot_done.clear()
	spot_stay.clear()
	shot.clear()
	shot_v.clear()
	shot_t.clear()
	shot_r.clear()
	shot_kind.clear()
	shot_run.clear()
	line_a.clear()
	line_b.clear()
	line_t.clear()
	line_s.clear()
	line_done.clear()
	path.clear()
	path_i = 0
	_left = 0


func _spot(p: Vector2, when: float, r: float, kind: int, stay := 0.0) -> void:
	spot.append((p * 0.5).round() * 2.0)
	spot_t.append(when)
	spot_r.append(r)
	spot_kind.append(kind)
	spot_done.append(0)
	spot_stay.append(stay)


func _shot(p: Vector2, v: Vector2, when: float, r: float, kind: int, run: float) -> void:
	shot.append(p)
	shot_v.append(v)
	shot_t.append(when)
	shot_r.append(r)
	shot_kind.append(kind)
	shot_run.append(run)


func _line(a: Vector2, b: Vector2, when: float, secs: float) -> void:
	line_a.append(a)
	line_b.append(b)
	line_t.append(when)
	line_s.append(secs)
	line_done.append(0)


func _hop(from: Vector2, to: Vector2) -> void:
	_hop_from = from
	_hop_to = to


## Caminho com ricochete na beira do disco.
func _path(o: Vector2, d: Vector2, bounces: int, run: float) -> void:
	path.append(o)
	var r := arena.radius - 62.0
	var q := o
	var left := run
	for _k in bounces:
		var off := q - arena.center
		var half := off.dot(d)
		var reach := -half + sqrt(maxf(0.0, half * half - off.length_squared() + r * r))
		var step := minf(left, reach)
		q += d * step
		left -= step
		path.append(q)
		if left <= 1.0:
			return
		var nrm := (arena.center - q).normalized()
		d = d.bounce(nrm).lerp((get_tree().get_first_node_in_group("player") as Node2D).global_position.direction_to(q) * -1.0, 0.45).normalized()


func _path_len() -> float:
	var sum := 0.0
	for i in path.size() - 1:
		sum += path[i].distance_to(path[i + 1])
	return sum


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


func _free(p: Vector2) -> bool:
	return p.distance_to(arena.center) < arena.radius - 46.0


func beam_dir() -> Vector2:
	return Vector2.from_angle(spin)


func _attack_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	var p := player.global_position
	for i in spot.size():
		if spot_done[i] == 0:
			if t >= spot_t[i]:
				_land(i)
				if spot_done[i] == 1 and p.distance_squared_to(spot[i]) < pow(spot_r[i] + PLAYER_R * 0.6, 2.0):
					_hurt(player)
		elif spot_done[i] == 1 and spot_stay[i] > 0.0:
			spot_stay[i] -= delta
			if p.distance_squared_to(spot[i]) < pow(spot_r[i] * 0.8 + PLAYER_R * 0.5, 2.0):
				_hurt(player)
	for i in range(shot.size() - 1, -1, -1):
		if t < shot_t[i]:
			continue
		var step := shot_v[i] * delta
		shot[i] += step
		shot_run[i] -= step.length()
		var stopped := shot_run[i] <= 0.0 or (shot_kind[i] != CREST and not _free(shot[i])) or (shot_kind[i] == CLOD and field.snow.bare(shot[i]) and shot[i].distance_squared_to(at) > pow(_r + 26.0, 2.0))
		if (shot_kind[i] != CREST or _free(shot[i])) and p.distance_squared_to(shot[i]) < pow(shot_r[i] + PLAYER_R * 0.6, 2.0):
			_hurt(player)
		if stopped:
			_drop_shot(i)
	for i in line_a.size():
		if t >= line_t[i] and t < line_t[i] + line_s[i]:
			if line_done[i] == 0:
				line_done[i] = 1
				Sfx.at(Sfx.BREAK if what in [VINES, TAIL] else Sfx.SURGE, line_a[i])
				Cam.kick_in(get_tree(), 3.0)
			if _near_line(p, line_a[i], line_b[i], width * 0.5):
				_hurt(player)
	match what:
		SLAM:
			_slam_tick(body, p)
		GULP:
			if t >= tele and t < tele + act - 0.35:
				var d := body.global_position - p
				if d.length() < size and d.length() > 40.0:
					player.global_position += d.normalized() * _speed * delta
		REST:
			_rest_tick(delta, body, p)
		VINES:
			if _left > 0 and t >= _next:
				_left -= 1
				var o := body.global_position
				var d := o.direction_to(p)
				_line(o + d * 24.0, o + d * size, _next + 0.62, 0.2)
				_next += beat
		SOLAR:
			if t >= tele:
				spin += clampf(angle_difference(spin, (p - at).angle()), -1.0, 1.0) * _turn_rate() * delta
				if _near_line(p, at + beam_dir() * 40.0, at + beam_dir() * size, width * 0.5):
					_hurt(player)
			elif t < tele - 0.7:
				spin = lerp_angle(spin, (p - at).angle(), minf(1.0, delta * 3.0))
		SPIN, TACKLE:
			_run_tick(player, body)
		DIVE:
			_dive_tick(body, p)
		SWEEP:
			if t >= tele:
				spin += signf(_turn) * _speed * delta / act
				if _tick % 6 == 0:
					field.snow.open_disc(at + beam_dir() * (90.0 + 60.0 * float(_tick / 6 % 6)), 30.0, 5.0)
				if _near_line(p, at + beam_dir() * 40.0, at + beam_dir() * size, width * 0.5):
					_hurt(player)
		LOOP:
			var u := clampf((t - tele) / (act - 0.35), 0.0, 1.0)
			body.global_position = body.global_position.lerp(loop_at(0.0), minf(1.0, delta * 9.0)) if t < tele else loop_at(u)
		TAIL:
			var u := clampf((t - tele + 0.45) / 0.45, 0.0, 1.0)
			body.global_position = _hop_from.lerp(_hop_to, u)
			lift = 150.0 * sin(u * PI)
			_lift_sprite()
		STORM:
			_storm_tick(body, p)
	if t >= tele + act:
		clear_attack()


func _turn_rate() -> float:
	return absf(_turn)


## Ponto do laço do Pikachu, 0 a 1.
func loop_at(u: float) -> Vector2:
	return at + Vector2.from_angle(spin + TAU * u) * size


func _lift_sprite() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.call("set_pose", Vector2(0, -roundf(lift * 0.5) * 2.0), Vector2.ONE)


func _slam_tick(body: Node2D, p: Vector2) -> void:
	var span := tele if _next <= tele else beat
	var u := clampf(1.0 - (_next - t) / minf(span, 0.8), 0.0, 1.0)
	if t < _next:
		body.global_position = _hop_from.lerp(_hop_to, u)
		lift = 170.0 * sin(u * PI)
		return
	lift = 0.0
	if at != _hop_to: # acabou de cair
		at = _hop_to
		body.global_position = at
		field.snow.open_disc(at, _r * 0.62, 6.0)
		for k in 8:
			var d := Vector2.from_angle(TAU * (float(k) + 0.5 * float(_left % 2)) / 8.0)
			_shot(at + d * (_r + 6.0), d * _speed, t + 0.4, 15.0, CLOD, size)
	if _left > 0:
		_left -= 1
		_hop(at, _inside(p, 60.0))
		_next += beat
		_spot(_hop_to, _next, _r, BELLY)


func _rest_tick(delta: float, body: Node2D, p: Vector2) -> void:
	if t < tele:
		return
	body.set("hp", minf(float(body.get("max_hp")), float(body.get("hp")) + float(body.get("max_hp")) * float(_c["sleep_heal"]) * delta))
	if t >= _next and t < tele + act - 1.0:
		_next = t + beat
		var o := body.global_position
		for k in 7:
			var d := Vector2.from_angle(o.angle_to_point(p) + TAU * (float(k) + 0.5) / 7.0)
			_shot(o + d * 40.0, d * _speed, t + 0.45, _r, ZED, 460.0)


func _run_tick(player: Node2D, body: Node2D) -> void:
	if t < tele:
		body.global_position = path[0]
		return
	var left := _speed * (t - path_t)
	path_t = t
	var was := body.global_position
	while left > 0.0 and path_i < path.size() - 1:
		var to := path[path_i + 1]
		var d := body.global_position.distance_to(to)
		if d > left:
			body.global_position = body.global_position.move_toward(to, left)
			break
		left -= d
		body.global_position = to
		path_i += 1
		if path_i < path.size() - 1:
			Sfx.at(Sfx.BREAK, to)
			Cam.kick_in(get_tree(), 3.0)
			Parts.burst(get_tree(), Parts.DUST, to, 5, 150.0, 0.0, TAU, Color("fff0d8"), 9.0, 0.5)
	if _near_line(player.global_position, was, body.global_position, width * 0.5):
		_hurt(player)


func _dive_tick(body: Node2D, p: Vector2) -> void:
	var lock := tele - 0.8
	if t < lock: # some no céu; a sombra vai atrás do jogador
		lift = lerpf(float(_c["fly_px"]), 620.0, smoothstep(0.0, 1.0, t / lock))
		_hop_to = _hop_to.lerp(_inside(p, 60.0), 0.10)
		spot[0] = (_hop_to * 0.5).round() * 2.0
		body.global_position = spot[0]
	elif t < tele:
		body.global_position = spot[0]
		lift = 620.0 * (1.0 - (t - lock) / 0.8)
	else:
		lift = 0.0
		aloft = false


## A tempestade: o Pikachu no meio, cinco braços de raios que giram e um raio mirado. Na rocha à mostra o raio se perde.
func _storm_tick(body: Node2D, p: Vector2) -> void:
	body.global_position = _hop_from.lerp(_hop_to, smoothstep(0.1, 0.9, t / tele)) if t < tele else arena.center
	if t < _next or t > tele + act - 1.2:
		return
	_next = t + beat
	for k in _left:
		var a := spin + TAU * float(k) / float(_left)
		for j in 5:
			var q := arena.center + Vector2.from_angle(a + 0.13 * float(j)) * (120.0 + 92.0 * float(j))
			if _free(q):
				_spot(q, t + 0.95 + 0.05 * float(j), _r, BOLT)
	_spot(_inside(p, 30.0), t + 0.95, _r + 8.0, BOLT)
	spin += _turn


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
	spot_done[i] = 1
	if spot_kind[i] == SEED:
		bud.append(o)
		bud_t.append(size)
	match spot_kind[i]:
		BOLT:
			if field.snow.bare(o): # aterrado
				spot_done[i] = 2
				grounded_n += 1
				return
			if i % 3 == 0:
				Sfx.at(Sfx.SHAKE, o)
			Parts.burst(get_tree(), Parts.SPARK, o, 3, 160.0, -PI * 0.5, 2.0, Color("ffe060"), 3.0, 0.35)
		SHARD, SEED, FLAME, GEYSER:
			if i % 5 == 0:
				Sfx.at(Sfx.SHAKE, o)
			if spot_kind[i] == FLAME:
				field.snow.open_disc(o, spot_r[i] * 0.8, 4.0)
		_:
			Sfx.at(Sfx.LAND, o)
			Cam.kick_in(get_tree(), 5.0)
			Parts.burst(get_tree(), Parts.DUST, o, 9, 190.0, -PI * 0.5, TAU, Color("fff0d8"), 11.0, 0.6)
			if spot_kind[i] in [CRASH, STEEL]:
				field.snow.open_disc(o, spot_r[i] * 0.85, 8.0)


func _drop_shot(i: int) -> void:
	Parts.burst(get_tree(), Parts.DUST, shot[i], 2, 80.0, -PI * 0.5, TAU, Color("fff0d8"), 6.0, 0.35)
	shot.remove_at(i)
	shot_v.remove_at(i)
	shot_t.remove_at(i)
	shot_r.remove_at(i)
	shot_kind.remove_at(i)
	shot_run.remove_at(i)
