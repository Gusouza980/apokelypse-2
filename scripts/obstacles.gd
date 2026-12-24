class_name Obstacles
extends RefCounted

## Obstáculos circulares do mapa que bloqueiam corpo, tiro e caminho: altar e baú com cadeado
## (plano 2026-12-08-altares-fontes-armadilhas; web world.js collide/projectileBlock/isFree, prop sólido).
## Poucos por vez (dezenas), então vive em arrays paralelos; o mapa de tiles (`_mask`) deixa a
## pergunta mais comum do laço quente ("há obstáculo por aqui?") custar uma leitura de byte.
## Mapa infinito (plano 2026-12-08-mapa-infinito): a máscara é um hash por tile (tx mod MASK, ty mod MASK). Dois
## tiles a MASK tiles um do outro dividem o byte; o falso "perto" só faz cair na conta exata, que continua certa.
## Quem tem o obstáculo registra com add() e o tira com remove(); `version` sobe a cada mudança.

const TILE := 32
const MASK := 256
const _MASK_BITS := 8

const Relief := preload("res://scripts/relief_field.gd")
static var relief: Relief
static var version := 0
static var count := 0
static var pos := PackedVector2Array()
static var rad := PackedFloat32Array()
static var ids := PackedInt32Array()
static var _next_id := 1
## 1 nos tiles a até um tile de algum obstáculo (o corpo e o raio do obstáculo cabem em um tile).
static var _mask := PackedByteArray()


static func clear() -> void:
	pos.clear()
	rad.clear()
	ids.clear()
	count = 0
	_mask.clear()
	version += 1


## Registra o círculo (pé do prop, raio) e devolve o id para remove().
static func add(at: Vector2, r: float) -> int:
	var id := _next_id
	_next_id += 1
	pos.append(at)
	rad.append(r)
	ids.append(id)
	count += 1
	_rebuild_mask()
	version += 1
	return id


## Muda o círculo de lugar (pedra empurrada).
static func move(id: int, at: Vector2) -> void:
	var i := ids.find(id)
	if i < 0:
		return
	pos[i] = at
	_rebuild_mask()
	version += 1


static func remove(id: int) -> void:
	var i := ids.find(id)
	if i < 0:
		return
	pos.remove_at(i)
	rad.remove_at(i)
	ids.remove_at(i)
	count -= 1
	_rebuild_mask()
	version += 1


## Algum obstáculo a menos de `reach` + raio dele de `point`? (círculo contra círculo, como o `isFree` do web)
static func blocks(point: Vector2, reach: float) -> bool:
	if relief != null and relief.blocks(point, reach):
		return true
	if count == 0 or not _near(point):
		return false
	for i in count:
		var min_d := reach + rad[i]
		if point.distance_squared_to(pos[i]) < min_d * min_d:
			return true
	return false


## Empurra o círculo (centro `at`, raio `r`) para fora de cada obstáculo (collide() do web).
static func push(at: Vector2, r: float) -> Vector2:
	if relief != null:
		at = relief.resolve(at, r, false)
	if count == 0 or not _near(at):
		return at
	var e := at
	for i in count:
		var min_d := r + rad[i]
		var away := e - pos[i]
		var d2 := away.length_squared()
		if d2 < min_d * min_d:
			var d := sqrt(d2)
			e = pos[i] + (away / d if d > 0.001 else Vector2.DOWN) * min_d
	return e


## Fecha no campo de caminho (flow field) o tile de cada obstáculo.
static func close_tiles(open: PackedByteArray, ox: int, oy: int, n: int) -> void:
	if relief != null and not relief.suspended:
		for i in relief.count:
			var p := relief.centers[i]
			var tx := floori(p.x / TILE) - ox
			var ty := floori(p.y / TILE) - oy
			if tx >= 0 and ty >= 0 and tx < n and ty < n:
				open[ty * n + tx] = 0
	for i in count:
		var x := int(floor(pos[i].x / float(TILE))) - ox
		var y := int(floor(pos[i].y / float(TILE))) - oy
		if x >= 0 and y >= 0 and x < n and y < n:
			open[y * n + x] = 0


static func _near(point: Vector2) -> bool:
	if _mask.is_empty():
		return false
	var tx := int(floor(point.x / float(TILE))) & (MASK - 1)
	var ty := int(floor(point.y / float(TILE))) & (MASK - 1)
	return _mask[(ty << _MASK_BITS) | tx] != 0


static func _rebuild_mask() -> void:
	_mask.resize(MASK * MASK)
	_mask.fill(0)
	for i in count:
		var cx := int(floor(pos[i].x / float(TILE)))
		var cy := int(floor(pos[i].y / float(TILE)))
		for b in range(-1, 2):
			for a in range(-1, 2):
				_mask[(((cy + b) & (MASK - 1)) << _MASK_BITS) | ((cx + a) & (MASK - 1))] = 1
