extends Node

## Tiro do Mewtwo. Recarga e dano do Fácil.

var _cd := 1.0
var gap := 2.64
var power := 11.2

const Shot := preload("res://scripts/boss_shot.gd")


func setup(wait: float, amount: float) -> void:
	gap = wait
	power = amount
	_cd = wait


func _process(delta: float) -> void:
	var body := get_parent() as Node2D
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if body == null or player == null:
		return
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = gap
	if body.global_position.distance_to(player.global_position) > 260.0:
		return
	var host: Node = get_tree().get_first_node_in_group("world")
	if host == null:
		return
	var shot := Node2D.new()
	shot.set_script(Shot)
	host.add_child(shot)
	shot.launch(body.global_position, player.global_position - body.global_position, power, int(body.get("side")))
