extends SceneTree

## Seletor de ataques do painel de teste: lista o que o Pokémon aprende, ocupa vaga livre, sobe nível até o
## máximo e substitui um golpe equipado.

var _scene: Node
var _frames := 0
var _step := 0
var _bag: Node
var _panel: Node
var _picker: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _press(name: String) -> bool:
	var button := _picker.get_node_or_null(name) as Button
	if button == null:
		push_error("sem botão %s (passo %d)" % [name, _step])
		quit(1)
		return false
	button.pressed.emit()
	return true


func _expect(ok: bool, what: String) -> void:
	if not ok:
		push_error("passo %d: %s" % [_step, what])
		quit(1)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5 or _frames % 3 != 0:
		return false
	match _step:
		0:
			_bag = _scene.get_node("Charmander/MoveBag")
			_panel = _scene.get_node("RunDirector/DevPanel")
			_panel.call("toggle")
			(_panel.find_child("PickMove", true, false) as Button).pressed.emit()
			_picker = _panel.find_child("MovePicker", true, false)
		1:
			_expect((_picker as Control).visible, "seletor não abriu")
			_expect(_picker.get_node_or_null("Move_water-gun") == null, "Água na lista do Charmander")
			_press("Move_flamethrower")
		2:
			_press("Add")
		3:
			_expect(bool(_bag.call("has", "flamethrower")) and (_bag.get("moves") as Array).size() == 2, "vaga livre")
			_press("Move_flamethrower")
		4, 5, 6, 7:
			_press("LevelUp")
		8:
			_expect(int((_bag.call("get_move", "flamethrower") as Dictionary)["lvl"]) == 5, "nível máximo")
			_expect(_picker.get_node_or_null("LevelUp") == null, "LevelUp no máximo")
			_press("Back")
		9:
			_press("Move_fire-spin")
		10:
			_expect(_picker.get_node_or_null("Add") == null, "Add com vagas cheias")
			_press("Replace_ember")
		11:
			_expect(bool(_bag.call("has", "fire-spin")) and not bool(_bag.call("has", "ember")), "substituir")
			_press("Back")
		12:
			_expect(not (_picker as Control).visible and (_panel.get("_main") as Control).visible, "voltar")
		16:
			print("OK seletor de ataques")
			quit(0)
	_step += 1
	return false
