class_name OlivineShip
extends Sprite2D

## O barco que chama numa janela do farol: vem do mar, balança do lado de fora enquanto espera a luz e, guiado, segue viagem. Fica no
## chão do mundo, embaixo de tudo do salão. Só lê o OlivineBeacon.

const TEX := preload("res://assets/maps/olivine_boat.png")
const FRAME := Vector2(80, 72)
const OUT := 190.0 ## px da janela ao barco parado
const FAR := 620.0

var _w: OlivineBeacon
var _clock := 0.0
var _kind := 0
var _calls := 0


func setup(owner_: OlivineBeacon) -> void:
	_w = owner_
	texture = TEX
	region_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(2, 2)
	z_as_relative = false
	z_index = -2
	visible = false


func _process(delta: float) -> void:
	_clock += delta
	visible = _w.ship != OlivineBeacon.AWAY and _w.port >= 0
	if not visible:
		return
	if _w.ship == OlivineBeacon.CALLING and _w.ship_t > _w.ship_len - 0.05:
		_calls += 1
	_kind = 2 if _w.medicine else _calls % 2
	var out := OlivineLayout.heading(int(OlivineLayout.PORTS[_w.port].z))
	var side := Vector2(1, 0) if absf(out.y) > 0.5 else Vector2(0, 1)
	var u := 1.0
	if _w.ship == OlivineBeacon.CALLING:
		u = 1.0 - pow(1.0 - clampf((_w.ship_len - _w.ship_t) / 3.0, 0.0, 1.0), 2.0)
	var gone := pow(1.0 - _w.ship_t / _w.ship_len, 2.0) if _w.ship != OlivineBeacon.CALLING else 0.0
	# Ao norte, a parede tem 96 px de altura na vista: o barco passa por cima dela.
	var lift := Vector2(0, -96) if out.y < -0.5 else Vector2.ZERO
	var at := _w.port_at() + out * (OUT + (30.0 if out.y > 0.5 else 0.0)) + lift
	at += side * (-FAR * (1.0 - u) + FAR * gone)
	position = (at * 0.5).round() * 2.0
	region_rect = Rect2(Vector2(posmod(int(_clock * 3.0), 4) * FRAME.x, _kind * FRAME.y), FRAME)
	modulate = Color(1.15, 1.1, 0.95) if _w.ship == OlivineBeacon.SERVED or (_w.ship == OlivineBeacon.CALLING and _w.port_lit()) else Color(0.72, 0.78, 0.98)
