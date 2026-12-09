extends SceneTree

## Captura da tela de melhorias (aba Progresso do acampamento). Precisa de janela.
## Uso: godot --path . --fixed-fps 60 -s res://tools/capture_upgrades.gd -- --out=/pasta [--tag=antes] [--tenda]
## Salva TAG_poke.png (aba Pokémon) e TAG_trainer.png (aba Treinador). Com --tenda, a Tenda de Pesquisa (plano
## hud-melhorias); sem ele, o resumo da aba Progresso (salva só TAG_poke.png). Com --compra (e --tenda), compra a Vitalidade e os
## Reflexos (último nível) e salva TAG_compra1.png e TAG_compra2.png no meio da animação.

var _scene: Node
var _out := "user://"
var _tag := "melhorias"
var _frame := 0
var _tenda := false
var _compra := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--tag="):
			_tag = arg.substr(6)
		elif arg == "--tenda":
			_tenda = true
		elif arg == "--compra":
			_compra = true
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 7, 1] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		2:
			# Um save de exemplo: moedas, níveis de uma linha em estados variados (um no máximo) e do treinador.
			var data: Dictionary = root.get_node("SaveGame").call("data")
			data["coins"] = 6000 if _compra else 1500
			data["pupg"] = {"4": {"hp": 3, "atk": 5, "spd": 2, "cd": 7 if _compra else 8, "def": 1, "xp": 8}}
			data["tupg"] = {"coins": 2, "magnet": 1}
			data["pdiff"] = {"4": 0}
		3:
			if _tenda:
				_scene.call("open_upgrades")
			else:
				_scene.call("select_tab", "progress")
		40:
			if _compra:
				var nodes: Dictionary = (_scene.get("_upgrades") as Node).get("_nodes")
				((nodes["poke/hp"] as Dictionary)["button"] as Button).pressed.emit()
				return false
			root.get_texture().get_image().save_png("%s/%s_poke.png" % [_out, _tag])
			if _tenda:
				(_scene.get("_upgrades") as Node).call("show_kind", "trainer")
			else:
				quit()
				return true
		46:
			if _compra:
				root.get_texture().get_image().save_png("%s/%s_compra1.png" % [_out, _tag])
		70:
			if _compra:
				var nodes: Dictionary = (_scene.get("_upgrades") as Node).get("_nodes")
				((nodes["poke/cd"] as Dictionary)["button"] as Button).pressed.emit()
		78:
			if _compra:
				root.get_texture().get_image().save_png("%s/%s_compra2.png" % [_out, _tag])
				quit()
				return true
		80:
			root.get_texture().get_image().save_png("%s/%s_trainer.png" % [_out, _tag])
			quit()
			return true
	return false
