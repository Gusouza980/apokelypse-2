extends SceneTree

## Capturas dos filtros da Pokédex (plano 2026-12-09-filtros-da-pokedex). Precisa de janela.
## Uso: godot --path . --fixed-fps 60 [--resolution 1280x800] -s res://tools/capture_pokedex_filters.gd -- --out=/pasta
## Salva sem_filtro.png, com_filtro.png, seletor_tipo.png, vazio.png e o mosaico 2 × 2 pokedex-filtros.png.

const OWNED: Array[int] = [4, 7, 1, 25, 133, 152, 155, 158, 252, 255, 258, 393, 448, 6]
var _scene: Node
var _dex: Node
var _out := "user://"
var _frame := 0
var _shots: Array[Image] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = OWNED.duplicate()
	cfg.seen = [5, 2] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	_shots.append(img)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		3:
			# O save (autoload) já carregou: as datas de obtenção e os brilhantes de teste entram agora.
			var data: Dictionary = root.get_node("SaveGame").call("data")
			var owned: Dictionary = {}
			for k in OWNED.size():
				owned[str(OWNED[k])] = {"at": 1_760_000_000_000 + k * 1000, "from": "gacha"}
			data["owned"] = owned
			data["shiny"] = {"4": {"at": 1, "from": "gacha"}, "25": {"at": 1, "from": "gacha"}}
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
		400:
			_shot("sem_filtro")
			# Tenho, recém-conseguidos primeiro.
			_dex.call("_cycle_status")
			_dex.call("_cycle_sort")
			_dex.call("_cycle_sort")
		460:
			_shot("com_filtro")
			_dex.call("clear_filters")
			_dex.call("_open_type_pop")
		520:
			_shot("seletor_tipo")
			_dex.call("_set_type", 1) # fogo
			_dex.call("_cycle_status")
			_dex.call("_cycle_status") # faltam
			_dex.call("_toggle_shiny_filter")
		580:
			_shot("vazio")
			var w := _shots[0].get_width()
			var h := _shots[0].get_height()
			var grid := Image.create(w * 2, h * 2, false, _shots[0].get_format())
			for k in _shots.size():
				grid.blit_rect(_shots[k], Rect2i(0, 0, w, h), Vector2i((k % 2) * w, (k / 2) * h))
			grid.save_png("%s/pokedex-filtros.png" % _out)
			quit()
			return true
	return false
