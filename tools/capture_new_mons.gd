extends SceneTree

## Os seis Pokémon do plano 2026-12-24-seis-pokemon-spritecollab em partida: cada um andando e atirando, e a evolução Rolycoly → Carkol.
## Uso: XDG_DATA_HOME=/tmp/x godot --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/capture_new_mons.gd -- --out=/pasta

const MONS: Array[int] = [593, 838, 865, 879, 948, 1025]


func _initialize() -> void:
	var out := "user://"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	root.size = Vector2i(1280, 720)
	root.get_node("Rng").set("fixed_seed", 7)
	await process_frame
	var cfg := root.get_node("RunConfig")
	root.get_node("SaveGame").call("use_memory_defaults")
	for dex: int in ([837] as Array[int]) + MONS:
		cfg.call("grant", dex)
		cfg.set("dex", dex)
		var run: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(run)
		await _frames(100)
		if dex == 837:
			run.get_node("RunDirector").call("debug_evolve")
			for i in 4:
				await _frames(75)
				root.get_texture().get_image().save_png("%s/evo_%d.png" % [out, i])
			await _frames(200)
		_key(KEY_D, true)
		root.warp_mouse(Vector2(940, 420))
		await _frames(50)
		root.get_texture().get_image().save_png("%s/mon_%d.png" % [out, dex])
		_key(KEY_D, false)
		print("SHOT ", dex, " ", (run.get_node("Charmander/Sprite") as Sprite2D).texture.resource_path)
		run.queue_free()
		await _frames(3)
	quit()


func _key(key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
