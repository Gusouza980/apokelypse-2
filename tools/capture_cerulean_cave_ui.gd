extends SceneTree

## Capturas das telas da Caverna Cerúlea (plano docs/plans/2026-12-09-kanto.md, K7), empilhadas numa imagem (cada quadro
## 1280×720): o painel da Caverna no mapa de Kanto (aberta com as 8 insígnias); o fim de run da primeira vitória (selo
## "Campeão de Kanto", captura liberada, "Johto: em breve.", MT, moedas e ticket, o Mewtwo capturado); o mapa-múndi com Kanto
## concluída e o aviso de Johto; e o estojo de insígnias com o selo. Save em memória. Precisa de janela.
## Uso: godot --path . -s res://tools/capture_cerulean_cave_ui.gd -- --out=docs/caverna-cerulea-fim.png

const SITE := "cerulean_cave"

var _scene: Node
var _out := "res://docs/caverna-cerulea-fim.png"
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]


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


func _title() -> void:
	if _scene != null:
		_scene.queue_free()
		await _frames(2)
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(3)


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	Regions.record_win(data, "viridian_forest", "normal", 100)
	Regions.grant_badges_for_test(data, "kanto", 8)
	await _title()
	_scene.call("back_to_title")
	await create_timer(6.0).timeout
	_scene.call("open_map")
	await _frames(6)
	var map: Node = _scene.get("_map")
	map.call("open_region", "kanto")
	await _frames(6)
	(map.get("_nodes") as Dictionary)[SITE].grab_focus()
	map.call("select_site", SITE)
	await _frames(10)
	await _shot()
	# Fim de run da primeira vitória, na clareira com o local (o pagamento de verdade: RunDirector._show_end).
	_scene.queue_free()
	_scene = null
	await _frames(2)
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(SITE))
	var clearing := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(clearing)
	await _frames(6)
	var run: Node = clearing.get_node("RunDirector")
	run.set("time", 702.0)
	run.set("kills", 1840)
	run.set("won", true)
	run.set("state", "over")
	paused = true
	run.call("hide_for_end")
	run.call("_show_end")
	await create_timer(4.0).timeout
	await _shot()
	paused = false
	clearing.queue_free()
	await _frames(2)
	cfg.set("site", "")
	# Os avisos de conquista da run de mentira ficam guardados (não cobrem os quadros seguintes).
	root.get_node("Journal").call("hold_toasts", true)
	await _title()
	_scene.call("back_to_title")
	await create_timer(1.0).timeout
	_scene.call("open_map")
	await _frames(20)
	await _shot()
	_scene.call("back_to_title")
	await _frames(4)
	_scene.call("open_badges")
	await create_timer(0.8).timeout
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("capture_cerulean_cave_ui: %s" % path)
	_done = true
