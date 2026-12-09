extends Node2D

const Vfx := preload("res://scripts/fire_vfx.gd")
const ORBIT_SHADER := preload("res://shaders/fire_orbit.gdshader")
const HAZE_SHADER := preload("res://shaders/heat_haze.gdshader")

## Vista do Giro de Fogo: só desenho (plano 2026-12-09-fogo-no-sistema-comum). Os acertos são do AreaSystem (ORBIT, ramo
## de Fogo), que cria esta vista como filha de quem lança (nome `FireSpin`) e a alimenta a cada tique; sem alimento por
## FEED_GAP s, ela some (o golpe saiu da bolsa).
## Visual (docs/plans/2026-11-29-vfx-fogo.md): todos os orbes (ou o anel da evolução) num quad com shader, faíscas presas
## a cada orbe, distorção de calor em anel e luz tremulando.

const RADIUS := 62.0
const LIFT := 18.0
const FLAMES := 3
## Folga do quad além do raio, para as línguas que sobem e o brilho.
const QUAD_PAD := 34.0
## Mesmo z absoluto da distorção do Lança-chamas (uma cópia de tela para as duas).
const HAZE_Z := 1
const FEED_GAP := 0.15

var _time := 0.0
var _fed := 0.0
var _ring: Node2D
var _quad: Sprite2D
var _mat: ShaderMaterial
var _haze: Sprite2D
var _haze_mat: ShaderMaterial
var _light: PointLight2D
## Faíscas: uma por orbe, presa à cabeça; na evolução, uma em anel.
var _heads: Array[GPUParticles2D] = []
var _ring_sparks: GPUParticles2D
var _spark_mat: ParticleProcessMaterial
var _shown_orbs := -1
var _shown_radius := -1.0
var _shown_evolved := false
var _orbs := FLAMES
var _spin_radius := RADIUS
var _evolved := false


func _ready() -> void:
	visible = false
	_build()


## Um tique do golpe: ângulo do anel, orbes, raio (já com a área) e evolução.
func feed(rot: float, orbs: int, radius: float, evolved: bool) -> void:
	_fed = FEED_GAP
	_orbs = orbs
	_spin_radius = radius
	_evolved = evolved
	if _ring:
		_ring.rotation = rot
	if not visible:
		visible = true
		_sync_look()


func _process(delta: float) -> void:
	if _ring == null or not visible:
		return
	_fed -= delta
	if _fed <= 0.0:
		visible = false
		_sync_look()
		return
	_time += delta
	_sync_look()
	_mat.set_shader_parameter("rot", _ring.rotation)
	_light.energy = 1.0 + 0.18 * sin(_time * 21.0) + 0.1 * sin(_time * 33.0 + 0.7)


func _build() -> void:
	var old: Array[Node] = []
	for child in get_children():
		old.append(child)
	for child in old:
		remove_child(child)
		child.free()
	_heads.clear()
	_ring = Node2D.new()
	_ring.name = "Ring"
	_ring.position = Vector2(0, -LIFT)
	add_child(_ring)
	_haze_mat = Vfx.shader_material(HAZE_SHADER)
	_haze_mat.set_shader_parameter("shape", 1)
	_haze_mat.set_shader_parameter("strength", 2.0)
	_haze = Vfx.quad(_haze_mat, Vector2.ONE)
	_haze.position = Vector2(0, -LIFT)
	_haze.z_as_relative = false
	_haze.z_index = HAZE_Z
	add_child(_haze)
	# O quad não gira com o anel: o ruído e as línguas sobem sempre para cima na tela.
	_mat = Vfx.shader_material(ORBIT_SHADER)
	_quad = Vfx.quad(_mat, Vector2.ONE)
	_quad.position = Vector2(0, -LIFT)
	add_child(_quad)
	_spark_mat = Vfx.spark_material()
	_spark_mat.spread = 180.0
	_spark_mat.initial_velocity_min = 6.0
	_spark_mat.initial_velocity_max = 30.0
	_spark_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_spark_mat.emission_sphere_radius = 5.0
	var ring_mat := Vfx.spark_material()
	ring_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	ring_mat.emission_ring_axis = Vector3(0, 0, 1)
	ring_mat.emission_ring_height = 1.0
	ring_mat.emission_ring_radius = RADIUS
	ring_mat.emission_ring_inner_radius = RADIUS - 6.0
	ring_mat.direction = Vector3(0, -1, 0)
	ring_mat.spread = 30.0
	ring_mat.initial_velocity_min = 10.0
	ring_mat.initial_velocity_max = 40.0
	_ring_sparks = Vfx.particles(ring_mat, 60, 0.6, Vfx.tex("res://assets/vfx/spark.png"), true)
	_ring_sparks.position = Vector2(0, -LIFT)
	_ring_sparks.emitting = false
	add_child(_ring_sparks)
	_light = Vfx.light(Vfx.tex("res://assets/vfx/glow.png"), Color(1.0, 0.5, 0.16), 1.15)
	_ring.add_child(_light)
	_shown_orbs = -1
	z_index = 2
	_sync_look()


## Ajusta quad, faíscas e distorção quando muda o número de orbes, o raio ou a evolução.
## Barato quando nada mudou (é chamado a cada quadro).
func _sync_look() -> void:
	if _mat == null:
		return
	var on := visible
	if _orbs != _shown_orbs or _evolved != _shown_evolved:
		_shown_orbs = _orbs
		_shown_evolved = _evolved
		_shown_radius = -1.0
		for head in _heads:
			head.queue_free()
		_heads.clear()
		if not _evolved:
			for i in _orbs:
				var head := Vfx.particles(_spark_mat, 14, 0.45, Vfx.tex("res://assets/vfx/spark.png"), true)
				_ring.add_child(head)
				_heads.append(head)
		_mat.set_shader_parameter("orbs", _orbs)
		_mat.set_shader_parameter("ring", 1.0 if _evolved else 0.0)
	if not is_equal_approx(_spin_radius, _shown_radius):
		_shown_radius = _spin_radius
		var side := (_spin_radius + QUAD_PAD) * 2.0
		_quad.scale = Vector2(side, side) / Vfx.QUAD_PX
		_haze.scale = Vector2(side, side) / Vfx.QUAD_PX
		_mat.set_shader_parameter("quad_px", side)
		_mat.set_shader_parameter("radius", _spin_radius)
		_haze_mat.set_shader_parameter("ring_r", _spin_radius / side)
		_haze_mat.set_shader_parameter("ring_w", 16.0 / side)
		var ring_mat := _ring_sparks.process_material as ParticleProcessMaterial
		ring_mat.emission_ring_radius = _spin_radius
		ring_mat.emission_ring_inner_radius = _spin_radius - 6.0
		for i in _heads.size():
			var a0 := TAU * float(i) / float(_heads.size())
			_heads[i].position = Vector2(cos(a0), sin(a0)) * _spin_radius
	for head in _heads:
		if head.emitting != on:
			head.emitting = on
	var ring_on := on and _evolved
	if _ring_sparks.emitting != ring_on:
		_ring_sparks.emitting = ring_on
