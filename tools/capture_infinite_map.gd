extends SceneTree

## Capturas do mapa infinito (plano 2026-12-08-mapa-infinito): a cena de estresse (horda em lote, jogador atirando)
## com o jogador levado a pontos longe da origem em várias direções; em cada um espera a janela do mapa ficar pronta e
## tira um quadro. O último ponto liga a neve no mapa (WeatherMap) para ver o clima longe da origem. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_infinite_map.gd [-- --out=docs/mapa-infinito.png] [--frames=/pasta]

const SPOTS: Array[Vector2] = [Vector2(0, 0), Vector2(24000, 0), Vector2(-26000, 3000), Vector2(1500, -22000), Vector2(-18000, 21000), Vector2(30000, 30000)]
const TAGS: Array[String] = ["origem", "leste_24k", "oeste_26k", "norte_22k", "sudoeste_28k", "sudeste_42k_neve"]
const SETTLE := 4.0 ## s em cada ponto antes da foto (os rezagados da horda voltam e cercam o jogador)
const CELL := Vector2i(640, 360)
const COLS := 2

var _out := "res://docs/mapa-infinito.png"
var _frames_dir := ""
var _stress: Node
var _player: Node2D
var _clock := 0.0
var _at := -1
var _shots: Array[Image] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)


func _process(delta: float) -> bool:
	if _stress == null:
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		_stress.set("count", 250)
		_stress.set("use_horde", true)
		root.add_child(_stress)
		return false
	if _player == null:
		_player = _stress.find_child("Charmander", true, false) as Node2D
		return false
	_clock += delta
	if _at < 0 or _clock >= SETTLE:
		if _at >= 0:
			_shot(TAGS[_at])
		_at += 1
		_clock = 0.0
		if _at >= SPOTS.size():
			_sheet()
			quit()
			return true
		var map := _stress.find_child("ClearingMap", true, false)
		_player.global_position = SPOTS[_at]
		var wm := _stress.find_child("WeatherMap", true, false)
		if wm != null:
			wm.set("look", Vector4(1.0, 0.0, 0.0, 0.0) if TAGS[_at].ends_with("neve") else Vector4.ZERO)
		if map != null:
			print("ponto %s %s" % [TAGS[_at], SPOTS[_at]])
	return false


func _shot(tag: String) -> void:
	var map := _stress.find_child("ClearingMap", true, false)
	var cam := root.get_viewport().get_camera_2d()
	print("foto %s jogador %s camera %s janela %s fila_vazia %s" % [tag, _player.global_position,
		cam.get_screen_center_position() if cam else Vector2.INF, map.call("window_rect"), map.call("stream_idle")])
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
	print("INFINITE_MAP_CAPTURE %d quadros em %s" % [_shots.size(), path])
