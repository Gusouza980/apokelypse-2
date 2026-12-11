extends SceneTree

## Selvagens na água e nas árvores (plano 2026-12-11-correcoes-2, item 1): todo mundo atravessa água (×0,55; quem nada ou
## voa, ×1) e quem está dentro de árvore ou muro sai em vez de ficar preso.
## Uso: godot --headless --path . --script res://tools/check_wild_water.gd

var Wild: GDScript
var Gen: GDScript
var _fail := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	await process_frame
	Wild = load("res://scripts/wild_enemy.gd")
	Gen = load("res://scripts/world_gen.gd")
	var water := Vector2.ZERO
	var tree := Vector2.ZERO
	var found_w := false
	var found_t := false
	for ty in range(-40, 40):
		for tx in range(-40, 40):
			if not found_w and Gen.terrain(tx, ty) == Gen.LIQUID and Gen.terrain(tx + 1, ty) == Gen.LIQUID and Gen.terrain(tx - 1, ty) == Gen.LIQUID:
				water = Vector2((tx + 0.5) * Gen.TILE, (ty + 0.5) * Gen.TILE)
				found_w = true
			if not found_t and Gen.is_tree(tx, ty) and Gen.terrain(tx, ty) == Gen.FLOOR:
				tree = Vector2(tx * Gen.TILE + 16.0, ty * Gen.TILE + 28.0)
				found_t = true
	_check(found_w and found_t, "achou água e árvore no mapa")
	var dt := 1.0 / 60.0
	var wish := Vector2.RIGHT
	var walker: Vector2 = Wild.free_step(water, wish, 60.0, false, dt)
	_check(walker.length() > 0.0, "quem anda atravessa água")
	_check(is_equal_approx(walker.length(), 60.0 * dt * Wild.WATER_SLOW), "andando na água: ×%.2f (deu %.3f)" % [Wild.WATER_SLOW, walker.length() / (60.0 * dt)])
	var swimmer: Vector2 = Wild.free_step(water, wish, 60.0, false, dt, true)
	_check(is_equal_approx(swimmer.length(), 60.0 * dt), "quem nada não perde velocidade")
	var flyer: Vector2 = Wild.free_step(water, wish, 60.0, true, dt, false, -1, true)
	_check(is_equal_approx(flyer.length(), 60.0 * dt), "quem voa (Voador ou Levitação) não perde velocidade")
	# Sprite que flutua sem ser Voador nem ter Levitação (ex.: Abra) sente a água.
	var floaty: Vector2 = Wild.free_step(water, wish, 60.0, true, dt)
	_check(is_equal_approx(floaty.length(), 60.0 * dt * Wild.WATER_SLOW), "sprite que flutua sem estar no ar perde velocidade")
	# Quem está no ar (map_mechanics.json `airborne`): Voador ou Levitação; o Abra só flutua no sprite.
	_check(not MapFx.is_airborne(63, ["psychic"]), "Abra (sprite flutua) sente o chão")
	_check(MapFx.is_airborne(92, ["ghost", "poison"]), "Gastly (Levitação) ignora o chão")
	_check(MapFx.is_airborne(16, ["normal", "flying"]), "Pidgey (Voador) ignora o chão")
	# Dentro da copa de uma árvore: tem de sair.
	var pos := tree + Vector2(4.0, 0.0)
	_check(not Wild.can_step(pos, false), "o ponto de teste está dentro da árvore")
	var moved := 0
	for i in 600:
		var step: Vector2 = Wild.free_step(pos, Vector2.RIGHT, 56.0, false, dt)
		if step == Vector2.ZERO:
			break
		pos += step
		moved += 1
		if Wild.can_step(pos, false):
			break
	_check(Wild.can_step(pos, false) and moved > 0, "preso na árvore sai em %d passos" % moved)
	if _fail == 0:
		print("check_wild_water: OK")
	quit(1 if _fail > 0 else 0)
