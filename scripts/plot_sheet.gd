class_name PlotSheet
extends RefCounted

## Atlas de um mapa em pedaços (CeladonLayout, FuchsiaLayout), na grade da Zona Safari: células 0 a 15 e de SECOND em diante, peças
## de 96 × 80 px de arte com o pé em (48, 58); 16 a SECOND - 1, plantas baixas de 32 × 32 com o pé em (16, 32). De `floor_from` em
## diante são peças de chão. Guarda o que é igual nos dois: a fila de instâncias da decoração e o carimbo da profundidade.

const N := WorldGen.CHUNK
const BLADES := 16
const SECOND := 40
const SIZE := Vector2i(96, 80)
const FOOT := Vector2i(48, 58)
const BLADE := Vector2i(32, 32)
const BLADE_FOOT := Vector2i(16, 32)
const STRIDE := 12
const STAMP_ROWS := 4

var _art: Texture2D
var _floor_from := 0
var _end := 0
var _soft: Array ## plantas que velam só as pernas (canal G)
var _hard: Array ## plantas que encobrem como peça
var _blade_code: Image
var _hard_code: Image
var _piece_code: Image
var _masks: Array[Image] = []
var _tmp: Image
var _tmp_of := Vector2i(1 << 30, 0)
var _tmp_row := 0


func _init(art: Texture2D, floor_from: int, end: int, soft: Array, hard: Array) -> void:
	_art = art
	_floor_from = floor_from
	_end = end
	_soft = soft
	_hard = hard


func reset() -> void:
	_tmp_of = Vector2i(1 << 30, 0)


## Fila `j` do pedaço em ordem de desenho: peça de chão primeiro; o resto, de cima para baixo.
func pack(c: SafariLayout.Chunk, j: int, row: Array[Vector3]) -> void:
	c.rows[j] = c.buf.size()
	row.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _key(a) < _key(b))
	var o := c.buf.size()
	c.buf.resize(o + row.size() * STRIDE)
	for s in row:
		var id := int(s.z)
		var big := id < BLADES or id >= SECOND
		var size := (SIZE if big else BLADE) * 2
		var foot := (FOOT if big else BLADE_FOOT) * 2
		c.buf[o] = size.x
		c.buf[o + 3] = s.x - foot.x
		c.buf[o + 5] = size.y
		c.buf[o + 7] = s.y - foot.y
		c.buf[o + 8] = s.z
		c.buf[o + 9] = PmdHash.unit(int(s.x), int(s.y), 61)
		c.buf[o + 10] = s.x
		c.buf[o + 11] = s.y
		o += STRIDE
	c.rows[N] = c.buf.size()


func _key(s: Vector3) -> float:
	return s.y - (4096.0 if s.z >= _floor_from else 0.0)


func _load_masks() -> void:
	var atlas := _art.get_image()
	_piece_code = SafariLayout._codes(SIZE, FOOT.y, 0.0)
	_blade_code = SafariLayout._codes(BLADE, BLADE_FOOT.y - 1, 1.0)
	_hard_code = SafariLayout._codes(BLADE, BLADE_FOOT.y - 1, 0.0)
	for i in _end:
		if i >= BLADES and i < SECOND:
			var k := i - BLADES
			_masks.append(SafariLayout._mask(atlas, Rect2i(Vector2i(k % 12 * 32, 320 + k / 12 * 32), BLADE), 32) if i in _soft or i in _hard else null)
		elif i < _floor_from:
			var at := Vector2i(i % 4, i / 4) * SIZE if i < BLADES else Vector2i((i - SECOND) % 4 * SIZE.x, 384 + (i - SECOND) / 4 * SIZE.y)
			_masks.append(SafariLayout._mask(atlas, Rect2i(at, SIZE), FOOT.y))
		else:
			_masks.append(null)
	_tmp = Image.create(N * 16, N * 16, false, Image.FORMAT_RG8)


## Silhuetas do pedaço na ordem em que a decoração desenha, STAMP_ROWS filas de tiles por vez (como SafariLayout.stamp_step);
## true quando o pedaço foi para `depth`. `chunk`: função do layout que devolve o pedaço (cx, cy).
func stamp_step(chunk: Callable, cx: int, cy: int, depth: Image) -> bool:
	if _masks.is_empty():
		_load_masks()
	if _tmp_of != Vector2i(cx, cy):
		_tmp_of = Vector2i(cx, cy)
		_tmp_row = 0
		_tmp.fill(Color.BLACK)
	var ax := cx * N * 16
	var ay := cy * N * 16
	for step in STAMP_ROWS:
		var j := _tmp_row % N
		for dx in range(-1, 2):
			var c: SafariLayout.Chunk = chunk.call(cx + dx, cy + _tmp_row / N)
			for o in range(c.rows[j], c.rows[j + 1], STRIDE):
				var id := int(c.buf[o + 8])
				var x := int(c.buf[o + 10]) / 2 - ax
				if _masks[id] == null or x < -48 or x > N * 16 + 48:
					continue
				var at := Vector2i(x, int(c.buf[o + 11]) / 2 - ay)
				if id >= BLADES and id < SECOND:
					_tmp.blit_rect_mask(_blade_code if id in _soft else _hard_code, _masks[id], Rect2i(Vector2i.ZERO, BLADE), at - BLADE_FOOT)
				else:
					_tmp.blit_rect_mask(_piece_code, _masks[id], Rect2i(Vector2i.ZERO, SIZE), at - FOOT)
		_tmp_row += 1
	if _tmp_row < N + 4: # a peça mais alta tem 58 px de arte, menos de 4 tiles
		return false
	_tmp_of = Vector2i(1 << 30, 0)
	depth.blit_rect(_tmp, Rect2i(Vector2i.ZERO, _tmp.get_size()), Vector2i(posmod(ax, depth.get_width()), posmod(ay, depth.get_height())))
	return true
