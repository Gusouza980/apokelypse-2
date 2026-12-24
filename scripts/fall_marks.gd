class_name FallMarks
extends Node2D

## Quem despenca num rombo ou num vão: o corpo encolhe e some no rumo da queda. Um nó só, com vagas fixas. Torre Sprout
## (SproutMarks) e Ginásio de Violet (VioletRide).

const FALLS := 40
const FALL_S := 0.55

var tint := Color(0.25, 0.2, 0.3) ## cor de quem já está fundo
var _n := 0
var _pos := PackedVector2Array()
var _dir := PackedVector2Array()
var _age := PackedFloat32Array()
var _tex: Array[Texture2D] = []
var _frame := PackedVector2Array()
var _meta: Dictionary = {}
var _books: Dictionary = {}
var _dirty := false


func _init() -> void:
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pos.resize(FALLS)
	_dir.resize(FALLS)
	_age.resize(FALLS)
	_frame.resize(FALLS)
	_tex.resize(FALLS)
	_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))


## O corpo da espécie `dex` cai em `at`, no rumo `d`. Sem vaga, cai sem desenho.
func fall(dex: int, at: Vector2, d: Vector2) -> void:
	if _n >= FALLS:
		return
	if not _books.has(dex):
		var walk: Dictionary = _meta[str(dex)]["Walk"]
		_books[dex] = [load("res://assets/pokemon/%d/Walk.png" % dex), Vector2(float(walk["w"]), float(walk["h"]))]
	_pos[_n] = at
	_dir[_n] = d
	_age[_n] = 0.0
	_tex[_n] = _books[dex][0]
	_frame[_n] = _books[dex][1]
	_n += 1


## Há outro desenho a refazer neste quadro (a classe filha diz).
func _busy() -> bool:
	return false


func _process(delta: float) -> void:
	var i := _n - 1
	while i >= 0:
		_age[i] += delta
		if _age[i] >= FALL_S:
			_n -= 1
			_pos[i] = _pos[_n]
			_dir[i] = _dir[_n]
			_age[i] = _age[_n]
			_tex[i] = _tex[_n]
			_frame[i] = _frame[_n]
		i -= 1
	var on := _n > 0 or _busy()
	if on or _dirty:
		queue_redraw()
	_dirty = on


func _draw() -> void:
	for i in _n:
		var k := _age[i] / FALL_S
		var s := roundf(lerpf(2.0, 0.6, k) * 8.0) / 8.0
		var size := _frame[i] * s
		var at := _pos[i] + _dir[i] * (18.0 + 26.0 * k) + Vector2(0, 30.0 * k * k)
		draw_texture_rect_region(_tex[i], Rect2(at - Vector2(size.x * 0.5, size.y * 0.8), size), Rect2(Vector2.ZERO, _frame[i]), Color(lerpf(1.0, tint.r, k), lerpf(1.0, tint.g, k), lerpf(1.0, tint.b, k), 1.0 - k * k * 0.6))
