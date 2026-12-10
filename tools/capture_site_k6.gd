extends SceneTree

## Capturas dos locais especiais da fatia K6 (plano docs/plans/2026-12-09-kanto.md): a cena de estresse com o tema do local
## (RunConfig.site, elenco sorteado com o tema) em 6 quadros: o chão e as peças, a horda no ar do local, o evento próprio, um
## momento a mais do local (emboscada/ladrão no Esconderijo, o meio do evento nos outros) e o chefe final. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_site_k6.gd -- --site=mt_moon [--out=docs/monte-lua.png] [--frames=/pasta]

const CELL := Vector2i(640, 360)
const COLS := 2
const OUT := {"mt_moon": "res://docs/monte-lua.png", "rocket_hideout": "res://docs/esconderijo-rocket.png", "pokemon_tower": "res://docs/torre-pokemon.png"}
## (etiqueta, ponto do jogador, segundos de espera, quantos selvagens)
const SHOTS: Array[Array] = [
	["terreno", Vector2(2300, 900), 2.6, 0],
	["horda", Vector2(-2600, -1500), 3.4, 40],
	["evento", Vector2(-1200, 2200), 2.6, 10],
	["extra", Vector2(-1200, 2200), 3.0, 10],
	["outro", Vector2(3400, -1400), 3.2, 14],
	["chefe", Vector2(1400, -2600), 2.8, 0],
]

var _site := "mt_moon"
var _out := ""
var _frames_dir := ""
var _stress: Node
var _player: Node2D
var _run: Node
var _clock := 0.0
var _at := -1
var _shots: Array[Image] = []
var _finale_in := -1


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--site="):
			_site = arg.substr(7)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	if _out == "":
		_out = str(OUT.get(_site, "res://docs/%s.png" % _site))


func _process(delta: float) -> bool:
	if _stress == null:
		root.get_node("Rng").set("fixed_seed", 1)
		var cfg := root.get_node("RunConfig")
		cfg.set("site", _site)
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
	if tag != "extra":
		var horde := _stress.find_child("Horda", true, false)
		horde.call("clear")
		for n in get_nodes_in_group("enemy"):
			if n is Node2D and n != _player:
				n.queue_free()
		_player.global_position = SHOTS[i][1]
		var map := _stress.find_child("ClearingMap", true, false)
		map.call("warp_to", _player.global_position)
	_stress.set("count", int(SHOTS[i][3]))
	match tag:
		"evento":
			var ev := _run.get_node_or_null("Event")
			var actor: Node2D = ev.call("begin", 300.0) if ev != null else null
			print("evento %s" % actor)
		"outro":
			if _site == "rocket_hideout":
				var amb := _run.get_node_or_null("Ambush")
				print("emboscada %s" % (amb.call("begin", 320.0) if amb != null else null))
				var thief := _run.get_node_or_null("Thief")
				print("ladrão %s" % (thief.call("begin", 330.0) if thief != null else null))
		"chefe":
			_finale_in = 3
	print("ponto %s %s" % [tag, _player.global_position])


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/%s_%s.png" % [_frames_dir, _site, tag])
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
	print("SITE_CAPTURE %d quadros em %s" % [_shots.size(), path])
