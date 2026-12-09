extends Node2D

## Vista dos golpes de Fogo presos ao corpo de quem lança (plano 2026-12-09-fogo-no-sistema-comum; antes no fire_cast.gd).
## Só desenho; o AreaSystem cria (nome `FireBody`) e alimenta:
## - Roda de Fogo: roda de chamas girando nos pés enquanto o golpe sai (`wheel_feed`, a cada lançamento) e quem lança anda.
## - Ataque de Chamas evoluído: chamas em volta do corpo que crescem com o Nitro (`nitro`) e somem quando ele acaba; brasas
##   soltas na corrida. Um quad atrás do sprite (quem lança é um só, CLAUDE.md 1.1).

const Vfx := preload("res://scripts/fire_vfx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const ORBIT_SHADER := preload("res://shaders/fire_orbit.gdshader")
const AURA_SHADER := preload("res://shaders/fire_aura.gdshader")
const EMBER_HOT := Color(1.0, 0.55, 0.15)
const WHEEL_R := 20.0
const WHEEL_PAD := 30.0
const WHEEL_KEEP := 0.3 ## s sem lançamento até a roda sumir (o golpe saiu da bolsa)
const NITRO_MAX := 5.0 ## desenho: Nitro cheio (o teto da regra vem de `nitro` no golpe, 5 no web)

## Acúmulos de Nitro agora (o AreaSystem escreve).
var nitro := 0
var _wheel_left := 0.0
var _clock := 0.0
var _wheel: Sprite2D
var _wheel_mat: ShaderMaterial
var _wheel_k := 0.0
var _wheel_rot := 0.0
var _aura: Sprite2D
var _aura_mat: ShaderMaterial
var _aura_k := 0.0
var _aura_ember := 0.0


## A Roda de Fogo saiu agora: a roda fica enquanto os lançamentos seguem.
func wheel_feed() -> void:
	_wheel_left = WHEEL_KEEP


func _process(delta: float) -> void:
	var host := get_parent() as Node2D
	if host == null:
		return
	_clock += delta
	_wheel_left -= delta
	var vel: Vector2 = host.get("velocity") if host.get("velocity") != null else Vector2.ZERO
	_wheel_look(vel, delta)
	_nitro_look(host, vel, delta)


func _wheel_look(vel: Vector2, delta: float) -> void:
	var want := 1.0 if _wheel_left > 0.0 and vel.length() > 8.0 else 0.0
	_wheel_k = move_toward(_wheel_k, want, delta * 4.0)
	if _wheel_k <= 0.0:
		if _wheel:
			_wheel.visible = false
		return
	if _wheel == null:
		_wheel_mat = Vfx.shader_material(ORBIT_SHADER)
		var side := (WHEEL_R + WHEEL_PAD) * 2.0
		_wheel_mat.set_shader_parameter("quad_px", side)
		_wheel_mat.set_shader_parameter("radius", WHEEL_R)
		_wheel_mat.set_shader_parameter("orbs", 4)
		# Achatada: a roda fica deitada no chão (vista de cima em 3/4).
		_wheel = Vfx.quad(_wheel_mat, Vector2(side, side * 0.6))
		_wheel.position = Vector2(0, -6)
		# Atrás do sprite (z −1, como a sombra): chamas no chão em volta dos pés.
		_wheel.z_index = -1
		add_child(_wheel)
	_wheel.visible = true
	_wheel_rot += delta * (6.0 + vel.length() * 0.04)
	_wheel_mat.set_shader_parameter("rot", _wheel_rot)
	_wheel_mat.set_shader_parameter("fade", _wheel_k)


func _nitro_look(host: Node2D, vel: Vector2, delta: float) -> void:
	var want := clampf(float(nitro) / NITRO_MAX, 0.0, 1.0)
	_aura_k = move_toward(_aura_k, want, delta * (3.0 if want > _aura_k else 1.2))
	if _aura_k <= 0.0:
		if _aura:
			_aura.visible = false
		return
	if _aura == null:
		_aura_mat = Vfx.shader_material(AURA_SHADER)
		_aura = Vfx.quad(_aura_mat, Vector2(72, 88))
		_aura.position = Vector2(0, -30)
		_aura.z_index = -1
		add_child(_aura)
	_aura.visible = true
	_aura_mat.set_shader_parameter("power", _aura_k)
	_aura_mat.set_shader_parameter("lean", clampf(-vel.x / 300.0, -1.0, 1.0))
	_aura_ember -= delta * (4.0 + 14.0 * _aura_k)
	if _aura_ember <= 0.0:
		_aura_ember = 1.0
		var p := host.global_position + Vector2(sin(_clock * 37.0) * 12.0, -8.0 - 10.0 * absf(sin(_clock * 23.0)))
		Parts.burst(get_tree(), Parts.EMBER, p, 1, 40.0 + 40.0 * _aura_k, -PI * 0.5 - vel.x * 0.002, 0.8, EMBER_HOT, 2.0, 0.6)
