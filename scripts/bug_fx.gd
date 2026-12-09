extends Node2D

## Desenho da Infestação (plano docs/plans/2026-12-05-golpes-inseto.md, T4), em lote:
## - enxame: um quad por infestado (horda em lote e chefes, que são nós), com três insetos animados no próprio shader
##   (shaders/fx_bug.gdshader, modo 40). O lado da CPU só escreve lugar e tamanho, a partir dos grupos vivos do
##   Combat.infest: o custo segue o número de infestados, não o tamanho da horda. Sem nó nem alocação por inimigo.
##   Mortos já saíram do grupo; com a horda guardada (fenda), os dela não são desenhados.
## - fio do dano repartido (modo 41): quando o dano passa pelo grupo, um fio com uma conta de luz vai do atingido a cada
##   um dos outros. No máximo LINK_PER_TICK fios novos por tique de física e LINK_CAP vivos (o mais velho cede a vaga).
## Só desenho: não lê nem gasta RNG de jogo. Um por mundo, criado sob demanda no grupo "world".

const Fx := preload("res://scripts/fire_fx.gd")
const SHADER := preload("res://shaders/fx_bug.gdshader")
const FLOATS := 12
const SWARM_CAP := 1024 ## infestados desenhados ao mesmo tempo (o teto do jogo fica bem abaixo disso)
const LINK_CAP := 96
const LINK_PER_TICK := 12
const LINK_LIFE := 0.4
const LINK_LIFT := 14.0 ## o fio liga o meio dos corpos, não os pés
const LINK_H := 40.0 ## altura do quad do fio (curva do fio e o estalo da chegada; fx_bug.gdshader, modo 41)
const LINK_PAD := 20.0
const SWARM_MODE := 40.0
const LINK_MODE := 41.0
const ART := 2.0 ## 1 px de arte = 2 px de mundo (PmdSprite.ART)
## Órbita do enxame em relação ao corpo: a altura do sprite (px de arte) dá o centro e o raio.
const SWARM_MID := 0.55
const SWARM_ORB := 0.45
const SWARM_ORB_MIN := 14.0
const SWARM_ORB_MAX := 30.0
const SWARM_PAD := Vector2(8.0, 10.0)
const SWARM_FLAT := 0.45 ## a órbita é uma elipse achatada (fx_bug.gdshader)
const BOSS_ORB := 1.2 ## chefe: órbita em raios do corpo

static var _inst: Node2D

var _swarm_mm: MultiMesh
var _swarm_node: MultiMeshInstance2D
var _swarm_buf := PackedFloat32Array()
var _swarm_n := 0
var _link_mm: MultiMesh
var _link_node: MultiMeshInstance2D
var _link_buf := PackedFloat32Array()
var _link_from := PackedVector2Array()
var _link_to := PackedVector2Array()
var _link_age := PackedFloat32Array()
var _link_seed := PackedFloat32Array()
var _link_n := 0
var _link_tick := -1
var _link_made := 0
var _serial := 0
var _horde: HordeSystem
var _render: Node
var _tops := PackedFloat32Array() ## altura do sprite de cada espécie (HordeRender._species_top), px de arte


## Cria o nó do mundo, se ainda não existe.
static func ensure(tree: SceneTree) -> void:
	if (is_instance_valid(_inst) and _inst.is_inside_tree()) or tree == null:
		return
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return
	var node := Node2D.new()
	node.name = "BugFx"
	node.set_script(load("res://scripts/bug_fx.gd"))
	world.add_child(node)
	_inst = node


## Fio do dano repartido de `from` a `to` (pés dos dois). Sem nó do mundo, nada acontece.
static func link(from: Vector2, to: Vector2) -> void:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		_inst.call("_add_link", from, to)


## Quantos enxames e fios foram desenhados no último quadro (checks).
func swarm_count() -> int:
	return _swarm_n


func link_count() -> int:
	return _link_n


func _ready() -> void:
	_swarm_buf.resize(SWARM_CAP * FLOATS)
	_link_buf.resize(LINK_CAP * FLOATS)
	_link_from.resize(LINK_CAP)
	_link_to.resize(LINK_CAP)
	_link_age.resize(LINK_CAP)
	_link_seed.resize(LINK_CAP)
	var swarm := _layer(SWARM_CAP, 4)
	_swarm_mm = swarm.multimesh
	_swarm_node = swarm
	var thread := _layer(LINK_CAP, 4)
	_link_mm = thread.multimesh
	_link_node = thread


func _layer(cap: int, z: int) -> MultiMeshInstance2D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.mesh = Fx.quad_mesh()
	mm.instance_count = cap
	mm.visible_instance_count = 0
	# Buffer escrito por fora: o AABB não segue as instâncias (mesmo achado da horda).
	mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	var node := MultiMeshInstance2D.new()
	node.multimesh = mm
	var material := ShaderMaterial.new()
	material.shader = SHADER
	node.material = material
	node.z_index = z
	node.z_as_relative = false
	node.visible = false
	add_child(node)
	return node


func _add_link(from: Vector2, to: Vector2) -> void:
	var tick := Engine.get_physics_frames()
	if tick != _link_tick:
		_link_tick = tick
		_link_made = 0
	if _link_made >= LINK_PER_TICK or from.distance_squared_to(to) < 1.0:
		return
	_link_made += 1
	var i := _link_n
	if _link_n >= LINK_CAP:
		# Cheio: a vaga 0 é reaproveitada, sem procurar o mais velho (os fios vivem só 0,4 s).
		i = 0
	else:
		_link_n += 1
	_serial += 1
	_link_from[i] = from - Vector2(0, LINK_LIFT)
	_link_to[i] = to - Vector2(0, LINK_LIFT)
	_link_age[i] = 0.0
	_link_seed[i] = fmod(float(_serial) * 0.618034, 1.0)


func _process(delta: float) -> void:
	_draw_swarms()
	_draw_links(delta)


## Um quad por infestado, a partir dos grupos vivos.
func _draw_swarms() -> void:
	var inf := Combat.infest
	var n := 0
	var groups := inf.group_count() if inf else 0
	if groups > 0:
		if _horde == null or not is_instance_valid(_horde):
			_horde = Combat.horde()
			_render = _horde.get_node_or_null("Render") if _horde else null
		var h := _horde
		var hide_horde := h == null or h.stashed
		if _render:
			_tops = _render.get("_species_top")
		var tops := _tops
		for k in groups:
			var g := inf.live_group(k)
			for m in inf.size_of(g):
				if n >= SWARM_CAP:
					break
				var ref := inf.member(g, m)
				var center := Vector2.ZERO
				var orb := 0.0
				if ref >= 0:
					if hide_horde:
						continue
					var i := h.index_of(ref)
					if i < 0:
						continue
					var sp := h.species[i]
					var top := tops[sp] * ART if sp < tops.size() else 28.0
					center = h.pos[i] - Vector2(0, h.lift[i] + top * SWARM_MID)
					orb = clampf(top * SWARM_ORB, SWARM_ORB_MIN, SWARM_ORB_MAX)
				else:
					var node := Combat.node_of(ref)
					if node == null or not node.is_inside_tree() or not node.visible or float(node.get("hp")) <= 0.0:
						continue
					var body := Combat.radius(ref)
					center = node.global_position - Vector2(0, body * BOSS_ORB + 6.0)
					orb = body * BOSS_ORB + 6.0
				var o := n * FLOATS
				_swarm_buf[o] = (orb + SWARM_PAD.x) * 2.0 / Fx.QUAD_PX
				_swarm_buf[o + 3] = center.x
				_swarm_buf[o + 5] = (orb * SWARM_FLAT + SWARM_PAD.y) * 2.0 / Fx.QUAD_PX
				_swarm_buf[o + 7] = center.y
				_swarm_buf[o + 9] = fposmod(float(ref) * 0.618034, 1.0)
				_swarm_buf[o + 10] = orb
				_swarm_buf[o + 11] = SWARM_MODE
				n += 1
	if n > 0:
		RenderingServer.multimesh_set_buffer(_swarm_mm.get_rid(), _swarm_buf)
	_swarm_mm.visible_instance_count = n
	_swarm_node.visible = n > 0
	_swarm_n = n


func _draw_links(delta: float) -> void:
	var i := 0
	while i < _link_n:
		_link_age[i] += delta
		if _link_age[i] >= LINK_LIFE:
			var last := _link_n - 1
			_link_from[i] = _link_from[last]
			_link_to[i] = _link_to[last]
			_link_age[i] = _link_age[last]
			_link_seed[i] = _link_seed[last]
			_link_n = last
		else:
			i += 1
	# Transform2D em linhas (x.x, y.x, 0, origem.x, x.y, y.y, 0, origem.y) + custom (progresso, seed, 0, modo).
	for k in _link_n:
		var a := _link_from[k]
		var b := _link_to[k]
		var along := b - a
		var length := along.length()
		var c := along.x / length
		var s := along.y / length
		var sx := (length + LINK_PAD) / Fx.QUAD_PX
		var sy := LINK_H / Fx.QUAD_PX
		var mid := (a + b) * 0.5
		var o := k * FLOATS
		_link_buf[o] = c * sx
		_link_buf[o + 1] = -s * sy
		_link_buf[o + 3] = mid.x
		_link_buf[o + 4] = s * sx
		_link_buf[o + 5] = c * sy
		_link_buf[o + 7] = mid.y
		_link_buf[o + 8] = _link_age[k] / LINK_LIFE
		_link_buf[o + 9] = _link_seed[k]
		_link_buf[o + 11] = LINK_MODE
	if _link_n > 0:
		RenderingServer.multimesh_set_buffer(_link_mm.get_rid(), _link_buf)
	_link_mm.visible_instance_count = _link_n
	_link_node.visible = _link_n > 0

