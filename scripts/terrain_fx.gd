extends Node2D

## Desenho dos terrenos de Terra (plano docs/plans/2026-12-05-golpes-terra.md, T5): lama que borbulha, chão rachado com
## pedras, areia movediça que gira e estacas cravadas. Um quad por terreno num único MultiMesh (shaders/fx_earth.gdshader,
## modos 50 a 53), escrito a cada quadro a partir dos arrays de Combat.terrain (no máximo GroundTerrain.CAP = 48). Sem nó
## por terreno nem alocação no laço; só lê o estado. Um por mundo, criado sob demanda no grupo "world" quando nasce o
## primeiro terreno.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SAND_DUST := Color(0.86, 0.73, 0.45)
const SHADER := preload("res://shaders/fx_earth.gdshader")
const FLOATS := 12
const CAP := 48 ## GroundTerrain.CAP
const FLAT := 0.8 ## achatamento do chão (fx_earth.gdshader GROUND_FLAT)
const PAD := 6.0 ## modos 50 a 52: quad = 2 × (raio + PAD)
const STAKE_PAD := 4.0 ## modo 53: quad = 2 × (raio + 4) de largura
const STAKE_H := 58.0 ## e a estaca (40 px) com folga acima do chão
const STAKE := 1 ## GroundTerrain.STAKE; o aspecto (MUD 0, ROCK 1, SAND 2) vira o modo 50 + aspecto

static var _inst: Node2D

var _mm: MultiMesh
var _node: MultiMeshInstance2D
var _buf := PackedFloat32Array()
var _n := 0


## Cria o nó do mundo, se ainda não existe.
static func ensure(tree: SceneTree) -> void:
	if (is_instance_valid(_inst) and _inst.is_inside_tree()) or tree == null:
		return
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return
	var node := Node2D.new()
	node.name = "TerrainFx"
	node.set_script(load("res://scripts/terrain_fx.gd"))
	world.add_child(node)
	_inst = node


## Desabamento de areia (fim da Tumba de Areia e do Campo de Areia evoluído): o chão afunda até o raio do acerto e a
## areia sobe numa coluna que se desfaz.
static func collapse_fx(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.GR_CRATER, at, Vector2(r + 8.0, (r + 8.0) * FLAT) * 2.0, 0.9, 10.8)
	Fx.spawn(tree, Fx.GR_COLUMN, at - Vector2(0, r * 0.55), Vector2(r * 1.4 + 16.0, r * 1.1 + 16.0), 0.75, 0.0)
	for k in 8:
		var a := float(k) * TAU / 8.0
		Parts.burst(tree, Parts.DUST, at + Vector2(cos(a), sin(a) * FLAT) * r * 0.85, 1, 50.0, a + PI, 0.5, SAND_DUST, 12.0, 0.6)
	Cam.kick_in(tree, 2.0)


## Terrenos desenhados no último quadro (checks).
func drawn() -> int:
	return _n


func _ready() -> void:
	_buf.resize(CAP * FLOATS)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_custom_data = true
	_mm.mesh = Fx.quad_mesh()
	_mm.instance_count = CAP
	_mm.visible_instance_count = 0
	# Buffer escrito por fora: o AABB não segue as instâncias (mesmo achado da horda).
	_mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	_node = MultiMeshInstance2D.new()
	_node.multimesh = _mm
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_node.material = material
	_node.z_index = -2
	_node.z_as_relative = false
	_node.visible = false
	add_child(_node)


func _process(_delta: float) -> void:
	var t: RefCounted = Combat.terrain
	var n := 0
	if t != null:
		var count: int = t.count
		var pos: PackedVector2Array = t.pos
		var radius: PackedFloat32Array = t.radius
		var age: PackedFloat32Array = t.age
		var life: PackedFloat32Array = t.life
		var look: PackedByteArray = t.look
		var group: PackedByteArray = t.group
		var collapse: PackedFloat32Array = t.collapse
		var serial: PackedInt32Array = t.serial
		for i in mini(count, CAP):
			var r := radius[i]
			var at := pos[i]
			var mode := 50.0 + float(look[i])
			var sx := (r + PAD) * 2.0
			var sy := sx * FLAT
			if group[i] == STAKE:
				mode = 53.0
				sx = (r + STAKE_PAD) * 2.0
				sy = r * FLAT * 2.0 + STAKE_H
				# O chão (centro do terreno) fica a r × FLAT + 4 px da base do quad.
				at.y -= sy * 0.5 - r * FLAT - STAKE_PAD
			var o := n * FLOATS
			_buf[o] = sx / Fx.QUAD_PX
			_buf[o + 1] = 0.0
			_buf[o + 3] = at.x
			_buf[o + 4] = 0.0
			_buf[o + 5] = sy / Fx.QUAD_PX
			_buf[o + 7] = at.y
			_buf[o + 8] = age[i]
			# Semente estável na troca com o último (vem da ordem de criação); + 2 se desaba no fim.
			_buf[o + 9] = fposmod(float(serial[i]) * 0.618034, 1.0) + (2.0 if collapse[i] > 0.0 else 0.0)
			_buf[o + 10] = maxf(0.0, life[i] - age[i])
			_buf[o + 11] = mode
			n += 1
	if n > 0:
		RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)
	_mm.visible_instance_count = n
	_node.visible = n > 0
	_n = n
