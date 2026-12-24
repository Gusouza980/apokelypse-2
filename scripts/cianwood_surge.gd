class_name CianwoodSurge
extends Node2D

## O que se vê da enxurrada de Cianwood (J8) além do piso: por cima da horda, a crista da onda, os respingos e as setas que correm nas
## margens durante o aviso; por baixo dela (`_low`), a carga presa no leito, o rastro de quem a água leva e o anel da alavanca.
## Só lê o estado de CianwoodSluice. Vagas fixas, sem nó por efeito.

const WAVE := preload("res://assets/maps/cianwood_wave.png")
const SPLASHES := 40
const SPLASH_S := 0.36
const TOSS_S := 0.7
const INK := Color("181620")
const LIT := Color("fff2b4")
const COLD := Color("9ce0dc")
const BANK := 3.0 ## tiles do meio do leito à seta da margem

var _ev: CianwoodSluice
var _low: Node2D
var _clock := 0.0
var _n := 0
var _at := PackedVector2Array()
var _age := PackedFloat32Array()
var _soft := PackedByteArray() ## 1: só o rastro no chão
var _toss := 1.0e9 ## s da carga no ar
var _toss_from := Vector2.ZERO
var _toss_to := Vector2.ZERO
var _toss_kind := 0


func setup(ev: CianwoodSluice) -> void:
	_ev = ev
	name = "CianwoodSurge"
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_at.resize(SPLASHES)
	_age.resize(SPLASHES)
	_soft.resize(SPLASHES)
	_low = Node2D.new()
	_low.z_as_relative = false
	_low.z_index = -3
	_low.draw.connect(_draw_low)
	add_child(_low)


func splash(p: Vector2) -> void:
	_add(p, 0)


func wake(p: Vector2) -> void:
	_add(p, 1)


func _add(p: Vector2, soft: int) -> void:
	if _n >= SPLASHES:
		return
	_at[_n] = p.round()
	_age[_n] = 0.0
	_soft[_n] = soft
	_n += 1


func toss(from: Vector4, to: Vector2, kind: int) -> void:
	_toss = 0.0
	_toss_from = Vector2(from.x, from.y)
	_toss_to = to
	_toss_kind = kind
	splash(_toss_from)


func _process(delta: float) -> void:
	_clock += delta
	_toss += delta
	var i := _n - 1
	while i >= 0:
		_age[i] += delta
		if _age[i] >= SPLASH_S:
			_n -= 1
			_at[i] = _at[_n]
			_age[i] = _age[_n]
			_soft[i] = _soft[_n]
		i -= 1
	queue_redraw()
	_low.queue_redraw()


func _draw() -> void:
	for b in CianwoodSluice.BEDS:
		if _ev.phase[b] == CianwoodSluice.WARN:
			_banks(b)
		elif _ev.phase[b] == CianwoodSluice.FLOOD and _ev.front[b] < CianwoodLayout.total[b]:
			_crest(b)
	for i in _n:
		if _soft[i] == 0:
			_drop(self, i)
	if _toss < TOSS_S:
		var k := _toss / TOSS_S
		var p := _toss_from.lerp(_toss_to, k) - Vector2(0, sin(k * PI) * 90.0)
		draw_texture_rect_region(CianwoodArt.BITS, Rect2((p - Vector2(32, 52)).round(), Vector2(64, 64)), Rect2(_toss_kind * 32, 0, 32, 32))


func _drop(on: Node2D, i: int) -> void:
	var f := mini(2, int(_age[i] / SPLASH_S * 3.0))
	var size := Vector2(64, 64) if _soft[i] == 0 else Vector2(64, 24)
	on.draw_texture_rect_region(CianwoodArt.BITS, Rect2(_at[i] - Vector2(32, 56 if _soft[i] == 0 else 12), size), Rect2(96 + f * 32, 0 if _soft[i] == 0 else 20, 32, 32 if _soft[i] == 0 else 12))


## A onda vira com o leito: de frente quando desce, de lado nos trechos deitados.
func _crest(b: int) -> void:
	var g := CianwoodLayout.at(b, _ev.front[b])
	var f := int(_clock * 11.0) & 3
	var small := 0.75 if _ev.power[b] < 2.0 else 1.0
	if absf(g.w) >= absf(g.z):
		var h := 96.0 * small
		draw_texture_rect_region(WAVE, Rect2((Vector2(g.x - 96, g.y - h * 0.86)).round(), Vector2(192, h)), Rect2(f * 96, 0, 96, 48))
	else:
		var w := 128.0
		var x := g.x - w * 0.72 if g.z > 0.0 else g.x - w * 0.28
		draw_texture_rect_region(WAVE, Rect2(Vector2(x, g.y - 94).round(), Vector2(w if g.z > 0.0 else -w, 184)), Rect2(f * 64, 48, 64, 92))


## Setas de pedra que acendem uma atrás da outra, nas duas margens: dizem o rumo mesmo com a horda por cima do leito.
func _banks(b: int) -> void:
	var run := fmod(_clock * 9.0, 4.0)
	var s := 1.0
	while s < CianwoodLayout.total[b]:
		var g := CianwoodLayout.at(b, s)
		var d := Vector2(g.z, g.w)
		var lit := absf(fposmod(s * 0.5 - run, 4.0) - 2.0) < 0.8
		var side := Vector2(-d.y, d.x) * BANK * 32.0
		_arrow(Vector2(g.x, g.y) + side, d, lit)
		_arrow(Vector2(g.x, g.y) - side, d, lit)
		s += 2.0


func _arrow(p: Vector2, d: Vector2, lit: bool) -> void:
	p = p.round()
	var n := Vector2(-d.y, d.x)
	var size := 1.0 if lit else 0.72
	for pass_ in 2:
		var grow := 5.0 if pass_ == 0 else 0.0
		var c := INK if pass_ == 0 else (LIT if lit else COLD)
		for e in range(-4, 5):
			var q := (p + (n * e * 3.0 - d * absf(e) * 3.0) * size).round()
			draw_rect(Rect2(q - Vector2(grow, grow) * 0.5 - Vector2(2, 2), Vector2(5 + grow, 5 + grow)), c)


func _draw_low() -> void:
	for b in CianwoodSluice.BEDS:
		if _ev.cargo[b] >= 0:
			var s: float = _ev.riding[b] if _ev.riding[b] >= 0.0 else _ev.berth(b)
			var g := CianwoodLayout.at(b, s)
			var bob := 0.0 if _ev.riding[b] < 0.0 else sin(_clock * 14.0) * 4.0
			var p := Vector2(g.x, g.y + bob).round()
			for k in 5: # sombra em degraus, sem borda redonda
				_low.draw_rect(Rect2(p.x - 26 + k * 2, p.y - 2 + k * 2, 52 - k * 4, 2), Color(INK, 0.45))
			_low.draw_texture_rect_region(CianwoodArt.BITS, Rect2(p - Vector2(32, 58), Vector2(64, 64)), Rect2(_ev.cargo[b] * 32, 0, 32, 32))
	for i in _n:
		if _soft[i] == 1:
			_drop(_low, i)
	if _ev.lever >= 0:
		var at := CianwoodLayout.lever_px(_ev.lever) + Vector2(0, 2)
		for k in 16:
			var q := (at + Vector2.from_angle(-PI * 0.5 + (k + 0.5) * TAU / 16.0) * Vector2(52, 26)).round()
			var on := (k + 0.5) / 16.0 < _ev.hold
			_low.draw_rect(Rect2(q - Vector2(5, 4), Vector2(10, 8)), INK)
			_low.draw_rect(Rect2(q - Vector2(3, 2), Vector2(6, 4)), LIT if on else Color("5c98bc"))
