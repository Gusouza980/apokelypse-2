extends SceneTree

## Atrás, à frente e junto ao pé das peças. Com janela, -- --capture=/tmp/depth.png.
const Field := preload("res://scripts/relief_field.gd")
const Map := preload("res://scripts/clearing_map.gd")
var failed := false
var capture := ""
var sheet: Image
var scene: Node
var map: Map
var player: Node2D


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture = arg.trim_prefix("--capture=")
			sheet = Image.create(960, 5 * 252, false, Image.FORMAT_RGB8)
	_test.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _test() -> void:
	root.get_node("SaveGame").call("use_memory_defaults")
	root.get_node("Rng").set("fixed_seed", 1)
	var halls: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/league_halls.json"))
	for site in ["cerulean_cave", "elite_four"]:
		root.get_node("RunConfig").set("site", site)
		root.get_node("RunConfig").set("dex", 1)
		scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		map = scene.get_node("ClearingMap")
		player = scene.get_node("Charmander")
		player.set("dev_god", true)
		player.set_physics_process(false)
		var cam := player.get_node("Camera") as Camera2D
		cam.top_level = true
		cam.zoom = Vector2(2, 2)
		for stage in (range(4) if site == "elite_four" else [-1]):
			if stage >= 0:
				map.dress_league_hall(stage, halls.stages[stage])
			await _inspect(stage, cam)
		if site == "elite_four":
			map.hold_disc(Vector2.ZERO, 512)
			_check(map.relief.suspended, "duelo suspende as bases")
			map.release_disc()
			_check(not map.relief.suspended, "fim do duelo")
		else:
			var low := PackedFloat32Array()
			low.resize(Field.Deco.INSTANCE_FLOATS * 2)
			low[8] = Field.Deco.SPRING
			low[Field.Deco.INSTANCE_FLOATS + 8] = Field.Deco.FLOATSTONE
			low[Field.Deco.INSTANCE_FLOATS + 10] = 150.0
			map.relief.cave(low)
			_check(map.relief.count == 0, "nascente e pedra suspensa deixam o chão livre")
			map.warp_to(Vector2(-8768, 8256))
			_check(map.relief.count > 0 and map.relief.blocks(map.relief.centers[0], 0), "janela distante")
		scene.queue_free()
		await process_frame
		_check(Obstacles.relief == null, "limpeza das bases")
	if sheet:
		sheet.save_png(capture)
	if not failed:
		print("RELIEF_DEPTH_OK")
	quit(int(failed))


func _inspect(stage: int, cam: Camera2D) -> void:
	var field := map.relief
	var best := INF
	var at := Vector2.ZERO
	var radius := 0.0
	for i in field.count:
		var p := field.centers[i]
		if field.radii[i] < 18.0 or p.length_squared() >= best:
			continue
		if not _opaque(field, p + Vector2(0, -46)):
			continue
		if map.solid(p + Vector2(0, -40)) or map.solid(p + Vector2(0, 40)):
			continue
		best = p.length_squared()
		at = p
		radius = field.radii[i]
	print("stage ", stage, " bases ", field.count, " foot ", at)
	_check(best < INF, "peça alta na câmara %d" % stage)
	_check(map.solid(at) and not field.blocks(at + Vector2(0, 48), 12.0), "colisão restrita ao pé")
	_check(map.push_out(at + Vector2(0, -2), 12).distance_to(at) >= radius + 11.99, "contato atrás")
	_check(map.push_out(at + Vector2(0, 2), 12).distance_to(at) >= radius + 11.99, "contato à frente")
	_check(not load("res://scripts/wild_enemy.gd").can_step(at, false), "corpo terrestre")
	_check(load("res://scripts/wild_enemy.gd").can_step(at, true), "voador")
	_check(map.shot_block(at) != 0, "base bloqueia tiro")
	_check(player.get_node("Sprite").material != null, "material de profundidade")
	if not sheet:
		return
	cam.global_position = at + Vector2(0, -23)
	cam.reset_smoothing()
	for col in 3:
		player.global_position = at + Vector2([-18, 0, 0][col], [-50, -radius - 12, radius + 12][col])
		for frame in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var size := Vector2i(320, 252)
		sheet.blit_rect(image, Rect2i((image.get_size() - size) / 2, size), Vector2i(col, stage + 1) * size)


func _opaque(field: Field, world: Vector2) -> bool:
	var size := field.depth.get_size()
	return field.depth.get_pixel(posmod(int(world.x / 2), size.x), posmod(int(world.y / 2), size.y)).r > 0.0
