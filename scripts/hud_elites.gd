extends HudPiece

## Elites na HUD da run (plano 2026-12-08-elites, E3 e "Melhoria: barras lado a lado"):
## - Placa compacta de cada elite vivo, embaixo das placas de chefe, LADO A LADO numa linha centrada (nunca uma embaixo da
##   outra enquanto couber): selo ELITE (some se o nome não couber), nome, ícones dos afixos, o tipo que o Espelho resiste,
##   a porcentagem e a vida com o dano recente; com o Escudo de Raios, um fio amarelo no alto da barra. Mesmo estilo das
##   placas de chefe (HudKit). A linha fica na faixa do meio (SIDE de folga de cada lado: cartão do parceiro, radar e poder à
##   esquerda; itens ativos, objetos e clima à direita); com muitos elites quebra em até MAX_ROWS linhas e o último lugar
##   vira "+N". O grupo "elite" é relido a cada POLL s; entre uma leitura e outra só se leem os números.
## - Título do grito: quando um elite surge (EliteRun.scream_started), o nome e os afixos aparecem em letras grandes no alto
##   da tela (bem acima do jogador, que fica no meio), batem com o grito e somem em TITLE_OUT s. Substitui o aviso de texto.
##   Fica sempre abaixo das placas (de chefe e de elite, contando a do elite que grita) e cresce para baixo na batida.

const PLATE_H := 40.0
const W_ONE := 300.0 ## um elite: placa mais folgada
const W_TWO := 260.0
const W_MANY := 200.0
const W_MIN := 180.0 ## a mais estreita; decide quantas cabem por linha
const OVER_W := 64.0 ## placa "+N"
const GAP := 8.0 ## entre placas da mesma linha
const ROW_GAP := 6.0
const MAX_ROWS := 2
const MAX_COLS := 4 ## mesmo com folga (HUD Pequena), a linha não passa de 4 placas: fica compacta no meio
const SIDE := 344.0 ## folga de cada lado: cartão do parceiro (10 + 324) e o selo de poder, mais 10
const TOP := 92.0 ## a mesma das placas de chefe; desce o tanto delas
const BOSS_ROW := 48.0 ## altura de uma placa de chefe mais o vão (hud_bosses.gd)
const BAR_Y := 26.0
const BAR_H := 8.0
const PAD := 10.0
const NAME_FONT := 10
const PCT_FONT := 8
const POLL := 0.25
const ENTER_TIME := 0.3
const ROLE := Color("b02838")
const HP_FILL := Color("ff5a4a")
const SHIELD_FILL := Color("ffe14d")
const TITLE_Y := 0.31 ## linha de base preferida do nome grande, em fração da altura da tela
const TITLE_SIZE := 40
const TITLE_LIFT := TITLE_SIZE + 26.0 ## do topo do selo "ELITE SELVAGEM" (com o contorno) até a linha de base do nome
const TITLE_BELOW := 40.0 ## da linha de base até o fim da linha dos afixos
const TITLE_IN := 0.16
const TITLE_OUT := 0.45
const ICON := 24.0

var _views: Array[EliteView] = []
var _poll := 0.0
var _boss_rows := 0
var _er: Node
var _seek := 0.0
## Título do grito em curso.
var title_left := 0.0
var title_name := ""
var _title_node: Node
var _title_total := 1.0
var _title_tint := Color.WHITE
var _title_ids: Array[String] = []
var _title_icons: Array[Texture2D] = []
var _title_words := PackedStringArray()
var _title_colors := PackedColorArray()
var _clock := 0.0
## Arranjo das placas (unidades da raiz "Scaled"), refeito em _layout.
var _rects: Array[Rect2] = []
var _over := 0 ## elites que não couberam (placa "+N"); 0 = nenhuma
var _over_text := ""
var _plate_w := W_ONE
var _tag_all := true


class EliteView:
	var node: Node2D
	var affix: EliteAffix
	var name := ""
	var icons: Array[Texture2D] = []
	var hp := -1.0
	var frac := 1.0
	var trail := 1.0
	var hold := 0.0
	var flash := 0.0
	var shield := -1.0
	var mirror := -2
	var mirror_icon: Texture2D
	var pct := -1
	var pct_text := ""
	var enter := ENTER_TIME
	## Nome ajustado à largura da placa (refeito só quando a largura muda).
	var fit_w := -1.0
	var label := ""
	var tag := true


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Nomes das placas à mostra (checks).
func shown() -> PackedStringArray:
	var out := PackedStringArray()
	for v in _views:
		out.append(v.name)
	return out


func tick(delta: float) -> void:
	_clock += delta
	if _er == null:
		_seek -= delta
		if _seek <= 0.0:
			_seek = 1.0
			_er = get_tree().get_first_node_in_group(EliteRun.GROUP)
			if _er != null:
				_er.connect("scream_started", _on_scream)
	var dirty := false
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		dirty = _sync_list() or dirty
	for v in _views:
		dirty = _tick_view(v, delta) or dirty
	if title_left > 0.0:
		title_left = maxf(0.0, title_left - delta)
		dirty = true
		if title_left <= TITLE_OUT and _poll > 0.02:
			_poll = 0.02
	if dirty:
		queue_redraw()


func _tick_view(v: EliteView, delta: float) -> bool:
	if not is_instance_valid(v.node):
		_poll = 0.0
		return false
	var dirty := false
	var hp := float(v.node.get("hp"))
	if hp != v.hp:
		var frac := clampf(hp / maxf(1.0, float(v.node.get("max_hp"))), 0.0, 1.0)
		if v.hp >= 0.0 and frac < v.frac:
			v.trail = maxf(v.trail, v.frac)
			v.hold = 0.35
			v.flash = 0.12
		if frac > v.trail:
			v.trail = frac
		v.frac = frac
		v.hp = hp
		var pct := ceili(frac * 100.0)
		if pct != v.pct:
			v.pct = pct
			v.pct_text = "%d%%" % pct
		dirty = true
		if hp <= 0.0:
			_poll = 0.0
	if v.affix != null:
		if v.affix.shield != v.shield:
			v.shield = v.affix.shield
			dirty = true
		if v.affix.mirror_type != v.mirror:
			v.mirror = v.affix.mirror_type
			v.mirror_icon = UiIcons.type_tag(str(Journal.types[v.mirror])) if v.mirror >= 0 else null
			dirty = true
	if v.flash > 0.0:
		v.flash = maxf(0.0, v.flash - delta)
		dirty = true
	if v.trail > v.frac:
		if v.hold > 0.0:
			v.hold -= delta
		else:
			v.trail = maxf(v.frac, v.trail - 0.6 * delta)
			dirty = true
	if v.enter > 0.0:
		v.enter = maxf(0.0, v.enter - delta)
		dirty = true
	return dirty


## Relê o grupo "elite" (e quantas placas de chefe há em cima). true se a lista mudou.
func _sync_list() -> bool:
	var changed := false
	var bosses: Node = hud.call("piece", "Bosses") if hud != null else null
	var rows := (bosses.call("shown") as PackedStringArray).size() if bosses != null else 0
	if rows != _boss_rows:
		_boss_rows = rows
		changed = true
	for i in range(_views.size() - 1, -1, -1):
		var n: Node = _views[i].node
		if not is_instance_valid(n) or not n.is_inside_tree() or float(n.get("hp")) <= 0.0:
			_views.remove_at(i)
			changed = true
	for node in get_tree().get_nodes_in_group("elite"):
		if float(node.get("hp")) <= 0.0:
			continue
		# A placa do elite que acabou de gritar só entra quando o nome grande começa a sumir (não brigam pelo alto da tela).
		if node == _title_node and title_left > TITLE_OUT:
			continue
		var known := false
		for v in _views:
			if v.node == node:
				known = true
		if not known:
			_views.append(_view_of(node as Node2D))
			changed = true
	return changed


func _view_of(node: Node2D) -> EliteView:
	var v := EliteView.new()
	v.node = node
	v.affix = node.get_node_or_null("Affix") as EliteAffix
	v.name = str(node.get("mon_name")).to_upper()
	var ids: Array[String] = node.get("affixes")
	for id in ids:
		v.icons.append(UiIcons.stat_icon("affix_" + id))
	return v


func _on_scream(elite: Node2D) -> void:
	if elite == null:
		return
	_title_ids = elite.get("affixes")
	title_name = str(elite.get("mon_name")).to_upper()
	_title_node = elite
	_title_total = Elite.en("title_secs")
	title_left = _title_total
	_title_tint = Elite.color_of(_title_ids[0]) if not _title_ids.is_empty() else Color.WHITE
	_title_icons.clear()
	_title_words = PackedStringArray()
	_title_colors = PackedColorArray()
	for id in _title_ids:
		_title_icons.append(UiIcons.stat_icon("affix_" + id))
		_title_words.append(Elite.title_of(id).to_upper())
		_title_colors.append(Elite.color_of(id))
	queue_redraw()


## Retângulos das placas no arranjo de agora (unidades da raiz "Scaled", sem o deslize de entrada), a placa "+N" por
## último quando há (checks e capturas).
func plate_rects() -> Array[Rect2]:
	_layout()
	return _rects.duplicate()


## Quantos elites ficaram de fora das placas (contados na "+N").
func overflow() -> int:
	return _over


## Caixa do nome grande (escala 1, depois da batida), nas unidades da raiz. Vazia sem título.
func title_rect() -> Rect2:
	if title_left <= 0.0:
		return Rect2()
	var top := _title_top()
	return Rect2(roundf(size.x * 0.5) - _title_half(), top, _title_half() * 2.0, TITLE_LIFT + TITLE_BELOW)


## Arranja as placas: largura única (uma placa folgada para um elite, mais estreitas com mais), até `cols` (≤ MAX_COLS) por linha na
## faixa do meio, até MAX_ROWS linhas; cada linha centrada. Preenche _rects, _over e _plate_w. `extra`: placas a reservar
## além das à mostra (a do elite que ainda grita).
func _layout(extra := 0) -> void:
	_rects.clear()
	var n := _views.size() + extra
	_over = 0
	if n == 0:
		return
	var band := maxf(W_MIN, size.x - SIDE * 2.0)
	var cols := clampi(int(floorf((band + GAP) / (W_MIN + GAP))), 1, MAX_COLS)
	var cap := cols * MAX_ROWS
	var plates := n
	if n > cap:
		plates = cap - 1
		_over = n - plates
		var t := "+%d" % _over
		if t != _over_text:
			_over_text = t
	var items := plates + (1 if _over > 0 else 0)
	var per_row := mini(items, cols)
	var want := W_ONE if n == 1 else (W_TWO if n == 2 else W_MANY)
	var room := floorf((band - GAP * float(per_row - 1)) / float(per_row)) # a "+N" é mais estreita: sobra folga
	_plate_w = floorf(clampf(minf(want, room), minf(W_MIN, band), want) / HudKit.PX) * HudKit.PX
	var y := TOP + float(_boss_rows) * BOSS_ROW
	var i := 0
	while i < items:
		var k := mini(cols, items - i)
		var total := GAP * float(k - 1)
		for j in k:
			total += OVER_W if (_over > 0 and i + j == items - 1) else _plate_w
		var x := roundf((size.x - total) * 0.5)
		for j in k:
			var w := OVER_W if (_over > 0 and i + j == items - 1) else _plate_w
			_rects.append(Rect2(x, y, w, PLATE_H))
			x += w + GAP
		i += k
		y += PLATE_H + ROW_GAP


## Base das placas de cima (chefes e elites), contando a placa do elite que grita, que só entra quando o título some.
func _stack_bottom() -> float:
	var bottom := TOP + float(_boss_rows) * BOSS_ROW - GAP
	var pending := is_instance_valid(_title_node) and float(_title_node.get("hp")) > 0.0
	if pending:
		for v in _views:
			if v.node == _title_node:
				pending = false
	_layout(1 if pending else 0)
	for r in _rects:
		bottom = maxf(bottom, r.end.y)
	return bottom


func _title_top() -> float:
	return maxf(roundf(size.y * TITLE_Y) - TITLE_LIFT, _stack_bottom() + 10.0)


func _title_half() -> float:
	var half := HudKit.text_width(UiStyle.bold, "ELITE SELVAGEM", 12) * 0.5 + 10.0
	half = maxf(half, HudKit.text_width(UiStyle.bold, title_name, TITLE_SIZE) * 0.5 + 11.0)
	var total := 0.0
	for i in _title_words.size():
		total += ICON + 6.0 + HudKit.text_width(UiStyle.bold, _title_words[i], 16) + (18.0 if i > 0 else 0.0)
	return ceilf(maxf(half, total * 0.5 + 3.0))


func _draw() -> void:
	var title_top := _title_top() if title_left > 0.0 else 0.0
	_layout()
	# Selo ELITE em todas as placas ou em nenhuma (cartões iguais): só se couber em todas.
	_tag_all = true
	for i in mini(_views.size(), _rects.size() - (1 if _over > 0 else 0)):
		_fit(_views[i], _rects[i].size.x)
		_tag_all = _tag_all and _views[i].tag
	for i in _rects.size():
		var r := _rects[i]
		if _over > 0 and i == _rects.size() - 1:
			draw_set_transform(r.position)
			_over_plate(r.size)
			continue
		var v := _views[i]
		var u := 1.0 - v.enter / ENTER_TIME
		draw_set_transform(Vector2(r.position.x, roundf(r.position.y - (1.0 - u * u) * 12.0)))
		_plate(v, r.size.x)
	draw_set_transform(Vector2.ZERO)
	if title_left > 0.0:
		_title(title_top)


## Cabe o nome com o selo? Sem o selo? Senão corta o nome com um ponto. Refeito só quando a largura muda.
func _fit(v: EliteView, w: float) -> void:
	if v.fit_w == w:
		return
	v.fit_w = w
	var reserve := PAD * 2.0 + HudKit.text_width(UiStyle.bold, "100%", PCT_FONT) + 4.0 + float(v.icons.size()) * (ICON + 2.0) + 4.0
	if v.affix != null and v.affix.ids.has("mirror"):
		reserve += ICON + 2.0
	var room := w - reserve
	var chip_w := HudKit.text_width(UiStyle.bold, "ELITE", 8) + HudKit.PX * 6.0 + 6.0
	var nw := HudKit.text_width(UiStyle.bold, v.name, NAME_FONT)
	v.tag = nw + chip_w <= room
	v.label = v.name
	if v.tag or nw <= room:
		return
	var cut := v.name.length()
	while cut > 1 and HudKit.text_width(UiStyle.bold, v.name.left(cut) + ".", NAME_FONT) > room:
		cut -= 1
	v.label = v.name.left(cut) + "."


func _plate(v: EliteView, w: float) -> void:
	_fit(v, w)
	HudKit.plate(self, Rect2(0, 0, w, PLATE_H))
	var x := PAD
	if _tag_all:
		x += HudKit.chip(self, Vector2(x, 7), "ELITE", 8, ROLE, Color.WHITE, 14.0) + 6.0
	HudKit.text(self, UiStyle.bold, Vector2(x, 19), v.label, NAME_FONT, UiStyle.TEXT, 0, 0)
	var right := w - PAD
	HudKit.text(self, UiStyle.bold, Vector2(right, 19), v.pct_text, PCT_FONT, UiStyle.GOLD, 2, 0)
	right -= HudKit.text_width(UiStyle.bold, "100%", PCT_FONT) + 4.0
	if v.mirror_icon != null:
		right -= ICON
		HudKit.icon(self, v.mirror_icon, Vector2(right, 2), ICON)
		right -= 2.0
	for i in range(v.icons.size() - 1, -1, -1):
		right -= ICON
		HudKit.icon(self, v.icons[i], Vector2(right, 2), ICON)
		right -= 2.0
	var bar := Rect2(PAD, BAR_Y, w - PAD * 2.0, BAR_H)
	HudKit.bar(self, bar, v.frac, v.trail, HP_FILL, v.flash / 0.12)
	if v.affix != null and v.affix.shield_max > 0.0 and v.affix.shield > 0.0:
		var well := bar.grow(-HudKit.PX)
		var sw := floorf(well.size.x * clampf(v.affix.shield / v.affix.shield_max, 0.0, 1.0) / HudKit.PX) * HudKit.PX
		draw_rect(Rect2(well.position, Vector2(sw, HudKit.PX)), SHIELD_FILL)


## "+N ELITES": os que não couberam.
func _over_plate(sz: Vector2) -> void:
	HudKit.plate(self, Rect2(Vector2.ZERO, sz))
	HudKit.text(self, UiStyle.bold, Vector2(sz.x * 0.5, 21), _over_text, 12, UiStyle.GOLD, 1, 0)
	HudKit.text(self, UiStyle.bold, Vector2(sz.x * 0.5, 32), "ELITES", 8, UiStyle.MUTED, 1, 0)


## Nome grande com contorno grosso na cor do afixo, o selo "ELITE SELVAGEM" em cima e os afixos (ícone e nome) embaixo.
## Entra batendo (escala), treme junto com o grito e some no fim.
func _title(top: float) -> void:
	var since := _title_total - title_left
	var a := clampf(title_left / TITLE_OUT, 0.0, 1.0)
	var slam := clampf(since / TITLE_IN, 0.0, 1.0)
	var k := lerpf(1.6, 1.0, 1.0 - (1.0 - slam) * (1.0 - slam))
	var shake := 0.0
	if since < Elite.en("scream_secs"):
		shake = roundf(sin(_clock * 55.0) * 2.0)
	var cx := roundf(size.x * 0.5) + shake
	var ink := Color(HudKit.INK, a)
	# Escala a partir do topo (a batida cresce para baixo, sem invadir as placas de cima); a linha de base fica TITLE_LIFT abaixo.
	draw_set_transform_matrix(Transform2D(0.0, Vector2(k, k), 0.0, Vector2(cx, top)) * Transform2D(0.0, Vector2(0.0, TITLE_LIFT)))
	# Selo em cima.
	var tag := "ELITE SELVAGEM"
	var tw := HudKit.text_width(UiStyle.bold, tag, 12) + 16.0
	var tr := Rect2(-tw * 0.5, -TITLE_SIZE - 22.0, tw, 18.0)
	draw_rect(tr.grow(2.0), ink)
	draw_rect(tr, Color(ROLE, a))
	draw_rect(Rect2(tr.position, Vector2(tr.size.x, 2.0)), Color(ROLE.lightened(0.35), a))
	draw_string(UiStyle.bold, Vector2(-tw * 0.5 + 8.0, tr.position.y + 14.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, a))
	# Nome: sombra deslocada, contorno na cor do afixo, contorno de tinta e o texto claro.
	var nw := HudKit.text_width(UiStyle.bold, title_name, TITLE_SIZE)
	var at := Vector2(-nw * 0.5, 0.0).round()
	draw_string_outline(UiStyle.bold, at + Vector2(4, 4), title_name, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, 10, Color(0, 0, 0, 0.5 * a))
	draw_string_outline(UiStyle.bold, at, title_name, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, 14, Color(_title_tint.darkened(0.35), a))
	draw_string_outline(UiStyle.bold, at, title_name, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, 6, ink)
	var glow := clampf(1.0 - since / 0.5, 0.0, 1.0)
	draw_string(UiStyle.bold, at, title_name, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Color(Color("fff4e8").lerp(_title_tint.lightened(0.5), glow), a))
	# Afixos: ícone e nome na cor de cada um.
	var total := 0.0
	for i in _title_words.size():
		total += ICON + 6.0 + HudKit.text_width(UiStyle.bold, _title_words[i], 16) + (18.0 if i > 0 else 0.0)
	var x := -total * 0.5
	var y := 14.0
	for i in _title_words.size():
		if i > 0:
			draw_string(UiStyle.bold, Vector2(x + 4.0, y + 18.0), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UiStyle.MUTED, a))
			x += 18.0
		draw_texture_rect(_title_icons[i], Rect2(Vector2(x, y), Vector2(ICON, ICON)), false, Color(1, 1, 1, a))
		x += ICON + 6.0
		var wp := Vector2(x, y + 18.0)
		draw_string_outline(UiStyle.bold, wp, _title_words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, ink)
		draw_string(UiStyle.bold, wp, _title_words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(_title_colors[i], a))
		x += HudKit.text_width(UiStyle.bold, _title_words[i], 16)
	draw_set_transform(Vector2.ZERO)
