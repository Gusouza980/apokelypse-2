extends SceneTree

## Cegueira e empurrão (plano 2026-12-04-golpes-voador, T2; web: type-status.js 'blind', enemy.js shoot e knock).
## Uso: godot --headless --path . --script res://tools/check_flying_t2.gd

const BIG := 100000.0
const DECAY := 6.5023
const FLAG_FLYING := 256

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _h := -1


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
		_clear()
		_stacks()
		_angles()
		_push()
		_clear()
		_h = _put(Vector2(400, 0))
		_combat.call("blind", _h, 2)
	_player.global_position = Vector2.ZERO
	# 4 s de Cegueira: ainda está aos 3,8 s e some depois de 4,2 s.
	if _tick == 5 + 228:
		_check(_blind(_h) == 2, "a Cegueira sumiu antes de 4 s: %d" % _blind(_h))
	if _tick == 5 + 252:
		_check(_blind(_h) == 0, "a Cegueira não acabou depois de 4 s")
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("FLYING_T2_OK")
			quit()
		_done = true
		return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _prof(id: String) -> int:
	return int(_combat.call("profile", _moves[id]))


func _blind(h: int) -> int:
	return int(_combat.call("blind_stacks", h))


func _stacks() -> void:
	var h := _put(Vector2(400, 0))
	var wing := _prof("wing-attack")
	_combat.call("strike", h, 5.0, "teste", wing)
	_check(_blind(h) == 1, "1 acúmulo por acerto Voador: %d" % _blind(h))
	for k in 10:
		_combat.call("strike", h, 5.0, "teste", wing)
	_check(_blind(h) == 6, "teto 6: %d" % _blind(h))
	var other := _put(Vector2(400, 200))
	_combat.call("strike", other, 5.0, "teste", _prof("razor-leaf"))
	_combat.call("strike", other, 5.0, "teste", _prof("tailwind"))
	_check(_blind(other) == 0, "golpe de outro tipo ou potenciador não cega")
	var fly := _put(Vector2(400, -200))
	var flags: PackedInt32Array = _horde.get("flags")
	flags[_i(fly)] |= FLAG_FLYING
	_horde.set("flags", flags)
	_combat.call("blind", fly, 4)
	_check(_blind(fly) == 2, "Voador recebe metade: %d" % _blind(fly))
	_combat.call("blind", fly, 1)
	_check(_blind(fly) == 3, "metade de 1 continua 1: %d" % _blind(fly))
	var pidgey := int(_horde.call("species_index", 16))
	if pidgey >= 0:
		_check(((_horde.get("species_flags") as PackedInt32Array)[pidgey] & FLAG_FLYING) != 0, "Pidgey sem a marca de Voador")


func _angles() -> void:
	var h := _put(Vector2(500, 0))
	var i := _i(h)
	var rng: RandomNumberGenerator = root.get_node("Rng").get("horde")
	var state := rng.state
	_check(is_equal_approx(float(_horde.call("shot_angle", i, 1.0)), 1.0) and rng.state == state, "sem Cegueira o tiro sai reto e não sorteia")
	_combat.call("blind", h, 6)
	var widest := 0.0
	var wild := 0
	var sum := 0.0
	for k in 6000:
		var d := float(_horde.call("shot_angle", i, 0.0))
		widest = maxf(widest, absf(d))
		sum += d
		if absf(d) > 0.9:
			wild += 1
	_check(widest > 1.0 and widest <= 1.3001, "desvio máximo ±(0,9 + 0,4): %.3f" % widest)
	_check(absf(sum / 6000.0) < 0.05, "desvio sem lado preferido: %.3f" % (sum / 6000.0))
	# Fora de ±0,9 só com o desvio extra (8%), que passa de 0,9 em parte das vezes.
	_check(wild > 60 and wild < 480, "frequência do desvio extra: %d" % wild)


func _push() -> void:
	_clear()
	var h := _put(Vector2(100, 0))
	var k := _prof("wing-attack")
	var from := _at(h)
	_combat.call("strike", h, 5.0, "teste", k)
	_combat.call("push_hit", h, Vector2(3, 0), k)
	var want := float(_moves["wing-attack"]["knock"]) / DECAY
	_check(absf(_at(h).x - from.x - want) < 0.05 and absf(_at(h).y - from.y) < 0.05, "empurrão da Asa %.2f px: %.2f" % [want, _at(h).x - from.x])
	var leaf := _prof("razor-leaf")
	from = _at(h)
	_combat.call("push_hit", h, Vector2.RIGHT, leaf)
	_check(_at(h) == from, "só os Voadores empurram (Q2)")
	# Pelo golpe de verdade: a Asa lançada empurra e cega.
	_clear()
	var near := _put(Vector2(40, 0))
	_player.global_position = Vector2.ZERO
	_player.set("aim", 0.0)
	var area: Node = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	from = _at(near)
	area.call("cast", _moves["wing-attack"], _player, 5.0, Color.WHITE)
	_check(_at(near).x - from.x > 5.0 and _blind(near) >= 1, "Asa lançada: empurrão %.1f, Cegueira %d" % [_at(near).x - from.x, _blind(near)])


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")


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


func _at(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]
