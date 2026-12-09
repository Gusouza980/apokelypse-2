extends SceneTree

## Capturas do clima (plano 2026-12-08-clima, W3) numa folha de contato: os 5 climas no começo da entrada (intensidade
## ~0,35, com o aviso de chegada) e no pico, com a horda e o jogador na tela, mais um relâmpago e a HUD ampliada.
## Monta a cena de estresse (horda em lote, jogador atirando) e dirige o relógio do clima à mão (a cena de estresse
## não está em "playing", então o WeatherRun não avança o Weather). Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_weather_w3.gd -- --count=250 --horde=1 --cast=1
##         [--out=docs/clima-capturas.png] [--frames=/pasta]

const KINDS: Array[String] = ["rain", "snow", "sand", "sun", "fog"]
const WARMUP := 3.0
const EARLY := 1.05 ## s depois do começo: intensidade ~0,35 (entrada de 3 s)
const PEAK := 5.0
const SLOT := 6.0 ## s por clima
const CELL := Vector2i(640, 360)
const COLS := 2
const HUD_CROP := Rect2(0.66, 0.0, 0.34, 0.32) ## canto de cima à direita (fração da tela)

var _out := "res://docs/clima-capturas.png"
var _frames_dir := ""
var _stress: Node
var _clock := 0.0
var _shots: Array[Image] = []
var _labels: Array[String] = []
var _plan: Array[Dictionary] = []
var _next := 0
var _cur := -1
var _hud_img: Image
var _W: GDScript


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	_W = load("res://scripts/weather.gd")
	for i in KINDS.size():
		var t0 := WARMUP + float(i) * SLOT
		_plan.append({"at": t0, "do": "begin", "kind": KINDS[i]})
		_plan.append({"at": t0 + EARLY, "do": "shot", "tag": "%s_inicio" % KINDS[i]})
		_plan.append({"at": t0 + PEAK, "do": "shot", "tag": "%s_pico" % KINDS[i]})
		if KINDS[i] == "rain":
			_plan.append({"at": t0 + PEAK + 0.1, "do": "strike"})
			_plan.append({"at": t0 + PEAK + 0.18, "do": "shot", "tag": "rain_relampago"})
	_plan.append({"at": WARMUP + float(KINDS.size()) * SLOT, "do": "end"})


func _process(delta: float) -> bool:
	if _stress == null:
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		root.add_child(_stress)
		return false
	_clock += delta
	if _cur >= 0:
		_W.call("advance", delta)
	while _next < _plan.size() and _clock >= float(_plan[_next]["at"]):
		var step: Dictionary = _plan[_next]
		_next += 1
		match str(step["do"]):
			"begin":
				_begin(str(step["kind"]))
			"strike":
				var fx := _fx()
				fx.set("_echo_at", -1.0)
				fx.call("_pulse", 0)
			"shot":
				_shot(str(step["tag"]))
			"end":
				_sheet()
				return true
	return false


func _fx() -> Node:
	return _stress.find_child("WeatherFx", true, false)


func _begin(kind: String) -> void:
	_cur += 1
	_W.call("clear")
	var journal := root.get_node("Journal")
	(journal.get("_toast_queue") as Array).clear()
	journal.set("_toast_left", 0.0)
	var wr := get_first_node_in_group("weather_run")
	wr.call("begin", kind, 60.0)


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/clima_%s.png" % [_frames_dir, tag])
	if tag == "rain_pico":
		var sz := Vector2(img.get_size())
		_hud_img = img.get_region(Rect2i(Vector2i(HUD_CROP.position * sz), Vector2i(HUD_CROP.size * sz)))
	_shots.append(img)
	_labels.append(tag)


## Folha: COLS por linha (começo, pico) na ordem dos climas; na última linha, o relâmpago e a HUD ampliada.
func _sheet() -> void:
	var cells: Array[Image] = []
	for i in _shots.size():
		if _labels[i] != "rain_relampago":
			cells.append(_shots[i])
	for i in _shots.size():
		if _labels[i] == "rain_relampago":
			cells.append(_shots[i])
	var rows := ceili(float(cells.size() + 1) / float(COLS))
	var sheet := Image.create(CELL.x * COLS + 4 * (COLS + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in cells.size():
		var img := cells[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	if _hud_img != null:
		var hs := _hud_img.get_size()
		var k := minf(float(CELL.x) / float(hs.x), float(CELL.y) / float(hs.y))
		_hud_img.resize(int(hs.x * k), int(hs.y * k), Image.INTERPOLATE_NEAREST)
		var i := cells.size()
		sheet.blit_rect(_hud_img, Rect2i(Vector2i.ZERO, _hud_img.get_size()), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("WEATHER_W3_CAPTURE %d quadros em %s" % [cells.size(), path])
