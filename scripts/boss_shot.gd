extends Node2D

## Tiro dos chefes. Para no muro e no Charmander.

const PX := 2.0
const GRID_X0 := -14
const GRID_X1 := 7
const GRID_Y0 := -7
const GRID_Y1 := 7
const GRID_W := GRID_X1 - GRID_X0 + 1
const GRID_H := GRID_Y1 - GRID_Y0 + 1

const COL_OUTLINE := Color(0.18, 0.03, 0.04)
const COL_CRIMSON := Color(0.86, 0.16, 0.10)
const COL_ORANGE := Color(1.0, 0.48, 0.10)
const COL_GOLD := Color(1.0, 0.86, 0.24)
const COL_CORE := Color(1.0, 0.98, 0.86)
const COL_SPARK_A := Color(1.0, 0.90, 0.36, 0.92)
const COL_SPARK_B := Color(1.0, 0.42, 0.14, 0.78)

var damage := 14.0
var cat := Stats.NONE
var _vel := Vector2.ZERO
var _time := 0.0
var _mask := PackedByteArray()


func _init() -> void:
	_mask.resize(GRID_W * GRID_H)


func _ready() -> void:
	z_index = 5 if SiteTheme.current().dark > 0.0 else 2


func launch(from: Vector2, dir: Vector2, amount: float, side := Stats.NONE) -> void:
	global_position = from
	_vel = dir.normalized() * 180.0
	damage = amount
	cat = side
	_time = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	var nxt := global_position + _vel * delta
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map and map.has_method("solid") and bool(map.call("solid", nxt)):
		queue_free()
		return
	global_position = nxt
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and player.has_method("hurt") and global_position.distance_to(player.global_position) <= 20.0:
		player.hurt(damage, "Chefe", cat, -1, -1, Balance.boss_true_frac)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _mask.size() != GRID_W * GRID_H:
		_mask.resize(GRID_W * GRID_H)
	_mask.fill(0)

	var ang := _vel.angle() if _vel.length_squared() > 0.001 else 0.0
	draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)

	var pulse := 0.5 + 0.5 * sin(_time * 16.0)
	var r_orb := 3.6 + 0.45 * sin(_time * 16.0)
	var r_orb2 := r_orb * r_orb
	var r_core2 := pow(1.7 + 0.35 * pulse, 2.0)
	var spin := _time * 7.5
	var sc := cos(spin)
	var ss := sin(spin)
	var flame_step := _time * 22.0

	for y in range(1, GRID_H - 1):
		var gy := GRID_Y0 + y
		var fy := float(gy)
		for x in range(1, GRID_W - 1):
			var gx := GRID_X0 + x
			var fx := float(gx)
			var inside := (fx * fx + fy * fy) <= r_orb2
			if not inside:
				var rx := absf(fx * sc + fy * ss)
				var ry := absf(-fx * ss + fy * sc)
				inside = minf(rx + ry * 2.2, ry + rx * 2.2) <= 5.0
			if not inside and fx <= 0.0 and fx >= -10.0:
				var t := -fx / 10.0
				var wob := sin(fx * 0.75 + flame_step) * 0.9 * t
				inside = absf(fy - wob) <= 3.0 * (1.0 - t * 0.85)
			if inside:
				_mask[y * GRID_W + x] = 1

	var frm := int(floor(_time * 16.0))
	for y in range(1, GRID_H - 1):
		var gy := GRID_Y0 + y
		var fy := float(gy)
		var row := y * GRID_W
		for x in range(1, GRID_W - 1):
			var gx := GRID_X0 + x
			var fx := float(gx)
			var idx := row + x
			var rect := Rect2(fx * PX - 1.0, fy * PX - 1.0, PX, PX)
			if _mask[idx] == 1:
				var d2 := fx * fx + fy * fy
				var rx := absf(fx * sc + fy * ss)
				var ry := absf(-fx * ss + fy * sc)
				var col := COL_CRIMSON
				if d2 <= r_core2:
					col = COL_CORE
				elif d2 <= 8.41 or minf(rx + ry * 2.5, ry + rx * 2.5) <= 3.6:
					col = COL_GOLD
				elif fx >= -4.5:
					col = COL_ORANGE
				draw_rect(rect, col)
			elif _mask[idx - 1] == 1 or _mask[idx + 1] == 1 or _mask[idx - GRID_W] == 1 or _mask[idx + GRID_W] == 1:
				draw_rect(rect, COL_OUTLINE)
			elif gx <= -4 and absi(gy) <= 4:
				var h := absi((gx * 73 + gy * 139 + frm * 31) ^ (gx * 19 + gy * 53)) % 97
				if h < 10:
					draw_rect(rect, COL_SPARK_A if h < 4 else COL_SPARK_B)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
