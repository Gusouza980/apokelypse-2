class_name DexBody
extends Control

## Corpo da Pokédex em pixel art (plano pokedex-dispositivo, T1): uma metade do aparelho vermelho
## aberto, desenhada em código numa grade de PX px (sem imagem; escala sem borrar). A metade esquerda
## tem a lente azul, três luzes e a grade do alto-falante; a direita, parafusos e a fenda da tampa.
## As telas são os controles registrados em `screens`: o corpo desenha a moldura em volta da posição
## real de cada um, então o desenho segue o layout.
## Inspirado na ideia do aparelho do anime (corpo vermelho, lente, luzes, teclado); desenho próprio.

const PX := 2.0
const RED := Color("c8282c")
const RED_LITE := Color("e6484a")
const RED_DARK := Color("8e1a1e")
const INK := Color("3a0a0c")
const BEZEL := Color("e3e1dc")
const BEZEL_DARK := Color("a8a49b")
const LENS := Color("2f8fe8")
const LENS_DARK := Color("1b5fa8")
const LENS_LITE := Color("bfe6ff")
const LEDS: Array[Color] = [Color("ff4a4a"), Color("ffd23f"), Color("5fe08a")]

## 0 = metade esquerda (lente, luzes, alto-falante); 1 = metade direita (tampa).
var side := 0
## Controles que são telas: ganham moldura clara (esquerda) ou escura (direita).
var screens: Array[Control] = []
## Brilho das luzes (0..1), animado pela Pokédex ao trocar de Pokémon (T4).
var led_glow: Array[float] = [0.0, 0.0, 0.0]
## Brilho extra da lente (0..1), num pulso ao trocar de Pokémon (T4).
var lens_glow := 0.0
## Altura reservada no topo para a lente e as luzes (metade esquerda).
const HEAD := 76.0


## Registra um controle como tela: o corpo redesenha a moldura quando ele muda de lugar ou tamanho.
func watch(screen: Control) -> void:
	screens.append(screen)
	screen.item_rect_changed.connect(queue_redraw)
	screen.visibility_changed.connect(queue_redraw)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)


func _draw() -> void:
	# Antes do layout o tamanho é zero: o polígono dos cantos sairia degenerado.
	if size.x < 80.0 or size.y < 80.0:
		return
	var r := Rect2(Vector2.ZERO, size)
	_body(r)
	if side == 0:
		_lens(Vector2(52, 40), 26.0)
		for k in LEDS.size():
			_led(Vector2(104 + 24 * k, 26), LEDS[k], led_glow[k])
		# Faixa em degrau que separa a cabeça do corpo (o "recorte" do aparelho).
		var y := HEAD - 6.0
		draw_rect(Rect2(150, y, size.x - 166, PX * 2), RED_DARK)
		draw_rect(Rect2(150, y - PX * 2, size.x - 166, PX), RED_LITE)
		_speaker(Vector2(size.x - 92, size.y - 26))
	else:
		for at in [Vector2(14, 14), Vector2(size.x - 14, 14), Vector2(14, size.y - 14), Vector2(size.x - 14, size.y - 14)]:
			_screw(at)
	for s in screens:
		if s and s.is_visible_in_tree() and s.size.x > 30.0 and s.size.y > 30.0:
			_frame(Rect2(s.global_position - global_position, s.size))


## Corpo: contorno escuro, cantos em degrau, luz no alto e sombra embaixo; a borda do lado da
## dobradiça é reta.
func _body(r: Rect2) -> void:
	var cut := 10.0
	var outer := _stepped(r, cut)
	draw_colored_polygon(outer, INK)
	var inner := _stepped(r.grow(-PX * 2), cut - PX)
	draw_colored_polygon(inner, RED)
	draw_rect(Rect2(r.position.x + cut, r.position.y + PX * 2, r.size.x - cut * 2, PX * 2), RED_LITE)
	draw_rect(Rect2(r.position.x + cut, r.end.y - PX * 5, r.size.x - cut * 2, PX * 3), RED_DARK)
	# Dobradiça: juntas escuras na borda de dentro.
	var hinge_x := r.end.x - PX * 3 if side == 0 else r.position.x
	for k in 3:
		var y := r.position.y + r.size.y * (0.2 + 0.3 * float(k))
		draw_rect(Rect2(hinge_x, y, PX * 3, 44), INK)
		draw_rect(Rect2(hinge_x + (0.0 if side == 0 else PX), y + PX, PX * 2, 44 - PX * 2), RED_DARK)


## Polígono do retângulo com os quatro cantos cortados em escada de PX (pixel art).
func _stepped(r: Rect2, cut: float) -> PackedVector2Array:
	var L := r.position.x
	var T := r.position.y
	var R := r.end.x
	var B := r.end.y
	var p := PackedVector2Array()
	_stair(p, Vector2(R - cut, T), Vector2(R, T + cut))
	_stair(p, Vector2(R, B - cut), Vector2(R - cut, B))
	_stair(p, Vector2(L + cut, B), Vector2(L, B - cut))
	_stair(p, Vector2(L, T + cut), Vector2(L + cut, T))
	return p


## Acrescenta o ponto `a` e a escada de `a` até `b`: um passo em x, depois um em y.
func _stair(p: PackedVector2Array, a: Vector2, b: Vector2) -> void:
	p.append(a)
	var n := int(round(absf(b.x - a.x) / PX))
	var dx := signf(b.x - a.x) * PX
	var dy := signf(b.y - a.y) * PX
	var q := a
	for k in n:
		q.x += dx
		p.append(q)
		q.y += dy
		p.append(q)


func _lens(c: Vector2, rad: float) -> void:
	draw_circle(c, rad + 6.0, INK)
	draw_circle(c, rad + 4.0, BEZEL)
	draw_circle(c, rad, LENS_DARK)
	draw_circle(c + Vector2(-2, -2), rad - 4.0, LENS)
	draw_circle(c + Vector2(-rad * 0.35, -rad * 0.38), rad * 0.28, LENS_LITE)
	draw_circle(c + Vector2(rad * 0.3, rad * 0.32), rad * 0.12, Color(LENS_LITE, 0.6))
	if lens_glow > 0.01:
		draw_circle(c, rad + 10.0 * lens_glow, Color(LENS_LITE, 0.18 * lens_glow))
		draw_circle(c, rad - 2.0, Color(LENS_LITE, 0.35 * lens_glow))


func _led(c: Vector2, col: Color, glow: float) -> void:
	if glow > 0.01:
		draw_circle(c, 13.0, Color(col, 0.25 * glow))
	draw_circle(c, 8.0, INK)
	draw_circle(c, 6.0, col.darkened(0.45 * (1.0 - glow)))
	draw_circle(c + Vector2(-2, -2), 2.0, Color(1, 1, 1, 0.55 + 0.45 * glow))


func _speaker(at: Vector2) -> void:
	for k in 4:
		draw_rect(Rect2(at.x, at.y - k * 6, 64, PX * 2), INK)


func _screw(c: Vector2) -> void:
	draw_circle(c, 5.0, INK)
	draw_circle(c, 3.5, BEZEL_DARK)
	draw_line(c + Vector2(-2.5, 0), c + Vector2(2.5, 0), INK, PX)


## Moldura de uma tela: clara com o canto de baixo à esquerda chanfrado (metade esquerda) ou escura
## e fina (metade direita).
func _frame(r: Rect2) -> void:
	if side == 0:
		var outer := r.grow(12)
		var poly := PackedVector2Array([outer.position, Vector2(outer.end.x, outer.position.y), outer.end,
			Vector2(outer.position.x + 22, outer.end.y), Vector2(outer.position.x, outer.end.y - 22)])
		var edge := PackedVector2Array()
		for v in poly:
			edge.append(v)
		draw_colored_polygon(_grow_poly(poly, 2.0), INK)
		draw_colored_polygon(poly, BEZEL)
		draw_rect(Rect2(outer.position.x + 4, outer.end.y - 8, outer.size.x - 30, 4), BEZEL_DARK)
		draw_rect(r.grow(2), INK)
	else:
		draw_rect(r.grow(6), INK)
		draw_rect(r.grow(4), Color("2a2a2a"))
		draw_rect(r.grow(2), INK)


func _grow_poly(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := Geometry2D.offset_polygon(poly, d, Geometry2D.JOIN_MITER)
	return out[0] if not out.is_empty() else poly
