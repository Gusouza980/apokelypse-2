class_name WhirlArenaArt
extends Node2D

## O lugar da luta com o Lugia: o Leito do Guardião, no fundo do Poço da Tempestade (plano docs/plans/2026-12-24-johto.md, "J14 (entrada
## e arena)"). Filho da GymArena, criado pela mecânica (arena_whirl.gd), que segue dona das regras; o WhirlMoves segue dono dos golpes.
## Daqui sai tudo o que é lugar:
## - o piso (shaders/whirl_floor.gdshader; o disco pintado em índices por tools/paint_whirl_floor.py): o leito de areia de prata com as
##   três penas das aves gravadas, as lajes do templo em anéis, os canais que levam do leito aos quatro redemoinhos e a rocha lavada da
##   beira; em volta, a parede de água do poço;
## - as colunas que servem de abrigo e a roda de peças na beira, com o atlas do mapa (WhirlArt): sprites no mundo, na ordem de
##   profundidade; quem passa atrás aparece através. A colisão dos abrigos é a dos blocos da GymArena (estilo "hidden");
## - o que anda no chão (um `_draw`, z -3): as peças rasteiras e a sombra do cardume que passa lá em cima;
## - o ar (um `_draw`, z 5): as bolhas que sobem, as medusas acesas junto da parede e, na fase final, a chuva que desce pelo poço;
## - as penas gravadas: a apanhada no mapa fica acesa em pontilhado; a que está na água de um redemoinho pulsa;
## - a fase final (`set_rage`, em seis degraus): a luz de cima apaga, as medusas apagam, o chão esfria, chove, os canais correm acesos
##   e a parede de água passa a rodar: a arena vira o olho de um quinto redemoinho.
## A entrada (intro_whirl.gd) manda no ar e nos uniforms entre `stage` e `settle`. Nada aqui tem colisão nem lê entrada. Em passos.

const FLOOR := preload("res://assets/arena/whirl/floor.png")
const JELLY := preload("res://assets/maps/whirl_jelly.png") ## 3 quadros de 20 × 28
const SLAB: Array[String] = ["191a34", "282c4e", "3a4268", "505a84", "6d78a0", "939dbd"]
const SAND: Array[String] = ["2a3150", "3d4769", "546083", "6f7c9d", "8e9ab5", "b0bbcc"]
const RIM := 20
const FOOT := Vector2(48, 58)
const BUBBLES := 44
const DROPS := 80
const SHOAL := 11
const JELLIES := 9
const BOX := Vector2(1408, 832) ## caixa das bolhas e da chuva, em volta da câmera
const RAIN_V := Vector2(-150, 900)
const STEPS := 12.0
const FURY_S := 1.6
const BUBBLE := Color("9fd8e0")
const GLINT := Color("eefcff")
const RAIN := Color(0.60, 0.72, 0.86, 0.6)
const SHADE := Color(0.02, 0.03, 0.09, 0.30)

var staged := false ## a entrada manda no ar e nos uniforms
var lift := 1.0 ## as bolhas: 1 sobem, 0 paradas, -1 descem
var jellies := 1.0 ## quantas medusas da beira estão acesas (0 a 1)
var fury := 0.0

var _arena: GymArena
var _mech: Node
var _mat: ShaderMaterial
var _tall: Array[Sprite2D] = []
var _tall_top := PackedFloat32Array()
var _flat: Node2D
var _air: Node2D
var _low := PackedVector2Array()
var _low_k := PackedInt32Array()
var _seed := PackedVector2Array()
var _jelly := PackedVector2Array()
var _rise := 0.0
var _fall := Vector2.ZERO
var _clock := 0.0
var _beat := -1
var _fury_goal := 0.0
var _fury_sent := -1.0
var _plume := Vector3(-1, -1, -1)


func setup(mech: Node, arena: GymArena) -> void:
	_mech = mech
	_arena = arena
	name = "WhirlArenaArt"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = arena.floor_material()
	_mat.set_shader_parameter("floor_tex", FLOOR)
	_mat.set_shader_parameter("slab", _ramp(SLAB))
	_mat.set_shader_parameter("sand", _ramp(SAND))
	var n := 0
	for b in arena.blocks:
		var rect: Rect2i = b.tiles
		var at := Vector2(rect.position) * GymArena.TILE + Vector2(rect.size.x * GymArena.TILE * 0.5, rect.size.y * GymArena.TILE - 6.0)
		_stand(WhirlArt.Piece.COLUMN if n % 3 != 2 else WhirlArt.Piece.STALAG, at, 112.0)
		n += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 1410
	# A roda da beira, com o pé na rocha: ao norte o que é alto, contra a parede de água; ao sul só o que é baixo.
	const NORTH: Array[int] = [WhirlArt.Piece.COLUMN, WhirlArt.Piece.LAMP, WhirlArt.Piece.RIBS, WhirlArt.Piece.STALAG, WhirlArt.Piece.GUARD, WhirlArt.Piece.KELP, WhirlArt.Piece.ARCH]
	const SOUTH: Array[int] = [WhirlArt.Piece.ROCKS, WhirlArt.Piece.CLAM_B, WhirlArt.Piece.SPONGE, WhirlArt.Piece.SPINE, WhirlArt.Piece.STUMP]
	for i in RIM:
		var d := Vector2.from_angle(TAU * (float(i) + 0.5 + (rng.randf() - 0.5) * 0.4) / float(RIM))
		var south := d.y > 0.3
		_stand(SOUTH[i % SOUTH.size()] if south else NORTH[i % NORTH.size()], arena.center + d * (arena.radius - 14.0 + rng.randf() * 12.0 + (18.0 if south else 0.0)), 110.0)
	_flat = _layer("Flat", -3, _draw_flat)
	_air = _layer("Air", 5, _draw_air)
	const LOWS: Array[int] = [WhirlArt.Piece.SHELLS, WhirlArt.Piece.WEED, WhirlArt.Piece.BONES, WhirlArt.Piece.ANEMONE, WhirlArt.Piece.WEED, WhirlArt.Piece.SHELLS]
	for i in 16: # só na rocha da beira: as lajes e o leito ficam limpos
		var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(660.0, 770.0)
		if not ArenaGrid.blocks(arena.center + p, 40.0):
			_low.append(p)
			_low_k.append(LOWS[i % LOWS.size()])
	for i in maxi(BUBBLES, DROPS):
		_seed.append(Vector2(rng.randf() * BOX.x, rng.randf() * BOX.y))
	for i in JELLIES: # do lado de dentro da parede, de leste a oeste pelo norte
		_jelly.append(Vector2.from_angle(-PI * (0.08 + 0.84 * (float(i) + rng.randf() * 0.6) / float(JELLIES))) * (arena.radius - rng.randf_range(40.0, 150.0)))
	settle()
	_dress.call_deferred()


func _layer(node_name: String, z: int, draw_fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.z_index = z
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw.connect(draw_fn)
	add_child(n)
	return n


func _stand(piece: int, at: Vector2, top: float) -> void:
	var s := Sprite2D.new()
	s.name = "WhirlProp%d" % _tall.size()
	s.texture = WhirlArt.ART
	s.region_enabled = true
	s.region_rect = WhirlArt.region(piece)
	s.centered = false
	s.offset = -FOOT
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


static func _ramp(list: Array[String]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for hex in list:
		var c := Color(hex)
		out.append(Vector3(c.r, c.g, c.b))
	return out


func param(key: String, value: Variant) -> void:
	_mat.set_shader_parameter(key, value)


## O estado de antes da entrada: o poço calmo, as penas apagadas.
func stage() -> void:
	staged = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	lift = 1.0
	jellies = 1.0
	param("light", 1.0)
	param("lamps", 1.0)
	param("plume", Vector3.ZERO)
	param("song", Vector4.ZERO)
	param("bulge", 0.0)


## O estado da luta, de uma vez (fim da entrada, pulo, ou arena sem entrada).
func settle() -> void:
	staged = false
	process_mode = Node.PROCESS_MODE_INHERIT
	lift = 1.0
	jellies = 1.0
	_fury_sent = -1.0
	_plume = Vector3(-1, -1, -1)
	param("song", Vector4.ZERO)
	param("bulge", 0.0)
	_send()


## Fase final: a tempestade desce ao fundo do mar (em degraus).
func set_rage(on: bool) -> void:
	_fury_goal = 1.0 if on else 0.0


func _process(delta: float) -> void:
	_clock += delta
	_rise += delta * lift * (1.0 - fury)
	_fall += RAIN_V * delta
	fury = move_toward(fury, _fury_goal, delta / FURY_S)
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	if not staged:
		_send()
	_flat.queue_redraw()
	_air.queue_redraw()
	_see_through()


## Manda ao piso o que a luta mudou: a fase final e as penas.
func _send() -> void:
	var sent := floorf(fury * 6.0) / 6.0
	if sent != _fury_sent:
		_fury_sent = sent
		param("fury", sent)
		param("light", 1.0 if sent < 0.5 else 0.0)
		param("lamps", 1.0 - sent)
	var now := Vector3.ZERO
	var live := int(_mech.get("feather")) if _mech != null else -1
	for k in 3:
		now[k] = (1.0 if _beat % 8 < 5 else 0.6) if k == live else (0.38 if WhirlTide.feathers.has(k) else 0.0)
	if now != _plume:
		_plume = now
		param("plume", now)


func _eye() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position() if cam != null else _arena.center


## O jogador e o Lugia atrás de uma peça aparecem através dela.
func _see_through() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var boss: Vector2 = _mech.get("body_at")
	for i in _tall.size():
		var s := _tall[i]
		s.self_modulate.a = 0.45 if (player != null and _behind(player.global_position, s, _tall_top[i])) or _behind(boss, s, _tall_top[i]) else 1.0


func _behind(p: Vector2, s: Sprite2D, top: float) -> bool:
	var off := p - s.position
	return absf(off.x) < 48.0 and off.y < 2.0 and off.y > -top


# ---------------------------------------------------------------- no chão

func _draw_flat() -> void:
	var o := _flat.global_position
	for i in _low.size():
		var src := WhirlArt.region(_low_k[i])
		_flat.draw_texture_rect_region(WhirlArt.ART, Rect2(((_arena.center + _low[i]) * 0.5).round() * 2.0 - FOOT * 2.0 - o, src.size * 2.0), src)
	if fury > 0.4 or (staged and jellies < 0.5):
		return
	# A sombra do cardume que passa lá em cima: dá a volta no disco, devagar.
	var a := _clock * 0.07
	var mid := _arena.center + Vector2.from_angle(a) * Vector2(430.0, 300.0)
	var d := Vector2.from_angle(a + PI * 0.5)
	var n := Vector2(-d.y, d.x)
	for i in SHOAL:
		var off := d * (float(i % 4) * 46.0 - 70.0 + float(i / 4) * 17.0) + n * (float(i / 4) * 34.0 - 34.0 + sin(_clock * 1.3 + float(i)) * 6.0)
		var p := ((mid + off) * 0.5).round() * 2.0 - o
		if (mid + off).distance_squared_to(_arena.center) > pow(_arena.radius - 40.0, 2.0):
			continue
		var wide := absf(d.x) > absf(d.y)
		_flat.draw_rect(Rect2(p - (Vector2(8, 2) if wide else Vector2(2, 8)), Vector2(16, 4) if wide else Vector2(4, 16)), SHADE)
		_flat.draw_rect(Rect2(p - (Vector2(4, 4) if wide else Vector2(4, 4)), Vector2(8, 8)), SHADE)


# ---------------------------------------------------------------- no ar

func _draw_air() -> void:
	var eye := _eye()
	var o := _air.global_position
	var corner := eye - BOX * 0.5
	var step := _beat
	# Medusas junto da parede: acesas uma a uma, ou só o vulto.
	for i in _jelly.size():
		var p := _arena.center + _jelly[i] + Vector2(sin(_clock * 0.23 + float(i) * 1.7) * 34.0, cos(_clock * 0.31 + float(i) * 2.3) * 20.0 - 70.0)
		if absf(p.x - eye.x) > 700.0 or absf(p.y - eye.y) > 420.0:
			continue
		var lit := float(i) + 0.5 < jellies * (1.0 - fury) * float(JELLIES)
		var f := (step / 4 + i) % 4
		_air.draw_texture_rect_region(JELLY, Rect2((p * 0.5).round() * 2.0 - Vector2(20, 28) - o, Vector2(40, 56)), Rect2((f if f < 3 else 1) * 20, 0, 20, 28),
			Color(1, 1, 1, 0.8) if lit else Color(0.16, 0.22, 0.38, 0.7))
	# Bolhas: sobem em passos, param ou descem (a entrada).
	var n := int(float(BUBBLES) * (1.0 - fury))
	for i in n:
		var base := _seed[i] + Vector2(roundf(sin(_rise * 1.1 + float(i)) * 2.0) * 2.0, -_rise * (34.0 + float(i % 5) * 11.0))
		var p := ((corner + (base - corner).posmodv(BOX)) * 0.5).round() * 2.0 - o
		if i % 3 == 0:
			_air.draw_rect(Rect2(p, Vector2(6, 6)), Color(BUBBLE, 0.55))
			_air.draw_rect(Rect2(p + Vector2(0, 0), Vector2(2, 2)), GLINT)
		else:
			_air.draw_rect(Rect2(p, Vector2(2, 2)), Color(BUBBLE, 0.7))
	# A chuva da fase final: desce pelo poço, inclinada.
	var m := int(float(DROPS) * fury)
	for i in m:
		var p := ((corner + (_seed[i] + _fall - corner).posmodv(BOX)) * 0.5).round() * 2.0 - o
		var k := 0.0
		while k < 14.0:
			_air.draw_rect(Rect2(p + Vector2(roundf(k * RAIN_V.x / RAIN_V.y * 0.5) * 2.0, k), Vector2(2, 4)), RAIN)
			k += 4.0
