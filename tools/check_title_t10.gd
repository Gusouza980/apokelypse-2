extends SceneTree

var _title: Node
var _wait: int = 0

func _initialize() -> void:
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	# O título novo escolhe o parceiro na Pokédex (choose_partner) e confirm_mode vai
	# direto para a run; o seletor por região não abre mais pelo fluxo. Aqui ele é
	# aberto à mão para conferir a ficha, as abas e a confirmação.
	var picker: Node = _title.get("_picker")
	if picker != null:
		picker.call("open_picker")
	if picker == null or int(picker.get("_chosen")) != 4:
		push_error("kanto nao abriu no charmander")
		quit(1)
		return true
	var heading := false
	var teselia := false
	var info := ""
	for child in picker.get_children():
		if child is Label and (child as Label).text == "Escolha seu Pokémon":
			heading = true
		if child is Label and str((child as Label).text).contains("Vida"):
			info = (child as Label).text
		if child is HBoxContainer:
			for tab in (child as HBoxContainer).get_children():
				if tab is Button and (tab as Button).text == "Teselia":
					teselia = true
	if not heading or not teselia or not info.contains("Golpe:") or not info.contains("Habilidade: blaze"):
		push_error("ficha incompleta")
		quit(1)
		return true
	picker.call("_show_gen", 99)
	var empty_ok := false
	for child in picker.get_children():
		if child is Label and (child as Label).visible and (child as Label).text == "Ninguém desta região tem folha ainda.":
			empty_ok = true
	var confirm_off := false
	for child in picker.get_children():
		if child is Button and (child as Button).text == "Confirmar" and (child as Button).disabled:
			confirm_off = true
	if not empty_ok or not confirm_off:
		push_error("regiao vazia sem aviso")
		quit(1)
		return true
	picker.call("_select", 1)
	picker.call("confirm_pokemon")
	if int(root.get_node("RunConfig").dex) != 1:
		push_error("confirmar nao gravou o dex")
		quit(1)
		return true
	print("T10_OK")
	quit()
	return true
