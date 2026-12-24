class_name VioletArenaArt
extends VioletFlags

## O que se mexe na arena do Falkner (J2), filho da GymArena e criado pela mecânica (arena_violet.gd), de quem só lê o estado: as
## birutas e bandeirolas do lado de fora do parapeito, as penas nas correntes, a mira de quem está no Voo Alto e a sombra dele.
## As peças ficam fora do piso onde se anda: nada aqui tem colisão.

const OUT := 40.0 ## px do parapeito até o pé das peças

var mech: Node
var _arena: GymArena


func begin(mechanic: Node, a: GymArena, near: float, far: float, half: float) -> void:
	mech = mechanic
	_arena = a
	name = "VioletArenaArt"
	z_as_relative = false
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := a.floor_material()
	mat.set_shader_parameter("art", preload("res://assets/arena/violet/crest.png"))
	mat.set_shader_parameter("aerie_void", Vector3(near, far, half) * 0.5)
	for k in 8: # uma biruta de cada lado da ponta de cada corrente
		var ang := (k / 2) * PI * 0.5 + (0.24 if k % 2 == 1 else -0.24)
		var at := _put(VioletArt.Piece.SOCK, ang)
		_socks.append(Vector3(at.x, at.y, VioletLayout.H if (k / 2) % 2 == 0 else VioletLayout.V))
	for k in 4:
		_pairs.append(Vector2i(k * 2, k * 2 + 1))
	for k in 4: # nas diagonais: as aves de ouro ao norte; ao sul, só canteiro baixo, que não tapa quem anda
		_put(VioletArt.Piece.STATUE if k >= 2 else VioletArt.Piece.FLOWERS, PI * 0.25 + k * PI * 0.5)
	for k in 8:
		_put([VioletArt.Piece.BONSAI, VioletArt.Piece.CHIMES][k % 2] if k >= 4 else VioletArt.Piece.CUSHION, (k + 0.5) * PI * 0.25 + (0.07 if k % 2 == 0 else -0.07))


func _put(piece: int, ang: float) -> Vector2:
	var s := Sprite2D.new()
	s.texture = VioletArt.ART
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_enabled = true
	s.region_rect = VioletArt.region(piece)
	s.centered = false
	s.offset = -Vector2(48, 58)
	s.scale = Vector2(2, 2)
	s.position = ((_arena.center + Vector2.from_angle(ang) * (_arena.radius + OUT) + Vector2(0, 10)) * 0.5).round() * 2.0
	s.z_as_relative = false
	s.z_index = 2 if sin(ang) > 0.3 else -2 # quem anda fica sempre ao norte das do sul
	add_child(s)
	return s.position


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or mech == null:
		return
	var p := player.global_position
	var t := Time.get_ticks_msec() * 0.001
	for pair in _pairs:
		var a := _socks[pair.x]
		var b := _socks[pair.y]
		_string(Vector2(a.x, a.y - VioletArt.SOCK_TOP), Vector2(b.x, b.y - VioletArt.SOCK_TOP), float(mech.call("sense", int(a.z))), int(a.z), t)
	for s in _socks:
		_sock(Vector2(s.x, s.y - VioletArt.SOCK_TOP), float(mech.call("sense", int(s.z))), int(s.z), t)
	for l in 2:
		var g := float(mech.call("gust", l))
		if absf(g) > 0.2:
			_feathers((mech.get("rects") as Array[Rect2])[l], l, g, float(mech.call("run_px", l)), p, l)
	_draw_high(t)


## Voo Alto: a sombra dele no vão e, em volta, quatro divisas que apontam para o alvo do voo.
func _draw_high(t: float) -> void:
	var high := int(mech.get("high"))
	if high != 1 and high != 2:
		return
	var at: Vector2 = mech.get("_high_at")
	var beat := int(t * 6.0) % 3
	for k in 4:
		var d := Vector2.from_angle(k * PI * 0.5 + PI * 0.25)
		SproutMarks.chevron(self, ((at - d * (92.0 - beat * 8.0)) * 0.5).round() * 2.0, d, beat == 2)
