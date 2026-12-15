extends CanvasLayer

## Tela de comparação de uma captura (plano companheiros-captura, T4; web: run-ui.js showAllyPreview). Abre por cima da
## run parada (estado "capture", árvore pausada) quando a Pokébola segura um Pokémon: o NOVO numa coluna em destaque,
## com a moldura na cor da raridade do vínculo, ao lado das vagas do time (os 0, 1 ou 2 companheiros, ou "vaga livre").
## Cada coluna: retrato animado, nome, tipos, nível, selo do vínculo e IV total; atributos com o IV de cada um em barra
## (no novo, a diferença contra cada companheiro, com seta verde/vermelha); ataques e potenciadores (passando o mouse
## ou com ↑/↓, a ficha com os números do MoveSheet); traits em fichas na cor da raridade, com a descrição.
## Embaixo, num painel só, uma linha "Bônus no jogador" (AllyTeam.preview_bonus) e outra "Reações do time"
## (plano 2026-12-14-reacoes-implementacao): o antes e o depois da ação em foco; as reações vêm dos tipos dos golpes de
## ataque de cada membro (AllySheet.attack_types), não dos tipos da espécie. Depois, os botões de ação.
##
## Contrato (AllyCapture.present e os checks chamam): `open(meta, units)`, sinal `resolved(action, index)` e as escolhas
## `choose_keep()` (vaga livre), `choose_replace(index)` (time cheio) e `choose_release()` (soltar o novo). Os botões e as
## teclas chamam as mesmas. Teclado: ←/→ (A/D) escolhem a ação, ↑/↓ (W/S) percorrem os golpes, Enter/Espaço confirma,
## Esc solta o novo. As teclas são consumidas em _input enquanto a tela está aberta (como no menu de pausa).
## Visual no estilo do menu de pausa: placa de madeira (HudKit.plate), colunas em papel (PaperCard, tinta de PauseTabs),
## pixel art sem suavização. Cores e tempos em data/allies.json, seção "compare". Tudo é montado uma vez em `open`; por
## quadro só os retratos andam e o brilho da moldura pulsa (sem alocar).

signal resolved(action: String, index: int)

const PORTRAIT := 80.0
const LABEL_W := 76.0
const VALUE_W := 56.0
const DELTA_W := 54.0
const SEG := 2.0 ## px de barra por ponto de IV (31 pontos)
const BAR_H := 8.0
const COL_GAP := 14
## Entradas de teclado e cliques ignorados logo depois de abrir (teclas da partida ainda apertadas).
const INPUT_GUARD := 0.35
const KEEP_TINT := Color("7ad36b")
const DANGER := Color("ff8a7a")
const ACT_KEEP := 0
const ACT_REPLACE := 1
const ACT_RELEASE := 2

var _meta: AllyMeta
var _units: Array = []
var _sheets: Array[Dictionary] = [] ## 0 = o novo; 1.. = os do time, na ordem
var _full := false
var _done := false
var _age := 0.0
var _cfg: Dictionary = {}
var _bond_colors: Array[Color] = []
var _trait_colors: Array[Color] = []

var _root: Control
var _dim: ColorRect
var _stage: Control
var _title: Control
var _slots: Array[Control] = [] ## cartões que entram animados (novo + vagas)
var _tags: Array[Label] = [] ## etiqueta dinâmica de cada coluna (ENTRA, SAI, SOLTO)
var _member_deltas: Array = [] ## por companheiro: Array[Control] das diferenças na coluna do novo
var _sprites: Array[PmdSprite] = []
var _halo: Control
var _halo_t := 0.0
var _actions: Array[Button] = []
var _action_kind: PackedInt32Array = PackedInt32Array()
var _action_index: PackedInt32Array = PackedInt32Array()
var _action_text: Array[String] = []
var _bonus_lines: Array = [] ## por ação: Array[Dictionary] {label, now, after, dir}
var _sel := 0
var _bonus_title: Label
var _bonus_flow: HFlowContainer
var _react_lines: Array = [] ## por ação: Array[Dictionary] {r, state: 1 ganha, -1 perde, 0 fica}
var _react_title: Label
var _react_flow: HFlowContainer
var _move_btns: Array[Button] = []
var _move_data: Array[Dictionary] = []
var _move_sel := -1
var _move_calm: StyleBoxFlat
var _move_hot: StyleBoxFlat
var _sheet_box: PanelContainer
var _sheet_col: VBoxContainer
var _anim: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60


func open(meta: AllyMeta, units: Array) -> void:
	_meta = meta
	_units = units
	_full = units.size() >= AllyTeam.max_allies()
	_done = false
	_age = 0.0
	_load_cfg()
	_sheets.clear()
	_sheets.append(AllySheet.of(meta))
	for u in units:
		_sheets.append(AllySheet.of(u))
	_build_actions_data()
	_build()
	_select_action(0)
	_enter()


# ---------------------------------------------------------------- escolhas (contrato)

## Ficar com o novo numa vaga livre (não faz nada com o time cheio).
func choose_keep() -> void:
	if _done or _full:
		return
	_done = true
	resolved.emit("keep", -1)


## Trocar o companheiro `index` pelo novo (só com o time cheio).
func choose_replace(index: int) -> void:
	if _done or not _full or index < 0 or index >= _units.size():
		return
	_done = true
	resolved.emit("replace", index)


## Soltar o novo (ele ainda vai para a coleção no fim da run).
func choose_release() -> void:
	if _done:
		return
	_done = true
	resolved.emit("release", -1)


## A ação em foco (para checks e capturas): "keep", "replace:0", "replace:1" ou "release".
func focused_action() -> String:
	if _sel < 0 or _sel >= _actions.size():
		return ""
	match _action_kind[_sel]:
		ACT_KEEP:
			return "keep"
		ACT_REPLACE:
			return "replace:%d" % _action_index[_sel]
	return "release"


## Põe o foco na ação `i` (teclado, mouse e capturas).
func focus_action(i: int) -> void:
	_select_action(i)


## Mostra a ficha do golpe `i` (na ordem das colunas; -1 esconde).
func focus_move(i: int) -> void:
	_show_move(i)


func _apply(i: int) -> void:
	match _action_kind[i]:
		ACT_KEEP:
			choose_keep()
		ACT_REPLACE:
			choose_replace(_action_index[i])
		_:
			choose_release()


# ---------------------------------------------------------------- dados

func _load_cfg() -> void:
	_cfg = AllyRoll.data().get("compare", {})
	_bond_colors.clear()
	for c in (_cfg.get("bond_colors", []) as Array):
		_bond_colors.append(Color(str(c)))
	_trait_colors.clear()
	for c in (_cfg.get("trait_colors", []) as Array):
		_trait_colors.append(Color(str(c)))


func _bond_color(bond: int) -> Color:
	return _bond_colors[clampi(bond, 0, _bond_colors.size() - 1)] if not _bond_colors.is_empty() else Color.WHITE


func _trait_color(rarity: int) -> Color:
	return _trait_colors[clampi(rarity, 0, _trait_colors.size() - 1)] if not _trait_colors.is_empty() else Color.WHITE


## As ações da tela e, para cada uma, as linhas "agora → depois" do bônus no jogador.
func _build_actions_data() -> void:
	_action_kind = PackedInt32Array()
	_action_index = PackedInt32Array()
	_action_text.clear()
	_bonus_lines.clear()
	_react_lines.clear()
	var me := AllySheet.player_attack_types(get_tree())
	var team_types: Array = [me]
	for k in _units.size():
		team_types.append(AllySheet.attack_types(_sheets[k + 1]["attacks"]))
	var new_types := AllySheet.attack_types(_sheets[0]["attacks"])
	var react_now := Reactions.team_reactions(team_types)
	var team := AllyTeam.of(get_tree())
	var now := AllyBonus.total(_units)
	var new_name := str(_sheets[0]["name"])
	if not _full:
		_action_kind.append(ACT_KEEP)
		_action_index.append(-1)
		_action_text.append("Ficar com %s" % new_name)
		_bonus_lines.append(_bonus_diff(now, team.preview_bonus(_meta, -1) if team else now))
		_react_lines.append(_react_diff(react_now, Reactions.team_reactions(team_types + [new_types])))
	else:
		for i in _units.size():
			_action_kind.append(ACT_REPLACE)
			_action_index.append(i)
			_action_text.append("Trocar %s por %s" % [str(_sheets[i + 1]["name"]), new_name])
			_bonus_lines.append(_bonus_diff(now, team.preview_bonus(_meta, i) if team else now))
			var swapped := team_types.duplicate()
			swapped[i + 1] = new_types
			_react_lines.append(_react_diff(react_now, Reactions.team_reactions(swapped)))
	_action_kind.append(ACT_RELEASE)
	_action_index.append(-1)
	_action_text.append("Soltar %s" % new_name)
	_bonus_lines.append(_bonus_diff(now, now))
	_react_lines.append(_react_diff(react_now, react_now))


## Reações de agora contra as de depois: as que ficam, as que entram e as que saem, na ordem de data.reactions.
func _react_diff(before: Array[Dictionary], after: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var had := {}
	for r in before:
		had[r["id"]] = true
	var has := {}
	for r in after:
		has[r["id"]] = true
	for r: Dictionary in Reactions.data().get("reactions", []):
		var a := had.has(r["id"])
		var b := has.has(r["id"])
		if a or b:
			out.append({"r": r, "state": 0 if a == b else (1 if b else -1)})
	return out


## Linhas de reação da ação `i` (para os checks): [{id, state}].
func reaction_diff(i: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if i >= 0 and i < _react_lines.size():
		for line: Dictionary in _react_lines[i]:
			out.append({"id": str((line["r"] as Dictionary)["id"]), "state": int(line["state"])})
	return out


func _bonus_diff(a: AllyBonus, b: AllyBonus) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_line(out, "Vida", a.hp, b.hp, "")
	_line(out, "Dano", (a.atk - 1.0) * 100.0, (b.atk - 1.0) * 100.0, "%")
	_line(out, "Velocidade", (a.spd - 1.0) * 100.0, (b.spd - 1.0) * 100.0, "%")
	_line(out, "Recarga", (a.cd - 1.0) * 100.0, (b.cd - 1.0) * 100.0, "%", true)
	_line(out, "Área", (a.area - 1.0) * 100.0, (b.area - 1.0) * 100.0, "%")
	_line(out, "Experiência", (a.xp - 1.0) * 100.0, (b.xp - 1.0) * 100.0, "%")
	_line(out, "Moedas", (a.coins - 1.0) * 100.0, (b.coins - 1.0) * 100.0, "%")
	_line(out, "Redução de dano", a.dr * 100.0, b.dr * 100.0, "%")
	_line(out, "Crítico", a.crit * 100.0, b.crit * 100.0, "%")
	_line(out, "Projéteis", float(a.shots), float(b.shots), "")
	_line(out, "Orbes", float(a.orbit), float(b.orbit), "")
	for spec: Array in [["type_atk", "Dano %s"], ["type_def", "Defesa contra %s"]]:
		var ma: Dictionary = a.get(str(spec[0]))
		var mb: Dictionary = b.get(str(spec[0]))
		var keys: Array = ma.keys()
		for k in mb.keys():
			if not keys.has(k):
				keys.append(k)
		for k in keys:
			_line(out, str(spec[1]) % MoveText.type_name(str(k)), float(ma.get(k, 0.0)) * 100.0, float(mb.get(k, 0.0)) * 100.0, "%")
	if not a.learn.is_empty() or not b.learn.is_empty():
		var na := _learn_names(a.learn)
		var nb := _learn_names(b.learn)
		var dir := signi(b.learn.size() - a.learn.size())
		if na != nb and dir == 0:
			dir = 2 # troca de golpe: só diferente
		out.append({"label": "Tutor", "now": na, "after": nb, "dir": dir})
	return out


func _line(out: Array[Dictionary], label: String, a: float, b: float, unit: String, low_good := false) -> void:
	if absf(a) < 0.05 and absf(b) < 0.05:
		return
	var ia := roundi(a)
	var ib := roundi(b)
	var dir := 0
	if ib != ia:
		dir = (1 if ib < ia else -1) if low_good else (1 if ib > ia else -1)
	out.append({"label": label, "now": _signed(ia, unit), "after": _signed(ib, unit), "dir": dir})


static func _signed(v: int, unit: String) -> String:
	if v == 0:
		return "0" + unit
	return ("+%d" % v if v > 0 else "%d" % v) + unit


static func _learn_names(learn: Dictionary) -> String:
	if learn.is_empty():
		return "nenhum"
	var book: Dictionary = (load("res://scripts/level_offer.gd") as GDScript).call("_moves_book")
	var names: PackedStringArray = []
	for id in learn.keys():
		names.append(str((book.get(id, {}) as Dictionary).get("name", id)))
	return ", ".join(names)


# ---------------------------------------------------------------- quadro

func _process(delta: float) -> void:
	_age += delta
	for s in _sprites:
		s.advance(delta)
	if _halo:
		var period := float(_cfg.get("halo_period", 1.6))
		_halo_t = fmod(_halo_t + delta / maxf(0.1, period), 1.0)
		_halo.modulate.a = 0.55 + 0.45 * sin(_halo_t * TAU)


func _input(event: InputEvent) -> void:
	if _done or _root == null:
		return
	var key := event as InputEventKey
	if key == null:
		return
	get_viewport().set_input_as_handled()
	if not key.pressed:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	match code:
		KEY_LEFT, KEY_A, KEY_Q:
			_select_action(_sel - 1)
		KEY_RIGHT, KEY_D, KEY_E, KEY_TAB:
			_select_action(_sel + 1)
		KEY_UP, KEY_W:
			_step_move(-1)
		KEY_DOWN, KEY_S:
			_step_move(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not key.echo and _age >= INPUT_GUARD:
				_apply(_sel)
		KEY_ESCAPE:
			if not key.echo and _age >= INPUT_GUARD:
				choose_release()


func _enter() -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	var t_in := float(_cfg.get("in_time", 0.24))
	var stagger := float(_cfg.get("stagger", 0.08))
	var slide := float(_cfg.get("slide", 28.0))
	_dim.modulate.a = 0.0
	_title.modulate.a = 0.0
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_dim, "modulate:a", 1.0, t_in)
	_anim.tween_property(_title, "modulate:a", 1.0, t_in)
	for i in _slots.size():
		var card := _slots[i]
		card.modulate.a = 0.0
		card.position.y = slide
		var delay := stagger * float(i)
		_anim.tween_property(card, "modulate:a", 1.0, t_in).set_delay(delay)
		_anim.tween_property(card, "position:y", 0.0, t_in * 1.4).set_delay(delay) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build() -> void:
	_root = Control.new()
	_root.name = "Raiz"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.03, 0.02, 0.78)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)
	# O quadro fica no palco centrado; _stage desliza dentro dele nas animações.
	var frame := UiStyle.stage()
	_root.add_child(frame)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_stage)
	var board := Plate.new()
	board.name = "Quadro"
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.offset_left = 14
	board.offset_right = -14
	board.offset_top = 8
	board.offset_bottom = -8
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.add_child(board)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)
	_title = _title_row()
	col.add_child(_title)
	var cols := HBoxContainer.new()
	cols.name = "Colunas"
	cols.add_theme_constant_override("separation", COL_GAP)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(cols)
	_move_calm = UiStyle.box(Color(PauseTabs.WELL, 0.0), Color(PauseTabs.WELL_EDGE, 0.0), 2, 0)
	_move_hot = UiStyle.box(PauseTabs.WELL, PauseTabs.INK, 2, 0)
	_slots.clear()
	_tags.clear()
	_member_deltas.clear()
	for i in _units.size():
		_member_deltas.append([] as Array[Control])
	cols.add_child(_column_slot(_sheets[0], 0, true))
	for i in AllyTeam.max_allies():
		if i < _units.size():
			cols.add_child(_column_slot(_sheets[i + 1], i + 1, false))
		else:
			cols.add_child(_empty_slot(i))
	col.add_child(_bonus_strip())
	col.add_child(_action_row())
	_build_sheet_popup()


func _title_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(PauseTabs.icon(UiIcons.stat_icon("ball"), 32.0))
	var legend := _meta != null and _meta.bond >= 3
	var title := UiStyle.label("COMPANHEIRO LENDÁRIO!" if legend else "NOVO COMPANHEIRO!", UiStyle.bold, 24,
			_bond_color(3) if legend else UiStyle.GOLD)
	title.add_theme_color_override("font_outline_color", UiStyle.SHADE)
	title.add_theme_constant_override("outline_size", 6)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var sub := UiStyle.label("Compare com o seu time · %d/%d" % [_units.size(), AllyTeam.max_allies()], UiStyle.regular, 12, UiStyle.MUTED)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sub)
	var note := PanelContainer.new()
	var style := UiStyle.box(UiStyle.PANEL_HI, UiStyle.EDGE_HI, 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	note.add_theme_stylebox_override("panel", style)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(UiStyle.label("Mesmo soltando, ele vai para a sua coleção no fim da run.", UiStyle.regular, 11, UiStyle.TEXT))
	row.add_child(note)
	return row


# ---------------------------------------------------------------- colunas

## Vaga da coluna: o cartão (animado) por cima do brilho da moldura (só o novo).
func _column_slot(sheet: Dictionary, col: int, is_new: bool) -> Control:
	var slot := Control.new()
	slot.name = "Coluna%d" % col
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := _bond_color(int(sheet["bond"]))
	var card := Control.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(card)
	if is_new:
		var halo := Halo.new()
		halo.tint = tint
		halo.set_anchors_preset(Control.PRESET_FULL_RECT)
		halo.offset_left = -5
		halo.offset_right = 5
		halo.offset_top = -5
		halo.offset_bottom = 5
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(halo)
		_halo = halo
	var paper := PaperCard.new()
	paper.tape = is_new
	paper.accent = tint
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.add_child(paper)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(pad)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(body)
	body.add_child(_head(sheet, col, is_new, tint))
	body.add_child(_rule())
	body.add_child(_stats_block(sheet, is_new))
	body.add_child(_rule())
	body.add_child(_moves_block(sheet))
	body.add_child(_rule())
	body.add_child(_traits_block(sheet))
	_slots.append(card)
	return slot


func _empty_slot(i: int) -> Control:
	var slot := Control.new()
	slot.name = "Vaga%d" % i
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := Control.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(card)
	var ghost := EmptySlot.new()
	ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(ghost)
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 8)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(center)
	var plus := UiStyle.label("+", UiStyle.bold, 40, Color(UiStyle.MUTED, 0.7))
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(plus)
	var head := UiStyle.label("VAGA LIVRE", UiStyle.bold, 16, UiStyle.MUTED)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(head)
	var hint := UiStyle.label("Ficando com ele, o novo entra aqui.", UiStyle.regular, 11, Color(UiStyle.MUTED, 0.8))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(hint)
	var tag := UiStyle.label("", UiStyle.bold, 12, UiStyle.GOLD)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(tag)
	_tags.append(tag)
	_slots.append(card)
	return slot


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = PauseTabs.FAINT
	r.custom_minimum_size = Vector2(0, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Cabeçalho: retrato animado, etiqueta (capturado agora / no time), nome, tipos, nível, vínculo e IV.
func _head(sheet: Dictionary, col: int, is_new: bool, tint: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait(int(sheet["dex"]), tint))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)
	if is_new:
		top.add_child(_chip("NOVO!", tint, PauseTabs.INK))
	else:
		top.add_child(_chip("NO TIME · %d" % col, PauseTabs.WELL, PauseTabs.INK, PauseTabs.WELL_EDGE))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	var tag := UiStyle.label("", UiStyle.bold, 12, PauseTabs.GOOD)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(tag)
	_tags.append(tag)
	var name_lbl := UiStyle.label(str(sheet["name"]).to_upper(), UiStyle.bold, 17, PauseTabs.INK)
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.custom_minimum_size = Vector2(60, 0)
	info.add_child(name_lbl)
	var types := HBoxContainer.new()
	types.add_theme_constant_override("separation", 4)
	types.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(types)
	for t in (sheet["types"] as Array):
		var tc := UiIcons.type_color(str(t))
		types.add_child(_chip(MoveText.type_name(str(t)).to_upper(), tc.darkened(0.2), Color.WHITE, tc.darkened(0.55)))
	var lv := UiStyle.label("NV %d" % int(sheet["level"]), UiStyle.bold, 12, PauseTabs.HEAD)
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	types.add_child(lv)
	var bond_row := HBoxContainer.new()
	bond_row.add_theme_constant_override("separation", 6)
	bond_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(bond_row)
	bond_row.add_child(_chip("VÍNCULO " + str(sheet["bond_name"]).to_upper(), tint, PauseTabs.INK))
	var iv := UiStyle.label("IV %d%%" % int(sheet["iv_pct"]), UiStyle.bold, 12, _iv_color(int(sheet["iv_pct"]) * 31.0 / 100.0))
	iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bond_row.add_child(iv)
	return row


## Nicho escuro com o Pokémon animado (folha Idle de frente, escala inteira que cabe).
func _portrait(dex: int, tint: Color) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_HI, PauseTabs.INK, 2, 0))
	frame.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(stage)
	var glow := ColorRect.new()
	glow.color = Color(tint, 0.16)
	glow.position = Vector2(2, PORTRAIT * 0.5)
	glow.size = Vector2(PORTRAIT - 4, PORTRAIT * 0.5 - 2)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(glow)
	var ground := ColorRect.new()
	ground.color = Color(0, 0, 0, 0.32)
	ground.position = Vector2(PORTRAIT * 0.5 - 20, PORTRAIT - 18)
	ground.size = Vector2(40, 6)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(ground)
	var holder := Node2D.new()
	holder.position = Vector2(PORTRAIT * 0.5, PORTRAIT - 14)
	stage.add_child(holder)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	var book: Dictionary = (parsed as Dictionary).get(str(dex), {}) if parsed is Dictionary else {}
	if book.is_empty() or not ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % dex):
		return frame
	var sprite := PmdSprite.new()
	holder.add_child(sprite)
	sprite.use_line(dex, book)
	sprite.facing = 0
	var frame_h := float((book.get("Idle", {}) as Dictionary).get("h", 32))
	# As folhas do PMD têm muita folga em volta do corpo: arredonda para a escala inteira mais perto.
	var k := clampf(roundf(PORTRAIT * 1.45 / frame_h), 1.0, 3.0)
	holder.scale = Vector2.ONE * k / PmdSprite.ART
	_sprites.append(sprite)
	return frame


## Atributos: valor, IV em barra e (no novo) a diferença contra cada companheiro.
func _stats_block(sheet: Dictionary, is_new: bool) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	var title := PauseTabs.section("Atributos")
	title.custom_minimum_size = Vector2(LABEL_W + VALUE_W + 4.0, 0)
	head.add_child(title)
	var iv_head := UiStyle.label("IV", UiStyle.bold, 10, PauseTabs.SOFT)
	iv_head.custom_minimum_size = Vector2(SEG * 31.0 + 26.0, 0)
	iv_head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(iv_head)
	if is_new:
		for m in _units.size():
			var vs := UiStyle.label("VS %d" % (m + 1), UiStyle.bold, 10, PauseTabs.SOFT)
			vs.custom_minimum_size = Vector2(DELTA_W, 0)
			vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(vs)
			(_member_deltas[m] as Array).append(vs)
	var stats: Dictionary = sheet["stats"]
	var iv: PackedInt32Array = sheet["iv"]
	for k in AllySheet.STAT_KEYS.size():
		var key := AllySheet.STAT_KEYS[k]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		var name_lbl := PauseTabs.body(AllySheet.STAT_NAMES[k], 12, PauseTabs.INK, false)
		name_lbl.custom_minimum_size = Vector2(LABEL_W, 0)
		row.add_child(name_lbl)
		# Ataque e Ataque esp. são fatores (×1,23); os outros, números inteiros.
		var factor := key == "pa" or key == "sa"
		var value := float(stats[key])
		var v := UiStyle.label(_stat_text(value, factor), UiStyle.bold, 13, PauseTabs.INK)
		v.custom_minimum_size = Vector2(VALUE_W, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		var bar := IvBar.new()
		bar.value = iv[k] if k < iv.size() else 0
		bar.fill = _iv_color(float(bar.value))
		bar.custom_minimum_size = Vector2(SEG * 31.0 + 4.0, BAR_H + 4.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var ivn := UiStyle.label(str(bar.value), UiStyle.bold, 10, PauseTabs.SOFT)
		ivn.custom_minimum_size = Vector2(18, 0)
		ivn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ivn)
		if is_new:
			for m in _units.size():
				var other := float((_sheets[m + 1]["stats"] as Dictionary)[key])
				var d := Delta.new()
				d.set_diff(value - other, factor)
				d.custom_minimum_size = Vector2(DELTA_W, 16)
				d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				d.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(d)
				(_member_deltas[m] as Array).append(d)
	return box


func _stat_text(v: float, factor: bool) -> String:
	return ("×%.2f" % v).replace(".", ",") if factor else str(roundi(v))


## Cor da barra de IV pela nota (0–31): vermelho de papel → laranja → verde.
func _iv_color(v: float) -> Color:
	var f := clampf(v / 31.0, 0.0, 1.0)
	if f < 0.5:
		return PauseTabs.BAD.lerp(PauseTabs.HEAD, f * 2.0)
	return PauseTabs.HEAD.lerp(PauseTabs.GOOD, (f - 0.5) * 2.0)


## Ataques e potenciadores lado a lado: emblema, nome e nível em pontos; a ficha aparece no foco.
func _moves_block(sheet: Dictionary) -> Control:
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for spec: Array in [["Ataques", sheet["attacks"], Color("c23a4b")], ["Potenciadores", sheet["buffs"], Color("3a7ac2")]]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = 1.0
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(col)
		col.add_child(PauseTabs.section(str(spec[0]), spec[2] as Color))
		var moves: Array = spec[1]
		if moves.is_empty():
			var none := PauseTabs.body("Nenhum", 13, PauseTabs.FAINT, false)
			none.custom_minimum_size = Vector2(0, 30)
			col.add_child(none)
		for move in moves:
			col.add_child(_move_row(move as Dictionary))
	return grid


func _move_row(move: Dictionary) -> Control:
	var type_id := str(move.get("type", "normal"))
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 30)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, _move_calm)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 2
	row.offset_right = -3
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiStyle.box(UiIcons.type_color(type_id).darkened(0.35), PauseTabs.INK, 2, 0))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(PauseTabs.icon(UiIcons.emblem(type_id, str(move.get("kind", ""))), 22.0))
	row.add_child(badge)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 1)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var name_lbl := UiStyle.label(str(move.get("name", "")).to_upper(), UiStyle.bold, 10, PauseTabs.INK)
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.custom_minimum_size = Vector2(20, 0)
	text.add_child(name_lbl)
	text.add_child(_pips(int(move.get("lvl", 1)), int(move.get("max_lvl", 5)), UiIcons.type_color(type_id)))
	var i := _move_btns.size()
	b.mouse_entered.connect(_show_move.bind(i))
	b.mouse_exited.connect(_on_move_exit.bind(i))
	_move_btns.append(b)
	_move_data.append(move)
	return b


func _pips(lvl: int, top: int, tint: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in top:
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(6, 6)
		dot.color = tint.darkened(0.15) if k < lvl else PauseTabs.WELL_EDGE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
	return row


## Traits: ficha na cor da raridade, nome em negrito, raridade à direita e a descrição com o valor.
func _traits_block(sheet: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var traits: Array = sheet["traits"]
	box.add_child(PauseTabs.section("Traits · %d" % traits.size(), Color("8a4ab8")))
	var names: Array = AllyRoll.data()["trait_rarity"]["names"]
	for t: AllyTrait in traits:
		var tint := _trait_color(t.rarity)
		var chip := PanelContainer.new()
		var style := UiStyle.box(tint.lerp(PaperCard.PAPER, 0.62), tint.darkened(0.35), 2, 0).duplicate() as StyleBoxFlat
		style.border_width_left = 6
		style.border_color = tint.darkened(0.25)
		style.content_margin_left = 8
		style.content_margin_right = 6
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		chip.add_theme_stylebox_override("panel", style)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(chip)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		var n := UiStyle.label(AllyRoll.trait_name(t).to_upper(), UiStyle.bold, 10, PauseTabs.INK)
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.custom_minimum_size = Vector2(20, 0)
		top.add_child(n)
		var r := UiStyle.label(str(names[clampi(t.rarity, 0, names.size() - 1)]).to_upper(), UiStyle.bold, 9, tint.darkened(0.55))
		top.add_child(r)
		v.add_child(PauseTabs.body(AllyRoll.trait_desc(t), 11, PauseTabs.INK.lightened(0.15), false))
	if traits.is_empty():
		box.add_child(PauseTabs.body("Nenhuma", 13, PauseTabs.FAINT, false))
	return box


## Etiqueta de cor com borda de tinta.
func _chip(text: String, fill: Color, ink: Color, edge: Color = PauseTabs.INK) -> Control:
	var box := PanelContainer.new()
	var style := UiStyle.box(fill, edge, 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UiStyle.label(text, UiStyle.bold, 10, ink))
	return box


# ---------------------------------------------------------------- bônus e ações

func _bonus_strip() -> Control:
	var panel := PanelContainer.new()
	var style := UiStyle.box(Color(UiStyle.PANEL_HI, 0.9), UiStyle.EDGE_HI, 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(0, 62)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.name = "Resumo"
	# Uma linha para o bônus e outra para as reações, cada título na mesma corrente das suas fichas: as duas cabem na
	# altura que o bônus sozinho ocupava (a coluna com 4 traits não tem folga).
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	_bonus_flow = HFlowContainer.new()
	_bonus_flow.add_theme_constant_override("h_separation", 8)
	_bonus_flow.add_theme_constant_override("v_separation", 4)
	_bonus_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_bonus_flow)
	_bonus_title = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_bonus_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_react_flow = HFlowContainer.new()
	_react_flow.name = "Reacoes"
	_react_flow.add_theme_constant_override("h_separation", 8)
	_react_flow.add_theme_constant_override("v_separation", 4)
	_react_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_react_flow)
	_react_title = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_react_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return panel


func _paint_bonus(i: int) -> void:
	if _bonus_title.get_parent() != null:
		_bonus_title.get_parent().remove_child(_bonus_title)
	for c in _bonus_flow.get_children():
		_bonus_flow.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.custom_minimum_size = Vector2(0, 22)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(PauseTabs.icon(UiIcons.stat_icon("fist"), 20.0))
	var title := UiStyle.label("BÔNUS NO JOGADOR", UiStyle.bold, 12, UiStyle.GOLD)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	head.add_child(_bonus_title)
	_bonus_flow.add_child(head)
	var lines: Array[Dictionary] = _bonus_lines[i]
	var kind := _action_kind[i]
	_paint_reactions(i)
	_bonus_title.text = "· agora > depois"
	if lines.is_empty():
		var none := UiStyle.label("Nenhum bônus de trait agora nem depois.", UiStyle.regular, 11, UiStyle.MUTED)
		none.custom_minimum_size = Vector2(0, 22)
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_bonus_flow.add_child(none)
		return
	if kind == ACT_RELEASE:
		_bonus_title.text = "· fica como está"
	for line in lines:
		_bonus_flow.add_child(_bonus_chip(line, kind == ACT_RELEASE))


## Reações do time da ação `i`: uma ficha por reação, ganha (+, verde), perdida (−, vermelha) ou mantida, só com o nome
## para caber numa linha (a tela já é densa). A descrição fica na dica do mouse; a aba Companheiros da pausa e o aviso
## da HUD também a mostram.
func _paint_reactions(i: int) -> void:
	if _react_title.get_parent() != null:
		_react_title.get_parent().remove_child(_react_title)
	for c in _react_flow.get_children():
		_react_flow.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.custom_minimum_size = Vector2(0, 22)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(ReactGem.make(UiStyle.GOLD))
	var title := UiStyle.label("REAÇÕES DO TIME", UiStyle.bold, 12, UiStyle.GOLD)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	head.add_child(_react_title)
	_react_flow.add_child(head)
	var lines: Array[Dictionary] = _react_lines[i] if i < _react_lines.size() else ([] as Array[Dictionary])
	var gain := 0
	var lose := 0
	var keep := 0
	for line in lines:
		match int(line["state"]):
			1:
				gain += 1
			-1:
				lose += 1
			_:
				keep += 1
	if _action_kind[i] == ACT_RELEASE:
		_react_title.text = "· fica"
	else:
		_react_title.text = "· %d > %d" % [keep + lose, keep + gain]
	if lines.is_empty():
		var none := UiStyle.label("Nenhuma: os golpes de ataque do time são todos da mesma família.", UiStyle.regular, 11, UiStyle.MUTED)
		none.custom_minimum_size = Vector2(0, 22)
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_react_flow.add_child(none)
		return
	# Primeiro o que muda (ganha, perde), depois o que fica.
	for want: int in [1, -1, 0]:
		for line in lines:
			if int(line["state"]) == want:
				_react_flow.add_child(_react_chip(line["r"] as Dictionary, want))


func _react_chip(r: Dictionary, state: int) -> Control:
	var box := PanelContainer.new()
	var edge := UiStyle.EDGE if state == 0 else (UiStyle.GREEN if state == 1 else UiStyle.RED)
	var style := UiStyle.box(UiStyle.PANEL, Color(edge, 0.85), 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 6
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.tooltip_text = "%s: %s" % [str(r["name"]), str(r["desc"])]
	box.custom_minimum_size = Vector2(0, 22)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var tint := Color(str(r.get("color", "#ffffff")))
	if state != 0:
		row.add_child(UiStyle.label("+" if state == 1 else "−", UiStyle.bold, 12, UiStyle.GREEN if state == 1 else UiStyle.RED))
	row.add_child(ReactGem.make(tint))
	var name_col := tint.lightened(0.15) if state >= 0 else Color(tint, 0.6)
	row.add_child(UiStyle.label(str(r["name"]).to_upper(), UiStyle.bold, 11, name_col))
	return box


func _bonus_chip(line: Dictionary, same: bool) -> Control:
	var dir := int(line["dir"])
	var box := PanelContainer.new()
	var edge := UiStyle.EDGE if dir == 0 else (UiStyle.GREEN if dir == 1 else (UiStyle.RED if dir == -1 else UiStyle.GOLD))
	var style := UiStyle.box(UiStyle.PANEL, Color(edge, 0.85), 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(0, 22)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	row.add_child(UiStyle.label(str(line["label"]).to_upper(), UiStyle.bold, 10, UiStyle.MUTED))
	if same or dir == 0:
		row.add_child(UiStyle.label(str(line["after"]), UiStyle.bold, 12, UiStyle.TEXT))
		return box
	row.add_child(UiStyle.label(str(line["now"]), UiStyle.bold, 12, Color(UiStyle.TEXT, 0.6)))
	row.add_child(UiStyle.label(">", UiStyle.bold, 12, UiStyle.MUTED))
	var col := UiStyle.GREEN if dir == 1 else (UiStyle.RED if dir == -1 else UiStyle.GOLD)
	row.add_child(UiStyle.label(str(line["after"]), UiStyle.bold, 12, col))
	return box


func _action_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint := UiStyle.label("←→ escolher   ↑↓ golpes   Enter confirmar   Esc soltar o novo", UiStyle.regular, 11, UiStyle.MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	_actions.clear()
	for i in _action_kind.size():
		var title := ""
		var sub := ""
		var tint := UiStyle.GOLD
		var solid := true
		match _action_kind[i]:
			ACT_KEEP:
				title = "FICAR COM ELE"
				sub = "entra no time (%d/%d)" % [_units.size() + 1, AllyTeam.max_allies()]
				tint = KEEP_TINT
			ACT_REPLACE:
				title = "TROCAR " + str(_sheets[_action_index[i] + 1]["name"]).to_upper()
				sub = "por " + str(_sheets[0]["name"])
			_:
				title = "SOLTAR O NOVO" if _full else "SOLTAR"
				sub = "fica com os dois" if _full else "não entra no time"
				tint = DANGER
				solid = false
		var b := _action_button(title, sub, tint, solid)
		b.name = "Acao%d" % i
		b.pressed.connect(_on_action_pressed.bind(i))
		b.mouse_entered.connect(_select_action.bind(i))
		row.add_child(b)
		_actions.append(b)
	return row


func _on_action_pressed(i: int) -> void:
	if _age < INPUT_GUARD:
		return
	_apply(i)


func _action_button(title: String, sub: String, tint: Color, solid: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(maxf(196.0, HudKit.text_width(UiStyle.bold, title, 13) + 28.0), 50)
	var calm := UiStyle.box(tint.darkened(0.18) if solid else Color(0, 0, 0, 0.25), tint.darkened(0.4) if solid else Color(tint, 0.6), 2, 0).duplicate() as StyleBoxFlat
	calm.border_width_bottom = 5
	var hot := calm.duplicate() as StyleBoxFlat
	hot.border_color = Color.WHITE
	hot.set_border_width_all(3)
	hot.border_width_bottom = 5
	hot.bg_color = tint.lightened(0.12) if solid else Color(tint, 0.18)
	b.add_theme_stylebox_override("normal", calm)
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8
	v.offset_right = -8
	v.offset_bottom = -3
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ink := HudKit.INK if solid else tint
	var t := UiStyle.label(title, UiStyle.bold, 13, ink)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var s := UiStyle.label(sub, UiStyle.regular, 10, Color(HudKit.INK, 0.75) if solid else UiStyle.MUTED)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(s)
	return b


## Foco na ação `i`: botão, bônus de antes/depois e as etiquetas das colunas (quem entra, quem sai).
func _select_action(i: int) -> void:
	if _actions.is_empty():
		return
	_sel = posmod(i, _actions.size())
	_actions[_sel].grab_focus()
	_paint_bonus(_sel)
	var kind := _action_kind[_sel]
	var out := _action_index[_sel] if kind == ACT_REPLACE else -1
	# Etiquetas: coluna 0 = novo; 1..n = time; depois as vagas livres.
	for c in _tags.size():
		var tag := _tags[c]
		tag.text = ""
	if _tags.is_empty():
		return
	_tags[0].text = "SOLTO" if kind == ACT_RELEASE else "ENTRA"
	_tags[0].add_theme_color_override("font_color", PauseTabs.BAD if kind == ACT_RELEASE else PauseTabs.GOOD)
	if out >= 0 and out + 1 < _tags.size():
		_tags[out + 1].text = "SAI"
		_tags[out + 1].add_theme_color_override("font_color", PauseTabs.BAD)
	if kind == ACT_KEEP and _units.size() + 1 < _tags.size():
		_tags[_units.size() + 1].text = "ELE ENTRA AQUI"
	for m in _member_deltas.size():
		var on := kind != ACT_REPLACE or m == out
		for d: Control in (_member_deltas[m] as Array):
			d.modulate.a = 1.0 if on else 0.35
	for c in _slots.size():
		var dim := (c == 0 and kind == ACT_RELEASE) or (c >= 1 and c - 1 == out)
		for child in _slots[c].get_children():
			(child as CanvasItem).modulate = Color(0.82, 0.78, 0.74) if dim else Color.WHITE


# ---------------------------------------------------------------- ficha do golpe

func _build_sheet_popup() -> void:
	_sheet_box = PanelContainer.new()
	_sheet_box.name = "FichaGolpe"
	var style := UiStyle.box(PaperCard.PAPER, PaperCard.INK, 3, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 0
	style.shadow_offset = Vector2(3, 4)
	_sheet_box.add_theme_stylebox_override("panel", style)
	_sheet_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_box.visible = false
	_root.add_child(_sheet_box)
	_sheet_col = VBoxContainer.new()
	_sheet_col.add_theme_constant_override("separation", 3)
	_sheet_col.custom_minimum_size = Vector2(300, 0)
	_sheet_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_box.add_child(_sheet_col)


func _step_move(dir: int) -> void:
	if _move_btns.is_empty():
		return
	if _move_sel < 0:
		_show_move(0 if dir > 0 else _move_btns.size() - 1)
	else:
		var n := _move_sel + dir
		_show_move(n if n >= 0 and n < _move_btns.size() else -1)


func _on_move_exit(i: int) -> void:
	if _move_sel == i:
		_show_move(-1)


func _show_move(i: int) -> void:
	if _move_sel >= 0 and _move_sel < _move_btns.size():
		_move_btns[_move_sel].add_theme_stylebox_override("normal", _move_calm)
	_move_sel = i if i >= 0 and i < _move_btns.size() else -1
	if _move_sel < 0:
		_sheet_box.visible = false
		return
	var b := _move_btns[_move_sel]
	b.add_theme_stylebox_override("normal", _move_hot)
	var move := _move_data[_move_sel]
	for c in _sheet_col.get_children():
		_sheet_col.remove_child(c)
		c.queue_free()
	var type_id := str(move.get("type", "normal"))
	var tint := UiIcons.type_color(type_id)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(PauseTabs.icon(UiIcons.emblem(type_id, str(move.get("kind", ""))), 32.0))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 1)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(names)
	names.add_child(UiStyle.label(str(move.get("name", "")).to_upper(), UiStyle.bold, 14, PauseTabs.INK))
	var cat := str(MoveText.CAT_NAME.get(str(move.get("cat", "")), ""))
	names.add_child(PauseTabs.body("%s · %s%s · Nível %d de %d" % [MoveText.type_name(type_id), MoveText.kind_name(str(move.get("kind", ""))),
		(" · " + cat) if cat != "" else "", int(move.get("lvl", 1)), int(move.get("max_lvl", 5))], 12, PauseTabs.SOFT, false))
	_sheet_col.add_child(head)
	for r: Dictionary in MoveSheet.rows({}, move, 1.0, 1.0):
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := PauseTabs.body(str(r["label"]), 13, PauseTabs.INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		line.add_child(UiStyle.label(str(r["next"]), UiStyle.bold, 12, PauseTabs.INK))
		_sheet_col.add_child(line)
	var fx := MoveSheet.effects(move)
	if not fx.is_empty():
		_sheet_col.add_child(UiStyle.label("EFEITOS" if str(move.get("kind", "")) == "buff" else "AO ACERTAR", UiStyle.bold, 10, PauseTabs.SOFT))
		var text := PauseTabs.rich(12)
		var lines: PackedStringArray = []
		for f in fx:
			lines.append("• " + PauseTabs.lead(f, tint.darkened(0.35)))
		text.text = "\n".join(lines)
		text.custom_minimum_size = Vector2(300, 0)
		_sheet_col.add_child(text)
	_sheet_box.visible = true
	_sheet_box.reset_size()
	_place_sheet()
	_place_sheet.call_deferred()


## Ao lado do golpe em foco, dentro da tela (à direita se couber, senão à esquerda).
func _place_sheet() -> void:
	if _move_sel < 0 or not _sheet_box.visible:
		return
	_sheet_box.reset_size()
	var b := _move_btns[_move_sel]
	var r := b.get_global_rect()
	var view := _root.get_viewport_rect().size
	var sz := _sheet_box.size
	var x := r.end.x + 8.0
	if x + sz.x > view.x - 8.0:
		x = r.position.x - sz.x - 8.0
	var y := clampf(r.position.y - 20.0, 8.0, view.y - sz.y - 8.0)
	_sheet_box.position = Vector2(maxf(8.0, x), y).round()


# ---------------------------------------------------------------- peças desenhadas

## Placa de madeira da HUD (HudKit.plate), do tamanho do controle.
class Plate extends Control:
	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		HudKit.plate(self, Rect2(Vector2.ZERO, size), UiStyle.PANEL)


## Gema de reação: losango de 5 × 5 px de arte com contorno de tinta, como as gemas da Barra de Sintonia.
class ReactGem extends Control:
	var tint := Color.WHITE

	static func make(c: Color) -> ReactGem:
		var g := ReactGem.new()
		g.tint = c
		g.custom_minimum_size = Vector2(14, 14)
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return g

	func _draw() -> void:
		var px := HudKit.PX
		for row in 7:
			var w := float(7 - absi(row - 3) * 2)
			draw_rect(Rect2((7.0 - w) * 0.5 * px, float(row) * px, w * px, px), HudKit.INK)
		for row in range(1, 6):
			var w := float(5 - absi(row - 3) * 2)
			draw_rect(Rect2((7.0 - w) * 0.5 * px, float(row) * px, w * px, px), tint.lightened(0.45) if row == 2 else tint)


## Moldura que brilha em volta do novo (pixels em degraus, na cor do vínculo); o alfa pulsa por modulate.
class Halo extends Control:
	var tint := Color.WHITE

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var px := HudKit.PX
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(tint, 0.35), false, px * 2.0)
		draw_rect(r.grow(-px), Color(tint, 0.9), false, px)
		# Brilhos nos cantos (cruz de pixel).
		for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			draw_rect(Rect2(c - Vector2(px * 0.5, px * 3.0), Vector2(px, px * 6.0)), Color(tint.lightened(0.5), 0.95))
			draw_rect(Rect2(c - Vector2(px * 3.0, px * 0.5), Vector2(px * 6.0, px)), Color(tint.lightened(0.5), 0.95))


## Vaga livre: papel apagado com borda tracejada em pixels.
class EmptySlot extends Control:
	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var px := HudKit.PX
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.22))
		var dash := px * 4.0
		var col := Color(UiStyle.EDGE_HI, 0.9)
		var x := r.position.x
		while x < r.end.x:
			draw_rect(Rect2(x, r.position.y, minf(dash, r.end.x - x), px), col)
			draw_rect(Rect2(x, r.end.y - px, minf(dash, r.end.x - x), px), col)
			x += dash * 2.0
		var y := r.position.y
		while y < r.end.y:
			draw_rect(Rect2(r.position.x, y, px, minf(dash, r.end.y - y)), col)
			draw_rect(Rect2(r.end.x - px, y, px, minf(dash, r.end.y - y)), col)
			y += dash * 2.0


## Barra de IV no papel: 2 px por ponto (0 a 31), com riscos a cada 8 pontos.
class IvBar extends Control:
	var value := 0
	var fill := Color.WHITE

	func _draw() -> void:
		var seg := 2.0
		var h := size.y
		draw_rect(Rect2(0, 0, seg * 31.0 + 4.0, h), PauseTabs.INK)
		draw_rect(Rect2(2, 2, seg * 31.0, h - 4.0), PauseTabs.WELL)
		if value > 0:
			draw_rect(Rect2(2.0, 2.0, float(value) * seg, h - 4.0), fill)
			draw_rect(Rect2(2.0, 2.0, float(value) * seg, 2.0), fill.lightened(0.3))
		var k := 8
		while k < 31:
			draw_rect(Rect2(2.0 + float(k) * seg, h - 4.0, 2.0, 2.0), Color(PauseTabs.INK, 0.35))
			k += 8


## Diferença do novo contra um companheiro: seta de pixel (verde acima, vermelha abaixo) e o número; "=" se igual.
class Delta extends Control:
	var value := 0 ## sinal da diferença: 1 melhor, -1 pior, 0 igual
	var text := "="

	## Diferença `d` (fator: centésimos, "0,12"; senão inteiro, "12"); a seta dá o sinal. Montada uma vez.
	func set_diff(d: float, factor: bool) -> void:
		if factor:
			var c := roundi(d * 100.0)
			value = signi(c)
			text = ("%.2f" % (absf(float(c)) / 100.0)).replace(".", ",") if c != 0 else "="
		else:
			var n := roundi(d)
			value = signi(n)
			text = str(absi(n)) if n != 0 else "="

	func _draw() -> void:
		var px := HudKit.PX
		var font := UiStyle.bold
		var fs := 11
		var base := roundf(size.y * 0.5 + float(fs) * 0.36)
		if value == 0:
			var w0 := font.get_string_size("=", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(size.x - w0, base), "=", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PauseTabs.SOFT)
			return
		var up := value > 0
		var col := PauseTabs.GOOD if up else PauseTabs.BAD
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tx := size.x - w
		draw_string(font, Vector2(tx, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		# Seta em triângulo de 3 degraus (2, 6 e 10 px) à esquerda do número.
		var ax := tx - px * 7.0
		var ay := roundf(size.y * 0.5 - px * 1.5)
		for k in 3:
			var row := k if up else 2 - k
			var half := float(k) * px
			draw_rect(Rect2(ax + px * 2.0 - half, ay + float(row) * px, px + half * 2.0, px), col)
