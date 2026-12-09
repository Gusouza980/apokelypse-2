class_name BuffAura
extends Node2D

## Visual dos potenciadores no jogador (plano 2026-12-03-potenciadores, T3): ao lançar, um anel que se abre e setas
## que sobem na cor do tipo; enquanto houver acúmulo, uma elipse no chão pulsando, mais forte com mais acúmulos.
## É um nó só (peça única, CLAUDE.md 1.1); os anéis e setas vivem em arrays fixos, sem alocar por quadro.

const MAX_RINGS := 6
const RING_LIFE := 0.55
const RING_FROM := 14.0
const RING_TO := 46.0
const ARROW_LIFE := 0.7
const ARROW_RISE := 34.0
const ARROWS := 3
## Elipse do chão: achatada como a perspectiva da clareira (a mira usa 0,85 na vertical).
const GROUND_RX := 30.0
const GROUND_RY := 12.0
const GROUND_Y := 14.0

var _ring_age := PackedFloat32Array()
var _ring_tint := PackedColorArray()
var _ring_n := 0
var _arrow_age := PackedFloat32Array()
var _arrow_tint := PackedColorArray()
var _arrow_x := PackedFloat32Array()
var _arrow_n := 0
var _ground_tint := Color.WHITE
var _ground_level := 0.0 ## 0 = sem acúmulo; sobe até 1 com os acúmulos cheios
var _clock := 0.0


func _ready() -> void:
	z_index = -1
	_ring_age.resize(MAX_RINGS)
	_ring_tint.resize(MAX_RINGS)
	_arrow_age.resize(MAX_RINGS * ARROWS)
	_arrow_tint.resize(MAX_RINGS * ARROWS)
	_arrow_x.resize(MAX_RINGS * ARROWS)
	# Frenesi (melhoria syn_frenzy): só o jogador tem `frenzy_n`; o visual dele é um nó filho, criado uma vez.
	var host := get_parent()
	if host and "frenzy_n" in host:
		var frenzy := FrenzyFx.new()
		frenzy.name = "FrenzyFx"
		add_child(frenzy)


## Um lançamento: anel + setas na cor `tint`.
func pulse(tint: Color) -> void:
	var slot := _ring_n % MAX_RINGS
	_ring_age[slot] = 0.0
	_ring_tint[slot] = tint
	_ring_n += 1
	for k in ARROWS:
		var a := (_arrow_n % (MAX_RINGS * ARROWS))
		_arrow_age[a] = -float(k) * 0.07
		_arrow_tint[a] = tint
		_arrow_x[a] = (float(k) - 1.0) * 14.0
		_arrow_n += 1
	set_process(true)


## O que a elipse do chão mostra agora (chamado pelo jogador a cada quadro com o estado dos potenciadores).
func set_ground(tint: Color, level: float) -> void:
	if level != _ground_level or tint != _ground_tint:
		_ground_level = level
		_ground_tint = tint
		set_process(true)


func is_active() -> bool:
	return _ground_level > 0.0 or _live_rings() > 0


func _live_rings() -> int:
	var n := 0
	for i in mini(_ring_n, MAX_RINGS):
		if _ring_age[i] < RING_LIFE:
			n += 1
	return n


func _process(delta: float) -> void:
	_clock += delta
	for i in mini(_ring_n, MAX_RINGS):
		_ring_age[i] += delta
	for i in mini(_arrow_n, MAX_RINGS * ARROWS):
		_arrow_age[i] += delta
	queue_redraw()
	if _ground_level <= 0.0 and _live_rings() == 0 and _arrow_age_done():
		set_process(false)


func _arrow_age_done() -> bool:
	for i in mini(_arrow_n, MAX_RINGS * ARROWS):
		if _arrow_age[i] < ARROW_LIFE:
			return false
	return true


func _draw() -> void:
	if _ground_level > 0.0:
		var pulse_a := 0.5 + 0.5 * sin(_clock * 3.2)
		var alpha := 0.16 + 0.14 * _ground_level + 0.06 * pulse_a
		draw_set_transform(Vector2(0.0, GROUND_Y), 0.0, Vector2(1.0, GROUND_RY / GROUND_RX))
		draw_circle(Vector2.ZERO, GROUND_RX, Color(_ground_tint, alpha * 0.6))
		draw_arc(Vector2.ZERO, GROUND_RX, 0.0, TAU, 40, Color(_ground_tint.lightened(0.35), alpha + 0.25), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in mini(_ring_n, MAX_RINGS):
		var t := _ring_age[i] / RING_LIFE
		if t >= 1.0:
			continue
		var r := lerpf(RING_FROM, RING_TO, 1.0 - (1.0 - t) * (1.0 - t))
		draw_set_transform(Vector2(0.0, GROUND_Y), 0.0, Vector2(1.0, GROUND_RY / GROUND_RX))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(_ring_tint[i].lightened(0.3), (1.0 - t) * 0.9), 3.0 * (1.0 - t) + 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in mini(_arrow_n, MAX_RINGS * ARROWS):
		var age := _arrow_age[i]
		if age < 0.0 or age >= ARROW_LIFE:
			continue
		var u := age / ARROW_LIFE
		var at := Vector2(_arrow_x[i], GROUND_Y - 4.0 - ARROW_RISE * u)
		var c := Color(_arrow_tint[i].lightened(0.45), (1.0 - u) * 0.95)
		draw_line(at + Vector2(-5.0, 4.0), at, c, 2.0)
		draw_line(at, at + Vector2(5.0, 4.0), c, 2.0)
		draw_line(at + Vector2(-5.0, 9.0), at + Vector2(0.0, 5.0), c, 2.0)
		draw_line(at + Vector2(0.0, 5.0), at + Vector2(5.0, 9.0), c, 2.0)
