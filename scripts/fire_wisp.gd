extends Node2D

## Vista do Fogo-fátuo: fantasma de fogo azul-violeta (docs/plans/2026-11-29-vfx-fogo-golpes.md). Só desenho (plano
## 2026-12-09-fogo-no-sistema-comum): o AreaSystem (entrada WISP) move o fantasma, puxa os inimigos, dispara as brasas pelo
## ShotSystem e a cada tique chama `place`. Poucas por vez, reaproveitadas pelo AreaSystem (`setup` ao nascer, `release`
## ao sumir).

const Vfx := preload("res://scripts/fire_vfx.gd")
const GHOST_SHADER := preload("res://shaders/wisp_ghost.gdshader")
## Evoluído (visual das evoluções): o puxão desenhado no chão, no raio da regra.
const LURE_SHADER := preload("res://shaders/wisp_lure.gdshader")

const LIFT := 26.0
const FADE := 0.25
const SIZE := Vector2(66, 76)

var _age := 0.0
var _life := 4.5
var _kick := 0.0
var _seed := 0.0
var _mat: ShaderMaterial
var _ghost: Sprite2D
var _light: PointLight2D
var _sparks: GPUParticles2D
var _lure: Sprite2D
var _lure_mat: ShaderMaterial


func _ready() -> void:
	z_index = 1 # filho do AreaSystem (z 2): fica no z 3, como o fantasma de antes no mundo
	visible = false
	_mat = Vfx.shader_material(GHOST_SHADER)
	_ghost = Vfx.quad(_mat, SIZE)
	_ghost.position = Vector2(0, -LIFT)
	add_child(_ghost)
	var spark := Vfx.spark_material()
	spark.color_ramp = Vfx.wisp_spark_ramp()
	spark.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spark.emission_sphere_radius = 8.0
	spark.spread = 180.0
	spark.initial_velocity_min = 4.0
	spark.initial_velocity_max = 18.0
	spark.gravity = Vector3(0, -30, 0)
	_sparks = Vfx.particles(spark, 16, 0.6, Vfx.tex("res://assets/vfx/spark.png"), true)
	_sparks.position = Vector2(0, -LIFT + 10)
	_sparks.z_index = -1
	add_child(_sparks)
	_light = Vfx.light(Vfx.tex("res://assets/vfx/glow.png"), Color(0.45, 0.5, 1.0), 0.8)
	_light.position = Vector2(0, -LIFT)
	add_child(_light)
	_lure_mat = Vfx.shader_material(LURE_SHADER)
	_lure = Vfx.quad(_lure_mat, Vector2.ONE * float(Balance.evo["lure_radius"]) * 2.2)
	# No chão, abaixo dos personagens (como as marcas do FireFx).
	_lure.z_index = -2
	_lure.z_as_relative = false
	add_child(_lure)


## Um fantasma novo: semente do desenho e se mostra o puxão (evoluído).
func setup(seed_value: float, lure: bool) -> void:
	_seed = seed_value
	_age = 0.0
	_kick = 0.0
	_mat.set_shader_parameter("seed", _seed)
	_lure_mat.set_shader_parameter("seed", _seed)
	_lure.visible = lure
	_sparks.restart()
	_sparks.emitting = true
	visible = true


## Um tique do fantasma: onde está, para onde olha, idade, vida e o coice do último disparo (1 → 0).
func place(at: Vector2, look: Vector2, age: float, life: float, kick: float) -> void:
	global_position = at
	_age = age
	_life = life
	_kick = kick
	_mat.set_shader_parameter("look", look)


func release() -> void:
	visible = false
	_sparks.emitting = false


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	var fade := clampf(minf(_age, _life - _age) / FADE, 0.0, 1.0)
	var bob := sin(_age * 3.2 + _seed * 6.0) * 3.0
	_ghost.position = Vector2(0, -LIFT + bob)
	_ghost.scale = SIZE * (1.0 + 0.12 * _kick) / Vfx.QUAD_PX
	_mat.set_shader_parameter("fade", fade)
	_lure_mat.set_shader_parameter("fade", fade)
	_mat.set_shader_parameter("kick", _kick)
	_light.energy = (0.75 + 0.15 * sin(_age * 9.0) + 0.6 * _kick) * fade
