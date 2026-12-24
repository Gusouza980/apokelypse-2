class_name RageRain
extends Node2D

## Chuva forte do Lago da Fúria, no mapa e na arena: um nó, uma chamada de desenho por passada. Presa ao mundo (não anda com a
## câmera), em px de arte e sem clarear nada: o que avisa no chão fica legível por baixo. Só o desenho; não é o clima da run.

const DROPS := 150
const BOX := Vector2(1360, 800)
const FALL := Vector2(-210, 980)
const LINE := Color(0.62, 0.76, 0.80, 0.42)

var amount := 1.0
var speed := 1.0 ## a entrada do chefe para a chuva no ar
var _seed := PackedVector2Array()
var _drift := Vector2.ZERO
var _pts := PackedVector2Array()


func _ready() -> void:
	z_as_relative = false
	z_index = 5
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xf00d
	for i in DROPS:
		_seed.append(Vector2(rng.randf() * BOX.x, rng.randf() * BOX.y))


func _process(delta: float) -> void:
	_drift += FALL * delta * speed
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	var corner := (cam.get_screen_center_position() if cam != null else Vector2.ZERO) - BOX * 0.5
	var n := int(float(DROPS) * amount)
	_pts.resize(n * 4)
	var tall := 6.0 + 16.0 * minf(1.0, speed)
	for i in n:
		var p := ((corner + (_seed[i] + _drift * (0.8 + 0.4 * float(i % 3) * 0.5) - corner).posmodv(BOX)) * 0.5).round() * 2.0
		var half := roundf(tall * 0.25) * 2.0
		_pts[i * 4] = p
		_pts[i * 4 + 1] = p + Vector2(0, half)
		_pts[i * 4 + 2] = p + Vector2(-2, half)
		_pts[i * 4 + 3] = p + Vector2(-2, half * 2.0)
	if n > 0:
		draw_multiline(_pts, LINE, 2.0)
