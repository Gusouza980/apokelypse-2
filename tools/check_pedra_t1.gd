extends SceneTree

## Fragmentado (plano 2026-12-06-golpes-pedra, T1; web: type-status.js shatter, tryShatter e noteDamage): acúmulos, teto, duração,
## poço de dano recebido, estouro (6 acúmulos ou poço >= 8% da vida máxima), teto de 15% da vida máxima, espera de 0,3 s,
## metade do poço no tipo Pedra, cadeia de 2 níveis, nó e golpe de Pedra.
## Uso: godot --headless --path . --script res://tools/check_pedra_t1.gd

const BIG := 100000.0

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _rock := -1 ## golpe de Pedra comum (shard 1)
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
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_add_species(74)
		_rock = _profile("rock-throw", {})
		_plain = _profile("bug-bite", {"infest": 0})
		_stacks()
		_burst()
		_cap_and_wait()
		_rocky()
		_chain()
		_nodes()
		_clear()
		_timed = _put(Vector2(400, 0))
		_combat.call("shatter_apply", _timed, 3)
		return false
	_player.global_position = Vector2.ZERO
	if _tick == 5 + 294:
		_check(_shat_of(_timed) == 3, "dura 5 s: sumiu antes")
	if _tick == 5 + 306:
		_check(_shat_of(_timed) == 0, "depois de 5 s deveria sumir: %d" % _shat_of(_timed))
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("PEDRA_T1_OK")
			quit()
		_done = true
		return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "ped-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


## Vida máxima pequena (o poço mede 8% dela) com a vida de verdade enorme, para o alvo não morrer.
func _prep(h: int, max_hp: float, pool := 0.0) -> void:
	var i := _i(h)
	var maxes = _horde.get("max_hp")
	maxes[i] = max_hp
	_horde.set("max_hp", maxes)
	var pools = _horde.get("shat_pool")
	pools[i] = pool
	_horde.set("shat_pool", pools)


func _pool_of(h: int) -> float:
	return float((_horde.get("shat_pool"))[_i(h)])


func _hit(h: int, dmg := 100.0) -> void:
	_horde.call("hurt", _i(h), dmg, "teste")


func _stacks() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("strike", h, 1.0, "teste", _rock)
	_check(_shat_of(h) == 1, "um acerto de Pedra deixa 1: %d" % _shat_of(h))
	_combat.call("shatter_apply", h, 9)
	_check(_shat_of(h) == 6, "teto 6: %d" % _shat_of(h))
	_clear()
	h = _put(Vector2(400, 0))
	_combat.call("strike", h, 1.0, "teste", _plain)
	_check(_shat_of(h) == 0, "golpe de outro tipo não fragmenta")
	_combat.call("strike", h, 1.0, "teste", _profile("rock-throw", {"shard": 0}))
	_check(_shat_of(h) == 0, "shard 0 no golpe não aplica")
	_combat.call("strike", h, 1.0, "teste", _profile("rock-throw", {"shard": 2}))
	_check(_shat_of(h) == 2, "shard 2 aplica 2: %d" % _shat_of(h))
	_check(_pool_of(h) == 0.0, "sem dano recebido depois de fragmentar, o poço está vazio")


func _burst() -> void:
	_clear()
	var t := _put(Vector2(200, 0))
	var n := _put(Vector2(240, 0))
	var far := _put(Vector2(300, 0))
	_prep(t, 1000.0)
	_combat.call("shatter_apply", t, 1)
	for k in 6:
		_hit(t)
	_check(_lost(n) == 0.0 and _shat_of(t) == 1, "6 golpes de 100 (poço 72 < 80): sem estouro: %s" % _lost(n))
	_hit(t)
	_check(_lost(n) == 84.0, "o 7º passa de 80 e estoura com o poço (84) no vizinho: %s" % _lost(n))
	_check(_lost(t) == 700.0, "o alvo não apanha o próprio estouro: %s" % _lost(t))
	_check(_lost(far) == 0.0, "quem está longe (100 px) não apanha: %s" % _lost(far))
	_check(_shat_of(t) == 0 and _pool_of(t) == 0.0, "e o estado e o poço zeram: %d, %s" % [_shat_of(t), _pool_of(t)])
	# Sem Fragmentado o dano recebido não enche poço.
	_clear()
	t = _put(Vector2(200, 0))
	_prep(t, 1000.0)
	for k in 20:
		_hit(t)
	_check(_pool_of(t) == 0.0, "sem Fragmentado não há poço: %s" % _pool_of(t))
	# Teto de 15% da vida máxima.
	_clear()
	t = _put(Vector2(200, 0))
	n = _put(Vector2(240, 0))
	_prep(t, 100.0)
	_combat.call("shatter_apply", t, 1)
	_hit(t, 1000.0)
	_check(_lost(n) == 15.0, "o estouro nunca passa de 15%% da vida máxima (15): %s" % _lost(n))


func _cap_and_wait() -> void:
	# 6 acúmulos estouram se já há poço.
	_clear()
	var t := _put(Vector2(200, 0))
	var n := _put(Vector2(240, 0))
	_prep(t, 1000.0)
	_combat.call("shatter_apply", t, 5)
	_hit(t)
	_check(_lost(n) == 0.0 and _pool_of(t) == 12.0, "5 acúmulos com poço 12: nada ainda")
	_combat.call("shatter_apply", t, 1)
	_check(_lost(n) == 12.0 and _shat_of(t) == 0, "o 6º acúmulo estoura com o poço (12): %s, %d" % [_lost(n), _shat_of(t)])
	# 6 acúmulos sem poço não estouram.
	_clear()
	t = _put(Vector2(200, 0))
	n = _put(Vector2(240, 0))
	_prep(t, 1000.0)
	_combat.call("shatter_apply", t, 6)
	_check(_lost(n) == 0.0 and _shat_of(t) == 6, "6 acúmulos sem poço: nada")
	# Espera de 0,3 s entre estouros.
	_clear()
	t = _put(Vector2(200, 0))
	n = _put(Vector2(240, 0))
	_prep(t, 100.0)
	_combat.call("shatter_apply", t, 1)
	_hit(t, 1000.0)
	_check(_lost(n) == 15.0, "primeiro estouro: %s" % _lost(n))
	_combat.call("shatter_apply", t, 1)
	_hit(t, 1000.0)
	_check(_lost(n) == 15.0, "o segundo, dentro de 0,3 s, não acontece: %s" % _lost(n))


func _rocky() -> void:
	_clear()
	var t := _put(Vector2(200, 0), true, 74)
	var n := _put(Vector2(240, 0))
	_prep(t, 1000.0)
	_combat.call("shatter_apply", t, 1)
	for k in 13:
		_hit(t)
	_check(_lost(n) == 0.0 and absf(_pool_of(t) - 78.0) < 0.01, "Pedra recebe metade no poço: 13 × 6 = 78: %s, %s" % [_lost(n), _pool_of(t)])
	_hit(t)
	_check(_lost(n) == 84.0, "o 14º (84) estoura: %s" % _lost(n))


func _chain() -> void:
	_clear()
	var a := _put(Vector2(200, 0))
	var b := _put(Vector2(240, 0))
	var c := _put(Vector2(280, 0))
	var d := _put(Vector2(320, 0))
	for h in [a, b, c, d]:
		_prep(h, 1000.0, 79.0)
		_combat.call("shatter_apply", h, 1)
	_hit(a, 10.0) # poço 80,2: A estoura (nível 1) em B
	var dmg := _lost(b)
	_check(dmg >= 80.0 and dmg <= 81.0, "A estoura em B: %s" % dmg)
	_check(_shat_of(b) == 0 and _lost(c) >= 9.0, "B enche e estoura (nível 2) em C: %s" % _lost(c))
	_check(_shat_of(c) == 1 and _pool_of(c) >= 80.0 and _lost(d) == 0.0, "C enche mas o nível 3 não acontece e D não apanha: %d, %s, %s" % [_shat_of(c), _pool_of(c), _lost(d)])


func _nodes() -> void:
	_clear()
	for dex: int in [19, 74]:
		var boss := Node2D.new()
		boss.set_script(load("res://scripts/wild_enemy.gd"))
		_scene.add_child(boss)
		var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
		var info := {}
		for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
			if int(entry.get("dex", 0)) == 19:
				info = entry.duplicate()
		info["dex"] = dex
		info["hp"] = BIG
		boss.call("setup", info)
		boss.global_position = Vector2(400, 300)
		boss.set_process(false)
		boss.set_physics_process(false)
		boss.set("max_hp", 1000.0)
		var near := _put(Vector2(430, 300))
		var ref := int(_combat.call("ref_of", boss))
		_combat.call("shatter_apply", ref, 1)
		_check(_shat_of(ref) == 1, "nó %d: 1 acúmulo" % dex)
		var hits := 7 if dex == 19 else 14
		for k in hits - 1:
			_combat.call("hurt", ref, 100.0, "teste")
		_check(_lost(near) == 0.0, "nó %d: ainda sem estouro (%d golpes)" % [dex, hits - 1])
		_combat.call("hurt", ref, 100.0, "teste")
		_check(_lost(near) == 84.0 and _shat_of(ref) == 0, "nó %d: estoura com o poço (84): %s" % [dex, _lost(near)])
		boss.free()
		_clear()


## Uma espécie de Pedra não está na horda de teste: entra como a 19 com outro dex.
func _add_species(dex: int) -> void:
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			var info := entry.duplicate()
			info["dex"] = dex
			_horde.call("_add_species", info)
			return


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


func _pos(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]


func _shat_of(h: int) -> int:
	return int(_combat.call("shatter_stacks", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
