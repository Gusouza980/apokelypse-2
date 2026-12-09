extends SceneTree

## Capturas dos altares, fontes e armadilhas (plano 2026-12-08-altares-fontes-armadilhas, P3), empilhadas numa imagem
## (cada quadro 1280×720):
## (1) visão geral: os 4 altares acesos e um apagado, a fonte cheia e a seca, as 3 armadilhas;
## (2) o estouro das 3 armadilhas no começo e (3) no meio;
## (4) o jogador toca o altar da Fúria: coluna de luz, anel, aro sob os pés e a cápsula `FÚRIA 25s` na HUD;
## (5) um segundo depois (aro pulsando, altar apagado, contagem);
## (6) o jogador pisa numa armadilha pegajosa ("Pegajoso!" e a poça); (7) a fonte seca sob o jogador ("A fonte secou").
## Precisa de janela.
## Uso: godot --path . -s res://tools/capture_specials_p3.gd -- --out=docs/altares-capturas.png [--frames=pasta]

var _out := "res://docs/altares-capturas.png"
var _frames_dir := ""
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> void:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	img.convert(Image.FORMAT_RGBA8)
	_shots.append(img)


func _piece(host: Node, path: String, variant: int, tile: Vector2i) -> Node2D:
	var n := Node2D.new()
	n.set_script(load(path))
	host.add_child(n)
	n.call("setup", variant, tile)
	return n


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	# Sem as peças do sorteio: só as postas aqui, perto do jogador.
	(load("res://scripts/special_field.gd") as GDScript).set("mode", 0)
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var me := player.global_position
	var t0 := Vector2i(floori(me.x / 32.0), floori(me.y / 32.0))
	var altars: Array[Node2D] = []
	for k in 5:
		altars.append(_piece(scene, "res://scripts/altar.gd", k % 4, t0 + Vector2i(-8 + k * 4, -4)))
	altars[4].set("variant", 1)
	altars[4].set("used", true)
	altars[4].call("_refresh")
	var full := _piece(scene, "res://scripts/spring.gd", 0, t0 + Vector2i(-11, 4))
	var dry := _piece(scene, "res://scripts/spring.gd", 0, t0 + Vector2i(-7, 4))
	dry.set("charge", 0.05)
	var traps: Array[Node2D] = []
	for k in 3:
		var t := _piece(scene, "res://scripts/trap.gd", k, t0 + Vector2i(-2 + k * 5, 4))
		t.set_physics_process(false)
		traps.append(t)
	await _frames(30)
	await _shot()
	# 2 e 3: os estouros.
	for k in 3:
		var at: Vector2 = traps[k].global_position - Vector2(0, 8.0)
		traps[k].call("_burst", at, k)
		traps[k].queue_free()
	await _frames(6)
	await _shot()
	await _frames(34)
	await _shot()
	await _frames(100)
	# 4 e 5: toca o altar da Fúria.
	player.global_position = altars[0].global_position + Vector2(0, 26.0)
	await _frames(14)
	await _shot()
	await _frames(60)
	await _shot()
	# 6: pisa numa pegajosa.
	var sticky := _piece(scene, "res://scripts/trap.gd", 1, t0 + Vector2i(0, 1))
	await _frames(4)
	player.global_position = sticky.global_position - Vector2(0, 8.0)
	await _frames(16)
	await _shot()
	# 7: a fonte seca debaixo dele.
	player.set("hp", float(player.get("max_hp")) * 0.3)
	full.set("charge", 0.04)
	player.global_position = full.global_position - Vector2(0, 8.0)
	await _frames(40)
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
		if _frames_dir != "":
			_shots[i].save_png("%s/frame_%d.png" % [_frames_dir, i + 1])
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAPTURA %s" % path)
	_done = true
	quit()
