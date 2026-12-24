extends SceneTree

## Atrás, à frente e junto ao pé das peças. Com janela, -- --capture=/tmp/depth.png.
const Field := preload("res://scripts/relief_field.gd")
const Gen := preload("res://scripts/world_gen.gd")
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
	await _plant()
	await _safari()
	await _seafoam()
	await _victory()
	if sheet:
		sheet.save_png(capture)
	if not failed:
		print("RELIEF_DEPTH_OK")
	quit(int(failed))


## Usina: peças de lugar fixo com várias bases, a silhueta do gerador (que sai com ele) e o caminho livre entre as peças.
func _plant() -> void:
	root.get_node("RunConfig").set("site", "power_plant")
	scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	map = scene.get_node("ClearingMap")
	var gen := PlantLayout.gens[0]
	player = scene.get_node("Charmander")
	player.set("dev_god", true)
	player.set_physics_process(false)
	player.global_position = gen + Vector2(0, 90)
	(player.get_node("Camera") as Camera2D).reset_smoothing()
	for frame in 8:
		await process_frame
	var field := map.relief
	for b in PlantLayout.BASES:
		var k := int(b.x)
		if k > PlantLayout.Piece.SPOOL:
			break
		var foot := gen + Vector2(PlantLayout.SECTORS[k].y, PlantLayout.SECTORS[k].z)
		var base := foot + Vector2(b.y, PlantLayout.BASE_Y)
		_check(map.solid(base) and map.shot_block(base) == Map.SHOT_PROP, "base da peça %d" % k)
		_check(_opaque(field, base + Vector2(0, -6)) and not _opaque(field, base + Vector2(0, 16)), "silhueta da peça %d" % k)
		_check(map.push_out(base + Vector2(0, -2), 12).distance_to(base) >= b.z + 11.99, "contato atrás da peça %d" % k)
		_check(not map.solid(foot + Vector2(b.y, 40)), "frente livre da peça %d" % k)
	for p in PlantLayout.SECTORS:
		var t := Vector2i(((PlantLayout.gens[p.x] + Vector2(p.y, p.z)) / 32.0).floor())
		_check(Gen.chest_at(t.x, t.y, 9.0) < 0 and Gen.special_at(t.x, t.y) < 0, "peça %d sobre baú ou altar" % p.w)
	_check(field.count >= PlantLayout.bases_of(PlantLayout.Piece.SPOOL).y, "bases da Usina: %d" % field.count)
	_check(_opaque(field, gen + Vector2(0, -40)), "silhueta do gerador")
	for tile in PlantLayout.gens:
		var at := Vector2i((tile / 32.0).floor())
		_check(PlantLayout.cable(at.x, at.y) != 0, "cabo até o gerador")
	_check(PlantLayout.cable(0, 0) != 0, "cabo na chegada")
	get_first_node_in_group("power_generator").call("stash")
	await process_frame
	await process_frame
	_check(not _opaque(field, gen + Vector2(0, -40)) and not map.solid(gen), "gerador guardado")
	scene.queue_free()
	await process_frame


## Zona Safari: as 14 peças altas de lugar fixo (cercas, torre, casa de barcos, bote, esconderijo...) com base e silhueta; o capinzal cobre (canal G) sem bloquear.
func _safari() -> void:
	root.get_node("RunConfig").set("site", SafariLayout.SITE)
	scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	map = scene.get_node("ClearingMap")
	player = scene.get_node("Charmander")
	player.set("dev_god", true)
	player.set_physics_process(false)
	SafariLayout.ensure()
	var seen: Dictionary = {}
	for p in SafariLayout.fixed():
		if not SafariLayout.tall_piece(p.z) or seen.has(p.z):
			continue
		seen[p.z] = true
		player.global_position = Vector2(p.x, p.y + 90)
		(player.get_node("Camera") as Camera2D).reset_smoothing()
		for frame in 8:
			await process_frame
		for b in SafariLayout.BASES:
			if int(b.x) != p.z:
				continue
			var base := Vector2(p.x + b.y, p.y + b.z)
			_check(map.solid(base) and map.shot_block(base) == Map.SHOT_PROP, "Safari: base da peça %d" % p.z)
			_check(map.push_out(base + Vector2(0, -2), 12).distance_to(base) >= b.w + 11.0, "Safari: contato atrás da peça %d" % p.z)
		_check(_opaque(map.relief, Vector2(p.x + SafariLayout.BASES[_first(p.z)].y, p.y - 16)), "Safari: silhueta da peça %d" % p.z)
	_check(seen.size() == 14, "Safari: %d tipos de peça com base" % seen.size())
	var tall := 0
	var shut := 0
	var c := SafariLayout.chunk(2, 0)
	for o in range(0, c.buf.size(), SafariLayout.STRIDE):
		if int(c.buf[o + 8]) < SafariLayout.TALL or int(c.buf[o + 8]) >= SafariLayout.EDGE:
			continue
		var at := Vector2(c.buf[o + 10], c.buf[o + 11])
		tall += int(_opaque(map.relief, at + Vector2(0, -12)))
		shut += int(map.relief.blocks(at, 0.0))
	_check(tall > 40, "Safari: capim no campo de profundidade (%d)" % tall)
	_check(shut <= 8, "Safari: %d touceiras em cima de base" % shut)
	scene.queue_free()
	await process_frame


func _first(piece: int) -> int:
	for k in SafariLayout.BASES.size():
		if int(SafariLayout.BASES[k].x) == piece:
			return k
	return 0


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


## Ilhas Espuma: cada tipo de peça alta com base e silhueta, e a silhueta da pedra que anda com ela sem deixar rastro.
func _seafoam() -> void:
	root.get_node("RunConfig").set("site", SeafoamLayout.SITE)
	scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	map = scene.get_node("ClearingMap")
	player = scene.get_node("Charmander")
	player.set("dev_god", true)
	player.set_physics_process(false)
	var seen: Dictionary = {}
	var all: Array[Vector3i] = SeafoamArt.PLACED.duplicate()
	for ry in range(-3, 3): # os lugares de fora trazem os tipos que a chegada não tem
		for rx in range(-3, 3):
			for q: Vector3i in SeafoamArt._place_set(rx, ry):
				all.append(q)
	for p in all:
		if p.z >= SeafoamArt.LOW or seen.has(p.z):
			continue
		seen[p.z] = true
		player.global_position = Vector2(p.x, p.y + 90)
		(player.get_node("Camera") as Camera2D).reset_smoothing()
		for frame in 8:
			await process_frame
		var alone := true # outra peça logo à frente cobre o pé desta, e está certo
		for q in all:
			alone = alone and (q == p or q.z >= SeafoamArt.LOW or absi(q.x - p.x) > 190 or q.y < p.y or q.y > p.y + 140)
		for b in SeafoamArt.BASES:
			if int(b.x) != p.z:
				continue
			var base := Vector2(p.x + b.y, p.y + SeafoamArt.BASE_Y)
			_check(map.solid(base) and map.shot_block(base) == Map.SHOT_PROP, "Ilhas: base da peça %d" % p.z)
			_check(map.push_out(base + Vector2(0, -2), 12).distance_to(base) >= b.z + 11.0, "Ilhas: contato atrás da peça %d" % p.z)
			if alone:
				_check(not _opaque(map.relief, base + Vector2(0, 24)), "Ilhas: frente livre da peça %d" % p.z)
		var tall := 0
		for x in range(p.x - 80, p.x + 81, 4):
			tall += int(_opaque(map.relief, Vector2(x, p.y - 24)))
		_check(tall >= 4, "Ilhas: silhueta da peça %d (%d)" % [p.z, tall])
	_check(seen.size() == SeafoamArt.LOW - 1, "Ilhas: %d tipos de peça com base" % seen.size())
	var from := SeafoamLayout.ROCK_FROM[1]
	player.global_position = from + Vector2(90, 0)
	(player.get_node("Camera") as Camera2D).reset_smoothing()
	for frame in 8:
		await process_frame
	_check(_opaque(map.relief, from + Vector2(0, -20)), "Ilhas: silhueta da pedra parada")
	map.set_foam_rock(1, from + Vector2(-120, 0))
	_check(_opaque(map.relief, from + Vector2(-120, -20)) and not _opaque(map.relief, from + Vector2(0, -20)), "Ilhas: a silhueta anda com a pedra")
	scene.queue_free()
	await process_frame


func _victory() -> void:
	root.get_node("RunConfig").set("site", VictoryLayout.SITE)
	scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	map = scene.get_node("ClearingMap")
	player = scene.get_node("Charmander")
	player.set("dev_god", true)
	player.set_physics_process(false)
	var seen: Dictionary = {}
	for p in VictoryArt.PLACED:
		if p.z >= VictoryArt.LOW or seen.has(p.z):
			continue
		seen[p.z] = true
		await _look(Vector2(p.x, p.y + 90))
		for b in VictoryArt.BASES:
			if int(b.x) != p.z:
				continue
			var base := Vector2(p.x + b.y, p.y + VictoryArt.BASE_Y)
			_check(map.solid(base) and map.shot_block(base) == Map.SHOT_PROP, "Estrada: base da peça %d" % p.z)
			_check(map.push_out(base + Vector2(0, -2), 12).distance_to(base) >= b.z + 11.0, "Estrada: contato atrás da peça %d" % p.z)
			_check(not _opaque(map.relief, base + Vector2(0, 26)), "Estrada: frente livre da peça %d" % p.z)
		var tall := 0
		for x in range(p.x - 80, p.x + 81, 4):
			tall += int(_opaque(map.relief, Vector2(x, p.y - 24)))
		_check(tall >= (1 if p.z in [VictoryArt.Piece.STANDARD, VictoryArt.Piece.STANDARD_TORN, VictoryArt.Piece.SIGNPOST, VictoryArt.Piece.ASH_POLE] else 4), "Estrada: silhueta da peça %d (%d)" % [p.z, tall])
	_check(seen.size() == VictoryArt.LOW - 2, "Estrada: %d tipos de peça com base" % seen.size()) # os quadros do fogo não são postos
	# Fachadas: a verga encobre quem passa por baixo, o vão e a frente ficam livres; a saída soterrada deixa de encobrir.
	var x := VictoryLayout.door_px(1, false).x
	var foot := VictoryLayout.GATE_Y[0] * 32.0
	var out := foot + (VictoryLayout.NORTH_DOOR.y + 2) * 32.0
	await _look(Vector2(x, foot + 60.0))
	_check(_opaque(map.relief, Vector2(x, foot - 120.0)), "Estrada: a verga encobre")
	_check(not _opaque(map.relief, Vector2(x, foot - 60.0)) and not _opaque(map.relief, Vector2(x, foot + 12.0)), "Estrada: vão livre")
	for d: VictoryDoor in scene.find_children("*", "VictoryDoor", true, false):
		d.reveal()
	await _look(Vector2(x, out + 118.0))
	for frame in 40: # os pedaços da sala entram na fila do mapa
		await process_frame
	await _look(Vector2(x, out + 120.0))
	_check(_opaque(map.relief, Vector2(x, out - 120.0)), "Estrada: a verga da saída encobre")
	for d: VictoryDoor in scene.find_children("*", "VictoryDoor", true, false):
		d.bury_exit()
	await _look(Vector2(x, out + 122.0))
	_check(not _opaque(map.relief, Vector2(x, out - 120.0)), "Estrada: a saída soterrada não encobre")
	scene.queue_free()
	await process_frame


func _look(at: Vector2) -> void:
	player.global_position = at
	(player.get_node("Camera") as Camera2D).reset_smoothing()
	for frame in 8:
		await process_frame


func _opaque(field: Field, world: Vector2) -> bool:
	var size := field.depth.get_size()
	return field.depth.get_pixel(posmod(int(world.x / 2), size.x), posmod(int(world.y / 2), size.y)).r > 0.0
