extends SceneTree

## Os pares de Lutador (plano 2026-12-06-golpes-lutador, T4): P1 Agrupados (Onda de Vácuo + golpes de área), P2 Quebra-Telha em
## atordoado, P3 Soco Crescente alimenta os potenciadores, P4 Explosão Focal engole Esferas de Aura e P5 Combate Corpo a
## Corpo perde menos defesa com os potenciadores. Cada um com e sem o par.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_lutador_t4.gd

const BIG := 100000.0
const D := 100.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _shots: Node
var _moves: Dictionary
var _area: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _run() -> void:
	await _wait(5)
	_player = _scene.get_node("Charmander")
	_horde = _scene.get_node("Horda")
	_combat = root.get_node("Combat")
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _grouped()
	await _stunned()
	await _feed()
	await _absorb()
	await _rush()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("LUTADOR_T4_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	(_player.get("buffs") as RefCounted).call("clear")
	var combo: PackedInt32Array = _area.get("_combo")
	combo.fill(0)
	_area.set("_combo", combo)
	var feed: PackedInt32Array = _area.get("_feed")
	feed.fill(0)
	_area.set("_feed", feed)


func _stun_of(h: int) -> float:
	return float((_horde.get("stun"))[_i(h)])


func _buffs() -> RefCounted:
	return _player.get("buffs")


func _grouped() -> void:
	# O par: a Onda de Vácuo evoluída marca quem puxa; o golpe de área lê a marca.
	_reset()
	var a := _put(Vector2(100, 0))
	_check(not _combat.call("is_grouped", a), "ninguém começa agrupado")
	_cast(_move("vacuum-wave", true))
	await _wait_free(6)
	_check(_combat.call("is_grouped", a), "puxado pela Onda de Vácuo evoluída: agrupado")
	await _wait_free(110)
	_check(not _combat.call("is_grouped", a), "e some depois de 1,5 s")
	_reset()
	var b := _put(Vector2(100, 0))
	_cast(_move("vacuum-wave", false))
	_check(not _combat.call("is_grouped", b), "a Onda de Vácuo normal não agrupa")
	# O efeito: ×1,3 de quem lê (Quebra-Telha), só em quem está agrupado.
	_reset()
	var g := _put(Vector2(50, 10))
	var u := _put(Vector2(50, -10))
	_combat.call("group_mark", g, 1.5)
	_cast(_move("brick-break", false, {"stunCrit": 0}))
	_check(absf(_lost(g) - 130.0) < 1.5 and absf(_lost(u) - D) < 1.0, "agrupado leva ×1,3: %s contra %s" % [_lost(g), _lost(u)])
	for id in ["rolling-kick", "focus-blast"]:
		_check(float((_moves[id] as Dictionary).get("grouped", 0.0)) == 1.3, "%s lê o Agrupado" % id)
	_check(float((_moves["karate-chop"] as Dictionary).get("grouped", 0.0)) == 0.0, "o Caratê não lê")


func _stunned() -> void:
	var crit_mul := float(root.get_node("Balance").get("crit_mul"))
	_reset()
	var a := _put(Vector2(50, 0))
	_cast(_move("brick-break", false))
	_check(absf(_lost(a) - D * crit_mul) < 1.0 and _stun_of(a) == 0.0, "atordoado: crítico garantido e acorda: %s, %s" % [_lost(a), _stun_of(a)])
	_reset()
	a = _put(Vector2(50, 0))
	_cast(_move("brick-break", false, {"stunCrit": 0}))
	_check(absf(_lost(a) - D) < 1.0 and _stun_of(a) > 500.0, "sem o par: dano comum e segue atordoado: %s, %s" % [_lost(a), _stun_of(a)])
	_reset()
	a = _put(Vector2(50, 0))
	_cast(_move("karate-chop", false))
	_check(_stun_of(a) > 500.0, "outros golpes não acordam")


func _feed() -> void:
	var bag := _buffs()
	_reset()
	var a := _put(Vector2(35, 0))
	bag.call("cast", _moves["bulk-up"])
	bag.call("cast", _moves["bulk-up"])
	var t0 := float(bag.call("time_left", &"bulk-up"))
	_check(int(bag.call("stacks_of", &"bulk-up")) == 2, "começa com 2 acúmulos")
	var m := _move("power-up-punch", false)
	_cast(m)
	_cast(m)
	_check(int(bag.call("stacks_of", &"bulk-up")) == 2, "2 socos ainda não alimentam")
	_cast(m)
	_check(int(bag.call("stacks_of", &"bulk-up")) == 3, "o 3º soco que acerta dá +1 acúmulo: %d" % int(bag.call("stacks_of", &"bulk-up")))
	_check(float(bag.call("time_left", &"bulk-up")) > t0 + 0.9, "e +1 s de duração: %s contra %s" % [bag.call("time_left", &"bulk-up"), t0])
	for k in 9:
		_cast(m)
	_check(int(bag.call("stacks_of", &"bulk-up")) == 5, "no máximo o teto de 5: %d" % int(bag.call("stacks_of", &"bulk-up")))
	# Sem inimigo ao alcance, os socos no ar não alimentam.
	_reset()
	bag.call("cast", _moves["victory-dance"])
	for k in 6:
		_cast(m)
	_check(int(bag.call("stacks_of", &"victory-dance")) == 1, "socos no ar não alimentam: %d" % int(bag.call("stacks_of", &"victory-dance")))
	# Sem potenciador equipado, nada acontece (nem erro).
	_reset()
	a = _put(Vector2(35, 0))
	for k in 6:
		_cast(m)
	_check(not bag.call("active"), "sem potenciador, nada se cria")
	# Potenciador de outro tipo não conta.
	bag.call("cast", _moves["swords-dance"])
	for k in 6:
		_cast(m)
	_check(int(bag.call("stacks_of", &"swords-dance")) == 1, "potenciador de outro tipo não é alimentado")


func _absorb() -> void:
	_reset()
	var s := int(_area.call("_slot", _move("focus-blast", false)))
	var sphere := _move("aura-sphere", false)
	_area.call("_focus_ball", s, 0.0, D, Color.WHITE)
	await _wait_free(1)
	var ball := _ball()
	_check(ball >= 0 and is_equal_approx(float((_shots.get("dmg") as PackedFloat32Array)[ball]), D), "a bola começa com o dano do golpe")
	_shots.call("fire", sphere, Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	_shots.call("fire", sphere, Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(3)
	ball = _ball()
	var grown := float((_shots.get("dmg") as PackedFloat32Array)[ball])
	_check(absf(grown - D * 1.44) < 1.0, "2 esferas engolidas: ×1,2 por esfera: %s" % grown)
	await _wait_free(4)
	_check(int(_shots.get("count")) == 1, "as esferas somem: %d tiros" % int(_shots.get("count")))
	# Sem a Esfera, a bola fica como estava.
	_reset()
	_area.call("_focus_ball", s, 0.0, D, Color.WHITE)
	await _wait_free(4)
	_check(is_equal_approx(float((_shots.get("dmg") as PackedFloat32Array)[_ball()]), D), "sem esferas a bola não cresce")


func _ball() -> int:
	var slots: PackedInt32Array = _shots.get("move_slot")
	var focus := int((_shots.get("_slot_of") as Dictionary).get("focus-blast", -2))
	for i in int(_shots.get("count")):
		if slots[i] == focus:
			return i
	return -1


func _rush() -> void:
	var bag := _buffs()
	var cut_of := func(stacks_bulk: int, stacks_dance: int) -> float:
		_reset()
		for k in stacks_bulk:
			bag.call("cast", _moves["bulk-up"])
		for k in stacks_dance:
			bag.call("cast", _moves["victory-dance"])
		var before := float(_player.call("reduction_now"))
		_cast(_move("close-combat", false))
		var cut := before - float(_player.call("reduction_now"))
		_area.set("count", 0)
		_player.set("rush_t", 0.0)
		return cut
	_check(absf(float(cut_of.call(0, 0)) - 0.3) < 0.001, "sem potenciador: perde 0,3")
	_check(absf(float(cut_of.call(1, 1)) - 0.21) < 0.001, "2 acúmulos: perde 0,21")
	_check(absf(float(cut_of.call(4, 0)) - 0.12) < 0.001, "4 acúmulos: perde 0,12")
	_check(absf(float(cut_of.call(5, 2)) - 0.0) < 0.001, "7 acúmulos: não perde nada")


func _pos(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _wait(ticks: int) -> void:
	for k in ticks:
		await physics_frame
		if _player:
			_player.global_position = Vector2.ZERO


## Espera sem recolocar o jogador (os golpes que andam).
func _wait_free(ticks: int) -> void:
	for k in ticks:
		await physics_frame


func _move(id: String, evo := false, extra := {}) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	if evo:
		(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
	m["cat"] = ""
	m.merge(extra, true)
	return m


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.call("tick", 0.0)


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _vuln_of(h: int) -> int:
	return int(_combat.call("vuln_stacks", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)
