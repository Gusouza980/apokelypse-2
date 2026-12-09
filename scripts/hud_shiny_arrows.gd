extends HudPiece

## Seta de brilhante fora da tela (plano 2026-12-08-melhorias-treinador, T2; web ui/hud.js 670-700): para cada inimigo
## do grupo "shiny" fora da tela, uma seta azul pulsante na borda aponta para ele, com a estrela de brilhante no meio.
## Com o Olho de águia (Upgrades.run_eye > 0) a seta cresce (margem 42, escala 1,25, ícone 30) e mostra a distância
## em metros (32 px de mundo = 1 m), como no web.
##
## Custo: sem brilhante na árvore, `tick` só pergunta `has_group` e sai (nada desenhado). Com brilhante, a lista do grupo
## (poucos nós: ShinyWild.spawn) é relida só quando a contagem muda ou a cada REFRESH s; as posições vão para arrays
## pré-alocados e o texto da distância só é formatado quando o número muda.
##
## Fica na camada da HUD (CanvasLayer 1): o diálogo de subida de nível (20), o fim de run (30) e a pausa (55) ficam por cima.

const GROUP := &"shiny"
const COLOR := Color("9ae6ff")
const INK := Color(0.04, 0.06, 0.1, 0.85) ## contorno da seta, para ler sobre a grama clara e o chão escuro
const MAX_ARROWS := 8 ## mais que os brilhantes que cabem numa run; os demais não ganham seta
const REFRESH := 0.5 ## s entre releituras do grupo com a mesma contagem
## Números do web (hud.js): margem da borda, folga de cima (cartão e relógio) e de baixo (dock), escala e ícone.
const MARGIN := 34.0
const MARGIN_EYE := 42.0
const TOP_ROOM := 60.0
const BOTTOM_ROOM := 70.0
const SCALE_EYE := 1.25
const ICON := 24.0
const ICON_EYE := 30.0
## Ponta e abas da seta (px, escala 1) e o ângulo das abas (rad), do moveTo/lineTo do web.
const TIP := 24.0
const WING := 12.0
const WING_ANGLE := 2.5
## Pulso: alpha 0,6 + 0,4·sin(t / 160 ms).
const PULSE_MS := 160.0
const METRE := 32.0
const DIST_FONT := 12

## Grupo dos alvos. A seta dos elites (hud_elite_arrows.gd, plano 2026-12-08-elites E3) herda esta peça e troca o grupo,
## a cor e o ícone de cada seta (`_color_of`, `_icon_of`).
var group: StringName = GROUP
var _nodes: Array[Node] = []
var _seen_count := -1
var _since := 0.0
var _count := 0 ## setas a desenhar neste quadro
var _at := PackedVector2Array()
var _ang := PackedFloat32Array()
var _metres := PackedInt32Array()
var _tints := PackedColorArray()
var _icons: Array[Texture2D] = []
var _dist_text := PackedStringArray()
var _tri := PackedVector2Array()
var _ring := PackedVector2Array() ## o triângulo fechado (4 pontos), para o contorno
var _eye := false
var _alpha := 1.0
var _icon: Texture2D
var _up: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_at.resize(MAX_ARROWS)
	_ang.resize(MAX_ARROWS)
	_metres.resize(MAX_ARROWS)
	_metres.fill(-1)
	_tints.resize(MAX_ARROWS)
	_icons.resize(MAX_ARROWS)
	_dist_text.resize(MAX_ARROWS)
	_tri.resize(3)
	_ring.resize(4)
	_icon = UiIcons.stat_icon("shiny_star")
	_up = get_node_or_null("/root/Upgrades")


func tick(delta: float) -> void:
	var tree := get_tree()
	if not tree.has_group(group):
		if _count > 0 or _seen_count != 0:
			_count = 0
			_seen_count = 0
			_nodes.clear()
			queue_redraw()
		return
	_since += delta
	var n := tree.get_node_count_in_group(group)
	if n != _seen_count or _since >= REFRESH:
		_seen_count = n
		_since = 0.0
		_nodes = tree.get_nodes_in_group(group)
	_eye = _up != null and int(_up.get("run_eye")) > 0
	var before := _count
	# Coordenadas das peças: com a HUD menor (plano 2026-12-08-tamanho-da-hud) a raiz é escalada, então a vista do
	# mundo passa pela inversa dela e a "tela" é o tamanho virtual.
	var view := get_viewport().get_canvas_transform()
	if hud != null and hud.has_method("screen_to_view"):
		view = (hud.call("screen_to_view") as Transform2D) * view
	_count = compute(view, view_size())
	_alpha = 0.6 + 0.4 * sin(float(Time.get_ticks_msec()) / PULSE_MS)
	if _count > 0 or before > 0:
		queue_redraw()


## Enche _at/_ang (e a distância, com o Olho) com os brilhantes fora da tela; devolve quantos. Separado do tick para
## o check calcular a posição sem tela.
func compute(view: Transform2D, screen: Vector2) -> int:
	var m := MARGIN_EYE if _eye else MARGIN
	var me := hud.player as Node2D if hud != null else null
	var count := 0
	for node in _nodes:
		if count >= MAX_ARROWS:
			break
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var foe := node as Node2D
		if foe == null:
			continue
		var s := view * foe.global_position
		if s.x > 0.0 and s.x < screen.x and s.y > 0.0 and s.y < screen.y:
			continue
		var e := Vector2(clampf(s.x, m, screen.x - m), clampf(s.y, m + TOP_ROOM, screen.y - m - BOTTOM_ROOM))
		_at[count] = e
		_ang[count] = (s - e).angle()
		_tints[count] = _color_of(foe)
		_icons[count] = _icon_of(foe)
		if _eye and me != null:
			var metres := roundi(me.global_position.distance_to(foe.global_position) / METRE)
			if metres != _metres[count]:
				_metres[count] = metres
				_dist_text[count] = "%d m" % metres
		count += 1
	return count


## Quantas setas há agora e onde está a de índice `i` (para checks).
func arrow_count() -> int:
	return _count


func arrow_at(i: int) -> Vector2:
	return _at[i]


## Escala e tamanho do ícone que a seta usa agora (1 e 24, ou 1,25 e 30 com o Olho de águia).
func arrow_scale() -> float:
	return SCALE_EYE if _eye else 1.0


func icon_size() -> float:
	return ICON_EYE if _eye else ICON


func _draw() -> void:
	if _count == 0:
		return
	var k := arrow_scale()
	var ic := icon_size()
	var ink := Color(INK, INK.a * _alpha)
	for i in _count:
		var tint := Color(_tints[i], _alpha)
		var e := _at[i]
		var a := _ang[i]
		_tri[0] = e + Vector2.from_angle(a) * TIP * k
		_tri[1] = e + Vector2.from_angle(a + WING_ANGLE) * WING * k
		_tri[2] = e + Vector2.from_angle(a - WING_ANGLE) * WING * k
		# Halo claro atrás da seta: lê de longe sobre qualquer chão, pulsando junto.
		draw_circle(e, ic * 0.8, Color(_tints[i], 0.22 * _alpha))
		for j in 3:
			_ring[j] = _tri[j]
		_ring[3] = _tri[0]
		draw_polyline(_ring, ink, 3.0 * k)
		draw_colored_polygon(_tri, tint)
		draw_texture_rect(_icons[i], Rect2(e - Vector2(ic, ic) * 0.5, Vector2(ic, ic)), false)
		if _eye:
			var c := cos(a)
			var align := HORIZONTAL_ALIGNMENT_RIGHT if c > 0.3 else (HORIZONTAL_ALIGNMENT_LEFT if c < -0.3 else HORIZONTAL_ALIGNMENT_CENTER)
			var w := 60.0
			var lx := e.x - c * 28.0
			var x0 := lx - w if align == HORIZONTAL_ALIGNMENT_RIGHT else (lx if align == HORIZONTAL_ALIGNMENT_LEFT else lx - w * 0.5)
			var at := Vector2(x0, e.y - sin(a) * 24.0 + 4.0)
			draw_string_outline(UiStyle.bold, at, _dist_text[i], align, w, DIST_FONT, 6, Color(0, 0, 0, 0.8))
			draw_string(UiStyle.bold, at, _dist_text[i], align, w, DIST_FONT, _tints[i])


## Cor da seta do alvo `_node` (a dos brilhantes é sempre o azul-claro).
func _color_of(_node: Node2D) -> Color:
	return COLOR


## Ícone no meio da seta do alvo `_node`.
func _icon_of(_node: Node2D) -> Texture2D:
	return _icon
