class_name GachaMachine
extends Control

## Máquina de cápsulas do gacha (plano gacha-maquina, T2): pixel art desenhada em código numa grade
## de PX px, como o corpo da Pokédex (sem imagem; escala sem borrar). Letreiro com lâmpadas que
## piscam e os pontos do banner, cúpula de vidro com cápsulas que balançam, corpo vermelho com a
## manivela e a boca de saída. Também guarda as cápsulas e os canhotos (tickets) que a tela e a
## revelação desenham.
## Estilo de máquina de cápsulas comum; desenho próprio.

const PX := 3.0
const UNITS := Vector2(100, 146)
## Nome e cor de cada bola (índice 0 a 3: Poké, Super, Ultra, Master; plano ivs-e-bolas-do-gacha). A
## bola é a "raridade" da tiragem: decide a chance de IVs melhores, não qual Pokémon sai. O índice 4 é
## a cápsula brilhante, de arco-íris.
const BALL_NAME: Array[String] = ["Poké Ball", "Super Ball", "Ultra Ball", "Master Ball"]
const BALL_COLOR: Array[Color] = [Color("e6484a"), Color("4f8fe8"), Color("ffcb3d"), Color("c47bff")]
const SHINY := 4
## Cor da metade de cima da cápsula de cada bola e os pontos de marca (x, y numa grade de 12) com a
## cor deles: Super com duas listras vermelhas, Ultra preta com barra amarela, Master roxa com rosa.
const BALL_TOP: Array[Color] = [Color("e6484a"), Color("4f8fe8"), Color("33334a"), Color("a45fe0")]
const BALL_MARK_COLOR: Array[Color] = [Color(0, 0, 0, 0), Color("e6484a"), Color("ffcb3d"), Color("ff8fd0")]
const BALL_MARKS: Array = [
	[],
	[Vector2i(3, 2), Vector2i(3, 3), Vector2i(8, 2), Vector2i(8, 3)],
	[Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2), Vector2i(3, 3), Vector2i(8, 3)],
	[Vector2i(3, 2), Vector2i(3, 3), Vector2i(8, 2), Vector2i(8, 3), Vector2i(5, 2), Vector2i(6, 2)],
]

const INK := Color("2a0f14")
const RED := Color("c8282c")
const RED_LITE := Color("e6484a")
const RED_DARK := Color("8e1a1e")
const CREAM := Color("f3e6c4")
const CREAM_DARK := Color("c9b98e")
const METAL := Color("aab4c2")
const METAL_DARK := Color("66717f")
const GLASS := Color("0d1a33")
const GLASS_LITE := Color("1c3a66")
const BULB_ON := Color("ffe27a")
const BULB_OFF := Color("7a5a2a")
const CAPSULE_PX := 12

## Banner mostrado nos pontos do letreiro (1 a 9).
var gen := 1
var gens := 9
## Ângulo da manivela, em radianos, e agitação das cápsulas (1 = parada, mais = girando);
## tremor da máquina inteira em px. Animados na tiragem (T3).
var crank_angle := 0.6
var agitation := 1.0
var shake := Vector2.ZERO

var _t := 0.0
var _caps: Array[Dictionary] = []
static var _cap_tex: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = UNITS * PX
	size = UNITS * PX
	_fill_dome()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


## Cápsula em pixel art na cor da bola `idx` (0 a 3) ou brilhante (4). Guardada por cor.
static func capsule(idx: int) -> Texture2D:
	if _cap_tex.has(idx):
		return _cap_tex[idx]
	var img := Image.create(CAPSULE_PX, CAPSULE_PX, false, Image.FORMAT_RGBA8)
	var c := (CAPSULE_PX - 1) * 0.5
	var top := BALL_TOP[idx] if idx < SHINY else Color.WHITE
	for y in CAPSULE_PX:
		for x in CAPSULE_PX:
			var d := Vector2(x - c, y - c).length()
			if d > c + 0.45:
				continue
			var col: Color
			if d > c - 0.75:
				col = INK
			elif absf(y - c) < 0.6:
				col = INK.lightened(0.15)
			elif y < c:
				col = top if idx < SHINY else Color.from_hsv(fposmod(float(x) / CAPSULE_PX + 0.05, 1.0), 0.55, 1.0)
				if x + y < 7 and d < c - 1.4:
					col = col.lightened(0.45)
				elif x - y > 3:
					col = col.darkened(0.2)
			else:
				col = CREAM if x - y < 3 else CREAM_DARK
			img.set_pixel(x, y, col)
	if idx < SHINY:
		for at: Vector2i in BALL_MARKS[idx]:
			img.set_pixelv(at, BALL_MARK_COLOR[idx])
	# Botão no meio da costura, como numa bola de verdade.
	for dx in [5, 6]:
		img.set_pixel(dx, 4, INK)
		img.set_pixel(dx, 7, INK)
		img.set_pixel(dx, 5, Color.WHITE)
		img.set_pixel(dx, 6, CREAM)
	var tex := ImageTexture.create_from_image(img)
	_cap_tex[idx] = tex
	return tex


## Canhoto de ticket: corpo da cor `col`, contorno escuro, duas meias-luas vazadas nas laterais e
## a picote. `bg` é a cor do fundo, que aparece nos vazados.
static func draw_ticket(ci: CanvasItem, r: Rect2, col: Color, bg: Color) -> void:
	var u := PX
	ci.draw_rect(r, INK)
	ci.draw_rect(r.grow(-u), col)
	ci.draw_rect(Rect2(r.position.x + u, r.position.y + u, r.size.x - u * 2, u), col.lightened(0.35))
	ci.draw_rect(Rect2(r.position.x + u, r.end.y - u * 2, r.size.x - u * 2, u), col.darkened(0.25))
	var mid := r.position.y + r.size.y * 0.5 - u
	ci.draw_rect(Rect2(r.position.x, mid - u, u * 2, u * 4), bg)
	ci.draw_rect(Rect2(r.end.x - u * 2, mid - u, u * 2, u * 4), bg)
	var perf := r.position.x + r.size.x * 0.3
	var y := r.position.y + u * 2
	while y < r.end.y - u * 3:
		ci.draw_rect(Rect2(perf, y, u, u), INK)
		y += u * 2


func _fill_dome() -> void:
	# Cápsulas empilhadas no fundo da cúpula, de baixo para cima, com sobras de espaço (seed fixa:
	# a mesma pilha sempre). Mais comuns embaixo na conta; uma brilhante no meio.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var weights := [10, 7, 5, 3]
	var bag: Array[int] = []
	for i in weights.size():
		for _k in int(weights[i]):
			bag.append(i)
	for row in 5:
		var count := 6 if row % 2 == 0 else 5
		for k in count:
			var pick := bag[rng.randi() % bag.size()]
			if row == 2 and k == 2:
				pick = SHINY
			var x := 14.0 + float(k) * 12.4 + (6.0 if count == 5 else 0.0) + rng.randf_range(-1.0, 1.0)
			var y := 80.0 - float(row) * 9.5 + rng.randf_range(-1.0, 0.6)
			_caps.append({"p": Vector2(x, y), "c": pick, "ph": rng.randf() * TAU})


func _draw() -> void:
	var o := shake
	# Sombra no chão.
	draw_rect(Rect2(Vector2(6, 140) * PX, Vector2(88, 6) * PX), Color(0, 0, 0, 0.35))
	_sign(o)
	_dome(o)
	_body(o)


func _r(x: float, y: float, w: float, h: float, col: Color, o := Vector2.ZERO) -> void:
	draw_rect(Rect2(Vector2(x, y) * PX + o, Vector2(w, h) * PX), col)


## Caixa com contorno escuro de 1 unidade, luz em cima e sombra embaixo.
func _slab(x: float, y: float, w: float, h: float, col: Color, o: Vector2) -> void:
	_r(x, y, w, h, INK, o)
	_r(x + 1, y + 1, w - 2, h - 2, col, o)
	_r(x + 1, y + 1, w - 2, 1, col.lightened(0.28), o)
	_r(x + 1, y + h - 2, w - 2, 1, col.darkened(0.3), o)


func _sign(o: Vector2) -> void:
	_slab(8, 0, 84, 20, RED, o)
	# Lâmpadas em volta: acendem em pares alternados, para o letreiro piscar.
	var phase := int(_t * 3.0) % 2
	for k in 14:
		var on := (k + phase) % 2 == 0
		var bx := 11.0 + float(k) * 5.6
		_r(bx, 1, 2, 1, BULB_ON if on else BULB_OFF, o)
		_r(bx, 18, 2, 1, BULB_ON if not on else BULB_OFF, o)
	# Visor do nome, escuro, e os pontos do banner embaixo dele.
	_slab(21, 3, 58, 11, Color("1a0a10"), o)
	for k in gens:
		var lit := k + 1 == gen
		_r(31.0 + float(k) * 4.0, 15.5, 3, 2, BULB_ON if lit else RED_DARK, o)


func _dome(o: Vector2) -> void:
	# Vidro: fundo azul-escuro em degradê (faixas), com o miolo mais claro.
	_r(10, 22, 80, 4, METAL_DARK, o)
	_r(10, 22, 80, 1, METAL, o)
	_r(10, 26, 80, 62, INK, o)
	for k in 7:
		var f := float(k) / 6.0
		_r(11, 26.0 + float(k) * 8.6, 78, 8.6, GLASS.lerp(GLASS_LITE, 0.6 * (1.0 - absf(f - 0.45))), o)
	# Cápsulas, balançando de leve (mais forte quando a máquina está agitada).
	for cap: Dictionary in _caps:
		var p: Vector2 = cap["p"]
		var ph: float = cap["ph"]
		var sway := Vector2(sin(_t * 1.7 + ph * 1.3) * 0.5, sin(_t * 2.3 + ph) * 0.9) * agitation
		var at := (p + sway) * PX + o
		var tex := capsule(int(cap["c"]))
		draw_texture_rect(tex, Rect2(at, Vector2(CAPSULE_PX, CAPSULE_PX) * PX), false)
	# Reflexos no vidro.
	_r(14, 29, 2, 26, Color(1, 1, 1, 0.16), o)
	_r(17, 29, 1, 8, Color(1, 1, 1, 0.22), o)
	_r(82, 30, 1, 4, Color(1, 1, 1, 0.14), o)
	# Aro de baixo da cúpula.
	_r(8, 88, 84, 4, METAL_DARK, o)
	_r(8, 88, 84, 1, METAL, o)
	_r(8, 91, 84, 1, INK, o)


func _body(o: Vector2) -> void:
	_slab(6, 92, 88, 42, RED, o)
	_r(7, 93, 86, 1, RED_LITE, o)
	# Plaqueta da manivela (creme) e o disco.
	_slab(10, 97, 34, 28, CREAM, o)
	var dial := Vector2(27, 111) * PX + o
	_disc(dial, 11.0 * PX, INK)
	_disc(dial, 10.0 * PX, METAL_DARK)
	_disc(dial, 8.0 * PX, METAL)
	_disc(dial + Vector2(-PX, -PX), 3.0 * PX, METAL.lightened(0.3))
	draw_set_transform(dial, crank_angle, Vector2.ONE)
	draw_rect(Rect2(-1.5 * PX, -1.5 * PX, 3 * PX, 10 * PX), INK)
	draw_rect(Rect2(-0.5 * PX, -0.5 * PX, 1 * PX, 8.5 * PX), RED_LITE)
	_disc(Vector2(0, 9.0 * PX), 3.5 * PX, INK)
	_disc(Vector2(0, 9.0 * PX), 2.5 * PX, RED)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Fenda do ticket, com o valor.
	_slab(50, 97, 38, 28, CREAM, o)
	_r(60, 101, 18, 3, INK, o)
	_r(61, 102, 16, 1, Color("0a0405"), o)
	_r(54, 108, 30, 1, CREAM_DARK, o)
	_r(54, 112, 30, 1, CREAM_DARK, o)
	# Boca de saída: porta escura com aba.
	_slab(36, 120, 28, 13, METAL_DARK, o)
	_r(38, 122, 24, 9, Color("0a0405"), o)
	_r(38, 122, 24, 3, METAL, o)
	_r(38, 125, 24, 1, METAL_DARK, o)
	# Base e pés.
	_r(2, 134, 96, 6, INK, o)
	_r(3, 135, 94, 4, METAL_DARK, o)
	_r(3, 135, 94, 1, METAL, o)
	_r(8, 140, 12, 3, INK, o)
	_r(80, 140, 12, 3, INK, o)


## Disco em pixel art: faixas horizontais de 1 px de altura.
func _disc(c: Vector2, r: float, col: Color) -> void:
	var rows := int(r / PX)
	for k in range(-rows, rows + 1):
		var half := floorf(sqrt(maxf(0.0, r * r - float(k * k) * PX * PX)) / PX) * PX
		if half <= 0.0:
			continue
		draw_rect(Rect2(c.x - half, c.y + float(k) * PX - PX * 0.5, half * 2.0, PX), col)
