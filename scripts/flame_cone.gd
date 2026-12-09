extends Node2D

const Vfx := preload("res://scripts/fire_vfx.gd")
const JET_SHADER := preload("res://shaders/flame_jet.gdshader")
const HAZE_SHADER := preload("res://shaders/heat_haze.gdshader")

## Vista do Lança-chamas: só desenho (plano 2026-12-09-fogo-no-sistema-comum). O acerto, o tique e o calor da evolução
## são do AreaSystem (JET, ramo de Fogo), que cria esta vista como filha de quem lança (nome `FlameJet`) e a aciona.
## Visual (docs/plans/2026-11-29-vfx-fogo.md): jato num quad com shader, distorção de calor, faíscas e fumaça na ponta.

const PAD := 10.0
const BASE_LEN := 116.6
const LIFE := 0.46
const LIFT := 18.0
## Acender (a frente corre até a ponta) e apagar (a chama se solta do bico). Só visual.
const IGNITE := 0.06
const TAIL := 0.28
## Tempo, depois do jato, até a última fumaça sumir (vida da fumaça).
const LINGER := 0.9
## Meia largura visual do web (flameVisHalf, js/entities/fx.js:294): 42 px para width 22,
## escalada pela raiz da largura. Aqui × 0,62, porque o shader tem bordas suaves e línguas.
const VIS_HALF := 42.0 * 0.62
const VIS_WIDTH := 22.0
const HAZE_Z := 1

## Comprimento até a parede (o AreaSystem atualiza a cada tique do jato).
var max_len := BASE_LEN
var active := false
var _t := 0.0
var _jet: Sprite2D
var _jet_mat: ShaderMaterial
var _haze: Sprite2D
var _haze_mat: ShaderMaterial
var _sparks: GPUParticles2D
var _smoke: GPUParticles2D
var _light: PointLight2D
var _dur := LIFE
var _half := 11.0
var _evolved := false
var _heat := 1.0
var _heat_max := 2.0


func _ready() -> void:
	visible = false
	z_index = 3
	_build()


func follow(aim_angle: float) -> void:
	var lead := 26.0
	position = Vector2(cos(aim_angle) * lead, -LIFT + sin(aim_angle) * lead)
	rotation = aim_angle
	_fit()


## Acende um jato de `dur` s com meia largura `half` (já com a área). Evoluído, o calor vai até `heat_max`.
func start(dur: float, half: float, evolved: bool, heat_max: float) -> void:
	_dur = dur
	_half = half
	_evolved = evolved
	_heat_max = heat_max
	active = true
	visible = true
	_t = 0.0
	_jet.visible = true
	_haze.visible = true
	_light.visible = true
	_sparks.emitting = true
	_smoke.emitting = true
	_fit()
	_look()


## Evoluído: o jato não se apaga enquanto acerta (o tempo volta a `t`) e o calor é `heat`.
func hold(t: float, heat: float) -> void:
	_t = minf(_t, t)
	_heat = heat


func _process(delta: float) -> void:
	var host := get_parent()
	if host != null and host.get("aim") != null:
		follow(float(host.get("aim")))
	if not active:
		# Depois do jato, o nó fica visível até a fumaça e as faíscas no ar sumirem.
		if visible:
			_t += delta
			if _t >= _dur + LINGER:
				visible = false
		return
	_t += delta
	if _t >= _dur:
		_sparks.emitting = false
		_smoke.emitting = false
	if _t >= _dur + TAIL:
		active = false
		_jet.visible = false
		_haze.visible = false
		_light.visible = false
		return
	_look()


## Uniforms do jato e da distorção, e a luz tremulando.
func _look() -> void:
	var reach := minf(1.0, _t / IGNITE)
	var cut := clampf((_t - _dur) / TAIL, 0.0, 1.0)
	_jet_mat.set_shader_parameter("reach", reach)
	_jet_mat.set_shader_parameter("cut", cut)
	var heat := 0.0
	if _evolved and _heat_max > 1.0:
		heat = clampf((_heat - 1.0) / (_heat_max - 1.0), 0.0, 1.0)
	_jet_mat.set_shader_parameter("heat", heat)
	_haze_mat.set_shader_parameter("fade", reach * (1.0 - cut))
	var flicker := 0.85 + 0.2 * sin(_t * 37.0) + 0.1 * sin(_t * 23.0 + 1.3)
	_light.energy = (1.1 + 0.4 * heat) * flicker * reach * (1.0 - cut)


func _build() -> void:
	var glow_tex := Vfx.tex("res://assets/vfx/glow.png")
	_haze_mat = Vfx.shader_material(HAZE_SHADER)
	_haze_mat.set_shader_parameter("strength", 2.5)
	_haze = Vfx.quad(_haze_mat, Vector2.ONE)
	# Mesmo z absoluto da distorção do Giro, abaixo das chamas: uma cópia de tela serve às duas.
	_haze.z_as_relative = false
	_haze.z_index = HAZE_Z
	add_child(_haze)
	var soot := Vfx.soot_material()
	soot.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	soot.direction = Vector3(1, 0, 0)
	soot.spread = 40.0
	soot.initial_velocity_min = 20.0
	soot.initial_velocity_max = 55.0
	_smoke = Vfx.particles(soot, 16, 0.9, Vfx.tex("res://assets/vfx/smoke.png"), false)
	add_child(_smoke)
	_jet_mat = Vfx.shader_material(JET_SHADER)
	_jet_mat.set_shader_parameter("seed", 0.37)
	_jet = Vfx.quad(_jet_mat, Vector2.ONE)
	add_child(_jet)
	var spark := Vfx.spark_material()
	spark.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spark.direction = Vector3(1, 0, 0)
	spark.spread = 22.0
	spark.initial_velocity_min = 70.0
	spark.initial_velocity_max = 190.0
	_sparks = Vfx.particles(spark, 36, 0.5, Vfx.tex("res://assets/vfx/spark.png"), true)
	add_child(_sparks)
	_light = Vfx.light(glow_tex, Color(1.0, 0.52, 0.16), 1.1)
	add_child(_light)
	_sparks.emitting = false
	_smoke.emitting = false


func _fit() -> void:
	var length := maxf(max_len, PAD + 12.0)
	var span := length - PAD
	var half := clampf(VIS_HALF * sqrt(_half * 2.0 / VIS_WIDTH), 8.0, 60.0)
	_jet.position = Vector2(PAD + span * 0.5, 0)
	_jet.scale = Vector2(span, half * 2.0 * 1.6) / Vfx.QUAD_PX
	_jet_mat.set_shader_parameter("len_px", span)
	_jet_mat.set_shader_parameter("half_px", half)
	_jet_mat.set_shader_parameter("blue", 1.0 if _evolved else 0.0)
	_haze.position = Vector2(PAD + span * 0.55, 0)
	_haze.scale = Vector2(span * 1.2, half * 3.2) / Vfx.QUAD_PX
	_smoke.position = Vector2(PAD + span * 0.85, 0)
	_sparks.position = Vector2(PAD + span * 0.45, 0)
	_light.position = Vector2(PAD + span * 0.4, 0)
	_light.texture_scale = 0.7 + span / 160.0
	(_smoke.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(span * 0.1, half * 0.4, 1)
	(_sparks.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(span * 0.4, half * 0.3, 1)
