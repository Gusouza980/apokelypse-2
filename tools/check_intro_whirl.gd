extends SceneTree

## Entrada e arena final das Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, "J14 (entrada e arena)").
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_intro_whirl.gd
## Duas vezes: a entrada inteira (todas as batidas, na ordem, no tempo do roteiro, com duas penas apanhadas) e a entrada pulada pela
## tecla. Durante a cena: jogo parado, nada fere, o jogador não sai do lugar, o painel da arena some e os sombreadores de perigo aquecem
## em outro nó; os redemoinhos giram ao contrário e o escuro nunca passa do teto. No fim: nada da cena sobra, o piso e o ar ficam no
## estado da luta, câmera, painel e tiros voltam, o ator dá lugar ao Lugia de verdade e o jogador anda antes do primeiro golpe. Na
## luta: a fase final muda a arena em degraus e volta; a pena que cai na água acende a gravada.

const SITE := "whirl_islands"
const BEATS: Array = ["hush", "song", "dark", "turn", "reverse", "plume", "shadow", "drop", "land", "wingbeat", "name", "back", "end"]
const END := 12.1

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
var _skip := false
var _frames := 0
var _hp := 0.0
var _at := Vector2.ZERO
var _first := -1
var _fury_seen := {}
var _turn_min := 0.0
var _turn_last := 0.0
var _back := false
var _dark_max := 0.0
var _lit_min := 1.0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _mat() -> ShaderMaterial:
	return _arena().call("floor_material")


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
			(load("res://scripts/whirl_tide.gd").get("feathers") as Array).assign([0, 2])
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
			_check(_intro.get_script() == load("res://scripts/intro_whirl.gd"), "a entrada é a do Lugia")
			_check(paused, "o jogo para durante a cena")
			_check(bool(_art.get("staged")), "o palco é o da entrada")
			_check(not (_mech.get_node("WhirlHud") as CanvasLayer).visible, "o painel da arena some na cena")
			_check(_mech.get("_warm") != null and (_intro as CanvasItem).is_visible_in_tree(), "os sombreadores de perigo aquecem num nó à vista")
			for n in ["IntroNight", "IntroLugia", "IntroWings", "IntroGlow", "IntroFx"]:
				_check(_arena().get_node_or_null(n) != null, "falta %s no palco" % n)
			_hp = float(_player.get("hp"))
			_at = _player.global_position
			_frames = 0
			_turn_last = float(_mat().get_shader_parameter("wl_turn"))
			_turn_min = 0.0
			_back = false
			_dark_max = 0.0
			_lit_min = 1.0
			_next()
		3: # a cena inteira, ou o pulo
			if str(_battle.get("phase")) == "intro":
				_frames += 1
				_check(int(_mech.get("what")) == 0 and is_equal_approx(float(_player.get("hp")), _hp), "nada fere durante a cena")
				_check(_player.global_position.distance_to(_at) < 0.5, "o jogador não sai do lugar")
				var turn := float(_mat().get_shader_parameter("wl_turn"))
				_turn_min = minf(_turn_min, turn - _turn_last)
				_back = _back or turn < _turn_last - 0.01
				_turn_last = turn
				var night := _arena().get_node_or_null("IntroNight") as CanvasItem
				if night != null:
					_dark_max = maxf(_dark_max, float((night.material as ShaderMaterial).get_shader_parameter("dark")))
				_lit_min = minf(_lit_min, float(_mat().get_shader_parameter("lamps")))
				if _skip and _frames == 60:
					_key(KEY_SPACE, true)
				if _skip and _frames == 62:
					_key(KEY_SPACE, false)
				return false
			var beats: PackedStringArray = _intro.get("beats")
			if _skip:
				_check(_frames >= 60 and _frames < 70, "a tecla pula a cena: %d quadros" % _frames)
				_check(beats.size() > 0 and beats[beats.size() - 1] == "end" and beats.size() < BEATS.size(), "o pulo corta as batidas: %s" % beats)
			else:
				_check(absf(float(_frames) / 60.0 - END) < 0.25, "a cena dura o roteiro: %.2f s" % (float(_frames) / 60.0))
				_check(Array(beats) == BEATS, "todas as batidas, na ordem: %s" % beats)
				_check(_back, "os redemoinhos giram ao contrário")
				_check(_dark_max > 0.5 and _dark_max < 0.9, "o fundo fecha, com teto: %.2f" % _dark_max)
				_check(_lit_min < 0.01, "as medusas apagam: %.2f" % _lit_min)
			_next()
		4: # limpeza
			if _wait < 4:
				return false
			_check(not paused, "o jogo volta a andar")
			for n in _arena().get_children():
				_check(not str(n.name).begins_with("Intro") or str(n.name) == "IntroLugia" or n.is_queued_for_deletion(), "sobrou %s" % n.name)
			_check(not bool(_art.get("staged")), "o ar e o piso assentam")
			_check(is_equal_approx(float(_art.get("lift")), 1.0) and is_equal_approx(float(_art.get("jellies")), 1.0), "as bolhas sobem e as medusas acendem")
			var mat := _mat()
			_check(is_equal_approx(float(mat.get_shader_parameter("light")), 1.0) and is_equal_approx(float(mat.get_shader_parameter("lamps")), 1.0), "a luz volta")
			_check(is_zero_approx(float(mat.get_shader_parameter("bulge"))) and (mat.get_shader_parameter("song") as Vector4).w == 0.0, "nada da cena fica no piso")
			var plume: Vector3 = mat.get_shader_parameter("plume")
			_check(plume.x > 0.3 and plume.y == 0.0 and plume.z > 0.3 and plume.x < 0.5, "as penas apanhadas ficam acesas em pontilhado: %s" % plume)
			var spots: PackedVector4Array = mat.get_shader_parameter("wl_spot")
			_check(spots[0].w == 1.0 and spots[3].w == 1.0, "os redemoinhos giram")
			var cam := _player.get_node("Camera") as Camera2D
			_check(not cam.top_level and cam.position == Vector2.ZERO and cam.offset == Vector2.ZERO, "a câmera volta ao jogador")
			_check((_mech.get_node("WhirlHud") as CanvasLayer).visible, "o painel da arena volta")
			var shots := _scene.get_node_or_null("ShotSystem") as CanvasItem
			_check(shots == null or shots.visible, "os tiros voltam")
			_turn_last = float(mat.get_shader_parameter("wl_turn"))
			_next()
		5: # o Lugia de verdade entra, e o jogador anda antes do primeiro golpe
			if str(_battle.get("phase")) != "fight":
				_check(_wait < 200, "o Lugia não entra")
				return false
			if _first < 0:
				_first = _wait
				_at = _player.global_position
				_key(KEY_D, true)
			_check(int(_mech.get("what")) == 0 or _wait - _first > 20, "golpe antes de o jogador ter o controle")
			if _wait - _first < 24:
				return false
			_key(KEY_D, false)
			_check(_arena().get_node_or_null("IntroLugia") == null, "o ator sai quando o Lugia nasce")
			_check(_player.global_position.x > _at.x + 20.0, "o jogador anda: %s" % (_player.global_position.x - _at.x))
			_check(int(_mech.get("what")) == 0, "ainda sem golpe")
			_check(float(_mat().get_shader_parameter("wl_turn")) > _turn_last, "os redemoinhos voltam ao sentido da luta")
			if _skip:
				_close()
				return false
			(_battle.get("brain") as Node).call("halt")
			(_battle.get("brain") as Node).set("_rest", 1.0e9)
			_arena().call("set_rage", true)
			_fury_seen.clear()
			_next()
		6: # a fase final muda a arena em degraus
			var mat := _mat()
			_fury_seen[float(mat.get_shader_parameter("fury"))] = true
			if _wait < 130:
				return false
			_check(_fury_seen.size() >= 5 and is_equal_approx(float(mat.get_shader_parameter("fury")), 1.0), "a fase final chega em degraus: %s" % [_fury_seen.keys()])
			_check(is_zero_approx(float(mat.get_shader_parameter("light"))) and is_zero_approx(float(mat.get_shader_parameter("lamps"))), "na fase final a luz de cima e as medusas apagam")
			_mech.set("feather", 1)
			_mech.set("feather_at", 0)
			_next()
		7: # a pena na água acende a gravada; parar a luta desfaz a fase final
			if _wait < 12:
				return false
			var plume: Vector3 = _mat().get_shader_parameter("plume")
			_check(plume.y >= 0.6 and plume.x < 0.5, "a pena que caiu na água pulsa no leito: %s" % plume)
			_mech.set("feather", -1)
			_arena().call("stop")
			_next()
		8:
			if _wait < 130:
				return false
			_check(is_zero_approx(float(_mat().get_shader_parameter("fury"))), "a arena volta ao parar")
			_close()
	return false


func _close() -> void:
	paused = false
	_run = null
	_scene.free()
	_first = -1
	print("%s: ok (%d quadros de cena)" % ["pulo" if _skip else "inteira", _frames])
	if _skip:
		_step = 99
		_fail = ""
		_done()
		return
	_skip = true
	_step = 0
	_wait = 0


func _done() -> void:
	print("check_intro_whirl: OK")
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
		_fail = "%spasso %d (%d): %s" % ["(pulo) " if _skip else "", _step, _wait, what]


func _finish() -> bool:
	printerr("check_intro_whirl: FALHOU ", _fail)
	quit(1)
	return true
