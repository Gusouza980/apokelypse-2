extends SceneTree

## Pinta a arte do acampamento da tela inicial (plano acampamento-inicio, T2) em
## assets/camp/*.png. Pixel art em px de arte (o jogo desenha com PX = 2), luz de
## cima-esquerda como as árvores (tree_painter.gd), contorno escuro de 1 px.
## Uso: godot --headless --path . -s tools/paint_camp.gd && godot --headless --path . --import
## Os PNGs podem ser trocados por arte feita à mão, com o mesmo nome e tamanho.

const OUT := "res://assets/camp/"
const OUTLINE := Color("#1a120c")
const WOOD: Array[Color] = [Color("#3b2414"), Color("#5a3a20"), Color("#7a5230"), Color("#9c6d40"), Color("#c08f5a")]
const RING: Array[Color] = [Color("#8a6236"), Color("#b58a55"), Color("#d8b47c")]
const CANVAS: Array[Color] = [Color("#5c5040"), Color("#857558"), Color("#ac9d77"), Color("#cfc19a"), Color("#ebe1bd")]
const STONE: Array[Color] = [Color("#3a3f46"), Color("#5e6670"), Color("#7f8893"), Color("#a1aab4")]
const RED: Array[Color] = [Color("#5e1818"), Color("#982622"), Color("#cc3d33"), Color("#ee7458")]
const PURPLE: Array[Color] = [Color("#3a2660"), Color("#5a3a8a"), Color("#7f5bb8"), Color("#a585d8")]
const CREAM: Array[Color] = [Color("#a89a78"), Color("#d8cca6"), Color("#f4ecd0")]
const METAL: Array[Color] = [Color("#2a2e36"), Color("#4a5160"), Color("#7a8494"), Color("#b8c2d0")]
const GLASS: Array[Color] = [Color("#2c5670"), Color("#4f8fae"), Color("#8cc8e0"), Color("#e6f8ff")]
const PAPER: Array[Color] = [Color("#b9ae8c"), Color("#ddd4b4"), Color("#f4eed8")]
const ASH := Color("#2a2420")
const ROPE := Color("#c9a46a")
const PIN := Color("#d9443a")

var img: Image


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("campfire", _campfire())
	_save("log_seat", _log_seat())
	_save("tent_research", _tent())
	_save("tent_research_open", _tent_open())
	_save("stall_kecleon", _stall())
	_save("notice_board", _board())
	_save("notice_board_new", _board_new())
	_save("book_stump", _book_stump())
	_save("gacha_machine", _gacha())
	_save("crate", _crate())
	_save("barrel", _barrel())
	_save("sign_soon", _sign())
	print("PAINT_CAMP_OK")
	quit()


func _save(name: String, out: Image) -> void:
	var err := out.save_png(OUT + name + ".png")
	if err != OK:
		push_error("nao salvou %s" % name)


# ---------------------------------------------------------------- primitivas

func _new(w: int, h: int) -> void:
	img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))


func _px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			_px(x + i, y + j, c)


func _hline(x0: int, x1: int, y: int, c: Color) -> void:
	for x in range(x0, x1 + 1):
		_px(x, y, c)


func _vline(x: int, y0: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		_px(x, y, c)


func _line(a: Vector2i, b: Vector2i, c: Color, thick: int = 1) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for s in n + 1:
		var t := float(s) / float(maxi(1, n))
		var p := Vector2(a).lerp(Vector2(b), t)
		for o in thick:
			_px(int(round(p.x)), int(round(p.y)) + o, c)


func _ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var dx := (float(x) + 0.5 - cx) / rx
			var dy := (float(y) + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_px(x, y, c)


## Esfera com luz de cima-esquerda, quantizada na rampa (como as copas do tree_painter).
func _ball(cx: float, cy: float, r: float, ramp: Array[Color]) -> void:
	for y in range(int(cy - r) - 1, int(cy + r) + 2):
		for x in range(int(cx - r) - 1, int(cx + r) + 2):
			var dx := (float(x) + 0.5 - cx) / r
			var dy := (float(y) + 0.5 - cy) / r
			var d := dx * dx + dy * dy
			if d > 1.0:
				continue
			var nz := sqrt(1.0 - d)
			var lit := clampf(-0.55 * dx - 0.72 * dy + 0.6 * nz, 0.0, 1.0)
			var i := clampi(int(lit * float(ramp.size())), 0, ramp.size() - 1)
			_px(x, y, ramp[i])


func _is_solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return false
	return img.get_pixel(x, y).a > 0.5


## Contorno de 1 px por fora de tudo o que foi pintado.
func _outline(c: Color = OUTLINE) -> Image:
	var marks: Array[Vector2i] = []
	for y in img.get_height():
		for x in img.get_width():
			if _is_solid(x, y):
				continue
			if _is_solid(x - 1, y) or _is_solid(x + 1, y) or _is_solid(x, y - 1) or _is_solid(x, y + 1):
				marks.append(Vector2i(x, y))
	for m in marks:
		img.set_pixel(m.x, m.y, c)
	return img


func _hash(x: int, y: int, salt: int) -> float:
	var h := (x * 374761393 + y * 668265263 + salt * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


## Tora deitada: corpo com casca e veios, topo claro, ponta com anéis à direita.
func _log(x: int, y: int, w: int, h: int) -> void:
	for j in h:
		var tone := 3 if j == 0 else (2 if j < h / 2 else 1)
		if j == h - 1:
			tone = 0
		for i in w - 3:
			var c := WOOD[tone]
			if j > 0 and j < h - 1 and _hash(x + i, y + j, 3) < 0.12:
				c = WOOD[maxi(0, tone - 1)]
			_px(x + i, y + j, c)
	var ex := float(x + w - 3)
	var ey := float(y) + float(h) * 0.5
	_ellipse(ex, ey, 3.0, float(h) * 0.5, RING[1])
	_ellipse(ex, ey, 1.8, float(h) * 0.3, RING[0])
	_px(int(ex) - 1, int(ey) - 1, RING[2])


# ---------------------------------------------------------------- peças

func _campfire() -> Image:
	_new(44, 26)
	_ellipse(22, 17, 13, 5.5, ASH)
	_ellipse(22, 17, 8, 3, Color("#3a2e26"))
	# Toras cruzadas, pontas queimadas no meio.
	_line(Vector2i(9, 20), Vector2i(33, 12), WOOD[1], 3)
	_line(Vector2i(9, 12), Vector2i(33, 20), WOOD[2], 3)
	_line(Vector2i(9, 12), Vector2i(33, 20), WOOD[3], 1)
	for i in 5:
		_px(20 + i, 15 + (i % 2), Color("#1c1410"))
		_px(19 + i, 17, Color("#8a2a10"))
	# Anel de pedras.
	var n := 14
	for k in n:
		var a := TAU * float(k) / float(n)
		var sx := 22.0 + cos(a) * 17.0
		var sy := 17.0 + sin(a) * 6.5
		_ball(sx, sy, 2.8 if sin(a) > 0.0 else 2.4, STONE)
	return _outline()


func _log_seat() -> Image:
	_new(38, 12)
	_log(1, 1, 36, 9)
	return _outline()


func _tent() -> Image:
	_new(56, 46)
	var apex := Vector2(28, 4)
	var base_y := 41
	for y in range(5, base_y + 1):
		var t := float(y - 4) / float(base_y - 4)
		var half := 4.0 + t * 20.0
		for x in range(int(apex.x - half), int(apex.x + half) + 1):
			var right := float(x) > apex.x
			var tone := 3 if not right else 1
			if float(x) < apex.x - half + 2.0:
				tone = 4
			if right and float(x) > apex.x + half - 2.0:
				tone = 0
			if y > base_y - 2:
				tone = maxi(0, tone - 1)
			var c := CANVAS[tone]
			# Trama do tecido.
			if (x + y * 3) % 7 == 0:
				c = CANVAS[maxi(0, tone - 1)]
			_px(x, y, c)
	# Remendo e costura central (aba fechada).
	_rect(12, 28, 6, 5, CANVAS[2])
	_hline(12, 17, 28, CANVAS[1])
	_vline(28, 6, base_y, CANVAS[0])
	_vline(29, 10, base_y, CANVAS[1])
	# Amarras da aba (fechada nesta fatia).
	for ty in [22, 32]:
		_px(27, ty, ROPE)
		_px(29, ty, ROPE)
		_px(28, ty + 1, ROPE)
		_px(27, ty + 2, ROPE)
		_px(29, ty + 2, ROPE)
	# Cumeeira e mastro.
	_vline(28, 1, 4, WOOD[2])
	_px(28, 0, WOOD[3])
	# Cordas até as estacas.
	_line(Vector2i(10, 22), Vector2i(1, 43), ROPE)
	_line(Vector2i(46, 22), Vector2i(54, 43), ROPE)
	_rect(0, 42, 2, 3, WOOD[1])
	_rect(54, 42, 2, 3, WOOD[1])
	return _outline()


## Tenda de pesquisa aberta (Progresso, plano melhorias T3): abas da lona amarradas para os
## lados e o interior escuro com mesa, livro e frascos.
func _tent_open() -> Image:
	_tent()
	img.fill(Color(0, 0, 0, 0))
	var apex := Vector2(28, 4)
	var base_y := 41
	for y in range(5, base_y + 1):
		var t := float(y - 4) / float(base_y - 4)
		var half := 4.0 + t * 20.0
		var door := t * 11.0 ## meia largura da entrada nesta linha
		for x in range(int(apex.x - half), int(apex.x + half) + 1):
			var dx := float(x) - apex.x
			var right := dx > 0.0
			var tone := 3 if not right else 1
			if dx < -half + 2.0:
				tone = 4
			if right and dx > half - 2.0:
				tone = 0
			var c := CANVAS[tone]
			if (x + y * 3) % 7 == 0:
				c = CANVAS[maxi(0, tone - 1)]
			if absf(dx) < door and y > 9:
				c = Color("#1a1410") if y < base_y - 9 else Color("#251c15")
			elif absf(dx) < door + 3.0 and y > 9:
				# Aba enrolada: borda mais clara junto à entrada.
				c = CANVAS[4] if not right else CANVAS[2]
			_px(x, y, c)
	# Mesa com livro aberto e frascos, visível lá dentro.
	_rect(19, 33, 18, 2, WOOD[3])
	_rect(20, 35, 2, 6, WOOD[1])
	_rect(34, 35, 2, 6, WOOD[1])
	_rect(22, 30, 7, 3, PAPER[2])
	_vline(25, 30, 32, PAPER[0])
	_rect(31, 29, 2, 4, GLASS[2])
	_px(31, 28, GLASS[3])
	_rect(34, 30, 2, 3, Color("#6fd28a"))
	# Lampião pendurado na cumeeira, aceso.
	_vline(28, 10, 14, ROPE)
	_rect(27, 15, 3, 3, Color("#ffd27a"))
	_px(28, 16, Color("#fff4c8"))
	# Mastro, cordas e estacas como na fechada.
	_vline(28, 1, 4, WOOD[2])
	_px(28, 0, WOOD[3])
	_line(Vector2i(10, 22), Vector2i(1, 43), ROPE)
	_line(Vector2i(46, 22), Vector2i(54, 43), ROPE)
	_rect(0, 42, 2, 3, WOOD[1])
	_rect(54, 42, 2, 3, WOOD[1])
	return _outline()


func _stall() -> Image:
	_new(64, 52)
	# Postes.
	for px in [8, 54]:
		_rect(px, 12, 3, 38, WOOD[2])
		_vline(px, 12, 49, WOOD[3])
	# Balcão de tábuas, coberto por lona (fechado nesta fatia).
	_rect(5, 32, 54, 17, WOOD[2])
	for y in [36, 41, 46]:
		_hline(5, 58, y, WOOD[1])
	_hline(5, 58, 32, WOOD[4])
	_rect(4, 28, 56, 6, CANVAS[1])
	_hline(4, 59, 28, CANVAS[3])
	for x in range(6, 58, 9):
		_rect(x, 34, 3, 3 + (x % 3), CANVAS[1])
	# Toldo listrado roxo e creme com barra recortada.
	for y in range(4, 19):
		var inset := (19 - y) / 3
		for x in range(2 + inset, 62 - inset):
			var stripe := ((x - 2) / 6) % 2 == 0
			var lit := 2 if y < 9 else 1
			var c := PURPLE[lit] if stripe else CREAM[lit]
			_px(x, y, c)
	_hline(6, 57, 4, PURPLE[3])
	for k in 10:
		var cx := 5 + k * 6
		var stripe := k % 2 == 0
		_ellipse(float(cx) + 3.0, 19.0, 3.0, 2.5, PURPLE[1] if stripe else CREAM[0])
	# Potes e caixotes no chão, ao lado.
	_ball(14, 25, 3.5, RED)
	_ball(50, 25, 3.0, GLASS)
	return _outline()


func _board() -> Image:
	_new(46, 46)
	for px in [6, 37]:
		_rect(px, 4, 3, 41, WOOD[1])
		_vline(px, 4, 44, WOOD[2])
	# Telhadinho.
	_rect(2, 2, 42, 4, WOOD[2])
	_hline(2, 43, 2, WOOD[4])
	_hline(2, 43, 5, WOOD[0])
	# Quadro: moldura escura e tábuas claras.
	_rect(4, 8, 38, 26, WOOD[0])
	_rect(6, 10, 34, 22, WOOD[3])
	for y in [15, 20, 25, 30]:
		_hline(6, 39, y, WOOD[2])
	# Recados presos.
	var notes: Array[Rect2i] = [Rect2i(8, 12, 8, 9), Rect2i(19, 11, 9, 7), Rect2i(30, 13, 8, 10), Rect2i(20, 21, 7, 8)]
	for r in notes:
		_rect(r.position.x, r.position.y, r.size.x, r.size.y, PAPER[2])
		_vline(r.position.x + r.size.x - 1, r.position.y, r.position.y + r.size.y - 1, PAPER[1])
		_hline(r.position.x, r.position.x + r.size.x - 1, r.position.y + r.size.y - 1, PAPER[0])
		for ly in range(r.position.y + 3, r.position.y + r.size.y - 1, 2):
			_hline(r.position.x + 1, r.position.x + r.size.x - 3, ly, PAPER[0])
		_px(r.position.x + r.size.x / 2, r.position.y, PIN)
	return _outline()


## Mural com prêmio esperando (Diário, plano diario-missoes T3): papéis novos e uma estrela.
func _board_new() -> Image:
	_board()
	img.fill(Color(0, 0, 0, 0))
	for px in [6, 37]:
		_rect(px, 4, 3, 41, WOOD[1])
		_vline(px, 4, 44, WOOD[2])
	_rect(2, 2, 42, 4, WOOD[2])
	_hline(2, 43, 2, WOOD[4])
	_hline(2, 43, 5, WOOD[0])
	_rect(4, 8, 38, 26, WOOD[0])
	_rect(6, 10, 34, 22, WOOD[3])
	for y in [15, 20, 25, 30]:
		_hline(6, 39, y, WOOD[2])
	var notes: Array[Rect2i] = [Rect2i(8, 12, 8, 9), Rect2i(19, 11, 9, 7), Rect2i(30, 13, 8, 10), Rect2i(20, 21, 7, 8), Rect2i(9, 23, 7, 7)]
	for r in notes:
		_rect(r.position.x, r.position.y, r.size.x, r.size.y, PAPER[2])
		_vline(r.position.x + r.size.x - 1, r.position.y, r.position.y + r.size.y - 1, PAPER[1])
		_hline(r.position.x, r.position.x + r.size.x - 1, r.position.y + r.size.y - 1, PAPER[0])
		for ly in range(r.position.y + 3, r.position.y + r.size.y - 1, 2):
			_hline(r.position.x + 1, r.position.x + r.size.x - 3, ly, PAPER[0])
		_px(r.position.x + r.size.x / 2, r.position.y, PIN)
	# Estrela dourada no recado novo.
	var star := Color("#ffd23f")
	_px(34, 15, star)
	_hline(33, 35, 16, star)
	_px(34, 17, star)
	_px(32, 16, Color("#fff4c8"))
	return _outline()


func _book_stump() -> Image:
	_new(32, 30)
	# Toco: corpo com casca, raízes e topo com anéis.
	_rect(6, 14, 20, 11, WOOD[1])
	for x in range(6, 26):
		if _hash(x, 0, 9) < 0.35:
			_vline(x, 15, 24, WOOD[0])
	_vline(7, 14, 24, WOOD[2])
	_vline(8, 14, 23, WOOD[2])
	_rect(3, 23, 5, 3, WOOD[1])
	_rect(24, 23, 5, 3, WOOD[1])
	_rect(13, 25, 6, 2, WOOD[1])
	_ellipse(16, 14, 10.5, 3.5, RING[1])
	_ellipse(16, 14, 6.5, 2.0, RING[2])
	_ellipse(16, 14, 3.0, 1.0, RING[0])
	# Livro aberto: capa vermelha embaixo, duas páginas e a lombada.
	_rect(6, 10, 20, 3, RED[1])
	for y in range(3, 11):
		var lift := 1 if y < 5 else 0
		_hline(7 + lift, 15, y, PAPER[2])
		_hline(17, 25 - lift, y, PAPER[1])
	_vline(16, 3, 11, PAPER[0])
	for ly in [5, 7, 9]:
		_hline(9, 14, ly, STONE[2])
		_hline(18, 23, ly, STONE[1])
	return _outline()


func _gacha() -> Image:
	_new(28, 44)
	# Tampa.
	_rect(7, 2, 14, 3, RED[2])
	_hline(7, 20, 2, RED[3])
	# Cúpula de vidro com cápsulas.
	_ball(14, 15, 10.5, GLASS)
	var caps: Array[Vector2i] = [Vector2i(9, 18), Vector2i(14, 21), Vector2i(19, 18), Vector2i(11, 13), Vector2i(17, 13), Vector2i(14, 9)]
	var tops: Array[Color] = [RED[2], Color("#3b78d8"), Color("#f0c23a"), RED[2], Color("#5cbf5a"), Color("#3b78d8")]
	for k in caps.size():
		_ellipse(float(caps[k].x), float(caps[k].y), 2.5, 2.5, CREAM[2])
		_ellipse(float(caps[k].x), float(caps[k].y) - 0.8, 2.5, 1.6, tops[k])
	_px(9, 8, GLASS[3])
	_px(8, 9, GLASS[3])
	_px(8, 10, GLASS[3])
	# Base vermelha com moeda, manivela e saída.
	_rect(5, 25, 18, 17, RED[1])
	_vline(5, 25, 41, RED[2])
	_hline(5, 22, 25, RED[3])
	_vline(22, 26, 41, RED[0])
	_rect(9, 28, 10, 2, METAL[0])
	_ball(14, 34, 3.2, METAL)
	_rect(13, 33, 7, 2, METAL[3])
	_rect(10, 38, 8, 3, Color("#160c0c"))
	return _outline()


func _crate() -> Image:
	_new(18, 18)
	_rect(1, 1, 16, 16, WOOD[2])
	_rect(1, 1, 16, 2, WOOD[4])
	_rect(1, 15, 16, 2, WOOD[1])
	_vline(1, 1, 16, WOOD[3])
	_vline(16, 1, 16, WOOD[1])
	_line(Vector2i(2, 3), Vector2i(15, 14), WOOD[1])
	_line(Vector2i(2, 4), Vector2i(14, 14), WOOD[3])
	return _outline()


func _barrel() -> Image:
	_new(16, 20)
	for y in range(2, 18):
		var bulge := 1 if y > 4 and y < 15 else 0
		for x in range(2 - bulge, 14 + bulge):
			var tone := 3 if x < 5 else (1 if x > 10 else 2)
			_px(x, y, WOOD[tone])
	for y in [5, 14]:
		_hline(1, 14, y, METAL[1])
		_hline(1, 4, y, METAL[2])
	_ellipse(8, 2.5, 6, 1.6, RING[1])
	return _outline()


func _sign() -> Image:
	_new(30, 24)
	_rect(14, 10, 3, 13, WOOD[1])
	_vline(14, 10, 22, WOOD[2])
	_rect(1, 2, 28, 11, WOOD[3])
	_hline(1, 28, 2, WOOD[4])
	_hline(1, 28, 12, WOOD[1])
	_hline(2, 27, 7, WOOD[2])
	_px(3, 4, METAL[2])
	_px(26, 4, METAL[2])
	_px(3, 10, METAL[2])
	_px(26, 10, METAL[2])
	return _outline()
