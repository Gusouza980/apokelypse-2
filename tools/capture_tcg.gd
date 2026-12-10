extends SceneTree

## Captura visual das telas novas do Álbum TCG e do Baú de Vitória (3 quadros de 1280x720).
## Uso: godot --path /home/gustavo/godot-projects/apokelypse-2-tcg -s res://tools/capture_tcg.gd -- --out=/tmp/tcg_captures.png

var _out := "/tmp/tcg_captures.png"
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)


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


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var sdata: Dictionary = save.call("data")
	# Preenche algumas cartas de raridades variadas para o preview visual (Base + 151)
	for cid: String in ["base1-1", "base1-2", "base1-4", "base1-15", "base1-25", "sv3pt5-151", "sv3pt5-199", "sv3pt5-205", "sv3pt5-207"]:
		TcgCollection.grant_card(sdata, cid, 1000)

	# 1. Tela Título + Seleção de Capas dos Sets (Base e 151)
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(4)
	title.call("open_tcg")
	var album: Control = title.get("_tcg_album")
	await _frames(8)
	await _shot()

	# 2. Álbum TCG aberto no set Base com Charizard #4 (Holo) selecionado
	album.call("select_set", "base1")
	album.call("select_slot", 3) # Charizard #4 (Holo)
	await _frames(8)
	await _shot()

	# 3. Volta aos sets e abre 151 mostrando Secret Rare Mew ex (sv3pt5-205)
	album.call("back")
	await _frames(3)
	album.call("select_set", "sv3pt5")
	album.call("set_filter", "owned")
	album.call("select_slot", 2) # sv3pt5-205 (Hyper Rare / secret)
	await _frames(8)
	await _shot()
	title.queue_free()
	await _frames(2)

	# 3. RunEndUi (Vitória) com Baú de Vitória Fechado e depois Aberto!
	var end_ui: CanvasLayer = (load("res://scripts/run_end_ui.gd") as Script).new()
	root.add_child(end_ui)
	await _frames(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209
	var chest_data := TcgCollection.roll_victory_chest(sdata, "hard", rng)
	var payout := {
		"coins": 480,
		"total_coins": 2340,
		"parts": {"time": 180, "kills": 200, "bosses": 100, "start": 0},
		"tcg_chest": chest_data,
	}
	end_ui.call("show_result", true, "15:00", 26, 1240, payout)
	await _frames(35)
	await _shot()

	var vc: TcgVictoryChest = end_ui.call("tcg_chest")
	vc.call("open_chest")
	await _frames(90)
	await _shot()

	# Empilha verticalmente os 4 quadros em uma única imagem
	var h := 720 * _shots.size()
	var full := Image.create(1280, h, false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		full.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, i * 720))
	full.save_png(_out)
	print("CAPTURE_OK:", _out, "shots=", _shots.size())
	_done = true
	quit(0)
