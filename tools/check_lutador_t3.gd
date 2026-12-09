extends SceneTree

## Os 5 golpes novos de Lutador (plano 2026-12-06-golpes-lutador, T3): Soco Mach, Combate Corpo a Corpo, Explosão Focal,
## Quebra-Telha e Soco Crescente, cada um com a evolução e sempre com a forma normal ao lado.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_lutador_t3.gd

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
	await _mach()
	await _close()
	await _focus()
	await _brick()
	await _punch()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("LUTADOR_T3_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	var combo: PackedInt32Array = _area.get("_combo")
	combo.fill(0)
	_area.set("_combo", combo)


func _stun_set(h: int, v: float) -> void:
	var st = _horde.get("stun")
	st[_i(h)] = v
	_horde.set("stun", st)


func _stun_of(h: int) -> float:
	return float((_horde.get("stun"))[_i(h)])


func _mach() -> void:
	_reset()
	var a := _put(Vector2(70, 0))
	_cast(_move("mach-punch", false))
	_check(_lost(a) == D and _vuln_of(a) == 1, "normal: acerta quem está no caminho e deixa 1: %s, %d" % [_lost(a), _vuln_of(a)])
	_check(_player.global_position.x > 100.0 and _player.global_position.x <= 140.5, "e avança: %s" % _player.global_position.x)
	_check(float(_player.get("_hurt_cd")) >= 0.24, "invulnerável no arranque: %s" % _player.get("_hurt_cd"))
	_reset()
	var f1 := _put(Vector2(25, 0))
	var f2 := _put(Vector2(95, 0))
	var f3 := _put(Vector2(148, 0))
	for f in [f1, f2, f3]:
		_stun_set(f, 0.3)
	_cast(_move("mach-punch", true))
	_check(_lost(f1) == D and _lost(f2) == 0.0, "evoluído: só o primeiro soco na hora: %s, %s" % [_lost(f1), _lost(f2)])
	await _wait_free(16)
	_check(_lost(f2) >= D and _lost(f3) >= D, "e os outros dois logo depois: %s, %s" % [_lost(f2), _lost(f3)])
	_check(_stun_of(f3) >= 0.4 and _stun_of(f1) < 0.2, "o último atordoa e os outros não: %s e %s" % [_stun_of(f3), _stun_of(f1)])
	_check(_player.global_position.x > 130.0, "andou o alcance inteiro: %s" % _player.global_position.x)


func _close() -> void:
	_reset()
	var base := float(_player.call("reduction_now"))
	var a := _put(Vector2(60, 0))
	_cast(_move("close-combat", false))
	_check(absf(base - float(_player.call("reduction_now")) - 0.3) < 0.001, "a defesa cai 0,3 enquanto dura: %s" % _player.call("reduction_now"))
	await _wait_free(100)
	var plain := _lost(a)
	_check(plain >= 700.0 and plain <= 1100.0 and _vuln_of(a) == 8, "normal: uns 8 socos e Vulnerável no teto: %s, %d" % [plain, _vuln_of(a)])
	await _wait_free(170)
	_check(is_equal_approx(float(_player.call("reduction_now")), base), "a defesa volta depois do tempo: %s" % _player.call("reduction_now"))
	_reset()
	a = _put(Vector2(60, 0))
	_cast(_move("close-combat", true))
	await _wait_free(100)
	_check(_lost(a) - plain >= 600.0, "evoluído: o Último Soco soma muito: %s contra %s" % [_lost(a), plain])
	_check(_vuln_of(a) == 0, "e consome o Vulnerável: %d" % _vuln_of(a))


func _focus() -> void:
	_reset()
	var a := _put(Vector2(110, 0))
	var b := _put(Vector2(110, 50))
	var c := _put(Vector2(110, 140))
	_cast(_move("focus-blast", false))
	await _wait_free(110)
	_check(_lost(a) >= D and _vuln_of(a) >= 3, "normal: acerta em cheio e deixa 3: %s, %d" % [_lost(a), _vuln_of(a)])
	_check(_lost(b) > 0.0 and _lost(c) == 0.0, "a explosão alcança quem está perto, não o longe: %s e %s" % [_lost(b), _lost(c)])
	_reset()
	a = _put(Vector2(110, 0))
	c = _put(Vector2(110, 140))
	_cast(_move("focus-blast", true))
	await _wait_free(150)
	_check(_lost(a) >= D and _lost(c) >= 35.0, "evoluído: as esferas de aura caçam o longe: %s e %s" % [_lost(a), _lost(c)])


func _brick() -> void:
	_reset()
	var a := _put(Vector2(50, 0))
	var z := _put(Vector2(55, 15))
	_combat.call("vuln_apply", a, 5)
	_cast(_move("brick-break", false, {"stunCrit": 0}))
	_check(absf(_lost(a) - 192.0) < 1.5 and _vuln_of(a) == 0, "consome 5 de Vulnerável: 100 × 1,6 × 1,2: %s, %d" % [_lost(a), _vuln_of(a)])
	_check(absf(_lost(z) - D) < 1.0 and _vuln_of(z) == 0, "sem Vulnerável: dano normal e nada deixado: %s, %d" % [_lost(z), _vuln_of(z)])
	_reset()
	var far := _put(Vector2(135, 0))
	_combat.call("vuln_apply", far, 4)
	_cast(_move("brick-break", true, {"stunCrit": 0}))
	await _wait_free(40)
	_check(_lost(far) >= 110.0 and _vuln_of(far) == 0, "evoluído: a onda alcança e consome: %s, %d" % [_lost(far), _vuln_of(far)])
	_reset()
	far = _put(Vector2(135, 0))
	_cast(_move("brick-break", false, {"stunCrit": 0}))
	await _wait_free(40)
	_check(_lost(far) == 0.0, "normal: a pancada não chega lá: %s" % _lost(far))


func _punch() -> void:
	_reset()
	var a := _put(Vector2(35, 0))
	var wide := _put(Vector2(70, 0))
	var m := _move("power-up-punch", false)
	for k in 5:
		_cast(m)
	_check(_lost(wide) == 0.0 and _lost(a) >= 500.0, "normal: 5 socos iguais, o amplo nunca pega o de longe: %s, %s" % [_lost(a), _lost(wide)])
	_reset()
	a = _put(Vector2(35, 0))
	wide = _put(Vector2(70, 0))
	m = _move("power-up-punch", true)
	for k in 4:
		_cast(m)
	var before := _lost(a)
	_check(_lost(wide) == 0.0, "evoluído: nos 4 primeiros, só o perto: %s" % _lost(wide))
	_cast(m)
	_check(_lost(a) - before >= 280.0 and _lost(a) - before <= 420.0, "o quinto é o Soco Poderoso (×3): %s" % (_lost(a) - before))
	_check(_lost(wide) > 0.0, "e o cone amplo pega o de longe: %s" % _lost(wide))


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
