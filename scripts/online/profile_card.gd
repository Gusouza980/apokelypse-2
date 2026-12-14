extends Control

## Ficha (avatar, apelido e números do álbum) e vitrine de até 6 cartas de um perfil: o seu, na aba Perfil, e o de um
## amigo, na aba Amigos (planos 2026-12-13-online-profile e -online-friends). Quem usa põe os botões em `sheet` e
## `showcase_panel` e chama `paint`.

const S := preload("res://scripts/online/social_style.gd")
const ProfileService := preload("res://scripts/online/profile_service.gd")
const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")
const ShinyFx := preload("res://scripts/shiny_fx.gd")

const SHEET := Rect2(24, 84, 330, 584)
const SHOWCASE := Rect2(368, 84, 664, 584)
const SLOT_SIZE := Vector2(196, 230)
const SLOT_GAP := Vector2(16, 10)
const SLOTS_TOP := 50.0
const CARD_SIZE := Vector2(132, 184)
const AVATAR := Rect2(24, 20, 282, 196)
const AVATAR_FEET := 170.0

var sheet: Panel
var showcase_panel: Panel
## Aviso no pé da ficha (erros e "Atualizando...").
var note: Label
## Dica abaixo da vitrine.
var showcase_hint: Label
## Título e contagem da vitrine (o perfil do amigo põe as abas Vitrine/Procura no lugar da contagem).
var showcase_head: Label
var showcase_count: Label
## Largura útil da ficha e posição/largura da grade da vitrine, para quem acrescenta botões.
var inner_w := 0.0
var grid_left := 0.0
var grid_w := 0.0
var grid_bottom := 0.0

var _books: Dictionary = {}
var _type_colors: Dictionary = {}
var _time := 0.0
var _avatar_frame: Panel
var _avatar_glow: ColorRect
var _avatar_holder: Node2D
var _avatar: PmdSprite
var _avatar_key := ""
var _status: PanelContainer
var _status_dot: ColorRect
var _status_text: Label
var _nick: Label
var _partner_line: Label
var _stat_values: Dictionary = {}
var _showcase_count: Label
var _slots: Array[Panel] = []
var _slot_cards: Array[TextureRect] = []
var _slot_mats: Array[ShaderMaterial] = []
var _slot_empty: Array[Control] = []
var _slot_beta: Array[Control] = []
var _slot_names: Array[Label] = []
var _slot_serials: Array[Label] = []


func build(books: Dictionary, type_colors: Dictionary) -> void:
	_books = books
	_type_colors = type_colors
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_sheet()
	_build_showcase()


func set_books(books: Dictionary) -> void:
	_books = books


## Avança a animação do avatar e o brilho das cartas (só com a ficha à vista).
func advance(delta: float) -> void:
	_time += delta
	if _avatar.visible:
		_avatar.advance(delta)
	for i in _slot_mats.size():
		var mat := _slot_mats[i]
		mat.set_shader_parameter("time_sec", _time)
		mat.set_shader_parameter("tilt", Vector2(sin(_time * 0.9 + float(i)) * 0.3, cos(_time * 0.7 + float(i)) * 0.22))


## `p`: nickname, unique_cards, total_copies, catalog_total, runs. `shown`: [{card_id, serial_no, beta}].
## `dex`, `shiny` e `skin`: o Pokémon do avatar.
func paint(p: Dictionary, shown: Array, dex: int, shiny: bool, skin: String) -> void:
	_nick.text = str(p.get("nickname", ""))
	(_stat_values["album"] as Label).text = "%d / %d" % [int(p.get("unique_cards", 0)), int(p.get("catalog_total", TcgCollection.total_cards()))]
	(_stat_values["copies"] as Label).text = UiStyle.thousands(int(p.get("total_copies", 0)))
	(_stat_values["runs"] as Label).text = UiStyle.thousands(int(p.get("runs", 0)))
	_paint_avatar(dex, shiny, skin)
	_showcase_count.text = "%d / %d cartas" % [shown.size(), ProfileService.SHOWCASE_MAX]
	for i in _slots.size():
		_paint_slot(i, shown[i] as Dictionary if i < shown.size() and shown[i] is Dictionary else {})


## Selo de presença no canto do avatar (só no perfil de amigo). `text` vazio esconde.
func set_status(text: String, color: Color) -> void:
	_status.visible = text != ""
	_status_text.text = text
	_status_text.add_theme_color_override("font_color", color)
	_status_dot.color = color


## Mostra ou esconde os 6 espaços da vitrine (o perfil do amigo troca pela lista do que ele procura).
func set_slots_visible(on: bool) -> void:
	for slot: Panel in _slots:
		slot.visible = on


func set_note(text: String, color: Color) -> void:
	note.text = text
	note.add_theme_color_override("font_color", color)


# ---------------------------------------------------------------- construção

func _build_sheet() -> void:
	sheet = S.panel("Ficha", SHEET)
	add_child(sheet)
	_avatar_frame = Panel.new()
	_avatar_frame.name = "Avatar"
	_avatar_frame.position = AVATAR.position
	_avatar_frame.size = AVATAR.size
	_avatar_frame.clip_contents = true
	_avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_frame.add_theme_stylebox_override("panel", UiStyle.box(Color("120c09"), S.BORDER_MUTED, 2, 0).duplicate())
	sheet.add_child(_avatar_frame)
	_avatar_glow = ColorRect.new()
	_avatar_glow.position = Vector2(2, AVATAR.size.y * 0.45)
	_avatar_glow.size = Vector2(AVATAR.size.x - 4, AVATAR.size.y * 0.55 - 2)
	_avatar_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_frame.add_child(_avatar_glow)
	var ground := ColorRect.new()
	ground.color = Color(0, 0, 0, 0.4)
	ground.position = Vector2(AVATAR.size.x * 0.5 - 34, AVATAR_FEET - 4)
	ground.size = Vector2(68, 8)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_frame.add_child(ground)
	_avatar_holder = Node2D.new()
	_avatar_holder.position = Vector2(AVATAR.size.x * 0.5, AVATAR_FEET)
	_avatar_frame.add_child(_avatar_holder)
	_avatar = PmdSprite.new()
	_avatar_holder.add_child(_avatar)
	_build_status()
	inner_w = SHEET.size.x - 32.0
	_nick = UiStyle.label("", S.name_font(), 24, S.GOLD)
	_nick.name = "ApelidoPerfil"
	_nick.position = Vector2(16, 228)
	_nick.size = Vector2(inner_w, 28)
	_nick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nick.clip_text = true
	_nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	sheet.add_child(_nick)
	_partner_line = UiStyle.label("", UiStyle.regular, 12, S.INK_SOFT)
	_partner_line.name = "Parceiro"
	_partner_line.position = Vector2(16, 263)
	_partner_line.size = Vector2(inner_w, 16)
	_partner_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_partner_line.clip_text = true
	_partner_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sheet.add_child(_partner_line)
	var y := 290.0
	for row: Array in [["album", "Álbum", "cartas diferentes"], ["copies", "Cópias", "cartas no total"], ["runs", "Partidas", "jogadas nesta conta"]]:
		var cell := Panel.new()
		cell.position = Vector2(16, y)
		cell.size = Vector2(inner_w, 50)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override("panel", UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 1, 0))
		sheet.add_child(cell)
		var t := UiStyle.label(str(row[1]), UiStyle.bold, 12, S.INK)
		t.position = Vector2(12, 7)
		cell.add_child(t)
		var s := UiStyle.label(str(row[2]), UiStyle.regular, 11, S.INK_SOFT)
		s.position = Vector2(12, 27)
		cell.add_child(s)
		var v := UiStyle.label("", UiStyle.bold, 16, S.GOLD)
		v.name = "Valor_" + str(row[0])
		v.position = Vector2(120, 13)
		v.size = Vector2(inner_w - 132, 24)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(v)
		_stat_values[str(row[0])] = v
		y += 58.0
	note = UiStyle.label("", UiStyle.bold, 12, S.INK_SOFT, true)
	note.name = "Aviso"
	note.position = Vector2(16, 466)
	note.size = Vector2(inner_w, 52)
	note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sheet.add_child(note)


func _build_status() -> void:
	_status = PanelContainer.new()
	_status.name = "Presenca"
	_status.position = Vector2(8, 8)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(Color(0.06, 0.04, 0.03, 0.85), S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	_status.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_child(row)
	var dot_box := CenterContainer.new()
	dot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot_box)
	_status_dot = ColorRect.new()
	_status_dot.custom_minimum_size = Vector2(8, 8)
	_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot_box.add_child(_status_dot)
	_status_text = UiStyle.label("", UiStyle.bold, 11, S.INK)
	_status_text.name = "Estado"
	row.add_child(_status_text)
	_status.visible = false
	_avatar_frame.add_child(_status)


func _build_showcase() -> void:
	showcase_panel = S.panel("Vitrine", SHOWCASE)
	add_child(showcase_panel)
	showcase_head = UiStyle.label("VITRINE", UiStyle.bold, 16, S.GOLD)
	showcase_head.name = "TituloVitrine"
	showcase_head.position = Vector2(22, 16)
	showcase_panel.add_child(showcase_head)
	_showcase_count = UiStyle.label("", UiStyle.bold, 12, S.INK)
	showcase_count = _showcase_count
	_showcase_count.name = "ContagemVitrine"
	_showcase_count.position = Vector2(SHOWCASE.size.x - 222, 18)
	_showcase_count.size = Vector2(200, 20)
	_showcase_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	showcase_panel.add_child(_showcase_count)
	grid_w = SLOT_SIZE.x * 3.0 + SLOT_GAP.x * 2.0
	grid_left = (SHOWCASE.size.x - grid_w) * 0.5
	for i in ProfileService.SHOWCASE_MAX:
		var at := Vector2(grid_left + float(i % 3) * (SLOT_SIZE.x + SLOT_GAP.x), SLOTS_TOP + float(i / 3) * (SLOT_SIZE.y + SLOT_GAP.y))
		_build_slot(i, at)
	grid_bottom = SLOTS_TOP + SLOT_SIZE.y * 2.0 + SLOT_GAP.y + 8.0
	showcase_hint = UiStyle.label("", UiStyle.regular, 12, S.INK_SOFT, true)
	showcase_hint.name = "DicaVitrine"
	showcase_hint.position = Vector2(grid_left, grid_bottom)
	showcase_hint.size = Vector2(grid_w, 44)
	showcase_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	showcase_panel.add_child(showcase_hint)


func _build_slot(i: int, at: Vector2) -> void:
	var slot := Panel.new()
	slot.name = "Vitrine%d" % i
	slot.position = at
	slot.size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.add_theme_stylebox_override("panel", UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 2, 0).duplicate())
	showcase_panel.add_child(slot)
	_slots.append(slot)
	var card_at := Vector2((SLOT_SIZE.x - CARD_SIZE.x) * 0.5, 8)
	var card := TextureRect.new()
	card.name = "Carta"
	card.position = card_at
	card.size = CARD_SIZE
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CARD_FX
	mat.set_shader_parameter("pixel_grid", 56.0)
	card.material = mat
	slot.add_child(card)
	_slot_cards.append(card)
	_slot_mats.append(mat)
	var empty := Control.new()
	empty.name = "Vazio"
	empty.position = card_at
	empty.size = CARD_SIZE
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(empty)
	_slot_empty.append(empty)
	var back_art := TextureRect.new()
	back_art.texture = TcgArt.card_back()
	back_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back_art.size = CARD_SIZE
	back_art.modulate = Color(0.5, 0.42, 0.32, 0.1)
	back_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty.add_child(back_art)
	var free_lbl := UiStyle.label("Espaço livre", UiStyle.bold, 11, S.INK_SOFT)
	free_lbl.position = Vector2(0, CARD_SIZE.y * 0.5 + 14)
	free_lbl.size = Vector2(CARD_SIZE.x, 18)
	free_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.add_child(free_lbl)
	var num := UiStyle.label(str(i + 1), UiStyle.bold, 32, S.INK_FAINT)
	num.position = Vector2(0, CARD_SIZE.y * 0.5 - 30)
	num.size = Vector2(CARD_SIZE.x, 40)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.add_child(num)
	var beta := S.beta_chip()
	beta.position = card_at + Vector2(CARD_SIZE.x - 40, -4)
	slot.add_child(beta)
	_slot_beta.append(beta)
	var name_lbl := UiStyle.label("", UiStyle.bold, 11, S.INK)
	name_lbl.position = Vector2(8, card_at.y + CARD_SIZE.y + 3)
	name_lbl.size = Vector2(SLOT_SIZE.x - 16, 16)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	slot.add_child(name_lbl)
	_slot_names.append(name_lbl)
	var serial := UiStyle.label("", UiStyle.regular, 11, S.INK_SOFT)
	serial.position = Vector2(8, card_at.y + CARD_SIZE.y + 19)
	serial.size = Vector2(SLOT_SIZE.x - 16, 16)
	serial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	serial.clip_text = true
	slot.add_child(serial)
	_slot_serials.append(serial)


# ---------------------------------------------------------------- pintura

func _paint_slot(i: int, entry: Dictionary) -> void:
	var box := _slots[i].get_theme_stylebox("panel") as StyleBoxFlat
	var card := _slot_cards[i]
	if entry.is_empty():
		card.visible = false
		card.texture = null
		_slot_empty[i].visible = true
		_slot_beta[i].visible = false
		_slot_names[i].text = ""
		_slot_serials[i].text = ""
		box.border_color = S.BORDER_MUTED
		box.bg_color = S.POCKET_EMPTY
		return
	var cd := TcgCollection.card_by_id(str(entry.get("card_id", "")))
	var tier := str(cd.get("tier", "common"))
	var tcol := Color(str(TcgCollection.tier_info(tier).get("color", "#b4b8c4")))
	var tex := TcgArt.load_card_texture(str(cd.get("image", "")))
	card.texture = tex if tex != null else TcgArt.card_back()
	card.visible = true
	_slot_mats[i].set_shader_parameter("tier", TcgCollection.tier_index(tier))
	_slot_mats[i].set_shader_parameter("reveal", 0.0)
	_slot_empty[i].visible = false
	_slot_beta[i].visible = bool(entry.get("beta", false))
	_slot_names[i].text = str(cd.get("name", entry.get("card_id", "")))
	_slot_names[i].add_theme_color_override("font_color", S.GOLD if tier in ["holo", "ultra", "secret"] else S.INK)
	_slot_serials[i].text = "Cópia nº %s" % UiStyle.thousands(int(entry.get("serial_no", 0)))
	box.border_color = tcol.darkened(0.15)
	box.bg_color = Color("211710")


func _paint_avatar(dex: int, shiny: bool, skin: String) -> void:
	if _books.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
		_books = parsed if parsed is Dictionary else {"_": {}}
	var book: Dictionary = _books.get(str(dex), {})
	var mon := Stats.mon_of(dex)
	var types: Array = mon.get("types", [])
	var tint := Color(str(_type_colors.get(str(types[0]), "#ff7b3d"))) if not types.is_empty() else S.GOLD
	_avatar_glow.color = Color(tint, 0.18)
	(_avatar_frame.get_theme_stylebox("panel") as StyleBoxFlat).border_color = tint.darkened(0.3)
	var parts: Array[String] = [str(mon.get("name", "#%d" % dex))]
	if shiny:
		parts.append("Brilhante")
	if skin != "":
		var sk := Skins.by_id(skin)
		parts.append(sk.name if sk != null and sk.name != "" else skin)
	_partner_line.text = "Parceiro: " + " · ".join(parts)
	var can_draw := (not book.is_empty() or dex == 4) and ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % dex)
	_avatar.visible = can_draw
	if not can_draw:
		ShinyFx.dress_player(_avatar_holder, false)
		return
	# A folha muda com o Pokémon, o brilho e a skin: só recarrega quando um dos três muda.
	var key := "%d|%s|%s" % [dex, shiny, skin]
	if _avatar_key != key:
		_avatar_key = key
		_avatar.facing = 0
		_avatar.shiny = shiny
		_avatar.skin = skin
		_avatar.use_line(dex, book)
	var frame_h := float((book.get("Idle", PmdSprite.SHEETS.get("Idle", {})) as Dictionary).get("h", 40))
	var k := clampf(floorf(AVATAR_FEET * 1.35 / frame_h), 2.0, 5.0)
	_avatar_holder.scale = Vector2.ONE * k / PmdSprite.ART
	ShinyFx.dress_player(_avatar_holder, shiny, Vector2(0, -22))
