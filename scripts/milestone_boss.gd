extends Node

## Tiro do chefe de minuto. O corpo é um selvagem com a folha do Pikachu.

var _cd := 2.2
var _every := 2.2
var _dmg := 34.0

const Shot := preload("res://scripts/boss_shot.gd")


func setup(amount: float, cd_mul := 1.0) -> void:
	_dmg = amount
	_every = 2.2 * cd_mul
	_cd = _every


func _process(delta: float) -> void:
	var body := get_parent() as Node2D
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if body == null or player == null:
		return
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = _every
	if body.global_position.distance_to(player.global_position) > 260.0:
		return
	var host: Node = get_tree().get_first_node_in_group("world")
	if host == null:
		return
	var shot := Node2D.new()
	shot.set_script(Shot)
	host.add_child(shot)
	var aim := player.global_position - body.global_position
	shot.launch(body.global_position, aim, _dmg, int(body.get("side")))
