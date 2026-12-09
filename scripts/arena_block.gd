class_name ArenaBlock
extends Node2D

## Uma peça de pedra da arena do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3): rocha fixa ('#') ou muro de
## um grupo que abre e fecha (letra do layout). Peça única do mapa (nó permitido, CLAUDE.md 1.1: uma arena tem ~15).
## Fica no mundo com Y-sort pelo pé (a borda de baixo do retângulo de tiles), então quem passa atrás é coberto. A colisão
## não é daqui: é a ArenaGrid (tiles). O desenho é pixel art pintado uma vez numa Image (px de arte = 2 px de mundo):
## topo com pedras e luz, frente com fiadas de pedra, rachas e pé escuro; a rocha fixa tem o topo irregular. O muro sobe
## do chão (`rise` 0..1 mostra a parte de cima da imagem acima do chão) e treme enquanto sobe.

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


## `pal`: 4 tons da pedra, do escuro ao claro, e a cor da junta.
func setup(rect: Rect2i, is_gate: bool, group: String, face_px: float, pal: PackedColorArray, ink: Color) -> void:
	tiles = rect
	gate = is_gate
	letter = group
	height = face_px
	rise = 0.0 if gate else 1.0
	# Pé: meio da borda de baixo do retângulo.
	position = Vector2((rect.position.x + rect.size.x * 0.5) * TILE, (rect.position.y + rect.size.y) * TILE)
	_w = rect.size.x * TILE / PX
	_top = rect.size.y * TILE / PX
	_face = int(face_px) / PX
	_tex = ImageTexture.create_from_image(_paint(pal, ink))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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


func _draw() -> void:
	if _tex == null or rise <= 0.0:
		return
	var w := float(_w * PX)
	var top := float(_top * PX)
	var face := float(_face * PX) * rise
	var x0 := -w * 0.5
	var jitter := roundf(sin(float(Engine.get_process_frames()) * 1.7) * 2.0 * _shake)
	# Sombra no chão, para baixo e à direita (sol de cima-esquerda, como as árvores).
	draw_rect(Rect2(x0 + 6.0, -top + 6.0, w, top), Color(0.05, 0.04, 0.03, 0.35 * rise))
	# A imagem: topo (altura `top`) + frente (`face` cheia); com `rise` < 1 mostra só o alto dela acima do chão.
	var shown := float(_top + _face) * PX - (float(_face * PX) - face)
	var src := Rect2(0, 0, _w, shown / PX)
	var dst := Rect2(x0 + jitter, -shown, w, shown)
	draw_texture_rect_region(_tex, dst, src)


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
