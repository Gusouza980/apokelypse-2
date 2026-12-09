class_name HazardSystem
extends Node2D

## Ataques com aviso no chão, em lote (plano horda-variada, T2 e T3; web: js/systems/hazards.js). Um círculo (zona) ou
## uma faixa reta (raio) enche até o tempo do aviso, pisca no fim e então fere o jogador se ele estiver dentro.
## Serve a bomba, ao salto, ao zoner e ao raio. Estado em arrays paralelos, um _physics_process, swap-remove e um
## único MultiMesh (um desenho para todos os avisos, com a forma no shader hazard_warning.gdshader).
## Filho do HordeSystem (chão, abaixo dos sprites da horda).

const CAPACITY := 256
## Depois de detonar o círculo ainda dura um pouco, com o anel se abrindo (hazards.js add: end 0.3; detonate: ring 0.35).
const END := 0.3
## O aviso pisca no último quarto (hazards.js draw: k > 0.75).
const BLINK_AT := 0.75
## Elipse do chão: altura 0,75 da largura (hazards.js draw).
const SQUASH := 0.75
## O dano conta o raio do corpo do jogador a 60% (hazards.js inside).
const BODY_K := 0.6
const PLAYER_R := 12.0 # charmander.gd BODY_R
const SHADER := preload("res://shaders/hazard_warning.gdshader")
## 8 floats do Transform2D, 4 da cor e 4 do custom (valor, modo, largura, altura) por instância.
const STRIDE := 16
const MODE_ZONE := 0.0
const MODE_RING := 1.0
const MODE_BEAM := 2.0
const MODE_FLASH := 3.0
const Parts := preload("res://scripts/fx_particles.gd")

## Nomes mostrados no dano (indice = label de add_zone).
const LABELS: Array[String] = ["Explosão", "Salto", "Raio", "Zona"]
const LABEL_BOMB := 0
const LABEL_JUMP := 1
const LABEL_BEAM := 2
const LABEL_ZONE := 3

var count := 0
var pos := PackedVector2Array()
## Zona: raio em `radius`. Faixa (angle != NAN no add_beam): comprimento em `radius`, largura em `width` e ângulo.
var radius := PackedFloat32Array()
var width := PackedFloat32Array() # 0 = zona (círculo)
var angle := PackedFloat32Array()
var delay := PackedFloat32Array()
var t := PackedFloat32Array()
var dmg := PackedFloat32Array()
var color := PackedColorArray()
var label := PackedInt32Array()
var hit := PackedByteArray()
## Quem armou o aviso (handle da horda; -1 = sem dono): o golpe cancelado leva o aviso junto.
var source := PackedInt32Array()
var _player: Node2D
var _mm: MultiMesh
var _mm_rid: RID
var _buf := PackedFloat32Array()


func _ready() -> void:
	pos.resize(CAPACITY)
	radius.resize(CAPACITY)
	width.resize(CAPACITY)
	angle.resize(CAPACITY)
	delay.resize(CAPACITY)
	t.resize(CAPACITY)
	dmg.resize(CAPACITY)
	color.resize(CAPACITY)
	label.resize(CAPACITY)
	hit.resize(CAPACITY)
	source.resize(CAPACITY)
	# Entre o chão e os sprites da horda (o HordeSystem tem z_index 1; este nó soma -1 e fica em 0).
	z_index = -1
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.center_offset = Vector3(0.5, 0.5, 0.0) # canto (0, 0) a (1, 1), como o UV
	_mm.mesh = quad
	_mm.instance_count = CAPACITY
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-100000.0, -100000.0, -1.0), Vector3(200000.0, 200000.0, 2.0))
	_mm_rid = _mm.get_rid()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var inst := MultiMeshInstance2D.new()
	inst.multimesh = _mm
	inst.material = mat
	add_child(inst)
	_buf.resize(CAPACITY * STRIDE)
	_buf.fill(0.0)


## Círculo de aviso em `at`: raio `r`, `wait` s até ferir, `damage` ao jogador dentro. Cheio: some o mais antigo.
func add_zone(at: Vector2, r: float, wait: float, damage: float, tint: Color, name_id: int, from: int = -1) -> void:
	var i := count
	if i >= CAPACITY:
		_remove_at(0)
		i = count
	count += 1
	pos[i] = at
	radius[i] = r
	width[i] = 0.0
	angle[i] = 0.0
	delay[i] = wait
	t[i] = 0.0
	dmg[i] = damage
	color[i] = tint
	label[i] = name_id
	hit[i] = 0
	source[i] = from


## Tira os avisos ainda não detonados de `from` (combat.js cancelFoe).
func cancel_from(from: int) -> void:
	for i in range(count - 1, -1, -1):
		if source[i] == from and hit[i] == 0:
			_remove_at(i)


## Faixa de `length` x `w` px a partir de `at`, na direção `ang` (rad): rayo do web (hazards.js, kind 'beam').
func add_beam(at: Vector2, ang: float, length: float, w: float, wait: float, damage: float, tint: Color, name_id: int, from: int = -1) -> void:
	add_zone(at, length, wait, damage, tint, name_id, from)
	var i := count - 1
	width[i] = w
	angle[i] = ang


func clear() -> void:
	count = 0
	_mm.visible_instance_count = 0


func _physics_process(delta: float) -> void:
	if count == 0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var i := count - 1
	while i >= 0:
		t[i] += delta
		if hit[i] == 0 and t[i] >= delay[i]:
			hit[i] = 1
			_detonate(i)
		if hit[i] == 1 and t[i] >= delay[i] + END:
			_remove_at(i)
		i -= 1
	_fill()


func _detonate(i: int) -> void:
	var r := radius[i]
	var beam := width[i] > 0.0
	if not beam:
		Parts.burst(get_tree(), Parts.SPARK, pos[i] - Vector2(0, 6.0), int(r / 3.0), 160.0, 0.0, TAU, color[i], 3.0, 0.5)
	if _player == null or bool(_player.get("down")):
		return
	if beam:
		# Dentro da faixa: de -r a comprimento + r do jogador ao longo, e de lado até a meia largura + 60% do corpo.
		var rel := _player.global_position - pos[i]
		var dir := Vector2.from_angle(angle[i])
		var along := rel.dot(dir)
		if along < -PLAYER_R or along > r + PLAYER_R or absf(rel.cross(dir)) > width[i] * 0.5 + PLAYER_R * BODY_K:
			return
	else:
		var reach := r + PLAYER_R * BODY_K
		if _player.global_position.distance_squared_to(pos[i]) >= reach * reach:
			return
	# Ataque com aviso fere mesmo com o jogador em tempo de recuperação (hazards.js: pl.invuln = 0).
	_player.set("_hurt_cd", 0.0)
	_player.call("hurt", dmg[i], LABELS[label[i]])


func _remove_at(i: int) -> void:
	var last := count - 1
	count = last
	if i == last:
		return
	pos[i] = pos[last]
	radius[i] = radius[last]
	width[i] = width[last]
	angle[i] = angle[last]
	delay[i] = delay[last]
	t[i] = t[last]
	dmg[i] = dmg[last]
	color[i] = color[last]
	label[i] = label[last]
	hit[i] = hit[last]
	source[i] = source[last]


## Escreve o buffer do MultiMesh: aviso enchendo, depois anel que abre (zona) ou clarão (faixa). Sem alocação.
func _fill() -> void:
	for i in count:
		var b := i * STRIDE
		var beam := width[i] > 0.0
		var after := hit[i] == 1
		var value := minf(1.0, t[i] / delay[i]) if not after else clampf((t[i] - delay[i]) / END, 0.0, 1.0)
		var at := pos[i]
		if beam:
			# Quad de comprimento x largura, girado: x = direção da faixa, y = perpendicular.
			var dir := Vector2.from_angle(angle[i])
			var perp := Vector2(-dir.y, dir.x)
			var origin := at - perp * (width[i] * 0.5)
			_buf[b] = dir.x * radius[i]
			_buf[b + 1] = perp.x * width[i]
			_buf[b + 3] = origin.x
			_buf[b + 4] = dir.y * radius[i]
			_buf[b + 5] = perp.y * width[i]
			_buf[b + 7] = origin.y
			_buf[b + 12] = value
			_buf[b + 13] = MODE_FLASH if after else MODE_BEAM
			_buf[b + 14] = radius[i]
			_buf[b + 15] = width[i]
		else:
			# Elipse do chão: altura = SQUASH x largura.
			var w := radius[i] * 2.0
			_buf[b] = w
			_buf[b + 1] = 0.0
			_buf[b + 3] = at.x - radius[i]
			_buf[b + 4] = 0.0
			_buf[b + 5] = w * SQUASH
			_buf[b + 7] = at.y - radius[i] * SQUASH
			_buf[b + 12] = value
			_buf[b + 13] = MODE_RING if after else MODE_ZONE
			_buf[b + 14] = w
			_buf[b + 15] = w * SQUASH
		var c := color[i]
		_buf[b + 8] = c.r
		_buf[b + 9] = c.g
		_buf[b + 10] = c.b
		_buf[b + 11] = c.a
	RenderingServer.multimesh_set_buffer(_mm_rid, _buf)
	_mm.visible_instance_count = count
