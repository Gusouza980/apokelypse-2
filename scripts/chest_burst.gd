extends Node2D

## Estouro do baú (plano 2026-12-08-baus-e-mapa-do-tesouro, B6): VFX único, um nó curto por baú aberto (≈15 por run,
## CLAUDE.md 1.1). Fica no pé do baú, com o y-sort do mundo. Em LIFE s:
## - clarão dourado e dois anéis que se abrem;
## - a tampa salta girando e cai; no baú com cadeado o cadeado pula para o lado e o corpo aberto some devagar, com
##   raios de luz saindo de dentro;
## - no baú pequeno, tábuas (retângulos de madeira) voam e quicam no chão.
## Estado em arrays pré-alocados em setup; nada é alocado por quadro.

const LIFE := 0.8
const GRAVITY := 900.0
const RING_TO := 64.0
const PLANKS := 6
const GOLD := Color("ffd23f")
const LIGHT := Color(1.0, 0.9, 0.55)
const WOOD := Color("a8703a")
const WOOD_DARK := Color("4a2c16")

var kind := 0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
## Peças: 0 = tampa, 1 = cadeado (baú grande), 2.. = tábuas (baú pequeno).
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _rot := PackedFloat32Array()
var _spin := PackedFloat32Array()
var _n := 0
var _lid_size := Vector2.ZERO
var _body_size := Vector2.ZERO
var _lock_size := Vector2.ZERO


func setup(chest_kind: int) -> void:
	kind = chest_kind
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = int(absf(global_position.x) * 31.0 + absf(global_position.y) * 17.0)
	var small := kind == 0
	_lid_size = ChestArt.size_of(ChestArt.SMALL_LID if small else ChestArt.BIG_LID)
	_body_size = ChestArt.size_of(ChestArt.SMALL_BODY if small else ChestArt.BIG_BODY)
	_lock_size = ChestArt.size_of(ChestArt.LOCK)
	_n = 2 + (PLANKS if small else 0)
	_pos.resize(_n)
	_vel.resize(_n)
	_rot.resize(_n)
	_spin.resize(_n)
	var lid_y := -_body_size.y - _lid_size.y * 0.5
	_pos[0] = Vector2(0.0, lid_y)
	_vel[0] = Vector2(_rng.randf_range(-60.0, 60.0), -380.0 if small else -330.0)
	_spin[0] = _rng.randf_range(-7.0, 7.0)
	_pos[1] = Vector2(0.0, -_body_size.y)
	_vel[1] = Vector2(_rng.randf_range(90.0, 140.0) * (1.0 if _rng.randf() < 0.5 else -1.0), -260.0)
	_spin[1] = _rng.randf_range(-12.0, 12.0)
	for i in range(2, _n):
		var a := -PI * 0.5 + _rng.randf_range(-1.2, 1.2)
		_pos[i] = Vector2(_rng.randf_range(-10.0, 10.0), -_body_size.y * _rng.randf_range(0.2, 0.8))
		_vel[i] = Vector2.from_angle(a) * _rng.randf_range(160.0, 300.0)
		_spin[i] = _rng.randf_range(-14.0, 14.0)


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	for i in _n:
		var v := _vel[i]
		v.y += GRAVITY * delta
		var p := _pos[i] + v * delta
		if p.y > 0.0:
			# Quica no chão (o pé do baú), perdendo força.
			p.y = 0.0
			v = Vector2(v.x * 0.5, -v.y * 0.3)
			_spin[i] *= 0.5
		_pos[i] = p
		_vel[i] = v
		_rot[i] += _spin[i] * delta
	queue_redraw()


func _draw() -> void:
	var u := _t / LIFE
	var fade := 1.0 - u
	var mid := Vector2(0.0, -_body_size.y * 0.6)
	# Clarão e anéis dourados.
	if u < 0.25:
		var f := 1.0 - u / 0.25
		draw_circle(mid, 10.0 + 22.0 * (1.0 - f), Color(LIGHT, 0.75 * f))
	var r1 := RING_TO * (1.0 - pow(1.0 - u, 3.0))
	draw_arc(mid, r1, 0.0, TAU, 32, Color(GOLD, 0.9 * fade), 4.0 * fade + 1.0)
	if u > 0.15:
		var u2 := (u - 0.15) / 0.85
		draw_arc(mid, RING_TO * 0.6 * (1.0 - pow(1.0 - u2, 3.0)), 0.0, TAU, 28, Color(LIGHT, 0.6 * (1.0 - u2)), 2.0)
	var white := Color(1, 1, 1, fade)
	if kind == 1:
		# Corpo aberto que some, com raios de luz saindo da boca.
		var body := Rect2(-_body_size.x * 0.5, -_body_size.y, _body_size.x, _body_size.y)
		for j in 5:
			var a := -PI * 0.5 + (float(j) - 2.0) * 0.32
			var tip := Vector2(0.0, body.position.y) + Vector2.from_angle(a) * (30.0 + 26.0 * u)
			draw_line(Vector2(float(j - 2) * 6.0, body.position.y), tip, Color(LIGHT, 0.5 * fade), 3.0)
		draw_texture_rect(ChestArt.tex(ChestArt.BIG_BODY), body, false, white)
		_piece(ChestArt.tex(ChestArt.LOCK), 1, _lock_size, white)
	else:
		for i in range(2, _n):
			draw_set_transform(_pos[i], _rot[i], Vector2.ONE)
			draw_rect(Rect2(-6.0, -2.0, 12.0, 4.0), Color(WOOD_DARK, fade))
			draw_rect(Rect2(-5.0, -1.0, 10.0, 2.0), Color(WOOD, fade))
	_piece(ChestArt.tex(ChestArt.SMALL_LID if kind == 0 else ChestArt.BIG_LID), 0, _lid_size, white)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _piece(tex: Texture2D, i: int, size: Vector2, tint: Color) -> void:
	draw_set_transform(_pos[i], _rot[i], Vector2.ONE)
	draw_texture_rect(tex, Rect2(-size * 0.5, size), false, tint)
