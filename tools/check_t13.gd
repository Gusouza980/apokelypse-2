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
	var player: Node = _scene.get_node("Charmander")
	var vfx: Script = load("res://scripts/fire_vfx.gd")
	player.hp = 88.0
	var full: float = float(vfx.player_mul(self))
	player.hp = 88.0 * 0.32
	var low: float = float(vfx.player_mul(self))
	if not is_equal_approx(low / full, 1.35):
		push_error("blaze %s / %s" % [str(low), str(full)])
		quit(1)
		return
	player.hp = 88.0 * 0.34
	if not is_equal_approx(float(vfx.player_mul(self)), full):
		push_error("blaze cedo demais")
		quit(1)
		return
	player.hp = 0.0
	if not is_equal_approx(float(player.blaze_mul()), 1.0):
		push_error("blaze morto")
		quit(1)
		return
	player.hp = 88.0 * 0.32
	# HUD da run (plano 2026-12-03-hud-da-run): o chip "<Tipo> +35%" fica embaixo do cartão do Pokémon.
	var card: Node = _scene.get_node("HUD").call("piece", "PartnerCard")
	if str(card.call("blaze_text", player)) != "Fogo +35%":
		push_error("chip %s" % str(card.call("blaze_text", player)))
		quit(1)
		return
	player.hp = 88.0
	if str(card.call("blaze_text", player)) != "":
		push_error("chip com vida cheia")
		quit(1)
		return
	print("T13_OK")
	quit()
