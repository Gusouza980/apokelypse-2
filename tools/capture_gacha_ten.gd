extends SceneTree

## Capturas da tiragem de 10 do gacha (planos gacha-maquina T4 e ivs-e-bolas-do-gacha T5). Precisa de janela.
## Uso: godot --path . --fixed-fps 60 -s res://tools/capture_gacha_ten.gd -- --out=/pasta
## Gira x10 com a seed fixa, quase tudo repetido (IV atual 14), e salva quadros de cada fase (ten_NNN.png)
## e do cartão de comparação aberto na primeira casa com IV melhor (ten_cartao.png).

const SHOTS: Array[int] = [120, 240, 360, 440, 520, 560]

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
	cfg.tickets = 10
	root.get_node("Rng").gacha.seed = 5
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frame += 1
	var cfg: Node = root.get_node("RunConfig")
	if _frame == 3:
		_scene.call("open_gacha")
		_gacha = _scene.get("_gacha")
		var banner: Array[int] = (load("res://scripts/gacha_roll.gd") as GDScript).call("banner", 1)
		var have: Array[int] = [4]
		for i in banner.size():
			if i % 6 != 0:
				have.append(banner[i])
		cfg.owned = have
		for d in have:
			cfg.ivs[d] = PackedInt32Array([14, 14, 14, 14, 14, 14])
	if _frame == 460:
		_gacha.call("_spin", 10)
	var f := _frame - 460
	if f > 0 and SHOTS.has(f):
		root.get_texture().get_image().save_png("%s/ten_%03d.png" % [_out, f])
	if f == 600:
		for i in 10:
			var b := (_gacha.get("_slots") as Array)[i]["btn"] as Button
			if b.has_focus():
				b.pressed.emit()
				break
	if f == 640:
		root.get_texture().get_image().save_png("%s/ten_cartao.png" % _out)
		quit()
		return true
	return false
