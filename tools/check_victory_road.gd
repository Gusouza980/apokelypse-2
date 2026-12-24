extends SceneTree

## Estrada Vitória, a subida (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S4). A luta é do check_victory_boss.gd.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_victory_road.gd
## Confere: sem chefes de marco; a parede trincada quebra empurrando; as portas abrem aos 200 s; entrar tranca, limpa a horda e
## chama os guardiões um a um; vencer dá a vantagem (e a da outra porta, com o eco); passar soterra e troca o elenco; o
## desabamento sobe, fere na poeira, mata a horda, arrasta quem fica e acaba; o segundo portão; `stop` limpa tudo.

const SITE := "victory_road"
const Gen := preload("res://scripts/world_gen.gd")

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _step := 0
var _wait := 0
var _fail := ""
var _hp0 := 0.0
var _atk0 := 0.0
var _dust0 := 0.0
var _guards := 0
var _last: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 2400:
		_check(false, "preso: sala %d, guardiões %d, corpo %s, estado %s, pos %s" % [int(_ev.get("duel")), _guards, _ev.get("body"), _run.get("state"), _player.global_position / 32.0])
	if _fail != "":
		return _finish()
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) in ["levelup", "item"]:
		_calm()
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
			if _wait < 5:
				return false
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_run.set("state", "playing")
			_run.set("xp_next", 1000000000)
			for other in ["Elite", "Rift"]:
				var n := _run.get_node_or_null(other)
				if n != null:
					n.process_mode = Node.PROCESS_MODE_DISABLED
			_ev = _run.get_node("Event")
			_check((_ev.get("doors") as Array).size() == 4, "4 portas")
			_time(100.0)
			_put(Vector2(0.0, -30.0 * 32.0 + 40.0))
			_key(true)
			_next()
		2: # parede trincada, empurrando de verdade
			if not bool(_ev.get("secret")):
				_check(_wait < 400, "a parede não quebrou: %s" % _player.global_position)
				return false
			_key(false)
			_check(_wait > 60, "quebrou rápido demais: %d" % _wait)
			_check((_run.get("_mark_done") as Dictionary).size() == 4, "marcos saem")
			_check(is_equal_approx(SiteTheme.current().horde_k, 0.9), "horda do primeiro salão")
			_put(Vector2(-20.5, -26.0) * 32.0)
			_time(199.5)
			_next()
		3:
			if int((_ev.get("gate_open") as PackedByteArray)[0]) == 0:
				return false
			_check(VictoryLayout.south[0] == 1 and VictoryLayout.south[1] == 1, "as duas portas abrem")
			_hp0 = float(_player.get("max_hp"))
			_atk0 = float(_player.get("atk_mul"))
			_put(VictoryLayout.room_px(0) + Vector2(0, 90))
			for p in _scene.find_children("*", "Node2D", true, false):
				if p.get_script() == load("res://scripts/trap.gd") or p.get_script() == load("res://scripts/altar.gd"):
					_check(not VictoryLayout.in_gate(floori((p as Node2D).global_position.y / 32.0)), "peça do mapa dentro da sala: %s" % p.global_position)
			_guards = 0
			_next()
		4: # duelo: 2 guardiões, um por vez
			return _duel(2, 0)
		5:
			_check(is_equal_approx(float(_player.get("max_hp")), _hp0 * 1.15), "vida +15%%: %s de %s" % [_player.get("max_hp"), _hp0])
			_check(is_equal_approx(float(_player.get("atk_mul")), _atk0 * 1.1), "o eco dá o dano da outra porta")
			_check(VictoryLayout.north[0] == 1 and VictoryLayout.south[0] == 0, "abre só ao norte")
			_put(Vector2(-20.0, -57.0) * 32.0)
			_next()
		6:
			if _wait < 3:
				return false
			_check(VictoryLayout.hall == 1 and VictoryLayout.tile(0, 0) == Gen.WALL, "primeiro salão soterrado")
			_check(get_first_node_in_group("gym_fight") == null, "a horda volta")
			_check(not _solid(_player.global_position), "o jogador não ficou na rocha")
			var cast: Variant = _scene.get_node("Horda").get("run_cast")
			if cast != null:
				var hot := 0
				for sid in cast.defs.size():
					hot += int(cast.species_weight[sid] > 1.0)
				_check(hot > 0, "Fogo e Terra pesam mais")
			_put(Vector2(0.5, -80.0) * 32.0)
			_time(379.0)
			_ev.set("_hall_t", 60.0)
			_player.set("dev_god", false)
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_next()
		7:
			if is_inf(float(_ev.get("dust_y"))):
				_check(_wait < 400, "o desabamento não começou")
				return false
			_dust0 = float(_ev.get("dust_y"))
			_next()
		8: # parado: a poeira passa por cima e fere, depois arrasta
			if _wait == 60:
				var speed := _dust0 - float(_ev.get("dust_y"))
				_check(absf(speed - 90.0) < 4.0, "a poeira anda a 90 px/s: %s" % speed)
			if int(_ev.get("swept")) == 0:
				_check(_wait < 1100, "não arrastou")
				return false
			_check(int(_ev.get("dust_ticks")) >= 2, "a poeira feriu: %s" % _ev.get("dust_ticks"))
			_next()
		9:
			if int((_ev.get("fallen") as PackedByteArray)[1]) == 0:
				_check(_wait < 1500, "o desabamento não acabou")
				return false
			_check(is_inf(float(_ev.get("dust_y"))) and not _solid(_player.global_position), "fim da poeira, jogador em chão livre")
			_check(VictoryLayout.buried <= -100, "o sul do salão ficou soterrado: %d" % VictoryLayout.buried)
			_check(not bool(_player.get("down")) and int(_ev.get("swept")) == 1, "arrastado uma vez")
			_player.set("dev_god", true)
			_time(maxf(400.0, float(_run.get("time"))))
			_next()
		10:
			if int((_ev.get("gate_open") as PackedByteArray)[1]) == 0:
				return false
			_put(VictoryLayout.room_px(VictoryLayout.RIGHT_2) + Vector2(0, 90))
			_guards = 0
			_last = null
			_next()
		11:
			return _duel(3, 3)
		12:
			_check((_ev.get("perks") as Array) == ["hp", "atk", "spd"], "vantagens: %s" % [_ev.get("perks")])
			_put(Vector2(20.0, -143.0) * 32.0)
			_next()
		13:
			if _wait < 3:
				return false
			_check(VictoryLayout.hall == 2 and is_equal_approx(SiteTheme.current().horde_k, 1.2), "terceiro salão, mais denso")
			_ev.call("stop")
			_next()
		14:
			if _wait < 3:
				return false
			_check(get_nodes_in_group("gym_fight").is_empty() and _scene.find_children("*", "VictoryDoor", true, false).is_empty(), "stop limpa")
			_check(is_equal_approx(float(_player.get("gate_spd")), 1.1), "a vantagem fica")
			return _finish()
	return false


func _duel(n: int, room: int) -> bool:
	if _wait == 5:
		_check(int(_ev.get("duel")) == room and VictoryLayout.south[room] == 0, "a sala tranca")
		_check(int(_scene.get_node("Horda").get("count")) == 0, "a horda sai")
	if int(_ev.get("duel")) < 0 and _wait > 5:
		_check(_guards == n, "guardiões: %d de %d" % [_guards, n])
		_next()
		return false
	var b: Variant = _ev.get("body")
	if is_instance_valid(b) and b != null and b != _last:
		_last = b
		_guards += 1
		_check(get_nodes_in_group("gym_member").size() == 1, "um por vez")
		_hold = _wait
	if _last != null and is_instance_valid(_last) and _wait == _hold + 240: # o cérebro age por 4 s antes de cair
		_check(VictoryLayout.room_at((_last as Node2D).global_position) == room, "o guardião não sai da sala")
		(_last as Node2D).set("hp", 1.0)
		_last.call("hurt", 5.0, "check")
	return false


var _hold := 0


func _calm() -> void:
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	_run.set("pending_levels", 0)
	var ui := _scene.get_node_or_null("LevelUI")
	if ui != null and ui.has_method("close_cards"):
		ui.call("close_cards")
	if str(_run.get("state")) == "levelup":
		_run.call("finish_card")
	for n in _scene.get_children():
		if n.has_method("is_open") and n.has_method("cancel") and bool(n.call("is_open")):
			n.set("_opened_ms", 0)
			n.call("cancel")
	paused = false


func _solid(p: Vector2) -> bool:
	return Gen.terrain(floori(p.x / 32.0), floori(p.y / 32.0)) == Gen.WALL


func _put(at: Vector2) -> void:
	_player.global_position = at
	_player.set("velocity", Vector2.ZERO)
	call_group("clearing_map", "warp_to", at)


func _time(t: float) -> void:
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _key(on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.keycode = KEY_W
	e.pressed = on
	Input.parse_input_event(e)


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_victory_road: OK")
	else:
		push_error("passo %d: %s" % [_step, _fail])
	quit(0 if _fail == "" else 1)
	return true
