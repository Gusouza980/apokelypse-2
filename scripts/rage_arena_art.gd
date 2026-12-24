class_name RageArenaArt
extends Node2D

## O lugar da luta com o Gyarados vermelho (J10): a chuva do mapa (RageRain), as pedras, tocos e caixas da Rocket que servem de
## abrigo, os pinheiros afogados e barcos em volta do disco e as peças rasteiras da margem. Sprites no mundo, na ordem de
## profundidade; quem passa atrás aparece através. A colisão dos abrigos é a dos blocos da GymArena (estilo "hidden"), do tamanho
## do pé desenhado aqui. Nada disso é regra: quem manda é arena_rage.gd.

const COVER := preload("res://assets/arena/rage/cover.png") ## tools/paint_rage_arena.py
const COVER_CELL := Vector2(56, 72)
const COVER_FOOT := Vector2(28, 64)
const COVER_TOP: Array[float] = [84.0, 100.0, 76.0, 92.0] ## px de mundo do pé ao alto
const RIM := 20
const RIM_R := 842.0

var rain: RageRain
var _arena: GymArena
var _mech: Node
var _tall: Array[Sprite2D] = []
var _tall_top := PackedFloat32Array()
var _flat: Node2D
var _low := PackedVector2Array()
var _low_k := PackedInt32Array()


func setup(mech: Node, arena: GymArena) -> void:
	_mech = mech
	_arena = arena
	name = "RageArenaArt"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rain = RageRain.new()
	rain.name = "Rain"
	add_child(rain)
	var n := 0
	for b in arena.blocks:
		var rect: Rect2i = b.tiles
		var at := Vector2(rect.position) * GymArena.TILE + Vector2(rect.size.x * GymArena.TILE * 0.5, rect.size.y * GymArena.TILE)
		_stand(COVER, Rect2(Vector2((n % 4) * COVER_CELL.x, 0), COVER_CELL), COVER_FOOT, at, COVER_TOP[n % 4])
		n += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 2710
	for i in RIM:
		var a := TAU * (float(i) + 0.5 + (rng.randf() - 0.5) * 0.5) / float(RIM)
		var d := Vector2.from_angle(a)
		var k: int = [RageArt.Piece.PINE, RageArt.Piece.PINE_B, RageArt.Piece.PINE, RageArt.Piece.BOAT, RageArt.Piece.PINE, RageArt.Piece.RUIN, RageArt.Piece.PINE_B][i % 7]
		if d.y > 0.35: # ao sul só o que é baixo, para não tapar quem luta na beira
			k = [RageArt.Piece.BOAT, RageArt.Piece.CRATE, RageArt.Piece.ROCKS][i % 3]
		var src := RageArt.region(k)
		_stand(RageArt.ART, src, Vector2(48, 58), arena.center + d * (RIM_R + rng.randf() * 34.0 + (24.0 if d.y > 0.35 else 0.0)), 110.0)
	_flat = Node2D.new()
	_flat.name = "Flat"
	_flat.z_as_relative = false
	_flat.z_index = -3
	_flat.draw.connect(_draw_flat)
	add_child(_flat)
	for i in 26:
		var p := Vector2.from_angle(rng.randf() * TAU) * (rng.randf_range(60.0, 190.0) if i % 4 == 0 else rng.randf_range(625.0, 730.0))
		if ArenaGrid.blocks(arena.center + p, 40.0):
			continue
		_low.append(p)
		_low_k.append([RageArt.Piece.REEDS, RageArt.Piece.SHELLS, RageArt.Piece.DRIFT, RageArt.Piece.REEDS, RageArt.Piece.NET, RageArt.Piece.PLANKS, RageArt.Piece.CABLE][i % 7])
	_dress.call_deferred()


func _stand(tex: Texture2D, src: Rect2, foot: Vector2, at: Vector2, top: float) -> void:
	var s := Sprite2D.new()
	s.name = "RageProp%d" % _tall.size()
	s.texture = tex
	s.region_enabled = true
	s.region_rect = src
	s.centered = false
	s.offset = -foot
	s.scale = Vector2(2, 2)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = (at * 0.5).round() * 2.0
	_tall.append(s)
	_tall_top.append(top)


func _dress() -> void:
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	for s in _tall:
		if world != null and s.get_parent() == null:
			world.add_child(s)


func _exit_tree() -> void:
	for s in _tall:
		if is_instance_valid(s):
			s.queue_free()


func param(key: String, value: Variant) -> void:
	_arena.floor_material().set_shader_parameter(key, value)


## A fúria engrossa a chuva; a água da cheia seguinte vai mais alto (arena_rage.gd).
func set_rage(on: bool) -> void:
	rain.amount = 1.0 if on else 0.8


func _draw_flat() -> void:
	for i in _low.size():
		var src := RageArt.region(_low_k[i])
		_flat.draw_texture_rect_region(RageArt.ART, Rect2(((_arena.center + _low[i]) * 0.5).round() * 2.0 - _flat.global_position - Vector2(96, 116), src.size * 2.0), src)


## O jogador e o Gyarados atrás de uma peça aparecem através dela.
func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var boss: Vector2 = _mech.get("body_at")
	for i in _tall.size():
		var s := _tall[i]
		s.self_modulate.a = 0.45 if (player != null and _behind(player.global_position, s, _tall_top[i])) or _behind(boss, s, _tall_top[i]) else 1.0


func _behind(p: Vector2, s: Sprite2D, top: float) -> bool:
	var off := p - s.position
	return absf(off.x) < 48.0 and off.y < 2.0 and off.y > -top
