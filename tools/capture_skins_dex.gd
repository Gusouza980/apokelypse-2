extends SceneTree

## Captura da escolha de aparência (plano 2026-12-12-skins-e-shinies-do-web, F3). Precisa de janela; save só na memória.
## Uso: XDG_DATA_HOME=/tmp/x godot --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/capture_skins_dex.gd -- --out=/pasta
## Salva: visual_1_lista (Dados do Charmander: camiseta na lista e o botão Aparência), visual_2_charmander (aba Visual com
## liberadas e a Aurora Boreal trancada), visual_3_pikachu (brilhante e Pão de Mel brilhante trancados), visual_4_giratina
## (geometria própria da skin), visual_5_trancada (cursor numa trancada: silhueta e como conseguir), visual_6_acampamento
## (o parceiro com a skin na fogueira) e visual_7_partida (Charmander Halloween com a Brasa verde).

var _out := "user://"
var _frame := 0
var _title: Node
var _dex: Node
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
	var save: Node = root.get_node("SaveGame")
	match _frame:
		2:
			save.call("use_memory_defaults")
			for d in [1, 4, 5, 6, 25, 26, 172, 109, 110, 487, 94]:
				cfg.call("grant", d)
			cfg.set("dex", 4)
			var data: Dictionary = save.call("data")
			save.call("grant_shiny", 4, "gacha")
			save.call("grant_shiny", 109, "gacha")
			Skins.grant_line(data, 4, "halloween", 1)
			Skins.grant_line(data, 25, "pao-de-mel", 1)
			Skins.grant_line(data, 109, "toxico-aurora", 1)
			Skins.grant_line(data, 487, "halloween", 1)
			save.call("set_appearance", 4, true, "halloween")
			save.call("set_appearance", 109, true, "toxico-aurora")
		360:
			# Acampamento, aba Jogar: a placa do parceiro com o atalho Visual (depois do aviso de conquista sumir).
			_title.call("back_to_title")
		400:
			_shot("visual_0_placa")
			_title.call("open_looks")
			_dex = _title.get("_dex")
		470:
			_shot("visual_2_charmander")
			_dex.call("_set_tab", 0)
		530:
			_shot("visual_1_lista")
			_dex.call("open_looks")
			_dex.call("_select", 25)
		590:
			_shot("visual_3_pikachu")
			_dex.call("_select", 487)
		650:
			_shot("visual_4_giratina")
			_dex.call("_select", 4)
		660:
			_dex.call("look_key", KEY_D) # da Halloween brilhante (em uso) para a Aurora Boreal trancada
		710:
			_shot("visual_5_trancada")
			_dex.call("look_key", KEY_D) # volta ao começo (anda em volta): Normal
			_dex.call("look_key", KEY_D) # cartão Brilhante (sem skin)
		720:
			_dex.call("look_key", KEY_X) # usa: Charmander brilhante sem skin
		770:
			_shot("visual_5c_usou")
			_dex.call("_select", 109)
		830:
			_shot("visual_5b_koffing")
			# Volta à Halloween brilhante para o acampamento e a partida.
			root.get_node("SaveGame").call("set_appearance", 4, true, "halloween")
			_title.call("back_to_title")
		900:
			_shot("visual_6_acampamento")
			_title.queue_free()
			_run = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_run)
		1090:
			_shot("visual_7_partida")
			quit()
			return true
	return false
