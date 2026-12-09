extends SceneTree

## Vulnerável (plano 2026-12-06-golpes-lutador, T1; web: type-status.js vuln e damageTakenMul, enemy.js hurt):
## acúmulos, teto, duração, metade em Lutador, dano recebido de qualquer fonte, nó e companheiro.
## Uso: godot --headless --path . --script res://tools/check_lutador_t1.gd

const BIG := 100000.0

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _punch := -1 ## golpe de Lutador comum (vuln 1)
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
		_add_species(56)
		_punch = _profile("karate-chop", {})
		_plain = _profile("bug-bite", {"infest": 0})
		_stacks()
		_damage()
		_companion()
		_boss()
		_clear()
		_timed = _put(Vector2(400, 0))
		_combat.call("vuln_apply", _timed, 3)
		return false
	_player.global_position = Vector2.ZERO
	if _tick == 5 + 174:
		_check(_vuln_of(_timed) == 3, "dura 3 s: sumiu antes")
	if _tick == 5 + 186:
		_check(_vuln_of(_timed) == 0, "depois de 3 s deveria sumir: %d" % _vuln_of(_timed))
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("LUTADOR_T1_OK")
			quit()
		_done = true
		return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "lut-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _hit(h: int, prof: int, dmg := 100.0) -> float:
	var before := _lost(h)
	_combat.call("strike", h, dmg, "teste", prof)
	return _lost(h) - before


func _stacks() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_hit(h, _punch, 1.0)
	_check(_vuln_of(h) == 1, "um acerto de Lutador deixa 1: %d" % _vuln_of(h))
	for k in 10:
		_hit(h, _punch, 1.0)
	_check(_vuln_of(h) == 8, "teto 8: %d" % _vuln_of(h))
	_clear()
	h = _put(Vector2(400, 0))
	_hit(h, _plain, 1.0)
	_check(_vuln_of(h) == 0, "golpe de outro tipo não deixa Vulnerável")
	_hit(h, _profile("karate-chop", {"vuln": 0}), 1.0)
	_check(_vuln_of(h) == 0, "vuln 0 no golpe não aplica")
	_hit(h, _profile("karate-chop", {"vuln": 3}), 1.0)
	_check(_vuln_of(h) == 3, "vuln 3 no golpe aplica 3: %d" % _vuln_of(h))
	var fighter := _put(Vector2(400, 200), true, 56)
	_hit(fighter, _profile("karate-chop", {"vuln": 3}), 1.0)
	_check(_vuln_of(fighter) == 2, "Lutador recebe metade (3 vira 2): %d" % _vuln_of(fighter))
	_clear()
	h = _put(Vector2(400, 0))
	_combat.call("vuln_apply", h, 1)
	_combat.call("vuln_apply", h, 1)
	_check(_vuln_of(h) == 2, "soma: %d" % _vuln_of(h))


func _damage() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_check(_hit(h, _plain) == 100.0, "sem Vulnerável: dano inteiro")
	_check(_hit(h, _punch) == 100.0, "o acerto usa o Vulnerável de antes (0)")
	var one := _hit(h, _plain)
	_check(is_equal_approx(one, 104.0), "1 acúmulo: ×1,04: %s" % one)
	_combat.call("vuln_apply", h, 7)
	_check(is_equal_approx(_hit(h, _plain), 132.0), "8 acúmulos: ×1,32 (de qualquer tipo)")
	var before := _lost(h)
	_horde.call("hurt", _i(h), 100.0, "teste")
	_check(is_equal_approx(_lost(h) - before, 132.0), "dano direto também: %s" % (_lost(h) - before))
	before = _lost(h)
	_horde.call("hurt", _i(h), 100.0, "teste", true)
	_check(is_equal_approx(_lost(h) - before, 100.0), "cópia da Infestação não multiplica: %s" % (_lost(h) - before))


func _companion() -> void:
	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	var ally: Node2D = team.call("adopt", 66, (load("res://scripts/ivs.gd") as GDScript).call("neutral"), 0)
	(ally.get("bag").get("moves") as Array).clear()
	ally.set_physics_process(false)
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.set("by_ally", true)
	_combat.call("strike", h, 1.0, "teste", _punch)
	_combat.set("by_ally", false)
	_check(_vuln_of(h) == 1, "golpe do companheiro também deixa Vulnerável: %d" % _vuln_of(h))
	_check(is_equal_approx(_hit(h, _plain), 104.0), "e o jogador aproveita: %s" % _lost(h))


func _boss() -> void:
	_clear()
	for dex: int in [19, 56]:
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
		var ref := int(_combat.call("ref_of", boss))
		_combat.call("vuln_apply", ref, 3)
		var want := 3 if dex == 19 else 2
		_check(int(_combat.call("vuln_stacks", ref)) == want, "nó %d: %d acúmulos" % [dex, _combat.call("vuln_stacks", ref)])
		var before := float(boss.get("hp"))
		_combat.call("strike", ref, 100.0, "teste", _plain)
		var expect := 100.0 * (1.0 + 0.04 * float(want))
		_check(absf((before - float(boss.get("hp"))) - floorf(expect)) <= 1.0, "dano no nó %d: %s" % [dex, before - float(boss.get("hp"))])
		boss.free()


## Mankey (Lutador) não está na horda de teste: entra como a espécie 19 com outro dex.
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


func _vuln_of(h: int) -> int:
	return int(_combat.call("vuln_stacks", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
