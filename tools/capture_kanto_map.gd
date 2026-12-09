extends SceneTree

## Capturas do mapa-múndi e do mapa de Kanto (plano docs/plans/2026-12-09-kanto.md, K1), empilhadas numa imagem (cada
## quadro 1280×720): a aba Jogar com o resumo; o mapa-múndi; Kanto num save novo (Floresta escolhida); Kanto com
## progresso (Floresta, Monte Lua e 4 ginásios vencidos), Viridian bloqueado; e o Difícil de Saffron. Precisa de janela.
## Uso: godot --path . -s res://tools/capture_kanto_map.gd -- --out=docs/kanto-mapa.png

var _scene: Node
var _out := "res://docs/kanto-mapa.png"
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	img.convert(Image.FORMAT_RGBA8)
	_shots.append(img)


func _run() -> void:
	await _frames(3)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	_scene.call("back_to_title")
	# Espera o aviso de conquista do diário (save em memória: "Primeiro parceiro") sumir.
	await create_timer(6.0).timeout
	await _shot()
	_scene.call("open_map")
	await _frames(20)
	await _shot()
	var map: Node = _scene.get("_map")
	map.call("open_region", "kanto")
	await _frames(10)
	await _shot()
	var data: Dictionary = save.call("data")
	for id in ["viridian_forest", "mt_moon", "pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym"]:
		Regions.record_win(data, id, "normal", 1)
	map.call("back")
	map.call("open_region", "kanto")
	await _frames(4)
	map.call("select_site", "viridian_gym")
	(map.find_child("Local_viridian_gym", true, false) as Button).grab_focus()
	await _frames(10)
	await _shot()
	map.call("select_site", "saffron_gym")
	(map.find_child("Local_saffron_gym", true, false) as Button).pressed.emit()
	(map.find_child("Modo_hard", true, false) as Button).grab_focus()
	await _frames(10)
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("capture_kanto_map: %s" % path)
	_done = true
