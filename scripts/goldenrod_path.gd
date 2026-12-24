class_name GoldenrodPath
extends RefCounted

## Trajetória do que rola e ricocheteia (Ginásio de Goldenrod, J5). A bola é um quadrado de meio lado `ball` contra retângulos: cada
## retângulo cresce `ball` px e a bola vira um ponto, que reflete no eixo do lado atingido. O contorno é um retângulo (`room`, a
## galeria) ou um disco (`round_r` > 0, a arena), por dentro. A mesma conta desenha o aviso e move a bola: o que se vê é o que
## acontece. Só é chamada na mira e em cada batida, nunca por entidade.

const NONE := -2 ## não bateu em nada (não acontece com contorno)
const EDGE := -1 ## bateu no contorno

var ball := 34.0
var room := Rect2()
var mid := Vector2.ZERO
var round_r := 0.0
var rects: Array[Rect2] = [] ## já crescidos
var on := PackedByteArray() ## 0: não conta (vitrine quebrada)

## Resultado de `solve`: pontos (o primeiro é a partida) e, para cada trecho, a peça atingida e o rumo depois da batida.
var points := PackedVector2Array()
var hits := PackedInt32Array()
var dirs := PackedVector2Array()
var _n := Vector2.ZERO
var _t := 0.0


func add(r: Rect2) -> int:
	rects.append(r.grow(ball))
	on.append(1)
	return rects.size() - 1


## O ponto cabe a bola?
func fits(p: Vector2) -> bool:
	if round_r > 0.0:
		if p.distance_squared_to(mid) > (round_r - ball) * (round_r - ball):
			return false
	elif not room.grow(-ball).has_point(p):
		return false
	for i in rects.size():
		if on[i] == 1 and rects[i].has_point(p):
			return false
	return true


## Traça `n` trechos a partir de `from` no rumo `dir`.
func solve(from: Vector2, dir: Vector2, n: int) -> void:
	points.clear()
	hits.clear()
	dirs.clear()
	points.append(from)
	var p := from
	var d := dir.normalized()
	for _k in n:
		var hit := _cast(p, d)
		p += d * _t
		points.append(p)
		hits.append(hit)
		d = (d - 2.0 * d.dot(_n) * _n).normalized()
		dirs.append(d)


## O primeiro lado no caminho: a peça, com a distância em `_t` e a normal em `_n`.
func _cast(p: Vector2, d: Vector2) -> int:
	var hit := NONE
	_t = INF
	if round_r > 0.0:
		var r := round_r - ball
		var o := p - mid
		var b := o.dot(d)
		_t = maxf(0.0, -b + sqrt(maxf(0.0, b * b - o.length_squared() + r * r)))
		_n = -(o + d * _t).normalized()
		hit = EDGE
	else:
		var box := room.grow(-ball)
		var tx := ((box.end.x if d.x > 0.0 else box.position.x) - p.x) / d.x if absf(d.x) > 0.00001 else INF
		var ty := ((box.end.y if d.y > 0.0 else box.position.y) - p.y) / d.y if absf(d.y) > 0.00001 else INF
		_t = maxf(0.0, minf(tx, ty))
		_n = Vector2(-signf(d.x), 0) if tx < ty else Vector2(0, -signf(d.y))
		hit = EDGE
	for i in rects.size():
		if on[i] == 0:
			continue
		var r := rects[i]
		var t0 := -INF
		var t1 := INF
		var side := Vector2.ZERO
		if absf(d.x) > 0.00001:
			var a := (r.position.x - p.x) / d.x
			var b := (r.end.x - p.x) / d.x
			t0 = minf(a, b)
			t1 = maxf(a, b)
			side = Vector2(-signf(d.x), 0)
		elif p.x <= r.position.x or p.x >= r.end.x:
			continue
		if absf(d.y) > 0.00001:
			var a := (r.position.y - p.y) / d.y
			var b := (r.end.y - p.y) / d.y
			if minf(a, b) > t0:
				t0 = minf(a, b)
				side = Vector2(0, -signf(d.y))
			t1 = minf(t1, maxf(a, b))
		elif p.y <= r.position.y or p.y >= r.end.y:
			continue
		# Só vale entrar: quem está encostado num lado ou saindo dele não bate de novo.
		if t1 > t0 and t0 > -0.01 and t0 < _t:
			_t = maxf(0.0, t0)
			_n = side
			hit = i
	return hit


## Tira o ponto de dentro das peças, pelo lado mais perto (quem parou encostado).
func nudge(p: Vector2) -> Vector2:
	for _k in 4:
		var moved := false
		for i in rects.size():
			if on[i] == 0 or not rects[i].grow(-0.5).has_point(p):
				continue
			var r := rects[i]
			var w := p.x - r.position.x
			var e := r.end.x - p.x
			var n := p.y - r.position.y
			var s := r.end.y - p.y
			var m := minf(minf(w, e), minf(n, s))
			if m == w:
				p.x = r.position.x
			elif m == e:
				p.x = r.end.x
			elif m == n:
				p.y = r.position.y
			else:
				p.y = r.end.y
			moved = true
		if not moved:
			break
	if round_r > 0.0:
		return mid + (p - mid).limit_length(round_r - ball)
	var box := room.grow(-ball)
	return p.clamp(box.position, box.end)
