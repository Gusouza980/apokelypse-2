extends CanvasLayer

## Escolha da Master Ball ao vencer um lendário da fenda (plano 2026-12-09-captura-de-lendarios; web
## js/ui/actives-ui.js masterBallPrompt). Duas cartas: usar (captura garantida, a bola é gasta) ou guardar (tirada normal
## com a chance de agora; a bola fica na bolsa). Cancelar (Esc) = guardar, como no web. A árvore está pausada
## (RunDirector "capture"): PROCESS_MODE_ALWAYS. Desenhado com as placas da HUD (HudKit), no mesmo palco escuro da cena
## da Pokébola que vem logo depois.
##
## Teclado: ←/→ ou 1/2 escolhem, Enter/Espaço confirmam, Esc guarda. Mouse: passar e clicar. Nos primeiros GUARD s
## nada vale (o jogador vinha apertando teclas na luta).

signal chosen(use: bool)

const GUARD := 0.35
const PANEL_W := 640.0
const CARD := Vector2(280.0, 150.0)
const GAP := 24.0
const MASTER := Color("c47bff")
const MASTER_HI := Color("ff8fd0")
const POKE := Color("ff5f6d")
const NIGHT := Color(0.02, 0.03, 0.05)
const DIM := 0.9

var focus := 0 ## 0 usar, 1 guardar
var _name := ""
var _owned := false
var _chance := 0.0
var _t := 0.0
var _open := false
var _cards: Array[Rect2] = [Rect2(), Rect2()]
var _canvas: Node2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_canvas = Node2D.new()
	_canvas.name = "Escolha"
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_canvas)
	_canvas.draw.connect(_paint)


## Abre a escolha: `owned` = o jogador já tem a espécie; `chance` = a da tirada normal (0–1).
func open(mon: String, owned: bool, chance: float) -> void:
	_name = mon
	_owned = owned
	_chance = chance
	_t = 0.0
	focus = 0
	_open = true
	_canvas.queue_redraw()


func is_open() -> bool:
	return _open


func ready_to_pick() -> bool:
	return _open and _t >= GUARD


func title_text() -> String:
	return "Você venceu %s!" % _name


func sub_text() -> String:
	if _owned:
		return "Você já tem %s: capturar de novo pode trazer um IV melhor." % _name
	return "Usar a Master Ball? A captura fica garantida."


## Retângulos das duas cartas na tela (checks de layout).
func card_rects() -> Array[Rect2]:
	return _cards.duplicate()


func panel_rect() -> Rect2:
	var view := get_viewport().get_visible_rect().size
	var w := minf(PANEL_W, view.x - 32.0)
	var h := 96.0 + CARD.y + 52.0
	return Rect2(roundf((view.x - w) * 0.5), roundf((view.y - h) * 0.5), w, h)


func pick(use: bool) -> void:
	if not ready_to_pick():
		return
	_open = false
	chosen.emit(use)


func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	_canvas.modulate = Color(1, 1, 1, clampf(_t / 0.25, 0.0, 1.0))
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _open:
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		for i in 2:
			if _cards[i].has_point(mm.position):
				focus = i
		return
	if not ready_to_pick():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.keycode:
			KEY_LEFT, KEY_A, KEY_1, KEY_KP_1:
				focus = 0
				if key.keycode == KEY_1 or key.keycode == KEY_KP_1:
					pick(true)
			KEY_RIGHT, KEY_D, KEY_2, KEY_KP_2:
				focus = 1
				if key.keycode == KEY_2 or key.keycode == KEY_KP_2:
					pick(false)
			KEY_TAB:
				focus = 1 - focus
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				pick(focus == 0)
			KEY_ESCAPE:
				pick(false)
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		for i in 2:
			if _cards[i].has_point(mb.position):
				get_viewport().set_input_as_handled()
				pick(i == 0)
				return


func _paint() -> void:
	var ci := _canvas
	var view := get_viewport().get_visible_rect().size
	var u := clampf(_t / 0.25, 0.0, 1.0)
	ci.draw_rect(Rect2(Vector2.ZERO, view), Color(NIGHT, DIM))
	var r := panel_rect()
	r.position.y += roundf((1.0 - u) * 24.0)
	var core := HudKit.plate(ci, r)
	var cx := core.get_center().x
	HudKit.text(ci, UiStyle.bold, Vector2(cx, core.position.y + 30.0), title_text(), 20, UiStyle.GOLD, 1)
	HudKit.text(ci, UiStyle.regular, Vector2(cx, core.position.y + 54.0), sub_text(), 10, UiStyle.MUTED, 1, 3)
	var w := minf(CARD.x, (core.size.x - GAP - 24.0) * 0.5)
	var x0 := roundf(cx - w - GAP * 0.5)
	var y0 := core.position.y + 72.0
	var pct := "%d%%" % int(roundf(_chance * 100.0))
	_cards[0] = Rect2(x0, y0, w, CARD.y)
	_cards[1] = Rect2(x0 + w + GAP, y0, w, CARD.y)
	_card(ci, _cards[0], "act_master", "Usar a Master Ball", "Captura 100%. A bola é gasta.", MASTER, focus == 0, "1")
	_card(ci, _cards[1], "ball", "Guardar", "Tirada normal (%s). A Master Ball fica na bolsa." % pct, POKE, focus == 1, "2")
	# Rodapé com as teclas.
	var fy := core.end.y - 30.0
	var kx := cx - 150.0
	kx += HudKit.keycap(ci, Vector2(kx, fy), "←→") + 6.0
	HudKit.text(ci, UiStyle.regular, Vector2(kx, fy + 14.0), "escolher", 10, UiStyle.MUTED, 0, 3)
	kx += 92.0
	kx += HudKit.keycap(ci, Vector2(kx, fy), "Enter") + 6.0
	HudKit.text(ci, UiStyle.regular, Vector2(kx, fy + 14.0), "confirmar", 10, UiStyle.MUTED, 0, 3)
	kx += 100.0
	kx += HudKit.keycap(ci, Vector2(kx, fy), "Esc") + 6.0
	HudKit.text(ci, UiStyle.regular, Vector2(kx, fy + 14.0), "guardar", 10, UiStyle.MUTED, 0, 3)


func _card(ci: Node2D, r: Rect2, icon: String, title: String, desc: String, tint: Color, on: bool, key: String) -> void:
	var edge := tint if on else UiStyle.EDGE
	var fill := UiStyle.PANEL.lerp(tint, 0.2 if on else 0.06)
	ci.draw_rect(r, HudKit.INK)
	ci.draw_rect(r.grow(-HudKit.PX), edge)
	ci.draw_rect(r.grow(-HudKit.PX * 2.0), fill)
	ci.draw_rect(Rect2(r.position + Vector2(HudKit.PX * 2.0, HudKit.PX * 2.0), Vector2(r.size.x - HudKit.PX * 4.0, HudKit.PX)), fill.lightened(0.25))
	var bob := (sin(_t * 5.0) * 2.0) if on else 0.0
	var side := 48.0
	var ip := Vector2(r.get_center().x - side * 0.5, r.position.y + 14.0 + bob)
	if on:
		# Brilho em degraus atrás da bola em foco (três discos, pulsando de leve).
		var c := ip + Vector2(side, side) * 0.5
		for k in 3:
			ci.draw_circle(c, 32.0 - float(k) * 8.0 + sin(_t * 5.0) * 1.5, Color(tint, 0.07 + 0.05 * float(k)))
	HudKit.icon(ci, UiIcons.stat_icon(icon), ip, side)
	HudKit.text(ci, UiStyle.bold, Vector2(r.get_center().x, r.position.y + 84.0), title, 16, tint.lightened(0.3) if on else UiStyle.TEXT, 1)
	if HudKit.fills(10):
		ci.draw_multiline_string(UiStyle.regular, Vector2(r.position.x + 12.0, r.position.y + 106.0), desc, HORIZONTAL_ALIGNMENT_CENTER,
				r.size.x - 24.0, 10, 2, UiStyle.MUTED)
	HudKit.keycap(ci, r.position + Vector2(8.0, 8.0), key)
