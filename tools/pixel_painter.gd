extends SceneTree

## Primitivas para pintar atlas offline, em pixels de arte.
var atlas: Image
var clip := Rect2i(-48, -58, 96, 80)
var origin := Vector2i.ZERO
var rng := RandomNumberGenerator.new()


func dot(x: int, y: int, ink: Color) -> void:
	if not clip.has_point(Vector2i(x, y)):
		return
	var u := origin.x + x
	var v := origin.y + y
	atlas.set_pixel(u, v, atlas.get_pixel(u, v).blend(ink))


func box(x: int, y: int, w: int, h: int, ink: Color) -> void:
	for j in range(y, y + h):
		for i in range(x, x + w):
			dot(i, j, ink)


func line(x: int, y: int, x1: int, y1: int, ink: Color) -> void:
	var n := maxi(1, maxi(absi(x1 - x), absi(y1 - y)))
	for k in n + 1:
		var t := float(k) / n
		dot(roundi(lerpf(x, x1, t)), roundi(lerpf(y, y1, t)), ink)


func oval(x: int, y: int, w: int, h: int, ink: Color, glow := false) -> void:
	for j in range(-h, h + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (h * h)
			if d <= 1.0:
				dot(x + i, y + j, Color(ink, ink.a * (1.0 - d) * (1.0 - d)) if glow else ink)


func polygon(x: int, y: int, pts: PackedVector2Array, ink: Color) -> void:
	var bounds := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bounds = bounds.expand(p)
	for j in range(int(bounds.position.y), int(bounds.end.y) + 1):
		for i in range(int(bounds.position.x), int(bounds.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(i, j), pts):
				dot(x + i, y + j, ink)
