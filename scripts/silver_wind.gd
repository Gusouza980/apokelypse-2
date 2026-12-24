class_name SilverWind
extends Node2D

## A nevasca do Monte Prateado: poucos flocos, miúdos e translúcidos, num nó só, presos à vista. Na mata cai mansa, na gruta é pó de
## prata parado no ar, na encosta corre de lado e engrossa na rajada; no cume o ar para. `still`: 0 nevando, 1 suspenso (entrada do Red).

const MAX := 84
const BOX := Vector2(1240, 760)

var still := 0.0
var _w: Node
var _at := PackedVector2Array()
var _k := PackedFloat32Array()
var _v := Vector2.ZERO
var _n := 0.0


func setup(owner_: Node) -> void:
	_w = owner_
	name = "SilverWind"
	z_as_relative = false
	z_index = 5
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in MAX:
		_at.append(Vector2(rng.randf(), rng.randf()) * BOX)
		_k.append(rng.randf())


func _process(delta: float) -> void:
	var gust := 0.0
	var stage := SilverLayout.stage
	if "gust_t" in _w:
		if float(_w.get("gust_t")) > 0.0:
			gust = float(_w.get("gust_dir"))
		elif float(_w.get("gust_warn")) > 0.0:
			gust = 0.35 * float(_w.get("gust_dir"))
	var goal := Vector2.ZERO
	var many := 0.0
	match stage:
		SilverLayout.FOREST:
			goal = Vector2(-26, 62)
			many = 0.6
		SilverLayout.CAVE:
			goal = Vector2(5, 9)
			many = 0.3
		SilverLayout.SLOPE:
			goal = Vector2(-120, 60) if gust == 0.0 else Vector2(900.0 * gust, 90)
			many = 0.8 if gust == 0.0 else 1.0
		SilverLayout.SUMMIT:
			goal = Vector2(-10, 20)
			many = 0.35
	_v = _v.lerp(goal, minf(1.0, delta * 2.5))
	_n = move_toward(_n, many, delta * 0.5)
	for i in MAX:
		_at[i] += _v * (0.6 + 0.8 * _k[i]) * delta * (1.0 - still)
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var from := cam.get_screen_center_position() - BOX * 0.5
	var streak := clampf(_v.length() / 160.0, 0.0, 5.0)
	var d := _v.normalized() * 6.0
	var cave := SilverLayout.stage == SilverLayout.CAVE
	for i in int(_n * MAX):
		var p := Vector2(fposmod(_at[i].x - from.x, BOX.x), fposmod(_at[i].y - from.y, BOX.y)) + from
		p = (p * 0.5).round() * 2.0
		var s := 4.0 if _k[i] > 0.7 else 2.0
		var c := Color(1, 1, 1, 0.34 + 0.3 * _k[i]) if not cave else Color(0.95, 0.94, 0.90, 0.25 + 0.3 * absf(sin(float(i) + Time.get_ticks_msec() * 0.0012)))
		for q in int(1.0 + streak):
			draw_rect(Rect2(((p - d * float(q)) * 0.5).round() * 2.0, Vector2(s, s)), Color(c, c.a * (1.0 - 0.17 * float(q))))
