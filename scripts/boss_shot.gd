extends Node2D

## Tiro dos chefes. Para no muro e no Charmander.

var damage := 14.0
var cat := Stats.NONE
var _vel := Vector2.ZERO


func launch(from: Vector2, dir: Vector2, amount: float, side := Stats.NONE) -> void:
	global_position = from
	_vel = dir.normalized() * 180.0
	damage = amount
	cat = side
	queue_redraw()


func _process(delta: float) -> void:
	var nxt := global_position + _vel * delta
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map and map.has_method("solid") and bool(map.call("solid", nxt)):
		queue_free()
		return
	global_position = nxt
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("hurt") and global_position.distance_to(player.global_position) <= 20.0:
		player.hurt(damage, "Chefe", cat)
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 8.0, Color(0.98, 0.86, 0.25))
