class_name VictoryRocks
extends LegendHazards

## Pedras do teto da Estrada Vitória (S4v): as regras são as do círculo de LegendHazards; aqui só o desenho. No aviso, o anel de
## terra marca o raio exato do golpe e a sombra cresce em passos; no fim dele a pedra entra pelo alto; depois ficam a poeira, os
## cacos e uma marca que se desfaz. O chão (aviso e marca) fica sob os atores; a pedra e a poeira, por cima.

const ART := preload("res://assets/maps/victory_rocks.png") ## tools/paint_victory_doors.gd
const CELL := 72.0
const FOOT := Vector2(36, 40)
const FALL_S := 0.30
const FALL_FROM := 460.0 ## px acima do alvo em que a pedra aparece
const PUFF_S := 0.34
const DENT_S := 5.0
const DENTS := 12

var _ground: Node2D
var _dent := PackedVector3Array() ## x, y e idade (s); a mais antiga dá lugar à nova
var _next := 0


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dent.resize(DENTS)
	_dent.fill(Vector3(0, 0, DENT_S))
	_ground = Node2D.new()
	_ground.z_as_relative = false
	_ground.z_index = -2
	_ground.draw.connect(_draw_ground)
	add_child(_ground)


func _finish(i: int) -> void:
	super(i)
	_dent[_next] = Vector3(pos[i].x, pos[i].y, act[i])
	_next = (_next + 1) % DENTS


func _process(delta: float) -> void:
	var live := count > 0
	for k in DENTS:
		if _dent[k].z < DENT_S:
			_dent[k].z += delta
			live = true
	if live:
		queue_redraw()
		_ground.queue_redraw()


func _stamp(on: Node2D, cell: int, at: Vector2) -> void:
	on.draw_texture_rect_region(ART, Rect2((at * 0.5).floor() * 2.0 - FOOT * 2.0, Vector2(CELL, CELL) * 2.0), Rect2(cell % 5 * CELL, cell / 5 * CELL, CELL, CELL))


func _draw_ground() -> void:
	for k in DENTS:
		var age := _dent[k].z
		if age < DENT_S:
			_stamp(_ground, 10 + clampi(int((age - DENT_S + 1.2) / 0.3), 0, 3), Vector2(_dent[k].x, _dent[k].y))
	for i in count:
		if t[i] >= 0.0 and t[i] < tele[i]:
			_stamp(_ground, mini(4, int(t[i] / tele[i] * 5.0)), pos[i])


func _draw() -> void:
	for i in count:
		var left := tele[i] - t[i]
		if left > 0.0 and left < FALL_S:
			_stamp(self, 5 + absi(int(pos[i].x)) % 3, pos[i] - Vector2(0, FALL_FROM * left / FALL_S))
		elif left <= 0.0:
			_stamp(self, 8, pos[i])
	for k in DENTS:
		if _dent[k].z < PUFF_S:
			_stamp(self, 9, Vector2(_dent[k].x, _dent[k].y))
