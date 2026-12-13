extends Control

## Escolha do Pokémon por geração. Só entra quem tem folha de Idle e Walk.

signal back_requested

const GENS: Array[String] = [
	"Kanto", "Johto", "Hoenn", "Sinnoh", "Teselia", "Kalos", "Alola", "Galar", "Paldea",
]

var _roster: Array = []
var _meta: Dictionary = {}
var _starters: Dictionary = {}
var _moves: Dictionary = {}
var _abil: Dictionary = {}
var _gen: int = 1
var _chosen: int = 4
var _list: GridContainer
var _empty: Label
var _info: Label
var _portrait: TextureRect
var _tabs: HBoxContainer
var _go: Button


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var roster: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	_roster = roster if roster is Array else []
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	_meta = meta if meta is Dictionary else {}
	var starters: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/starters.json"))
	_starters = starters if starters is Dictionary else {}
	var moves: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	_moves = moves if moves is Dictionary else {}
	var abil: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/abilities.json"))
	_abil = abil if abil is Dictionary else {}
	_build()
	visible = false


func open_picker() -> void:
	visible = true
	_show_gen(1)


func _build() -> void:
	var back := ColorRect.new()
	back.color = Color("050914")
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var heading := Label.new()
	heading.text = "Escolha seu Pokémon"
	heading.position = Vector2(24, 12)
	heading.add_theme_font_override("font", load("res://assets/fonts/Silkscreen-Bold.ttf"))
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", Color.WHITE)
	add_child(heading)
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(24, 40)
	add_child(_tabs)
	for i in GENS.size():
		var tab := Button.new()
		tab.text = GENS[i]
		_shell_button(tab, false)
		tab.pressed.connect(_show_gen.bind(i + 1))
		_tabs.add_child(tab)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 88)
	scroll.size = Vector2(860, 560)
	add_child(scroll)
	_list = GridContainer.new()
	_list.columns = 4
	scroll.add_child(_list)
	_empty = Label.new()
	_empty.position = Vector2(24, 80)
	_empty.text = "Ninguém desta região tem folha ainda."
	_empty.visible = false
	add_child(_empty)
	_portrait = TextureRect.new()
	_portrait.position = Vector2(920, 80)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_portrait)
	_info = Label.new()
	_info.position = Vector2(920, 280)
	_info.size = Vector2(330, 280)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", Color("eaf2ff"))
	add_child(_info)
	_go = Button.new()
	_go.text = "Confirmar"
	_go.position = Vector2(920, 600)
	_go.pressed.connect(confirm_pokemon)
	_shell_button(_go, true)
	add_child(_go)
	var back_btn := Button.new()
	back_btn.text = "Voltar"
	back_btn.position = Vector2(1080, 600)
	_shell_button(back_btn, false)
	back_btn.pressed.connect(func() -> void:
		visible = false
		back_requested.emit()
	)
	add_child(back_btn)


func _show_gen(gen: int) -> void:
	_gen = gen
	for child in _list.get_children():
		child.queue_free()
	var rows: Array[Dictionary] = []
	for entry in _roster:
		if not (entry is Dictionary):
			continue
		var mon: Dictionary = entry
		if int(mon.get("gen", 0)) != gen:
			continue
		var d := int(mon.get("dex", 0))
		if not _has_sheets(d) or ShinyCollection.root_of(d) != d:  # só a forma inicial começa a run
			continue
		rows.append(mon)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("dex", 0)) < int(b.get("dex", 0))
	)
	for mon in rows:
		var dex := int(mon.get("dex", 0))
		var button := Button.new()
		button.text = "%s  #%d" % [str(mon.get("name", "")), dex]
		button.custom_minimum_size = Vector2(200, 36)
		_shell_button(button, false)
		button.pressed.connect(_select.bind(dex))
		_list.add_child(button)
	_empty.visible = rows.is_empty()
	_go.disabled = rows.is_empty()
	if gen == 1 and _has_sheets(4):
		_select(4)
	elif not rows.is_empty():
		_select(int(rows[0].get("dex", 0)))


func _first_of(gen: int) -> int:
	for entry in _roster:
		if entry is Dictionary and int(entry.get("gen", 0)) == gen and _has_sheets(int(entry.get("dex", 0))):
			return int(entry.get("dex", 0))
	return 0


func _select(dex: int) -> void:
	_chosen = dex
	var mon := _find(dex)
	var types: Array = mon.get("types", [])
	var move_id := _start_id(dex, types)
	var move_name := move_id
	if _moves.has(move_id):
		move_name = str((_moves[move_id] as Dictionary).get("name", move_id))
	var ability := str((_abil.get("by_dex", {}) as Dictionary).get(str(dex), ""))
	var kinds := ""
	for typ in types:
		kinds += str(typ) + " "
	_info.text = "%s\n%s\nVida %d\nVelocidade %d\nGolpe: %s\nHabilidade: %s" % [
		str(mon.get("name", "")), kinds.strip_edges(), int(mon.get("hp", 0)), int(mon.get("spd", 0)), move_name, ability,
	]
	_go.disabled = not _has_sheets(dex)
	_paint(dex)


func _paint(dex: int) -> void:
	# O parceiro atual aparece na versão com que joga (brilhante, se ligado no save); as outras espécies, normais.
	var save := get_node_or_null("/root/SaveGame")
	var shiny := save != null and bool(save.call("partner_shiny")) and dex == int(save.call("partner_dex"))
	var skin := str(save.call("partner_skin")) if save != null and dex == int(save.call("partner_dex")) else ""
	var path := Skins.sheet_path(dex, skin, "Idle", shiny)
	if not ResourceLoader.exists(path):
		_portrait.texture = null
		return
	var sheet := load(path) as Texture2D
	var spec: Dictionary = Skins.book(dex, skin).get("Idle", {}) if skin != "" else {}
	if spec.is_empty():
		spec = (_meta.get(str(dex), {}) as Dictionary).get("Idle", {})
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(0, 0, int(spec.get("w", 32)), int(spec.get("h", 32)))
	_portrait.texture = atlas
	_portrait.size = atlas.region.size * 2.0


func confirm_pokemon() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg:
		cfg.dex = _chosen
	RunLoader.start(get_tree())


func _shell_button(btn: Button, gold: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f0a31e") if gold else Color("0f1a32")
	box.border_color = Color("fff7d6") if gold else Color(1, 1, 1, 0.22)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, box)
	btn.add_theme_font_override("font", load("res://assets/fonts/Silkscreen-Bold.ttf"))
	btn.add_theme_font_size_override("font_size", 12)
	var ink := Color("3a2300") if gold else Color("f4f8ff")
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(which, ink)


func _start_id(dex: int, types: Array) -> String:
	if _starters.has(str(dex)):
		return str(_starters[str(dex)])
	var table: Dictionary = {
		"fire": "ember", "water": "water-gun", "grass": "vine-whip", "electric": "thunder-shock",
		"psychic": "confusion", "poison": "sludge", "ground": "mud-shot", "flying": "gust",
		"bug": "bug-bite", "rock": "rock-throw", "ice": "ice-beam", "fighting": "karate-chop",
		"ghost": "shadow-ball", "dragon": "dragon-rage", "fairy": "fairy-wind", "steel": "metal-claw",
		"dark": "bite", "normal": "tackle",
	}
	var first := str(types[0]) if types.size() > 0 else "normal"
	return str(table.get(first, "tackle"))


func _find(dex: int) -> Dictionary:
	for entry in _roster:
		if entry is Dictionary and int(entry.get("dex", 0)) == dex:
			return entry
	return {}


func _has_sheets(dex: int) -> bool:
	return ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % dex) and ResourceLoader.exists("res://assets/pokemon/%d/Walk.png" % dex)
