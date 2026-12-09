extends SceneTree

## Ficha da subida de nível (plano hud-subida-de-nivel, T2): os números "atual → próximo" batem com a
## conta de MoveBag.level_up; a ficha na tela mostra a linha certa; efeitos e atributo aparecem.
## Bulbasaur com o Chicote de Vinha (nível 1): a próxima melhora é +30% de alcance (115 → 149,5).

var _scene: Node
var _frames := 0

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 1
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _row(rows: Array, label: String) -> Dictionary:
	for r: Dictionary in rows:
		if str(r["label"]) == label:
			return r
	return {}

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var player := _scene.get_node("Charmander")
	var bag := player.get_node("MoveBag")
	var ui := _scene.get_node("LevelUI")
	var sheet: GDScript = load("res://scripts/move_sheet.gd")
	var move: Dictionary = (bag.call("get_move", "vine-whip") as Dictionary).duplicate(true)
	if move.is_empty():
		return _fail("Bulbasaur sem Chicote de Vinha")
	# 1) A ficha e a subida de verdade usam a mesma conta.
	var next: Dictionary = sheet.call("next_of", move)
	bag.call("level_up", "vine-whip")
	var real: Dictionary = bag.call("get_move", "vine-whip")
	for key in ["radius", "dmg", "cd", "width", "lvl"]:
		if absf(float(next.get(key, 0.0)) - float(real.get(key, 0.0))) > 1e-6:
			return _fail("next_of %s = %s, level_up deu %s" % [key, next.get(key), real.get(key)])
	# 2) Linhas: Área 115 → 150 (149,5 arredonda), melhor; recarga igual (sem seta).
	var rows: Array = sheet.call("rows", move, next, 1.0, 1.0)
	var area := _row(rows, "Área")
	if str(area.get("cur", "")) != "115" or str(area.get("next", "")) != "150" or int(area.get("dir", 0)) != 1:
		return _fail("linha de Área: %s" % str(area))
	var cd := _row(rows, "Recarga")
	if str(cd.get("cur", "x")) != "" or int(cd.get("dir", 9)) != 0:
		return _fail("recarga não muda, mas a linha diz %s" % str(cd))
	# Recarga piorando aparece como pior (dir −1) e com o cd_mul do jogador.
	var slower := move.duplicate()
	slower["cd"] = float(move["cd"]) * 0.5
	var r2: Array = sheet.call("rows", slower, move, 1.0, 0.92)
	var cd2 := _row(r2, "Recarga")
	if int(cd2.get("dir", 0)) != -1 or str(cd2.get("next", "")) != ("%.2f s" % (float(move["cd"]) * 0.92)).replace(".", ","):
		return _fail("recarga maior deveria ser pior: %s" % str(cd2))
	# 3) Efeitos: Planta mostra Drenado com o teto de balance.json.
	var fx: Array = sheet.call("effects", move)
	var drained := false
	for line in fx:
		if str(line).begins_with("Drenado: +1 por golpe (máx. %d)" % int(root.get_node("Balance").get("leech_cap"))):
			drained = true
	if not drained:
		return _fail("efeitos sem Drenado: %s" % str(fx))
	# 4) Na tela: a ficha da carta de melhora mostra a linha de Área; a de atributo, ×n → ×n+1.
	(bag.get("moves") as Array)[0]["lvl"] = 1
	for key in ["radius", "dmg", "cd", "width"]:
		(bag.get("moves") as Array)[0][key] = move[key]
	ui.open_cards(2, [{"kind": "up", "id": "vine-whip", "title": "Chicote de Vinha"},
		{"kind": "stat", "id": "cd", "title": "Reflexos", "desc": "-8% de recarga em todos os golpes."}])
	ui._set_focus(0)
	var found := false
	for row: HBoxContainer in ui._sheet_rows:
		if row.visible and (row.get_node("Rotulo") as Label).text == "Área":
			found = (row.get_node("Atual") as Label).text == "115" and (row.get_node("Proximo") as Label).text == "150"
	if not found:
		return _fail("ficha na tela sem Área 115 » 150")
	ui._set_focus(1)
	var first: HBoxContainer = ui._sheet_rows[0]
	if (first.get_node("Atual") as Label).text != "×0" or (first.get_node("Proximo") as Label).text != "×1/10":
		return _fail("ficha do atributo: %s » %s" % [(first.get_node("Atual") as Label).text, (first.get_node("Proximo") as Label).text])
	print("LEVEL_UI_T2_OK")
	quit()
	return true
