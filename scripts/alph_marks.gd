class_name AlphMarks
extends Node2D

## Desenho das palavras das Ruínas de Alph (dois nós para tudo): no chão, as lajes de letra com a areia por cima, as letras da
## maldição e as sombras das pedras; por cima da horda, o farol da letra seguinte, os Unown em voo e as pedras caindo. Só lê o
## AlphWords.

const STEPS := 12.0
const SEE := Vector2(760, 470) ## meia vista com folga
const ROCK_H := 520.0

var _w: AlphWords
var _over: Node2D
var _clock := 0.0
var _beat := -1
var _tint := PackedColorArray() ## luz das tochas em cada laje


func setup(words: AlphWords) -> void:
	_w = words
	z_index = -5 # sobre o terreno, sob as peças do mapa
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for d in AlphLayout.DIALS.size():
		for k in AlphLayout.SLABS:
			var t := AlphLayout.tile_of(AlphLayout.slab(d, k))
			_tint.append(Color(0.86, 0.80, 0.86).lerp(Color(1.05, 1.14, 1.32), float(AlphArt.light(t.x, t.y)) / 255.0))
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_as_relative = false
	_over.z_index = 3
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.draw.connect(_draw_over)
	add_child(_over)


func _process(delta: float) -> void:
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	queue_redraw()
	_over.queue_redraw()


func _center() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player.global_position if player != null else Vector2.INF


func _sees(at: Vector2, p: Vector2) -> bool:
	return absf(at.x - p.x) < SEE.x and absf(at.y - p.y) < SEE.y


func _draw() -> void:
	var p := _center()
	var next := _w.next_slab()
	var dim := Color(0.70, 0.66, 0.70) if _w.asleep() else Color.WHITE
	for d in AlphLayout.DIALS.size():
		for k in AlphLayout.SLABS:
			var at := AlphLayout.slab(d, k)
			if not _sees(at, p):
				continue
			var n := AlphGlyphs.index_of(AlphLayout.LETTERS[k])
			var j := d * AlphLayout.SLABS + k
			var tint := _tint[j]
			var lit := _w.is_lit(d, k)
			var wanted := d == _w.dial and k == next
			if lit or wanted:
				var blink := wanted and (_beat / 3) % 2 == 0
				AlphGlyphs.slab(self, AlphGlyphs.STONE_LIT, 0, at)
				AlphGlyphs.letter(self, n, AlphGlyphs.CARVED if blink else AlphGlyphs.LIT, at)
			else:
				AlphGlyphs.slab(self, (d + k) % 3, 1, at, tint * dim)
				AlphGlyphs.letter(self, n, AlphGlyphs.CARVED, at, 2.0, tint * dim)
			var level := _w.sand[j]
			if level > 0.12:
				var gone := _w.sweeping() if d == _w.dial and k == _w.pressed else 0.0
				var col := clampi(ceili(level * 4.0 * (1.0 - gone)) - 1, 0, 3)
				AlphGlyphs.slab(self, AlphGlyphs.SAND + col, 0, at, tint)
			if wanted:
				AlphGlyphs.frame(self, at, 58.0, AlphGlyphs.INK, AlphGlyphs.BLUE[2], _beat / 2)
	_draw_curse()
	for i in _w.rock_at.size():
		shadow(self, _w.rock_at[i], 56.0, 1.0 - clampf(_w.rock_t[i] / 1.1, 0.0, 1.0), _beat)


## Letras da maldição: contorno tracejado onde a letra vai cair; escrita, a laje em brasa com a moldura.
func _draw_curse() -> void:
	if _w.curse < 0:
		return
	var word := AlphWords.CURSES[_w.curse]
	for k in _w.curse_at.size():
		var at := _w.curse_at[k]
		if k < _w.curse_n:
			AlphGlyphs.slab(self, AlphGlyphs.STONE_EMBER, 0, at)
			AlphGlyphs.letter(self, AlphGlyphs.index_of(word[k]), AlphGlyphs.EMBER, at)
			AlphGlyphs.frame(self, at, 58.0, AlphGlyphs.INK, AlphGlyphs.EMBERS[3], _beat / 2)
		else:
			AlphGlyphs.letter(self, AlphGlyphs.index_of(word[k]), AlphGlyphs.SHADOW, at, 2.0, Color(1, 1, 1, 0.5))
			AlphGlyphs.frame(self, at, 46.0, Color(AlphGlyphs.INK, 0.5), AlphGlyphs.EMBERS[1], _beat / 2)


## Sombra de pedra: o disco inteiro é a área que fere; o miolo cresce até fechar. Listras na borda: não é só cor.
static func shadow(on: CanvasItem, at: Vector2, r: float, k: float, beat: int) -> void:
	var grow := roundf(r * k * 0.25) * 4.0
	for y in range(-int(r / 4.0), int(r / 4.0) + 1):
		var py := y * 4.0
		var w := roundf(sqrt(maxf(0.0, r * r - py * py)) * 0.5) * 2.0
		on.draw_rect(Rect2(at + Vector2(-w, py), Vector2(w * 2.0, 4)), Color(0.10, 0.03, 0.05, 0.42))
		var g := roundf(sqrt(maxf(0.0, grow * grow - py * py)) * 0.5) * 2.0
		if g > 0.0:
			on.draw_rect(Rect2(at + Vector2(-g, py), Vector2(g * 2.0, 4)), Color(0.06, 0.02, 0.03, 0.55))
	for s in 28:
		if (s + beat / 2) % 4 == 3:
			continue
		var q := ((at + Vector2.from_angle(TAU * s / 28.0) * r) * 0.5).round() * 2.0
		on.draw_rect(Rect2(q - Vector2(5, 5), Vector2(12, 10)), AlphGlyphs.INK)
		on.draw_rect(Rect2(q - Vector2(3, 3), Vector2(8, 6)), AlphGlyphs.EMBERS[3 if s % 2 == 0 else 2])


func _draw_over() -> void:
	var p := _center()
	var next := _w.next_slab()
	if next >= 0:
		var at := AlphLayout.slab(_w.dial, next)
		if _sees(at, p):
			AlphGlyphs.beacon(_over, at, AlphGlyphs.index_of(AlphLayout.LETTERS[next]), AlphGlyphs.LIT, AlphGlyphs.INK, AlphGlyphs.BLUE[2], _clock)
	if _w.curse >= 0:
		var word := AlphWords.CURSES[_w.curse]
		var each := float(_w.letter_s())
		for k in _w.curse_at.size():
			var u := clampf((_w.curse_t - each * k) / each, 0.0, 1.0)
			var n := AlphGlyphs.index_of(word[k])
			if k < _w.curse_n: # escrita: o Unown paira sobre a letra dele
				var hover := roundf(sin(_clock * 3.0 + k) * 3.0) * 2.0
				AlphGlyphs.letter(_over, n, AlphGlyphs.ALIVE if (_beat + k * 7) % 30 > 2 else AlphGlyphs.BLINK, _w.curse_at[k] + Vector2(0, -74 + hover))
			elif u > 0.0:
				var e := u * u * (3.0 - 2.0 * u)
				var at := _w.curse_from[k].lerp(_w.curse_at[k], e) + Vector2(0, -90.0 * sin(PI * u) - 74.0 * (1.0 - maxf(0.0, u - 0.85) / 0.15))
				AlphGlyphs.letter(_over, n, AlphGlyphs.ALIVE, (at * 0.5).round() * 2.0)
	for i in _w.rock_at.size():
		var t := _w.rock_t[i]
		if t < 0.4:
			block(_over, _w.rock_at[i] + Vector2(0, -roundf(ROCK_H * t / 0.4 * 0.25) * 4.0))


## Aduela do teto.
static func block(on: CanvasItem, at: Vector2) -> void:
	on.draw_rect(Rect2(at + Vector2(-34, -56), Vector2(68, 60)), Color("2a1a18"))
	on.draw_rect(Rect2(at + Vector2(-30, -52), Vector2(60, 26)), Color("d8b27a"))
	on.draw_rect(Rect2(at + Vector2(-30, -52), Vector2(60, 4)), Color("f0d6a2"))
	on.draw_rect(Rect2(at + Vector2(-30, -26), Vector2(60, 26)), Color("946a45"))
	on.draw_rect(Rect2(at + Vector2(6, -46), Vector2(4, 16)), Color("6e4a34"))
	on.draw_rect(Rect2(at + Vector2(-18, -16), Vector2(4, 12)), Color("4a3026"))
