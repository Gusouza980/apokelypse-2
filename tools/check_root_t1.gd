extends SceneTree

## Ancorado (plano 2026-12-05-golpes-terra, T1; web: type-status.js root, groundMul, knockMul, slowAdd e
## combat-ground.js rootAdd/groundTick): acúmulos, imunidade, dano de Terra e sísmico, empurrão, lentidão, duração,
## chefe, Lama Esportiva (jogador e companheiro) e Reforçar.
## Uso: godot --headless --path . --script res://tools/check_root_t1.gd

const BIG := 100000.0

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _plain := -1 ## golpe de Terra comum (root 1)
var _seism := -1 ## sísmico (seismK 2, root 2)
var _slowed := -1
var _free := -1
var _from_slowed := Vector2.ZERO
var _from_free := Vector2.ZERO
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
		_plain = _profile("mud-shot", {"slow": 0.0})
		_seism = _profile("stomping-tantrum", {})
		_stacks()
		_damage()
		_push()
		_mud_sport()
		_companion()
		_shore_up()
		_boss()
		_clear()
		_slowed = _put(Vector2(300, 60), false)
		_free = _put(Vector2(300, -60), false)
		_from_slowed = _pos(_slowed)
		_from_free = _pos(_free)
		return false
	_player.global_position = Vector2.ZERO
	if _tick <= 45:
		_combat.call("anchor", _slowed, 6)
	if _tick == 45:
		var a := _pos(_slowed).distance_to(_from_slowed)
		var b := _pos(_free).distance_to(_from_free)
		_check(b > 5.0 and absf(a / b - 0.64) < 0.05, "6 de Ancorado = 64%% do passo: %s de %s" % [a, b])
		_clear()
		_timed = _put(Vector2(400, 0))
		_combat.call("anchor", _timed, 3)
	if _tick == 45 + 234:
		_check(_root_of(_timed) == 3, "dura 4 s: sumiu antes")
	if _tick == 45 + 246:
		_check(_root_of(_timed) == 0, "depois de 4 s deveria sumir: %d" % _root_of(_timed))
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ROOT_T1_OK")
			quit()
		_done = true
		return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "root-test-" + id, "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _hit(h: int, prof: int, dmg := 100.0) -> float:
	var before := _lost(h)
	_combat.call("strike", h, dmg, "teste", prof)
	return _lost(h) - before


func _stacks() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_hit(h, _plain, 1.0)
	_check(_root_of(h) == 1, "um acerto de Terra ancora 1: %d" % _root_of(h))
	for k in 8:
		_hit(h, _plain, 1.0)
	_check(_root_of(h) == 6, "teto 6: %d" % _root_of(h))
	for id: String in ["stomping-tantrum", "dig", "sand-tomb", "magnitude"]:
		_clear()
		h = _put(Vector2(400, 0))
		_hit(h, _profile(id, {}), 1.0)
		_check(_root_of(h) == (1 if id == "magnitude" else 2), "%s: %d" % [id, _root_of(h)])
	_clear()
	h = _put(Vector2(400, 0))
	_hit(h, _profile("bug-bite", {}), 1.0)
	_check(_root_of(h) == 0, "golpe de outro tipo não ancora")
	var mole := _put(Vector2(400, 200), true, 50)
	_hit(mole, _plain, 1.0)
	_check(_root_of(mole) == 0, "tipo Terra é imune: %d" % _root_of(mole))


func _damage() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_check(_hit(h, _plain) == 100.0, "o primeiro acerto usa o Ancorado de antes (0)")
	_check(_hit(h, _plain) == 105.0, "1 acúmulo: ×1,05")
	_combat.call("anchor", h, 6)
	_check(_hit(h, _plain) == 130.0, "6 acúmulos: ×1,30")
	_check(_hit(h, _seism) == 160.0, "sísmico com 6: ×1,60")
	var before := _lost(h)
	_combat.call("strike", h, 100.0, "teste", _profile("bug-bite", {"infest": 0}))
	_check(_lost(h) - before == 100.0, "golpe de outro tipo não ganha dano: %s" % (_lost(h) - before))


func _push() -> void:
	var club := _profile("bone-club", {})
	var base := 280.0 / float((load("res://scripts/area_system.gd") as GDScript).get_script_constant_map()["KNOCK_DECAY"])
	_clear()
	var h := _put(Vector2(400, 0))
	_check(absf(_shove(h, club) - base) < 0.1, "a Clava empurra como no web")
	_combat.call("anchor", h, 6)
	var far := _shove(h, club)
	_check(absf(far - base * 1.72) < 0.1, "6 de Ancorado: empurrão ×1,72: %s contra %s" % [far, base * 1.72])
	_clear()
	h = _put(Vector2(400, 0))
	_check(_shove(h, _profile("magnitude", {})) == 0.0, "Magnitude não empurra")


func _shove(h: int, prof: int) -> float:
	var from := _pos(h)
	_combat.call("strike", h, 1.0, "teste", prof)
	_combat.call("push_hit", h, Vector2.RIGHT, prof)
	return _pos(h).distance_to(from)


func _mud_sport() -> void:
	var buffs: RefCounted = _player.get("buffs")
	buffs.call("clear")
	buffs.call("cast", _moves["mud-sport"])
	buffs.call("cast", _moves["mud-sport"])
	_combat.set("_mul_frame", -1)
	_check(is_equal_approx(float(buffs.get("root_add_rate")), 0.5), "2 acúmulos = 0,5: %s" % buffs.get("root_add_rate"))
	var total := 0
	for k in 4:
		_clear()
		var h := _put(Vector2(400, 0))
		_hit(h, _plain, 1.0)
		total += _root_of(h)
	_check(total == 6, "4 acertos com 0,5 = 6 acúmulos: %d" % total)
	buffs.call("clear")


func _companion() -> void:
	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	var ally: Node2D = team.call("adopt", 50, (load("res://scripts/ivs.gd") as GDScript).call("neutral"), 0)
	(ally.get("bag").get("moves") as Array).clear()
	ally.set_physics_process(false)
	var buffs: RefCounted = ally.get("buffs")
	for k in 4:
		buffs.call("cast", _moves["mud-sport"])
	_check(is_equal_approx(float(buffs.get("root_add_rate")), 1.0), "companheiro com 4 acúmulos: %s" % buffs.get("root_add_rate"))
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.set("by_ally", true)
	_combat.set("ally_kit", _combat.call("kit_of", ally))
	_hit(h, _plain, 1.0)
	var mine := _root_of(h)
	_check(int(_combat.call("infest_add")) == 0 and is_equal_approx(float(_combat.call("infest_spread")), 0.6), "o Ancorado extra não pode vazar para a Infestação")
	_combat.set("by_ally", false)
	_combat.set("ally_kit", 0)
	_check(mine == 2, "o companheiro usa a Lama Esportiva dele: %d" % mine)


func _read(buffs: RefCounted, delta: float) -> void:
	_combat.call("read_anchor", buffs, delta, Vector2.ZERO)


func _shore_up() -> void:
	var buffs: RefCounted = _player.get("buffs")
	buffs.call("clear")
	buffs.call("cast", _moves["shore-up"])
	var base := float(buffs.get("regen_add"))
	_check(base > 0.0, "Reforçar deveria regenerar")
	_clear()
	for k in 3:
		_combat.call("anchor", _put(Vector2(40 + 20 * k, 30)), 1)
	_put(Vector2(50, -40))
	_combat.call("anchor", _put(Vector2(400, 0)), 1)
	_read(buffs, 0.016)
	_check(is_equal_approx(float(buffs.get("regen_add")), base * 1.12), "3 ancorados perto = +12%%: %s de %s" % [buffs.get("regen_add"), base])
	for k in 6:
		_combat.call("anchor", _put(Vector2(-40 - 12 * k, 20)), 1)
	_read(buffs, 0.5)
	_check(is_equal_approx(float(buffs.get("regen_add")), base * 1.12), "só lê uma vez por segundo")
	_read(buffs, 0.6)
	_check(is_equal_approx(float(buffs.get("regen_add")), base * 1.24), "teto de 6 = +24%%: %s" % buffs.get("regen_add"))
	_clear()
	_read(buffs, 1.1)
	_check(is_equal_approx(float(buffs.get("regen_add")), base), "sem ancorados volta à base: %s" % buffs.get("regen_add"))
	buffs.call("clear")


func _boss() -> void:
	_clear()
	for dex: int in [19, 50]:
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
		_combat.call("anchor", ref, 10)
		var want := 6 if dex == 19 else 0
		_check(int(_combat.call("root_stacks", ref)) == want, "nó %d: %d acúmulos" % [dex, _combat.call("root_stacks", ref)])
		if dex == 19:
			var before := float(boss.get("hp"))
			_combat.call("strike", ref, 100.0, "teste", _seism)
			_check(is_equal_approx(before - float(boss.get("hp")), 160.0), "sísmico no nó: %s" % (before - float(boss.get("hp"))))
		boss.free()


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


func _root_of(h: int) -> int:
	return int(_combat.call("root_stacks", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
