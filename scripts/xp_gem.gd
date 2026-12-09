extends Node2D

## Cristal de experiência. Dentro do ímã, voa até o Pokémon.

const Icon := preload("res://scripts/pixel_icon.gd")

var value: int = 4
var pulled: bool = false
var _vel := Vector2.ZERO


func setup(amount: int) -> void:
	value = amount
	add_to_group("pickup")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var magnet := 78.0
	var got_magnet: Variant = player.get("magnet")
	if got_magnet != null:
		magnet = float(got_magnet)
	var aim := player.global_position - global_position
	var dist := aim.length()
	if pulled or dist < magnet:
		pulled = true
		var safe := maxf(dist, 1.0)
		var pull := 240.0 + 1400.0 / safe
		var wish := aim / safe * pull
		_vel = wish + (_vel - wish) * exp(-7.0 * delta)
		global_position += _vel * delta
	if dist < 16.0:
		_collect(player)


func _collect(player: Node2D) -> void:
	Sfx.ui(Sfx.XP)
	var xp_mul := 1.0
	var got_mul: Variant = player.get("xp_mul")
	if got_mul != null:
		xp_mul = float(got_mul)
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("add_xp"):
		var mode_xp := 1.25
		var cfg := get_tree().root.get_node_or_null("RunConfig")
		if cfg and cfg.has_method("xp_mul"):
			mode_xp = float(cfg.call("xp_mul"))
		run.add_xp(float(value) * mode_xp * xp_mul)
	queue_free()


func _draw() -> void:
	var size := 22.0 if value >= 20 else 16.0
	draw_texture_rect(Icon.texture("crystal"), Rect2(-size * 0.5, -size * 0.5, size, size), false)
