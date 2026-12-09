extends SceneTree

## Capturas do aviso de medalha de maestria na run (plano 2026-12-09-maestria, "Ajustes pós-aprovação", B), em 1280 × 720
## nos 3 tamanhos de HUD (Grande, Normal, Pequena), com o canto de cima à direita cheio (bolsa de itens ativos, objetos,
## clima). Linha de cima: a tela inteira; linha de baixo: o canto da direita em tamanho real. Precisa de janela. Grava os
## ajustes num arquivo de teste (não mexe nos do jogador) e usa o save na memória.
## Uso:
##   godot --path . -s res://tools/capture_mastery_toast.gd -- [--out=docs/maestria-aviso.png] [--frames=/pasta]

const SIZES: Array[String] = ["large", "normal", "small"]
const CELL := Vector2i(852, 480)
const CROP := Rect2i(1280 - 852, 0, 852, 300)
const TEST_FILE := "user://capture_mastery_toast.cfg"

var _out := "res://docs/maestria-aviso.png"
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
	var store: Node = root.get_node("GameSettings")
	store.set("path", TEST_FILE)
	store.call("load_file")


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await _frames(2)
	var sg: Node = root.get_node("SaveGame")
	sg.call("use_memory_defaults")
	var save: Dictionary = sg.call("data")
	save["pmastery"] = {"1": {"kills": 1495, "done": 0, "doneSec": 0, "pm": [], "sm": []}}
	save["pmasteryXp"] = {}
	save["pmasteryOver"] = {}
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 1
	cfg.owned = [1, 4, 7] as Array[int]
	var up: Node = root.get_node("Upgrades")
	up.set("run_held_slots", 3)
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	up.set("run_held_slots", 3)
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var H: GDScript = load("res://scripts/held_items.gd")
	var I: GDScript = load("res://scripts/active_items.gd")
	var abag: Node = player.get_node("ActiveBag")
	var bag: Node = player.get_node("HeldBag")
	for id: String in ["potion", "shield"]:
		abag.call("grant", int(I.call("index_of", id)))
	for id: String in ["focussash", "airballoon", "sturdyfeather"]:
		bag.call("offer", int(H.call("index_of", id)))
	var wr := get_first_node_in_group("weather_run")
	if wr != null:
		wr.call("begin", "rain", 60.0)
	var run := scene.get_node("RunDirector")
	var hud := scene.get_node("HUD")
	var piece: Node = hud.call("piece", "Medal")
	var store: Node = root.get_node("GameSettings")
	await _frames(40)
	for s: String in SIZES:
		store.call("set_hud_size", s)
		# Um aviso novo por tamanho: o 1º (Planta, principal), o 2º (Planta Nv. 2) e o 3º (Veneno, secundário).
		run.set("kills", [5, 1505, 1505][SIZES.find(s)])
		var want := SIZES.find(s) + 1
		for guard in 600:
			if int(piece.get("shown")) >= want and str(piece.call("shown_title")) != "" and piece.get("_phase") == "hold":
				break
			await process_frame
		await _frames(10)
		var img: Image = await _grab()
		print("aviso %s: %s / %s" % [s, piece.call("shown_title"), piece.call("shown_sub")])
		if _frames_dir != "":
			img.save_png("%s/medal_%s.png" % [_frames_dir, s])
		_shots.append(img)
		# Fecha o aviso antes do próximo tamanho (espera a fila andar).
		for guard in 900:
			if not (piece as Control).visible:
				break
			await process_frame
	store.call("set_hud_size", "large")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	_sheet()
	_done = true


func _grab() -> Image:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## Folha: linha de cima com as telas inteiras, linha de baixo com o canto de cima à direita em tamanho real.
func _sheet() -> void:
	var cols := _shots.size()
	var sheet := Image.create(CELL.x * cols + 4 * (cols + 1), CELL.y + CROP.size.y + 12, false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in cols:
		var crop := _shots[i].get_region(CROP)
		var full := _shots[i].duplicate() as Image
		full.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(full, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + i * (CELL.x + 4), 4))
		sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, CROP.size), Vector2i(4 + i * (CELL.x + 4), CELL.y + 8))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("MASTERY_TOAST_CAPTURE %d quadros em %s" % [_shots.size(), path])
