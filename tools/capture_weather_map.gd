extends SceneTree

## Capturas do clima no mapa (plano 2026-12-08-clima-no-mapa): sem clima, e para neve, sol, areia e chuva a marca no
## meio do caminho (~45%) e assentada (100%), mais a névoa no máximo. Monta a cena de estresse (horda em lote, jogador
## atirando), põe o clima no máximo e fixa a marca do WeatherMap à mão. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_weather_map.gd -- --count=250 --horde=1 --cast=1
##         [--out=docs/clima-no-mapa.png] [--frames=/pasta]

const KINDS: Array[String] = ["snow", "sun", "sand", "rain", "fog"]
const CHANNEL := {"snow": 0, "sun": 1, "sand": 2, "rain": 3}
const WARMUP := 3.0
const SLOT := 1.2
const CELL := Vector2i(640, 360)
const COLS := 2

var _out := "res://docs/clima-no-mapa.png"
var _frames_dir := ""
var _stress: Node
var _clock := 0.0
var _shots: Array[Image] = []
var _plan: Array[Dictionary] = []
var _next := 0
var _W: GDScript


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	_W = load("res://scripts/weather.gd")
	var at := WARMUP
	_plan.append({"at": at, "kind": "", "amt": 0.0, "tag": "sem_clima"})
	for k in KINDS:
		if k == "fog":
			at += SLOT
			_plan.append({"at": at, "kind": k, "amt": 1.0, "tag": "fog_cheio"})
			continue
		for amt: float in [0.45, 1.0]:
			at += SLOT
			_plan.append({"at": at, "kind": k, "amt": amt, "tag": "%s_%s" % [k, "meio" if amt < 1.0 else "cheio"]})
	_plan.append({"at": at + SLOT, "kind": "", "amt": -1.0, "tag": "end"})


func _process(delta: float) -> bool:
	if _stress == null:
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		root.add_child(_stress)
		return false
	_clock += delta
	if _next >= _plan.size():
		return false
	var step: Dictionary = _plan[_next]
	var wm := _stress.find_child("WeatherMap", true, false)
	# Meio quadro antes da foto: põe o clima e fixa a marca (a foto sai no quadro seguinte, já desenhado).
	if _clock >= float(step["at"]) - 0.5 and not step.has("set"):
		step["set"] = true
		var k := str(step["kind"])
		_W.call("clear")
		if k != "":
			_W.call("start", k, 600.0, true)
		if wm != null:
			var look := Vector4.ZERO
			if CHANNEL.has(k):
				look[int(CHANNEL[k])] = float(step["amt"])
			wm.set("look", look)
			WeatherMap.fog = 1.0 if k == "fog" else 0.0
	if _clock >= float(step["at"]):
		_next += 1
		if str(step["tag"]) == "end":
			_sheet()
			quit()
			return true
		_shot(str(step["tag"]))
	return false


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/mapa_%s.png" % [_frames_dir, tag])
	_shots.append(img)


func _sheet() -> void:
	var rows := ceili(float(_shots.size()) / float(COLS))
	var sheet := Image.create(CELL.x * COLS + 4 * (COLS + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in _shots.size():
		var img := _shots[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("WEATHER_MAP_CAPTURE %d quadros em %s" % [_shots.size(), path])
