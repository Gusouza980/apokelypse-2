extends SceneTree

## Entradas e arena final da Torre Queimada (plano docs/plans/2026-12-24-johto.md, "J6 (entrada e arena)").
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_intro_burned.gd
## Para cada besta, duas vezes: a entrada inteira (todas as batidas, na ordem, no tempo do roteiro, com as outras duas marcadas) e
## a entrada pulada pela tecla. Durante a cena: jogo parado, nada fere, o jogador não sai do lugar, o painel da arena some. No fim:
## nada da cena sobra, o piso e o ar ficam no estado da besta, câmera, painel e tiros voltam, o ator dá lugar à besta de verdade e
## o jogador anda antes do primeiro golpe. Na luta: a fase final muda a arena em degraus e, com Raikou, o relâmpago é curto e raro.

const SITE := "burned_tower"
const BEATS: Array = [
	["flash0", "flash1", "flash2", "sound", "caps", "roar", "guests", "end"],
	["pulse0", "pulse1", "pulse2", "run", "lit", "rise", "roar", "guests", "end"],
	["stop", "mirror", "reflection", "here", "wind", "guests", "end"]]
const ENDS: Array[float] = [9.6, 11.0, 10.2]
const DROPS: Array[float] = [1.0, 0.0, 0.85]
const FALL: Array[float] = [1.0, 1.0, 0.0]

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _battle: Node
var _mech: Node
var _art: Node
var _intro: Node
var _step := 0
var _wait := 0
var _fail := ""
var _beast := 0
var _skip := false
var _frames := 0
var _hp := 0.0
var _at := Vector2.ZERO
var _first := -1
var _fury_seen := {}
var _flash_frames := 0
var _flash_max := 0.0
var _bolts := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _wait > 4000:
		_check(false, "preso neste passo")
	if _fail != "":
		return _finish()
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("threat", Regions.threat_of(SITE))
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_next()
		1:
			if _wait < 8:
				return false
			_boot()
			var others: Array[int] = [(_beast + 1) % 3, (_beast + 2) % 3]
			(_ev.get("marks_won") as Array).assign(others)
			_ev.set("seen", [_beast] as Array[int])
			_ev.set("phase", 3)
			_ev.call("_pick")
			_run.set("time", 599.5)
			_run.set("_mark_cursor", 599.5)
			_next()
		2: # a cena começa
			_battle = _run.get_node_or_null("Gym")
			if _battle == null or str(_battle.get("phase")) != "intro":
				_check(_wait < 600, "o final não começa")
				return false
			_intro = _battle.call("intro") as Node
			_mech = (_battle.get("arena") as Node).get("mechanic")
			_art = _mech.get("art")
			_check(_intro.get_script() == load("res://scripts/intro_burned.gd") and int(_intro.get("kind")) == _beast, "a entrada é a da besta %d" % _beast)
			_check(paused, "o jogo para durante a cena")
			_check(bool(_art.get("staged")), "a cena começa na chuva")
			_check(not (_mech.get_node("BurnedHud") as CanvasLayer).visible, "o painel da arena some na cena")
			_check(_arena().get_node_or_null("IntroNight") != null and _arena().get_node_or_null("IntroBeast") != null, "o palco está montado")
			_hp = float(_player.get("hp"))
			_at = _player.global_position
			_frames = 0
			_next()
		3: # a cena inteira, ou o pulo
			if str(_battle.get("phase")) == "intro":
				_frames += 1
				_check(int(_mech.get("what")) == 0 and is_equal_approx(float(_player.get("hp")), _hp), "nada fere durante a cena")
				_check(_player.global_position.distance_to(_at) < 0.5, "o jogador não sai do lugar")
				if _skip and _frames == 60:
					_key(KEY_SPACE, true)
				if _skip and _frames == 62:
					_key(KEY_SPACE, false)
				return false
			var beats: PackedStringArray = _intro.get("beats")
			if _skip:
				_check(_frames >= 60 and _frames < 70, "a tecla pula a cena: %d quadros" % _frames)
				_check(beats.size() > 0 and beats[beats.size() - 1] == "end" and beats.size() < (BEATS[_beast] as Array).size(), "o pulo corta as batidas: %s" % beats)
			else:
				_check(absf(float(_frames) / 60.0 - ENDS[_beast]) < 0.25, "a cena dura o roteiro: %.2f s" % (float(_frames) / 60.0))
				_check(Array(beats) == BEATS[_beast], "todas as batidas, na ordem: %s" % beats)
			_next()
		4: # limpeza
			if _wait < 4:
				return false
			_check(not paused, "o jogo volta a andar")
			for n in _arena().get_children():
				_check(not str(n.name).begins_with("Intro") or str(n.name) == "IntroBeast" or n.is_queued_for_deletion(), "sobrou %s" % n.name)
			_check(not bool(_art.get("staged")), "o ar e o piso assentam")
			_check(is_equal_approx(float(_art.get("drops")), DROPS[_beast]) and is_equal_approx(float(_art.get("fall")), FALL[_beast]), "o ar é o da besta: %s, %s" % [_art.get("drops"), _art.get("fall")])
			var mat: ShaderMaterial = _arena().call("floor_material")
			_check(is_equal_approx(float(mat.get_shader_parameter("fx")), 1.0) and float(mat.get_shader_parameter("fx_r")) > 3000.0, "o piso tem a marca da besta")
			_check(is_zero_approx(float(mat.get_shader_parameter("glow"))) and is_zero_approx(float(mat.get_shader_parameter("flash"))), "nada fica aceso")
			_check(int(mat.get_shader_parameter("kind")) == _beast, "o piso é o da besta")
			var cam := _player.get_node("Camera") as Camera2D
			_check(not cam.top_level and cam.position == Vector2.ZERO and cam.offset == Vector2.ZERO, "a câmera volta ao jogador")
			_check((_mech.get_node("BurnedHud") as CanvasLayer).visible, "o painel da arena volta")
			var shots := _scene.get_node_or_null("ShotSystem") as CanvasItem
			_check(shots == null or shots.visible, "os tiros voltam")
			_next()
		5: # a besta de verdade entra, e o jogador anda antes do primeiro golpe
			if str(_battle.get("phase")) != "fight":
				_check(_wait < 200, "a besta não entra")
				return false
			if _first < 0:
				_first = _wait
				_at = _player.global_position
				_key(KEY_D, true)
			_check(int(_mech.get("what")) == 0 or _wait - _first > 20, "golpe antes de o jogador ter o controle")
			if _wait - _first < 24:
				return false
			_key(KEY_D, false)
			_check(_arena().get_node_or_null("IntroBeast") == null, "o ator sai quando a besta nasce")
			_check(_player.global_position.x > _at.x + 20.0, "o jogador anda: %s" % (_player.global_position.x - _at.x))
			_check(int(_mech.get("what")) == 0, "ainda sem golpe")
			if _skip:
				_close()
				return false
			(_battle.get("brain") as Node).call("halt")
			(_battle.get("brain") as Node).set("_rest", 1.0e9)
			_arena().call("set_rage", true)
			_fury_seen.clear()
			_next()
		6: # a fase final muda a arena em degraus
			var mat: ShaderMaterial = _arena().call("floor_material")
			_fury_seen[float(mat.get_shader_parameter("fury"))] = true
			if _wait < 130:
				return false
			_check(_fury_seen.size() >= 5 and is_equal_approx(float(mat.get_shader_parameter("fury")), 1.0), "a fase final chega em degraus: %s" % [_fury_seen.keys()])
			_flash_frames = 0
			_flash_max = 0.0
			_art.set("_bolt_in", 0.05)
			_bolts = int(_art.get("bolts"))
			_next()
		7: # o relâmpago do Raikou: curto, e não volta logo
			var mat: ShaderMaterial = _arena().call("floor_material")
			var f := float(mat.get_shader_parameter("flash"))
			_flash_frames += 1 if f > 0.0 else 0
			_flash_max = maxf(_flash_max, f)
			if _wait < 280:
				return false
			if _beast == 0:
				_check(int(_art.get("bolts")) - _bolts == 1, "um relâmpago só em 4,6 s: %d" % (int(_art.get("bolts")) - _bolts))
				_check(_flash_frames > 10 and _flash_frames <= 24, "o clarão dura menos de 0,4 s: %d quadros" % _flash_frames)
			else:
				_check(int(_art.get("bolts")) == _bolts and _flash_frames == 0, "só o Raikou relampeja")
			_close()
	return false


func _close() -> void:
	paused = false
	_run = null
	_scene.free()
	_first = -1
	print("besta %d, %s: ok (%d quadros de cena)" % [243 + _beast, "pulo" if _skip else "inteira", _frames])
	if _skip:
		_beast += 1
	_skip = not _skip
	if _beast >= 3:
		_step = 99
		_fail = ""
		_done()
		return
	_step = 0
	_wait = 0


func _done() -> void:
	print("check_intro_burned: OK")
	quit(0)


func _arena() -> Node:
	return _battle.get("arena") as Node


func _boot() -> void:
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var weapons := _player.get_node_or_null("Combat")
	if weapons != null:
		weapons.process_mode = Node.PROCESS_MODE_DISABLED
	for n in _scene.find_children("*", "", true, false):
		if n.get_script() == load("res://scripts/easy_phase.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_ev = _run.get_node("Event")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	(get_first_node_in_group("horde") as Node).call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, what: String) -> void:
	if not ok and _fail == "":
		_fail = "besta %d%s, passo %d (%d): %s" % [243 + _beast, " (pulo)" if _skip else "", _step, _wait, what]


func _finish() -> bool:
	printerr("check_intro_burned: FALHOU ", _fail)
	quit(1)
	return true
