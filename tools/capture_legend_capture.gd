extends SceneTree

## Capturas da captura de lendários (plano 2026-12-09-captura-de-lendarios), numa grade 2 × 4 (cada quadro 640×360,
## metade do 1280×720): (1) a escolha da Master Ball depois de vencer o Zapdos; (2) a Master Ball arremessada;
## (3) o lendário sugado; (4) os balanços; (5) captura (raios dourados e a placa); (6) Pokébola comum com a chance,
## na pausa do coração; (7) fuga; (8) o lendário no resumo do fim da run (novo e repetido).
## Precisa de janela. Uso: godot --path . -s res://tools/capture_legend_capture.gd -- --out=docs/captura-lendarios.png [--frames=pasta]

const LEGEND := 145

var _out := "res://docs/captura-lendarios.png"
var _frames_dir := ""
var _shots: Array[Image] = []
var _started := false
var _done := false
var _scene: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	root.get_node("Rng").set("fixed_seed", 4)
	var cfg: Node = root.get_node("RunConfig")
	cfg.mode = "easy"
	cfg.dex = 4


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _until(cond: Callable, ms := 30000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > ms:
			push_error("tempo esgotado")
			return false
		await process_frame
	return true


func _shot() -> void:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	_shots.append(img)


func _rift() -> Node:
	return _scene.get_node("RunDirector/Rift")


func _win() -> Node:
	var rift := _rift()
	rift.call("debug_force", LEGEND)
	await _until(func() -> bool: return str(rift.call("phase")) == "fight")
	_scene.get_node("Charmander").set("dev_god", true)
	await _frames(30)
	for body in get_nodes_in_group("legend"):
		body.set("hp", 0.0)
	await _until(func() -> bool: return rift.call("capture") != null)
	return rift.call("capture")


func _cine_at(cap: Node, at: Callable) -> Node:
	await _until(func() -> bool: return cap.call("cine") != null)
	var cine: Node = cap.call("cine")
	await _until(func() -> bool: return float(cine.get("_t")) >= float(at.call(cine)))
	return cine


func _confirm(cine: Node) -> void:
	await _until(func() -> bool: return bool(cine.call("can_confirm")))
	var ev := InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.pressed = true
	root.push_input(ev)
	await _frames(4)


func _run() -> void:
	await _frames(2)
	root.get_node("SaveGame").call("use_memory_defaults")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(10)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
	var bag: Node = _scene.get_node("Charmander/ActiveBag")
	bag.call("grant", int(load("res://scripts/active_items.gd").call("index_of", "masterball")))
	# 1-5: vitória com a Master Ball.
	var cap: Node = await _win()
	await _until(func() -> bool: return cap.call("prompt") != null)
	await _frames(30)
	await _shot()
	var prompt: Node = cap.call("prompt")
	prompt.call("pick", true)
	var cine: Node = await _cine_at(cap, func(c: Node) -> float: return float(c.get("_t_throw")) * 0.7)
	await _shot()
	cine = await _cine_at(cap, func(c: Node) -> float: return float(c.get("_t_suck")) - 0.35)
	await _shot()
	cine = await _cine_at(cap, func(c: Node) -> float: return float(c.get("_t_sh0")) + float(c.get("_t_shake")) * 1.3)
	await _shot()
	cine = await _cine_at(cap, func(c: Node) -> float: return float(c.get("_tr")) + float(c.get("_t_panel")) + 0.6)
	await _shot()
	await _confirm(cine)
	var rift := _rift()
	await _until(func() -> bool: return not bool(rift.call("busy")))
	await _frames(20)
	# 6-7: Pokébola comum com a chance de verdade (10%), num ponto do RNG em que a tirada falha.
	var rng := root.get_node("Rng").get("legend") as RandomNumberGenerator
	while true:
		var st := rng.state
		if rng.randf() >= 0.10:
			rng.state = st
			break
	cap = await _win()
	cine = await _cine_at(cap, func(c: Node) -> float: return float(c.get("_shakes_end")) + 0.5)
	await _shot()
	cine = await _cine_at(cap, func(c: Node) -> float: return float(c.get("_tr")) + float(c.get("_t_panel")) + 0.6)
	await _shot()
	await _confirm(cine)
	await _until(func() -> bool: return not bool(rift.call("busy")))
	# 8: resumo do fim da run com o Zapdos novo e um Moltres repetido.
	var team: Variant = load("res://scripts/ally_team.gd").call("of", self)
	var cfg: Node = root.get_node("RunConfig")
	cfg.call("grant", 146, PackedInt32Array([8, 9, 7, 10, 6, 9]))
	var moltres: Variant = load("res://scripts/legend_capture.gd").call("make_meta", 146, root.get_node("Rng").get("legend"), "rift")
	team.call("register_capture", moltres)
	var run: Node = _scene.get_node("RunDirector")
	run.call("player_fell")
	await _until(func() -> bool: return bool(_scene.get_node("RunEnd").call("is_open")), 15000)
	await _frames(60)
	var end: Node = _scene.get_node("RunEnd")
	var scroll := end.get("_scroll") as ScrollContainer
	var panel := end.get("_allies_panel") as Control
	if scroll and panel:
		scroll.scroll_vertical = int(panel.position.y)
	await _frames(30)
	await _shot()
	_save()


func _save() -> void:
	var cell := Vector2i(640, 360)
	var cols := 2
	var rows := int(ceil(float(_shots.size()) / float(cols)))
	var sheet := Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		var small := _shots[i].duplicate() as Image
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
		if _frames_dir != "":
			_shots[i].save_png("%s/frame_%d.png" % [_frames_dir, i + 1])
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAPTURA %s (%d quadros)" % [path, _shots.size()])
	_done = true
	quit()
