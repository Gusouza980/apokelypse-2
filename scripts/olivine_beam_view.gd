class_name OlivineBeamView
extends Node2D

## A luz do farol desenhada: um quad por trecho, num só material (shaders/olivine_beam.gdshader), no chão e embaixo dos corpos. Só
## redesenha quando a luz muda (`version` de quem manda) ou enquanto os fachos giram. Serve ao salão e à arena: lê `light`, `lamp`, `version`,
## `raw_half`, `gold_half`, `dim` e, se houver, `spill` (px que a luz avança além da parede, sobre o mar).

const MAT := preload("res://shaders/olivine_beam.gdshader")

var _w: Node
var _lamp: OlivineLamp
var _seen := -1
var _spill := 260.0
var _pts := PackedVector2Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray()


func setup(owner_: Node) -> void:
	_w = owner_
	_lamp = owner_.get("lamp")
	z_as_relative = false
	z_index = -2
	var mat := ShaderMaterial.new()
	mat.shader = MAT
	material = mat
	if "spill" in _w:
		_spill = float(_w.get("spill"))
	_pts.resize(4)
	_uv.resize(4)
	_col.resize(4)


func _process(_delta: float) -> void:
	var v := int(_w.get("version"))
	if v != _seen or _lamp.swing > 0.0:
		_seen = v
		queue_redraw()


func _draw() -> void:
	var light: OlivineLight = _w.get("light")
	var raw := float(_w.get("raw_half"))
	var gold := float(_w.get("gold_half"))
	if _lamp.swing > 0.0:
		var a := _lamp.angle()
		for s: float in ([0.0, PI] as Array[float]):
			var d := Vector2.from_angle(a + s)
			_quad(light.core + d * light.core_r, light.core + d * (light.core_r + 380.0), 0, raw, 0.9, 0.0)
		return
	for k in light.from.size():
		var lv := light.power[k]
		var half := raw if lv == 0 else gold
		_quad(light.from[k], light.to[k], lv, half, 1.0, 1.0)
		if light.into[k] < 0 and _spill > 0.0:
			_quad(light.to[k], light.to[k] + OlivineLayout.heading(light.way[k]) * _spill, lv, half, 1.0, 0.0)


func _quad(a: Vector2, b: Vector2, lv: int, half: float, k0: float, k1: float) -> void:
	var d := a.direction_to(b)
	var n := Vector2(-d.y, d.x) * (half + 2.0)
	var len_ := a.distance_to(b)
	_pts[0] = a - n
	_pts[1] = b - n
	_pts[2] = b + n
	_pts[3] = a + n
	_uv[0] = Vector2(0, -half - 2.0)
	_uv[1] = Vector2(len_, -half - 2.0)
	_uv[2] = Vector2(len_, half + 2.0)
	_uv[3] = Vector2(0, half + 2.0)
	var c := Color(lv / 4.0, half / 64.0, 0.0, k0)
	_col[0] = c
	_col[3] = c
	c.a = k1
	_col[1] = c
	_col[2] = c
	draw_polygon(_pts, _col, _uv)
