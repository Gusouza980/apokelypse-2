extends Node

## Campo de distâncias até o jogador, como js/systems/pathing.js.
## BFS de 8 vizinhos, sem cortar canto. Muro, lago e árvore bloqueiam.
## Recalcula a cada 0,35 s num raio de 28 tiles. Quem está longe vai reto.
## Uso por inimigo: path_tile(); se >= 0, a linha livre até o jogador (clear_line, a mais cara)
## é guardada por LOS_EVERY; sem linha livre, next_dir() dá a direção.

const Gen := preload("res://scripts/world_gen.gd")
const R := 28
const N := R * 2 + 1
const EVERY := 0.35
const UNSEEN := 32767
## Cada inimigo refaz o teste de linha livre até o jogador a cada 0,2 s (pathing.js:80-82).
const LOS_EVERY := 0.2
## Raio do corpo nos testes de linha. O web usa o raio de cada inimigo (e.r, pathing.js:82 e 98);
## o port usa 12 para todos desde antes da T9 (desvio antigo, mantido).
const LINE_RADIUS := 12.0

var _dist := PackedInt32Array()
var _open := PackedByteArray()
var _ox := 0
var _oy := 0
var _timer := 0.0
var _ready_field := false
var _queue := PackedInt32Array()  # fila da BFS, alocada uma vez

const _DX: Array[int] = [1, -1, 0, 0, 1, 1, -1, -1]
const _DY: Array[int] = [0, 0, 1, -1, 1, -1, 1, -1]


func _ready() -> void:
	add_to_group("path")
	_dist.resize(N * N)
	_open.resize(N * N)
	_queue.resize(N * N)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = EVERY
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")):
		return
	_build(player.global_position)


## Tile do campo em que `from` está, se ele precisa do campo para contornar; -1 se vai reto
## (campo não pronto, fora do raio, colado no jogador ou sem caminho). pathing.js:71-78.
func path_tile(from: Vector2) -> int:
	if not _ready_field:
		return -1
	var tx := int(floor(from.x / float(Gen.TILE))) - _ox
	var ty := int(floor(from.y / float(Gen.TILE))) - _oy
	if tx < 0 or ty < 0 or tx >= N or ty >= N:
		return -1
	var t := ty * N + tx
	var here := _dist[t]
	if here <= 1 or here == UNSEEN:
		return -1
	return t


## Direção para o vizinho de `tile` com menos passos (sem cortar canto), ou ZERO se nenhum.
## Se o atalho até ele roça obstáculo, vai antes ao centro do próprio tile. pathing.js:84-99.
## Quem chama já testou a linha livre até o jogador (clear_line, guardada por LOS_EVERY).
func next_dir(from: Vector2, tile: int, radius: float) -> Vector2:
	var tx := tile % N
	var ty := int(tile / N)
	var bx := tx
	var by := ty
	var best := _dist[tile]
	for k in 8:
		var nx: int = tx + _DX[k]
		var ny: int = ty + _DY[k]
		if nx < 0 or ny < 0 or nx >= N or ny >= N:
			continue
		var v := _dist[ny * N + nx]
		if v >= best:
			continue
		if k >= 4 and (_open[ty * N + nx] == 0 or _open[ny * N + tx] == 0):
			continue
		best = v
		bx = nx
		by = ny
	if bx == tx and by == ty:
		return Vector2.ZERO
	var tile_px := float(Gen.TILE)
	var goal := Vector2((float(_ox + bx) + 0.5) * tile_px, (float(_oy + by) + 0.5) * tile_px)
	if not clear_line(from, goal, radius):
		goal = Vector2((float(_ox + tx) + 0.5) * tile_px, (float(_oy + ty) + 0.5) * tile_px)
	var delta := goal - from
	if delta.length_squared() < 1.0:
		return Vector2.ZERO
	return delta.normalized()


func _build(origin: Vector2) -> void:
	var tile := float(Gen.TILE)
	var px := int(floor(origin.x / tile))
	var py := int(floor(origin.y / tile))
	_ox = px - R
	_oy = py - R
	for i in N * N:
		_dist[i] = UNSEEN
		var tx := _ox + (i % N)
		var ty := _oy + int(i / N)
		_open[i] = 0 if _blocked(tx, ty) else 1
	Obstacles.close_tiles(_open, _ox, _oy, N)
	var start := R * N + R
	_open[start] = 1
	_dist[start] = 0
	var queue := _queue
	var head := 0
	var tail := 1
	queue[0] = start
	while head < tail:
		var c: int = queue[head]
		head += 1
		var cx := c % N
		var cy := int(c / N)
		var step := _dist[c] + 1
		for k in 8:
			var nx: int = cx + _DX[k]
			var ny: int = cy + _DY[k]
			if nx < 0 or ny < 0 or nx >= N or ny >= N:
				continue
			var n := ny * N + nx
			if _open[n] == 0 or _dist[n] != UNSEEN:
				continue
			if k >= 4 and (_open[cy * N + nx] == 0 or _open[ny * N + cx] == 0):
				continue
			_dist[n] = step
			queue[tail] = n
			tail += 1
	_ready_field = true


func _blocked(tx: int, ty: int) -> bool:
	# Arena do ginásio (ArenaGrid, plano kanto K3): dentro dela o terreno de baixo não vale; fora do disco é muro.
	if ArenaGrid.active:
		return ArenaGrid.tile_blocked(tx, ty)
	var kind := Gen.terrain(tx, ty)
	if kind != Gen.FLOOR:
		return true
	return Gen.is_tree(tx, ty)


## Cabe um corpo de raio `radius` em linha reta de `a` até `b`? Amostra a cada 0,4 tile, no
## centro e nas duas bordas (pathing.js:103-118). Laço quente: sem alocação e sem chamada por
## amostra (as três bordas são desenroladas).
func clear_line(a: Vector2, b: Vector2, radius: float) -> bool:
	var delta := b - a
	var length := delta.length()
	if length < 1.0:
		return true
	var dir := delta / length
	var side := dir.orthogonal()
	var width := minf(radius * 0.9, float(Gen.TILE) * 0.45)
	var left := side * -width
	var right := side * width
	var tile := float(Gen.TILE)
	var step := tile * 0.4
	var ox := _ox
	var oy := _oy
	var d := 0.0
	while d <= length:
		var p := a + dir * d
		var q := p + left
		var x := int(floor(q.x / tile)) - ox
		var y := int(floor(q.y / tile)) - oy
		if x < 0 or y < 0 or x >= N or y >= N or _open[y * N + x] == 0:
			return false
		x = int(floor(p.x / tile)) - ox
		y = int(floor(p.y / tile)) - oy
		if x < 0 or y < 0 or x >= N or y >= N or _open[y * N + x] == 0:
			return false
		q = p + right
		x = int(floor(q.x / tile)) - ox
		y = int(floor(q.y / tile)) - oy
		if x < 0 or y < 0 or x >= N or y >= N or _open[y * N + x] == 0:
			return false
		d += step
	return true
