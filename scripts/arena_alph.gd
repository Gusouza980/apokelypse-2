extends Node

## Arena do Enxame, final das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3; números em data/legend_finales.json
## `arenas.alph`). Um corpo só (o núcleo, com a barra de vida) e 26 letras que se juntam para escrever: a palavra é o golpe.
## RAIO: fileiras de letras disparam faixas, e um obelisco as para. ANEL: a roda fecha, menos na abertura. CHUVA: letras caem e
## carimbam o chão. ONDA: círculos partidos saem do núcleo. MURO: a parede de letras atravessa, com um vão. OLHO: o cone segue o
## jogador, trava e queima; atrás do obelisco não pega. FIM (fúria): a palavra é escrita no chão e, se ficar pronta, o teto cai.
## A regra das câmaras volta: o jogador escreve LUZ, PESO ou ECO no dial do chão, a formação se espalha e o núcleo fica Exposto.
## Aqui moram regra e perigos, em poucos arrays; o desenho é do AlphSwarm.

enum { NONE, RAIO, ANEL, CHUVA, ONDA, MURO, OLHO, FIM }
const ATTACKS: Array[String] = ["", "RAIO", "ANEL", "CHUVA", "ONDA", "MURO", "OLHO", "FIM"]
const PLAYER_R := 12.0
const RAYS := 25 ## raios do cone do OLHO
const AXES := Vector2(340, 200)
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")

var arena: GymArena
var art: AlphSwarm
## Palavra do jogador (o AlphHud lê estes nomes no AlphWords e aqui).
var asked := AlphWords.LUZ
var typed := 0
var spoken := -1
var left := 0.0
var rest := 0.0
var hush := 0.0
var curse := -1
var curse_n := 0
var pressed := -1
## Golpe em curso: palavra, relógio, aviso e duração (s), e a geometria dele.
var word := NONE
var t := 0.0
var tele := 1.0
var act := 1.0
var from := Vector2.ZERO ## origem ou centro
var dir := Vector2.RIGHT
var size := 0.0 ## largura da faixa, da onda ou da parede; raio da letra que cai
var gap := 0.0 ## abertura: rad no ANEL e na ONDA, px no MURO
var gap_at := 0.0 ## meio da abertura: ângulo, ou px de través no MURO
var gap_spin := 0.0
var speed := 0.0
var half := 0.0
var length := 0.0
var beat := 0.0
var count := 0
## RAIO: ponta de cada faixa. CHUVA e FIM: onde cai cada letra ou pedra. `hit_t`: instante em que cada um fere.
var spot := PackedVector2Array()
var spot_to := PackedVector2Array()
var hit_t := PackedFloat32Array()
var spot_done := PackedByteArray()
var ray := PackedFloat32Array() ## OLHO: alcance de cada raio, já cortado pelos obeliscos
var slowed := 0.0 ## PESO: o enxame fica pesado
var post_at := PackedVector2Array()
## Checks.
var hits := 0
var breaks := 0
var undone := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _dmg := 15.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _rage := false
var _stopped := false
var _secs3 := PackedFloat32Array([10, 10, 10])
var _expose := PackedFloat32Array([3, 3, 3])
var _hud: AlphHud
var _seen_body: Node2D


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	casts.resize(ATTACKS.size())
	ray.resize(RAYS)
	rest = float(cfg["first"])
	for w in 3:
		_secs3[w] = float(cfg["secs"][w])
		_expose[w] = float(cfg["expose_s"][w])
	for p: Array in cfg["pillars"]:
		post_at.append(arena.center + Vector2((float(p[0]) + 0.5) * 32.0, (float(p[1]) + 0.5) * 32.0))
	AlphWords.echo_reset()
	art = AlphSwarm.new()
	a.add_child(art)
	art.setup(self, a)
	_hud = AlphHud.new()
	_hud.name = "AlphHud"
	add_child(_hud)
	_hud.setup(self)


func _exit_tree() -> void:
	AlphWords.heavy = 1.0
	AlphWords.echo_reset()


func set_rage(on: bool) -> void:
	_rage = on


func stop() -> void:
	_end_word()
	_stopped = true
	clear_attack()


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
	if b == null or player == null or bool(player.get("down")):
		if word != NONE:
			clear_attack()
		return
	var body := b.get("body") as Node2D
	if body != _seen_body:
		_seen_body = body
		var sprite := body.get_node_or_null("Sprite") as CanvasItem
		if sprite != null:
			sprite.visible = false # o corpo do Enxame é o AlphSwarm
	AlphWords.echo_tick(delta)
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_word_tick(delta)
	_step_tick(player, b)
	if word != NONE:
		t += delta
		_attack_tick(delta, player, b)


# ---------------------------------------------------------------- a palavra do jogador

func slab(k: int) -> Vector2:
	var a := -PI * 0.5 + TAU * float(k) / float(AlphLayout.SLABS)
	return ((arena.center + Vector2(cos(a) * AXES.x, sin(a) * AXES.y)) * 0.5).round() * 2.0


func asleep() -> bool:
	return spoken >= 0 or rest > 0.0


func next_slab() -> int:
	return -1 if asleep() else AlphLayout.LETTERS.find(AlphWords.WORDS[asked][typed])


func is_lit(k: int) -> bool:
	return (AlphWords.WORDS[spoken] if spoken >= 0 else AlphWords.WORDS[asked].left(typed)).contains(AlphLayout.LETTERS[k])


func word_total() -> float:
	return _secs3[maxi(0, spoken)]


func mark_at() -> Vector2:
	var k := next_slab()
	return slab(k) if k >= 0 else Vector2.INF


func curse_word() -> String:
	return AlphWords.CURSES[AlphWords.FIM]


func curse_mark() -> Vector2:
	return spot[curse_n - 1] if curse_n > 0 else Vector2.INF


func _step_tick(player: Node2D, b: Node) -> void:
	var p := player.global_position + Vector2(0, 6)
	var on := -1
	for k in AlphLayout.SLABS:
		if AlphGlyphs.on_slab(p, slab(k)):
			on = k
	if on == pressed:
		return
	pressed = on
	if on >= 0:
		step(on, b)


## O mesmo passo das câmaras (AlphWords.step), sem areia.
func step(k: int, b: Node) -> void:
	if asleep():
		return
	var letter := AlphLayout.LETTERS[k]
	if letter != AlphWords.WORDS[asked][typed]:
		if typed > 1:
			return
		for w in AlphWords.WORDS.size():
			if w != asked and AlphWords.WORDS[w].begins_with(letter):
				asked = w
				typed = 0
				break
		if letter != AlphWords.WORDS[asked][0] or typed != 0:
			return
	typed += 1
	Sfx.ui(Sfx.CONFIRM)
	Parts.burst(get_tree(), Parts.SPARK, slab(k), 14, 210.0, -PI * 0.5, TAU, AlphWords.GLOW, 2.0, 0.45)
	if typed >= AlphWords.WORDS[asked].length():
		_write(asked, b)


## Palavra pronta: a formação se espalha, o golpe morre e o núcleo fica Exposto.
func _write(w: int, b: Node) -> void:
	spoken = w
	left = _secs3[w]
	typed = 0
	breaks += 1
	var body := b.get("body") as Node2D
	Sfx.ui(Sfx.LEVELUP)
	Cam.kick_in(get_tree(), 4.0)
	Parts.burst(get_tree(), Parts.SPARK, body.global_position, 26, 360.0, -PI * 0.5, TAU, AlphWords.GLOW, 3.0, 0.55)
	_expose_core(b, _expose[w])
	var mat := arena.floor_material()
	mat.set_shader_parameter("alph_word", w + 1)
	mat.set_shader_parameter("alph_at", ((body.global_position - arena.center) * 0.5).round())
	match w:
		AlphWords.LUZ:
			SiteBoon.grant("", 0.0, float(_c["boon"][0]), left, "LUZ")
		AlphWords.PESO:
			SiteBoon.grant("", 0.0, float(_c["boon"][1]), left, "PESO")
			slowed = left
		AlphWords.ECO:
			SiteBoon.grant("", 0.0, 0.0, left, "ECO")
			AlphWords.echo_on = true


func _expose_core(b: Node, secs: float) -> void:
	clear_attack()
	(b.get("brain") as Node).call("stagger", secs)


func _word_tick(delta: float) -> void:
	rest = maxf(0.0, rest - delta)
	slowed = maxf(0.0, slowed - delta)
	if spoken < 0:
		return
	left -= delta
	var mat := arena.floor_material()
	mat.set_shader_parameter("alph_run", (_secs3[spoken] - left) * 620.0)
	mat.set_shader_parameter("alph_k", clampf(ceilf(left * 4.0) / 6.0, 0.0, 1.0))
	if left <= 0.0:
		_end_word()


func _end_word() -> void:
	if spoken < 0:
		return
	if SiteBoon.label == AlphWords.WORDS[spoken]:
		SiteBoon.reset()
	AlphWords.echo_on = false
	slowed = 0.0
	arena.floor_material().set_shader_parameter("alph_word", 0)
	asked = (spoken + 1) % AlphWords.WORDS.size()
	spoken = -1
	left = 0.0
	rest = float(_c["rest_s"])


# ---------------------------------------------------------------- golpes

## Fração da velocidade dos golpes: o PESO os arrasta.
func pace() -> float:
	return float(_c["peso_k"]) if slowed > 0.0 else 1.0


func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if word != NONE or player == null:
		return -1.0
	var p := player.global_position
	var at := body.global_position
	clear_attack()
	_dmg = dmg
	_ty = ty
	_k_id = mv.name
	tele = tele_s / pace()
	size = mv.width
	beat = mv.beat
	speed = mv.speed * pace()
	half = mv.half
	length = mv.len
	gap = mv.gap
	gap_spin = 0.0
	count = maxi(1, mv.n)
	var kind := ATTACKS.find(mv.id.to_upper())
	var turn := 1.0 if Rng.elite.randf() < 0.5 else -1.0
	var to_p := (p - at).normalized() if p.distance_squared_to(at) > 1.0 else Vector2.DOWN
	match kind:
		RAIO:
			var a0 := to_p.angle()
			for k in count: # a 1ª faixa no jogador; as outras cruzam por ele
				var d := Vector2.from_angle(a0 + turn * float(k) * mv.spread)
				var o := p - d * _reach(p, -d, 430.0)
				spot.append(o)
				spot_to.append(o + d * _clear_run(o, d, 1300.0))
				hit_t.append(tele + beat * float(k))
				spot_done.append(0)
			act = beat * float(count - 1) + mv.act
		ANEL:
			from = _inside(p, 60.0)
			length = mv.r0
			gap_at = Rng.elite.randf() * TAU
			gap_spin = mv.gap_spin * turn * float(int(battle().get("brain").get("phase")) > 1)
			act = (mv.r0 - mv.r1) / speed
		CHUVA:
			size = mv.r
			for k in count:
				var o := p if k == 0 else arena.random_floor_point(Rng.elite, 40.0) if k % 3 == 2 else _inside(p + Vector2.from_angle(TAU * float(k) / float(count) * 1.7) * Rng.elite.randf_range(80.0, 230.0), 40.0)
				spot.append(o)
				hit_t.append(tele + beat * float(k))
				spot_done.append(0)
			act = beat * float(count - 1) + 0.25
		ONDA:
			from = at
			gap_at = to_p.angle() + turn * 0.9
			act = beat * float(count - 1) + (arena.radius * 1.35) / speed
		MURO:
			dir = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][Rng.elite.randi() % 4]
			from = arena.center - dir * (arena.radius - 20.0)
			var n := Vector2(-dir.y, dir.x)
			var lim := arena.radius * 0.55
			gap_at = clampf((p - arena.center).dot(n) + turn * Rng.elite.randf_range(150.0, 230.0), -lim, lim)
			act = (arena.radius * 2.0 - 40.0) / speed
		OLHO:
			from = at
			dir = to_p
			_cast_rays()
			act = mv.act
		FIM:
			var row := _inside(p + Vector2(0, 170.0 if at.y < p.y else -170.0), 190.0) # do lado oposto ao núcleo
			if absf(row.y - at.y) < 110.0: # a beira empurrou para cima dele
				row.y = at.y + (150.0 if at.y < arena.center.y else -150.0)
			for k in 3:
				var o := row + Vector2(-128 + 128 * k, 0)
				spot.append(o if not ArenaGrid.blocks(o, 40.0) else o + Vector2(0, 90))
			curse = AlphWords.FIM
			curse_n = 0
			act = mv.act
		_:
			return -1.0
	word = kind
	t = 0.0
	casts[kind] += 1
	Sfx.ui(Sfx.SURGE if kind == FIM else Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	word = NONE
	t = 0.0
	spot.clear()
	spot_to.clear()
	hit_t.clear()
	spot_done.clear()
	curse = -1
	curse_n = 0


func _inside(p: Vector2, margin: float) -> Vector2:
	var off := p - arena.center
	var lim := arena.radius - ArenaGrid.RING - margin
	return arena.center + (off.limit_length(lim) if off.length() > lim else off)


## Px livres de `p` até a beira do piso no rumo `d`, no máximo `most`.
func _reach(p: Vector2, d: Vector2, most: float) -> float:
	var r := 0.0
	while r < most and (p + d * (r + 20.0)).distance_to(arena.center) < arena.radius - ArenaGrid.RING - 10.0:
		r += 20.0
	return r


## Px até a beira do piso ou até o primeiro obelisco.
func _clear_run(o: Vector2, d: Vector2, most: float) -> float:
	var r := 30.0
	while r < most:
		var q := o + d * r
		if q.distance_to(arena.center) > arena.radius - ArenaGrid.RING or ArenaGrid.blocks(q, 6.0):
			break
		r += 12.0
	return r


func _cast_rays() -> void:
	for i in RAYS:
		ray[i] = _clear_run(from, dir.rotated(ray_angle(i)), length)


func ray_angle(i: int) -> float:
	return half * (float(i) / float(RAYS - 1) * 2.0 - 1.0)


## Raio do ANEL e das ondas da ONDA agora (−1: ainda não saiu).
func ring_r() -> float:
	return length - speed * maxf(0.0, t - tele)


func wave_r(k: int) -> float:
	var s := t - tele - beat * float(k)
	return 40.0 + s * speed if s >= 0.0 else -1.0


## Meio da abertura `j` da onda `k` (três por onda, alternadas).
func wave_gap(k: int, j: int) -> float:
	return gap_at + TAU / 3.0 * float(j) + (PI / 3.0 if k % 2 == 1 else 0.0)


func gap_now() -> float:
	return gap_at + gap_spin * maxf(0.0, t - tele)


## Quanto a parede do MURO já andou desde a beira.
func wall_run() -> float:
	return speed * maxf(0.0, t - tele)


func _attack_tick(_delta: float, player: Node2D, b: Node) -> void:
	var p := player.global_position
	match word:
		RAIO:
			for k in spot.size():
				if t < hit_t[k]:
					continue
				if spot_done[k] == 0:
					spot_done[k] = 1
					Sfx.at(Sfx.RIFT, p)
					Cam.kick_in(get_tree(), 2.5)
				if t < hit_t[k] + float(_c["raio_s"]) and Geometry2D.get_closest_point_to_segment(p, spot[k], spot_to[k]).distance_to(p) < size * 0.5 + PLAYER_R:
					_hurt(player)
		ANEL:
			if t >= tele:
				var off := p - from
				if absf(off.length() - ring_r()) < size + PLAYER_R and absf(angle_difference(off.angle(), gap_now())) > gap - 0.06:
					_hurt(player)
		CHUVA:
			for k in spot.size():
				if spot_done[k] == 0 and t >= hit_t[k]:
					spot_done[k] = 1
					_stamp(spot[k], player)
		ONDA:
			if t < tele:
				from = (b.get("body") as Node2D).global_position
			else:
				var off := p - from
				for k in count:
					var r := wave_r(k)
					if r < 0.0 or absf(off.length() - r) > size * 0.5 + PLAYER_R:
						continue
					var safe := false
					for j in 3:
						safe = safe or absf(angle_difference(off.angle(), wave_gap(k, j))) < gap
					if not safe:
						_hurt(player)
		MURO:
			if t >= tele:
				var off := p - from
				if absf(off.dot(dir) - wall_run()) < size * 0.5 + PLAYER_R and absf((p - arena.center).dot(Vector2(-dir.y, dir.x)) - gap_at) > gap * 0.5 - PLAYER_R:
					_hurt(player)
		OLHO:
			_eye_tick(p, player, b)
		FIM:
			_fim_tick(p, player, b)
	if t >= tele + act:
		clear_attack()


## O cone segue o jogador até `lock_s` antes do golpe; travado, queima enquanto dura.
func _eye_tick(p: Vector2, player: Node2D, b: Node) -> void:
	if t < tele:
		if t < tele - float(_c["olho_lock_s"]):
			from = (b.get("body") as Node2D).global_position
			var turn := angle_difference(dir.angle(), (p - from).angle())
			dir = dir.rotated(clampf(turn, -0.04, 0.04))
		_cast_rays()
		return
	if spot_done.is_empty():
		spot_done.append(1)
		Sfx.at(Sfx.RIFT, from)
		Cam.kick_in(get_tree(), 4.0)
	var off := p - from
	var a := angle_difference(dir.angle(), off.angle())
	if absf(a) < half and off.length() < ray[clampi(roundi((a / half + 1.0) * 0.5 * float(RAYS - 1)), 0, RAYS - 1)] + PLAYER_R * 0.5:
		_hurt(player)


func locked() -> bool:
	return word == OLHO and t >= tele - float(_c["olho_lock_s"])


## Três letras no chão, uma a cada `beat` s; pisar numa escrita desfaz tudo. Prontas, o teto cai em salvas.
func _fim_tick(p: Vector2, player: Node2D, b: Node) -> void:
	if curse >= 0:
		if curse_n < 3 and t >= tele * float(curse_n + 1) / 3.0:
			curse_n += 1
			Sfx.at(Sfx.LAND, spot[curse_n - 1])
			Cam.kick_in(get_tree(), 2.0)
			Parts.burst(get_tree(), Parts.SPARK, spot[curse_n - 1], 14, 200.0, -PI * 0.5, TAU, AlphWords.EMBER, 2.0, 0.4)
		for k in curse_n:
			if AlphGlyphs.on_slab(p + Vector2(0, 6), spot[k]):
				undone += 1
				Sfx.ui(Sfx.BREAK)
				Cam.kick_in(get_tree(), 5.0)
				Parts.burst(get_tree(), Parts.DEBRIS, spot[k], 20, 260.0, -PI * 0.5, 2.8, Color("d8b27a"), 5.0, 0.8, spot[k].y + 16.0)
				_expose_core(b, float(_c["undo_s"]))
				return
		if t >= tele + float(_c["fim_grace_s"]): # ficou pronta
			curse = -1
			curse_n = 0
			spot.clear()
			size = float(_c["rock_r"])
			for k in int(_c["rocks"]):
				spot.append(p if k % 6 == 0 else arena.random_floor_point(Rng.elite, 30.0))
				hit_t.append(t + float(_c["rock_tell_s"]) + 0.55 * float(k / 6) + 0.04 * float(k % 6))
				spot_done.append(0)
			Cam.rumble_in(get_tree(), 5.0, 1.6)
		return
	for k in spot.size():
		if spot_done[k] == 0 and t >= hit_t[k]:
			spot_done[k] = 1
			_stamp(spot[k], player)


## Letra (ou pedra) que bate no chão.
func _stamp(at: Vector2, player: Node2D) -> void:
	Sfx.at(Sfx.LAND, at)
	Cam.kick_in(get_tree(), 1.5)
	Parts.burst(get_tree(), Parts.DUST, at, 8, 150.0, -PI * 0.5, TAU, AlphWords.DUST, 8.0, 0.5)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 6, 200.0, -PI * 0.5, 2.6, Color("b98c5a"), 4.0, 0.6, at.y + 8.0)
	if player.global_position.distance_squared_to(at) < (size + PLAYER_R) * (size + PLAYER_R):
		_hurt(player)


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.7
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)
