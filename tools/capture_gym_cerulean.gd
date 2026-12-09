extends SceneTree

## Capturas do Ginásio de Cerulean (plano docs/plans/2026-12-09-kanto.md, fatia K5): a cena de estresse com o local
## (RunConfig.site = cerulean_gym) em 4 quadros: o anúncio da líder (cartão com o retrato da Misty), a maré cheia (piscina,
## poças espalhadas, o jogador na água com os círculos no pé), a correnteza (uma faixa correndo com setas e espuma, outra
## avisando) e o ás (Gyarados) em fúria. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_gym_cerulean.gd [-- --out=docs/ginasio-cerulean.png] [--frames=/pasta]
##   [--horde] (só um quadro da horda de 8 min no piso do ginásio aquático, em docs/ginasio-cerulean-horda.png)

const SITE := "cerulean_gym"
const CELL := Vector2i(640, 360)
const COLS := 2

var _out := "res://docs/ginasio-cerulean.png"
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
			_out = "res://docs/ginasio-cerulean-horda.png"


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
			# Maré cheia: o jogador entra numa poça perto da piscina; as faixas ficam paradas.
			if _t < 2.0:
				return false
			var mech: Node = _mech()
			_quiet_lanes(mech)
			mech.call("force_level", 0.97)
			mech.set("_phase", 0.44)
			_player.global_position = _center() + Vector2(-60, 140)
			_freeze_boss(Vector2(230, -200))
			_next()
		3:
			_player.global_position = _center() + Vector2(-60 + _t * 30.0, 140)
			if _t < 1.2:
				return false
			_shot("mare")
			_next()
		4:
			# Correnteza: maré baixa, a faixa de cima correndo com o jogador dentro e a de baixo avisando.
			var mech: Node = _mech()
			mech.call("force_level", 0.12)
			mech.set("_phase", 0.1)
			_quiet_lanes(mech)
			mech.call("force_lane", 0, 4.0)
			var phase: PackedInt32Array = mech.get("_l_phase")
			var left: PackedFloat32Array = mech.get("_l_left")
			phase[1] = 1
			left[1] = 0.6
			mech.set("_l_phase", phase)
			mech.set("_l_left", left)
			_player.global_position = mech.call("lane_point", 0, -120.0)
			_freeze_boss(Vector2(220, 60))
			_next()
		5:
			if _t < 0.9:
				return false
			_shot("correnteza")
			_next()
		6:
			_kill_current()
			_next()
		7:
			if _battle.get("phase") == "gap":
				_battle.call("debug_next")
			if int(_battle.get("index")) < 2 or _battle.get("phase") != "fight":
				if _battle.get("phase") == "fight" and _t > 0.2:
					_kill_current()
					_t = 0.0
				return false
			var ace := _battle.get("body") as Node2D
			var center := _center()
			_player.global_position = center + Vector2(-90, 170)
			ace.global_position = center + Vector2(80, 130)
			ace.call("hurt", float(ace.get("max_hp")) * 0.55, "captura")
			_mech().call("force_level", 0.7)
			# Só a faixa de cima corre (a de baixo levaria o jogador para fora do quadro).
			_quiet_lanes(_mech())
			_mech().call("force_lane", 0, 6.0)
			_next()
		8:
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
		print("CERULEAN_HORDE em %s" % path)
		quit()
		return true
	return false


func _mech() -> Node:
	return _battle.get("arena").get("mechanic")


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


## Todas as faixas paradas por um bom tempo.
func _quiet_lanes(mech: Node) -> void:
	var phase: PackedInt32Array = mech.get("_l_phase")
	var left: PackedFloat32Array = mech.get("_l_left")
	for k in phase.size():
		phase[k] = 0
		left[k] = 30.0
	mech.set("_l_phase", phase)
	mech.set("_l_left", left)


func _next() -> void:
	_step += 1
	_t = 0.0


func _freeze_boss(off: Vector2) -> void:
	var b := _battle.get("body") as Node2D
	if b != null:
		b.global_position = _center() + off


func _kill_current() -> void:
	var b := _battle.get("body") as Node2D
	if b != null and is_instance_valid(b):
		b.call("hurt", 1.0e12, "captura")


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/cerulean_%s.png" % [_frames_dir, tag])
	_shots.append(img)
	print("foto %s" % tag)


func _sheet() -> void:
	var rows := ceili(float(_shots.size()) / float(COLS))
	var sheet := Image.create(CELL.x * COLS + 4 * (COLS + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("0c1622"))
	for i in _shots.size():
		var img := _shots[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CERULEAN_CAPTURE %d quadros em %s" % [_shots.size(), path])
