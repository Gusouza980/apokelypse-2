extends Node2D

const Vfx := preload("res://scripts/fire_vfx.gd")
const BALL_SHADER := preload("res://shaders/fire_ball.gdshader")
const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const FIRE_SPARK := Color(1.0, 0.55, 0.15)
const WISP_SPARK := Color(0.6, 0.5, 1.0)
const SOOT := Color(0.24, 0.21, 0.2)

## Ascuas: brasa que anda a 310 px/s, cresce até ×1,6 em 320 px.
## Visual (docs/plans/2026-11-29-vfx-fogo.md): bola de fogo num quad com shader, rastro de faíscas
## e fumaça, luz tremulando e estouro no impacto. A rota e a colisão continuam as de antes.

const SPEED := 310.0
const LIFE := 1.6
const LIFT := 18.0
## Tamanho base do quad da bola (igual a `quad_px` em fire_ball.gdshader); a cabeça fica em 0,7.
const QUAD := Vector2(96, 48)
const HEAD_OFFSET := Vector2(-0.2 * Vfx.QUAD_PX, 0.0)
## Crescimento do desenho: k = distância voada / 320 px, como `drawEmber` do web.
const GROW_DIST := 320.0

## Candidatos do Combat, compartilhado entre todas as brasas (sem alocar por tiro).
static var _foes := PackedInt32Array()
## Materiais compartilhados: a bola lê os parâmetros do self_modulate (r = k, g = seed,
## b = clarão, a = fade), então todas as brasas usam o mesmo material.
static var _ball_mat: ShaderMaterial
static var _spark_mat: ParticleProcessMaterial
static var _smoke_mat: ParticleProcessMaterial
## Paleta do fogo-fátuo (brasas do fantasma, stats.palette = "wisp").
static var _wisp_mat: ShaderMaterial
static var _wisp_spark_mat: ParticleProcessMaterial
static var _serial := 0

var _vel := Vector2.ZERO
var _origin := Vector2.ZERO
var _age := 0.0
var _map: Node
var _ball: Sprite2D
var _sparks: GPUParticles2D
var _smoke: GPUParticles2D
var _light: PointLight2D
var _seed := 0.0
var _life := LIFE
var _dmg := 18.0
var _grow := 0.5
var _size := 1.0
var _evolved := false
var _blast := 0.0
## Brasa evoluída: braços da estrela de fogo no impacto (0 = só a explosão redonda).
var _star := 0
## Nome do golpe no número de dano (a Brasa também é disparada pelo Fogo-fátuo).
var _label := "Brasa"
var _wisp := false


func _ready() -> void:
	_map = get_tree().get_first_node_in_group("clearing_map")
	z_index = 2
	_serial += 1
	_seed = fmod(float(_serial) * 0.618034, 1.0)
	_build()


func launch(angle: float, stats: Dictionary = {}) -> void:
	_origin = global_position
	_life = float(stats.get("life", LIFE))
	_dmg = float(stats.get("dmg", 18.0))
	_grow = float(stats.get("grow", 0.5))
	_size = float(stats.get("size", 7.0)) / 7.0
	_evolved = bool(stats.get("evolved", false))
	_blast = float(stats.get("radius", 0.0)) if _evolved else 0.0
	_star = int(stats.get("star", 0)) if _evolved else 0
	_vel = Vector2.from_angle(angle) * float(stats.get("speed", SPEED))
	_label = str(stats.get("label", "Brasa"))
	if str(stats.get("palette", "")) == "wisp":
		_use_wisp()
	# O nó não gira (LIFT é "para cima" na tela); giram a bola e os emissores do rastro.
	if _ball:
		_ball.rotation = angle
		_sparks.rotation = angle
		_smoke.rotation = angle


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		_finish(false)
		return
	global_position += _vel * delta
	var flown := global_position.distance_to(_origin)
	if _hit_target(flown):
		_finish(true)
		return
	# Mesma grade dos tiros em lote (muro e tronco; líquido não bloqueia, como no web).
	if _map and _map.has_method("shot_block") and int(_map.shot_block(global_position)) != 0:
		_finish(true)
		return
	var k := minf(1.0, flown / GROW_DIST)
	var grow := (1.0 + 0.6 * k) * _size
	var fade := minf(1.0, (_life - _age) * 4.0)
	_ball.scale = QUAD * grow / Vfx.QUAD_PX
	_ball.self_modulate = Color(k, _seed, 0.0, fade)
	_light.energy = (0.7 + 0.25 * sin(_age * 31.0 + _seed * 9.0) + 0.15 * sin(_age * 17.0)) * fade
	_light.texture_scale = 0.5 + 0.35 * k


func _hit_target(flown: float) -> bool:
	var grow := 1.0 + _grow * minf(1.0, flown / 320.0)
	var damage := _dmg * grow * Combat.attack_mul(Stats.SPECIAL, "fire")
	var target := Combat.first_in_circle(global_position, 10.0)
	if target == Combat.NONE:
		return false
	Combat.crit_hurt(target, damage, _label, Stats.SPECIAL)
	Combat.ignite(target, 1)
	if _star > 0:
		_fire_star(target, damage)
	elif _blast > 0.0:
		# Explosão da evolução: centro a até _blast (sem o raio do alvo), exceto o atingido.
		if _foes.is_empty():
			_foes.resize(Combat.MAX_REFS)
		var n := Combat.each_in_circle(global_position, _blast, _foes)
		for k in n:
			var other := _foes[k]
			if other != target and global_position.distance_to(Combat.pos(other)) <= _blast:
				Combat.crit_hurt(other, damage, _label, Stats.SPECIAL)
	return true


## Estrela de fogo (combat-fire.js fireStar): braços de `_blast` px nos ângulos do kanji 大; cada outro inimigo
## que um deles pega leva metade do dano e queima, uma vez só.
func _fire_star(hit: int, damage: float) -> void:
	var angles: Array = Balance.evo["star_arms"]
	var arms := mini(_star, angles.size())
	var length := _blast if _blast > 0.0 else 64.0
	var half := float(Balance.evo["star_width"]) * 0.5
	var at := global_position
	_star_fx(at, angles, arms, length, half * 2.0)
	if _foes.is_empty():
		_foes.resize(Combat.MAX_REFS)
	var n := Combat.each_in_circle(at, length + 24.0, _foes)
	for k in n:
		var other := _foes[k]
		if other == hit:
			continue
		var p := Combat.pos(other)
		var reach := half + Combat.radius(other)
		for a in arms:
			var tip := at + Vector2.from_angle(float(angles[a])) * length
			if ShotSystem._seg_dist2(at, tip, p) <= reach * reach:
				Combat.crit_hurt(other, damage * float(Balance.evo["star_dmg"]), _label, Stats.SPECIAL)
				Combat.ignite(other, 1)
				break


## Desenho da estrela (visual das evoluções): um braço de fogo por ângulo, no chão onde o acerto vale, com clarão
## e luz no centro. Em lote no FireFx (pode haver várias por segundo).
func _star_fx(at: Vector2, angles: Array, arms: int, length: float, width: float) -> void:
	var tree := get_tree()
	for a in arms:
		var ang := float(angles[a])
		var dir := Vector2.from_angle(ang)
		Fx.spawn(tree, Fx.E_STAR, at + dir * (length * 0.5), Vector2(length + 6.0, width * 1.7), 0.42, 0.0, ang)
	Fx.spawn(tree, Fx.FLARE, at - Vector2(0, 4), Vector2.ONE * 46.0, 0.25)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(length * 2.4, length * 1.3), 0.4, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 6), 6, 170.0, 0.0, TAU, FIRE_SPARK, 2.0, 0.3, at.y + 2.0)


static func _materials() -> void:
	if _ball_mat != null:
		return
	_ball_mat = Vfx.shader_material(BALL_SHADER)
	_spark_mat = Vfx.spark_material()
	_spark_mat.direction = Vector3(-1, 0, 0)
	_spark_mat.spread = 28.0
	_spark_mat.initial_velocity_min = 20.0
	_spark_mat.initial_velocity_max = 70.0
	_spark_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_spark_mat.emission_sphere_radius = 4.0
	_smoke_mat = Vfx.soot_material()
	_smoke_mat.direction = Vector3(-1, 0, 0)
	_smoke_mat.spread = 30.0
	_smoke_mat.initial_velocity_min = 5.0
	_smoke_mat.initial_velocity_max = 20.0
	_smoke_mat.scale_min = 0.18
	_smoke_mat.scale_max = 0.32
	_wisp_mat = Vfx.shader_material(BALL_SHADER)
	_wisp_mat.set_shader_parameter("wisp", 1.0)
	_wisp_spark_mat = _spark_mat.duplicate() as ParticleProcessMaterial
	_wisp_spark_mat.color_ramp = Vfx.wisp_spark_ramp()


## Brasa azul-violeta do Fogo-fátuo: troca materiais e luz, sem fumaça.
func _use_wisp() -> void:
	_wisp = true
	_ball.material = _wisp_mat
	_sparks.process_material = _wisp_spark_mat
	_smoke.emitting = false
	_smoke.visible = false
	_light.color = Color(0.45, 0.5, 1.0)


func _build() -> void:
	_materials()
	var glow_tex := Vfx.tex("res://assets/vfx/glow.png")
	var spark_tex := Vfx.tex("res://assets/vfx/spark.png")
	_smoke = Vfx.particles(_smoke_mat, 10, 0.7, Vfx.tex("res://assets/vfx/smoke.png"), false)
	_smoke.position = Vector2(0, -LIFT)
	add_child(_smoke)
	_sparks = Vfx.particles(_spark_mat, 18, 0.4, spark_tex, true)
	_sparks.position = Vector2(0, -LIFT)
	add_child(_sparks)
	_ball = Vfx.quad(_ball_mat, QUAD * _size)
	_ball.offset = HEAD_OFFSET
	_ball.position = Vector2(0, -LIFT)
	_ball.self_modulate = Color(0.0, _seed, 0.0, 1.0)
	add_child(_ball)
	_light = Vfx.light(glow_tex, Color(1.0, 0.58, 0.2), 0.5)
	_light.position = Vector2(0, -LIFT)
	add_child(_light)


## Rastro fica no mundo e se apaga sozinho; no impacto, clarão + faíscas + fumaça.
func _finish(impact: bool) -> void:
	if not is_inside_tree():
		queue_free()
		return
	var world := get_tree().get_first_node_in_group("world")
	if world:
		var at := _ball.global_position
		for emit: GPUParticles2D in [_sparks, _smoke]:
			var where := emit.global_position
			remove_child(emit)
			world.add_child(emit)
			emit.global_position = where
			emit.emitting = false
			emit.z_index = z_index
			get_tree().create_timer(emit.lifetime + 0.1).timeout.connect(emit.queue_free)
		if impact:
			_burst(world, at)
	queue_free()


## Impacto em lote (T4 de visual-agua-planta-fogo): antes eram 3 nós por impacto (clarão com tween e
## dois GPUParticles2D de uma vez só); agora clarão no FireFx, faíscas e fumaça no fx_particles e luz
## no chão. O Fogo-fátuo tem faíscas e luz frias e não solta fumaça.
func _burst(_world: Node, at: Vector2) -> void:
	var tree := get_tree()
	var ground := global_position
	var big := maxf(1.0, _size)
	if _wisp:
		Fx.spawn(tree, Fx.L_FLASH, at, Vector2(64, 64) * big, 0.22, Fx.LIGHT_PARALYSIS)
		Fx.spawn(tree, Fx.L_GROUND, ground, Vector2(60, 26) * big, 0.3, Fx.LIGHT_PARALYSIS)
		Parts.burst(tree, Parts.SPARK, at, 12, 150.0, -PI * 0.5, 3.0, WISP_SPARK, 2.0, 0.45, ground.y)
		return
	Fx.spawn(tree, Fx.FLARE, at, Vector2(64, 64) * big, 0.25)
	Fx.spawn(tree, Fx.L_GROUND, ground, Vector2(64, 28) * big, 0.35, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.SPARK, at, 12, 150.0, -PI * 0.5, 3.0, FIRE_SPARK, 2.0, 0.45, ground.y)
	Parts.burst(tree, Parts.DUST, at, 4, 25.0, -PI * 0.5, TAU, SOOT, 10.0, 0.8)
