extends Node2D

## Partículas de golpe em lote (plano docs/plans/2026-11-30-golpes-eletrico-normal.md, T3b):
## faísca, detrito, poeira e brasa; gota, folha e partícula de vida (plano visual-agua-planta-fogo,
## T1). Estado em arrays paralelos, um MultiMesh por tipo com o buffer
## enviado de uma vez por quadro, swap-remove e capacidade fixa (CLAUDE.md 1.2).
## Desvio de CLAUDE.md 1.5 (GPUParticles2D): o renderer GL Compatibility não emite partículas por
## emit_particle() ("does not support manually emitting particles"), e a emissão tem de ser no ponto
## exato do golpe. A simulação é simples (gravidade, arrasto, quique) e cabe na CPU.
## O desenho em pixel art fica em shaders/fx_particle_draw.gdshader e fx_particle_add.gdshader.
## Um por mundo, criado sob demanda no grupo "world". Aleatoriedade só visual: RNG próprio.

enum { SPARK, DEBRIS, DUST, EMBER, DROP, LEAF, MOTE, BUBBLE, FEATHER }

## Por tipo: capacidade, gravidade (px/s²), arrasto (fração perdida por s), quique, esticar (faísca
## deita na direção do voo: px de comprimento por px/s), look do desenho, aditivo, z.
const KINDS: Array[Dictionary] = [
	{"cap": 384, "gravity": 520.0, "drag": 0.9, "bounce": 0.35, "stretch": 0.02, "look": 0, "add": true, "z": 4},
	{"cap": 192, "gravity": 680.0, "drag": 0.5, "bounce": 0.3, "stretch": 0.0, "look": 1, "add": false, "z": 3},
	{"cap": 192, "gravity": -30.0, "drag": 0.85, "bounce": 0.0, "stretch": 0.0, "look": 2, "add": false, "z": 3},
	{"cap": 192, "gravity": -60.0, "drag": 0.8, "bounce": 0.0, "stretch": 0.0, "look": 3, "add": true, "z": 4},
	# Gota: cai e, ao bater no chão, respinga em 3 gotinhas (só as de 3 px ou mais).
	{"cap": 256, "gravity": 620.0, "drag": 0.3, "bounce": 0.0, "stretch": 0.012, "look": 4, "add": false, "z": 3, "splash": true},
	# Folha: cai devagar balançando e girando.
	{"cap": 256, "gravity": 50.0, "drag": 0.9, "bounce": 0.0, "stretch": 0.0, "look": 5, "add": false, "z": 3, "flutter": true},
	# Partícula de vida: voa até o jogador e some ao chegar (Gigadreno).
	{"cap": 192, "gravity": 0.0, "drag": 0.0, "bounce": 0.0, "stretch": 0.0, "look": 6, "add": true, "z": 4, "home": true},
	# Bolha: sobe devagar balançando de lado e estoura no fim (Redemoinho).
	{"cap": 192, "gravity": -42.0, "drag": 0.55, "bounce": 0.0, "stretch": 0.0, "look": 7, "add": false, "z": 4, "sway": true},
	# Pena (golpes Voadores, plano golpes-voador T5): cai devagar balançando e girando, como a folha.
	{"cap": 128, "gravity": 40.0, "drag": 0.92, "bounce": 0.0, "stretch": 0.0, "look": 8, "add": false, "z": 4, "flutter": true},
]
const SPLASH_MIN := 3.0 ## gota menor que isso não respinga
const SPLASH_N := 1 ## medido no T2: 3 por gota pesava com a Água toda
const SPLASH_CAP := 64 ## respingos por quadro, no máximo
const FLUTTER := 140.0 ## px/s² de balanço lateral da folha
const SWAY := 90.0 ## px/s² de balanço lateral da bolha
const HOME_SPEED := 260.0
const HOME_TURN := 6.0
const HOME_REACH := 8.0
const HOME_LIFT := 14.0 ## a partícula de vida mira o meio do corpo
const LONGEST := 3.0 ## vida máxima de uma partícula (s)
const FLOATS := 16 ## Transform2D (8) + cor (4) + custom (4) por instância

static var _inst: Node2D

var _pools: Array[Pool] = []
var _rng := RandomNumberGenerator.new()
var _splash_at := PackedVector2Array()
var _splash_col := PackedColorArray()
var _splash_n := 0
var _player: Node2D


class Pool:
	var cap := 0
	var count := 0
	var gravity := 0.0
	var keep := 1.0 ## 1 − arrasto (fração que sobra por segundo)
	var bounce := 0.0
	var stretch := 0.0
	var splash := false
	var flutter := false
	var home := false
	var sway := false
	var pos := PackedVector2Array()
	var vel := PackedVector2Array()
	var age := PackedFloat32Array()
	var life := PackedFloat32Array()
	var size := PackedFloat32Array()
	var ground := PackedFloat32Array()
	var color := PackedColorArray()
	var buffer := PackedFloat32Array()
	var mm: MultiMesh
	var node: MultiMeshInstance2D

	func _init(c: int) -> void:
		cap = c
		pos.resize(c)
		vel.resize(c)
		age.resize(c)
		life.resize(c)
		size.resize(c)
		ground.resize(c)
		color.resize(c)
		buffer.resize(c * 16)

	## Troca com o último. O buffer vai junto: o último já foi desenhado neste quadro (o laço anda
	## para trás) e os campos fixos só são escritos na emissão.
	func remove_at(i: int) -> void:
		var last := count - 1
		var dst := i * 16
		var src := last * 16
		for z in 16:
			buffer[dst + z] = buffer[src + z]
		pos[i] = pos[last]
		vel[i] = vel[last]
		age[i] = age[last]
		life[i] = life[last]
		size[i] = size[last]
		ground[i] = ground[last]
		color[i] = color[last]
		count = last


## Solta `n` partículas do tipo `kind` em `at`, na direção `dir` (rad) com abertura `spread`, a
## `speed` px/s (±40%), de `size` px, vivendo `life` s (±30%). `floor_y` ≠ 0 faz quicar nesse y do
## mundo (0 = sem chão). Sem vaga, a partícula é descartada.
static func burst(tree: SceneTree, kind: int, at: Vector2, n: int, speed: float, dir: float, spread: float,
		color: Color, size: float, life: float, floor_y: float = 0.0) -> void:
	var host := _host(tree)
	if host:
		host._burst(kind, at, n, speed, dir, spread, color, size, life, floor_y)


static func _host(tree: SceneTree) -> Node2D:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	if tree == null:
		return null
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var fx := Node2D.new()
	fx.name = "FxParticles"
	fx.set_script(load("res://scripts/fx_particles.gd"))
	world.add_child(fx)
	_inst = fx
	return fx


func _ready() -> void:
	_rng.seed = 7
	_splash_at.resize(SPLASH_CAP)
	_splash_col.resize(SPLASH_CAP)
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var draw_mix := load("res://shaders/fx_particle_draw.gdshader") as Shader
	var draw_add := load("res://shaders/fx_particle_add.gdshader") as Shader
	for cfg in KINDS:
		var p := Pool.new(int(cfg["cap"]))
		p.gravity = float(cfg["gravity"])
		p.keep = 1.0 - float(cfg["drag"])
		p.bounce = float(cfg["bounce"])
		p.stretch = float(cfg["stretch"])
		p.splash = bool(cfg.get("splash", false))
		p.flutter = bool(cfg.get("flutter", false))
		p.home = bool(cfg.get("home", false))
		p.sway = bool(cfg.get("sway", false))
		p.mm = MultiMesh.new()
		p.mm.transform_format = MultiMesh.TRANSFORM_2D
		p.mm.use_colors = true
		p.mm.use_custom_data = true
		p.mm.mesh = quad
		p.mm.instance_count = p.cap
		p.mm.visible_instance_count = 0
		# O AABB não segue as instâncias quando o buffer vem por fora (mesmo achado da horda).
		p.mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
		p.node = MultiMeshInstance2D.new()
		p.node.multimesh = p.mm
		var mat := ShaderMaterial.new()
		mat.shader = draw_add if bool(cfg["add"]) else draw_mix
		mat.set_shader_parameter("look", int(cfg["look"]))
		p.node.material = mat
		p.node.z_index = int(cfg["z"])
		p.node.z_as_relative = false
		add_child(p.node)
		_pools.append(p)


func _burst(kind: int, at: Vector2, n: int, speed: float, dir: float, spread: float,
		color: Color, size: float, life: float, floor_y: float) -> void:
	var p := _pools[kind]
	for k in n:
		if p.count >= p.cap:
			return
		var i := p.count
		p.count += 1
		var a := dir + _rng.randf_range(-0.5, 0.5) * spread
		p.pos[i] = at
		p.vel[i] = Vector2.from_angle(a) * speed * _rng.randf_range(0.6, 1.4)
		p.age[i] = 0.0
		p.life[i] = minf(life * _rng.randf_range(0.7, 1.3), LONGEST)
		p.size[i] = size
		p.ground[i] = floor_y
		p.color[i] = color
		# Campos fixos no buffer, uma vez: cor, chão, tamanho e vida (o laço só escreve o resto).
		var o := i * FLOATS
		p.buffer[o + 8] = color.r
		p.buffer[o + 9] = color.g
		p.buffer[o + 10] = color.b
		p.buffer[o + 11] = color.a
		p.buffer[o + 12] = floor_y
		p.buffer[o + 14] = size
		p.buffer[o + 15] = p.life[i]


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	for p in _pools:
		if p.count == 0 and p.mm.visible_instance_count == 0:
			continue
		_step(p, delta)
	# Respingos das gotas que bateram no chão neste quadro (fora do laço, que remove por troca).
	for k in _splash_n:
		_burst(DROP, _splash_at[k], SPLASH_N, 70.0, -PI * 0.5, 2.2, _splash_col[k], 1.5, 0.3, _splash_at[k].y + 1.0)
	_splash_n = 0


## Uma passada: simula de trás para frente e escreve a forma e a idade no buffer (visual-agua-
## planta-fogo, T2: as duas passadas e os 16 campos por quadro pesavam com a Água toda).
func _step(p: Pool, delta: float) -> void:
	var damp := pow(maxf(p.keep, 0.0001), delta)
	var i := p.count - 1
	while i >= 0:
		p.age[i] += delta
		if p.age[i] >= p.life[i]:
			p.remove_at(i)
			i -= 1
			continue
		var v := p.vel[i]
		v.y += p.gravity * delta
		v *= damp
		if p.flutter:
			v.x += sin(p.age[i] * 6.0 + p.life[i] * 23.0) * FLUTTER * delta
		if p.sway:
			v.x += sin(p.age[i] * 5.0 + p.life[i] * 23.0) * SWAY * delta
		if p.home and _player:
			var to := _player.global_position - Vector2(0, HOME_LIFT) - p.pos[i]
			var d := to.length()
			if d < HOME_REACH:
				p.remove_at(i)
				i -= 1
				continue
			v = v.lerp(to / d * HOME_SPEED, 1.0 - exp(-HOME_TURN * delta))
		var at := p.pos[i] + v * delta
		var g := p.ground[i]
		if g != 0.0 and at.y > g and v.y > 0.0:
			if p.splash:
				if p.size[i] >= SPLASH_MIN and _splash_n < SPLASH_CAP:
					_splash_at[_splash_n] = Vector2(at.x, g - 1.0)
					_splash_col[_splash_n] = p.color[i]
					_splash_n += 1
				p.remove_at(i)
				i -= 1
				continue
			at.y = g
			v.y = -v.y * p.bounce
			v.x *= 0.6
		p.pos[i] = at
		p.vel[i] = v
		_write(p, i, at, v)
		i -= 1
	RenderingServer.multimesh_set_buffer(p.mm.get_rid(), p.buffer)
	p.mm.visible_instance_count = p.count


## Forma (girada, esticada ou folha) e posição da partícula `k` no buffer, mais a idade.
func _write(p: Pool, k: int, at: Vector2, v: Vector2) -> void:
	var s := p.size[k]
	var x := Vector2(s, 0.0)
	var y := Vector2(0.0, s)
	if p.flutter:
		# Folha: gira e vira (achata) com o tempo, 0,25 a 0,55 de largura.
		var a := p.age[k] * 3.0 + p.life[k] * 11.0 + sin(p.age[k] * 5.0) * 0.8
		x = Vector2(cos(a), sin(a)) * s
		y = Vector2(-sin(a), cos(a)) * s * (0.25 + 0.3 * absf(cos(p.age[k] * 4.0 + p.life[k] * 7.0)))
	elif p.stretch > 0.0:
		var sp := v.length()
		if sp > 1.0:
			var d := v / sp
			x = d * s * (1.0 + sp * p.stretch)
			y = Vector2(-d.y, d.x) * s
	var o := k * FLOATS
	# Transform2D em linhas (x.x, y.x, 0, origem.x, x.y, y.y, 0, origem.y), formato do buffer 2D.
	p.buffer[o] = x.x
	p.buffer[o + 1] = y.x
	p.buffer[o + 2] = 0.0
	p.buffer[o + 3] = at.x
	p.buffer[o + 4] = x.y
	p.buffer[o + 5] = y.y
	p.buffer[o + 6] = 0.0
	p.buffer[o + 7] = at.y
	p.buffer[o + 13] = p.age[k]
