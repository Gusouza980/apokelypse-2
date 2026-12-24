extends SceneTree

## Capturas da região de Johto (plano docs/plans/2026-12-24-johto.md, J0): mapa-múndi com Johto aberta, o mapa regional e o
## estojo de insígnias. Save em memória. Precisa de janela. Uso: -- --dir=docs/johto

var _dir := "res://docs/johto"
var _on := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)


func _process(_d: float) -> bool:
	if not _on:
		_on = true
		_run()
	return _done


func _snap(n: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, n])


func _run() -> void:
	var sv := root.get_node("SaveGame")
	sv.call("use_memory_defaults")
	var save: Dictionary = sv.call("data")
	for s in Regions.region("kanto").sites:
		Regions.record_win(save, s.id, "normal", 1000)
	var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
	root.add_child(map)
	map.call("open", "normal")
	map.call("focus_default")
	await _snap("mundo")
	map.call("open_region", "johto")
	await _snap("regiao")
	map.queue_free()
	var case: Control = (load("res://scripts/badge_case_ui.gd") as GDScript).new()
	root.add_child(case)
	case.call("open", "johto")
	case.call("focus_default")
	await _snap("estojo")
	_done = true
