extends SceneTree

## Entrada do Ho-Oh e Terraço das Sete Cores (plano docs/plans/2026-12-24-johto.md, "J13 (entrada e arena)").
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_intro_bell.gd
## Três rodadas: a entrada inteira com dois Grandes Sinos acordados, a entrada pulada pela tecla, e a inteira sem nenhum acordado.
## Durante a cena: jogo parado, nada fere, o jogador não sai do lugar, o painel dos sinos some, a pedra começa sem cor e ganha os sete
## anéis um a um, só os Grandes Sinos acordados respondem. No fim: nada da cena sobra, o piso assenta (cor inteira, nada aceso), câmera,
## painel e tiros voltam, o ator dá lugar ao Ho-Oh de verdade e o jogador anda antes do primeiro golpe. Na luta: a fase final chega e
## recua em degraus, e o piso do Caminho do Arco-Íris recebe a mesma faixa que a regra usa.

const SITE := "bell_tower"
const BEATS: Array[String] = ["bells", "north", "great", "bird", "beasts", "wing", "descend", "bloom", "land", "end"]
const END := 12.2
const ROUNDS: Array[Array] = [[2, false], [3, true], [0, false]] ## Grandes Sinos acordados, pula

var _scene: Node
var _run: Node
var _player: Node2D
var _battle: Node
var _mech: Node
var _art: Node
var _intro: Node
var _step := 0
var _wait := 0
var _fail := ""
var _round := 0
var _frames := 0
var _hp := 0.0
var _at := Vector2.ZERO
var _first := -1
var _calm_seen := {}
var _fury_seen := {}
var _lit_max := 0.0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _woken() -> int:
	return int(ROUNDS[_round][0])


func _skip() -> bool:
	return bool(ROUNDS[_round][1])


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
			(load("res://scripts/bell_song.gd") as GDScript).set("woken", _woken())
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
			_check(_intro.get_script() == load("res://scripts/intro_bell.gd"), "a entrada é a do Ho-Oh, não o cartão")
			_check(paused, "o jogo para durante a cena")
			_check(bool(_art.get("staged")), "a cena começa com a pedra sem cor")
			_check(int(_art.get("greats")) == _woken(), "a arena sabe quantos Grandes Sinos acordaram: %s" % _art.get("greats"))
			_check(is_equal_approx(float(_mat().get_shader_parameter("calm")), 1.0), "calm começa em 1")
			_check(not (_mech.get_node("BellHud") as CanvasLayer).visible, "o painel dos sinos some na cena")
			_check(_arena().get_node_or_null("IntroSky") != null and _arena().get_node_or_null("IntroBird") != null, "o palco está montado")
			_hp = float(_player.get("hp"))
			_at = _player.global_position
			_frames = 0
			_calm_seen.clear()
			_lit_max = 0.0
			_next()
		3: # a cena inteira, ou o pulo
			if str(_battle.get("phase")) == "intro":
				_frames += 1
				_calm_seen[snappedf(float(_mat().get_shader_parameter("calm")), 0.001)] = true
				_lit_max = maxf(_lit_max, float(_mat().get_shader_parameter("lit")))
				_check(int(_mech.get("what")) == 0 and is_equal_approx(float(_player.get("hp")), _hp), "nada fere durante a cena")
				_check(_player.global_position.distance_to(_at) < 0.5, "o jogador não sai do lugar")
				_check(is_zero_approx(float(_mat().get_shader_parameter("fury"))), "a cena não usa a fase final")
				if _skip() and _frames == 60:
					_key(KEY_SPACE, true)
				if _skip() and _frames == 62:
					_key(KEY_SPACE, false)
				return false
			var beats: PackedStringArray = _intro.get("beats")
			if _skip():
				_check(_frames >= 60 and _frames < 70, "a tecla pula a cena: %d quadros" % _frames)
				_check(beats.size() > 0 and beats[beats.size() - 1] == "end" and beats.size() < BEATS.size(), "o pulo corta as batidas: %s" % beats)
			else:
				_check(absf(float(_frames) / 60.0 - END) < 0.25, "a cena dura o roteiro: %.2f s" % (float(_frames) / 60.0))
				_check(Array(beats) == Array(BEATS), "todas as batidas, na ordem: %s" % beats)
				_check(_calm_seen.size() == 8, "o arco-íris nasce anel por anel (8 estados de calm): %s" % [_calm_seen.keys()])
				_check(is_equal_approx(_lit_max, 7.0), "os sete filetes acendem: %s" % _lit_max)
				_check(int(_intro.get("tolls")) == _woken(), "só os Grandes Sinos acordados respondem: %s de %d" % [_intro.get("tolls"), _woken()])
			_next()
		4: # limpeza
			if _wait < 4:
				return false
			_check(not paused, "o jogo volta a andar")
			for n in _arena().get_children():
				_check(not str(n.name).begins_with("Intro") or str(n.name) == "IntroBird" or n.is_queued_for_deletion(), "sobrou %s" % n.name)
			_check(not bool(_art.get("staged")) and not bool(_art.get("medal_lit")), "o lugar assenta")
			_check(is_zero_approx(float(_mat().get_shader_parameter("calm"))), "o piso fica com as sete cores")
			_check(is_zero_approx(float(_mat().get_shader_parameter("lit"))) and is_zero_approx(float(_mat().get_shader_parameter("fury"))), "nada fica aceso")
			_check((_art as Node).process_mode == Node.PROCESS_MODE_INHERIT, "o desenho da arena volta a parar com o jogo")
			var cam := _player.get_node("Camera") as Camera2D
			_check(not cam.top_level and cam.position == Vector2.ZERO and cam.offset == Vector2.ZERO, "a câmera volta ao jogador")
			_check((_mech.get_node("BellHud") as CanvasLayer).visible, "o painel dos sinos volta")
			var shots := _scene.get_node_or_null("ShotSystem") as CanvasItem
			_check(shots == null or shots.visible, "os tiros voltam")
			_next()
		5: # o Ho-Oh de verdade entra, e o jogador anda antes do primeiro golpe
			if str(_battle.get("phase")) != "fight":
				_check(_wait < 200, "o Ho-Oh não entra")
				return false
			if _first < 0:
				_first = _wait
				_at = _player.global_position
				_key(KEY_D, true)
			_check(int(_mech.get("what")) == 0 or _wait - _first > 20, "golpe antes de o jogador ter o controle")
			if _wait - _first < 24:
				return false
			_key(KEY_D, false)
			_check(_arena().get_node_or_null("IntroBird") == null, "o ator sai quando o Ho-Oh nasce")
			_check(_player.global_position.x > _at.x + 20.0, "o jogador anda: %s" % (_player.global_position.x - _at.x))
			_check(int(_mech.get("what")) == 0, "ainda sem golpe")
			if _skip():
				_close()
				return false
			(_battle.get("brain") as Node).call("halt")
			(_battle.get("brain") as Node).set("_rest", 1.0e9)
			_arena().call("set_rage", true)
			_fury_seen.clear()
			_next()
		6: # a fase final muda a arena em degraus
			_fury_seen[snappedf(float(_mat().get_shader_parameter("fury")), 0.001)] = true
			if _wait < 130:
				return false
			_check(_fury_seen.size() >= 7 and is_equal_approx(float(_mat().get_shader_parameter("fury")), 1.0), "a fase final chega em degraus: %s" % [_fury_seen.keys()])
			_check(is_equal_approx(float(_mat().get_shader_parameter("lit")), 7.0), "os filetes acendem com ela")
			_check(is_equal_approx(float(_mat().get_shader_parameter("rage")), 1.0), "o contrato `rage` segue valendo")
			# O piso do Caminho recebe a mesma faixa da regra.
			_mech.set("road_a", 0.7)
			_mech.set("road_k", 0.5)
			_next()
		7:
			if _wait < 3:
				return false
			var road: Vector4 = _mat().get_shader_parameter("road")
			_check(is_equal_approx(road.x, 0.7) and is_equal_approx(road.z, 0.5) and is_equal_approx(road.y, float(_mech.get("width")) * 0.5) and is_equal_approx(road.w, 65.0), "o piso lê a faixa da regra: %s" % road)
			_mech.set("road_k", 0.0)
			_mech.call("stop") # vitória ou derrota: a fase final recua
			_next()
		8:
			if _wait < 130:
				return false
			_check(is_zero_approx(float(_mat().get_shader_parameter("fury"))) and is_zero_approx(float(_mat().get_shader_parameter("lit"))), "a fase final recua no fim da luta")
			_close()
	return false


func _close() -> void:
	paused = false
	_run = null
	_scene.free()
	_first = -1
	print("rodada %d (acordados %d, %s): ok, %d quadros de cena" % [_round, _woken(), "pulo" if _skip() else "inteira", _frames])
	_round += 1
	if _round >= ROUNDS.size():
		_step = 99
		print("check_intro_bell: OK")
		quit(0)
		return
	_step = 0
	_wait = 0


func _arena() -> Node:
	return _battle.get("arena") as Node


func _mat() -> ShaderMaterial:
	return _arena().call("floor_material")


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
		_fail = "rodada %d, passo %d (%d): %s" % [_round, _step, _wait, what]


func _finish() -> bool:
	printerr("check_intro_bell: FALHOU ", _fail)
	quit(1)
	return true
