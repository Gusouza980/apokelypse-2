extends SceneTree

## Capturas lado a lado Clássico / HD-2D (plano 2026-12-09-hd2d-nivel-1, T5). Monta a cena de estresse (horda em lote,
## jogador atirando com fogo) em três situações: clareira com fogo e golpes, chuva no máximo e a arena escura do Moltres
## (chefe). Em cada uma, tira o quadro em Clássico, liga o HD-2D e tira o quadro seguinte. Uma folha por tamanho de
## janela: linhas = situações, colunas = Clássico | HD-2D. Precisa de janela (não roda em headless).
## Uso:
##   godot --path . --fixed-fps 60 -s res://tools/capture_hd2d.gd -- --size=1280x720 [--out=docs/hd2d-1280x720.jpg]
##         [--frames=/pasta] [--only=fogo,chuva,arena]
## Nível 2 (plano 2026-12-29-hd2d-nivel-2-floresta): `--site=viridian_forest --at=-1136,592 [--count=1000]` troca as situações
## por uma só, nesse local, com três colunas do mesmo instante: Clássico | HD-2D sem a profundidade (nível 1) | HD-2D completo. A
## linha de baixo é o recorte do meio ampliado 2×.
## `--walk=140,60` (com `--site`) mostra as copas em primeiro plano: HD-2D sem as copas | com as copas | a câmera andada esses px de
## mundo, com as copas em outro lugar em relação ao chão. O recorte de baixo passa a ser o canto inferior direito.
## Não grava o ajuste de quem joga: o GameSettings usa um arquivo próprio da ferramenta.

const SCENES: Array[Dictionary] = [
	{"id": "fogo", "weather": "", "garden": 0},
	{"id": "chuva", "weather": "rain", "garden": 0},
	{"id": "arena", "weather": "", "garden": 3},
]
const WARMUP := 3.0
const SETTINGS_FILE := "user://capture_hd2d.cfg"

var _size := Vector2i(1280, 720)
var _out := ""
var _frames_dir := ""
var _only: Array[String] = []
var _queue: Array[Dictionary] = []
var _stress: Node
var _clock := 0.0
var _phase := 0
var _rows: Array[Array] = []
var _cur: Dictionary
var _settings: Node
var _site := ""
var _at := Vector2.ZERO
var _count := 400
var _walk := Vector2.ZERO


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var wh := arg.substr(7).split("x")
			_size = Vector2i(int(wh[0]), int(wh[1]))
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
		elif arg.begins_with("--only="):
			_only.assign(Array(arg.substr(7).split(",")))
		elif arg.begins_with("--site="):
			_site = arg.substr(7)
		elif arg.begins_with("--at="):
			var xy := arg.substr(5).split(",")
			_at = Vector2(float(xy[0]), float(xy[1]))
		elif arg.begins_with("--walk="):
			var step := arg.substr(7).split(",")
			_walk = Vector2(float(step[0]), float(step[1]))
		elif arg.begins_with("--count="):
			_count = int(arg.substr(8))
	if _out == "":
		_out = "res://docs/hd2d-%dx%d.jpg" % [_size.x, _size.y]
	if _site != "":
		root.get_node("RunConfig").set("site", _site)
		_queue.append({"id": _site, "weather": "", "garden": 0})
	for spec: Dictionary in SCENES if _site == "" else []:
		if _only.is_empty() or _only.has(str(spec["id"])):
			_queue.append(spec)
	_settings = root.get_node("GameSettings")
	_settings.set("path", SETTINGS_FILE)
	_settings.call("set_visual_style", "classic")


func _process(delta: float) -> bool:
	if _stress == null:
		if _queue.is_empty():
			_sheet()
			_settings.call("set_visual_style", "classic")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_FILE))
			return true
		_cur = _queue.pop_front()
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		_stress.set("count", _count)
		if _site != "":
			_stress.set("_start", _at)
		_stress.set("use_horde", true)
		_stress.set("run_cast", true)
		_stress.set("weather_kind", str(_cur["weather"]))
		_stress.set("garden", int(_cur["garden"]))
		_stress.set("_window", _size)
		root.add_child(_stress)
		_clock = 0.0
		_phase = 0
		return false
	_clock += delta
	if _phase == 0 and _clock >= WARMUP and _walk != Vector2.ZERO:
		_settings.call("set_visual_style", "hd2d")
		_canopy(0.0)
		_rows.append([])
		_phase = 3
	elif _phase == 3:
		(_rows[_rows.size() - 1] as Array).append(_grab("sem_copas"))
		_canopy(1.0)
		_phase = 4
	elif _phase == 4:
		(_rows[_rows.size() - 1] as Array).append(_grab("copas"))
		(_stress.find_child("Charmander", true, false) as Node2D).global_position += _walk
		_phase = 5
	elif _phase == 5: # um quadro a mais: a câmera segue o jogador no próximo passo
		_phase = 1
	elif _phase == 0 and _clock >= WARMUP:
		var classic := _grab("classico")
		_rows.append([classic])
		_settings.call("set_visual_style", "hd2d")
		_phase = 1
		if _site != "":
			_map().call("set_depth_style", false)
			_phase = 2
	elif _phase == 2:
		(_rows[_rows.size() - 1] as Array).append(_grab("hd2d_nivel1"))
		_map().call("set_depth_style", true)
		_phase = 1
	elif _phase == 1:
		(_rows[_rows.size() - 1] as Array).append(_grab("hd2d"))
		_settings.call("set_visual_style", "classic")
		_stress.queue_free()
		_stress = null
		Weather.clear()
	return false


func _canopy(amount: float) -> void:
	var screen := _stress.find_child("Hd2dStyle", true, false).call("screen_layer") as CanvasLayer
	((screen.get_child(0) as ColorRect).material as ShaderMaterial).set_shader_parameter(&"canopy", amount)


func _map() -> Node:
	return _stress.find_child("ClearingMap", true, false)


func _grab(tag: String) -> Image:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/hd2d_%s_%s_%dx%d.png" % [_frames_dir, str(_cur["id"]), tag, _size.x, _size.y])
	return img


func _sheet() -> void:
	if _rows.is_empty():
		return
	var cell := (_rows[0][0] as Image).get_size()
	if _site != "":
		var zoom: Array[Image] = []
		for img: Image in _rows[0]:
			var part := img.get_region(Rect2i(cell / 4 if _walk == Vector2.ZERO else cell / 2, cell / 2))
			part.resize(cell.x, cell.y, Image.INTERPOLATE_NEAREST)
			zoom.append(part)
		_rows.append(zoom)
	var cols := (_rows[0] as Array).size()
	var gap := 4
	var sheet := Image.create(cell.x * cols + gap * (cols + 1), cell.y * _rows.size() + gap * (_rows.size() + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for r in _rows.size():
		for c in (_rows[r] as Array).size():
			var img := _rows[r][c] as Image
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(gap + c * (cell.x + gap), gap + r * (cell.y + gap)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	if path.ends_with(".png"):
		sheet.save_png(path)
	else:
		sheet.save_jpg(path, 0.88)
	print("HD2D_CAPTURE %d linhas em %s (janela %s)" % [_rows.size(), path, str(root.size)])
