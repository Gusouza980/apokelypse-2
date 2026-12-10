extends SceneTree

## Captura do brilhante nos três lugares (plano 2026-12-10-correcoes-pos-release, item 1). Precisa de janela.
## Uso: XDG_DATA_HOME=/tmp/x godot --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/capture_shiny_paths.gd -- --out=/pasta
## Tira um brilhante no gacha (chance 1, save em memória) e salva shiny_1_gacha.png (fim da cena), shiny_2_pokedex.png (ficha dele,
## sem clicar em nada) e shiny_3_partida.png (a partida com ele de parceiro).

var _out := "user://"
var _frame := 0
var _title: Node
var _gacha: Node
var _dex := 0
var _run: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.size = Vector2i(1280, 720)
	root.get_node("Rng").set("fixed_seed", 7)
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)


func _shot(tag: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, tag])


func _process(_delta: float) -> bool:
	_frame += 1
	var cfg: Node = root.get_node("RunConfig")
	match _frame:
		2:
			root.get_node("SaveGame").call("use_memory_defaults")
			cfg.set("dex", 4)
			cfg.set("tickets", 10)
			root.get_node("Balance").set("gacha_shiny_chance", 1.0)
		30:
			_title.call("open_gacha")
			_gacha = _title.get("_gacha")
			_gacha.call("_spin", 1)
		420:
			_shot("shiny_1_gacha")
			_dex = int((_gacha.get("_iv_item") as Dictionary)["dex"])
			_gacha.call("_end_scene")
			_title.call("back_to_title")
			_title.call("open_dex")
		440:
			_title.get("_dex").call("_select", _dex)
		480:
			_shot("shiny_2_pokedex")
			cfg.call("choose_partner", _dex)
			_title.queue_free()
			_run = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_run)
		620:
			_shot("shiny_3_partida")
			print("dex %d" % _dex)
			quit()
			return true
	return false
