extends SceneTree

## Capturas do Ginásio de Viridian (plano docs/plans/2026-12-09-kanto.md, fatia K5g): a cena de estresse com o local
## (RunConfig.site = viridian_gym) em 6 quadros: o cartão do líder final (Giovanni, selo e pokébolas), o aviso do tremor (a
## terra solta racha e acende, a poeira cai do teto, as lâmpadas balançam), o fosso aberto logo depois do desabamento (a
## nuvem de poeira e o jogador cuspido para a beira), o Dugtrio debaixo da terra com o buraco avisando, o entulho enchendo o
## fosso, e o ás (Rhydon) em fúria com duas zonas desabadas e a luz de emergência. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_gym_viridian.gd [-- --out=docs/ginasio-viridian.png] [--frames=/pasta]
##   [--horde] (só um quadro da horda de 8 min em Viridian, em docs/ginasio-viridian-horda.png)

const SITE := "viridian_gym"

const CELL := Vector2i(640, 360)
const COLS := 2

var _out := "res://docs/ginasio-viridian.png"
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
			_out = "res://docs/ginasio-viridian-horda.png"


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
			if _battle == null or _t < 2.3:
				return false
			_shot("anuncio")
			_battle.call("intro").call("skip")
			_next()
		2:
			# Aviso: a zona do nordeste (2) vai desabar; o jogador ao lado dela.
			if _t < 1.2:
				return false
			_player.set("dev_god", true)
			_mech().call("quiet", 60.0)
			_mech().call("force_quake", PackedInt32Array([1]))
			_next()
		3:
			_player.global_position = (_mech().call("zone_center", 1) as Vector2) + Vector2(-90, 80)
			_freeze_boss(Vector2(-60, -230))
			if _t < 1.25:
				return false
			_shot("aviso")
			_next()
		4:
			# Desabamento com o jogador em cima: cai e é cuspido para a beira; a nuvem de poeira sobe do fosso.
			_mech().call("quiet", 60.0)
			_mech().call("force_quake", PackedInt32Array([3]))
			_next()
		5:
			if _t < 1.5:
				_player.global_position = _mech().call("zone_center", 3)
			_freeze_boss(Vector2(-80, -220))
			if _t < 2.05:
				return false
			_shot("fosso")
			_next()
		6:
			# O Dugtrio cava: some e o buraco perto do jogador racha e avisa.
			_mech().call("quiet", 60.0)
			_kill_current()
			_next()
		7:
			if _battle.get("phase") == "gap":
				_battle.call("debug_next")
			if int(_battle.get("index")) < 1 or _battle.get("phase") != "fight":
				return false
			_player.global_position = _center() + Vector2(150, -100)
			_freeze_boss(Vector2(-60, -200))
			if _t < 0.6:
				return false
			_mech().call("force_burrow")
			_next()
		8:
			_player.global_position = _center() + Vector2(150, -100)
			if _t < 1.0:
				return false
			_shot("dugtrio")
			_next()
		9:
			# O fosso enchendo de entulho.
			_mech().call("quiet", 60.0)
			_mech().call("force_quake", PackedInt32Array([4]))
			_next()
		10:
			_player.global_position = (_mech().call("zone_center", 4) as Vector2) + Vector2(70, -90)
			_freeze_boss(Vector2(120, -180))
			if _t < 1.7 + 6.0 + 0.95:
				return false
			_shot("entulho")
			_next()
		11:
			_kill_current()
			_next()
		12:
			if _battle.get("phase") == "gap":
				_battle.call("debug_next")
			if int(_battle.get("index")) < 4 or _battle.get("phase") != "fight":
				if _battle.get("phase") == "fight" and _t > 0.2:
					_kill_current()
					_t = 0.0
				return false
			var ace := _battle.get("body") as Node2D
			var center := _center()
			_mech().call("quiet", 60.0)
			_player.global_position = center + Vector2(-120, 200)
			ace.global_position = center + Vector2(60, -20)
			ace.call("hurt", float(ace.get("max_hp")) * 0.55, "captura")
			_next()
		13:
			_player.global_position = _center() + Vector2(-60, 230)
			if _t > 0.3 and _t < 0.34:
				_mech().call("force_quake", PackedInt32Array([0, 5]))
			if _t < 2.3:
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
		print("VIRIDIAN_HORDE em %s" % path)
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
	if b != null and is_instance_valid(b):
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
		img.save_png("%s/viridian_%s.png" % [_frames_dir, tag])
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
	print("VIRIDIAN_CAPTURE %d quadros em %s" % [_shots.size(), path])
