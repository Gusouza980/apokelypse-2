extends SceneTree

## Desvio de equilíbrio do plano 2026-12-06-balanceamento-fogo-fantasma: a recarga base da Brasa é 0,52 × 0,7 (web 0,52).
const EMBER_CD := 0.364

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
	var base: float = float(vfx.player_mul(self))
	player.apply_stat_effect("atk")
	player.stat_stacks["atk"] = 1
	player.apply_stat_effect("atk")
	player.stat_stacks["atk"] = 2
	# The effect multiplies using the stack count already stored. Apply twice from 0
	# was wrong above. Reset and do it the way the director does.
	player.atk_mul = 1.0
	player.stat_stacks["atk"] = 1
	player.apply_stat_effect("atk")
	player.stat_stacks["atk"] = 2
	player.apply_stat_effect("atk")
	if not is_equal_approx(float(player.atk_mul), 1.21):
		push_error("atk %s" % str(player.atk_mul))
		quit(1)
		return
	var boosted: float = float(vfx.player_mul(self))
	if not is_equal_approx(boosted / base, 1.21):
		push_error("dano %s / %s" % [str(boosted), str(base)])
		quit(1)
		return
	player.stat_stacks["spd"] = 1
	player.apply_stat_effect("spd")
	if not is_equal_approx(float(player.spd_mul), 1.07):
		push_error("spd")
		quit(1)
		return
	player.stat_stacks["cd"] = 1
	player.apply_stat_effect("cd")
	var cd: float = player._move_cd("ember", 0.52)
	if not is_equal_approx(cd, EMBER_CD * 0.92):
		push_error("cd %s" % str(cd))
		quit(1)
		return
	player.stat_stacks["mag"] = 1
	player.apply_stat_effect("mag")
	if not is_equal_approx(float(player.magnet), 78.0 * 1.30):
		push_error("magnet %s" % str(player.magnet))
		quit(1)
		return
	player.stat_stacks["def"] = 1
	player.apply_stat_effect("def")
	player.hp = 88.0
	player._hurt_cd = 0.0
	player.hurt(10.0, "teste")
	var expected := 88.0 - maxf(1.0, 10.0 * 0.94)
	if not is_equal_approx(float(player.hp), expected):
		push_error("couraca %s esperado %s" % [str(player.hp), str(expected)])
		quit(1)
		return
	print("T5_OK")
	quit()
