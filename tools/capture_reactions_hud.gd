extends SceneTree

## Capturas da HUD e das telas das reações com companheiros (plano 2026-12-14-reacoes-implementacao, critério 6).
## Precisa de janela. Grava em docs/reacoes/ com prefixo hud-:
##   hud-barra.png       Barra de Sintonia: dupla e trio enchendo, cheia, aviso de reação nova; Grande e Pequena em
##                       1280 × 720 e Grande em 800 × 450 (com a HUD cheia em volta: radar, ativos, objetos, clima).
##   hud-comparacao.png  Tela de comparação com o time cheio: foco em cada troca e em soltar (1280 × 720 e 800 × 450).
##   hud-pausa.png       Aba Companheiros do menu de pausa com as reações do time.
## Uso:
##   godot --path . -s res://tools/capture_reactions_hud.gd

const OUT_DIR := "res://docs/reacoes/"
const TEST_FILE := "user://capture_reactions_hud.cfg"
const CELL := Vector2i(640, 360)

var _done := false
var _started := false
var _scene: Node
var _player: Node2D
var _team: Node
var _hud: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var store: Node = root.get_node("GameSettings")
	store.set("path", TEST_FILE)
	store.call("load_file")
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


func _size(w: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = w
	DisplayServer.window_set_size(w)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_size(Vector2i(1280, 720))
	await _frames(2)
	root.get_node("SaveGame").call("use_memory_defaults")
	var up: Node = root.get_node("Upgrades")
	up.set("run_held_slots", 3)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for k in 10:
		await physics_frame
	up.set("run_held_slots", 3)
	up.set("run_map_range", 2200.0)
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var I: GDScript = load("res://scripts/active_items.gd")
	var H: GDScript = load("res://scripts/held_items.gd")
	(_player.get_node("ActiveBag")).call("grant", int(I.call("index_of", "potion")))
	(_player.get_node("HeldBag")).call("offer", int(H.call("index_of", "focussash")))
	var wr := get_first_node_in_group("weather_run")
	if wr != null:
		wr.call("begin", "rain", 60.0)
	_hud = _scene.get_node("HUD")
	var run := _scene.get_node("RunDirector")
	run.set("time", 120.0) # sem as dicas do começo
	_team = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	_team.call("adopt", 7, Ivs.neutral(), -1)
	await _frames(5)
	var sys: Object = root.get_node("Combat").get("reactions")
	var store: Node = root.get_node("GameSettings")
	var shots: Array[Image] = []
	var labels: PackedStringArray = []
	# 1) Dupla enchendo (Grande, 1280 × 720).
	sys.set("meter", 38.0)
	await _frames(40)
	shots.append(await _grab())
	labels.append("dupla 38%")
	# 2) Trio enchendo, com o aviso de reação nova.
	_team.call("adopt", 1, Ivs.neutral(), -1)
	await _frames(3)
	sys = root.get_node("Combat").get("reactions")
	sys.set("meter", 72.0)
	var fired: PackedInt32Array = sys.get("fired")
	fired[0] += 1
	sys.set("fired", fired)
	await _frames(40)
	shots.append(await _grab())
	labels.append("trio 72% + aviso")
	# 3) Cheia (golpe combinado pronto).
	sys.set("meter", float(sys.get("meter_max")))
	await _frames(70)
	shots.append(await _grab())
	labels.append("cheia")
	# 4) Pequena, cheia.
	store.call("set_hud_size", "small")
	await _frames(20)
	shots.append(await _grab())
	labels.append("cheia, HUD pequena")
	store.call("set_hud_size", "large")
	# 5 e 6) 800 × 450: enchendo e cheia.
	_size(Vector2i(800, 450))
	sys.set("meter", 55.0)
	await _frames(40)
	shots.append(await _grab())
	labels.append("800x450 55%")
	sys.set("meter", float(sys.get("meter_max")))
	await _frames(30)
	shots.append(await _grab())
	labels.append("800x450 cheia")
	_sheet(shots, 2, "hud-barra.png")
	# Recortes ampliados da barra (1280 × 720): enchendo com aviso e cheia.
	_size(Vector2i(1280, 720))
	sys.set("meter", 72.0)
	fired = sys.get("fired")
	fired[2] += 1
	sys.set("fired", fired)
	await _frames(30)
	var a: Image = await _grab()
	sys.set("meter", float(sys.get("meter_max")))
	await _frames(25)
	var b: Image = await _grab()
	_zoom([a, b], "hud-barra-zoom.png")
	# Comparação.
	await _compare()
	# Pausa.
	await _pause()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	print("CAPTURE_REACTIONS_HUD_OK")
	_done = true


func _compare() -> void:
	var meta := AllyMeta.new()
	meta.dex = 25
	meta.mon_name = "Pikachu"
	meta.iv = Ivs.neutral()
	meta.bond = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var load_out: Dictionary = AllyRoll.roll_loadout(rng, Stats.mon_of(25).get("types", []), 2, 2)
	meta.attacks.assign(load_out["attacks"])
	meta.buffs.assign(load_out["buffs"])
	meta.traits = AllyRoll.roll_traits(rng, AllyRoll.trait_count(3), Stats.mon_of(25).get("types", []), ["fire"])
	var shots: Array[Image] = []
	for w: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		_size(w)
		var cmp: Node = (load("res://scripts/ally_compare.gd") as GDScript).new()
		root.add_child(cmp)
		cmp.call("open", meta, _team.get("allies"))
		await _frames(30)
		for i in 3:
			if w.x == 800 and i == 2:
				break
			cmp.call("focus_action", i)
			await _frames(4)
			shots.append(await _grab())
		cmp.queue_free()
		await _frames(2)
	_sheet(shots, 2, "hud-comparacao.png", Vector2i(960, 540))


func _pause() -> void:
	_size(Vector2i(1280, 720))
	var run := _scene.get_node("RunDirector")
	var menu: Node = run.get_node("PauseMenu")
	run.call("set_paused", true)
	menu.call("select_tab", "partners")
	await _frames(20)
	var a: Image = await _grab()
	_size(Vector2i(800, 450))
	await _frames(20)
	var b: Image = await _grab()
	_sheet([a, b], 2, "hud-pausa.png", Vector2i(960, 540))


func _grab() -> Image:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## Folha de contato: `cols` colunas, cada quadro reduzido a `cell`.
func _sheet(shots: Array[Image], cols: int, file: String, cell := CELL) -> void:
	var rows := ceili(float(shots.size()) / float(cols))
	var sheet := Image.create(cell.x * cols + 4 * (cols + 1), cell.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in shots.size():
		var img := shots[i].duplicate() as Image
		img.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(4 + (i % cols) * (cell.x + 4), 4 + (i / cols) * (cell.y + 4)))
	var path := ProjectSettings.globalize_path(OUT_DIR + file)
	sheet.save_png(path)
	print("gravado %s (%d quadros)" % [path, shots.size()])


## Recorte do meio de baixo da tela (a barra e o dock), ampliado 2× sem borrar, um em cima do outro.
func _zoom(shots: Array[Image], file: String) -> void:
	var src := Rect2i(320, 470, 640, 250)
	var out := Image.create(src.size.x * 2, src.size.y * 2 * shots.size() + 4 * (shots.size() - 1), false, Image.FORMAT_RGB8)
	out.fill(Color("120c1c"))
	for i in shots.size():
		var part := shots[i].get_region(src)
		part.resize(src.size.x * 2, src.size.y * 2, Image.INTERPOLATE_NEAREST)
		out.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(0, i * (src.size.y * 2 + 4)))
	var path := ProjectSettings.globalize_path(OUT_DIR + file)
	out.save_png(path)
	print("gravado %s" % path)
