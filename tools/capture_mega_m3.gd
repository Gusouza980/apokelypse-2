extends SceneTree

## Quadros da cinemática da megaevolução (plano 2026-12-08-megaevolucao, M3) numa folha de contato:
## o anel da HUD pronto, ~12 instantes da cena e o Pokémon mega de volta ao jogo com a aura. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_mega_m3.gd -- [--out=docs/mega-cinematica-capturas.png]
##         [--frames=/pasta] [--dex=6] [--at=0.3,1.2,...] [--bench=1]
## Imprime o custo dos quadros da cena (MEGACINE); --bench=1 não captura nada e mede também 300 quadros de jogo antes.

const AT: Array[float] = [0.3, 1.25, 2.25, 3.1, 4.3, 5.9, 6.85, 7.2, 7.42, 7.75, 8.75, 9.65]
const CELL := Vector2i(640, 360)
const COLS := 4

var _out := "res://docs/mega-cinematica-capturas.png"
var _frames_dir := ""
var _dex := 6
var _at: Array[float] = []
var _scene: Node
var _frame := 0
var _next := 0
var _shots: Array[Image] = []
var _started := false
var _after := -1
var _last_usec := 0
var _ms := PackedFloat32Array()
var _pre := PackedFloat32Array() ## --bench=1: quadros de jogo antes da cena
var _bench := false
var _go := 70 ## quadro do disparo


func _initialize() -> void:
	_at = AT.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
		elif arg.begins_with("--bench="):
			_bench = arg.substr(8) != "0"
			_go = 400
		elif arg.begins_with("--dex="):
			_dex = int(arg.substr(6))
		elif arg.begins_with("--at="):
			_at.clear()
			for part in arg.substr(5).split(","):
				_at.append(float(part))
	root.get_node("Rng").set("fixed_seed", 1)
	seed(1)


## Save em memória e a cena (como check_mega_m2.gd: o SaveGame precisa da árvore pronta).
func _setup() -> void:
	root.get_node("SaveGame").call("use_memory_defaults")
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	var M := load("res://scripts/mega_evo.gd")
	M.call("ensure")
	var root_dex := int(M.call("root_of", _dex))
	M.call("add", _dex, "l", 1)
	M.call("equip", root_dex, _dex, "l")
	root.get_node("SaveGame").call("data")["pbond"][str(root_dex)] = 15000.0
	var cfg := root.get_node("RunConfig")
	cfg.dex = int(M.call("final_dex_of", root_dex))
	cfg.mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	(_scene.get_node("Charmander") as Node2D).set("dev_god", true)


func _process(_delta: float) -> bool:
	if _scene == null:
		_setup()
		return false
	_frame += 1
	var now := Time.get_ticks_usec()
	var dt_ms := float(now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	var p: Node = get_first_node_in_group("player")
	if p == null:
		return false
	var mr: Node = p.get_node("MegaRun")
	if _frame == 30:
		p.get("perks").set("mega_bracelet", true)
		mr.set("kills", 100)
	if _bench and _frame >= 100 and _frame < _go:
		_pre.append(dt_ms)
	if _frame == _go:
		_shot("hud")
		if not bool(mr.call("request")):
			push_error("a mega não disparou: species=%s stone=%s kills=%s" % [p.get("species"), mr.get("stone"), mr.get("kills")])
			quit(1)
			return true
		_started = true
		return false
	var cine: Node = get_first_node_in_group("mega_cine")
	if _started and cine and bool(cine.call("running")):
		_ms.append(dt_ms)
		var t := float(cine.call("clock"))
		while not _bench and _next < _at.size() and t >= _at[_next]:
			_shot("t%05.2f" % _at[_next])
			_next += 1
		return false
	if _started and _after < 0:
		_after = _frame
	if _after > 0 and _frame == _after + 40:
		if not _bench:
			_shot("aura")
			_sheet()
		_report("MEGACINE", _ms)
		_report("JOGO_ANTES", _pre)
		return true
	return _frame > 3000


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	if _frames_dir != "":
		img.save_png("%s/mega_%s.png" % [_frames_dir, tag])
	_shots.append(img)


## Folha de contato: quadros reduzidos a 640 × 360, COLS por linha, na ordem.
func _sheet() -> void:
	var rows := ceili(float(_shots.size()) / float(COLS))
	var sheet := Image.create(CELL.x * COLS + 4 * (COLS + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in _shots.size():
		var img := _shots[i]
		img.convert(Image.FORMAT_RGB8)
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
		var at := Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4))
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), at)
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("MEGA_M3_CAPTURE %d quadros em %s" % [_shots.size(), path])


func _report(label: String, ms: PackedFloat32Array) -> void:
	if ms.is_empty():
		return
	var sorted := ms.duplicate()
	sorted.sort()
	var total := 0.0
	for v in ms:
		total += v
	var n := sorted.size()
	print("%s frames=%d avg=%.2f p95=%.2f max=%.2f window=%dx%d gpu=\"%s\"" % [label, n, total / float(n), sorted[int(n * 0.95)], sorted[n - 1], root.size.x, root.size.y, RenderingServer.get_video_adapter_name()])
