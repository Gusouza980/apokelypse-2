extends Node2D

## Ar que treme dos golpes Voadores (plano 2026-12-04-golpes-voador, T5): funil do Furacão e muro de vento deslocam a
## cópia da tela (shaders/fx_wind_haze.gdshader). Um nó por mundo, criado sob demanda no grupo "world", com UM
## MultiMesh para todos os quads (de todos os AreaSystem, jogador e companheiros): uma cópia de tela por quadro, só
## enquanto há algo a deslocar (CLAUDE.md 1.5: sem empilhar cópias). Os AreaSystem escrevem no tique de física; este nó
## envia o lote depois deles (prioridade de física maior) e zera.

const CAP := 16
const FLOATS := 12
const Z := 3 ## acima dos personagens, abaixo dos desenhos do golpe (camadas no ar em z 4)

static var _inst: Node2D

var _mm: MultiMesh
var _node: MultiMeshInstance2D
var _buf := PackedFloat32Array()
var _n := 0
var _shown := 0
var _warm := 2 ## quadros com um quad zerado à vista, para o GL compilar o shader no carregamento


## Um quad de ar que treme neste tique: `shape` 0 coluna, 1 anel (`band` = espessura em fração do raio).
static func put(tree: SceneTree, pos: Vector2, size: Vector2, clock: float, strength: float, shape: float, band: float) -> void:
	var host := _host(tree)
	if host:
		host._put(pos, size, clock, strength, shape, band)


## Cria o nó já no começo do mundo (compila o shader antes do primeiro Furacão).
static func warm(tree: SceneTree) -> void:
	_host(tree)


static func _host(tree: SceneTree) -> Node2D:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	if tree == null:
		return null
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var node := Node2D.new()
	node.name = "WindHaze"
	node.set_script(load("res://scripts/wind_haze.gd"))
	world.add_child(node)
	_inst = node
	return node


func _ready() -> void:
	process_physics_priority = 100
	_buf.resize(CAP * FLOATS)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_custom_data = true
	_mm.mesh = (load("res://scripts/fire_fx.gd") as GDScript).call("quad_mesh")
	_mm.instance_count = CAP
	_mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	_node = MultiMeshInstance2D.new()
	_node.multimesh = _mm
	_node.z_as_relative = false
	_node.z_index = Z
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fx_wind_haze.gdshader") as Shader
	_node.material = mat
	add_child(_node)
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)
	_mm.visible_instance_count = 1


func _put(pos: Vector2, size: Vector2, clock: float, strength: float, shape: float, band: float) -> void:
	if _n >= CAP:
		return
	var o := _n * FLOATS
	_buf[o] = size.x / 64.0
	_buf[o + 1] = 0.0
	_buf[o + 2] = 0.0
	_buf[o + 3] = pos.x
	_buf[o + 4] = 0.0
	_buf[o + 5] = size.y / 64.0
	_buf[o + 6] = 0.0
	_buf[o + 7] = pos.y
	_buf[o + 8] = clock
	_buf[o + 9] = strength
	_buf[o + 10] = shape
	_buf[o + 11] = band
	_n += 1


func _physics_process(_delta: float) -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			_mm.visible_instance_count = 0
			_node.visible = false
		_n = 0
		return
	if _n == 0 and _shown == 0:
		return
	if _n > 0:
		RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)
	_mm.visible_instance_count = _n
	_node.visible = _n > 0
	_shown = _n
	_n = 0
