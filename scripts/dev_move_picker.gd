class_name DevMovePicker
extends VBoxContainer

## Seletor de ataques do painel de teste: lista tudo o que o Pokémon do jogador pode aprender e, escolhido um,
## ocupa uma vaga livre, substitui um equipado ou, se ele já o tem, sobe o nível. Potenciadores ficam de fora
## (têm vagas próprias e o botão "Dar potenciador").

signal closed

const Offer := preload("res://scripts/level_offer.gd")
const BagScript := preload("res://scripts/move_bag.gd")

## O dev_panel, dono do estilo dos botões.
var panel: CanvasLayer
## Golpe escolhido na lista; "" enquanto a lista está aberta.
var _chosen := ""
## Resultado da última ação, mostrado no topo.
var _note := ""


func _ready() -> void:
	add_theme_constant_override("separation", 6)


func open() -> void:
	_chosen = ""
	_note = ""
	_rebuild()


func _bag() -> Node:
	var player := get_tree().get_first_node_in_group("player")
	return player.get_node_or_null("MoveBag") if player else null


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var bag := _bag()
	if _chosen == "" or bag == null:
		_build_list(bag)
	else:
		_build_actions(bag)
	# Cada página começa do topo, com o botão de voltar à vista.
	var scroll := get_parent().get_parent() as ScrollContainer
	if scroll:
		scroll.scroll_vertical = 0


func _build_list(bag: Node) -> void:
	_add_button("Back", "< Voltar", closed.emit)
	_add_label("ESCOLHER ATAQUE", 16)
	if _note != "":
		_add_label(_note, 12)
	if bag == null:
		_add_label("Sem jogador na cena.", 12)
		return
	var book: Dictionary = Offer._moves_book()
	var ids: Array[String] = []
	# Os equipados primeiro (o golpe inicial pode estar fora do pool), depois o resto por tipo e nome.
	for item: Dictionary in bag.get("moves"):
		ids.append(str(item.get("id", "")))
	var rest: Array[String] = []
	for id in Offer.learnable(bag, book):
		if not ids.has(id) and not bool(bag.call("is_buff", id)):
			rest.append(id)
	rest.sort_custom(func(a: String, b: String) -> bool:
		var left: Dictionary = book[a]
		var right: Dictionary = book[b]
		if str(left.get("type", "")) != str(right.get("type", "")):
			return str(left.get("type", "")) < str(right.get("type", ""))
		return str(left.get("name", a)) < str(right.get("name", b))
	)
	ids.append_array(rest)
	for id in ids:
		var def: Dictionary = book.get(id, {})
		var text := "%s · %s" % [str(def.get("name", id)), MoveText.type_name(str(def.get("type", "")))]
		var owned: Dictionary = bag.call("get_move", id)
		if not owned.is_empty():
			text = "● %s · Nv. %d" % [str(owned.get("name", id)), int(owned.get("lvl", 1))]
		var button := _add_button("Move_" + id, text, _choose.bind(id))
		button.tooltip_text = str(def.get("desc", ""))


func _build_actions(bag: Node) -> void:
	_add_button("Back", "< Outro ataque", _choose.bind(""))
	var def: Dictionary = Offer._moves_book().get(_chosen, {})
	var owned: Dictionary = bag.call("get_move", _chosen)
	var title := str(def.get("name", _chosen))
	_add_label(title, 16)
	_add_label(str(def.get("desc", "")), 11)
	if not owned.is_empty():
		var lvl := int(owned.get("lvl", 1))
		var next: Dictionary = BagScript.leveled(owned)
		if next.is_empty():
			_add_label("Já está no nível máximo (%d)." % lvl, 12)
			return
		var ups: Array = owned.get("ups", [])
		_add_label(str((ups[lvl - 1] as Dictionary).get("text", "")), 12)
		_add_button("LevelUp", "Subir nível (%d → %d)" % [lvl, lvl + 1], _level_up)
		return
	var moves: Array = bag.get("moves")
	if moves.size() < BagScript.MAX_DMG:
		_add_button("Add", "Ocupar slot livre", _add)
	for item: Dictionary in moves:
		var old_id := str(item.get("id", ""))
		var text := "Substituir %s (Nv. %d)" % [str(item.get("name", old_id)), int(item.get("lvl", 1))]
		_add_button("Replace_" + old_id, text, _replace.bind(old_id))


func _choose(id: String) -> void:
	_chosen = id
	_note = ""
	_rebuild()


func _add() -> void:
	var bag := _bag()
	if bag != null:
		_done(bool(bag.call("try_add", _chosen)), "aprendido")


func _replace(old_id: String) -> void:
	var bag := _bag()
	if bag != null:
		_done(bool(bag.call("replace", old_id, _chosen)), "aprendido")


## Fica na tela do golpe, para subir vários níveis seguidos.
func _level_up() -> void:
	var bag := _bag()
	if bag != null:
		bag.call("level_up", _chosen)
		_rebuild()


## Volta à lista com o resultado. Uma recusa (as vagas mudaram com a tela aberta) é avisada, não escondida.
func _done(ok: bool, verb: String) -> void:
	var title := str((Offer._moves_book().get(_chosen, {}) as Dictionary).get("name", _chosen))
	_note = "%s: %s." % [title, verb if ok else "não deu, as vagas mudaram"]
	_chosen = ""
	_rebuild()


func _add_button(node_name: String, text: String, action: Callable) -> Button:
	var button: Button = panel.call("_button", text)
	button.name = node_name
	button.clip_text = true
	# Adiado: a ação refaz a página e tiraria o botão da árvore durante o próprio sinal.
	button.pressed.connect(action, CONNECT_DEFERRED)
	add_child(button)
	return button


func _add_label(text: String, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("ffb020") if size >= 16 else Color(0.75, 0.72, 0.62))
	add_child(label)
