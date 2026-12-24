class_name OlivineLampView
extends Node2D

## O miolo da lanterna: o Ampharos no tambor e a lente de Fresnel que gira na frente dele. A lente anda um dente por vez; no aviso do
## giro ela acelera, no apagão para e escurece, e o Ampharos fica parado. Serve ao salão e à arena.

const LENS := preload("res://assets/maps/olivine_lens.png")
const MON := preload("res://assets/pokemon/181/Idle.png")
const DARK := Color(0.52, 0.56, 0.80)

var _w: Node
var _lamp: OlivineLamp
var _mon := Sprite2D.new()
var _lens := Sprite2D.new()
var _clock := 0.0
var _turn := 0.0


func setup(owner_: Node) -> void:
	_w = owner_
	_lamp = owner_.get("lamp")
	var light: OlivineLight = _w.get("light")
	position = light.core + Vector2(0, float(_w.get("lamp_drop")) if "lamp_drop" in _w else 0.0) + Vector2(0, 0.5)
	for s: Sprite2D in [_mon, _lens]:
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		s.centered = false
		s.scale = Vector2(2, 2)
		add_child(s)
	_mon.texture = MON
	_lens.texture = LENS
	_lens.position = Vector2(-48, -100)


func _process(delta: float) -> void:
	_clock += delta
	var out := float(_w.get("dim")) > 0.5
	var fast := _lamp.swing > 0.0 or _lamp.warning()
	if not out:
		_turn += delta * (9.0 if fast else 3.0)
	_lens.region_rect = Rect2(posmod(int(_turn), 8) * 48, 46 if out else 0, 48, 46)
	# Idle do Ampharos: 7 quadros de 32 × 64, virado para o sul, com o pé em y = 38. Doente, ele fica parado e mais baixo.
	_mon.region_rect = Rect2((3 if out else posmod(int(_clock * 5.0), 7)) * 32, 0, 32, 64)
	_mon.position = Vector2(-31, -86 if out else -90)
	_mon.modulate = DARK if out else Color(1.12, 1.08, 0.96)
