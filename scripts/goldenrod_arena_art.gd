class_name GoldenrodArenaArt
extends Node2D

## O que cerca a arena da Whitney (J5), filho da GymArena e criado pela mecânica (arena_goldenrod.gd), de quem só lê o estado: os
## brinquedos e letreiros do lado de fora da mureta e o quadro dos pilares (aceso, rachado). Nada aqui tem colisão.

const OUT := 46.0 ## px da mureta até o pé das peças
## Do lado norte ficam as peças altas; ao sul, só as baixas, que não tapam quem anda.
const NORTH: Array[int] = [GoldenrodArt.Piece.TEDDY, GoldenrodArt.Piece.GUMBALL, GoldenrodArt.Piece.SIGN_HEART, GoldenrodArt.Piece.GIFTS,
	GoldenrodArt.Piece.SIGN_STAR, GoldenrodArt.Piece.CAROUSEL, GoldenrodArt.Piece.PLUSH]
const SOUTH: Array[int] = [GoldenrodArt.Piece.DICE, GoldenrodArt.Piece.BAGS, GoldenrodArt.Piece.TRACK, GoldenrodArt.Piece.BOTTLES]

var mech: Node
var _arena: GymArena
var _blocks: Array[ArenaBlock] = []


func begin(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	_arena = a
	name = "GoldenrodArenaArt"
	var mat := a.floor_material()
	mat.set_shader_parameter("art", preload("res://assets/arena/goldenrod/crest.png"))
	mat.set_shader_parameter("gold_shop", GoldenrodArt.SHOP)
	for p in mech.get("post_at") as PackedVector2Array:
		for b in a.blocks:
			if b.style == "goldenrodpost" and b.position.distance_squared_to(p + Vector2(0, 32)) < 16.0:
				_blocks.append(b)
	for k in 14:
		_put(NORTH[k % NORTH.size()], PI + (k + 0.5) * PI / 14.0)
	for k in 12:
		_put(SOUTH[k % SOUTH.size()], (k + 0.5) * PI / 12.0)


func _put(piece: int, ang: float) -> void:
	var s := Sprite2D.new()
	s.texture = GoldenrodArt.ART
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_enabled = true
	s.region_rect = GoldenrodArt.region(piece)
	s.centered = false
	s.offset = -Vector2(48, 58)
	s.scale = Vector2(2, 2)
	s.position = ((_arena.center + Vector2.from_angle(ang) * (_arena.radius + OUT) + Vector2(0, 10)) * 0.5).round() * 2.0
	s.z_as_relative = false
	s.z_index = 2 if sin(ang) > 0.0 else -2 # quem anda fica sempre ao norte das do sul
	add_child(s)


func _process(_delta: float) -> void:
	if mech == null:
		return
	var rest: PackedFloat32Array = mech.get("post_rest")
	for i in _blocks.size():
		_blocks[i].set_frame(1 if rest[i] > 0.0 else 0)
