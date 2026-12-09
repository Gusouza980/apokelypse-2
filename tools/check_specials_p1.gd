extends SceneTree

## Altares, fontes e armadilhas (plano 2026-12-08-altares-fontes-armadilhas, P1): sorteio do web e dados.
## Uso: godot --headless --path . --script res://tools/check_specials_p1.gd

var _fail := ""


func _initialize() -> void:
	var gen: GDScript = load("res://scripts/world_gen.gd")
	var spots: Array = gen.call("special_spots")
	var counts := [0, 0, 0]
	var kinds := {}
	for s: Vector3i in spots:
		var type := s.z / 4
		counts[type] += 1
		kinds[s.z] = true
		_check(int(gen.call("terrain", s.x, s.y)) == 0 and not bool(gen.call("is_tree", s.x, s.y)), "peça em chão livre %s" % s)
		_check(s.x * s.x + s.y * s.y > 144, "peça a mais de 12 tiles do início %s" % s)
		_check(s.z % 4 < (4 if type == 0 else (3 if type == 2 else 1)), "variante válida %s" % s)
		for c: Vector3i in gen.call("chest_spots", 1.0 + 0.35 * 5):
			_check(c.x != s.x or c.y != s.y, "baú e peça no mesmo tile %s" % s)
	print("altares %d, fontes %d, armadilhas %d (variantes %s)" % [counts[0], counts[1], counts[2], kinds.keys()])
	_check(counts[2] >= 3, "há armadilhas (%d)" % counts[2])
	_check(counts[0] + counts[1] >= 1, "há ao menos um altar ou uma fonte")
	_check(gen.call("special_spots") == spots, "a lista é estável")
	var sp: GDScript = load("res://scripts/specials.gd")
	sp.call("ensure")
	_check(is_equal_approx(float(sp.get("power_time")), 25.0) and (sp.get("power_id") as Array).size() == 4, "4 poderes de 25 s")
	_check((sp.get("trap_dmg_base") as PackedFloat32Array).size() == 3 and is_equal_approx(float(sp.get("trap_radius")), 74.0), "3 armadilhas de raio 74")
	_check(is_equal_approx((sp.get("power_cd") as PackedFloat32Array)[3], 0.6), "Pressa é ×0,6")
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("SPECIALS_P1_OK")
		quit(0)
