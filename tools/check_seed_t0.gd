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

## Onde caem as rochas de uma Erupção (METEOR do AreaSystem; plano 2026-12-09-fogo-no-sistema-comum).
func _rocks(player: Node2D, seed_value: int) -> Array:
	root.get_node("Rng").call("begin_run", seed_value)
	var area: Node = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	area.set("count", 0)
	area.call("cast", {"id": "eruption", "type": "fire", "kind": "meteor", "count": 4, "radius": 48.0, "fall": 0.7, "dmg": 10.0}, player, 10.0, Color.WHITE)
	var out: Array = []
	var at: PackedVector2Array = area.get("at")
	for i in int(area.get("count")):
		out.append(at[i])
	area.set("count", 0)
	return out

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var phase := _scene.get_node_or_null("FaseFacil")
	if phase:
		phase.free()
	var player: Node2D = _scene.get_node("Charmander")
	var a := _rocks(player, 7)
	var b := _rocks(player, 7)
	var c := _rocks(player, 8)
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
