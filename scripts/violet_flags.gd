class_name VioletFlags
extends Node2D

## O que o vento mexe no Ginásio de Violet, num nó só, por cima de quem anda: o pano das birutas (murcho na calma, esticado no
## rumo da corrente dela), os cordões de bandeirolas entre as birutas de uma mesma boca e as penas que correm nas correntes acesas.
## Só desenho; o vento é do VioletWind.

const VIEW := Vector2(720, 440) ## meia vista com folga
const CLOTH: Array[Color] = [Color("dc6650"), Color("f6fafc")]
const DARK := Color("2a2140")
const PENNANT: Array[Color] = [Color("7269c4"), Color("ffd880"), Color("54a9a8"), Color("dc6650")]
const FEATHER: Array[Color] = [Color("ffffff"), Color("a09be2"), Color("fbeecb")]

var _wind: VioletWind
var _socks: Array[Vector3] = [] ## pé e eixo da corrida mais próxima
var _pairs: Array[Vector2i] = []


func setup(wind: VioletWind) -> void:
	_wind = wind
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for p in VioletArt.PLACED:
		if p.z != VioletArt.Piece.SOCK:
			continue
		var axis := VioletLayout.H
		var best := INF
		for l in VioletLayout.LANES.size():
			var r := VioletLayout.px(VioletLayout.LANES[l])
			var at := Vector2(p.x, p.y)
			var d := at.distance_to(at.clamp(r.position, r.end))
			if d < best:
				best = d
				axis = VioletLayout.AXIS[l]
		_socks.append(Vector3(p.x, p.y, axis))
	for i in range(0, 16, 2): # as oito bocas do centro têm biruta dos dois lados
		_pairs.append(Vector2i(i, i + 1))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or _wind == null:
		return
	var p := player.global_position
	var t := Time.get_ticks_msec() * 0.001
	for pair in _pairs:
		var a := _socks[pair.x]
		var b := _socks[pair.y]
		if absf((a.x + b.x) * 0.5 - p.x) < VIEW.x + 130.0 and absf((a.y + b.y) * 0.5 - p.y) < VIEW.y + 130.0:
			_string(Vector2(a.x, a.y - VioletArt.SOCK_TOP), Vector2(b.x, b.y - VioletArt.SOCK_TOP), _wind.sense(int(a.z)), int(a.z), t)
	for s in _socks:
		if absf(s.x - p.x) < VIEW.x and absf(s.y - p.y) < VIEW.y:
			_sock(Vector2(s.x, s.y - VioletArt.SOCK_TOP), _wind.sense(int(s.z)), int(s.z), t)
	for l in _wind.rects.size():
		var g := _wind.gust(VioletLayout.AXIS[l])
		if absf(g) > 0.2 and _wind.rects[l].grow(200.0).intersects(Rect2(p - VIEW, VIEW * 2.0)):
			_feathers(_wind.rects[l], VioletLayout.AXIS[l], g, _wind.run_px(VioletLayout.AXIS[l]), p, l)


## Pano da biruta: seis gomos listrados que afinam. `s`: −1 a 1, com o rumo; 0 é murcho.
func _sock(top: Vector2, s: float, axis: int, t: float) -> void:
	var k := absf(s)
	var to := Vector2(signf(s), 0.12) if axis == VioletLayout.H else Vector2(0.42, signf(s))
	var dir := Vector2(0.12, 1.0).lerp(to, k).normalized()
	var at := top
	for i in 6:
		var wave := sin(t * (4.0 + 9.0 * k) - i * 0.9) * (1.0 + 3.0 * k) * float(i) / 5.0
		var n := dir.orthogonal()
		var c := ((at + n * wave) * 0.5).round() * 2.0
		var w := 22.0 - i * 2.0 - (1.0 - k) * 4.0
		var box := Vector2(absf(n.x) * w + absf(dir.x) * 12.0, absf(n.y) * w + absf(dir.y) * 12.0)
		box = (box * 0.5).round() * 2.0
		draw_rect(Rect2(c - box * 0.5 - Vector2(2, 2), box + Vector2(4, 4)), DARK)
		at += dir * lerpf(7.0, 12.0, k)
	at = top
	for i in 6:
		var wave := sin(t * (4.0 + 9.0 * k) - i * 0.9) * (1.0 + 3.0 * k) * float(i) / 5.0
		var n := dir.orthogonal()
		var c := ((at + n * wave) * 0.5).round() * 2.0
		var w := 22.0 - i * 2.0 - (1.0 - k) * 4.0
		var box := Vector2(absf(n.x) * w + absf(dir.x) * 12.0, absf(n.y) * w + absf(dir.y) * 12.0)
		box = (box * 0.5).round() * 2.0
		var tone := CLOTH[i % 2]
		draw_rect(Rect2(c - box * 0.5, box), tone)
		draw_rect(Rect2(c + Vector2(-box.x * 0.5, box.y * 0.5 - 4.0), Vector2(box.x, 4)), tone.darkened(0.24))
		at += dir * lerpf(7.0, 12.0, k)


func _string(a: Vector2, b: Vector2, s: float, axis: int, t: float) -> void:
	var n := 12
	var blow := Vector2(s, 0.0) if axis == VioletLayout.H else Vector2(0.0, s)
	for i in n + 1:
		var k := float(i) / n
		var at := a.lerp(b, k) + Vector2(0, sin(PI * k) * 14.0) + blow * sin(PI * k) * 14.0
		at = (at * 0.5).round() * 2.0
		draw_rect(Rect2(at, Vector2(4, 2)), DARK)
		if i == 0 or i == n:
			continue
		var tip := Vector2(0, 14).lerp(blow * 16.0 + Vector2(0, 5), absf(s)) + Vector2(sin(t * 7.0 + i * 1.7), cos(t * 6.0 + i)) * (1.0 + 2.0 * absf(s))
		for j in 4:
			var c := ((at + tip * (j / 3.0)) * 0.5).round() * 2.0
			var w := 10.0 - j * 2.0
			draw_rect(Rect2(c - Vector2(w * 0.5, 0), Vector2(w, 5)), PENNANT[i % 4] if j > 0 else PENNANT[i % 4].darkened(0.3))


func _feathers(r: Rect2, axis: int, g: float, run: float, p: Vector2, l: int) -> void:
	var flat := axis == VioletLayout.H
	var length := r.size.x if flat else r.size.y
	var wide := (r.size.y if flat else r.size.x) - 24.0
	var n := int(length / 46.0)
	for i in n:
		var key := PmdHash.unit(i, l, 77)
		var u := fposmod(key * length + i * 46.0 + run * (0.8 + key * 0.5), length)
		var v := 12.0 + fposmod(key * 977.0, 1.0) * wide + sin(u * 0.03 + i) * 8.0
		var at := r.position + (Vector2(u, v) if flat else Vector2(v, u))
		if absf(at.x - p.x) > VIEW.x or absf(at.y - p.y) > VIEW.y:
			continue
		at = (at * 0.5).round() * 2.0
		var c := FEATHER[i % 3]
		var turn := sin(u * 0.05 + i * 2.0) > 0.0
		var long := Vector2(12, 4) if flat == turn or absf(g) > 0.9 and flat else Vector2(4, 12)
		draw_rect(Rect2(at - long * 0.5 + Vector2(2, 2), long), Color(DARK, 0.55))
		draw_rect(Rect2(at - long * 0.5, long), c)
		draw_rect(Rect2(at - long * 0.5, Vector2(2, 2)), DARK)
