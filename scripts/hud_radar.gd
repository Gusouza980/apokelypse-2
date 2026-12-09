extends HudPiece

## Radar do Mapa do tesouro (plano 2026-12-08-baus-e-mapa-do-tesouro, B5; web ui/hud.js 343-346 e 705-760). Só existe
## com Upgrades.run_map_range > 0 (sem a melhoria a peça fica escondida e o tick sai na primeira linha).
## Círculo de raio radar_radius(h) no canto de cima à esquerda, abaixo do cartão do parceiro (os cartões dos
## companheiros descem para baixo dele: hud_allies.gd). Camadas, de baixo para cima:
## - Map: TextureRect com o mapa em volta do jogador (1 px por tile: chão, muro, líquido e árvore como ponto escuro).
##   Mapa infinito (plano 2026-12-08-mapa-infinito): a textura é uma janela toroidal de N × N pedaços (N cobre o
##   alcance com folga), refeita por pedaço a partir do WorldGen quando o jogador anda (orçamento STREAM_USEC por
##   quadro; o pedaço ainda não pintado sai na cor de fora). O shader radar_map.gdshader recorta [jogador ± alcance]
##   num círculo, com o UV em módulo 1. Por quadro só mudam dois uniformes.
## - Marks: anel a 50% (rgba(255,210,63,.18)) e os baús ainda fechados (ícone 12 px, pequeno e com cadeado diferentes);
##   o baú fora do alcance fica preso na borda (inset 12), como no web.
## - Dots: inimigos como pontos vermelhos #ff3b3b (raio 2,4; chefes, lendários e o final 4) num MultiMesh: a horda é lida
##   direto dos arrays do HordeSystem (pos, flags), os nós dos grupos "enemy"/"boss" de uma lista relida só quando a
##   contagem muda. Só quem está dentro do alcance aparece; teto MAX_DOTS. O buffer é pré-alocado e enviado de uma vez.
## - Top: o jogador (branco, raio 3,5) com a linha da mira (charmander.gd `aim`) e a borda (rgba(255,210,63,.55)).
## Fica na camada da HUD (CanvasLayer 1): subida de nível e pausa ficam por cima.

const Horde := preload("res://scripts/horde_system.gd")
const MAP_SHADER := preload("res://shaders/radar_map.gdshader")
const TOP := 112.0 ## y do topo: abaixo do cartão do parceiro (10 + 92 + 10)
const LEFT := 10.0
const GAP := 10.0 ## entre o radar e os cartões dos companheiros
const MAX_DOTS := 1200
const DOT_R := 2.4
const BOSS_R := 4.0
const CHEST_ICON := 12.0
const CHEST_INSET := 12.0
const FOE_INSET := 8.0
const PLAYER_R := 3.5
const AIM_LEN := 10.0
const REFRESH := 0.5 ## s entre releituras das listas de nós com a mesma contagem
const RED := Color("ff3b3b")
const RING := Color(1.0, 210.0 / 255.0, 63.0 / 255.0, 0.55)
const RING_SOFT := Color(1.0, 210.0 / 255.0, 63.0 / 255.0, 0.18)
const ME := Color("eaf2ff")
const BACK := Color(0.02, 0.03, 0.02, 0.55)
## Cores do mapa (as do terrain.gdshader e do tree_painter.gd, para combinar com o bioma).
const C_FLOOR := Color(0.243, 0.478, 0.224)
const C_START := Color(0.420, 0.337, 0.220) ## o claro do início (terra)
const C_WALL := Color(0.365, 0.431, 0.286)
const C_WALL_EDGE := Color(0.149, 0.188, 0.122)
const C_LIQUID := Color(0.231, 0.498, 0.776)
const C_TREE := Color("143823")
const FLOATS := 8 ## Transform2D por instância

## Janela do terreno do radar (toroidal): pedaços por lado, canto atual, o pedaço de cada vaga e a fila a pintar.
const STREAM_USEC := 1500
const _NONE := 0x7FFFFFFF
var _rn := 0
var _rwin := Vector2i(_NONE, _NONE)
var _rcx := PackedInt32Array()
var _rcy := PackedInt32Array()
var _rqueue := PackedInt32Array()
var _rbytes := PackedByteArray()
var _rimg: Image
var _rtex: ImageTexture
var _rdirty := false

var _up: Node
var _range := 0.0
var _rad := 0.0
var _seen_h := -1.0
var _map: TextureRect
var _mat: ShaderMaterial
var _marks: Control
var _top: Control
var _dots: MultiMeshInstance2D
var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _dot_at := PackedVector2Array()
var _dot_r := PackedFloat32Array()
var _dot_n := 0
var _horde: Node
var _foes: Array[Node] = []
var _foe_boss := PackedByteArray()
var _foe_seen := -1
var _chests: Array[Node] = []
var _chest_seen := -1
var _chest_at := PackedVector2Array()
var _chest_big := PackedByteArray()
var _chest_n := 0
var _since := 0.0
var _me := Vector2.ZERO
var _aim := 0.0
var _icon_small: Texture2D
var _icon_big: Texture2D


## Raio do radar para a altura `h` da tela (web radarRadius).
static func radar_radius(h: float) -> float:
	if h < 520.0:
		return clampf(roundf(h * 0.12), 38.0, 50.0)
	return clampf(roundf(h * 0.18), 64.0, 86.0)


## Onde o radar termina em y (para os cartões dos companheiros), ou 0 sem o Mapa do tesouro.
static func bottom_for(up: Node, h: float) -> float:
	if up == null or float(up.get("run_map_range")) <= 0.0:
		return 0.0
	return TOP + radar_radius(h) * 2.0 + GAP


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(LEFT, TOP)
	visible = false
	_up = get_node_or_null("/root/Upgrades")
	_icon_small = UiIcons.stat_icon("treasure_chest")
	_icon_big = UiIcons.stat_icon("chest_lock")
	_map = TextureRect.new()
	_map.name = "Map"
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = MAP_SHADER
	_map.material = _mat
	add_child(_map)
	_marks = _layer("Marks", _draw_marks)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm.mesh = quad
	_mm.instance_count = MAX_DOTS
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-4000, -4000, -1), Vector3(8000, 8000, 2))
	_dots = MultiMeshInstance2D.new()
	_dots.name = "Dots"
	_dots.multimesh = _mm
	_dots.texture = _dot_texture()
	_dots.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_dots.modulate = RED
	add_child(_dots)
	_top = _layer("Top", _draw_top)
	_buf.resize(MAX_DOTS * FLOATS)
	_dot_at.resize(MAX_DOTS)
	_dot_r.resize(MAX_DOTS)


func _layer(layer_name: String, painter: Callable) -> Control:
	var c := Control.new()
	c.name = layer_name
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.draw.connect(painter)
	add_child(c)
	return c


## Cor do tile no radar.
static func tile_color(tx: int, ty: int) -> Color:
	var kind := WorldGen.terrain(tx, ty)
	if kind == WorldGen.WALL:
		# Muro com a borda escura onde encosta no chão, para ler o contorno.
		return C_WALL_EDGE if WorldGen.terrain(tx, ty + 1) != WorldGen.WALL or WorldGen.terrain(tx, ty - 1) != WorldGen.WALL else C_WALL
	if kind == WorldGen.LIQUID:
		return C_LIQUID
	if WorldGen.is_tree(tx, ty):
		return C_TREE
	if tx * tx + ty * ty < 49:
		return C_START
	return C_FLOOR


## Pedaços por lado da janela do radar para o alcance `reach` (px): cobre o alcance com meio pedaço de folga.
static func window_chunks(reach: float) -> int:
	return ceili(2.0 * reach / float(WorldGen.CHUNK_PX)) + 2


## Ajusta a janela ao alcance e à posição e pinta os pedaços que faltam, até STREAM_USEC µs (`budget` < 0: tudo).
func stream_map(budget: int) -> void:
	var t0 := Time.get_ticks_usec()
	var n := window_chunks(_range)
	if n != _rn:
		_rn = n
		var side := n * WorldGen.CHUNK
		_rbytes.resize(side * side * 4)
		_rcx.resize(n * n)
		_rcy.resize(n * n)
		_rcx.fill(_NONE)
		_rcy.fill(_NONE)
		_rwin = Vector2i(_NONE, _NONE)
		_rimg = Image.create(side, side, false, Image.FORMAT_RGBA8)
		_rtex = ImageTexture.create_from_image(_rimg)
		_map.texture = _rtex
		for s in n * n:
			_blank(s)
		_rdirty = true
	var size := float(WorldGen.CHUNK_PX)
	var w := Vector2i(roundi(_me.x / size - n * 0.5), roundi(_me.y / size - n * 0.5))
	if w != _rwin:
		_rwin = w
		_rqueue.clear()
		var fc := WorldGen.chunk_of(_me)
		var order: Array[Vector2i] = []
		for s in n * n:
			var cx := w.x + posmod(s % n - w.x, n)
			var cy := w.y + posmod(s / n - w.y, n)
			if _rcx[s] == cx and _rcy[s] == cy:
				continue
			if _rcx[s] != _NONE:
				_blank(s)
				_rdirty = true
			_rcx[s] = cx
			_rcy[s] = cy
			order.append(Vector2i(maxi(absi(cx - fc.x), absi(cy - fc.y)), s))
		order.sort()
		for o in order:
			_rqueue.append(o.y)
	while not _rqueue.is_empty():
		var s := _rqueue[0]
		_rqueue.remove_at(0)
		_paint(s)
		_rdirty = true
		if budget >= 0 and Time.get_ticks_usec() - t0 >= budget:
			break
	if _rdirty:
		_rdirty = false
		var side := _rn * WorldGen.CHUNK
		_rimg.set_data(side, side, false, Image.FORMAT_RGBA8, _rbytes)
		_rtex.update(_rimg)


## Pedaços do radar ainda por pintar (checks).
func map_pending() -> int:
	return _rqueue.size()


func _paint(s: int) -> void:
	var side := _rn * WorldGen.CHUNK
	var tx0 := _rcx[s] * WorldGen.CHUNK
	var ty0 := _rcy[s] * WorldGen.CHUNK
	for j in WorldGen.CHUNK:
		var ty := ty0 + j
		var row := posmod(ty, side) * side
		for i in WorldGen.CHUNK:
			var tx := tx0 + i
			var col := tile_color(tx, ty)
			var o := (row + posmod(tx, side)) * 4
			_rbytes[o] = col.r8
			_rbytes[o + 1] = col.g8
			_rbytes[o + 2] = col.b8
			_rbytes[o + 3] = 255


## Vaga ainda sem pedaço: a cor de fora do mapa.
func _blank(s: int) -> void:
	var side := _rn * WorldGen.CHUNK
	var x0 := (s % _rn) * WorldGen.CHUNK
	var y0 := (s / _rn) * WorldGen.CHUNK
	for j in WorldGen.CHUNK:
		for i in WorldGen.CHUNK:
			var o := ((y0 + j) * side + x0 + i) * 4
			_rbytes[o] = C_WALL_EDGE.r8
			_rbytes[o + 1] = C_WALL_EDGE.g8
			_rbytes[o + 2] = C_WALL_EDGE.b8
			_rbytes[o + 3] = 255


func _dot_texture() -> ImageTexture:
	# Disco branco 16 × 16 com borda suave: o MultiMesh o escala ao diâmetro de cada ponto (filtro linear).
	var n := 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := float(n) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(c - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func tick(delta: float) -> void:
	_range = float(_up.get("run_map_range")) if _up != null else 0.0
	var me := hud.player as Node2D if hud != null else null
	var on := _range > 0.0 and me != null and is_instance_valid(me)
	if visible != on:
		visible = on
	if not on:
		return
	var h := view_size().y
	if h != _seen_h:
		_seen_h = h
		_layout(radar_radius(h))
	_me = me.global_position
	var aim: Variant = me.get("aim")
	_aim = float(aim) if aim != null else 0.0
	_since += delta
	var tree := get_tree()
	_refresh_lists(tree)
	update_view()


func _layout(r: float) -> void:
	_rad = r
	position = Vector2(LEFT, TOP)
	size = Vector2(r * 2.0, r * 2.0)
	for c: Control in [_map, _marks, _top]:
		c.position = Vector2.ZERO
		c.size = size
	queue_redraw()


## Relê as listas de nós (baús e inimigos que são nós) quando a contagem muda ou a cada REFRESH s.
func _refresh_lists(tree: SceneTree) -> void:
	var stale := _since >= REFRESH
	if stale:
		_since = 0.0
	var chests := tree.get_node_count_in_group(&"chest")
	if chests != _chest_seen or stale:
		_chest_seen = chests
		_chests = tree.get_nodes_in_group(&"chest")
		_chest_big.resize(_chests.size())
		_chest_at.resize(_chests.size())
	var foes := tree.get_node_count_in_group(&"enemy") + tree.get_node_count_in_group(&"boss")
	if foes != _foe_seen or stale:
		_foe_seen = foes
		_foes = tree.get_nodes_in_group(&"enemy")
		for b in tree.get_nodes_in_group(&"boss"):
			if not b.is_in_group(&"enemy"):
				_foes.append(b)
		_foe_boss.resize(_foes.size())
		for i in _foes.size():
			var f := _foes[i]
			_foe_boss[i] = 1 if f.is_in_group(&"boss") or f.is_in_group(&"legend") or f.is_in_group(&"finale") else 0
	if not is_instance_valid(_horde):
		_horde = tree.get_first_node_in_group(&"horde")


## Recalcula o recorte do mapa, os pontos e os baús para a posição atual (separado do tick para o check).
func update_view() -> void:
	stream_map(STREAM_USEC)
	# Janela toroidal: o shader tira o módulo 1 do UV.
	var span := float(_rn * WorldGen.CHUNK * WorldGen.TILE)
	_mat.set_shader_parameter(&"center_uv", Vector2(fposmod(_me.x, span), fposmod(_me.y, span)) / span)
	_mat.set_shader_parameter(&"span_uv", Vector2(_range * 2.0, _range * 2.0) / span)
	_fill_dots()
	_fill_chests()
	_marks.queue_redraw()
	_top.queue_redraw()


## Posição no radar (local à peça) de um ponto do mundo; fora do alcance fica preso na borda, `inset` px para dentro.
func blot(world: Vector2, inset: float) -> Vector2:
	var n := (world - _me) / _range
	var d := n.length()
	var k := 1.0 / d if d > 1.0 else 1.0
	return Vector2(_rad, _rad) + n * k * (_rad - inset)


func _fill_dots() -> void:
	var n := 0
	var r2 := _range * _range
	var k := (_rad - FOE_INSET) / _range
	var c := Vector2(_rad, _rad)
	var dead := Horde.FLAG_DEAD
	if _horde != null and not bool(_horde.get("stashed")):
		var hp: PackedVector2Array = _horde.pos
		var fl: PackedInt32Array = _horde.flags
		var count: int = _horde.count
		for i in count:
			if n >= MAX_DOTS:
				break
			if (fl[i] & dead) != 0:
				continue
			var d := hp[i] - _me
			if d.length_squared() > r2:
				continue
			_put(n, c + d * k, DOT_R)
			n += 1
	for i in _foes.size():
		if n >= MAX_DOTS:
			break
		var f := _foes[i] as Node2D
		if f == null or not is_instance_valid(f) or not f.is_inside_tree() or f.is_queued_for_deletion():
			continue
		var d := f.global_position - _me
		if d.length_squared() > r2:
			continue
		_put(n, c + d * k, BOSS_R if _foe_boss[i] == 1 else DOT_R)
		n += 1
	_dot_n = n
	_mm.visible_instance_count = n
	if n > 0:
		RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)


func _put(i: int, at: Vector2, r: float) -> void:
	_dot_at[i] = at
	_dot_r[i] = r
	var o := i * FLOATS
	var s := r * 2.0
	_buf[o] = s
	_buf[o + 1] = 0.0
	_buf[o + 2] = 0.0
	_buf[o + 3] = at.x
	_buf[o + 4] = 0.0
	_buf[o + 5] = s
	_buf[o + 6] = 0.0
	_buf[o + 7] = at.y


func _fill_chests() -> void:
	var n := 0
	for node in _chests:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var chest := node as Node2D
		if chest == null or bool(chest.get("opened")):
			continue
		_chest_at[n] = blot(chest.global_position, CHEST_INSET)
		_chest_big[n] = 1 if int(chest.get("kind")) == 1 else 0
		n += 1
	_chest_n = n


func _draw() -> void:
	if _rad <= 0.0:
		return
	# Fundo escuro semitransparente um pouco maior que o mapa: sombra da moldura.
	draw_circle(Vector2(_rad, _rad), _rad + 3.0, BACK)


func _draw_marks() -> void:
	var c := Vector2(_rad, _rad)
	_marks.draw_arc(c, _rad * 0.5, 0.0, TAU, 48, RING_SOFT, 1.0)
	for i in _chest_n:
		var tex := _icon_big if _chest_big[i] == 1 else _icon_small
		_marks.draw_texture_rect(tex, Rect2(_chest_at[i] - Vector2(CHEST_ICON, CHEST_ICON) * 0.5, Vector2(CHEST_ICON, CHEST_ICON)), false)


func _draw_top() -> void:
	var c := Vector2(_rad, _rad)
	_top.draw_line(c, c + Vector2.from_angle(_aim) * AIM_LEN, ME, 2.0)
	_top.draw_circle(c, PLAYER_R, ME)
	_top.draw_arc(c, _rad, 0.0, TAU, 64, RING, 2.0)


# --- Para os checks -------------------------------------------------------------------------------

func radius() -> float:
	return _rad


func dot_count() -> int:
	return _dot_n


func dot_at(i: int) -> Vector2:
	return _dot_at[i]


func dot_radius(i: int) -> float:
	return _dot_r[i]


func chest_count() -> int:
	return _chest_n


func chest_at(i: int) -> Vector2:
	return _chest_at[i]


func chest_is_big(i: int) -> bool:
	return _chest_big[i] == 1


## Põe o centro e o alcance à mão (check sem jogador andando).
func set_view(me: Vector2, map_range: float) -> void:
	_me = me
	_range = map_range
