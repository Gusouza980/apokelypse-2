class_name ArenaGrid
extends RefCounted

## Grade da arena do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3): o "terreno" de dentro do disco aberto
## (ClearingMap.open_disc) enquanto a luta do líder dura. Dentro do disco o mapa ignora o terreno de baixo (como na fenda
## e no laboratório); com a grade ativa, pilares e muros da arena voltam a bloquear corpo, tiro e caminho, lidos daqui
## por tile, sem física: ClearingMap (solid, push_out, shot_block), ShotSystem._blocked, FlowField._blocked e
## WildEnemy.can_step (horda e chefes). Estado estático em arrays tipados, como o Obstacles; nada aqui roda por quadro.
## O layout vem dos dados (data/gyms.json, `layout`): '.' chão, '#' rocha fixa, letra = grupo de muro que abre e fecha.
## Peças fixas próprias de cada arena (fatia K5b, `arena.pieces` nos dados): os caracteres de `fixed` também são fixos e
## sólidos, e `cell_char` guarda o caractere de cada célula (a GymArena desenha cada tipo de peça no estilo dele).
## Peça baixa (fatia K5c, `shots: false` da peça nos dados: o lago e os canteiros de Celadon): bloqueia corpo e caminho, mas
## o tiro passa por cima (`shot_solid_at`, lido pelo ClearingMap.shot_block e pelo ShotSystem._blocked). Sem peça baixa no
## layout, tiro e corpo leem a mesma grade (Pewter, Cerulean e Vermilion como antes).
## Marca de chão (fatia K5f, `mark: true` da peça nos dados: ilhas e pontes de Cinnabar): não bloqueia nada; só o
## caractere fica em `cell_char` para a mecânica.
## Grupo baixo (fatia K5g): um grupo cujo caractere está em `pass_shots` (a terra solta de Viridian que vira fosso) também
## deixa o tiro passar quando fechado.

const TILE := 32
## Anel do disco que é muro (ClearingMap.solid: gap entre r - RING e r).
const RING := 28.0

static var active := false
static var center := Vector2.ZERO
static var radius := 0.0
static var origin := Vector2i.ZERO ## tile do canto (0, 0) da grade
static var cols := 0
static var rows := 0
## Grupo de cada célula: 0 chão, 1 rocha fixa, 2.. grupos de muro (índice em `groups` + 2).
static var cell_group := PackedByteArray()
## Célula sólida agora (rocha, ou muro do grupo fechado).
static var solid := PackedByteArray()
## Caractere do layout de cada célula (código ASCII; 0 = chão; a marca de chão guarda o dela).
static var cell_char := PackedByteArray()
## Célula de peça baixa (o tiro passa por cima).
static var low := PackedByteArray()
## Letras dos grupos de muro, na ordem do índice.
static var groups: PackedStringArray = PackedStringArray()
## Sobe a cada mudança (abrir, fechar, montar).
static var version := 0
static var _open_r2 := 0.0


## Monta a grade a partir das linhas do layout, centrada no tile `center_tile` (o centro do layout). `fixed`: caracteres
## de peça fixa (sólida sempre); o resto que não é chão é grupo de muro.
static func build(center_tile: Vector2i, disc_radius: float, layout: PackedStringArray, fixed := "#", pass_shots := "", marks := "") -> void:
	rows = layout.size()
	cols = 0
	for line in layout:
		cols = maxi(cols, line.length())
	origin = center_tile - Vector2i(cols / 2, rows / 2)
	center = Vector2(center_tile * TILE) + Vector2(TILE, TILE) * 0.5
	radius = disc_radius
	var open := maxf(0.0, radius - RING)
	_open_r2 = open * open
	cell_group = PackedByteArray()
	cell_group.resize(cols * rows)
	cell_group.fill(0)
	solid = PackedByteArray()
	solid.resize(cols * rows)
	solid.fill(0)
	cell_char = PackedByteArray()
	cell_char.resize(cols * rows)
	cell_char.fill(0)
	low = PackedByteArray()
	low.resize(cols * rows)
	low.fill(0)
	groups = PackedStringArray()
	for y in rows:
		var line: String = layout[y]
		for x in line.length():
			var ch := line[x]
			if ch == "." or ch == " ":
				continue
			var i := y * cols + x
			cell_char[i] = ch.unicode_at(0) & 0xff
			if marks.contains(ch):
				continue
			if fixed.contains(ch):
				cell_group[i] = 1
				solid[i] = 1
				if pass_shots.contains(ch):
					low[i] = 1
				continue
			var g := groups.find(ch)
			if g < 0:
				groups.append(ch)
				g = groups.size() - 1
			cell_group[i] = g + 2
			if pass_shots.contains(ch):
				low[i] = 1
	active = true
	version += 1


static func close() -> void:
	active = false
	cols = 0
	rows = 0
	cell_group = PackedByteArray()
	solid = PackedByteArray()
	cell_char = PackedByteArray()
	low = PackedByteArray()
	groups = PackedStringArray()
	version += 1


## Fecha (true) ou abre o grupo de muro `letter`.
static func set_group(letter: String, closed: bool) -> void:
	var g := groups.find(letter)
	if g < 0:
		return
	var code := g + 2
	var v := 1 if closed else 0
	for i in cell_group.size():
		if cell_group[i] == code:
			solid[i] = v
	version += 1


static func group_closed(letter: String) -> bool:
	var g := groups.find(letter)
	if g < 0:
		return false
	var code := g + 2
	for i in cell_group.size():
		if cell_group[i] == code:
			return solid[i] != 0
	return false


## O ponto bloqueia tiro? (sólido e não é peça baixa)
static func shot_solid_at(p: Vector2) -> bool:
	var x := floori(p.x / float(TILE)) - origin.x
	var y := floori(p.y / float(TILE)) - origin.y
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return false
	var i := y * cols + x
	return solid[i] != 0 and low[i] == 0


## Ponto dentro da parte aberta do disco (fora do anel de muro).
static func inside(p: Vector2) -> bool:
	return p.distance_squared_to(center) < _open_r2


## Tile sólido na grade (fora da grade: chão).
static func tile_solid(tx: int, ty: int) -> bool:
	var x := tx - origin.x
	var y := ty - origin.y
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return false
	return solid[y * cols + x] != 0


## Tile bloqueado para o caminho (FlowField): sólido, ou com o centro fora da parte aberta do disco.
static func tile_blocked(tx: int, ty: int) -> bool:
	if tile_solid(tx, ty):
		return true
	return not inside(Vector2(tx * TILE + TILE / 2, ty * TILE + TILE / 2))


## O ponto cai num tile sólido? (só a grade; quem chama já sabe que está dentro do disco)
static func solid_at(p: Vector2) -> bool:
	return tile_solid(floori(p.x / float(TILE)), floori(p.y / float(TILE)))


## Um círculo de raio `reach` em `p` encosta em algo sólido (tile sólido ou anel do disco)?
static func blocks(p: Vector2, reach: float) -> bool:
	var open := sqrt(_open_r2) - reach
	if open <= 0.0 or p.distance_squared_to(center) >= open * open:
		return true
	var size := float(TILE)
	var t0x := floori((p.x - reach) / size)
	var t1x := floori((p.x + reach) / size)
	var t0y := floori((p.y - reach) / size)
	var t1y := floori((p.y + reach) / size)
	for ty in range(t0y, t1y + 1):
		for tx in range(t0x, t1x + 1):
			if not tile_solid(tx, ty):
				continue
			var qx := clampf(p.x, tx * size, tx * size + size)
			var qy := clampf(p.y, ty * size, ty * size + size)
			var dx := p.x - qx
			var dy := p.y - qy
			if dx * dx + dy * dy < reach * reach:
				return true
	return false


## Ponto livre mais perto de `p` para um corpo de raio `reach` (centro de tile, em anéis de tiles): quem estava onde o
## muro subiu sai por ali. Devolve `p` se já está livre ou se não achou nada em `max_ring` tiles.
static func nearest_free(p: Vector2, reach: float, max_ring := 6) -> Vector2:
	if not blocks(p, reach):
		return p
	var base := Vector2i(floori(p.x / float(TILE)), floori(p.y / float(TILE)))
	for ring in range(1, max_ring + 1):
		var best := Vector2.INF
		var best_d := INF
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if absi(dx) != ring and absi(dy) != ring:
					continue
				var c := Vector2((base.x + dx) * TILE + TILE / 2, (base.y + dy) * TILE + TILE / 2)
				if blocks(c, reach):
					continue
				var d := c.distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = c
		if best_d < INF:
			return best
	return p


## Empurra o círculo (centro `at`, raio `r`) para fora dos tiles sólidos (caixa do tile, como o muro do mapa).
static func push(at: Vector2, r: float) -> Vector2:
	var e := at
	var size := float(TILE)
	for pass_ in 2:
		var t0x := floori((e.x - r) / size)
		var t1x := floori((e.x + r) / size)
		var t0y := floori((e.y - r) / size)
		var t1y := floori((e.y + r) / size)
		for ty in range(t0y, t1y + 1):
			for tx in range(t0x, t1x + 1):
				if not tile_solid(tx, ty):
					continue
				var bx := tx * size
				var by := ty * size
				var qx := clampf(e.x, bx, bx + size)
				var qy := clampf(e.y, by, by + size)
				var d := Vector2(e.x - qx, e.y - qy)
				var d2 := d.length_squared()
				if d2 >= r * r:
					continue
				if d2 > 1e-6:
					e += d / sqrt(d2) * (r - sqrt(d2))
				else:
					# Centro dentro da caixa (o muro subiu em cima): sai pelo lado mais perto.
					var l := e.x - bx
					var rr := bx + size - e.x
					var u := e.y - by
					var dn := by + size - e.y
					var m := minf(minf(l, rr), minf(u, dn))
					if m == l:
						e.x = bx - r
					elif m == rr:
						e.x = bx + size + r
					elif m == u:
						e.y = by - r
					else:
						e.y = by + size + r
	# Ainda dentro da pedra (o centro estava no meio de uma peça de 2 tiles ou mais): sai pelo chão livre mais perto.
	if blocks(e, r * 0.9):
		e = nearest_free(e, r)
	return e
