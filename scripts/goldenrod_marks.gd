class_name GoldenrodMarks
extends Node2D

## Desenho do caminho do que rola em Goldenrod (J5), no mapa e na arena: no chão, a pista com pegadas (goldenrod_lane.gdshader), os
## riscos e as rachaduras que a bola deixa; por cima da horda, a ordem das batidas. Um nó só para todas as bolas; só lê.

const STEPS := 12.0
const SKIDS := 48
const SKID_S := 5.0
const INK := Color("22101f")

var balls: Array[GoldenrodBall] = []
var _over: Node2D
var _clock := 0.0
var _beat := -1
var _shown := false
var _lane := ShaderMaterial.new()
var _lanes: Node2D
var _at := PackedVector2Array()
var _dir := PackedVector2Array()
var _age := PackedFloat32Array()
var _hard := PackedByteArray() ## 1: rachadura de batida
var _next := 0
var _quad := PackedVector2Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray()


func _init() -> void:
	name = "GoldenrodMarks"
	z_as_relative = false
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_at.resize(SKIDS)
	_dir.resize(SKIDS)
	_age.resize(SKIDS)
	_age.fill(SKID_S)
	_hard.resize(SKIDS)
	_quad.resize(4)
	_uv.resize(4)
	_col.resize(4)
	_lane.shader = preload("res://shaders/goldenrod_lane.gdshader")
	_lane.set_shader_parameter("bits", GoldenrodBall.BITS)
	_lane.set_shader_parameter("half_w", GoldenrodBall.R)
	_lanes = Node2D.new()
	_lanes.name = "Lanes"
	_lanes.material = _lane
	_lanes.draw.connect(_draw_lanes)
	add_child(_lanes)
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_as_relative = false
	_over.z_index = 3
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.draw.connect(_draw_over)
	add_child(_over)


func skid(at: Vector2, d: Vector2, hard := false) -> void:
	_at[_next] = (at * 0.5).round() * 2.0
	_dir[_next] = d
	_age[_next] = 0.0
	_hard[_next] = int(hard)
	_next = (_next + 1) % SKIDS


func _process(delta: float) -> void:
	_clock += delta
	for k in SKIDS:
		_age[k] = minf(SKID_S, _age[k] + delta)
	var beat := int(_clock * STEPS)
	var live := false
	for b in balls:
		live = live or b.state != GoldenrodBall.REST
	if beat != _beat:
		_beat = beat
		queue_redraw()
		_over.queue_redraw()
	if live or _shown:
		_lanes.queue_redraw()
	_shown = live


## Riscos de borracha: dois traços curtos; batida: rachadura em estrela.
func _draw() -> void:
	for k in SKIDS:
		if _age[k] >= SKID_S:
			continue
		var a := ceilf((1.0 - _age[k] / SKID_S) * 4.0) / 4.0
		if _hard[k] == 1:
			for r in 7:
				var d := Vector2.from_angle(float(r) * TAU / 7.0 + _at[k].x)
				for q in range(2, 9 - r % 3 * 2):
					var jag := d.orthogonal() * (2.0 if (q + r) % 3 == 0 else -1.0)
					draw_rect(Rect2(((_at[k] + d * q * 4.0 + jag) * 0.5).round() * 2.0, Vector2(4, 2)), Color(INK, 0.75 * a))
			continue
		for s in 2:
			var side := _dir[k].orthogonal() * (10.0 if s == 0 else -10.0)
			for q in 5:
				draw_rect(Rect2(((_at[k] + side - _dir[k] * q * 3.0) * 0.5).round() * 2.0, Vector2(2, 2)), Color(INK, 0.5 * a))


func _draw_lanes() -> void:
	for b in balls:
		if b.state == GoldenrodBall.REST or b.path.points.size() < 2:
			continue
		var n := b.path.points.size() - 1
		var from := b.position
		for k in n:
			var to := b.path.points[k + 1]
			var d := to - from
			var len := d.length()
			if len > 2.0:
				var u := d / len
				var side := u.orthogonal() * GoldenrodBall.R
				_quad[0] = from - side
				_quad[1] = from + side
				_quad[2] = to + side
				_quad[3] = to - side
				var a0 := -len # a fase conta da batida para trás: a pista não corre quando a bola anda
				_uv[0] = Vector2(a0, -GoldenrodBall.R)
				_uv[1] = Vector2(a0, GoldenrodBall.R)
				_uv[2] = Vector2(0, GoldenrodBall.R)
				_uv[3] = Vector2(0, -GoldenrodBall.R)
				_col.fill(Color((b.level + k) / 8.0, 1.0 if b.locked else 0.0, float(b.kind), 1.0 if k == 0 else (0.80 if k == 1 else 0.55)))
				_lanes.draw_polygon(_quad, _col, _uv)
			from = to


## Onde ela bate: a estrela com um risco por batida. Por cima da horda.
func _draw_over() -> void:
	for b in balls:
		if b.state == GoldenrodBall.REST:
			continue
		for k in b.path.hits.size():
			var n := mini(b.level + k + 1, 5)
			var at := b.path.points[k + 1] - (b.path.dirs[k] * -10.0)
			var bob := 4.0 if (_beat / 3 + k) % 2 == 0 else 0.0
			at = (at * 0.5).round() * 2.0 - Vector2(32, 40 + bob)
			_over.draw_texture_rect_region(GoldenrodBall.BITS, Rect2(at, Vector2(64, 64)), Rect2((4 + n) * 32, 0, 32, 32), Color(1, 1, 1, 1.0 if k < 2 else 0.7))
