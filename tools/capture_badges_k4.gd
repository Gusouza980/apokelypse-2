extends SceneTree

## Capturas do estojo de insígnias (plano docs/plans/2026-12-09-kanto.md, K4), empilhadas numa imagem (cada quadro
## 1280×720): nenhuma insígnia, 4 (Segundo Fôlego ativo) e 8 (os dois marcos). As insígnias vêm de
## Regions.grant_badges_for_test (save em memória). Precisa de janela.
## Uso: godot --path . -s res://tools/capture_badges_k4.gd -- --out=docs/insignias.png

var _scene: Node
var _out := "res://docs/insignias.png"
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
	# Espera o aviso de conquista do diário (save em memória) sumir.
	await create_timer(6.0).timeout
	var data: Dictionary = save.call("data")
	for n in [0, 4, 8]:
		Regions.grant_badges_for_test(data, "kanto", n)
		_scene.call("back_to_title")
		_scene.call("open_badges")
		await create_timer(0.6).timeout
		if n == 4:
			# Foco numa conquistada (Celadon) para o detalhe mostrar a dificuldade e o bônus.
			(_scene.get("_badges") as Control).call("card", "celadon_gym").grab_focus()
		await _frames(6)
		await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("capture_badges_k4: %s" % path)
	_done = true
