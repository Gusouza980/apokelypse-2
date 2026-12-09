extends Node2D

## Visual do Superaquecimento (docs/plans/2026-11-29-vfx-fogo-golpes.md): carga na boca do
## Charmander e depois um jato curto e grosso, branco-quente com borda laranja (web: BEAM_DRAW.overheat,
## js/entities/vfx-fire.js:181). Filho de quem lança, criado pelo AreaSystem. Só visual: o acerto é o
## `_overheat_fire` do AreaSystem, na hora do disparo.

const Vfx := preload("res://scripts/fire_vfx.gd")
const JET_SHADER := preload("res://shaders/flame_jet.gdshader")
const CHARGE_SHADER := preload("res://shaders/overheat_charge.gdshader")
const HAZE_SHADER := preload("res://shaders/heat_haze.gdshader")

const LIFT := 18.0
const MOUTH := 26.0
const PAD := 8.0
const BEAM := 0.34 ## duração visível do jato
const IGNITE := 0.05
const HAZE_Z := 1
const CHARGE_SIZE := 110.0

var _charge_t := -1.0
var _charge_len := 0.6
var _beam_t := -1.0
var _charge: Sprite2D
var _charge_mat: ShaderMaterial
var _jet: Sprite2D
var _jet_mat: ShaderMaterial
var _haze: Sprite2D
var _haze_mat: ShaderMaterial
var _light: PointLight2D


func _ready() -> void:
	z_index = 3
	_charge_mat = Vfx.shader_material(CHARGE_SHADER)
	_charge = Vfx.quad(_charge_mat, Vector2(CHARGE_SIZE, CHARGE_SIZE))
	add_child(_charge)
	_haze_mat = Vfx.shader_material(HAZE_SHADER)
	_haze_mat.set_shader_parameter("strength", 4.0)
	_haze = Vfx.quad(_haze_mat, Vector2.ONE)
	_haze.z_as_relative = false
	_haze.z_index = HAZE_Z
	add_child(_haze)
	_jet_mat = Vfx.shader_material(JET_SHADER)
	_jet_mat.set_shader_parameter("seed", 0.71)
	_jet_mat.set_shader_parameter("heat", 1.0)
	_jet = Vfx.quad(_jet_mat, Vector2.ONE)
	add_child(_jet)
	_light = Vfx.light(Vfx.tex("res://assets/vfx/glow.png"), Color(1.0, 0.6, 0.25), 1.0)
	add_child(_light)
	_hide_all()


func _hide_all() -> void:
	_charge.visible = false
	_jet.visible = false
	_haze.visible = false
	_light.visible = false


## Começa a carga de `seconds`, mirando `aim`.
func charge(seconds: float, aim: float) -> void:
	_charge_len = maxf(seconds, 0.05)
	_charge_t = 0.0
	_beam_t = -1.0
	_charge.visible = true
	_light.visible = true
	_aim(aim)


## Solta o jato: `reach` px, meia largura visual a partir de `width` (largura de acerto).
func fire(aim: float, reach: float, width: float) -> void:
	_charge_t = -1.0
	_beam_t = 0.0
	_charge.visible = false
	_jet.visible = true
	_haze.visible = true
	_light.visible = true
	_aim(aim)
	var span := maxf(reach - PAD, 20.0)
	var half := width * 0.5 * 1.35
	_jet.position = Vector2(PAD + span * 0.5, 0)
	_jet.scale = Vector2(span, half * 2.0 * 1.6) / Vfx.QUAD_PX
	_jet_mat.set_shader_parameter("len_px", span)
	_jet_mat.set_shader_parameter("half_px", half)
	_haze.position = Vector2(PAD + span * 0.55, 0)
	_haze.scale = Vector2(span * 1.2, half * 3.2) / Vfx.QUAD_PX
	_light.position = Vector2(PAD + span * 0.35, 0)
	_light.texture_scale = 1.0 + span / 140.0


func _aim(aim: float) -> void:
	rotation = aim
	position = Vector2(cos(aim) * MOUTH, -LIFT + sin(aim) * MOUTH)


func _process(delta: float) -> void:
	if _charge_t >= 0.0:
		_charge_t += delta
		var u := minf(1.0, _charge_t / _charge_len)
		_charge_mat.set_shader_parameter("u", u)
		_charge.scale = Vector2.ONE * CHARGE_SIZE * (0.8 + 0.3 * u) / Vfx.QUAD_PX
		_charge.rotation = -rotation
		_light.position = Vector2.ZERO
		_light.texture_scale = 0.4 + 0.5 * u
		_light.energy = (0.4 + 1.2 * u) * (0.9 + 0.1 * sin(_charge_t * 40.0))
		var parent := get_parent()
		if parent and parent.get("aim") != null:
			_aim(float(parent.get("aim")))
	elif _beam_t >= 0.0:
		_beam_t += delta
		var reach := minf(1.0, _beam_t / IGNITE)
		var cut := clampf((_beam_t - BEAM * 0.55) / (BEAM * 0.45), 0.0, 1.0)
		_jet_mat.set_shader_parameter("reach", reach)
		_jet_mat.set_shader_parameter("cut", cut)
		_haze_mat.set_shader_parameter("fade", reach * (1.0 - cut))
		_light.energy = 2.0 * reach * (1.0 - cut)
		if _beam_t >= BEAM:
			_beam_t = -1.0
			_hide_all()
