class_name MahoganyFire
extends Node2D

## O fogo de um fogareiro de Mahogany (casa e arena, J11): três línguas quando há lenha, uma quando está no fim, vapor quando apaga.
## Um nó por fogareiro (são dez), com o pé na ordem de profundidade do mundo: quem passa na frente o tampa.

const SHELL := preload("res://assets/maps/mahogany_shell.png")
const STEPS := 9.0

var heat := 0.0: set = set_heat
var _wick := 20.0
var _beat := -1
var _clock := 0.0
var _steam := 0.0


func setup(foot: Vector2, wick: float) -> void:
	position = foot + Vector2(0, 0.5) # logo na frente da peça
	_wick = wick
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_heat(v: float) -> void:
	if heat > 0.0 and v <= 0.0:
		_steam = 1.6
	heat = v


func _process(delta: float) -> void:
	if heat <= 0.0 and _steam <= 0.0 and _beat == -1:
		return
	_clock += delta
	_steam = maxf(0.0, _steam - delta)
	var b := int(_clock * STEPS)
	if b != _beat:
		_beat = b if heat > 0.0 or _steam > 0.0 else -1
		queue_redraw()


func _cell(col: int, row: int, at: Vector2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(SHELL, Rect2(at - Vector2(32, 56), Vector2(64, 64)), Rect2(col * 32, row * 32, 32, 32), tint)


func _draw() -> void:
	var at := Vector2(0, -_wick)
	if heat > 0.0:
		var f := posmod(_beat, 4)
		if heat > 0.5:
			_cell(4 + (f + 1) % 4, 1, at + Vector2(-16, 0))
			_cell(4 + (f + 2) % 4, 1, at + Vector2(16, 0))
		_cell(4 + f, 1, at + Vector2(0, 2))
	elif _steam > 0.0:
		var k := clampi(int((1.6 - _steam) / 1.6 * 4.0), 0, 3)
		_cell((6 + k) % 8, (6 + k) / 8, at + Vector2(4.0 * sin(_clock * 5.0), -14.0 * k))
