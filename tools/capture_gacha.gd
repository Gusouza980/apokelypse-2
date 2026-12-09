extends SceneTree

## Capturas do gacha (plano gacha-maquina). Precisa de janela.
## Uso: godot --path . -s res://tools/capture_gacha.gd -- --out=/pasta
## Salva a tela do gacha em alguns estados (TAG.png): máquina, banner 5, depois de girar, sem ticket.

var _scene: Node
var _gacha: Node
var _out := "user://"
var _frame := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7, 25, 129, 133] as Array[int]
	cfg.tickets = 12
	cfg.tickets_ten = 1
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _shot(tag: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, tag])


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		3:
			_scene.call("open_gacha")
			_gacha = _scene.get("_gacha")
		420:
			_shot("gacha_1_maquina")
			_gacha.call("_step_gen", 4)
		480:
			_shot("gacha_2_banner5")
			_gacha.call("_spin", 1)
		490:
			_shot("gacha_3_girou")
			var cfg: Node = root.get_node("RunConfig")
			cfg.tickets = 0
			cfg.tickets_ten = 0
			_gacha.call("refresh")
			_gacha.call("_spin", 10)
		505:
			_shot("gacha_4_sem_ticket")
			quit()
			return true
	return false
