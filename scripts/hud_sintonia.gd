extends HudPiece

## Barra de Sintonia (HUD da run; plano 2026-12-14-reacoes-implementacao, critério 6). Só aparece com companheiro no
## time (Combat.reactions ligado). Placa de madeira no meio, logo acima do dock (e acima das dicas do começo, se ainda
## estiverem à mostra): três gemas com o primeiro tipo de cada membro (jogador, companheiro 1, companheiro 2; a vaga
## vazia fica apagada e a barra diz DUPLA), a barra com a cor do time em degraus e a tecla do golpe combinado.
## A barra enche suave (o número desenhado persegue Reactions.meter) e pisca ao ganhar. Cheia, o golpe combinado está
## pronto: moldura dourada que pulsa, faixa de brilho correndo na barra, "GOLPE COMBINADO!" e a tecla saltando. Clicar
## ou tocar na placa cheia chama Reactions.fire_combo().
##
## Aviso de reação nova: na primeira vez que cada reação sai na partida (Reactions.fired), uma etiqueta discreta com o
## nome e a descrição aparece por cima da placa por TOAST_TIME s. As repetidas não avisam (sairiam várias por segundo).
##
## Custo: escondida, um teste de nulo por quadro. À mostra, redesenha só quando o degrau (2 px) da barra muda, durante o
## brilho de ganho, o aviso (entrada e saída) e, cheia, no degrau do pulso (STEP_HZ por segundo).

const Dock := preload("res://scripts/hud_dock.gd")
const PX := HudKit.PX
const PLATE := Vector2(300, 46)
const GAP := 8.0 ## da plaquinha dos grupos do dock (12 px acima dele) até a placa
const TOAST_H := 22.0
const TOAST_GAP := 6.0
const TOP := TOAST_H + TOAST_GAP ## y da placa dentro da peça
const GEM := 14.0 ## gema com contorno
const BAR_X := 62.0
const BAR_Y := 24.0
const BAR_H := 14.0
const FOLLOW := 7.0 ## o desenho persegue o valor (fração por s, exponencial)
const GAIN_FLASH := 0.22
const BURST := 0.45 ## clarão quando o golpe combinado sai
const STEP_HZ := 12.0
const TOAST_TIME := 3.2
const TOAST_IN := 0.16
const TOAST_OUT := 0.5
const KEY_TEXT := "ESPAÇO"
const PAD_TEXT := "RB"
const EMPTY_GEM := Color("2a2a2a")
const GOLD_HOT := Color("fff3b0")

var redraws := 0 ## quantos redesenhos a peça pediu (checks)
var _sys: Reactions
var _members := 0 ## 2 = dupla, 3 = trio
var _team_sig := -1
var _gem := PackedColorArray() ## cor do 1º tipo de cada membro (3; vaga vazia = EMPTY_GEM)
var _shown := 0.0 ## fração desenhada (persegue meter / meter_max)
var _step := -1
var _last_meter := 0.0
var _flash := 0.0
var _burst := 0.0
var _full := false
var _t := 0.0
var _beat := -1
var _pad := false
var _key_w := 0.0
var _pad_w := 0.0
var _bar_w := 0.0
var _seen := PackedByteArray() ## por id de reação: já avisou nesta partida
var _queue := PackedInt32Array() ## reações novas esperando o aviso
var _toast_id := -1
var _toast_t := 0.0
var _toast_a := -1.0
var _toast_name := ""
var _toast_desc := ""
var _toast_color := Color.WHITE
var _toast_w := 0.0
var _dock: Control
var _team_node: AllyTeam
var _hints: Control


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -roundf(PLATE.x * 0.5)
	offset_right = offset_left + PLATE.x
	offset_bottom = -Dock.BOTTOM - Dock.HEIGHT - 12.0 - GAP
	offset_top = offset_bottom - TOP - PLATE.y
	visible = false
	_gem.resize(3)
	_gem.fill(EMPTY_GEM)
	_key_w = maxf(20.0, HudKit.text_width(UiStyle.bold, KEY_TEXT, 10) + PX * 6.0)
	_pad_w = maxf(20.0, HudKit.text_width(UiStyle.bold, PAD_TEXT, 10) + PX * 6.0)
	if not Input.joy_connection_changed.is_connected(_on_joy):
		Input.joy_connection_changed.connect(_on_joy)
	_pad = not Input.get_connected_joypads().is_empty()
	_layout()


# ---------------------------------------------------------------- leitura (checks e capturas)

## Fração desenhada agora (0 a 1).
func shown_fraction() -> float:
	return _shown


## true com a barra cheia (golpe combinado pronto).
func is_full() -> bool:
	return visible and _full


## Nome da reação no aviso à mostra ("" sem aviso).
func toast_text() -> String:
	return _toast_name if _toast_id >= 0 else ""


## Retângulo da placa nas coordenadas da peça (clique e checks).
func plate_rect() -> Rect2:
	return Rect2(Vector2(0, TOP), PLATE)


# ---------------------------------------------------------------- quadro

func tick(delta: float) -> void:
	var sys: Reactions = Combat.reactions
	if sys != _sys:
		_bind(sys)
	if _sys == null or not is_instance_valid(_sys):
		if visible:
			visible = false
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	if not visible:
		visible = true
	_place()
	var dirty := false
	var sig := _team_signature()
	if sig != _team_sig:
		_team_sig = sig
		_read_team()
		dirty = true
	# A barra: o desenho persegue o valor; um ganho pisca.
	var meter := _sys.meter
	var top := maxf(1.0, _sys.meter_max)
	if meter > _last_meter + 0.01:
		_flash = GAIN_FLASH
	_last_meter = meter
	var want := clampf(meter / top, 0.0, 1.0)
	if absf(want - _shown) < 0.002 or (want >= 1.0 and _sys.ready_to_fire()):
		_shown = want
	else:
		_shown += (want - _shown) * minf(1.0, delta * FOLLOW)
	var step := floori(_shown * (_bar_w - PX * 2.0) / PX)
	if step != _step:
		_step = step
		dirty = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		dirty = true
	if _burst > 0.0:
		_burst = maxf(0.0, _burst - delta)
		dirty = true
	# Cheia: pulso em degraus.
	var full := _sys.ready_to_fire()
	if full != _full:
		_full = full
		_t = 0.0
		_beat = -1
		mouse_filter = Control.MOUSE_FILTER_STOP if full else Control.MOUSE_FILTER_IGNORE
		dirty = true
	if _full:
		_t += delta
		var beat := floori(_t * STEP_HZ)
		if beat != _beat:
			_beat = beat
			dirty = true
	dirty = _tick_toast(delta) or dirty
	if dirty:
		redraws += 1
		queue_redraw()


func _bind(sys: Reactions) -> void:
	if is_instance_valid(_sys) and _sys.combo_fired.is_connected(_on_combo):
		_sys.combo_fired.disconnect(_on_combo)
	_sys = sys
	_team_sig = -1
	_step = -1
	_full = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _sys == null:
		return
	_sys.combo_fired.connect(_on_combo)
	_shown = clampf(_sys.meter / maxf(1.0, _sys.meter_max), 0.0, 1.0)
	_last_meter = _sys.meter
	# Reações que já saíram antes de a barra aparecer não avisam de novo.
	_seen.resize(_sys.fired.size())
	for i in _seen.size():
		_seen[i] = 1 if _sys.fired[i] > 0 else 0
	_queue.clear()
	_toast_id = -1


## Acima do dock (que encolhe com muitas vagas) e, nos primeiros segundos, acima das dicas de teclas.
func _place() -> void:
	if _dock == null:
		_dock = hud.call("piece", "Dock") as Control if hud != null and hud.has_method("piece") else null
		_hints = hud.call("piece", "Hints") as Control if hud != null and hud.has_method("piece") else null
	var bottom := -Dock.BOTTOM - Dock.HEIGHT - 12.0 - GAP
	if _dock != null:
		var k := (_dock.offset_bottom - _dock.offset_top) / Dock.HEIGHT
		bottom = _dock.offset_top - roundf(12.0 * k) - GAP
	if _hints != null and _hints.visible:
		bottom = minf(bottom, _hints.offset_top - GAP)
	if offset_bottom != bottom:
		offset_bottom = bottom
		offset_top = bottom - TOP - PLATE.y


func _team_signature() -> int:
	var sig := 7
	var p: Node = hud.player if hud != null else null
	if p != null:
		sig = sig * 31 + int(p.get("species"))
	var team := _team()
	if team != null:
		for a in team.allies:
			sig = sig * 31 + a.dex + 1
	return sig


func _team() -> AllyTeam:
	if not is_instance_valid(_team_node):
		var world := get_tree().get_first_node_in_group("world")
		_team_node = world.get_node_or_null("AllyTeam") as AllyTeam if world else null
	return _team_node


## Cores das gemas e da barra: o 1º tipo de cada membro (a camada que ele põe no golpe combinado).
func _read_team() -> void:
	_gem.fill(EMPTY_GEM)
	var p: Node = hud.player if hud != null else null
	if p != null:
		_gem[0] = UiIcons.type_color(_first_type(int(p.get("species"))))
	_members = 1
	var team := _team()
	if team != null:
		for i in mini(team.allies.size(), 2):
			_gem[i + 1] = UiIcons.type_color(_first_type(team.allies[i].dex))
			_members += 1


static func _first_type(dex: int) -> String:
	var types: Array = Stats.mon_of(dex).get("types", ["normal"])
	return str(types[0]) if not types.is_empty() else "normal"


func _on_joy(_device: int, _connected: bool) -> void:
	_pad = not Input.get_connected_joypads().is_empty()
	_layout()
	queue_redraw()


func _layout() -> void:
	var keys := _key_w + ((_pad_w + PX) if _pad else 0.0)
	_bar_w = PLATE.x - BAR_X - keys - 22.0
	_step = -1


func _on_combo() -> void:
	_burst = BURST


func _tick_toast(delta: float) -> bool:
	if _sys == null:
		return false
	var fired := _sys.fired
	if _seen.size() != fired.size():
		_seen.resize(fired.size())
	for i in fired.size():
		if fired[i] > 0 and _seen[i] == 0:
			_seen[i] = 1
			_queue.append(i)
	if _toast_id < 0:
		if _queue.is_empty():
			return false
		_open_toast(_queue[0])
		_queue.remove_at(0)
	_toast_t += delta
	if _toast_t >= TOAST_TIME:
		_toast_id = -1
		_toast_a = -1.0
		return true
	var a := 1.0
	if _toast_t < TOAST_IN:
		a = _toast_t / TOAST_IN
	elif _toast_t > TOAST_TIME - TOAST_OUT:
		a = (TOAST_TIME - _toast_t) / TOAST_OUT
	a = snappedf(a, 0.125)
	if a != _toast_a:
		_toast_a = a
		return true
	return false


func _open_toast(id: int) -> void:
	var list: Array = Reactions.data().get("reactions", [])
	if id < 0 or id >= list.size():
		return
	var r: Dictionary = list[id]
	_toast_id = id
	_toast_t = 0.0
	_toast_a = -1.0
	_toast_name = str(r.get("name", "")).to_upper()
	_toast_desc = str(r.get("desc", ""))
	_toast_color = Color(str(r.get("color", "#ffffff")))
	_toast_w = 14.0 + GEM + 6.0 + HudKit.text_width(UiStyle.bold, "NOVA REAÇÃO", 8) + 6.0 \
			+ HudKit.text_width(UiStyle.bold, _toast_name, 12) + 8.0 + HudKit.text_width(UiStyle.bold, _toast_desc, 10) + 12.0


# ---------------------------------------------------------------- clique / toque

func _has_point(point: Vector2) -> bool:
	return _full and plate_rect().has_point(point)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	var pressed := (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT) or (touch != null and touch.pressed)
	if pressed and _sys != null and _sys.fire_combo():
		accept_event()


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if _sys == null:
		return
	HudKit.paint(_paint)


func _paint() -> void:
	var o := Vector2(0, TOP)
	var r := Rect2(o, PLATE)
	var on := _full and _beat >= 0
	var hot := on and (_beat % 12) < 6 ## meio pulso por 0,5 s
	if HudKit.shapes() and _full:
		# Moldura dourada por fora da placa, que respira.
		var grow := PX * (2.0 if hot else 1.0)
		draw_rect(r.grow(grow + PX), Color(UiStyle.GOLD, 0.25 if hot else 0.15))
		draw_rect(r.grow(grow), Color(GOLD_HOT if hot else UiStyle.GOLD, 0.9))
	HudKit.plate(self, r)
	if HudKit.shapes() and _burst > 0.0:
		draw_rect(r.grow(-PX * 3.0), Color(1, 1, 1, _burst / BURST * 0.55))
	_paint_gems(o)
	# Rótulo e dupla/trio.
	var label := "GOLPE COMBINADO!" if _full else "SINTONIA"
	var lcol := (GOLD_HOT if hot else UiStyle.GOLD) if _full else UiStyle.MUTED
	HudKit.text(self, UiStyle.bold, o + Vector2(BAR_X, 19.0), label, 10 if _full else 8, lcol, 0, 0)
	var bar_r := Rect2(o + Vector2(BAR_X, BAR_Y), Vector2(_bar_w, BAR_H))
	if not _full:
		HudKit.text(self, UiStyle.bold, Vector2(bar_r.end.x, o.y + 19.0), "TRIO" if _members >= 3 else "DUPLA", 8,
				UiStyle.TEXT if _members >= 3 else UiStyle.MUTED, 2, 0)
	_paint_bar(bar_r, hot)
	# Teclas: Espaço (e RB com controle). Cheia, saltam no pulso.
	var kx := PLATE.x - 11.0 - _key_w - ((_pad_w + PX) if _pad else 0.0)
	var ky := o.y + roundf((PLATE.y - 20.0) * 0.5) - (PX if hot else 0.0)
	HudKit.keycap(self, Vector2(kx, ky), KEY_TEXT, 10)
	if _pad:
		HudKit.keycap(self, Vector2(kx + _key_w + PX, ky), PAD_TEXT, 10)
	if HudKit.shapes() and _full:
		_paint_sparks(r, _beat)
	if _toast_id >= 0 and _toast_a > 0.0:
		_paint_toast()


## Três gemas (losangos de 5 × 5 px de arte): jogador, companheiro 1, companheiro 2.
func _paint_gems(o: Vector2) -> void:
	if not HudKit.shapes():
		return
	var y := o.y + roundf((PLATE.y - GEM) * 0.5)
	for i in 3:
		var at := Vector2(o.x + 12.0 + float(i) * (GEM + PX), y)
		var col := _gem[i]
		_diamond(at, col, col == EMPTY_GEM)


func _diamond(at: Vector2, col: Color, empty: bool) -> void:
	for row in 7:
		var w := float(7 - absi(row - 3) * 2)
		var x := at.x + (7.0 - w) * 0.5 * PX
		draw_rect(Rect2(x, at.y + float(row) * PX, w * PX, PX), HudKit.INK)
	for row in range(1, 6):
		var w := float(5 - absi(row - 3) * 2)
		if w <= 0.0:
			continue
		var x := at.x + (7.0 - w) * 0.5 * PX
		var c := Color("3a3328") if empty else (col.lightened(0.45) if row == 2 else (col.darkened(0.25) if row == 5 else col))
		draw_rect(Rect2(x, at.y + float(row) * PX, w * PX, PX), c)


## Barra em degraus de cor: do tipo do jogador ao do último companheiro; cheia, uma faixa de brilho corre por ela.
func _paint_bar(r: Rect2, hot: bool) -> void:
	if not HudKit.shapes():
		return
	draw_rect(r, HudKit.INK)
	var well := r.grow(-PX)
	draw_rect(well, HudKit.WELL)
	var full_w := well.size.x
	var fw := float(maxi(_step, 0)) * PX
	if _shown > 0.0 and fw < PX:
		fw = PX
	fw = minf(fw, full_w)
	var band := PX * 4.0
	var x := 0.0
	var flash := clampf(_flash / GAIN_FLASH, 0.0, 1.0) * 0.6
	while x < fw:
		var w := minf(band, fw - x)
		var col := _team_color(x / maxf(1.0, full_w))
		if flash > 0.0:
			col = col.lerp(Color.WHITE, flash)
		if hot:
			col = col.lightened(0.15)
		draw_rect(Rect2(well.position.x + x, well.position.y, w, well.size.y), col)
		draw_rect(Rect2(well.position.x + x, well.position.y, w, PX), col.lightened(0.4))
		draw_rect(Rect2(well.position.x + x, well.end.y - PX, w, PX), col.darkened(0.3))
		x += band
	if _full:
		# Faixa de brilho que corre (degraus de 2 px, no pulso).
		var run := fposmod(float(_beat) * PX * 3.0, full_w + 24.0) - 12.0
		for k in 3:
			var bx := well.position.x + run + float(k) * PX * 2.0
			if bx >= well.position.x and bx + PX * 2.0 <= well.end.x:
				draw_rect(Rect2(bx, well.position.y, PX * 2.0, well.size.y), Color(1, 1, 1, 0.55 - float(k) * 0.15))
	# Marcas a cada quarto.
	for q in range(1, 4):
		var nx := well.position.x + floorf(full_w * float(q) * 0.25 / PX) * PX
		draw_rect(Rect2(nx, well.position.y + PX, PX * 0.5, well.size.y - PX * 2.0), Color(HudKit.INK, 0.45))


## Cor do time na posição `f` (0 a 1) da barra: degraus entre as cores das gemas acesas.
func _team_color(f: float) -> Color:
	var n := _members
	if n <= 1:
		return _gem[0]
	var seg := f * float(n - 1)
	var i := mini(floori(seg), n - 2)
	var t := snappedf(seg - float(i), 0.25)
	return _gem[i].lerp(_gem[i + 1], t)


## Faíscas de cruz nos cantos da placa cheia, girando de canto em canto no pulso.
func _paint_sparks(r: Rect2, beat: int) -> void:
	var corner := (beat / 3) % 4
	var c := Vector2(r.end.x if corner == 1 or corner == 2 else r.position.x, r.end.y if corner >= 2 else r.position.y)
	var arm := PX * (3.0 if beat % 3 == 1 else 2.0)
	draw_rect(Rect2(c.x - PX * 0.5, c.y - arm, PX, arm * 2.0), Color.WHITE)
	draw_rect(Rect2(c.x - arm, c.y - PX * 0.5, arm * 2.0, PX), Color.WHITE)


## Etiqueta da reação nova por cima da placa: gema na cor da reação, "NOVA REAÇÃO", o nome e a descrição.
func _paint_toast() -> void:
	var a := _toast_a
	var w := roundf(_toast_w)
	var tr := Rect2(roundf((PLATE.x - w) * 0.5), 0.0 + roundf((1.0 - a) * 6.0), w, TOAST_H)
	if HudKit.shapes():
		draw_rect(Rect2(tr.position + Vector2(PX, PX), tr.size), Color(0, 0, 0, 0.35 * a))
		draw_rect(tr, Color(HudKit.INK, a))
		draw_rect(tr.grow(-PX), Color(HudKit.PANEL, 0.95 * a))
		draw_rect(Rect2(tr.position.x + PX, tr.position.y + PX, PX * 2.0, tr.size.y - PX * 2.0), Color(_toast_color, a))
		_diamond_small(tr.position + Vector2(10.0, 4.0), _toast_color, a)
	var x := tr.position.x + 10.0 + GEM + 4.0
	var base := tr.position.y + 15.0
	HudKit.text(self, UiStyle.bold, Vector2(x, base - 1.0), "NOVA REAÇÃO", 8, Color(UiStyle.MUTED, a), 0, 0)
	x += HudKit.text_width(UiStyle.bold, "NOVA REAÇÃO", 8) + 6.0
	HudKit.text(self, UiStyle.bold, Vector2(x, base), _toast_name, 12, Color(_toast_color.lightened(0.2), a), 0, 0)
	x += HudKit.text_width(UiStyle.bold, _toast_name, 12) + 8.0
	HudKit.text(self, UiStyle.bold, Vector2(x, base - 1.0), _toast_desc, 10, Color(UiStyle.TEXT, a), 0, 0)


func _diamond_small(at: Vector2, col: Color, a: float) -> void:
	for row in 7:
		var w := float(7 - absi(row - 3) * 2)
		draw_rect(Rect2(at.x + (7.0 - w) * 0.5 * PX, at.y + float(row) * PX, w * PX, PX), Color(HudKit.INK, a))
	for row in range(1, 6):
		var w := float(5 - absi(row - 3) * 2)
		if w <= 0.0:
			continue
		var c := col.lightened(0.45) if row == 2 else col
		draw_rect(Rect2(at.x + (7.0 - w) * 0.5 * PX, at.y + float(row) * PX, w * PX, PX), Color(c, a))
