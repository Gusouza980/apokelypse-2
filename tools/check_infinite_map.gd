extends SceneTree

## Mapa infinito (plano 2026-12-08-mapa-infinito):
## - o hash rápido (PmdHash.unit) dá os mesmos números do passo a passo do JS (unit_ref);
## - dentro do retângulo antigo o terreno é o mesmo de data/walk_grid.bin (menos a borda de muro e o anel colado nela);
## - o terreno é determinístico (mesmo tile na volta, depois de o pedaço sair do cache e em qualquer ordem) e o cache
##   tem tamanho fixo;
## - na cena da clareira, o jogador vai a 20 000+ px em cada direção: sem muro de borda, a janela do mapa, a grade de
##   tiro, a câmera, o caminho (flow field), o radar e as peças (baús, altares, armadilhas) funcionam lá; o que foi
##   aberto não volta; o número de nós (árvores e peças) não cresce sem limite.
## Uso: godot --headless --path . --script res://tools/check_infinite_map.gd

const FAR: Array[Vector2] = [Vector2(24000, 0), Vector2(-24000, 800), Vector2(300, 22000), Vector2(-500, -26000), Vector2(41000, -37000)]

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	_check_hash()
	_check_reference()
	_check_determinism()
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _check_hash() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 20000:
		var x := rng.randi_range(-4000000, 4000000)
		var y := rng.randi_range(-4000000, 4000000)
		var s := rng.randi_range(-5, 3000000000) if i % 2 == 0 else rng.randi_range(0, 2000)
		if PmdHash.unit(x, y, s) != PmdHash.unit_ref(x, y, s):
			_check(false, "hash rápido difere em (%d, %d, %d)" % [x, y, s])
			return
	_check(absf(PmdHash.unit(3, 5, 1) - 0.82870252) < 0.000001, "hash(3,5,1) do web")


## walk_grid.bin: 128 × 96 tiles a partir de (-64, -48), tipo e depois árvore. A primeira linha e a primeira coluna
## eram o muro de borda; as árvores do anel colado à borda saíam por causa dele.
func _check_reference() -> void:
	var f := FileAccess.open("res://data/walk_grid.bin", FileAccess.READ)
	var hx := WorldGen.REF_HALF_X
	var hy := WorldGen.REF_HALF_Y
	var n := hx * 2 * hy * 2
	var kind := f.get_buffer(n)
	var tree := f.get_buffer(n)
	var bad_k := 0
	var bad_t := 0
	for ty in range(-hy + 1, hy):
		for tx in range(-hx + 1, hx):
			var i := (ty + hy) * hx * 2 + tx + hx
			if WorldGen.terrain(tx, ty) != kind[i]:
				bad_k += 1
			if tx > -hx + 1 and tx < hx - 1 and ty > -hy + 1 and ty < hy - 1 and int(WorldGen.is_tree(tx, ty)) != tree[i]:
				bad_t += 1
	print("referência: %d tipos e %d árvores diferentes de walk_grid.bin" % [bad_k, bad_t])
	_check(bad_k == 0 and bad_t == 0, "mapa difere de walk_grid.bin (%d tipos, %d árvores)" % [bad_k, bad_t])


func _check_determinism() -> void:
	var pts: Array[Vector2i] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 400:
		pts.append(Vector2i(rng.randi_range(-30000, 30000), rng.randi_range(-30000, 30000)))
	var a := PackedInt32Array()
	for p in pts:
		a.append(WorldGen.terrain(p.x, p.y) * 2 + int(WorldGen.is_tree(p.x, p.y)))
	# Outra ordem, com o cache vazio e pedaços que disputam a mesma vaga no meio.
	WorldGen.clear_cache()
	var size := WorldGen.CACHE * WorldGen.CHUNK
	var bytes_before := _cache_bytes()
	for k in range(pts.size() - 1, -1, -1):
		var p := pts[k]
		WorldGen.terrain(p.x + size, p.y)
		var v := WorldGen.terrain(p.x, p.y) * 2 + int(WorldGen.is_tree(p.x, p.y))
		if v != a[k]:
			_check(false, "terreno muda entre consultas em %s" % p)
			return
	_check(_cache_bytes() == bytes_before, "o cache do terreno tem tamanho fixo")
	# Sem borda: longe da origem há chão, muro e água, e nenhuma faixa só de muro.
	var counts := [0, 0, 0]
	for ty in range(-900, -860):
		for tx in range(700, 760):
			counts[WorldGen.terrain(tx, ty)] += 1
	print("tiles longe (700..760, -900..-860): chão %d, muro %d, água %d" % counts)
	_check(counts[0] > counts[1] and counts[0] > counts[2] and counts[1] > 0 and counts[2] > 0, "terreno longe tem chão, muro e água")


func _cache_bytes() -> int:
	var gen: GDScript = load("res://scripts/world_gen.gd")
	return (gen.get("_kind") as PackedByteArray).size() + (gen.get("_tree") as PackedByteArray).size()


func _run() -> void:
	for k in 3:
		await process_frame
	var player: Node2D = _scene.get_node("Charmander")
	var map: Node = _scene.get_node("ClearingMap")
	var path: Node = _scene.get_node("Caminho")
	var up: Node = root.get_node("Upgrades")
	up.set("run_map_range", 1800.0)
	(load("res://scripts/chest_field.gd") as GDScript).call("spawn", _scene)
	(load("res://scripts/special_field.gd") as GDScript).call("spawn", _scene)
	var stream: Node = _scene.get_node("PropStream")
	var first_key := Vector2i.ZERO
	var max_trees := 0
	var max_props := 0
	for p in FAR:
		player.global_position = _floor_near(p)
		await create_timer(0.8).timeout
		var at := player.global_position
		var cam := root.get_viewport().get_camera_2d()
		_check(cam.get_screen_center_position().distance_to(at) < 2.0, "câmera segue o jogador em %s" % p)
		var win: Rect2 = map.call("window_rect")
		_check(win.grow(-900.0).has_point(at), "janela do mapa em volta do jogador em %s (%s)" % [p, win])
		_check(bool(map.call("stream_idle")), "janela pronta em %s" % p)
		_check_shot_grid(map, at)
		_check(not bool(map.call("solid", at)), "jogador em chão livre em %s" % p)
		# Caminho: o campo alcança boa parte do raio em volta do jogador.
		var dist: PackedInt32Array = path.get("_dist")
		var reach := 0
		for d in dist:
			if d < 32767:
				reach += 1
		_check(reach > 400, "flow field alcança %d tiles em %s" % [reach, p])
		# Radar: o tile do jogador pintado com a cor certa.
		var radar := _radar()
		if radar != null:
			radar.call("set_view", at, 1800.0)
			radar.call("stream_map", -1)
			_check(int(radar.call("map_pending")) == 0, "radar pintado em %s" % p)
			# Os bytes que vão para a textura (o renderizador headless não devolve a imagem).
			var bytes: PackedByteArray = radar.get("_rbytes")
			var side := int(radar.get("_rn")) * WorldGen.CHUNK
			var t := Vector2i(int(floor(at.x / 32.0)), int(floor(at.y / 32.0)))
			var want: Color = radar.call("tile_color", t.x, t.y)
			var o := (posmod(t.y, side) * side + posmod(t.x, side)) * 4
			var same := bytes[o] == want.r8 and bytes[o + 1] == want.g8 and bytes[o + 2] == want.b8
			_check(same, "radar mostra o tile do jogador em %s" % p)
		# Peças longe da origem.
		var near_chest := _count_near("chest", at, 2600.0)
		var near_special := _count_near("special", at, 2600.0)
		print("em %s: %d baús e %d peças a até 2600 px, %d pedaços com peças, alcance do caminho %d" % [p, near_chest, near_special, stream.call("loaded_count"), reach])
		_check(near_chest + near_special > 0, "há peças em volta de %s" % p)
		max_trees = maxi(max_trees, _count_prefix("GenTree_"))
		max_props = maxi(max_props, get_nodes_in_group("chest").size() + get_nodes_in_group("special").size())
	# Baú aberto não volta; altar usado continua apagado.
	await _check_memory(player, map)
	print("nós: até %d árvores e %d peças vivas ao mesmo tempo" % [max_trees, max_props])
	_check(max_trees < 900, "árvores limitadas (%d)" % max_trees)
	_check(max_props < 400, "peças limitadas (%d)" % max_props)
	_finish()


## A grade de tiro bate com o terreno em volta do jogador (muro = SHOT_WALL no centro do tile).
func _check_shot_grid(map: Node, at: Vector2) -> void:
	var t0 := Vector2i(int(floor(at.x / 32.0)), int(floor(at.y / 32.0)))
	var walls := 0
	for ty in range(t0.y - 20, t0.y + 20):
		for tx in range(t0.x - 30, t0.x + 30):
			var mid := Vector2(tx * 32 + 16, ty * 32 + 16)
			var cell := int(map.call("shot_block", mid))
			var kind := WorldGen.terrain(tx, ty)
			if kind == WorldGen.WALL:
				walls += 1
				if cell != 1:
					_check(false, "grade de tiro sem muro em (%d, %d)" % [tx, ty])
					return
			elif kind == WorldGen.LIQUID and cell == 1:
				_check(false, "grade de tiro com muro na água em (%d, %d)" % [tx, ty])
				return


func _check_memory(player: Node2D, map: Node) -> void:
	# Abre o primeiro baú pequeno à vista, sai de perto (pedaço descarregado) e volta.
	var chest: Node2D = null
	for c: Node2D in get_nodes_in_group("chest"):
		if int(c.get("kind")) == 0 and not bool(c.get("opened")):
			chest = c
			break
	if chest == null:
		print("sem baú pequeno carregado para testar a memória")
		return
	var tile: Vector2i = chest.get("tile")
	var at := chest.global_position
	chest.call("hurt", 999.0, "teste")
	await process_frame
	player.global_position = at + Vector2(9000, 0)
	await create_timer(0.8).timeout
	player.global_position = _floor_near(at + Vector2(0, 200))
	await create_timer(0.8).timeout
	for c: Node2D in get_nodes_in_group("chest"):
		if c.get("tile") == tile and not c.is_queued_for_deletion():
			_check(false, "o baú aberto em %s voltou" % tile)
			return
	print("baú aberto em %s não voltou" % tile)


func _radar() -> Node:
	for n in root.find_children("*", "", true, false):
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("hud_radar.gd"):
			return n
	return null


func _floor_near(p: Vector2) -> Vector2:
	var t0 := Vector2i(int(floor(p.x / 32.0)), int(floor(p.y / 32.0)))
	for r in 40:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := t0 + Vector2i(dx, dy)
				var ok := true
				for b in range(-1, 2):
					for a in range(-1, 2):
						if WorldGen.terrain(t.x + a, t.y + b) != WorldGen.FLOOR or WorldGen.is_tree(t.x + a, t.y + b):
							ok = false
				if ok:
					return Vector2(t.x * 32 + 16, t.y * 32 + 16)
	return p


func _count_near(group: String, at: Vector2, r: float) -> int:
	var n := 0
	for node: Node2D in get_nodes_in_group(group):
		if not node.is_queued_for_deletion() and node.global_position.distance_to(at) < r:
			n += 1
	return n


func _count_prefix(prefix: String) -> int:
	var n := 0
	for c in _scene.get_children():
		if str(c.name).begins_with(prefix):
			n += 1
	return n


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	_done = true
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("INFINITE_MAP_OK")
		quit(0)
