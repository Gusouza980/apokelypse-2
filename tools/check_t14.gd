extends SceneTree

var _scene: Node
var _frames: int = 0

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/slice_clearing.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_check()
	return true

func _check() -> void:
	var run: Node = _scene.get_node("RunDirector")
	var hud: Node = _scene.get_node("HUD")
	run.time = 65.0
	run.level = 2
	run.xp = 10.0
	run.xp_next = 100
	run.state = "paused"
	var frozen: float = run.time
	run._process(1.0)
	if not is_equal_approx(run.time, frozen):
		push_error("relogio andou na pausa")
		quit(1)
		return
	# HUD da run em peças (plano 2026-12-03-hud-da-run): placar, cartão do Pokémon e dock.
	hud._process(0.016)
	var clock: Node = hud.call("piece", "Clock")
	var card: Node = hud.call("piece", "PartnerCard")
	var dock: Node = hud.call("piece", "Dock")
	if str(clock.call("time_text")) != "1:05":
		push_error("tempo %s" % str(clock.call("time_text")))
		quit(1)
		return
	if str(card.get("_level_text")) != "2":
		push_error("nivel %s" % str(card.get("_level_text")))
		quit(1)
		return
	if not is_equal_approx(float(card.get("_xp_frac")), 0.1):
		push_error("barra %s" % str(card.get("_xp_frac")))
		quit(1)
		return
	var slots: Array = dock.call("slots")
	if slots.is_empty() or str(slots[0]["id"]) != "ember" or int(slots[0]["lvl"]) != 1:
		push_error("golpes %s" % str(slots))
		quit(1)
		return
	print("T14_OK")
	quit()
