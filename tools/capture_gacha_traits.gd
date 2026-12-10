extends SceneTree

## Capturas da tiragem de 10 com traits (plano 2026-12-10-correcoes-pos-release, item 6). Precisa de janela.
## Uso: XDG_DATA_HOME=/tmp/x godot --path . --fixed-fps 60 -s res://tools/capture_gacha_traits.gd -- --out=/pasta
## Monta 10 tiradas fixas (traits das 5 raridades, novas e repetidas, uma sem trait e um brilhante) e salva o resultado
## (gacha-tiragem-10.png), o detalhe de uma casa com foco (gacha-tiragem-10-detalhe.png) e o cartão aberto (gacha-tiragem-10-cartao.png).

var _scene: Node
var _gacha: Node
var _out := "user://"
var _frame := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.size = Vector2i(1280, 720)
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _iv(v: int) -> PackedInt32Array:
	return PackedInt32Array([v, v, v, v, v, v])


func _item(dex: int, name: String, ball: int, fresh: bool, iv: int, trait_id: String, trait_new: bool, shiny := false) -> Dictionary:
	return {"dex": dex, "name": name, "ball": ball, "shiny": shiny, "shiny_new": shiny, "fresh": fresh, "iv": _iv(iv),
		"ref": PackedInt32Array() if fresh else _iv(14), "refund": 0 if fresh or shiny else [8, 15, 30, 60][ball], "trait": trait_id, "trait_new": trait_new}


func _process(_delta: float) -> bool:
	_frame += 1
	var cfg: Node = root.get_node("RunConfig")
	match _frame:
		2:
			root.get_node("SaveGame").call("use_memory_defaults")
			cfg.dex = 4
			cfg.owned = [4, 1, 7, 25, 74, 92, 129, 133] as Array[int]
			for d: int in cfg.owned:
				cfg.ivs[d] = _iv(14)
		4:
			_scene.call("open_gacha")
			_gacha = _scene.get("_gacha")
		60:
			var items: Array = [
				_item(1, "Bulbasaur", 0, false, 10, "hp:0", true),
				_item(10, "Caterpie", 0, true, 12, "", false),
				_item(25, "Pikachu", 1, false, 20, "atk:1", true),
				_item(7, "Squirtle", 0, false, 14, "spd:0", false),
				_item(129, "Magikarp", 1, false, 18, "typeDef:fighting:2", true),
				_item(74, "Geodude", 0, false, 9, "typeAtk:rock:1", false),
				_item(133, "Eevee", 2, false, 25, "crit:3", true),
				_item(92, "Gastly", 1, false, 16, "", false),
				_item(66, "Machop", 3, true, 28, "homing:4", true),
				_item(4, "Charmander", 2, false, 22, "tokens:3", true, true),
			]
			_gacha.set("_busy", true)
			_gacha.call("_play_ten", items)
		1200:
			root.get_texture().get_image().save_png("%s/gacha-tiragem-10.png" % _out)
			# Foco no brilhante (casa 9): o detalhe mostra a trait por inteiro.
			((_gacha.get("_slots") as Array)[9]["btn"] as Button).grab_focus()
		1215:
			root.get_texture().get_image().save_png("%s/gacha-tiragem-10-detalhe.png" % _out)
			((_gacha.get("_slots") as Array)[6]["btn"] as Button).pressed.emit()
		1260:
			root.get_texture().get_image().save_png("%s/gacha-tiragem-10-cartao.png" % _out)
			quit()
			return true
	return false
