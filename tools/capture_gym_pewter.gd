extends SceneTree

## Capturas do Ginásio de Pewter (plano docs/plans/2026-12-09-kanto.md, fatia K3): a cena de estresse com o local
## (RunConfig.site = pewter_gym) em 6 quadros: a horda dos 8 min no chão de pedra (sem árvores, matinhos nas frestas), o
## anúncio do líder (cartão com o retrato), os pedregulhos caindo (sombras, pedras no ar, entulho), os muros de pedra (um lado
## de pé, o outro avisando), o ás (Kabutops) em fúria e o fim de run com a insígnia. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_gym_pewter.gd [-- --out=docs/ginasio-pewter.png] [--frames=/pasta]
##   [--horde] (só um quadro da horda de 8 min no chão de pedra, em docs/ginasio-pewter-horda.png)

const SITE := "pewter_gym"
const CELL := Vector2i(640, 360)
const COLS := 2

var _out := "res://docs/ginasio-pewter.png"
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
			_out = "res://docs/ginasio-pewter-horda.png"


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
			_player.global_position = Vector2(2600, 1400)
			_stress.find_child("ClearingMap", true, false).call("warp_to", _player.global_position)
			_step = 100
			_t = 0.0
		100:
			if _t < 3.5:
				return false
			_shot("horda")
			_stress.set("count", 0)
			_step = 101
			_t = 0.0
		101:
			if _t < 0.5:
				return false
			_player.global_position = Vector2(1200, 300)
			_stress.find_child("ClearingMap", true, false).call("warp_to", _player.global_position)
			_stress.set("player_fires", false)
			_run.set("time", float(_run.get("run_s")) - 0.05)
			_run.set("_mark_cursor", float(_run.get("run_s")) - 0.05)
			_run.set("state", "playing") # a cena de estresse deixa a run em "stress" (sem final)
			_step = 1
			_t = 0.0
		1:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null or _t < 1.7:
				return false
			_shot("anuncio")
			_battle.call("intro").call("skip")
			_next()
		2:
			# Pedregulhos: uma leva antiga (entulho) e uma nova em volta do jogador, no meio da queda.
			if _t < 2.0:
				return false
			var mech: Node = _battle.get("arena").get("mechanic")
			mech.set("_next", 99.0)
			_player.global_position = (_battle.get("arena") as Node2D).get("center") + Vector2(0, 250)
			_freeze_boss()
			for k in 3:
				mech.call("drop", _player.global_position + Vector2(-150 + k * 150, -60))
			_next()
		3:
			if _t < 1.6:
				return false
			var mech: Node = _battle.get("arena").get("mechanic")
			var p := _player.global_position
			for at: Vector2 in [p + Vector2(-90, -20), p + Vector2(110, 10), p + Vector2(10, 90), p + Vector2(-200, 80), p + Vector2(220, -110)]:
				mech.call("drop", at)
			_next()
		4:
			if _t < 1.08:
				return false
			_shot("pedregulhos")
			_next()
		5:
			# Muros: o jogador no meio da sala; o lado A de pé e o B avisando.
			var mech: Node = _battle.get("arena").get("mechanic")
			_player.global_position = (_battle.get("arena") as Node2D).get("center") + Vector2(0, 40)
			var phase: PackedInt32Array = mech.get("_g_phase")
			var left: PackedFloat32Array = mech.get("_g_left")
			phase[0] = 1
			left[0] = 0.01
			phase[1] = 0
			left[1] = 1.3
			mech.set("_g_phase", phase)
			mech.set("_g_left", left)
			_next()
		6:
			if _t < 1.95:
				return false
			_shot("muros")
			_next()
		7:
			# Ás em fúria: Geodude e Onix caem, o Kabutops entra e perde metade da vida.
			_kill_current()
			_next()
		8:
			if _battle.get("phase") == "gap":
				_battle.call("debug_next")
			if int(_battle.get("index")) < 2 or _battle.get("phase") != "fight":
				if _battle.get("phase") == "fight" and _t > 0.2:
					_kill_current()
					_t = 0.0
				return false
			var ace := _battle.get("body") as Node2D
			var center: Vector2 = (_battle.get("arena") as Node2D).get("center")
			_player.global_position = center + Vector2(-90, 300)
			ace.global_position = center + Vector2(70, 290)
			ace.call("hurt", float(ace.get("max_hp")) * 0.55, "captura")
			_next()
		9:
			if _t < 1.4:
				return false
			_shot("furia")
			_kill_current()
			_next()
		10:
			if _t < 3.2:
				return false
			_shot("fim")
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
		print("PEWTER_HORDE em %s" % path)
		quit()
		return true
	return false


func _next() -> void:
	_step += 1
	_t = 0.0


func _freeze_boss() -> void:
	var b := _battle.get("body") as Node2D
	if b != null:
		b.global_position = (_battle.get("arena") as Node2D).get("center") + Vector2(240, -180)


func _kill_current() -> void:
	var b := _battle.get("body") as Node2D
	if b != null and is_instance_valid(b):
		b.call("hurt", 1.0e12, "captura")


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/pewter_%s.png" % [_frames_dir, tag])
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
	print("PEWTER_CAPTURE %d quadros em %s" % [_shots.size(), path])
