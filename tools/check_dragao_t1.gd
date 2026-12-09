extends SceneTree

## Regra do Dragão e Ferida (plano 2026-12-06-golpes-dragao, T1; web: type-status.js dragonMul/dragonLost e combat-dragon.js
## wound/preyPick): dano × (1 + 0,75 × k × vida perdida), Ferida (+0,25 de vida perdida, teto 1, 4 s, não renova com mais de
## 3,4 s), `woundK`, só golpes de Dragão leem a regra, só golpes com `wound` ferem, mira `prey` e o nó (chefe).
## Uso: godot --headless --path . --script res://tools/check_dragao_t1.gd

const BIG := 100000.0

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _claw := -1 ## Garra: dragão sem ferida, k 1
var _rage := -1 ## Fúria: k 2
var _breath := -1 ## Sopro: fere
var _plain := -1 ## golpe de outro tipo
var _timed := -1


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	return _done


func _physics_process(_delta: float) -> bool:
	if _scene == null or _done:
		return false
	_tick += 1
	if _tick < 5:
		return false
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		_player.set("crit_chance", 0.0)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_claw = _profile("dragon-claw", {"critVsWound": 0.0})
		_rage = _profile("dragon-rage", {})
		_breath = _profile("dragon-breath", {})
		_plain = _profile("bug-bite", {"infest": 0})
		_rule()
		_wound_rule()
		_wound_apply()
		_refresh()
		_prey()
		_nodes()
		_clear()
		_timed = _put(Vector2(400, 0))
		_combat.call("wound_apply", _timed)
		return false
	_player.global_position = Vector2.ZERO
	if _tick == 5 + 234:
		_check(_wounded(_timed), "dura 4 s: sumiu antes (3,9 s)")
	if _tick == 5 + 246:
		_check(not _wounded(_timed), "depois de 4 s deveria sumir")
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("DRAGAO_T1_OK")
			quit()
		_done = true
		return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "dra-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


## Vida de verdade `hp` de `max_hp` (a vida perdida da regra é 1 − hp/max).
func _set_hp(h: int, hp: float, max_hp := 1000.0) -> void:
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = hp
	maxes[i] = max_hp
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)


## Dano de um acerto de `dmg` com o perfil `prof` no alvo com `hp`/1000 da vida cheia.
func _dealt(prof: int, hp: float, dmg := 100.0, wound := false) -> float:
	_clear()
	var h := _put(Vector2(400, 0))
	_set_hp(h, hp * 100.0, 100000.0) # a vida cheia é 100000, para o acerto não matar
	if wound:
		_combat.call("wound_apply", h)
	var before := hp * 100.0
	_combat.call("strike", h, dmg, "teste", prof)
	var i := _i(h)
	var after := float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else 0.0
	return before - after


func _rule() -> void:
	_check(_dealt(_claw, 1000.0) == 100.0, "vida cheia: ×1,0 (%s)" % _dealt(_claw, 1000.0))
	_check(_dealt(_claw, 500.0) == 137.0, "metade da vida: ×1,375 → 137 (%s)" % _dealt(_claw, 500.0))
	_check(_dealt(_claw, 100.0) == 167.0, "10%% de vida: ×1,675 → 167 (%s)" % _dealt(_claw, 100.0))
	_check(_dealt(_rage, 1000.0) == 100.0, "Fúria, vida cheia: ×1,0")
	_check(_dealt(_rage, 500.0) == 175.0, "Fúria (woundK 2), metade da vida: ×1,75 → 175 (%s)" % _dealt(_rage, 500.0))
	_check(_dealt(_rage, 100.0) == 235.0, "Fúria, 10%% de vida: ×2,35 → 235 (%s)" % _dealt(_rage, 100.0))
	_check(_dealt(_plain, 500.0) == 100.0, "golpe de outro tipo não lê a regra (%s)" % _dealt(_plain, 500.0))


func _wound_rule() -> void:
	_check(_dealt(_claw, 1000.0, 100.0, true) == 118.0, "Ferido com vida cheia: ×1,1875 → 118 (%s)" % _dealt(_claw, 1000.0, 100.0, true))
	_check(_dealt(_claw, 500.0, 100.0, true) == 156.0, "Ferido com metade: ×1,5625 → 156 (%s)" % _dealt(_claw, 500.0, 100.0, true))
	_check(_dealt(_claw, 100.0, 100.0, true) == 175.0, "Ferido com 10%%: vida perdida em teto 1 → ×1,75 (%s)" % _dealt(_claw, 100.0, 100.0, true))
	_check(_dealt(_plain, 1000.0, 100.0, true) == 100.0, "outro tipo não lê a Ferida")


func _wound_apply() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("strike", h, 1.0, "teste", _claw)
	_check(not _wounded(h), "a Garra não fere")
	_combat.call("strike", h, 1.0, "teste", _plain)
	_check(not _wounded(h), "outro tipo não fere")
	_combat.call("strike", h, 1.0, "teste", _breath)
	_check(_wounded(h), "o Sopro (wound) fere")
	_check(absf(_left(h) - 4.0) < 0.01, "Ferida dura 4 s: %s" % _left(h))
	_check(not _wounded(_put(Vector2(500, 0))), "um vizinho que ninguém acertou não tem Ferida")
	# Não acumula: o teto é 1 (o tempo é o que conta).
	_combat.call("wound_apply", h)
	_check(_left(h) <= 4.0, "não acumula além de 4 s")


func _refresh() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_set_left(h, 3.0)
	_combat.call("wound_apply", h)
	_check(absf(_left(h) - 4.0) < 0.01, "com 3,0 s sobrando renova para 4 s: %s" % _left(h))
	_set_left(h, 3.8)
	_combat.call("wound_apply", h)
	_check(absf(_left(h) - 3.8) < 0.01, "com 3,8 s sobrando não renova: %s" % _left(h))
	_combat.call("hurt", h, BIG * 10.0, "teste")
	_check(not _combat.call("is_alive", h), "morreu")
	_combat.call("wound_apply", h)


func _prey() -> void:
	_clear()
	var a := _put(Vector2(100, 0)) # vida cheia (perdida 0)
	var b := _put(Vector2(200, 0)) # perdida 0,5
	var c := _put(Vector2(150, 0)) # perdida 0,5, mais perto que B
	var d := _put(Vector2(50, 0)) # vida cheia, Ferido (0,25)
	var far := _put(Vector2(500, 0)) # fora do raio
	_set_hp(b, 500.0)
	_set_hp(c, 500.0)
	_set_hp(far, 1.0) # o mais ferido de todos, mas longe
	_combat.call("wound_apply", d)
	_set_hp(a, 900.0)
	var out := PackedInt32Array()
	out.resize(8)
	var got := int(_combat.call("prey_pick", Vector2.ZERO, 300.0, 3, out))
	_check(got == 3, "3 pedidos, achou %d" % got)
	_check(out[0] == c and out[1] == b and out[2] == d, "ordem: mais ferido, desempate pelo mais perto (C, B, D): %s" % [out.slice(0, 3)])
	got = int(_combat.call("prey_pick", Vector2.ZERO, 300.0, 8, out))
	_check(got == 4, "o de fora do raio não entra: %d" % got)
	_check(out[3] == a, "o de vida mais cheia fica por último")
	var skip := PackedInt32Array([c])
	got = int(_combat.call("prey_pick", Vector2.ZERO, 300.0, 2, out, skip, 1))
	_check(got == 2 and out[0] == b and out[1] == d, "pula o excluído (B, D): %s" % [out.slice(0, 2)])
	got = int(_combat.call("prey_pick", Vector2.ZERO, 5.0, 3, out))
	_check(got == 0, "nada no raio: %d" % got)
	# Empate em 0,9 (não é exato em 32 bits): o mais perto vence.
	_clear()
	var far_t := _put(Vector2(200, 0))
	var near_t := _put(Vector2(100, 0))
	_set_hp(far_t, 0.1)
	_set_hp(near_t, 0.1)
	_combat.call("prey_pick", Vector2.ZERO, 300.0, 2, out)
	_check(out[0] == near_t and out[1] == far_t, "empate de vida: o mais perto primeiro")
	_clear()
	_check(int(_combat.call("prey_pick", Vector2.ZERO, 300.0, 3, out)) == 0, "sem inimigos: 0")


func _nodes() -> void:
	_clear()
	var boss := Node2D.new()
	boss.set_script(load("res://scripts/wild_enemy.gd"))
	_scene.add_child(boss)
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info := {}
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	boss.call("setup", info)
	boss.global_position = Vector2(400, 300)
	boss.set_process(false)
	boss.set_physics_process(false)
	boss.set("max_hp", 1000.0)
	boss.set("hp", 500.0)
	var ref := int(_combat.call("ref_of", boss))
	_check(absf(float(_combat.call("dragon_mul", ref, 1.0)) - 1.375) < 0.0001, "nó: metade da vida ×1,375")
	_check(absf(float(_combat.call("dragon_mul", ref, 2.0)) - 1.75) < 0.0001, "nó: k 2 ×1,75")
	_combat.call("wound_apply", ref)
	_check(bool(_combat.call("is_wounded", ref)), "nó: Ferido")
	_check(absf(float(_combat.call("dragon_mul", ref, 1.0)) - 1.5625) < 0.0001, "nó: Ferido com metade ×1,5625")
	var out := PackedInt32Array()
	out.resize(8)
	var near := _put(Vector2(430, 300))
	_set_hp(near, 900.0)
	var got := int(_combat.call("prey_pick", Vector2(400, 300), 200.0, 2, out))
	_check(got == 2 and out[0] == ref, "nó entra na mira prey, o mais ferido primeiro (got %d)" % got)
	boss.free()
	_clear()


func _wounded(h: int) -> bool:
	return bool(_combat.call("is_wounded", h))


func _left(h: int) -> float:
	return float((_horde.get("wound_left") as PackedFloat32Array)[_i(h)])


func _set_left(h: int, v: float) -> void:
	var arr: PackedFloat32Array = _horde.get("wound_left")
	arr[_i(h)] = v
	_horde.set("wound_left", arr)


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


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))
