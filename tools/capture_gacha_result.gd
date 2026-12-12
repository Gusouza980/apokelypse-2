extends SceneTree

## Captura do resultado da tiragem de 10 (plano 2026-12-12-gacha-resultado-aceitar-todos). Precisa de janela.
## Uso: godot --path . --fixed-fps 60 -s res://tools/capture_gacha_result.gd -- --out=/pasta
## Seed fixa, quase tudo repetido com IVs atuais variados (8 a 23, pela espécie), para aparecerem diferenças verdes,
## vermelhas e iguais. Pula a animação e salva o resultado (resultado.png) e o mesmo depois de [T] (resultado_aceito.png).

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


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)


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
			var v := 8 + (d * 7) % 16
			cfg.ivs[d] = PackedInt32Array([v, v, v, v, v, v])
	if _frame == 60:
		_gacha.call("_spin", 10)
	if _frame == 70:
		_gacha.call("_advance")
	if _frame == 130:
		root.get_texture().get_image().save_png("%s/resultado.png" % _out)
		_key(KEY_T)
	if _frame == 160:
		root.get_texture().get_image().save_png("%s/resultado_aceito.png" % _out)
		quit()
		return true
	return false
