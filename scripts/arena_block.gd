class_name ArenaBlock
extends Node2D

## Uma peça de pedra da arena do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3): rocha fixa ('#') ou muro de
## um grupo que abre e fecha (letra do layout). Peça única do mapa (nó permitido, CLAUDE.md 1.1: uma arena tem ~15).
## Fica no mundo com Y-sort pelo pé (a borda de baixo do retângulo de tiles), então quem passa atrás é coberto. A colisão
## não é daqui: é a ArenaGrid (tiles). O desenho é pixel art pintado uma vez numa Image (px de arte = 2 px de mundo):
## topo com pedras e luz, frente com fiadas de pedra, rachas e pé escuro; a rocha fixa tem o topo irregular. O muro sobe
## do chão (`rise` 0..1 mostra a parte de cima da imagem acima do chão) e treme enquanto sobe.
## Estilos da arena Elétrica (fatia K5b; `style` da peça em `arena.pieces` nos dados), paleta = 4 tons do aço, o amarelo de
## segurança e a lâmpada:
## - "machine": transformador de aço (isoladores no topo, aletas, placa de perigo, faixa no pé) com lâmpada que pisca;
## - "coil": bobina de Tesla (pedestal de aço, enrolamento de cobre e o toroide no alto);
## - "can": a lata do ginásio de Vermilion (tampa, gomos, faixa amarela com o raio).
## `set_charge` (0..1) acende a peça quando a mecânica a energiza (halo e brilho; a bobina e o transformador).

const PX := 2
const TILE := 32

## Retângulo em tiles do mundo.
var tiles := Rect2i()
var gate := false
var letter := ""
## Altura da frente em px de mundo.
var height := 40.0
## 0 = no chão (aberto), 1 = de pé.
var rise := 1.0
var _tex: ImageTexture
var _w := 0 ## px de arte
var _top := 0
var _face := 0
var _shake := 0.0
var style := ""
## Caractere da peça no layout ('' = muro ou rocha '#'), para a mecânica achar as peças dela.
var piece := ""
var charge := 0.0
var _lamp := Color(1.0, 0.3, 0.2)
var _lamp_on := false
var _blink := 0.0


## `pal`: 4 tons da pedra, do escuro ao claro, e a cor da junta.
func setup(rect: Rect2i, is_gate: bool, group: String, face_px: float, pal: PackedColorArray, ink: Color, look := "") -> void:
	tiles = rect
	style = look
	if style == "machine":
		_lamp = pal[5] if pal.size() > 5 else _lamp
		_blink = PmdHash.unit(rect.position.x, rect.position.y, 541) # cada peça na sua fase
	gate = is_gate
	letter = group
	height = face_px
	rise = 0.0 if gate else 1.0
	# Pé: meio da borda de baixo do retângulo.
	position = Vector2((rect.position.x + rect.size.x * 0.5) * TILE, (rect.position.y + rect.size.y) * TILE)
	_w = rect.size.x * TILE / PX
	_top = rect.size.y * TILE / PX
	_face = int(face_px) / PX
	var img: Image
	match style:
		"machine":
			img = _paint_machine(pal, ink)
		"coil":
			img = _paint_coil(pal, ink)
		"can":
			img = _paint_can(pal, ink)
		_:
			img = _paint(pal, ink)
	_tex = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## A mecânica energiza a peça (0 apagada .. 1 carregada).
func set_charge(v: float) -> void:
	var nv := clampf(v, 0.0, 1.0)
	if absf(nv - charge) > 0.01 or (nv == 0.0) != (charge == 0.0):
		charge = nv
		queue_redraw()


## Ponto de onde saem os raios da peça (o toroide da bobina, os isoladores do transformador), no mundo.
func top_point() -> Vector2:
	return global_position + Vector2(0.0, -float((_face + 10) * PX))


func set_rise(v: float) -> void:
	var nv := clampf(v, 0.0, 1.0)
	if nv != rise:
		if nv > rise and nv < 1.0:
			_shake = 1.0
		rise = nv
		queue_redraw()


func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 4.0)
		queue_redraw()
	if style == "machine":
		_blink = fmod(_blink + delta * 0.9, 1.0)
		var on := _blink < 0.5
		if on != _lamp_on:
			_lamp_on = on
			queue_redraw()


func _draw() -> void:
	if _tex == null or rise <= 0.0:
		return
	var w := float(_w * PX)
	var top := float(_top * PX)
	var face := float(_face * PX) * rise
	var x0 := -w * 0.5
	var jitter := roundf(sin(float(Engine.get_process_frames()) * 1.7) * 2.0 * _shake)
	# Sombra no chão, para baixo e à direita (sol de cima-esquerda, como as árvores); a lata e a bobina são redondas.
	if style == "can" or style == "coil":
		draw_circle(Vector2(4.0, -top * 0.3 + 2.0), w * 0.45, Color(0.05, 0.04, 0.03, 0.35 * rise))
	else:
		draw_rect(Rect2(x0 + 6.0, -top + 6.0, w, top), Color(0.05, 0.04, 0.03, 0.35 * rise))
	# A imagem: topo (altura `top`) + frente (`face` cheia); com `rise` < 1 mostra só o alto dela acima do chão.
	var shown := float(_top + _face) * PX - (float(_face * PX) - face)
	var src := Rect2(0, 0, _w, shown / PX)
	var dst := Rect2(x0 + jitter, -shown, w, shown)
	draw_texture_rect_region(_tex, dst, src)
	if charge > 0.0 and rise >= 1.0:
		# Energizada: halo amarelo em volta do ponto dos raios e um clarão branco por cima.
		var tp := Vector2(0.0, -float((_face + 10) * PX))
		var flick := 0.8 + 0.2 * sin(float(Engine.get_process_frames()) * 1.9)
		draw_circle(tp, 18.0 + 22.0 * charge, Color(1.0, 0.86, 0.3, 0.14 * charge * flick))
		draw_circle(tp, 8.0 + 8.0 * charge, Color(1.0, 0.98, 0.85, 0.35 * charge * flick))
	if style == "machine" and rise >= 1.0:
		# Lâmpada no canto de cima, à direita: acesa com halo, apagada escura.
		var at := Vector2(x0 + w - 12.0, -shown + 8.0)
		if _lamp_on:
			draw_circle(at + Vector2(3, 3), 11.0, Color(_lamp, 0.18))
			draw_rect(Rect2(at, Vector2(6, 6)), _lamp)
			draw_rect(Rect2(at + Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 0.9))
		else:
			draw_rect(Rect2(at, Vector2(6, 6)), _lamp.darkened(0.65))


func _paint(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var seed := tiles.position.x * 73 + tiles.position.y * 151
	# Contorno do topo: a rocha fixa tem o alto irregular (a pedra é bruta); o muro é reto e de fiadas.
	var bump := PackedInt32Array()
	bump.resize(_w)
	for x in _w:
		var v := 0
		if not gate:
			v = int(PmdHash.unit(x / 5, seed, 501) * 4.0) + (1 if x < 3 or x > _w - 4 else 0) * 2
		bump[x] = v
	for x in _w:
		for y in range(bump[x], h):
			var c: Color
			if y < _top:
				c = _top_px(x, y, seed, pal)
			else:
				c = _face_px(x, y - _top, seed, pal, ink)
			img.set_pixel(x, y, c)
	# Contorno escuro de 1 px em volta (estilo do mato e das árvores).
	for x in _w:
		img.set_pixel(x, bump[x], ink)
		img.set_pixel(x, h - 1, ink)
	for y in h:
		if y >= bump[0]:
			img.set_pixel(0, y, ink)
		if y >= bump[_w - 1]:
			img.set_pixel(_w - 1, y, ink)
	# Aresta entre topo e frente: luz clara de 1 px.
	for x in range(1, _w - 1):
		img.set_pixel(x, _top, pal[3] if gate else pal[2])
	return img


func _top_px(x: int, y: int, seed: int, pal: PackedColorArray) -> Color:
	# Pedras do topo em células de 6 × 4 px desencontradas, luz em cima.
	var row := y / 4
	var sh := (row & 1) * 3
	var cx := (x + sh) / 6
	var lx := (x + sh) % 6
	var ly := y % 4
	var t := PmdHash.unit(cx + seed, row, 511)
	var c: Color = pal[2] if t < 0.55 else pal[3]
	if lx == 5 or ly == 3:
		c = pal[1]
	elif ly == 0 and lx < 4:
		c = pal[3].lightened(0.08)
	if PmdHash.unit(x + seed, y, 512) < 0.05:
		c = pal[1]
	return c


func _face_px(x: int, y: int, seed: int, pal: PackedColorArray, ink: Color) -> Color:
	var c: Color
	if gate:
		# Fiadas de blocos de 8 × 5 px com junta escura.
		var row := y / 5
		var sh := (row & 1) * 4
		var lx := (x + sh) % 8
		var ly := y % 5
		var t := PmdHash.unit((x + sh) / 8 + seed, row, 521)
		c = pal[1] if t < 0.5 else pal[2]
		if lx == 7 or ly == 4:
			c = pal[0]
		elif ly == 0:
			c = pal[2] if t < 0.5 else pal[3]
	else:
		# Rocha bruta: veios verticais e faixas de estrato.
		var v := PmdHash.unit(x / 3 + seed, 0, 531)
		var band := (y + int(v * 3.0)) / 6
		c = pal[2] if (band & 1) == 0 else pal[1]
		if v < 0.22:
			c = pal[1]
		if x % 7 == 0 and PmdHash.unit(x + seed, y / 4, 532) < 0.6:
			c = pal[0]
	# Rachas e o pé mais escuro (oclusão no chão).
	if PmdHash.unit(x + seed, y, 533) < 0.03:
		c = pal[0]
	var depth := float(y) / float(maxi(1, _face))
	if depth > 0.75:
		c = c.lerp(pal[0], 0.45)
	if y == _face - 1:
		c = ink
	return c


## Transformador (estilo "machine"): topo de chapa com borda de faixa de perigo, rebites e três isoladores de porcelana com
## ponta de cobre; frente de aletas verticais, placa amarela com o raio no meio e a faixa amarela e preta no pé.
func _paint_machine(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yellow := pal[4] if pal.size() > 4 else Color("#f2c230")
	var porcelain := [Color("#8e959c"), Color("#c9ced3"), Color("#eef1f3")]
	var copper := Color("#c07a3a")
	for y in h:
		for x in _w:
			var c: Color
			if y < _top:
				c = pal[2] if (x / 12 + y / 12) % 2 == 0 else pal[3].darkened(0.08)
				if x % 12 == 0 or y % 12 == 0:
					c = pal[1]
				if (x % 12 == 2 or x % 12 == 9) and (y % 12 == 2 or y % 12 == 9):
					c = pal[3].lightened(0.25)
				if x < 2 or y < 2 or x >= _w - 2 or y >= _top - 2:
					c = yellow if ((x + y) / 2) % 2 == 0 else ink
			else:
				var fy := y - _top
				c = pal[2] if (x / 2) % 2 == 0 else pal[1]
				if x % 4 == 0:
					c = pal[3]
				if fy >= _face - 5 and fy < _face - 1:
					c = yellow if ((x + fy) / 2) % 2 == 0 else ink
				if fy < 2:
					c = pal[3]
			img.set_pixel(x, y, c)
	# Isoladores no topo: círculos de porcelana em degraus, ponta de cobre.
	for k in 3:
		var cx := float(_w) * (0.25 + 0.25 * float(k))
		var cy := float(_top) * 0.42
		for y in range(int(cy) - 6, int(cy) + 7):
			for x in range(int(cx) - 6, int(cx) + 7):
				var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
				if d > 5.5:
					continue
				var c: Color = porcelain[0] if d > 4.2 else (porcelain[1] if d > 2.4 else porcelain[2])
				if d < 1.3:
					c = copper
				img.set_pixel(x, y, c)
		# Sombra do isolador para baixo.
		for x in range(int(cx) - 4, int(cx) + 5):
			if int(cy) + 6 < _top - 2:
				img.set_pixel(x, int(cy) + 6, pal[0])
	# Placa de perigo na frente: triângulo amarelo com o raio.
	var sx := _w / 2
	var sy := _top + maxi(3, _face / 2 - 6)
	for r in 9:
		var half := r * 5 / 8
		for x in range(sx - half - 1, sx + half + 1):
			var edge := x == sx - half - 1 or x == sx + half or r == 8
			if sy + r < h:
				img.set_pixel(x, sy + r, ink if edge else yellow)
	for v: Vector2i in [Vector2i(0, 2), Vector2i(-1, 3), Vector2i(0, 3), Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 5), Vector2i(-1, 6)]:
		if sy + v.y < h:
			img.set_pixel(sx + v.x, sy + v.y, ink)
	# Contorno e aresta clara entre o topo e a frente.
	for x in _w:
		img.set_pixel(x, 0, ink)
		img.set_pixel(x, h - 1, ink)
	for y in h:
		img.set_pixel(0, y, ink)
		img.set_pixel(_w - 1, y, ink)
	for x in range(1, _w - 1):
		img.set_pixel(x, _top, pal[3].lightened(0.15))
	return img


## Bobina de Tesla (estilo "coil"): o topo mostra o toroide de alumínio visto de cima-frente; a frente, o enrolamento de cobre
## numa coluna, o pedestal de aço com a faixa de perigo embaixo. Fora da silhueta, transparente.
func _paint_coil(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yellow := pal[4] if pal.size() > 4 else Color("#f2c230")
	var cu: Array[Color] = [Color("#6d3f1c"), Color("#b56f34"), Color("#f0b06a")]
	var cx := float(_w) * 0.5
	# Toroide: anel elíptico no pé do topo (a frente começa logo abaixo).
	var ty := float(_top) - 10.0
	for y in range(maxi(0, int(ty) - 9), mini(h, int(ty) + 10)):
		for x in _w:
			var d := Vector2((x + 0.5 - cx) / (float(_w) * 0.46), (y + 0.5 - ty) / 8.5)
			var r := d.length()
			if r > 1.0 or r < 0.42:
				continue
			var c: Color = pal[3] if d.y < -0.2 else (pal[2] if d.y < 0.35 else pal[1])
			if r > 0.9 or r < 0.5:
				c = pal[1]
			if d.y < -0.45 and absf(d.x) < 0.5:
				c = Color(0.95, 0.97, 1.0)
			img.set_pixel(x, y, c)
	# Coluna de cobre: do toroide até o pedestal.
	var col_half := maxi(4, _w / 5)
	var base_h := mini(10, _face / 3)
	for y in range(int(ty) + 6, h - base_h):
		for x in range(int(cx) - col_half, int(cx) + col_half):
			var c: Color = cu[1] if (y & 1) == 0 else cu[0]
			if x == int(cx) - col_half:
				c = cu[2] if (y & 1) == 0 else cu[1]
			elif x == int(cx) + col_half - 1:
				c = cu[0]
			img.set_pixel(x, y, c)
	# Pedestal: caixa de aço mais larga com a faixa de perigo.
	for y in range(h - base_h, h):
		for x in range(2, _w - 2):
			var c: Color = pal[2] if y < h - base_h + 2 else pal[1]
			if y >= h - 5 and y < h - 2:
				c = yellow if ((x + y) / 2) % 2 == 0 else ink
			img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## A lata (estilo "can"): tampa elíptica em cima, corpo com gomos verticais, faixa amarela com um raio e pé escuro.
func _paint_can(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yellow := pal[4] if pal.size() > 4 else Color("#f2c230")
	var cx := float(_w) * 0.5
	var lid := float(_top) - 4.0
	var half := float(_w) * 0.42
	for y in range(int(lid) - 4, h):
		for x in _w:
			var dx := (x + 0.5 - cx) / half
			if absf(dx) > 1.0:
				continue
			var c: Color
			var dy := (y + 0.5 - lid) / 3.6
			if y < int(lid) + 1 and dx * dx + dy * dy > 1.0:
				continue
			if dx * dx + dy * dy <= 1.0:
				# Tampa: aro claro, meio mais escuro, alça.
				c = pal[3] if dx * dx + dy * dy > 0.55 else pal[2]
				if absf(dx) < 0.25 and absf(dy) < 0.3:
					c = pal[1]
			else:
				var band := y - int(lid)
				c = pal[2] if (x % 3) != 0 else pal[1]
				if x < int(cx - half * 0.55):
					c = pal[3]
				if band >= _face / 3 and band < _face / 3 + 4:
					c = yellow
				if y >= h - 2:
					c = pal[0]
			img.set_pixel(x, y, c)
	# Raio na faixa.
	var by := int(lid) + _face / 3
	for v: Vector2i in [Vector2i(0, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3)]:
		var px := int(cx) + v.x
		var py := by + v.y
		if py < h:
			img.set_pixel(px, py, ink)
	_outline(img, ink)
	return img


## Contorno de 1 px em volta da silhueta (pixels transparentes que encostam nela).
func _outline(img: Image, ink: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var marks: Array[Vector2i] = []
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and img.get_pixel(q.x, q.y).a > 0.5:
					marks.append(Vector2i(x, y))
					break
	for m in marks:
		img.set_pixel(m.x, m.y, ink)
