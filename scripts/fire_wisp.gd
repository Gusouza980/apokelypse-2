extends Node2D

## Fogo-fátuo: fantasma de fogo azul-violeta que flutua até o inimigo mais próximo e dispara brasas
## (docs/plans/2026-11-29-vfx-fogo-golpes.md). Base no web (turret, js/systems/combat.js:1901,
## wispRoam em combat-fire.js:301): dispara a cada `rate` s no inimigo mais próximo dentro de `range`.
## Desvio (seção 6 do plano): a rajada é a Brasa do jogador (nível, melhorias, Saraivada, evolução),
## com o dano reduzido por Balance.wisp_ember_mul. O fire_cast monta os stats da rajada.
## Poucos por vez (cd 4 s, vida 4,5 s): um nó por fantasma, as brasas são `ember_shot`.

const Vfx := preload("res://scripts/fire_vfx.gd")
const GHOST_SHADER := preload("res://shaders/wisp_ghost.gdshader")
## Evoluído (visual das evoluções): o puxão desenhado no chão, no raio da regra.
const LURE_SHADER := preload("res://shaders/wisp_lure.gdshader")
const EMBER := preload("res://scenes/ember_shot.tscn")

const LIFT := 26.0
const RETRY := 0.15 ## web: sem alvo, tenta de novo em 0,15 s
const HOVER := 40.0 ## para de se aproximar a esta distância do alvo
const FADE := 0.25
const SIZE := Vector2(66, 76)

var _life := 4.5
var _age := 0.0
var _rate := 0.45
var _wait := 0.3 ## web: shotT inicial 0,3
var _range := 150.0
var _roam := 45.0
## Fogo-fátuo evoluído: velocidade (px/s) com que puxa os inimigos próximos (0 = não puxa).
var _lure := 0.0
static var _near := PackedInt32Array()
## Stats da Brasa que o fantasma dispara (cópia montada pelo fire_cast) e o número de projéteis.
var _shot: Dictionary = {}
var _shots := 1
var _spread := 0.12
var _kick := 0.0
var _seed := 0.0
var _mat: ShaderMaterial
var _ghost: Sprite2D
var _light: PointLight2D
var _sparks: GPUParticles2D
var _lure_mat: ShaderMaterial


## `move` é o dicionário do Fogo-fátuo; `shot` são os stats da Brasa a disparar (dano bruto: a brasa
## aplica Combat.player_mul()); `interval` é o tempo entre rajadas.
func setup(move: Dictionary, shot: Dictionary, interval: float, seed_value: float) -> void:
	_life = float(move.get("dur", 4.5))
	_rate = interval
	_range = float(move.get("range", 150.0))
	_roam = float(move.get("roam", 45.0))
	_lure = float(move.get("lure", 0.0))
	_shot = shot
	_shots = maxi(1, int(shot.get("count", 1)))
	_spread = float(shot.get("spread", 0.12))
	_seed = seed_value


## Some aos poucos (substituído por um fantasma novo além do limite `count`).
func dismiss() -> void:
	_life = minf(_life, _age + FADE)


func _ready() -> void:
	z_index = 3
	_mat = Vfx.shader_material(GHOST_SHADER)
	_mat.set_shader_parameter("seed", _seed)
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
	if _lure > 0.0:
		_lure_mat = Vfx.shader_material(LURE_SHADER)
		_lure_mat.set_shader_parameter("seed", _seed)
		var lure := Vfx.quad(_lure_mat, Vector2.ONE * float(Balance.evo["lure_radius"]) * 2.2)
		# No chão, abaixo dos personagens (como as marcas do FireFx).
		lure.z_index = -2
		lure.z_as_relative = false
		add_child(lure)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	var target := Combat.nearest_ref(global_position, 260.0)
	var look := Vector2.ZERO
	if target != Combat.NONE:
		var step := Combat.pos(target) - global_position
		var dist := step.length()
		if dist > 1.0:
			look = step / dist
		if dist > HOVER:
			global_position += look * minf(dist - HOVER, _roam * delta)
	if _lure > 0.0:
		_pull(delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = RETRY
		if target != Combat.NONE and global_position.distance_squared_to(Combat.pos(target)) <= _range * _range:
			_wait = _rate
			_shoot(Combat.pos(target))
	_kick = maxf(0.0, _kick - delta / 0.18)
	var fade := minf(1.0, minf(_age, _life - _age) / FADE)
	var bob := sin(_age * 3.2 + _seed * 6.0) * 3.0
	_ghost.position = Vector2(0, -LIFT + bob)
	_ghost.scale = SIZE * (1.0 + 0.12 * _kick) / Vfx.QUAD_PX
	_mat.set_shader_parameter("fade", fade)
	if _lure_mat:
		_lure_mat.set_shader_parameter("fade", fade)
	_mat.set_shader_parameter("kick", _kick)
	_mat.set_shader_parameter("look", look)
	_light.energy = (0.75 + 0.15 * sin(_age * 9.0) + 0.6 * _kick) * fade


## combat-fire.js wispRoam: com `lure`, quem está a até 90 px (menos os chefes) é puxado para o fantasma.
func _pull(delta: float) -> void:
	if _near.is_empty():
		_near.resize(Combat.MAX_REFS)
	var radius := float(Balance.evo["lure_radius"])
	var n := Combat.each_in_circle(global_position, radius, _near)
	for k in n:
		var ref := _near[k]
		if Combat.is_heavy(ref):
			continue
		var to := global_position - Combat.pos(ref)
		var dist := to.length()
		if dist < float(Balance.evo["lure_min"]) or dist > radius:
			continue
		Combat.displace(ref, to / dist * minf(dist, _lure * delta))


func _shoot(at: Vector2) -> void:
	var world := get_parent()
	var mouth := global_position + Vector2(0, -LIFT + 4.0)
	var aim := (at - global_position).angle()
	# Mesmo leque da Brasa do jogador (charmander.gd, _spawn_ember).
	for i in _shots:
		var along := 0.0 if _shots <= 1 else float(i) / float(_shots - 1) - 0.5
		var shot := EMBER.instantiate()
		world.add_child(shot)
		# A brasa desenha a bola LIFT (18) acima da sua posição: nasce na boca do fantasma.
		shot.global_position = mouth + Vector2(0, 18.0)
		shot.launch(aim + along * _spread, _shot)
	_kick = 1.0
