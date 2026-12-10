class_name EnemyShots
extends Node2D

## Tiros dos inimigos comuns em lote (plano horda-variada, T3; web: js/entities/enemy.js shoot() e projectile.js).
## Arrays paralelos, um _physics_process, swap-remove e um único MultiMesh (um desenho para todos, com o disco no
## shader). O tiro anda reto, para no muro ou tronco (ClearingMap.shot_block) e fere o jogador ao encostar (raio do
## tiro + raio do corpo). Filho do HordeSystem.

const CAPACITY := 512
const PLAYER_R := 12.0 # charmander.gd BODY_R
const SHADER := preload("res://shaders/enemy_shot.gdshader")
## 8 floats do Transform2D e 4 da cor por instância.
const STRIDE := 12

## Velocidade, raio e vida de cada tiro: data/enemies.json behaviors.shooters.shot (enemy.js:1008-1018).
var shot_speed := 190.0
var shot_radius := 7.0
var shot_life := 2.4

## z na caverna escura: acima da Atmosphere (z 4).
const DARK_Z := 5
var count := 0
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var dmg := PackedFloat32Array()
var life := PackedFloat32Array()
var color := PackedColorArray()
var side := PackedInt32Array()
## Tipo principal de quem atirou (Journal.types), para a defesa por tipo do jogador; -1 = sem tipo.
var kind := PackedInt32Array()
## Onde estavam os tiros apagados pelo último clear_circle (para o desenho); válidos os `cleared_n` primeiros.
var cleared := PackedVector2Array()
var cleared_n := 0
var _player: Node2D
var _map: Node
var _mm: MultiMesh
var _mm_rid: RID
var _buf := PackedFloat32Array()


func _ready() -> void:
	pos.resize(CAPACITY)
	vel.resize(CAPACITY)
	dmg.resize(CAPACITY)
	life.resize(CAPACITY)
	color.resize(CAPACITY)
	side.resize(CAPACITY)
	kind.resize(CAPACITY)
	cleared.resize(CAPACITY)
	# Acima da horda: o tiro sai do corpo e voa sobre os Pokémon. Na caverna escura (Monte Lua, plano kanto K6) fica também
	# acima da escuridão (Atmosphere, z 4): o tiro brilha e o jogador sempre o vê.
	z_index = DARK_Z if SiteTheme.current().dark > 0.0 else 1
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_mm.mesh = quad
	_mm.instance_count = CAPACITY
	_mm.visible_instance_count = 0
	# O buffer vai direto ao servidor: o retângulo de culling cobre o mundo todo.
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


## Um tiro de `at` na direção `dir` (unitária). `cat`: lado forte do atacante (Stats.PHYSICAL/SPECIAL) para a defesa.
func add(at: Vector2, dir: Vector2, damage: float, tint: Color, cat: int, type_a := -1) -> void:
	if count >= CAPACITY:
		_remove_at(0)
	var i := count
	count += 1
	pos[i] = at
	vel[i] = dir * shot_speed * Traits.shot_mul # Emblema do Lodo (enemy.js:1005 traitShotSlow); 1 sem a trait
	dmg[i] = damage
	life[i] = shot_life
	color[i] = tint
	side[i] = cat
	kind[i] = type_a


## Remoinho (combat-flying.js deflectIn): apaga os tiros que encostam no círculo. Devolve quantos.
func clear_circle(center: Vector2, r: float) -> int:
	var reach := r + shot_radius
	var reach2 := reach * reach
	cleared_n = 0
	var i := count - 1
	while i >= 0:
		if pos[i].distance_squared_to(center) <= reach2:
			cleared[cleared_n] = pos[i]
			cleared_n += 1
			_remove_at(i)
		i -= 1
	if cleared_n > 0:
		_fill()
	return cleared_n


func clear() -> void:
	count = 0
	_mm.visible_instance_count = 0


func _physics_process(delta: float) -> void:
	if count == 0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _map == null or not is_instance_valid(_map):
		_map = get_tree().get_first_node_in_group("clearing_map")
	var reach := shot_radius + PLAYER_R
	var reach2 := reach * reach
	var alive := _player != null and not bool(_player.get("down"))
	var target := _player.global_position if _player != null else Vector2.ZERO
	var i := count - 1
	while i >= 0:
		life[i] -= delta
		var at := pos[i] + vel[i] * delta
		pos[i] = at
		if life[i] <= 0.0 or (_map != null and int(_map.call("shot_block", at)) != 0):
			_remove_at(i)
		elif alive and at.distance_squared_to(target) < reach2:
			_player.call("hurt", dmg[i], "Tiro", side[i], kind[i])
			_remove_at(i)
		i -= 1
	_fill()


func _remove_at(i: int) -> void:
	var last := count - 1
	count = last
	if i == last:
		return
	pos[i] = pos[last]
	vel[i] = vel[last]
	dmg[i] = dmg[last]
	life[i] = life[last]
	color[i] = color[last]
	side[i] = side[last]
	kind[i] = kind[last]


## Escreve o buffer do MultiMesh com os tiros vivos (sem alocação).
func _fill() -> void:
	var size := shot_radius * 2.0
	for i in count:
		var b := i * STRIDE
		_buf[b] = size
		_buf[b + 3] = pos[i].x - shot_radius
		_buf[b + 5] = size
		_buf[b + 7] = pos[i].y - shot_radius
		var c := color[i]
		_buf[b + 8] = c.r
		_buf[b + 9] = c.g
		_buf[b + 10] = c.b
		_buf[b + 11] = c.a
	RenderingServer.multimesh_set_buffer(_mm_rid, _buf)
	_mm.visible_instance_count = count
