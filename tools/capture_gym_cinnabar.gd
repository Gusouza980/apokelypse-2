extends SceneTree

## Capturas do Ginásio de Cinnabar (plano docs/plans/2026-12-09-kanto.md, fatia K5f): a cena de estresse com o local
## (RunConfig.site = cinnabar_gym) em 6 quadros: o anúncio do líder (cartão com o retrato do Blaine), o aviso da onda (o chão
## que racha e acende onde a lava vai chegar), a lava cheia (o jogador queimando na margem, um gêiser chiando), a erupção do
## gêiser com a crosta esfriada, a lava recuando (a crosta que fica) e o ás (Arcanine) em fúria com a lava mais alta.
## Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_gym_cinnabar.gd [-- --out=docs/ginasio-cinnabar.png] [--frames=/pasta]
##   [--horde] (só um quadro da horda de 8 min em Cinnabar, em docs/ginasio-cinnabar-horda.png)

const SITE := "cinnabar_gym"

const CELL := Vector2i(640, 360)
const COLS := 2

var _out := "res://docs/ginasio-cinnabar.png"
var _frames_dir := ""
var _horde_only := false
var _stress: Node
var _player: Node2D
var _run: Node
var _battle: Node
var _t := 0.0
var _step := 0
var _shots: Array[Image] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
		elif arg == "--horde":
			_horde_only = true
			_out = "res://docs/ginasio-cinnabar-horda.png"


func _process(delta: float) -> bool:
	if _stress == null:
		var cfg := root.get_node("RunConfig")
		cfg.set("site", SITE)
		cfg.set("mode", "normal")
		cfg.set("threat", Regions.threat_of(SITE))
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		_stress.set("count", 24)
		_stress.set("use_horde", true)
		_stress.set("run_cast", true)
		_stress.set("floaters", false)
		root.add_child(_stress)
		return false
	if _player == null:
		_player = _stress.find_child("Charmander", true, false) as Node2D
		_run = _stress.find_child("RunDirector", true, false)
		return false
	_t += delta
	if _horde_only:
		return _horde_frame()
	match _step:
		0:
			if _t < 1.0:
				return false
			_stress.set("count", 0)
			_stress.set("player_fires", false)
			_player.global_position = Vector2(1200, 300)
			_stress.find_child("ClearingMap", true, false).call("warp_to", _player.global_position)
			_run.set("time", float(_run.get("run_s")) - 0.05)
			_run.set("_mark_cursor", float(_run.get("run_s")) - 0.05)
			_run.set("state", "playing") # a cena de estresse deixa a run em "stress" (sem final)
			_next()
		1:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null or _t < 1.7:
				return false
			_shot("anuncio")
			_battle.call("intro").call("skip")
			_next()
		2:
			# Aviso: a onda vai subir; o chão racha e acende onde a lava vai chegar.
			if _t < 1.2:
				return false
			_player.set("dev_god", true)
			_mech().call("quiet", 60.0)
			_mech().call("force_wave", 3.4)
			_next()
		3:
			_player.global_position = _center() + Vector2(-60, 120)
			_freeze_boss(Vector2(120, -200))
			if _t < 1.15:
				return false
			_shot("aviso")
			_next()
		4:
			# Lava cheia: o jogador queimando na margem do rio do oeste e um gêiser chiando.
			var mech := _mech()
			mech.call("quiet", 60.0)
			mech.call("set_level", 3.4)
			mech.call("force_geyser", 1)
			_next()
		5:
			_player.global_position = _center() + Vector2(-8, 0.4) * 32.0
			_freeze_boss(Vector2(150, -170))
			if _t < 0.75:
				return false
			_shot("lava")
			_next()
		6:
			# Erupção do gêiser do oeste-norte (crosta esfriada em volta) com a lava alta.
			var mech := _mech()
			mech.call("quiet", 60.0)
			mech.call("set_level", 4.6)
			mech.call("force_geyser", 0)
			_next()
		7:
			_player.global_position = (_mech().call("geyser_at", 0) as Vector2) + Vector2(90, 70)
			_freeze_boss(Vector2(160, 180))
			if _t < 1.45:
				return false
			_shot("geiser")
			_next()
		8:
			# Recuo: a lava desce e deixa a crosta preta com veios vermelhos.
			var mech := _mech()
			mech.call("quiet", 60.0)
			mech.call("set_level", 3.4, 0.05)
			_next()
		9:
			_player.global_position = _center() + Vector2(40, 150)
			_freeze_boss(Vector2(-120, -220))
			if _t < 1.9:
				return false
			_shot("recuo")
			_next()
		10:
			_kill_current()
			_next()
		11:
			if _battle.get("phase") == "gap":
				_battle.call("debug_next")
			if int(_battle.get("index")) < 3 or _battle.get("phase") != "fight":
				if _battle.get("phase") == "fight" and _t > 0.2:
					_kill_current()
					_t = 0.0
				return false
			var ace := _battle.get("body") as Node2D
			var center := _center()
			_mech().call("quiet", 60.0)
			_player.global_position = center + Vector2(-120, 200)
			ace.global_position = center + Vector2(60, 40)
			ace.call("hurt", float(ace.get("max_hp")) * 0.55, "captura")
			_next()
		12:
			_player.global_position = _center() + Vector2(-140, 230)
			if _t > 0.3 and _t < 0.34:
				_mech().call("set_level", 4.6)
			if _t < 2.6:
				return false
			_shot("furia")
			_sheet()
			quit()
			return true
	return false


func _horde_frame() -> bool:
	if _step == 0 and _t > 1.0:
		_player.global_position = Vector2(2600, 1400)
		_stress.find_child("ClearingMap", true, false).call("warp_to", _player.global_position)
		_step = 1
		_t = 0.0
	elif _step == 1 and _t > 4.0:
		_shot("horda")
		var img := _shots[0]
		var path := ProjectSettings.globalize_path(_out)
		img.save_png(path)
		print("CINNABAR_HORDE em %s" % path)
		quit()
		return true
	return false


func _mech() -> Node:
	return _battle.get("arena").get("mechanic")


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


func _next() -> void:
	_step += 1
	_t = 0.0


func _freeze_boss(off: Vector2) -> void:
	var b := _battle.get("body") as Node2D
	if b != null:
		b.global_position = _center() + off
		b.set("hold_t", 0.3)


func _kill_current() -> void:
	var b := _battle.get("body") as Node2D
	if b != null and is_instance_valid(b):
		b.call("hurt", 1.0e12, "captura")


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/cinnabar_%s.png" % [_frames_dir, tag])
	_shots.append(img)
	print("foto %s" % tag)


func _sheet() -> void:
	var rows := ceili(float(_shots.size()) / float(COLS))
	var sheet := Image.create(CELL.x * COLS + 4 * (COLS + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("14161a"))
	for i in _shots.size():
		var img := _shots[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CINNABAR_CAPTURE %d quadros em %s" % [_shots.size(), path])
