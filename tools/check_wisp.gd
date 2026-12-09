extends SceneTree

## Desvio de equilíbrio do plano 2026-12-06-balanceamento-fogo-fantasma: o dano base da Brasa é 18 × 1,8 (web 18).
const EMBER_DMG := 32.4

## Fogo-fátuo herda a Brasa do jogador (docs/plans/2026-11-29-vfx-fogo-golpes.md, seção 6):
## nível, melhorias, Saraivada (count_add) e evolução, com o dano × Balance.wisp_ember_mul ×
## (dano do Fogo-fátuo / dano base). Também confere o número de fantasmas e o disparo.

var _scene: Node
var _frames := 0
var _failed := false


func _initialize() -> void:
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_check()
	quit(1 if _failed else 0)
	return true


func _fail(msg: String) -> void:
	push_error(msg)
	_failed = true


func _check() -> void:
	var player: Node2D = _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	var cast: Node = player.get_node("FireCast")
	var mul := float(root.get_node("Balance").get("wisp_ember_mul"))
	if mul <= 0.0 or mul >= 1.0:
		_fail("wisp_ember_mul fora de (0, 1): %s" % mul)
	if not bool(bag.call("try_add", "will-o-wisp")):
		_fail("não equipou o Fogo-fátuo")
		return
	var wisp: Dictionary = bag.call("get_move", "will-o-wisp")
	# Brasa nível 1.
	var shot: Dictionary = cast.call("_wisp_shot", player, wisp)
	_near(float(shot["dmg"]), EMBER_DMG * mul, "dano nível 1")
	if int(shot["count"]) != 1 or str(shot["palette"]) != "wisp" or str(shot["label"]) != "Fogo Fátuo":
		_fail("rajada nível 1 errada: %s" % str(shot))
	# Brasa nível 5 (+1, ×1,45, −25%, +1) e evoluída; Saraivada +1; Fogo-fátuo nível 2 (×1,4).
	for i in 4:
		bag.call("level_up", "ember")
	bag.call("evolve", "ember")
	bag.call("level_up", "will-o-wisp")
	player.set("count_add", 1)
	var ember: Dictionary = bag.call("get_move", "ember")
	wisp = bag.call("get_move", "will-o-wisp")
	shot = cast.call("_wisp_shot", player, wisp)
	_near(float(shot["dmg"]), EMBER_DMG * 1.45 * 1.4 * mul * 1.4, "dano nível 5 + evolução + Fogo-fátuo nível 2")
	if int(shot["count"]) != 4:
		_fail("projéteis: %d, esperava 3 da Brasa + 1 da Saraivada" % int(shot["count"]))
	if not bool(shot.get("evolved", false)) or not is_equal_approx(float(shot.get("radius", 0.0)), 64.0):
		_fail("não herdou a evolução: %s" % str(shot))
	if not is_equal_approx(float(shot["spread"]), float(ember["spread"])) or not is_equal_approx(float(shot["grow"]), float(ember["grow"])):
		_fail("leque ou crescimento diferentes da Brasa")
	if not is_equal_approx(float(ember["dmg"]), EMBER_DMG * 1.45 * 1.4):
		_fail("a rajada alterou a Brasa do jogador: %s" % str(ember["dmg"]))
	# Um fantasma por lançamento (count 1), que dispara a rajada inteira num inimigo ao alcance.
	var horde: Node = _scene.get_node("Horda")
	horde.call("spawn", 0, player.global_position + Vector2(90, 0))
	cast.call("_wisp", player, 0.0, wisp)
	var ghosts: Array = cast.get("_ghosts")
	if ghosts.size() != 1:
		_fail("fantasmas: %d, esperava 1" % ghosts.size())
		return
	var ghost: Node2D = ghosts[0]
	var before := _ember_count()
	ghost.call("_shoot", player.global_position + Vector2(90, 0))
	var fired := _ember_count() - before
	if fired != 4:
		_fail("rajada do fantasma: %d brasas, esperava 4" % fired)
	cast.call("_wisp", player, 0.0, wisp)
	if not ghost.is_queued_for_deletion() and float(ghost.get("_life")) > float(ghost.get("_age")) + 0.3:
		_fail("o fantasma antigo não foi dispensado além do limite")
	if not _failed:
		print("check_wisp: ok")


func _ember_count() -> int:
	var n := 0
	for node in _scene.get_children():
		if node.get_script() == load("res://scripts/ember_shot.gd") and not node.is_queued_for_deletion():
			n += 1
	return n


func _near(got: float, want: float, what: String) -> void:
	if absf(got - want) > 0.001:
		_fail("%s: %s, esperava %s" % [what, got, want])
