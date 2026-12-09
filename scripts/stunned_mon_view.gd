extends Node2D

## Visual do Pokémon atordoado no mapa (plano companheiros-captura, T3), em pixel art na grade de HudKit.PX:
## estrelinhas girando sobre a cabeça, seta verde pulsando acima, o anel do tempo que resta no chão (verde → amarelo
## → vermelho, piscando no fim), o sprite avermelhado com tremores de tontura e o aviso "Pokébola [C]" quando o
## jogador está perto. Peça única (poucos de cada vez): um _draw por atordoado, sem alocar por quadro.

const PX := HudKit.PX
## Estrelas: quantas, raio da órbita (px de mundo) e a velocidade do giro (rad/s).
const STARS := 3
const ORBIT := Vector2(14.0, 4.0)
const SPIN := 3.6
## Anel do tempo no chão: raios da elipse e quantos pontos ele tem.
const RING := Vector2(20.0, 8.0)
const RING_DOTS := 36
## Abaixo desta fração do tempo, o anel pisca.
const LOW := 0.2
## Tremor de tontura: a cada SHIVER_EVERY s, SHIVER_LEN s de sacudidas.
const SHIVER_EVERY := 1.4
const SHIVER_LEN := 0.3
const DIZZY_TINT := Color(1.0, 0.72, 0.72)

const ARROW := Color("7dffb0")
const ARROW_LO := Color("2f9e5f")
const STAR := Color("ffe27a")
const STAR_HI := Color("fff6c8")
const RING_OFF := Color(0.0, 0.0, 0.0, 0.55)

var _mon: StunnedMon
var _sprite: Sprite2D
var _head := 40.0
var _t := 0.0


func bind(mon: StunnedMon) -> void:
	add_to_group("field_marker") # some no fim da run (RunDirector.hide_for_end)
	_mon = mon
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for child in mon.get_children():
		if child is PmdSprite:
			_sprite = child
	if _sprite:
		# O PmdSprite põe os pés na origem: a cabeça fica perto do topo do quadro.
		_head = maxf(24.0, -_sprite.position.y * 0.92)


## Fim de run (RunDirector.hide_for_end): estrelas, seta, anel e aviso somem de vez.
func hide_for_end() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	if _mon == null or not _mon.visible:
		return
	_t += delta
	if _sprite:
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		_sprite.modulate = Color.WHITE.lerp(DIZZY_TINT, 0.55 + 0.45 * pulse)
		var ph := fmod(_t, SHIVER_EVERY)
		_sprite.offset.x = (0.5 if fmod(_t * 28.0, 2.0) < 1.0 else -0.5) if ph < SHIVER_LEN else 0.0
	queue_redraw()


func _draw() -> void:
	if _mon == null:
		return
	_draw_ring()
	_draw_stars(false)
	_draw_arrow()
	_draw_stars(true)
	if _mon.near:
		_draw_prompt()


## Anel do tempo no chão em volta dos pés: os pontos acesos são o tempo que resta.
func _draw_ring() -> void:
	var f := _mon.fraction()
	var col := HudKit.HP_GOOD if f > 0.5 else (HudKit.HP_MID if f > LOW else HudKit.HP_LOW)
	if f <= LOW and fmod(_t * 4.0, 1.0) < 0.35:
		col = Color.WHITE
	var lit := int(ceilf(f * float(RING_DOTS)))
	for i in RING_DOTS:
		# Começa em cima e anda no sentido horário, como um relógio.
		var a := -PI * 0.5 + TAU * float(i) / float(RING_DOTS)
		var p := _snap(Vector2(cos(a) * RING.x, sin(a) * RING.y))
		draw_rect(Rect2(p - Vector2(PX * 0.5, PX * 0.5), Vector2(PX * 2.0, PX * 2.0)), RING_OFF)
		if i < lit:
			draw_rect(Rect2(p, Vector2(PX, PX)), col)


## Estrelinhas da tontura: as de trás (`front` = false) antes da seta, as da frente depois.
func _draw_stars(front: bool) -> void:
	var top := -_head - 4.0
	for i in STARS:
		var a := _t * SPIN + TAU * float(i) / float(STARS)
		var in_front := sin(a) > 0.0
		if in_front != front:
			continue
		var p := _snap(Vector2(cos(a) * ORBIT.x, top + sin(a) * ORBIT.y))
		var c := STAR if in_front else STAR.darkened(0.35)
		# Cruz de 3 px de arte com o miolo claro; pisca de leve fora de fase.
		var big := fmod(_t * 3.0 + float(i) * 0.33, 1.0) < 0.5
		var arm := PX * (2.0 if big else 1.5)
		draw_rect(Rect2(p.x - arm, p.y, arm * 2.0 + PX, PX), c)
		draw_rect(Rect2(p.x, p.y - arm, PX, arm * 2.0 + PX), c)
		draw_rect(Rect2(p, Vector2(PX, PX)), STAR_HI if in_front else c)


## Seta verde apontando para o Pokémon, subindo e descendo e pulsando o brilho.
func _draw_arrow() -> void:
	var bob := roundf(sin(_t * 4.5) * 2.0) * PX
	var tip := _snap(Vector2(0.0, -_head - 14.0 + bob))
	var glow := 0.5 + 0.5 * sin(_t * 9.0)
	var fill := ARROW.lerp(Color.WHITE, glow * 0.35)
	# Contorno de tinta e o miolo: triângulo de linhas de px (5 linhas, largura 1 a 9 px de arte).
	for row in 5:
		var w := float(row * 2 + 1) * PX
		var y := tip.y - float(row) * PX
		draw_rect(Rect2(tip.x + PX * 0.5 - w * 0.5 - PX, y - PX, w + PX * 2.0, PX * 2.0), HudKit.INK)
	for row in 5:
		var w := float(row * 2 + 1) * PX
		var y := tip.y - float(row) * PX
		draw_rect(Rect2(tip.x + PX * 0.5 - w * 0.5, y, w, PX), fill if row > 0 else ARROW_LO)
	# Cabo da seta.
	draw_rect(Rect2(tip.x - PX, tip.y - PX * 9.0, PX * 3.0, PX * 5.0), HudKit.INK)
	draw_rect(Rect2(tip.x, tip.y - PX * 8.0, PX, PX * 4.0), fill)


## Aviso "Pokébola [C]" numa plaquinha, acima da seta.
func _draw_prompt() -> void:
	var label := "Pokébola"
	var fs := 10
	var tw := HudKit.text_width(UiStyle.bold, label, fs)
	var key_w := 20.0
	var w := roundf(tw + key_w + PX * 10.0)
	var h := 28.0
	var pos := _snap(Vector2(-w * 0.5, -_head - 58.0))
	var r := Rect2(pos, Vector2(w, h))
	draw_rect(Rect2(r.position + Vector2(PX, PX), r.size), HudKit.SHADOW)
	draw_rect(r, HudKit.INK)
	draw_rect(r.grow(-PX), HudKit.PANEL)
	draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(w - PX * 2.0, PX)), ARROW_LO)
	HudKit.keycap(self, Vector2(pos.x + PX * 3.0, pos.y + 4.0), "C", fs)
	HudKit.text(self, UiStyle.bold, Vector2(pos.x + PX * 3.0 + key_w + PX * 3.0, pos.y + 18.0), label, fs, ARROW, 0, 3)


func _snap(p: Vector2) -> Vector2:
	return Vector2(roundf(p.x / PX) * PX, roundf(p.y / PX) * PX)
