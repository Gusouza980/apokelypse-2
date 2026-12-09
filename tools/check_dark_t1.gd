extends SceneTree

## Anticura e Medo do Sombrio (plano 2026-12-07-golpes-sombrio, T1; web: type-status.js healCut): todo golpe de Sombrio que não é buff soma 1 de Anticura
## (teto 8, 5 s, Sombrio recebe metade); com 6 acúmulos o inimigo foge por 1,5 s sem ferir, a Anticura cai para 2 e há 4 s de carência; chefes só ficam 35% mais lentos.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dark_t1.gd

const BIG := 100000.0
const D := 100.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary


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
	_player.set("crit_chance", 0.0)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	await _apply()
	await _cap_time()
	await _half()
	await _fear()
	await _flee()
	await _swap()
	await _nodes()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DARK_T1_OK")
		quit()
	_done = true


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "dark-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _cur(h: int) -> int:
	return int((_horde.get("curse") as PackedInt32Array)[_i(h)])


func _cleft(h: int) -> float:
	return float((_horde.get("curse_left") as PackedFloat64Array)[_i(h)])


func _fl(h: int) -> float:
	return float((_horde.get("fear_left") as PackedFloat64Array)[_i(h)])


func _fc(h: int) -> float:
	return float((_horde.get("fear_cool") as PackedFloat64Array)[_i(h)])


## Só golpe de Sombrio que não é buff aplica Anticura, 1 por acerto (campo `curse`).
func _apply() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	var bite := _profile("bite", {})
	var ember := _profile("ember", {})
	var buff := _profile("nasty-plot", {})
	_combat.call("strike", h, 1.0, "teste", ember)
	_combat.call("strike", h, 1.0, "teste", buff)
	_check(_cur(h) == 0, "golpe de outro tipo e buff de Sombrio não aplicam (%s)" % _cur(h))
	_combat.call("strike", h, 1.0, "teste", bite)
	_check(_cur(h) == 1, "um golpe de Sombrio soma 1 (%s)" % _cur(h))
	var two := _profile("bite", {"curse": 2})
	_combat.call("strike", h, 1.0, "teste", two)
	_check(_cur(h) == 3, "`curse` 2 soma 2 (%s)" % _cur(h))
	_check(absf(_cleft(h) - 5.0) < 0.01, "dura 5 s (%s)" % _cleft(h))
	await _wait(1)


## Teto 8 (o Medo derruba para 2, então o teto só aparece na carência); renova e some em 5 s.
func _cap_time() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("curse_apply", h, 3)
	await _wait(120)
	_check(_cur(h) == 3 and _cleft(h) < 3.2 and _cleft(h) > 2.8, "2 s depois ainda tem (%s, %s s)" % [_cur(h), _cleft(h)])
	_combat.call("curse_apply", h, 1)
	_check(absf(_cleft(h) - 5.0) < 0.01, "um acerto novo renova para 5 s (%s)" % _cleft(h))
	await _wait(330)
	_check(_cur(h) == 0, "depois de 5 s some (%s)" % _cur(h))
	_clear()
	var c := _put(Vector2(400, 0))
	_horde.call("fear_add", _i(c), 0.5) # põe 4,5 s de carência: o teto agora aparece
	_combat.call("curse_apply", c, 20)
	_check(_cur(c) == 8, "teto de 8 acúmulos (%s)" % _cur(c))


## Sombrio recebe metade (ceil): 3 viram 2; 1 continua 1.
func _half() -> void:
	_clear()
	var dark := _put(Vector2(400, 0))
	var flags: PackedInt32Array = _horde.get("flags")
	flags[_i(dark)] |= int(_horde.FLAG_DARK)
	_horde.set("flags", flags)
	_combat.call("curse_apply", dark, 3)
	_check(_cur(dark) == 2, "Sombrio recebe metade de 3 = 2 (%s)" % _cur(dark))
	_combat.call("curse_apply", dark, 1)
	_check(_cur(dark) == 3, "com 1 continua 1 (%s)" % _cur(dark))
	var other := _put(Vector2(450, 0))
	_combat.call("curse_apply", other, 3)
	_check(_cur(other) == 3, "outro tipo recebe os 3 (%s)" % _cur(other))
	_check(absf(float(_horde.call("heal_mul", _i(other))) - 0.7) < 0.0001, "a cura do inimigo cai a 70%% com 3 acúmulos (%s)" % _horde.call("heal_mul", _i(other)))


## Medo: 6 acúmulos assustam 1,5 s, a Anticura cai para 2, carência de 4 s (o mesmo inimigo não se assusta de novo), `fear` direto.
func _fear() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("curse_apply", h, 5)
	_check(_fl(h) == 0.0, "com 5 acúmulos ainda não se assusta (%s)" % _fl(h))
	_combat.call("curse_apply", h, 1)
	_check(absf(_fl(h) - 1.5) < 0.01, "com 6 acúmulos se assusta por 1,5 s (%s)" % _fl(h))
	_check(_cur(h) == 2, "a Anticura cai para 2 (%s)" % _cur(h))
	_check(absf(_fc(h) - 5.5) < 0.01, "carência de 4 s depois do susto (%s)" % _fc(h))
	await _wait(100)
	_check(_fl(h) <= 0.0, "o Medo acaba em 1,5 s (%s)" % _fl(h))
	_combat.call("curse_apply", h, 6)
	_check(_fl(h) <= 0.0, "dentro da carência não se assusta de novo (%s)" % _fl(h))
	var d := _put(Vector2(450, 0))
	_combat.call("fear_apply", d, 1.0)
	_check(absf(_fl(d) - 1.0) < 0.01, "`fear` direto assusta por 1 s (%s)" % _fl(d))
	_check(bool(_combat.call("is_afraid", d)), "is_afraid vê o inimigo assustado")


## Foge de verdade (sai de perto) e o contato não fere enquanto dura.
func _flee() -> void:
	_player.set("dev_god", false)
	var lost := []
	var far_x := 0.0
	for afraid in [false, true]:
		_clear()
		_player.global_position = Vector2.ZERO
		_player.set("hp", float(_player.get("max_hp")))
		var h := _put(Vector2(0, 0), false)
		if afraid:
			_combat.call("fear_apply", h, 1.5)
		var before := float(_player.get("hp"))
		for k in 80:
			await physics_frame
			_player.global_position = Vector2.ZERO
		lost.append(before - float(_player.get("hp")))
		if afraid:
			far_x = _pos(h).length()
	_player.set("dev_god", true)
	_check(float(lost[0]) > 0.0, "o contato machuca o jogador (%s)" % lost[0])
	_check(float(lost[1]) == 0.0, "o assustado não fere (%s)" % lost[1])
	_check(far_x > 40.0, "e foge para longe (%s px)" % far_x)


## O estado acompanha o inimigo que muda de posição no swap-remove.
func _swap() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	_combat.call("curse_apply", b, 4)
	_combat.call("fear_apply", b, 1.0)
	_horde.call("hurt", _i(a), 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_check(_i(b) >= 0 and _cur(b) == 2 and _fl(b) > 0.5 and _fc(b) > 3.0, "depois do swap-remove o estado fica com quem o tem (%s, %s)" % [_cur(b), _fl(b)])
	var c := _put(Vector2(500, 0))
	_check(_cur(c) == 0 and _fl(c) == 0.0 and _fc(c) == 0.0, "um inimigo novo nasce limpo")
	await _wait(1)


## Nós: o selvagem foge; o chefe só fica 35% mais lento.
func _nodes() -> void:
	_clear()
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info := {}
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	var kinds := []
	for boss in [false, true]:
		var n := Node2D.new()
		n.set_script(load("res://scripts/wild_enemy.gd"))
		_scene.add_child(n)
		if boss:
			n.add_to_group("boss")
		n.call("setup", info)
		n.global_position = Vector2(400, 300)
		n.set_process(false)
		n.set_physics_process(false)
		var ref := int(_combat.call("ref_of", n))
		_combat.call("curse_apply", ref, 6)
		_check(int(_combat.call("curse_stacks", ref)) == 2, "nó: a Anticura cai para 2 depois do susto (%s)" % _combat.call("curse_stacks", ref))
		if boss:
			_check(not bool(_combat.call("is_afraid", ref)) and float(n.get("slow")) >= 0.35, "chefe: não foge, fica 35%% mais lento (%s)" % n.get("slow"))
		else:
			_check(bool(_combat.call("is_afraid", ref)), "nó comum: foge")
		n.free()
	_clear()
	await _wait(1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _wait(ticks: int) -> void:
	for k in ticks:
		await physics_frame
		if _player:
			_player.global_position = Vector2.ZERO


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


func _put(at: Vector2, still := true, dex := 19) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", dex)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	if still:
		_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


## Fração da vida cheia (BIG) que sobra.
func _set_hp(h: int, frac: float) -> void:
	var hps: PackedFloat64Array = _horde.get("hp")
	hps[_i(h)] = BIG * frac
	_horde.set("hp", hps)


func _hp(h: int) -> float:
	var i := _i(h)
	return float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else 0.0


func _pos(h: int) -> Vector2:
	var i := _i(h)
	return (_horde.get("pos") as PackedVector2Array)[i] if i >= 0 else Vector2.ZERO


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
