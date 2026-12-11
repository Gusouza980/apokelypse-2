extends SceneTree

## Captura da tela real do mapa-múndi (plano docs/plans/2026-12-11-mapa-mundi.md): textura com o shader
## pixel_map, moldura, pinos e plaquinhas, num quadro 1280×720. Precisa de janela.
## Uso: godot --path . -s res://tools/capture_world_map.gd -- --out=docs/world-map/tela-jogo.png

var _scene: Node
var _out := "res://docs/world-map/tela-jogo.png"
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


func _run() -> void:
	for k in 3:
		await process_frame
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	_scene.call("back_to_title")
	# Espera o aviso de conquista do diário (save em memória) sumir.
	await create_timer(6.0).timeout
	_scene.call("open_map")
	for k in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	img.save_png(path)
	print("capture_world_map: %s" % path)
	_done = true
