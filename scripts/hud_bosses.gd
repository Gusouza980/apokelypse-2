extends HudPiece

## Barras de chefe (HUD da run, plano 2026-12-03-hud-da-run): uma placa por chefe vivo do grupo "boss", embaixo
## do placar. Cada placa tem o selo do papel (CHEFE nos marcos, LENDÁRIO na fenda, CHEFE FINAL no Mewtwo), o
## nome da espécie, os tipos, a porcentagem e a vida com o mesmo dano recente do cartão do Pokémon. Lendário
## e chefe final marcam as fases (70 % e 35 %). Placa nova entra deslizando de cima.
## O grupo é relido a cada POLL s (ou logo quando um chefe some); entre uma leitura e outra só se lê a vida.

const SIZE := Vector2(460, 44)
const GAP := 4.0
const TOP := 92.0
const BAR := Rect2(12, 24, 436, 12)
const POLL := 0.25
const ENTER_TIME := 0.3
## Marcas de fase: as do lendário da fenda (wild_enemy.gd, legend_phase muda em 70 % e 35 %); o Mewtwo as
## mantém como a HUD antiga desenhava.
const PHASE_MARKS: Array[float] = [0.70, 0.35]
const ROLE_COLOR := {"milestone": Color("b0402f"), "legend": Color("7a4fc0"), "finale": Color("8a3fa8"), "gym": Color("8a6a3a")}
const ROLE_TEXT := {"milestone": "CHEFE", "legend": "LENDÁRIO", "finale": "CHEFE FINAL", "gym": "LÍDER"}

var _views: Array[BossView] = []
var _phase_marks := PackedFloat32Array(PHASE_MARKS)
var _poll := 0.0


class BossView:
	var node: Node
	var role := "milestone"
	var name := ""
	var type_labels := PackedStringArray()
	var type_colors := PackedColorArray()
	var hp := -1.0
	var frac := 1.0
	var trail := 1.0
	var hold := 0.0
	var flash := 0.0
	var pct := -1
	var pct_text := ""
	var enter := ENTER_TIME
	## Selo e marcas próprios (Pokémon do líder do ginásio, plano kanto K3: metas "hud_tag" e "hud_marks" do corpo).
	var tag := ""
	var marks := PackedFloat32Array()
	var league_brain: GymMon
	var bars_lost := 0
	var boost := ""
	## Nome do golpe do kit da Liga sob a placa por GymMon.LABEL_S s (plano 2026-12-12-elite-quatro-ataques, P4).
	var move := ""
	var move_on := false


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = TOP
	offset_bottom = TOP + SIZE.y


## Quantos chefes a HUD mostra e o nome de cada um (para os checks).
func shown() -> PackedStringArray:
	var out := PackedStringArray()
	for v in _views:
		out.append(v.name)
	return out


func tick(delta: float) -> void:
	var dirty := false
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		dirty = _sync_list() or dirty
	for v in _views:
		if not is_instance_valid(v.node):
			_poll = 0.0
			continue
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
		if is_instance_valid(v.league_brain) and v.bars_lost != v.league_brain.bars_lost:
			v.bars_lost = v.league_brain.bars_lost
			# Guardião da Estrada Vitória: sem o bônus das barras de quem veio antes dele na Liga ("bar_base").
			var up := roundi((v.league_brain.bar_factor / float(v.league_brain.get_meta("bar_base", 1.0)) - 1.0) * 100.0)
			v.boost = "+%d%% DANO E RITMO" % up if up > 0 else ""
			dirty = true
		if is_instance_valid(v.league_brain) and v.league_brain.kit:
			var on := v.league_brain.move_label_t > 0.0
			if on != v.move_on or (on and v.move != v.league_brain.move_label):
				v.move_on = on
				v.move = v.league_brain.move_label.to_upper()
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
	if dirty:
		queue_redraw()


## Relê o grupo "boss": tira quem morreu ou saiu, acrescenta quem chegou. true se a lista mudou.
func _sync_list() -> bool:
	var changed := false
	for i in range(_views.size() - 1, -1, -1):
		var n: Node = _views[i].node
		if not is_instance_valid(n) or not n.is_inside_tree() or float(n.get("hp")) <= 0.0:
			_views.remove_at(i)
			changed = true
	for node in get_tree().get_nodes_in_group("boss"):
		if not ("hp" in node) or float(node.get("hp")) <= 0.0:
			continue
		var known := false
		for v in _views:
			if v.node == node:
				known = true
		if not known:
			_views.append(_view_of(node))
			changed = true
	if changed:
		offset_bottom = TOP + maxf(SIZE.y, float(_views.size()) * (SIZE.y + GAP))
	return changed


func _view_of(node: Node) -> BossView:
	var v := BossView.new()
	v.node = node
	if node.is_in_group("finale"):
		v.role = "finale"
	elif node.is_in_group("legend"):
		v.role = "legend"
	var dex := int(node.get("dex")) if "dex" in node else 0
	var mon := Stats.mon_of(dex)
	if node.has_meta("hud_tag"):
		v.role = "gym"
		v.tag = str(node.get_meta("hud_tag"))
		v.marks = node.get_meta("hud_marks", PackedFloat32Array())
		var brain := node.get_node_or_null("Gym") as GymMon
		if brain != null and brain.member.bars > 1:
			v.league_brain = brain
	v.name = str(mon.get("name", node.get("mon_name") if "mon_name" in node else "Chefe")).to_upper()
	# Final com nome próprio (Beedrill-rei da Floresta; plano kanto K2): o nome do corpo, não o da espécie.
	if v.role == "finale" and "mon_name" in node and str(node.get("mon_name")) != "":
		v.name = str(node.get("mon_name")).to_upper()
	for t in mon.get("types", []):
		v.type_labels.append(MoveText.type_name(str(t)).to_upper())
		v.type_colors.append(UiIcons.type_color(str(t)))
	return v


func _draw() -> void:
	HudKit.paint(_paint)


## Uma passada (HudKit.pass_id): formas, contornos ou textos.
func _paint() -> void:
	var y := 0.0
	for v in _views:
		var u := 1.0 - v.enter / ENTER_TIME
		draw_set_transform(Vector2(0, roundf(y - (1.0 - u * u) * 12.0)))
		_paint_plate(v)
		y += SIZE.y + GAP
	draw_set_transform(Vector2.ZERO)


func _paint_plate(v: BossView) -> void:
	HudKit.plate(self, Rect2(Vector2.ZERO, SIZE))
	var x := 12.0
	x += HudKit.chip(self, Vector2(x, 8), v.tag if v.tag != "" else str(ROLE_TEXT[v.role]), 8, ROLE_COLOR[v.role], Color.WHITE, 14.0) + 8.0
	HudKit.text(self, UiStyle.bold, Vector2(x, 20), v.name, 12, UiStyle.TEXT, 0, 0)
	x += HudKit.text_width(UiStyle.bold, v.name, 12) + 8.0
	for i in v.type_labels.size():
		x += HudKit.chip(self, Vector2(x, 8), v.type_labels[i], 8, v.type_colors[i].darkened(0.15), Color.WHITE, 14.0) + 4.0
	HudKit.text(self, UiStyle.bold, Vector2(BAR.end.x, 20), v.pct_text, 10, UiStyle.GOLD, 2, 0)
	if v.boost != "":
		HudKit.text(self, UiStyle.bold, Vector2(BAR.end.x - 44.0, 20), v.boost, 8, Color("ff9955"), 2, 0)
	if v.move_on and v.move != "":
		var mw := HudKit.text_width(UiStyle.bold, v.move, 8) + HudKit.PX * 6.0
		HudKit.chip(self, Vector2(roundf((SIZE.x - mw) * 0.5 / HudKit.PX) * HudKit.PX, SIZE.y + HudKit.PX * 2.0), v.move, 8, HudKit.INK.lightened(0.18), Color("ffe2a0"), 14.0)
	if not HudKit.shapes():
		return
	var fill: Color = Color("e0a040") if v.role == "milestone" else (ROLE_COLOR[v.role] as Color).lightened(0.25)
	HudKit.bar(self, BAR, v.frac, v.trail, fill, v.flash / 0.12)
	if v.role != "milestone" and (v.role != "gym" or not v.marks.is_empty()):
		var inner := BAR.grow(-HudKit.PX)
		for mark in (v.marks if v.role == "gym" else _phase_marks):
			var mx := inner.position.x + floorf(inner.size.x * mark / HudKit.PX) * HudKit.PX
			draw_rect(Rect2(mx - HudKit.PX, BAR.position.y - HudKit.PX, HudKit.PX * 3.0, BAR.size.y + HudKit.PX * 2.0), HudKit.INK)
			draw_rect(Rect2(mx, BAR.position.y, HudKit.PX, BAR.size.y), Color("f2e6ff"))
