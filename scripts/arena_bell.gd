extends Node

## Arena da Torre Sino: o Ho-Oh (plano docs/plans/2026-12-24-johto.md, J13; números em data/legend_finales.json `arenas.bell`).
## Seis sinos em hexágono, com a regra do mapa (BellChime): ande contra um e a onda acorda os vizinhos, cada um mais forte. A onda de
## passo `stag_step` ou mais que alcança o Ho-Oh corta o golpe dele e o deixa Exposto; as fracas só beliscam. Como o sino do passo 3
## fica a dois sinos do primeiro, o que se aprende é tocar LONGE dele. Qualquer onda apaga o fogo sagrado e espalha as cinzas.
## Cada Grande Sino acordado no mapa (BellSong.woken) encurta o descanso. Todos os golpes são daqui (`cast: "arena"`), em arrays; o
## desenho é do BellMoves, o lugar é do BellArenaArt.

enum { NONE, FEATHERS, FIRE, PASS, TOLL, ASHES, STAR, ROAD }
const IDS: Array[String] = ["", "rainbow-feathers", "sacred-fire", "golden-pass", "carillon", "sacred-ash", "sky-star", "rainbow-road"]
const PLAYER_R := 12.0
const HIT_S := 0.20
const BEASTS: Array[int] = [243, 245, 244] ## na ordem dos montes de cinza: raio, cristal, brasa
const BOSS_BIT := 62
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")

var arena: GymArena
var art: BellArenaArt
var chime: BellChime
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
## Penas: rumo, distância de agora e estado (0 vai, 1 cravada, 2 volta, 3 acabou).
var fe_o := Vector2.ZERO
var fe_a := PackedFloat32Array()
var fe_at := PackedVector2Array()
var fe_st := PackedByteArray()
var fe_t := PackedFloat32Array()
var fe_len := PackedFloat32Array()
## Lótus de fogo sagrado: ficam depois do golpe.
var lo_at := PackedVector2Array()
var lo_t := PackedFloat32Array() ## s até abrir (negativo: aberta)
var lo_left := PackedFloat32Array()
## Voos: de onde, para onde, quando sai cada um.
var ln_a := PackedVector2Array()
var ln_b := PackedVector2Array()
var ln_t := PackedFloat32Array()
## Badaladas do Carrilhão: sino, e o raio de agora.
var to_at := PackedVector2Array()
var to_r := 0.0
## Cinzas e bestas.
var as_at := PackedVector2Array()
var as_st := PackedByteArray() ## 0 monte, 1 soprado, 2 virou besta
var be_at := PackedVector2Array()
var be_a := PackedFloat32Array()
var be_t := PackedFloat32Array() ## negativo: ainda mira; positivo: s correndo
var beasts: Array[PmdSprite] = []
## Caminho do arco-íris.
var road_a := 0.0
var road_k := 0.0 ## 0 apagado, (0,1) aviso, 1 em chamas
var body_at := Vector2.ZERO
var dazed := 0.0 ## s que ainda fica no chão, tonto (desenho)
## Checks.
var hits := 0
var falls := 0 ## vezes que os sinos o derrubaram
var nibbles := 0
var scattered := 0
var rose := 0
var muted := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _stopped := false
var _moves: BellMoves
var _hud: BellHud
var _state := PackedFloat32Array()


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	a.own_warn = true
	casts.resize(IDS.size())
	chime = BellChime.new()
	chime.name = "Chime"
	add_child(chime)
	chime.setup(cfg["chime"])
	chime.touch = 58.0
	chime.rest_k = 1.0 - float(cfg["great_k"]) * float(BellSong.woken)
	var i := 0
	for b in a.blocks: # cada base de pedra leva um sino
		var r := Rect2(Vector2(b.tiles.position) * GymArena.TILE, Vector2(b.tiles.size) * GymArena.TILE)
		chime.add(r.get_center() + Vector2(0, 6), i % 3)
		i += 1
	chime.rang.connect(_on_rang)
	_state.resize(chime.size())
	art = BellArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	_moves = BellMoves.new()
	a.add_child(_moves)
	_moves.setup(self, a)
	for k in 3:
		var s := PmdSprite.new()
		s.name = "Beast%d" % k
		s.scale = Vector2(2.6, 2.6)
		s.z_as_relative = false
		s.z_index = 2
		s.visible = false
		a.add_child(s)
		s.use_line(BEASTS[k], SiteEvent.book(BEASTS[k]))
		s.loop("Walk", 2.2)
		beasts.append(s)
	_hud = BellHud.new()
	_hud.name = "BellHud"
	add_child(_hud)
	_hud.setup(self)


func set_rage(on: bool) -> void:
	fury = on
	art.set_rage(on)


func stop() -> void:
	_stopped = true
	clear_attack()
	lo_at.clear()
	lo_t.clear()
	lo_left.clear()
	chime.quiet()
	chime.locked = true
	art.set_rage(false)


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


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
	_hit_cd = maxf(0.0, _hit_cd - delta)
	dazed = maxf(0.0, dazed - delta)
	chime.tick(delta, player)
	_wave_tick(body, b)
	_lotus_tick(delta, player)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, body)
	body_at = body.global_position


# ---------------------------------------------------------------- sinos

func _on_rang(i: int, step: int, _fire: bool) -> void:
	Parts.burst(get_tree(), Parts.LEAF, chime.foot[i] + Vector2(0, -60), 5, 150.0, -PI * 0.5, TAU, Color("a84a4c"), 5.0, 0.8)
	if chime.kind[i] == BellLayout.SUZU:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(_c["suzu_heal"])))
			SiteBoon.grant("", 0.0, float(_c["suzu_boon"]) * float(step), float(_c["suzu_s"]), "GUIZOS")


## A onda do jogador: derruba o Ho-Oh se vier forte, apaga o fogo e espalha a cinza por onde passa.
func _wave_tick(body: Node2D, b: Node) -> void:
	for w in chime.w_at.size():
		var at := chime.w_at[w]
		var r2 := chime.w_r[w] * chime.w_r[w]
		for i in range(lo_at.size() - 1, -1, -1):
			if lo_at[i].distance_squared_to(at) < r2:
				Parts.burst(get_tree(), Parts.DUST, lo_at[i], 4, 90.0, -PI * 0.5, 2.0, Color("c8c5cb"), 6.0, 0.5)
				_lotus_drop(i)
		for i in as_at.size():
			if as_st[i] == 0 and as_at[i].distance_squared_to(at) < r2:
				_blow(i)
		if (chime.w_hit[w] >> BOSS_BIT) & 1 != 0 or body.global_position.distance_squared_to(at) > r2:
			continue
		chime.w_hit[w] |= 1 << BOSS_BIT
		var most := float(body.get("max_hp"))
		if chime.w_step[w] < int(_c["stag_step"]):
			nibbles += 1
			body.call("hurt", most * float(_c["nibble_k"]), "Sino")
			continue
		var secs := float(_c["stag_s"])
		if (b.get("brain") as Node).call("stagger", secs):
			falls += 1
			dazed = secs
			clear_attack()
			body.global_position = ArenaGrid.nearest_free(body.global_position, 18.0)
			body.call("hurt", most * float(_c["stag_k"]), "Sino")
			Cam.kick_in(get_tree(), 6.0)
			Sfx.ui(Sfx.LAND)
			_announce("OS SINOS O DERRUBARAM! Ataque agora", 2.4)
			for k in 7:
				Parts.burst(get_tree(), Parts.FEATHER, body.global_position + Vector2(0, -40), 2, 220.0, TAU * float(k) / 7.0, 0.8, BellMoves.SEVEN[k], 6.0, 1.0)


func _blow(i: int) -> void:
	as_st[i] = 1
	scattered += 1
	Sfx.at(Sfx.LAND, as_at[i])
	Parts.burst(get_tree(), Parts.DUST, as_at[i], 12, 200.0, -PI * 0.5, 3.0, Color("adaaae"), 9.0, 0.7)


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var k := IDS.find(mv.id)
	if what != NONE or player == null or k <= NONE or dazed > 0.0:
		return -1.0
	if k == TOLL and _ready_n() < 2:
		return -1.0 # sem sinos descansados não há com que tocar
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
		FEATHERS: # leque de sete cores: vão, cravam, voltam
			fe_o = o
			for i in n:
				var a := to_p.angle() + (float(i) - float(n - 1) * 0.5) * mv.spread
				fe_a.append(a)
				fe_at.append(o + Vector2.from_angle(a) * 46.0)
				fe_st.append(0)
				fe_t.append(0.0)
				fe_len.append(_free_len(o, a, reach))
			act = reach / speed * 2.0 + mv.life + 0.3
		FIRE:
			for i in n: # uma no jogador, as outras em volta, com espaço para sair
				var q := p if i == 0 else p + Vector2.from_angle(to_p.angle() + TAU * float(i) / float(n - 1)) * rng.randf_range(120.0, 185.0)
				q = _inside(q, 40.0)
				if ArenaGrid.blocks(q, 20.0):
					continue
				_lotus(q, tele + beat * float(i % 3), mv.life)
			if float(body.get("hp")) < float(body.get("max_hp")) * float(_c["mute_below"]):
				_mute(int(_c["mute_n"]), rng)
			act = beat * 2.0 + 0.4
		PASS:
			_flight(o, p, tele)
			act = ln_a[0].distance_to(ln_b[0]) / speed + 0.1
		TOLL:
			for i in chime.size():
				if chime.can(i):
					to_at.append(chime.foot[i])
			act = reach / speed + 0.2
			Sfx.ui(Sfx.LEGEND)
		ASHES:
			var a0 := (p - arena.center).angle() + PI / 3.0
			for i in 3:
				as_at.append(arena.center + Vector2.from_angle(a0 + TAU * float(i) / 3.0) * float(_c["ash_r"]))
				as_st.append(0)
				be_at.append(as_at[i])
				be_a.append(0.0)
				be_t.append(-99.0)
			act = beat + float(_c["beast_aim_s"]) + reach / speed + 0.2
		STAR: # três voos que se cruzam onde o jogador estava, um depois do outro
			var a0 := to_p.angle()
			for i in n:
				var d := Vector2.from_angle(a0 + spin * PI * float(i) / float(n))
				var side := 1.0 if i % 2 == 0 else -1.0
				_flight(_edge_from(p, -d * side), p, tele + beat * float(i))
			act = beat * float(n - 1) + ln_a[n - 1].distance_to(ln_b[n - 1]) / speed + 0.1
		ROAD:
			road_a = (p - arena.center).angle()
			road_k = 0.01
	what = k
	t = 0.0
	casts[k] += 1
	Sfx.ui(Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	what = NONE
	t = 0.0
	fe_a.clear()
	fe_at.clear()
	fe_st.clear()
	fe_t.clear()
	fe_len.clear()
	ln_a.clear()
	ln_b.clear()
	ln_t.clear()
	to_at.clear()
	to_r = 0.0
	as_at.clear()
	as_st.clear()
	be_at.clear()
	be_a.clear()
	be_t.clear()
	road_k = 0.0
	for s in beasts:
		s.visible = false


func _ready_n() -> int:
	var n := 0
	for i in chime.size():
		n += 1 if chime.can(i) else 0
	return n


## O fogo pousa em sinos prontos: calam por um tempo, e a corrente tem de dar a volta.
func _mute(n: int, rng: RandomNumberGenerator) -> void:
	var from := rng.randi() % chime.size()
	for i in chime.size():
		var k := (from + i * 2 + i / 3) % chime.size()
		if n > 0 and chime.state[k] == BellChime.READY:
			chime.mute(k, float(_c["mute_s"]))
			_lotus(chime.foot[k] + Vector2(0, 4), 0.0, float(_c["mute_s"]))
			muted += 1
			n -= 1


func _lotus(at: Vector2, after: float, life: float) -> void:
	lo_at.append((at * 0.5).round() * 2.0)
	lo_t.append(after)
	lo_left.append(life)


func _lotus_drop(i: int) -> void:
	lo_at.remove_at(i)
	lo_t.remove_at(i)
	lo_left.remove_at(i)


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


func _free_len(o: Vector2, a: float, most: float) -> float:
	var d := Vector2.from_angle(a)
	var q := 60.0
	while q < most and not ArenaGrid.blocks(o + d * q, 6.0):
		q += 12.0
	return q


## Da beira do disco, no rumo `d` a partir de `p`.
func _edge_from(p: Vector2, d: Vector2) -> Vector2:
	var q := p
	for k in 80:
		if (q - arena.center).length() > arena.radius - ArenaGrid.RING - 40.0:
			break
		q += d * 20.0
	return _inside(q, 40.0)


## Voo rasante que passa por `through` e segue: `len` px ao todo, dentro do disco.
func _flight(from: Vector2, through: Vector2, when: float) -> void:
	var d := (through - from).normalized() if through.distance_squared_to(from) > 4.0 else Vector2.DOWN
	ln_a.append(from)
	ln_b.append(_inside(from + d * reach, 40.0))
	ln_t.append(when)


func _attack_tick(delta: float, player: Node2D, body: Node2D) -> void:
	var p := player.global_position
	match what:
		FEATHERS:
			_feather_tick(delta, player, body)
		PASS, STAR:
			for i in ln_a.size():
				var q := flight_at(i)
				if q < 0.0:
					if what == STAR and i == 0 and t < tele: # sobe e some da vista até o primeiro voo
						body.set("hold_t", maxf(float(body.get("hold_t")), 0.1))
					continue
				var whole := ln_a[i].distance_to(ln_b[i])
				if q > whole:
					continue
				var at := ln_a[i].lerp(ln_b[i], q / whole)
				body.set("hold_t", maxf(float(body.get("hold_t")), 0.12))
				body.global_position = at
				if p.distance_squared_to(at) < pow(width * 0.5 + PLAYER_R * 0.4, 2.0):
					_hurt(player)
			if t >= tele + act - delta * 2.0:
				body.global_position = ArenaGrid.nearest_free(body.global_position, 18.0)
		TOLL:
			if t >= tele:
				if t - delta < tele:
					Sfx.ui(Sfx.TEMPLE_BELL)
					Cam.kick_in(get_tree(), 4.0)
				to_r = minf(reach, 40.0 + (t - tele) * speed)
				for at in to_at:
					if absf(p.distance_to(at) - to_r) < width * 0.5 + PLAYER_R * 0.4 and to_r < reach:
						_hurt(player)
		ASHES:
			_ash_tick(delta, player)
		ROAD:
			road_k = 1.0 if t >= tele else maxf(0.01, t / tele)
			body.set("hold_t", maxf(float(body.get("hold_t")), 0.12))
			body.global_position = body.global_position.move_toward(arena.center, 520.0 * delta) # ele é o sol no meio
			if t >= tele:
				road_a += spin * speed * delta
				if not on_road(p):
					_hurt(player)
	if t >= tele + act:
		clear_attack()


## px já voados na faixa `i`; negativo: ainda não saiu.
func flight_at(i: int) -> float:
	return (t - ln_t[i]) * speed


func _feather_tick(delta: float, player: Node2D, body: Node2D) -> void:
	if t < tele:
		return
	var p := player.global_position
	for i in fe_a.size():
		match fe_st[i]:
			0:
				fe_at[i] += Vector2.from_angle(fe_a[i]) * speed * delta
				if fe_at[i].distance_to(fe_o) >= fe_len[i]:
					fe_st[i] = 1
					fe_t[i] = act - reach / speed * 2.0 - 0.3
					Sfx.at(Sfx.CLICK, fe_at[i])
			1:
				fe_t[i] -= delta
				if fe_t[i] <= 0.0:
					fe_st[i] = 2
			2:
				var to := body.global_position - fe_at[i]
				fe_a[i] = to.angle()
				fe_at[i] += to.limit_length(speed * 1.15 * delta)
				if to.length_squared() < 40.0 * 40.0:
					fe_st[i] = 3
		if fe_st[i] != 1 and fe_st[i] != 3:
			var off := p - fe_at[i]
			var d := Vector2.from_angle(fe_a[i])
			if absf(off.dot(d)) < 40.0 and absf(off.dot(Vector2(-d.y, d.x))) < width * 0.5 + PLAYER_R * 0.4:
				_hurt(player)


func _lotus_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	var r := float(_c["lotus_r"])
	for i in range(lo_at.size() - 1, -1, -1):
		var before := lo_t[i]
		lo_t[i] -= delta
		if lo_t[i] > 0.0:
			continue
		if before > 0.0:
			Sfx.at(Sfx.SURGE, lo_at[i])
			Parts.burst(get_tree(), Parts.EMBER, lo_at[i], 6, 170.0, -PI * 0.5, 2.0, Color("f07fb8"), 5.0, 0.5)
		lo_left[i] -= delta
		if p.distance_squared_to(lo_at[i]) < pow(r + PLAYER_R * 0.4, 2.0):
			_hurt(player)
		if lo_left[i] <= 0.0:
			_lotus_drop(i)


## Os montes: quem passa por cima os espalha. O que sobrar vira uma besta, que mira, corre uma vez e some.
func _ash_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	var up := tele + beat
	for i in as_at.size():
		if as_st[i] == 0:
			if p.distance_squared_to(as_at[i]) < pow(float(_c["ash_touch"]), 2.0):
				_blow(i)
			elif t >= up:
				as_st[i] = 2
				rose += 1
				be_t[i] = -float(_c["beast_aim_s"])
				be_a[i] = (p - as_at[i]).angle()
				beasts[i].visible = true
				Sfx.at(Sfx.SURGE, as_at[i])
				Parts.burst(get_tree(), Parts.DUST, as_at[i], 12, 190.0, -PI * 0.5, 2.4, Color("adaaae"), 9.0, 0.7)
			else:
				continue
		if as_st[i] != 2:
			continue
		var s := beasts[i]
		be_t[i] += delta
		if be_t[i] < 0.0:
			if be_t[i] < -0.35: # a mira trava pouco antes de sair
				be_a[i] = lerp_angle(be_a[i], (p - be_at[i]).angle(), 0.2)
		elif be_t[i] * speed < reach and _still_in(be_at[i]):
			be_at[i] += Vector2.from_angle(be_a[i]) * speed * delta
			if p.distance_squared_to(be_at[i]) < pow(width * 0.5 + PLAYER_R * 0.4, 2.0):
				_hurt(player)
		else:
			if s.visible:
				Parts.burst(get_tree(), Parts.MOTE, be_at[i] + Vector2(0, -20), 12, 150.0, 0.0, TAU, BurnedBeast.TINT[[0, 2, 1][i]], 5.0, 0.6)
			s.visible = false
			continue
		s.position = (be_at[i] - arena.global_position).round()
		s.facing = PmdSprite.dir_from_angle(be_a[i])
		s.modulate = Color(1, 1, 1, 0.65 if be_t[i] < 0.0 else 0.92)
		s.advance(delta)


func _still_in(p: Vector2) -> bool:
	return (p - arena.center).length() < arena.radius - ArenaGrid.RING - 20.0


## O caminho do arco-íris em volta do meio: uma faixa de meia largura `width` nos dois lados do Ho-Oh; o miolo também queima.
func on_road(p: Vector2) -> bool:
	var off := p - arena.center
	var n := Vector2.from_angle(road_a + PI * 0.5)
	return absf(off.dot(n)) < width and off.length() > float(_c["sun_r"])


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.6
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)
