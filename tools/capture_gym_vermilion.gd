extends SceneTree

## Capturas do Ginásio de Vermilion (plano docs/plans/2026-12-09-kanto.md, fatia K5b): a cena de estresse com o local
## (RunConfig.site = vermilion_gym) em 4 quadros: o anúncio do líder (cartão com o retrato do Lt. Surge), as placas
## carregando (a bobina do oeste alimenta e a varredura de colunas acende), a descarga (placas em raios e o jogador
## atordoado) e o ás (Raichu) em fúria com o xadrez. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_gym_vermilion.gd [-- --out=docs/ginasio-vermilion.png] [--frames=/pasta]
##   [--horde] (só um quadro da horda de 8 min no piso de aço, em docs/ginasio-vermilion-horda.png)

const SITE := "vermilion_gym"
const CELL := Vector2i(640, 360)
const COLS := 2

var _out := "res://docs/ginasio-vermilion.png"
var _frames_dir := ""
var _horde_only := false
var _stress: Node
var _player: Node2D
var _run: Node
var _battle: Node
var _t := 0.0
var _step := 0
var _shots: Array[Image] = []
var _h0 := 0
var _hit_t := -1.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
		elif arg == "--horde":
			_horde_only = true
			_out = "res://docs/ginasio-vermilion-horda.png"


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
			# Placas carregando: a bobina do oeste alimenta a varredura de colunas.
			if _t < 1.5:
				return false
			_player.set("dev_god", true)
			_mech().call("force_wave", "cols", false)
			_next()
		3:
			_player.global_position = _center() + Vector2(40, 150)
			_freeze_boss(Vector2(200, -170))
			if _t < 0.7 + 0.5 * 2.0 + 0.8:
				return false
			_shot("carregando")
			_next()
		4:
			# Descarga: xadrez com o grupo do jogador descarregando; o jogador leva o choque.
			var mech := _mech()
			var spot: Vector2 = mech.call("plate_center", mech.call("plate_at", _center() + Vector2(-96, 96)))
			_player.global_position = spot
			var pi := int(mech.call("plate_at", spot))
			var n := int(mech.call("grid"))
			mech.call("force_wave", "checker", ((pi % n + pi / n) & 1) == 1)
			_player.set("dev_god", false)
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_freeze_boss(Vector2(190, -150))
			_h0 = int(mech.get("player_hits"))
			_hit_t = -1.0
			_next()
		5:
			# Até a placa do jogador descarregar; a foto sai 0,1 s depois (no meio dos raios).
			var mech := _mech()
			_freeze_boss(Vector2(190, -150))
			if _hit_t < 0.0:
				_player.global_position = mech.call("plate_center", mech.call("plate_at", _center() + Vector2(-96, 96)))
				if int(mech.get("player_hits")) > _h0 or _t > 6.0:
					_hit_t = _t
				return false
			if _t < _hit_t + 0.1:
				return false
			_shot("descarga")
			_player.set("dev_god", true)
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
			_player.global_position = center + Vector2(-120, 170)
			ace.global_position = center + Vector2(90, 60)
			ace.call("hurt", float(ace.get("max_hp")) * 0.55, "captura")
			_h0 = int(_mech().get("waves"))
			_next()
		8:
			# Até a primeira onda da fúria (o xadrez) começar.
			var mech := _mech()
			if int(mech.get("waves")) == _h0 and _t < 8.0:
				_player.global_position = _center() + Vector2(-120, 170)
				return false
			_next()
		9:
			_player.global_position = _center() + Vector2(-120, 170)
			if _t < 1.75:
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
		print("VERMILION_HORDE em %s" % path)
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
		img.save_png("%s/vermilion_%s.png" % [_frames_dir, tag])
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
	print("VERMILION_CAPTURE %d quadros em %s" % [_shots.size(), path])
