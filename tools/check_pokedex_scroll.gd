extends SceneTree

## Pokédex: escolher um Pokémon na lista não pode rolar a lista (antes, a lista era refeita e o foco
## ia para a linha nova, depois das antigas ainda na fila de remoção, e a lista pulava para baixo).

var _scene: Node
var _dex: Node
var _scroll: ScrollContainer
var _step := 0
var _wait := 0
var _before := 0

func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	match _step:
		0:
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			_scroll = (_dex.get("_list") as Control).get_parent() as ScrollContainer
			_scroll.scroll_vertical = 1200
			_step = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			_before = _scroll.scroll_vertical
			# Clica numa linha à vista (a ~3 linhas do topo da área visível).
			var target: Button = null
			for row in (_dex.get("_list") as Node).get_children():
				if row is Button and (row as Control).position.y > float(_before) + 150.0:
					target = row
					break
			if target == null:
				return _fail("sem linha à vista")
			target.grab_focus()
			target.pressed.emit()
			_step = 3
			_wait = 0
		3:
			if _wait < 4:
				return false
			var after := _scroll.scroll_vertical
			if absi(after - _before) > 4:
				return _fail("a lista pulou ao escolher: rolagem %d → %d" % [_before, after])
			print("POKEDEX_SCROLL_OK")
			quit()
			return true
	return false
