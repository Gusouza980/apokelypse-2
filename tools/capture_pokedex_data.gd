extends SceneTree

## Captura da aba Dados da Pokédex (plano ivs-e-bolas-do-gacha, T8). Precisa de janela.
## Uso: godot --path . --fixed-fps 60 -s res://tools/capture_pokedex_data.gd -- --out=/pasta
## Squirtle com IVs variados (um 31) e o Charmander neutro; salva dados_squirtle.png e dados_charmander.png.

var _scene: Node
var _out := "user://"
var _frame := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 7, 1] as Array[int]
	cfg.ivs[4] = Ivs.neutral()
	cfg.ivs[7] = PackedInt32Array([31, 9, 22, 17, 4, 26])
	cfg.ivs[1] = Ivs.neutral()
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		3:
			_scene.call("open_dex")
			_scene.get("_dex").call("_select", 7)
		400:
			root.get_texture().get_image().save_png("%s/dados_squirtle.png" % _out)
			_scene.get("_dex").call("_select", 4)
		460:
			root.get_texture().get_image().save_png("%s/dados_charmander.png" % _out)
			quit()
			return true
	return false
