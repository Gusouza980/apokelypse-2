class_name BurnedBeast
extends Node2D

## Uma das três bestas correndo pela rota do salão (plano docs/plans/2026-12-24-johto.md, J6; quem manda é o BurnedHunt). Aparece à
## vista (`call_s` s, parada, com a rota acesa), corre atropelando a horda e deixa atrás de si o que machuca: faísca (Raikou), chama
## (Entei) ou gelo que só atrasa (Suicune). Numa viga caída ela derrapa e volta; se do outro lado da rota também há uma viga, está
## encurralada. Não tem vida: não se vence batendo.

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const DEX: Array[int] = [243, 244, 245]
const TYPES: Array[String] = ["electric", "fire", "water"]
const NAMES: Array[String] = ["Raikou", "Entei", "Suicune"]
const TINT: Array[Color] = [Color("ffe25a"), Color("ff7a34"), Color("7fe6f4")]
const DARK: Array[Color] = [Color("7a5a10"), Color("7a1c10"), Color("1c5a80")]
const BODY_R := 34.0
const TRAIL := 40
const STEP := 46.0
enum { CALL, RUN, SKID, CAUGHT, LEAVE }

var kind := 0
var state := CALL
var t := 0.0
var s := 0.0 ## px na rota
var way := 1.0
var trail := PackedVector2Array()
var trail_t := PackedFloat32Array() ## s de vida que faltam (≤ 0: vaga livre)
var bounces := 0
var _i := 0
var _spd := 400.0
var _c: Dictionary = {}
var _body: PmdSprite
var _run := 0.0
var _hit_cd := 0.0
var _dmg := 10.0
var _alpha := 1.0


func start(k: int, at: float, d: float, c: Dictionary, dmg_k: float) -> void:
	kind = k
	name = "BurnedBeast"
	add_to_group("burned_beast")
	s = at
	way = d
	_c = c
	_spd = float(c["spd"][k])
	_dmg = float(c["dmg"]) * dmg_k
	t = float(c["call_s"])
	trail.resize(TRAIL)
	trail_t.resize(TRAIL)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body = PmdSprite.new()
	_body.scale = Vector2(2.4, 2.4)
	add_child(_body)
	_body.use_line(DEX[k], SiteEvent.book(DEX[k]))
	_body.use_relief()
	_body.loop("Idle")
	_place()


func busy() -> bool:
	return state <= SKID


func _place() -> void:
	position = BurnedLayout.ring_at(s)
	_body.facing = PmdSprite.dir_from_angle((BurnedLayout.ring_dir(s) * way).angle())


## Um passo; `shut` são os portais fechados. Devolve true quando acabou de ser encurralada.
func tick(delta: float, player: Node2D, horde: HordeSystem) -> bool:
	t -= delta
	_hit_cd = maxf(0.0, _hit_cd - delta)
	for i in TRAIL:
		if trail_t[i] > 0.0:
			trail_t[i] -= delta
	var got := false
	match state:
		CALL:
			if fmod(t, 0.5) < delta:
				Parts.burst(get_tree(), Parts.DUST, position + Vector2(-way * 10.0, 4), 4, 120.0, -PI * 0.5, 2.2, Color("acafaf"), 7.0, 0.5)
			if t <= 0.0:
				state = RUN
				_body.loop("Walk", 2.2)
				Sfx.at(Sfx.SURGE, position)
		RUN:
			got = _run_tick(delta, player, horde)
		SKID:
			if t <= 0.0:
				state = RUN
				way = -way
				_body.loop("Walk", 2.2)
		CAUGHT, LEAVE:
			_alpha = clampf(t / 0.8, 0.0, 1.0)
			_body.modulate.a = ceilf(_alpha * 5.0) / 5.0
			if t <= 0.0:
				queue_free()
	if busy():
		_hazard(player)
	_body.advance(delta)
	queue_redraw()
	return got


func _run_tick(delta: float, player: Node2D, horde: HordeSystem) -> bool:
	var g := ahead(BODY_R + 34.0)
	if g >= 0:
		bounces += 1
		Sfx.at(Sfx.BREAK, position)
		Cam.kick_in(get_tree(), 5.0)
		Parts.burst(get_tree(), Parts.DEBRIS, position + BurnedLayout.ring_dir(s) * way * 40.0, 14, 260.0, (BurnedLayout.ring_dir(s) * -way).angle(), 1.8, Color("6b7682"), 5.0, 0.6, position.y + 14.0)
		if cut_off():
			catch_now()
			return true
		state = SKID
		t = float(_c["skid_s"])
		_body.loop("Idle")
		return false
	s += way * _spd * delta
	_run += _spd * delta
	_place()
	if _run >= STEP:
		_run -= STEP
		trail[_i] = position
		trail_t[_i] = float(_c["trail_s"])
		_i = (_i + 1) % TRAIL
	if horde != null:
		var r := float(_c["r"])
		for e in range(horde.count - 1, -1, -1):
			if (horde.flags[e] & HordeSystem.FLAG_DEAD) == 0 and position.distance_squared_to(horde.pos[e]) < r * r and horde.stun[e] < 0.4:
				horde.stun_for(e, 0.8)
				horde.hurt(e, horde.max_hp[e] * float(_c["foe_k"]), NAMES[kind])
	if player != null and position.distance_squared_to(player.global_position) < pow(BODY_R + 12.0, 2.0):
		_hurt(player, 1.0)
	return false


## Portal fechado a menos de `room` px à frente, ou -1.
func ahead(room: float) -> int:
	for g in 4:
		if BurnedLayout.shut[g] == 0:
			continue
		var gap := fposmod((BurnedLayout.gate_s(g) - s) * way, BurnedLayout.ring_len())
		if gap < room + 32.0:
			return g
	return -1


## Duas vigas ou mais no chão: não há volta completa, só o trecho entre elas.
static func cut_off() -> bool:
	return BurnedLayout.shut.count(1) >= 2


## A viga acabou de cair em `a`: em cima dela?
func pinned_by(a: Rect2) -> bool:
	return state == RUN and a.grow(BODY_R).has_point(position)


func catch_now() -> void:
	state = CAUGHT
	t = 1.8
	trail_t.fill(0.0)
	_body.loop("Idle")
	for k in 3:
		Parts.burst(get_tree(), Parts.SPARK, position - Vector2(0, 24), 14, 230.0 + 60.0 * k, -PI * 0.5, TAU, TINT[kind], 4.0, 0.7)


func leave() -> void:
	state = LEAVE
	t = 0.8
	trail_t.fill(0.0)


## O rastro: faísca e chama ferem, gelo atrasa.
func _hazard(player: Node2D) -> void:
	if player == null:
		return
	var p := player.global_position
	for i in TRAIL:
		if trail_t[i] > 0.0 and p.distance_squared_to(trail[i]) < 26.0 * 26.0:
			if kind == 2:
				player.set("slow_t", maxf(float(player.get("slow_t")), 0.5))
			else:
				_hurt(player, 0.5)
			return


func _hurt(player: Node2D, k: float) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.6
	player.call("hurt", _dmg * k, NAMES[kind], Stats.SPECIAL, Mastery.type_index(TYPES[kind]))


func _draw() -> void:
	for y in 5: # sombra de contato
		var w: float = [30.0, 46.0, 52.0, 46.0, 30.0][y]
		draw_rect(Rect2(-w, y * 4.0 - 8.0, w * 2.0, 4.0), Color(0.03, 0.03, 0.06, 0.45 * _alpha))
