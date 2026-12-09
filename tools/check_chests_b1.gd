extends SceneTree

## Baús do mapa (plano 2026-12-08-baus-e-mapa-do-tesouro, B1): posições do web, Cazatesoros e Mapa do tesouro.
## Uso: godot --headless --path . --script res://tools/check_chests_b1.gd

var _fail := ""


func _initialize() -> void:
	var gen: GDScript = load("res://scripts/world_gen.gd")
	var base: Array = gen.call("chest_spots", 1.0)
	var max_mul: Array = gen.call("chest_spots", 1.0 + 0.35 * 5)
	var small := 0
	var big := 0
	for s: Vector3i in base:
		if s.z == 0:
			small += 1
		else:
			big += 1
	print("baús sem melhoria: %d pequenos, %d com cadeado; com Cazatesoros 5: %d" % [small, big, max_mul.size()])
	_check(small >= 1 and big >= 1, "há baús dos dois tipos (%d, %d)" % [small, big])
	_check(max_mul.size() > base.size(), "Cazatesoros dá mais baús (%d > %d)" % [max_mul.size(), base.size()])
	for s: Vector3i in max_mul:
		_check(int(gen.call("terrain", s.x, s.y)) == 0 and not bool(gen.call("is_tree", s.x, s.y)), "baú em chão livre %s" % s)
		_check(s.x * s.x + s.y * s.y >= 49, "baú fora do início %s" % s)
		if s.z == 1:
			_check(s.x * s.x + s.y * s.y > 144, "cadeado a mais de 12 tiles %s" % s)
	# Mesma regra, mesma lista (determinismo) e o conjunto do multiplicador 1 está dentro do máximo.
	var again: Array = gen.call("chest_spots", 1.0)
	_check(again == base, "a lista é estável")
	for s in base:
		_check(max_mul.has(s), "o baú sem melhoria continua com Cazatesoros %s" % s)
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("CHESTS_B1_OK")
		quit(0)
