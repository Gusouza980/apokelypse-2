class_name SilverSnow
extends RefCounted

## A neve que se solta (Monte Prateado, plano docs/plans/2026-12-24-johto.md, J15): janela de N × N células de 8 px em volta do
## jogador. `open` descobre a rocha dentro de um polígono; a neve volta sozinha depois de `hold` s. O mesmo mapa vai ao chão como
## textura (shaders/silver_snow.gdshaderinc): o que se vê é o que vale. Uma fatia das linhas por passo, sem alocação.

const N := 256
const CELL := 8.0
const SLICES := 15 ## cada linha é vista 4 vezes por segundo
const REFILL := 18 ## 0..255 por visita: a neve volta em 3,5 s
const DRIFT := 440.0 ## px do meio até a janela mudar de lugar

var origin := Vector2.INF ## canto da janela, em px de mundo
var tex: ImageTexture
var version := 0
var _snow := PackedByteArray()
var _hold := PackedByteArray() ## quartos de segundo até a neve começar a voltar
var _live := PackedInt32Array() ## por linha: células que não estão cheias (cota de cima)
var _slice := 0
var _dirty := false
var _moved := false ## a janela andou: a textura vai junto no mesmo passo
var _img: Image


func _init() -> void:
	_snow.resize(N * N)
	_hold.resize(N * N)
	_live.resize(N)
	_img = Image.create_empty(N, N, false, Image.FORMAT_R8)
	_img.fill(Color.WHITE)
	fill()
	tex = ImageTexture.create_from_image(_img)


func fill() -> void:
	_snow.fill(255)
	_hold.fill(0)
	_live.fill(0)
	_dirty = true


## Mantém o jogador perto do meio da janela.
func follow(p: Vector2) -> bool:
	var half := N * CELL * 0.5
	if origin != Vector2.INF and maxf(absf(p.x - origin.x - half), absf(p.y - origin.y - half)) < DRIFT:
		return false
	var next := ((p - Vector2(half, half)) / CELL).floor() * CELL
	if origin != Vector2.INF:
		var d := Vector2i((next - origin) / CELL)
		if absi(d.x) >= N or absi(d.y) >= N:
			fill()
		else:
			_shift(d)
	origin = next
	version += 1
	_dirty = true
	_moved = true
	return true


func _shift(d: Vector2i) -> void:
	var snow := _snow.duplicate()
	var hold := _hold.duplicate()
	var live := _live.duplicate()
	_snow.fill(255)
	_hold.fill(0)
	_live.fill(0)
	for y in N:
		var from := y + d.y
		if from < 0 or from >= N or live[from] == 0:
			continue
		for x in range(maxi(0, -d.x), mini(N, N - d.x)):
			_snow[y * N + x] = snow[from * N + x + d.x]
			_hold[y * N + x] = hold[from * N + x + d.x]
		_live[y] = live[from]


func bare(p: Vector2) -> bool:
	var x := int((p.x - origin.x) / CELL)
	var y := int((p.y - origin.y) / CELL)
	return x >= 0 and y >= 0 and x < N and y < N and _snow[y * N + x] < 128


## Descobre a rocha dentro do polígono (px de mundo) por `hold` s.
func open(poly: PackedVector2Array, hold: float) -> void:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q in poly:
		lo = lo.min(q)
		hi = hi.max(q)
	var h := mini(255, int(hold * 4.0))
	var n := poly.size()
	for y in range(maxi(0, int((lo.y - origin.y) / CELL)), mini(N, int((hi.y - origin.y) / CELL) + 1)):
		var py := origin.y + (float(y) + 0.5) * CELL
		for x in range(maxi(0, int((lo.x - origin.x) / CELL)), mini(N, int((hi.x - origin.x) / CELL) + 1)):
			var px := origin.x + (float(x) + 0.5) * CELL
			var odd := false
			var j := n - 1
			for i in n:
				var a := poly[i]
				var b := poly[j]
				if (a.y > py) != (b.y > py) and px < (b.x - a.x) * (py - a.y) / (b.y - a.y) + a.x:
					odd = not odd
				j = i
			if odd:
				if _snow[y * N + x] == 255:
					_live[y] += 1
				_snow[y * N + x] = 0
				_hold[y * N + x] = h
	_dirty = true


## Descobre um disco.
func open_disc(at: Vector2, r: float, hold: float) -> void:
	var h := mini(255, int(hold * 4.0))
	for y in range(maxi(0, int((at.y - r - origin.y) / CELL)), mini(N, int((at.y + r - origin.y) / CELL) + 1)):
		for x in range(maxi(0, int((at.x - r - origin.x) / CELL)), mini(N, int((at.x + r - origin.x) / CELL) + 1)):
			var q := origin + Vector2(float(x) + 0.5, float(y) + 0.5) * CELL
			if q.distance_squared_to(at) < r * r:
				if _snow[y * N + x] == 255:
					_live[y] += 1
				_snow[y * N + x] = 0
				_hold[y * N + x] = h
	_dirty = true


## A neve volta. true se a textura mudou (quem chama só manda o canto, a textura é a mesma).
func tick() -> void:
	_slice = (_slice + 1) % SLICES
	for y in range(_slice, N, SLICES):
		if _live[y] == 0:
			continue
		var live := 0
		var o := y * N
		for i in range(o, o + N):
			var v := _snow[i]
			if v == 255:
				continue
			live += 1
			if _hold[i] > 0:
				_hold[i] -= 1
			else:
				_snow[i] = mini(255, v + REFILL)
				_dirty = true
		_live[y] = live
	if _moved or (_dirty and _slice % 5 == 0):
		_dirty = false
		_moved = false
		_img.set_data(N, N, false, Image.FORMAT_R8, _snow)
		tex.update(_img)
