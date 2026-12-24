class_name PaddockArenaArt
extends Node2D

## Desenho do recinto do raro gigante, final da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2v). Filho
## da GymArena, criado pela mecânica (arena_paddock.gd), de quem só lê `rock_at` e `rock_rest`:
## - o chão pintado (assets/arena/paddock/floor.png, de tools/paint_paddock_arena.py), com a savana e a cerca do norte;
## - a cerca do sul, na frente de quem anda: todo mundo fica ao norte dela, então um sprite só basta;
## - o quadro de cada pilha de pedras (ArenaBlock "boulder"): de pé = serve; batida = racha, desmonta e solta pó; caída e
##   cinzenta = descansando; e as pedras voltam a se empilhar em `BACK_S` s, quando a rocha vale de novo.
## Nada aqui tem colisão. Anima em passos e só muda o quadro quando o passo muda.

const Parts := preload("res://scripts/fx_particles.gd")
const FLOOR := preload("res://assets/arena/paddock/floor.png")
const FENCE := preload("res://assets/arena/paddock/fence.png")
const FENCE_TOP := 8.0 ## linha de cima de fence.png, em px de arte a partir do centro (o gerador imprime)
const ART := 2.0
const STEPS := 12.0
const SMOKE_S := 2.6 ## s soltando pó: o mesmo tempo em que o raro fica no chão
const BACK_S := 0.35
const DUST := Color("c89f70")

var mech: Node
var _rest_s := 16.0
var _blocks: Array[ArenaBlock] = []
var _clock := 0.0
var _beat := -1


func setup(mechanic: Node, a: GymArena, rest_s: float) -> void:
	mech = mechanic
	_rest_s = rest_s
	name = "PaddockArenaArt"
	var at: PackedVector2Array = mech.get("rock_at")
	for p in at:
		var found: ArenaBlock = null
		for b in a.blocks:
			if b.style == "boulder" and b.position.distance_squared_to(p + Vector2(0, 32)) < 16.0:
				found = b
		_blocks.append(found)
	a.floor_material().set_shader_parameter("art", FLOOR)
	var fence := Sprite2D.new()
	fence.name = "Fence"
	fence.texture = FENCE
	fence.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fence.centered = false
	fence.scale = Vector2(ART, ART)
	fence.position = a.center + Vector2(-FENCE.get_width() * 0.5, FENCE_TOP) * ART
	fence.z_as_relative = false
	fence.z_index = 2 # acima de quem anda (0 e 1), abaixo dos efeitos de golpe (3+)
	add_child(fence)


func _process(delta: float) -> void:
	if mech == null:
		return
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	var rest: PackedFloat32Array = mech.get("rock_rest")
	for i in rest.size():
		var b := _blocks[i]
		if b == null:
			continue
		var f := frame_of(rest[i])
		if f == 1 and b.frame == 0 or f == 7 and b.frame == 6:
			Parts.burst(get_tree(), Parts.DUST, b.global_position - Vector2(0, 24), 14 if f == 1 else 6, 150.0 if f == 1 else 70.0, -PI * 0.5, 2.6, DUST, 12.0, 0.6)
		b.set_frame(f)


## Quadro da pilha quando faltam `left` s para a rocha valer de novo.
func frame_of(left: float) -> int:
	if left <= 0.0:
		return 0
	var hit := _rest_s - left
	if hit < 0.12:
		return 1
	if hit < 0.28:
		return 2
	if hit < 0.5:
		return 3
	if hit < SMOKE_S:
		return 4 + (_beat / 3) % 2
	return 7 if left < BACK_S else 6
