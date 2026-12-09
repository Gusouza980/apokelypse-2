class_name EliteEntrance
extends Node2D

## Grito de entrada do elite (plano 2026-12-08-elites, E3). Filho "Entrance" do elite, criado pelo EliteRun quando ele
## surge. Por `scream_secs` s o elite fica parado (WildEnemy.hold_t: não anda nem fere pelo toque, mas toma dano), se
## ergue e estufa (pose do sprite) e grita: 3 ondas de energia saem dele (quad de luz sobre os sprites, sem cópia de tela),
## a câmera treme forte e contínuo (CameraFollow.rumble), a tela pisca uma vez (EliteScreenFx, limite de fotossensibilidade)
## e cada onda empurra para longe os selvagens comuns num raio de `push_radius` px (HordeSystem.shockwave em um laço; os
## poucos nós WildEnemy comuns por Combat.displace). Nunca empurra o jogador, chefes, lendários, brilhantes nem elites.
## NADA aqui pausa: nem a árvore nem a escala de tempo. A lógica (tempo, empurrão) roda em passo fixo; o desenho em _process.
## Depois das ondas o nó sai sozinho. Parâmetros em data/elite.json `entrance`, lidos uma vez no _ready.

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const BUF := 64
## Grupos que a onda não empurra (além do jogador, que nem é inimigo).
const IMMUNE: Array[StringName] = [&"boss", &"legend", &"finale", &"elite", &"shiny"]

var body: Node2D
var fx: EliteFx
var tint := Color.WHITE
var t := 0.0
var screaming := true
var waves_fired := 0
## Quantos empurrões a horda e os nós levaram (checks).
var pushed_horde := 0
var pushed_nodes := 0
var shake_k := 1.0
## Medição (bench_elite_e3.gd): µs gastos no empurrão e quantos tiques empurraram, somados entre elites.
static var push_usec := 0
static var push_ticks := 0
var flash_k := 1.0
var _secs := 1.6
var _waves := 3
var _first := 0.12
var _every := 0.42
var _travel := 0.62
var _radius := 260.0
var _push := 46.0
var _push_time := 0.26
var _swell := 1.3
var _wave_kick := 2.5
var _pump := 0.0
var _quad: EliteFx.Quad
var _horde: HordeSystem
var _buf := PackedInt32Array()
var _ages := Vector3(-1.0, -1.0, -1.0)
var _sprite: PmdSprite


func _ready() -> void:
	body = get_parent() as Node2D
	fx = body.get_node_or_null("Fx") as EliteFx
	tint = fx.tint if fx != null else Color.WHITE
	_secs = Elite.en("scream_secs")
	_waves = mini(3, int(Elite.en("waves")))
	_first = Elite.en("wave_first")
	_every = Elite.en("wave_every")
	_travel = Elite.en("wave_travel")
	_radius = Elite.en("push_radius")
	_push = Elite.en("push")
	_push_time = Elite.en("push_time")
	_swell = Elite.en("swell")
	_wave_kick = Elite.en("wave_kick")
	shake_k = EliteFx.shake_k(get_tree())
	flash_k = EliteFx.flash_k(get_tree())
	_buf.resize(BUF)
	_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	_sprite = body.get_node_or_null("Sprite") as PmdSprite
	body.set("hold_t", _secs)
	_quad = EliteFx.quad(4, Vector2(_radius + 24.0, _radius + 24.0), EliteFx.Z_LIGHT, tint)
	_quad.name = "Waves"
	_quad.position = Vector2(0, -10)
	_quad.mat.set_shader_parameter("radius", _radius)
	_quad.mat.set_shader_parameter("travel", _travel)
	add_child(_quad)
	Cam.rumble_in(get_tree(), Elite.en("scream_shake") * shake_k, _secs)
	var screen := EliteScreenFx.of(get_tree())
	if screen != null:
		screen.scream(tint, _secs, Elite.en("vignette_scream"), Elite.en("flash_peak") * flash_k)


func _physics_process(delta: float) -> void:
	t += delta
	if screaming:
		if t < _secs:
			body.set("hold_t", _secs - t)
		else:
			screaming = false
			body.set("hold_t", 0.0)
	while waves_fired < _waves and t >= _first + float(waves_fired) * _every:
		_fire()
		waves_fired += 1
	for w in waves_fired:
		var age := t - (_first + float(w) * _every)
		if age >= 0.0 and age <= _push_time + delta * 0.5:
			var t0 := Time.get_ticks_usec()
			_push_step(_radius * minf(1.0, age / _push_time), _push * delta / _push_time)
			push_usec += Time.get_ticks_usec() - t0
			push_ticks += 1
	if not screaming and waves_fired >= _waves and t > _first + float(_waves - 1) * _every + _travel:
		if _sprite != null:
			_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
		if fx != null:
			fx.scream_glow = 0.0
		queue_free()


## Uma onda sai: tranco na câmera, pedras e poeira em anel no pé.
func _fire() -> void:
	_pump = 1.0
	Cam.kick_in(get_tree(), _wave_kick * shake_k)
	var feet := body.global_position
	Parts.burst(get_tree(), Parts.DEBRIS, feet, 8, 260.0, -PI * 0.5, PI * 1.1, Color("5a4a3a"), 2.0, 0.55, feet.y + 4.0)
	for k in 10:
		var a := float(k) / 10.0 * TAU
		var at := feet + Vector2(cos(a) * 26.0, sin(a) * 12.0)
		Parts.burst(get_tree(), Parts.DUST, at, 1, 150.0, a, 0.4, Color(0.62, 0.55, 0.46, 0.75), 5.0, 0.6)
	Parts.burst(get_tree(), Parts.SPARK, feet + Vector2(0, -20), 10, 320.0, -PI * 0.5, TAU, tint.lerp(Color.WHITE, 0.4), 2.0, 0.35, feet.y + 4.0)


## Empurra quem está a menos de `reach` px do elite: `step` px × (1 − d / raio), para fora.
func _push_step(reach: float, step: float) -> void:
	var origin := body.global_position
	if _horde != null:
		pushed_horde += _horde.shockwave(origin, reach, _radius, step)
	var n := Combat.each_in_circle(origin, reach, _buf, false)
	for k in n:
		var ref := _buf[k]
		if ref >= 0:
			break # a horda vem depois dos nós e já foi empurrada acima
		var node := Combat.node_of(ref)
		if node == null or node == body or _immune(node):
			continue
		var away := node.global_position - origin
		var d := away.length()
		if d < 0.5 or d >= _radius:
			continue
		var mv := away * (step * (1.0 - d / _radius) / d)
		if Wild.can_step(node.global_position + mv, bool(node.get("hovers"))):
			Combat.displace(ref, mv)
			pushed_nodes += 1


static func _immune(node: Node) -> bool:
	for g in IMMUNE:
		if node.is_in_group(g):
			return true
	return false


func _process(delta: float) -> void:
	for w in 3:
		_ages[w] = t - (_first + float(w) * _every) if w < waves_fired else -1.0
	_quad.mat.set_shader_parameter("ages", _ages)
	_quad.mat.set_shader_parameter("t", t)
	_pump = maxf(0.0, _pump - delta * 5.0)
	if not screaming:
		if _sprite != null:
			_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
		if fx != null:
			fx.scream_glow = 0.0
		return
	# Ergue-se e estufa: sobe rápido, treme no ápice, a cada onda um "bombeio", e assenta no fim.
	var rise := smoothstep(0.0, 0.16, t)
	var fall := 1.0 - smoothstep(_secs - 0.35, _secs, t)
	var env := rise * fall
	var s := 1.0 + (_swell - 1.0) * env + 0.07 * _pump
	var shiver := sin(t * 47.0) * 0.03 * env
	if _sprite != null:
		_sprite.set_pose(Vector2(0.0, -2.0 * env), Vector2(1.0 + (s - 1.0) * 0.75 + shiver, s - shiver))
	if fx != null:
		fx.scream_glow = maxf(1.0 - t / 0.45, 0.0) + 0.45 * _pump
