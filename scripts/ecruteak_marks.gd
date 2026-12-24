class_name EcruteakMarks
extends EcruteakFall

## Desenho de chão do teatro de Ecruteak (J7), por baixo da horda: as rachaduras e a queda (EcruteakFall), os suportes da vela de mão
## e, na virada, onde cada biombo vai parar (a base tracejada e o vulto dele subindo) e que pedaços de piso vão virar falsos.

const EDGE: Array[Color] = [Color("100d20"), Color("e8c05c"), Color("fff0b0")]

var hands := PackedByteArray() ## 1: há vela no suporte
var next := -1 ## arrumação que vem; −1 fora do aviso
var near := 0.0 ## 0 a 1, quanto do aviso já passou
var _clock := 0.0
var _new_false: Array[Rect2] = []


func _init() -> void:
	super()
	name = "EcruteakMarks"
	hands.resize(EcruteakLayout.HANDS.size())
	hands.fill(1)


## Começa o aviso da arrumação `p`.
func warn(p: int) -> void:
	next = p
	near = 0.0
	_new_false.clear()
	for i in EcruteakLayout.FALSE.size():
		if (EcruteakLayout.FALSE_PLANS[i] >> p) & 1 == 1 and (EcruteakLayout.FALSE_PLANS[i] >> EcruteakLayout.plan) & 1 == 0:
			_new_false.append(Rect2(Vector2(EcruteakLayout.FALSE[i].position) * 32.0, Vector2(EcruteakLayout.FALSE[i].size) * 32.0))


func _process(delta: float) -> void:
	_clock += delta
	super(delta)


func _busy() -> bool:
	return next >= 0 or super()


func _draw() -> void:
	for i in hands.size():
		var at := Vector2(EcruteakLayout.HANDS[i]) * 32.0 + Vector2(16, 24)
		draw_texture_rect_region(BITS, Rect2(at - Vector2(34, 54), Vector2(64, 64)), Rect2(0, 40, 32, 32))
		if hands[i] == 0: # só o suporte: cobre a vela com o prato
			draw_texture_rect_region(BITS, Rect2(at - Vector2(34, 54), Vector2(64, 64)), Rect2(0, 40, 32, 32), Color(0.35, 0.35, 0.5, 0.75))
	if next >= 0:
		var beat := int(_clock * 8.0)
		for r in _new_false:
			_dashes(r.grow(-4.0), beat)
			for k in 3: # tábuas que se soltam
				var x := r.position.x + r.size.x * (k + 0.5) / 3.0
				var y := r.get_center().y + (4.0 if (beat + k) % 2 == 0 else 0.0)
				draw_rect(Rect2(x - 5, y - 20, 10, 40), EDGE[0])
				draw_rect(Rect2(x - 3, y - 18, 6, 36), EDGE[1 if near < 0.7 else 2])
		for i in (EcruteakLayout.SCREENS[next] as Array).size():
			var at := EcruteakLayout.screen_px(next, i)
			_dashes(Rect2(at.x - 98, at.y - 22, 196, 30), beat)
			var up := floorf(near * 6.0) / 6.0
			var reg := EcruteakArt.region(EcruteakArt.Piece.SCREEN_A + i % 3)
			var tall := roundf(46.0 * up)
			draw_texture_rect_region(EcruteakArt.ART, Rect2(at.x - 96, at.y - tall * 2.0, 192, tall * 2.0 + 4.0), Rect2(reg.position + Vector2(0, 12), Vector2(96, tall + 2.0)), Color(1, 1, 1, 0.55))
	super()


## Contorno tracejado que anda, em px de arte.
func _dashes(r: Rect2, beat: int) -> void:
	var c := EDGE[1 if beat % 4 < 2 or near < 0.6 else 2]
	draw_rect(r.grow(2.0), EDGE[0], false, 6.0)
	var x := r.position.x + (beat % 4) * 6.0
	while x < r.end.x:
		var w := minf(14.0, r.end.x - x)
		draw_rect(Rect2(x, r.position.y - 1, w, 4), c)
		draw_rect(Rect2(x, r.end.y - 3, w, 4), c)
		x += 24.0
	var y := r.position.y + (beat % 4) * 6.0
	while y < r.end.y:
		var h := minf(14.0, r.end.y - y)
		draw_rect(Rect2(r.position.x - 1, y, 4, h), c)
		draw_rect(Rect2(r.end.x - 3, y, 4, h), c)
		y += 24.0
