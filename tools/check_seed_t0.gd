extends SceneTree

## Pendências do plano golpes-psiquico-veneno (T0): a Erupção sorteia o lugar das rochas sem alvo com
## a RNG da run. Mesma seed, mesmas rochas; outra seed, outras rochas. Sem inimigos, todas as
## rochas caem em lugar sorteado. A fenda também tem stream próprio.

var _scene: Node
var _wait := 0

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _rocks(fire: Node, player: Node2D, seed_value: int) -> Array:
	root.get_node("Rng").call("begin_run", seed_value)
	(fire.get("_meteors") as Array).clear()
	fire.call("_erupt", player, {"count": 4, "radius": 48.0, "fall": 0.7}, 10.0)
	var out: Array = []
	for rock: Dictionary in fire.get("_meteors"):
		out.append(rock["pos"])
	(fire.get("_meteors") as Array).clear()
	return out

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var phase := _scene.get_node_or_null("FaseFacil")
	if phase:
		phase.free()
	var player: Node2D = _scene.get_node("Charmander")
	var fire: Node = player.get_node("FireCast")
	var a := _rocks(fire, player, 7)
	var b := _rocks(fire, player, 7)
	var c := _rocks(fire, player, 8)
	if a.size() != 4 or a != b:
		push_error("mesma seed, rochas diferentes: %s / %s" % [a, b])
		quit(1)
		return true
	if a == c:
		push_error("seeds diferentes, mesmas rochas")
		quit(1)
		return true
	var rng: Node = root.get_node("Rng")
	rng.call("begin_run", 7)
	var r1: float = (rng.get("rift") as RandomNumberGenerator).randf()
	rng.call("begin_run", 7)
	var r2: float = (rng.get("rift") as RandomNumberGenerator).randf()
	if r1 != r2:
		push_error("stream da fenda nao reproduz")
		quit(1)
		return true
	print("SEED_T0_OK")
	quit()
	return true
