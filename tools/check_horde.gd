extends SceneTree

## Testes da fatia horda-em-lote (docs/plans/2026-11-28-horda-em-lote.md).
## T2: RNG com seed. A mesma seed reproduz spawn e loot; streams são independentes.
## T3: Balance carrega data/balance.json com os valores de antes da migração.
## T4: SpatialGrid.query_circle bate com força bruta.
## T5: HordeSystem repete o wild_enemy tick a tick; morte, loot e handles.
## T6: HordeRender usa a mesma folha, direção, quadro e âncora do PmdSprite; ordem por Y; flash;
## retângulo de culling cobrindo o mundo.
## T7: Combat (consultas contra força bruta, refs, fenda, contagens) com horda e nós.
## T9: flow field sem cache dá a mesma direção de antes da T9 em 20 000 posições fixas.
## Uso: godot --headless --path . -s tools/check_horde.gd

var _failed := false
var _frames := 0


func _process(_delta: float) -> bool:
	# A árvore só existe depois do primeiro frame; rodar tudo de uma vez no segundo.
	_frames += 1
	if _frames < 2:
		return false
	_run()
	return true


func _run() -> void:
	_check_balance()
	_check_grid()
	_check_horde_port()
	_check_render()
	_check_combat()
	_check_streams()
	_check_spawn_repeats()
	_check_steer()
	if _failed:
		quit(1)
		return
	print("check_horde: ok")
	quit(0)


func _fail(msg: String) -> void:
	push_error(msg)
	_failed = true


## `burn_damage_per_stack` 2.0 → 3.0: desvio de equilíbrio do plano 2026-12-06-balanceamento-fogo-fantasma.
## Valores de antes da T3 (literais que estavam em easy_phase.gd, wild_enemy.gd e run_config.gd); o anel de spawn vem do plano horda-variada, T1.
func _check_balance() -> void:
	var bal: Node = root.get_node("Balance")
	var expected := {
		"horde_radius": 14.0, "horde_stop_margin": 12.0, "touch_cooldown": 0.7,
		"burn_tick": 0.55, "burn_first_tick": 0.2, "burn_damage_per_stack": 3.0, "hit_flash": 0.16, "easy_speed_mul": 0.85,
		"spawn_density": 0.24, "spawn_boss_pressure": 0.25, "spawn_alive_cap": 96,
		"ring_margin_min": 10.0, "ring_margin_max": 70.0,
		"heal_chance": 0.012, "magnet_chance": 0.008, "bomb_chance": 0.006, "ticket_chance": 1.0 / 750.0,
	}
	for key: String in expected:
		if not is_equal_approx(float(bal.get(key)), float(expected[key])):
			_fail("Balance.%s = %s, esperava %s" % [key, str(bal.get(key)), str(expected[key])])
	for t: float in [0.0, 30.0, 300.0, 900.0]:
		var old := (1.6 + t * 0.028 + pow(t / 60.0, 1.6) * 0.5) * 0.24
		if not is_equal_approx(float(bal.call("spawn_rate", t)), old):
			_fail("Balance.spawn_rate(%s) mudou" % t)


## 1000 consultas aleatórias contra força bruta, com itens dentro e fora dos limites,
## pontos repetidos, raio zero e uma reconstrução menor depois de uma maior.
func _check_grid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var bounds := Rect2(-2048, -1536, 4096, 3072)
	var grid := SpatialGrid.new(bounds, 16)
	var pos := PackedVector2Array()
	pos.resize(1500)
	var out := PackedInt32Array()
	out.resize(1500)
	var wide := bounds.grow(300.0)
	for i in pos.size():
		pos[i] = Vector2(rng.randf_range(wide.position.x, wide.end.x), rng.randf_range(wide.position.y, wide.end.y))
	pos[1] = pos[0]
	for count: int in [1500, 1000]:
		grid.rebuild(pos, count)
		for q in 500:
			var center := Vector2(rng.randf_range(wide.position.x, wide.end.x), rng.randf_range(wide.position.y, wide.end.y))
			if q % 50 == 0:
				center = pos[rng.randi_range(0, count - 1)]
			var radius := 0.0 if q % 97 == 0 else rng.randf_range(1.0, 260.0)
			var n := grid.query_circle(center, radius, out)
			var got := Array(out.slice(0, n))
			got.sort()
			var want: Array = []
			for i in count:
				if pos[i].distance_squared_to(center) <= radius * radius:
					want.append(i)
			if got != want:
				_fail("grade: consulta %d (n=%d, r=%.1f) deu %d itens, força bruta %d" % [q, count, radius, got.size(), want.size()])
				return
	# Buffer pequeno: para ao encher, sem estourar.
	var small := PackedInt32Array()
	small.resize(3)
	if grid.query_circle(Vector2.ZERO, 5000.0, small) != 3:
		_fail("grade: buffer cheio não limitou o resultado a 3")


## Os mesmos inimigos como nós wild_enemy e no HordeSystem, avançados lado a lado com o mesmo dt.
func _check_horde_port() -> void:
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for gone in ["FaseFacil"]:
		var node := scene.get_node_or_null(gone)
		if node:
			node.free()
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	player.set_process(false)
	player.set_physics_process(false)
	var field: Node = get_first_node_in_group("path")
	var map: Node = scene.get_node("ClearingMap")
	var cast: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	# A horda da clareira. A classe não é citada direto: isso compilaria horde_system.gd antes dos
	# autoloads, que ela usa.
	var horde: Node2D = scene.get_node("Horda")
	var horde_script: GDScript = horde.get_script()
	horde.set_physics_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var wild: Array[Node2D] = []
	var handles := PackedInt32Array()
	while wild.size() < 60:
		var at := player.global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 700.0)
		if bool(map.call("solid", at)):
			continue
		var sid := rng.randi_range(0, cast.size() - 1)
		var body := Node2D.new()
		body.set_script(load("res://scripts/wild_enemy.gd"))
		scene.add_child(body)
		body.global_position = at
		body.call("setup", cast[sid])
		body.set_process(false)
		wild.append(body)
		handles.append(horde.spawn(sid, at))
	var dt := 1.0 / 60.0
	field.call("_process", 1.0)
	var touched := 0
	var walked := 0
	for step in 300:
		if step == 30:
			for k in 6:
				wild[k].call("ignite", 3)
				horde.ignite(k, 3)
		field.call("_process", dt)
		for body in wild:
			body.call("_process", dt)
		horde.tick(dt)
		for k in wild.size():
			var body := wild[k]
			var sprite: Node = body.get_node("Sprite")
			var why := ""
			if body.global_position.distance_to(horde.pos[k]) > 0.01:
				why = "posição %s x %s" % [body.global_position, horde.pos[k]]
			elif int(sprite.get("facing")) != horde.facing[k]:
				why = "direção %d x %d" % [int(sprite.get("facing")), horde.facing[k]]
			elif int(sprite.get("_frame")) != horde.frame[k]:
				why = "quadro %d x %d" % [int(sprite.get("_frame")), horde.frame[k]]
			elif float(body.get("hp")) != horde.hp[k]:
				why = "vida %s x %s" % [body.get("hp"), horde.hp[k]]
			elif float(body.get("_touch_cd")) != horde.touch_cd[k]:
				why = "recarga de contato %s x %s" % [body.get("_touch_cd"), horde.touch_cd[k]]
			if why != "":
				_fail("horda: inimigo %d no tick %d diverge (%s)" % [k, step, why])
				root.remove_child(scene)
				scene.free()
				return
			if horde.touch_cd[k] > 0.0:
				touched += 1
			if (horde.flags[k] & int(horde_script.FLAG_WALK)) != 0:
				walked += 1
	if touched == 0 or walked == 0:
		_fail("horda: o teste não exercitou contato (%d) ou andar (%d)" % [touched, walked])
	if horde.hp[0] >= horde.max_hp[0]:
		_fail("horda: a queimadura não tirou vida")
	# Morte: nota de abate, gema, handle morto e swap-remove preservando os outros handles.
	var run: Node = get_first_node_in_group("run")
	var kills := int(run.get("kills"))
	var gems_before := _count_script(scene, "xp_gem.gd")
	var last_handle := handles[handles.size() - 1]
	horde.hurt(5, 9999.0, "teste")
	if horde.is_alive(handles[5]):
		_fail("horda: handle continua vivo depois da morte")
	if horde.alive_count() != 59 or horde.count != 60:
		_fail("horda: morto deveria sair só no próximo tick (alive=%d count=%d)" % [horde.alive_count(), horde.count])
	horde.tick(dt)
	if horde.count != 59:
		_fail("horda: swap-remove não removeu (count=%d)" % horde.count)
	if horde.index_of(last_handle) != 5:
		_fail("horda: o último deveria ocupar o índice 5, está em %d" % horde.index_of(last_handle))
	if int(run.get("kills")) != kills + 1:
		_fail("horda: note_kill não foi chamado")
	if _count_script(scene, "xp_gem.gd") != gems_before + 1:
		_fail("horda: a morte não soltou gema")
	# Slot reaproveitado ganha geração nova: o handle antigo continua morto.
	var fresh: int = horde.spawn(0, player.global_position + Vector2(300, 0))
	if horde.is_alive(handles[5]) or not horde.is_alive(fresh):
		_fail("horda: geração do handle não protegeu o slot reaproveitado")
	root.remove_child(scene)
	scene.free()


## Para cada inimigo, um nó wild_enemy e uma instância do HordeRender no mesmo estado. Compara o que
## cada um desenharia: o recorte da folha (pixel a pixel), a âncora e o tamanho na tela (até 1 px,
## ver o comentário de alinhamento em horde_render.gd), o flash e a ordem por Y.
func _check_render() -> void:
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for gone in ["FaseFacil"]:
		scene.get_node(gone).free()
	var player := scene.get_node("Charmander") as Node2D
	player.set_process(false)
	player.set_physics_process(false)
	var horde: Node2D = scene.get_node("Horda")
	var horde_script: GDScript = horde.get_script()
	horde.set_physics_process(false)
	var renderer: Node2D = horde.get("renderer")
	# Culling: o retângulo do MultiMesh precisa cobrir o mundo todo. Sem isso, a horda some quando
	# a câmera sai de onde os primeiros inimigos nasceram (achado na T11).
	var cull_mm: MultiMesh = (renderer.get_node("Sprites") as MultiMeshInstance2D).multimesh
	# Mapa infinito: o retângulo tem de cobrir bem mais que qualquer caminhada (40 000 px para cada lado).
	var world := Rect2(-40000, -40000, 80000, 80000)
	var box := cull_mm.custom_aabb
	var cull := Rect2(box.position.x, box.position.y, box.size.x, box.size.y)
	if not cull.encloses(world):
		_fail("render: retângulo de culling %s não cobre o mundo %s" % [str(cull), str(world)])
	var cast: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var wild: Array[Node2D] = []
	var base := player.global_position + Vector2(-560, -250)
	var k := 0
	for sid in cast.size():
		for walk: bool in [false, true]:
			for facing: int in [0, 2, 3, 5, 7]:
				# Linhas de baixo para cima: a ordem por Y precisa reordenar.
				var at := base + Vector2(float(k % 10) * 112.0, 400.0 - float(k / 10) * 100.0)
				at += Vector2([0.0, 0.3, 0.5, 0.7, 0.95][k % 5], [0.0, 0.45, 0.6, 0.2, 0.85][(k / 2) % 5])
				var info: Dictionary = cast[sid]
				var body := Node2D.new()
				body.set_script(load("res://scripts/wild_enemy.gd"))
				scene.add_child(body)
				body.global_position = at
				body.call("setup", info)
				body.set_process(false)
				var sprite := body.get_node("Sprite") as PmdSprite
				sprite.facing = facing
				sprite.loop("Walk" if walk else "Idle", 1.0)
				sprite.set("_frame", mini(k % 3, int(info["walk" if walk else "idle"]["n"]) - 1))
				sprite.call("_apply_frame")
				wild.append(body)
				var i: int = horde.call("index_of", horde.call("spawn", sid, at))
				_poke(horde, "facing", i, facing)
				_poke(horde, "frame", i, int(sprite.get("_frame")))
				if walk:
					_poke(horde, "flags", i, int(horde.get("flags")[i]) | int(horde_script.FLAG_WALK))
				if k % 4 == 1:
					_poke(horde, "flash", i, 0.1)
				k += 1
	renderer.call("_fill")
	var ct := renderer.get_canvas_transform()
	var kx := ct.x.x
	var tsnap := (ct.origin + Vector2(0.5, 0.5)).floor()
	var mm := (renderer.get_node("Sprites") as MultiMeshInstance2D).multimesh
	var atlas := (renderer.get_node("Sprites") as MultiMeshInstance2D).texture.get_image()
	var buf: PackedFloat32Array = renderer.get("_buf")
	var keys: PackedInt64Array = renderer.get("_keys")
	var stride := int(renderer.get_script().STRIDE)
	var mask := (1 << int(renderer.get_script().INDEX_BITS)) - 1
	if mm.visible_instance_count != wild.size():
		_fail("render: %d instâncias visíveis, esperava %d" % [mm.visible_instance_count, wild.size()])
	var worst := 0.0
	var last_y := -INF
	for slot in mm.visible_instance_count:
		var i := int(keys[slot] & mask)
		var body := wild[i]
		var sprite := body.get_node("Sprite") as PmdSprite
		var b := slot * stride
		if body.global_position.y < last_y:
			_fail("render: fora da ordem por Y no slot %d" % slot)
		last_y = body.global_position.y
		# Mesmo recorte da folha (folha, direção e quadro).
		var rect := Rect2i(int(buf[b + 12]), int(buf[b + 13]), int(buf[b + 14]), int(buf[b + 15]))
		var mine := atlas.get_region(rect)
		var theirs := sprite.texture.get_image().get_region(Rect2i(sprite.region_rect))
		theirs.convert(Image.FORMAT_RGBA8)
		if rect.size != Vector2i(sprite.region_rect.size) or mine.get_data() != theirs.get_data():
			_fail("render: inimigo %d usa outro recorte (%s x %s)" % [i, rect, sprite.region_rect])
		# Âncora e tamanho na tela.
		var screen := Vector2(tsnap.x + kx * buf[b + 3], tsnap.y + ct.y.y * buf[b + 7])
		var want := sprite.get_global_transform_with_canvas().origin
		var size := Vector2(kx * buf[b], ct.y.y * buf[b + 5])
		var want_size := sprite.region_rect.size * PmdSprite.ART * Vector2(kx, ct.y.y)
		var off := maxf((screen - want).abs().x, (screen - want).abs().y)
		worst = maxf(worst, off)
		if off > 1.001 or (size - want_size).abs().x > 1.001 or (size - want_size).abs().y > 1.001:
			_fail("render: inimigo %d desalinhado (canto %s x %s, tamanho %s x %s)" % [i, screen, want, size, want_size])
		var flashing := float(horde.get("flash")[i]) > 0.0
		var wild_script: GDScript = load("res://scripts/wild_enemy.gd")
		var tint: Color = wild_script.FLASH_TINT
		if not is_equal_approx(buf[b + 9], tint.g if flashing else 1.0):
			_fail("render: flash errado no inimigo %d" % i)
	if is_equal_approx(kx, 1.0):
		_fail("render: câmera sem zoom, o teste não exercitou o arredondamento")
	print("check_horde: render com zoom %.4f, maior diferença de âncora %.3f px" % [kx, worst])
	root.remove_child(scene)
	scene.free()


## Horda + 6 nós wild_enemy. Tudo comparado com força bruta.
func _check_combat() -> void:
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.get_node("FaseFacil").free()
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	player.set_process(false)
	player.set_physics_process(false)
	var combat: Node = root.get_node("Combat")
	var horde: Node2D = scene.get_node("Horda")
	horde.set_physics_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var origin := player.global_position
	for k in 400:
		horde.call("spawn", rng.randi_range(0, 4), origin + Vector2(rng.randf_range(-700, 700), rng.randf_range(-500, 500)))
	var cast: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var nodes: Array[Node2D] = []
	for k in 6:
		var body := Node2D.new()
		body.set_script(load("res://scripts/wild_enemy.gd"))
		scene.add_child(body)
		body.global_position = origin + Vector2(rng.randf_range(-400, 400), rng.randf_range(-300, 300))
		body.call("setup", cast[k % cast.size()])
		body.set_process(false)
		nodes.append(body)
	horde.call("tick", 0.0)  # reconstrói a grade
	var buf := PackedInt32Array()
	buf.resize(int(combat.get("MAX_REFS")))
	# Força bruta: [ref, pos, raio, inimigo?] de tudo o que o Combat enxerga.
	var n_all: int = combat.call("all", buf)
	if n_all != 400 + 6:
		_fail("combat: all() achou %d alvos, esperava 406" % n_all)
	var refs := buf.slice(0, n_all)
	for q in 200:
		var center := origin + Vector2(rng.randf_range(-800, 800), rng.randf_range(-600, 600))
		var radius := rng.randf_range(0.0, 220.0)
		var n: int = combat.call("each_in_circle", center, radius, buf)
		var got := Array(buf.slice(0, n))
		got.sort()
		var want: Array = []
		for ref in refs:
			var reach := radius + float(combat.call("radius", ref))
			if center.distance_to(combat.call("pos", ref)) <= reach:
				want.append(ref)
		want.sort()
		if got != want:
			_fail("combat: each_in_circle %d deu %d alvos, força bruta %d" % [q, got.size(), want.size()])
			break
		# first_in_circle: nó primeiro; NONE só se não houver ninguém.
		var first: int = combat.call("first_in_circle", center, radius)
		if want.is_empty() != (first == -1):
			_fail("combat: first_in_circle %d errou a existência" % q)
			break
		var any_node := false
		for ref in want:
			if ref < 0:
				any_node = true
		if any_node and first >= 0:
			_fail("combat: first_in_circle %d escolheu a horda com um nó no alcance" % q)
			break
		# nearest_ref: o inimigo mais próximo.
		var near: int = combat.call("nearest_ref", center)
		var best := -1
		var best_d := INF
		for ref in refs:
			var d: float = center.distance_squared_to(combat.call("pos", ref))
			if d < best_d:
				best_d = d
				best = ref
		if near != best:
			_fail("combat: nearest_ref %d deu %d, força bruta %d" % [q, near, best])
			break
	# hit_capsule: acerta exatamente quem está na faixa (sem raio do alvo).
	var a := origin + Vector2(-300, 40)
	var b := origin + Vector2(250, -60)
	var width := 50.0
	var expect := 0
	var dir := (b - a).normalized()
	for ref in refs:
		var rel: Vector2 = combat.call("pos", ref) - a
		var along := rel.dot(dir)
		if along >= 0.0 and along <= (b - a).length() and (rel - dir * along).length() <= width:
			expect += 1
	var hits: int = combat.call("hit_capsule", a, b, width, 1.0, "teste")
	if hits != expect:
		_fail("combat: hit_capsule acertou %d, força bruta %d" % [hits, expect])
	# Refs: morte na horda, queima, nó liberado e slot reaproveitado.
	var horde_ref := -1
	var node_ref := -1
	for ref in refs:
		if ref >= 0 and horde_ref < 0:
			horde_ref = ref
		if ref < 0 and combat.call("node_of", ref) == nodes[0]:
			node_ref = ref
	combat.call("set_burn_stacks", horde_ref, 3)
	if int(combat.call("burn_stacks", horde_ref)) != 3:
		_fail("combat: burn_stacks da horda não gravou")
	combat.call("hurt", horde_ref, 99999.0, "teste")
	if combat.call("is_alive", horde_ref):
		_fail("combat: ref da horda viva depois da morte")
	nodes[0].free()
	if combat.call("is_alive", node_ref) or combat.call("node_of", node_ref) != null:
		_fail("combat: ref de nó liberado continua valendo")
	var again := Node2D.new()
	again.set_script(load("res://scripts/wild_enemy.gd"))
	scene.add_child(again)
	again.call("setup", cast[0])
	if combat.call("node_of", node_ref) != null:
		_fail("combat: slot reaproveitado reviveu a ref antiga")
	# Contagem e fenda.
	horde.call("tick", 0.0)
	var common: int = combat.call("common_alive")
	if common != 399 + 6:
		_fail("combat: common_alive = %d, esperava 405" % common)
	horde.call("set_stashed", true)
	if int(combat.call("all", buf)) != 6 or int(combat.call("common_alive")) != 6:
		_fail("combat: horda guardada pela fenda ainda aparece")
	horde.call("set_stashed", false)
	if int(combat.call("all", buf)) != 399 + 6:
		_fail("combat: horda não voltou depois da fenda")
	root.remove_child(scene)
	scene.free()


## get() de array empacotado devolve cópia (copy-on-write): altera e devolve com set().
## Hash das direções do steer antigo (FlowField.steer de antes da T9, sem cache), medido em
## 2026-11-29 com seed 7: 20 000 posições a até 950 px do jogador, 6452 com desvio.
const STEER_HASH := 2948974496
const STEER_NONZERO := 6452


func _check_steer() -> void:
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var player := scene.get_node("Charmander") as Node2D
	var field: Node = scene.get_tree().get_first_node_in_group("path")
	field.call("_process", 1.0)
	var target := player.global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lines := PackedStringArray()
	var nonzero := 0
	for k in 20000:
		var at := target + Vector2(rng.randf_range(-950, 950), rng.randf_range(-950, 950))
		var v := Vector2.ZERO
		var tile: int = field.call("path_tile", at)
		if tile >= 0 and not bool(field.call("clear_line", at, target, 12.0)):
			v = field.call("next_dir", at, tile, 12.0)
		if v != Vector2.ZERO:
			nonzero += 1
		lines.append("%.6f %.6f" % [v.x, v.y])
	var got := "\n".join(lines).hash()
	if got != STEER_HASH or nonzero != STEER_NONZERO:
		_fail("steer: hash %d (%d com desvio), esperava %d (%d)" % [got, nonzero, STEER_HASH, STEER_NONZERO])
	scene.free()


func _poke(target: Object, field: String, i: int, value: Variant) -> void:
	var arr: Variant = target.get(field)
	arr[i] = value
	target.set(field, arr)


func _count_script(scene: Node, file: String) -> int:
	var total := 0
	for node in scene.get_children():
		var sc: Script = node.get_script()
		if sc != null and sc.resource_path.ends_with(file):
			total += 1
	return total


func _draw_seq(rng: RandomNumberGenerator, n: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	for i in n:
		out.append(rng.randi())
	return out


func _check_streams() -> void:
	var rng: Node = root.get_node("Rng")
	rng.call("begin_run", 42)
	var spawn_a := _draw_seq(rng.get("spawn"), 16)
	var loot_a := _draw_seq(rng.get("loot"), 16)
	rng.call("begin_run", 42)
	if _draw_seq(rng.get("spawn"), 16) != spawn_a:
		_fail("seed 42 não repetiu o stream spawn")
	if _draw_seq(rng.get("loot"), 16) != loot_a:
		_fail("seed 42 não repetiu o stream loot")
	# Independência: sortear muito loot antes não muda o spawn.
	rng.call("begin_run", 42)
	_draw_seq(rng.get("loot"), 100)
	if _draw_seq(rng.get("spawn"), 16) != spawn_a:
		_fail("sortear loot alterou o stream spawn")
	if spawn_a == loot_a:
		_fail("spawn e loot têm a mesma sequência")
	rng.call("begin_run", 43)
	if _draw_seq(rng.get("spawn"), 16) == spawn_a:
		_fail("seeds 42 e 43 deram o mesmo spawn")


## Spawna 12 inimigos pela fase fácil (na horda em lote) e devolve [dex, x, y] de cada um.
func _spawn_run(seed_value: int) -> Array:
	var rng: Node = root.get_node("Rng")
	rng.set("fixed_seed", seed_value)
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var phase: Node = scene.get_node("FaseFacil")
	for i in 12:
		phase.call("_spawn_one")
	var horde: Node = scene.get_node("Horda")
	var dex: PackedInt32Array = horde.get("species_dex")
	var species: PackedInt32Array = horde.get("species")
	var pos: PackedVector2Array = horde.get("pos")
	var out: Array = []
	for i in int(horde.get("count")):
		out.append([dex[species[i]], roundi(pos[i].x), roundi(pos[i].y)])
	root.remove_child(scene)
	scene.free()
	rng.set("fixed_seed", 0)
	return out


func _check_spawn_repeats() -> void:
	var a := _spawn_run(7)
	var b := _spawn_run(7)
	var c := _spawn_run(8)
	if a.size() != 12:
		_fail("esperava 12 inimigos, veio %d" % a.size())
	if a != b:
		_fail("seed 7 não repetiu o spawn: %s vs %s" % [str(a), str(b)])
	if a == c:
		_fail("seeds 7 e 8 deram o mesmo spawn")
