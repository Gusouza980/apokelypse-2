extends SceneTree

## Capturas dos baús e do radar (plano 2026-12-08-baus-e-mapa-do-tesouro, B5/B6), empilhadas numa imagem (cada quadro
## 1280×720): (1) a run com o Mapa do tesouro: baú pequeno inteiro e um rachado, o baú com cadeado com a barra de
## abertura em ~60% e o aviso "fique perto", moedas girando, horda em volta e o radar com baús e dezenas de pontos
## vermelhos; (2) o mesmo instante logo depois de o baú pequeno estourar (tampa, tábuas, anel dourado e faíscas).
## Precisa de janela.
## Uso: godot --path . -s res://tools/capture_chests_b6.gd -- --out=docs/baus-capturas.png

var _out := "res://docs/baus-capturas.png"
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


func _chest(host: Node, kind: int, tile: Vector2i) -> Node2D:
	var chest := Node2D.new()
	chest.set_script(load("res://scripts/chest.gd"))
	host.add_child(chest)
	chest.call("setup", kind, tile)
	return chest


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	(save.call("data") as Dictionary)["tupg"] = {"map": 2, "chest": 3}
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var up: Node = root.get_node("Upgrades")
	up.set("run_map_range", 2200.0)
	var me := player.global_position
	var t0 := Vector2i(floori(me.x / 32.0), floori(me.y / 32.0))
	var small := _chest(scene, 0, t0 + Vector2i(6, -3))
	var cracked := _chest(scene, 0, t0 + Vector2i(9, 1))
	cracked.set("hp", 9.0)
	cracked.queue_redraw()
	var big := _chest(scene, 1, t0 + Vector2i(-6, -2))
	# Barra em 60% e o aviso à mostra, congelados (o jogador está longe e a barra voltaria).
	big.set_physics_process(false)
	big.set("open_t", 2.1)
	big.set("_near", 60.0)
	big.queue_redraw()
	var wild := load("res://scripts/wild_enemy.gd") as GDScript
	for k in 5:
		wild.call("drop_coin", scene, me + Vector2(-110.0 + float(k) * 26.0, 150.0 + float(k % 2) * 14.0), 3)
	# Horda em volta: dezenas de pontos vermelhos no radar, alguns na tela.
	var horde := get_first_node_in_group("horde")
	var species := maxi(1, int(horde.call("species_count")))
	for k in 90:
		var a := float(k) * 2.399
		horde.call("spawn", k % species, me + Vector2.from_angle(a) * (520.0 + float(k % 23) * 70.0))
	await _frames(24)
	await _shot()
	# 2. O baú pequeno estoura.
	small.call("hurt", 999.0, "captura")
	await _frames(9)
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAPTURA %s" % path)
	_done = true
	quit()
