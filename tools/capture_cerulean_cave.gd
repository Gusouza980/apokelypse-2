extends SceneTree

## Capturas da Caverna Cerúlea (plano docs/plans/2026-12-09-kanto.md, fatia K7): a cena de estresse com o tema do local
## (RunConfig.site = cerulean_cave, elenco sorteado com o tema) em 12 quadros: o chão, o rio e as peças; a horda no começo (aura
## fraca); a horda perto do fim (aura forte); e a entrada do Mewtwo no santuário de cristal (título, a cortina de cristal
## aberta com o Mewtwo saindo da gruta, os pilares drenados e os fios de água erguidos, o surto psíquico e a luta). Precisa de
## janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_cerulean_cave.gd [-- --out=docs/caverna-cerulea.png] [--frames=/pasta]

const SITE := "cerulean_cave"
const CELL := Vector2i(640, 360)
const COLS := 2
## (etiqueta, ponto do jogador ou null, segundos de espera, quantos selvagens, relógio da run ou -1, tempo da cinemática ou -1)
const SHOTS: Array[Array] = [
	["terreno", Vector2(2300, 900), 2.6, 0, 30.0, -1.0],
	["rio", Vector2(-2600, -1500), 2.4, 0, 30.0, -1.0],
	["horda", Vector2(-1200, 2200), 3.4, 40, 60.0, -1.0],
	["aura", Vector2(3400, -1400), 3.4, 40, 620.0, -1.0],
	["titulo", null, 1.6, 0, -1.0, 1.6],
	["pilares", null, 0.8, 0, -1.0, 4.9],
	["gruta", null, 0.8, 0, -1.0, 8.85],
	["saida", null, 0.8, 0, -1.0, 11.6],
	["surto", null, 0.8, 0, -1.0, 16.4],
	["luta", null, 1.95, 0, -1.0, 99.0],
	["clones", null, 3.18, 0, -1.0, -1.0],
	["pulso", null, 2.14, 0, -1.0, -1.0],
]

var _out := "res://docs/caverna-cerulea.png"
var _frames_dir := ""
var _stress: Node
var _player: Node2D
var _run: Node
var _clock := 0.0
var _at := -1
var _shots: Array[Image] = []
var _cine_on := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)


func _process(delta: float) -> bool:
	if _stress == null:
		root.get_node("Rng").set("fixed_seed", 1)
		var cfg := root.get_node("RunConfig")
		cfg.set("site", SITE)
		cfg.set("threat", 1.35)
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		_stress.set("count", 0)
		_stress.set("use_horde", true)
		_stress.set("run_cast", true)
		_stress.set("floaters", false)
		root.add_child(_stress)
		return false
	if _player == null:
		_player = _stress.find_child("Charmander", true, false) as Node2D
		_run = _stress.find_child("RunDirector", true, false)
		if _player != null:
			_player.set("dev_god", true)
		return false
	_clock += delta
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
	var row: Array = SHOTS[i]
	var tag := str(row[0])
	if tag == "clones" or tag == "pulso":
		var boss := get_first_node_in_group("finale")
		boss.set("hp", float(boss.get("max_hp")) * (0.65 if tag=="clones" else 0.30))
	if row[1] != null:
		var horde := _stress.find_child("Horda", true, false)
		horde.call("clear")
		_player.global_position = row[1]
		var map := _stress.find_child("ClearingMap", true, false)
		map.call("warp_to", _player.global_position)
	_stress.set("count", int(row[3]))
	if float(row[4]) >= 0.0:
		_run.set("time", float(row[4]))
		_run.set("_mark_cursor", float(row[4])) # o salto do relógio não solta os chefes de marco do meio
	var cine_t := float(row[5])
	if cine_t >= 0.0:
		var mew: Node = _run.get("_mew")
		if not _cine_on:
			_cine_on = true
			_stress.set("count", 0)
			_run.set("time", float(_run.get("run_s")))
			_run.call("_begin_mewtwo")
		if cine_t < 90.0:
			mew.call("seek", cine_t)
		else:
			mew.call("skip")
	print("ponto %s %s" % [tag, _player.global_position])


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/%s_%s.png" % [_frames_dir, SITE, tag])
	_shots.append(img)
	print("foto %s" % tag)


func _sheet() -> void:
	var rows := ceili(float(_shots.size()) / float(COLS))
	var sheet := Image.create(CELL.x * COLS + 4 * (COLS + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("08121c"))
	for i in _shots.size():
		var img := _shots[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAVE_CAPTURE %d quadros em %s" % [_shots.size(), path])
