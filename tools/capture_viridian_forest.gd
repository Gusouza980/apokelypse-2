extends SceneTree

## Capturas da Floresta de Viridian (plano docs/plans/2026-12-09-kanto.md, fatia K2): a cena de estresse com o tema do
## local (RunConfig.site = viridian_forest, elenco sorteado com o tema) em 4 quadros: o chão e as árvores da mata, a
## neblina e os esporos, a Colmeia (Beedrill-rei e enxame) e o chefe final (o Beedrill-rei grande). Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_viridian_forest.gd [-- --out=docs/floresta-de-viridian.png] [--frames=/pasta]

const SITE := "viridian_forest"
const CELL := Vector2i(640, 360)
const COLS := 2
## (etiqueta, ponto do jogador, segundos de espera, quantos selvagens)
const SHOTS: Array[Array] = [
	["terreno", Vector2(2300, 900), 3.0, 0],
	["neblina", Vector2(-2600, -1500), 3.0, 16],
	["colmeia", Vector2(-1200, 2200), 3.3, 6],
	["chefe", Vector2(1400, -2600), 2.6, 0],
]

var _out := "res://docs/floresta-de-viridian.png"
var _frames_dir := ""
var _stress: Node
var _player: Node2D
var _run: Node
var _clock := 0.0
var _at := -1
var _shots: Array[Image] = []
var _finale_in := -1 ## quadros até chamar o final (depois de o rei da Colmeia sair da árvore)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)


func _process(delta: float) -> bool:
	if _stress == null:
		var cfg := root.get_node("RunConfig")
		cfg.set("site", SITE)
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		_stress.set("count", 0)
		_stress.set("use_horde", true)
		_stress.set("run_cast", true)
		_stress.set("floaters", false) # sem números de dano cobrindo o rei e o enxame
		root.add_child(_stress)
		return false
	if _player == null:
		_player = _stress.find_child("Charmander", true, false) as Node2D
		_run = _stress.find_child("RunDirector", true, false)
		return false
	_clock += delta
	if _finale_in > 0:
		_finale_in -= 1
		if _finale_in == 0:
			_run.set("time", float(_run.get("run_s")))
			_run.call("_begin_own_finale")
	var wait := float(SHOTS[_at][2]) if _at >= 0 else 0.0
	if _at < 0 or _clock >= wait:
		if _at >= 0:
			_shot(str(SHOTS[_at][0]))
		_at += 1
		_clock = 0.0
		if _at >= SHOTS.size():
			_sheet()
			quit()
			return true
		_go(_at)
	return false


func _go(i: int) -> void:
	var tag := str(SHOTS[i][0])
	var horde := _stress.find_child("Horda", true, false)
	horde.call("clear")
	for n in get_nodes_in_group("enemy"):
		if n is Node2D and n != _player:
			n.queue_free()
	_stress.set("count", int(SHOTS[i][3]))
	_player.global_position = SHOTS[i][1]
	var map := _stress.find_child("ClearingMap", true, false)
	map.call("warp_to", _player.global_position)
	match tag:
		"colmeia":
			var hive := _run.get_node("Hive")
			var king: Node2D = hive.call("begin", 300.0)
			print("colmeia rei=%s" % king)
		"chefe":
			_finale_in = 3
	print("ponto %s %s" % [tag, _player.global_position])


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/floresta_%s.png" % [_frames_dir, tag])
	_shots.append(img)
	print("foto %s" % tag)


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
	print("VIRIDIAN_CAPTURE %d quadros em %s" % [_shots.size(), path])
