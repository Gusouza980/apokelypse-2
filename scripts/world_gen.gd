class_name WorldGen
extends RefCounted

## Terreno do mapa aberto, a mesma regra do jogo web (js/world/world.js terrainRaw/placeProps), sem fenda.
## Mapa infinito (plano 2026-12-08-mapa-infinito): o tipo e a árvore de cada tile são uma função pura de
## (tx, ty, SEED), calculada por pedaço (chunk) de 16 × 16 tiles na primeira consulta e guardada num cache de
## tamanho fixo. O claro inicial fica em (0, 0). Não há borda: andar para qualquer lado sempre acha mapa.
##
## Cache: CACHE × CACHE vagas de pedaço, endereçadas por (cx mod CACHE, cy mod CACHE) (mapeamento direto, sem
## Dictionary). Dois pedaços só disputam a vaga se estiverem a CACHE pedaços (16 384 px) um do outro; o de fora é
## recalculado quando voltar a ser consultado. Memória fixa: CACHE² × 512 bytes.
## Dentro do retângulo antigo (REF_HALF_X × REF_HALF_Y, data/walk_grid.bin) o resultado é o mesmo do arquivo,
## menos o anel colado à borda antiga, onde o muro de borda tirava árvores (tools/check_infinite_map.gd).

const SEED := 1
const TILE := 32
const CHUNK := 16
const CHUNK_PX := CHUNK * TILE
const FLOOR := 0
const WALL := 1
const LIQUID := 2
## Retângulo do mapa antigo (walk_grid.bin): só referência para checks e para as listas de baús e peças.
const REF_HALF_X := 64
const REF_HALF_Y := 48

const CACHE := 32
const _CMASK := CACHE - 1
const _CBITS := 5
const _RING := CHUNK + 2 ## pedaço com 1 tile de borda: a regra da árvore olha os 8 vizinhos
const _NO_CHUNK := 0x7FFFFFFF

static var _kx := PackedInt32Array()
static var _ky := PackedInt32Array()
static var _kind := PackedByteArray()
static var _tree := PackedByteArray()
static var _ring := PackedByteArray()
## Árvores do tema do local (SiteTheme.tree_*, plano kanto K2): árvore solta, teto do sorteio no bosque e limiar do campo
## de bosque. Os valores iniciais são os do web (mapa de sempre); `configure` troca e esvazia o cache se mudou.
static var tree_lone := 0.006
static var tree_grove_hash := 0.07
static var tree_grove_fbm := 0.6
## Ilhas Espuma: SeafoamLayout manda por cima do sorteio (canais, gelo dos lagos, galeria).
static var foam := false
## Estrada Vitória: VictoryLayout (salões fechados, portas, desabamento).
static var halls := false
## Diagnóstico (checks e medição): pedaços calculados e o tempo gasto neles.
static var chunks_made := 0
static var gen_usec := 0


static func _static_init() -> void:
	_kx.resize(CACHE * CACHE)
	_kx.fill(_NO_CHUNK)
	_ky.resize(CACHE * CACHE)
	_ky.fill(_NO_CHUNK)
	_kind.resize(CACHE * CACHE * CHUNK * CHUNK)
	_tree.resize(CACHE * CACHE * CHUNK * CHUNK)
	_ring.resize(_RING * _RING)


static func terrain(tx: int, ty: int) -> int:
	var cx := tx >> 4
	var cy := ty >> 4
	var s := ((cy & _CMASK) << _CBITS) | (cx & _CMASK)
	if _kx[s] != cx or _ky[s] != cy:
		_make(s, cx, cy)
	return _kind[(s << 8) | ((ty & 15) << 4) | (tx & 15)]


static func is_tree(tx: int, ty: int) -> bool:
	var cx := tx >> 4
	var cy := ty >> 4
	var s := ((cy & _CMASK) << _CBITS) | (cx & _CMASK)
	if _kx[s] != cx or _ky[s] != cy:
		_make(s, cx, cy)
	return _tree[(s << 8) | ((ty & 15) << 4) | (tx & 15)] == 1


## Regras de árvore do tema do local. Se mudou, o cache é esvaziado (o terreno é refeito com as regras novas).
static func configure(theme: SiteTheme) -> void:
	var foam_now := theme.site == SeafoamLayout.SITE
	if foam_now:
		SeafoamLayout.begin() # run nova: canais cheios e gelo inteiro
	if foam_now or foam:
		clear_cache()
	foam = foam_now
	var halls_now := theme.site == VictoryLayout.SITE
	if halls_now:
		VictoryLayout.begin()
	if halls_now or halls:
		clear_cache()
	halls = halls_now
	if theme.tree_lone == tree_lone and theme.tree_grove_hash == tree_grove_hash and theme.tree_grove_fbm == tree_grove_fbm:
		return
	tree_lone = theme.tree_lone
	tree_grove_hash = theme.tree_grove_hash
	tree_grove_fbm = theme.tree_grove_fbm
	clear_cache()


## Esquece o pedaço (o terreno dele mudou: SeafoamLayout). A próxima consulta refaz.
static func forget(cx: int, cy: int) -> void:
	var s := ((cy & _CMASK) << _CBITS) | (cx & _CMASK)
	if _kx[s] == cx and _ky[s] == cy:
		_kx[s] = _NO_CHUNK


## O pedaço (cx, cy) já está no cache?
static func has_chunk(cx: int, cy: int) -> bool:
	var s := ((cy & _CMASK) << _CBITS) | (cx & _CMASK)
	return _kx[s] == cx and _ky[s] == cy


## Calcula o pedaço agora, se ainda não estiver no cache (pré-geração).
static func ensure_chunk(cx: int, cy: int) -> void:
	var s := ((cy & _CMASK) << _CBITS) | (cx & _CMASK)
	if _kx[s] != cx or _ky[s] != cy:
		_make(s, cx, cy)


## Esvazia o cache (checks: medir o custo de gerar do zero e provar que o resultado não depende da ordem).
static func clear_cache() -> void:
	_kx.fill(_NO_CHUNK)
	_ky.fill(_NO_CHUNK)


## Pedaço que contém o ponto do mundo.
static func chunk_of(point: Vector2) -> Vector2i:
	return Vector2i(int(floor(point.x / float(CHUNK_PX))), int(floor(point.y / float(CHUNK_PX))))


## Baú no tile (js/world/world.js placeProps:395-407, o mesmo sorteio por tile do web): -1 nenhum, 0 baú que se
## quebra, 1 baú com cadeado. Regras: tile de chão sem árvore, com os 8 vizinhos de chão, a 7 tiles ou mais do início
## (a mais de 12 para o cadeado); o baú pequeno sorteia `seed+404` em (0,985; 0,992] e `seed+606` < 0,07 × `chest_mul`
## (Cazatesoros); o cadeado sorteia `seed+909` em [0,0008; 0,0011). Altar, fonte e armadilha têm prioridade
## (world.js:399-403: o tipo escolhido antes vale). Os sorteios vêm antes do terreno só por custo; o resultado é o mesmo.
static func chest_at(tx: int, ty: int, chest_mul: float) -> int:
	var d2 := tx * tx + ty * ty
	if d2 < 49:
		return -1
	var hs := PmdHash.unit(tx, ty, SEED + 909)
	var big := d2 > 144 and hs >= 0.0008 and hs < 0.0011
	if not big:
		if d2 > 144 and hs < Specials.trap_hi:
			return -1
		var h := PmdHash.unit(tx, ty, SEED + 404)
		if h <= 0.985 or h > 0.992:
			return -1
		if PmdHash.unit(tx, ty, SEED + 606) >= 0.07 * chest_mul:
			return -1
	if not _open_floor(tx, ty):
		return -1
	return 1 if big else 0


## Altar, fonte ou armadilha no tile (js/world/world.js placeProps:397-403, o mesmo sorteio por tile): -1 nenhum,
## senão tipo * 4 + variante, tipo Specials.ALTAR/SPRING/TRAP; variante: cor do altar (0 a 3) ou tipo da armadilha
## (0 veneno, 1 pegajosa, 2 explosiva); a fonte vem sempre com variante 0. Mesmas regras de tile do baú com cadeado:
## chão com os 8 vizinhos de chão, sem árvore, a mais de min_dist_tiles do início. O cadeado ocupa `seed+909` em
## [0,0008; 0,0011) e não entra aqui.
static func special_at(tx: int, ty: int) -> int:
	if tx * tx + ty * ty <= Specials.min_dist_tiles * Specials.min_dist_tiles:
		return -1
	var hs := PmdHash.unit(tx, ty, SEED + 909)
	if hs >= Specials.trap_hi or (hs >= 0.0008 and hs < 0.0011):
		return -1
	if not _open_floor(tx, ty):
		return -1
	var kind := PmdHash.unit(tx, ty, SEED + 910)
	if hs < 0.0004:
		return Specials.ALTAR * 4 + int(kind * 4.0)
	if hs < 0.0008:
		return Specials.SPRING * 4
	return Specials.TRAP * 4 + int(kind * 3.0)


## Baús de um retângulo de tiles (padrão: o mapa antigo sem a borda). Cada item é Vector3i(tx, ty, tipo).
static func chest_spots(chest_mul: float, area := Rect2i(-REF_HALF_X + 1, -REF_HALF_Y + 1, REF_HALF_X * 2 - 1, REF_HALF_Y * 2 - 1)) -> Array[Vector3i]:
	Specials.ensure()
	var out: Array[Vector3i] = []
	for ty in range(area.position.y, area.end.y):
		for tx in range(area.position.x, area.end.x):
			var k := chest_at(tx, ty, chest_mul)
			if k >= 0:
				out.append(Vector3i(tx, ty, k))
	return out


## Altares, fontes e armadilhas de um retângulo de tiles (padrão: o mapa antigo sem a borda).
## Cada item é Vector3i(tx, ty, tipo * 4 + variante).
static func special_spots(area := Rect2i(-REF_HALF_X + 1, -REF_HALF_Y + 1, REF_HALF_X * 2 - 1, REF_HALF_Y * 2 - 1)) -> Array[Vector3i]:
	Specials.ensure()
	var out: Array[Vector3i] = []
	for ty in range(area.position.y, area.end.y):
		for tx in range(area.position.x, area.end.x):
			var k := special_at(tx, ty)
			if k >= 0:
				out.append(Vector3i(tx, ty, k))
	return out


## Chão sem árvore com os 8 vizinhos de chão.
static func _open_floor(tx: int, ty: int) -> bool:
	if terrain(tx, ty) != FLOOR or is_tree(tx, ty):
		return false
	for b in range(-1, 2):
		for a in range(-1, 2):
			if terrain(tx + a, ty + b) != FLOOR:
				return false
	return true


## Calcula o pedaço (cx, cy) na vaga `s`: o tipo dos 18 × 18 tiles (o pedaço e 1 tile em volta) e as árvores dos 16 × 16.
static func _make(s: int, cx: int, cy: int) -> void:
	var t0 := Time.get_ticks_usec()
	var x0 := cx * CHUNK - 1
	var y0 := cy * CHUNK - 1
	for j in _RING:
		for i in _RING:
			_ring[j * _RING + i] = _raw_terrain(x0 + i, y0 + j)
	var base := s << 8
	for j in CHUNK:
		for i in CHUNK:
			var r := (j + 1) * _RING + i + 1
			var k := _ring[r]
			_kind[base + j * CHUNK + i] = k
			_tree[base + j * CHUNK + i] = 1 if k == FLOOR and _raw_tree(cx * CHUNK + i, cy * CHUNK + j, r) else 0
	_kx[s] = cx
	_ky[s] = cy
	chunks_made += 1
	gen_usec += Time.get_ticks_usec() - t0


## Tipo do tile pela regra do web (world.js terrainRaw, sem fenda): claro de 9 tiles; depois, lagos e muros por fbm
## com uma rampa de 8 tiles.
static func _raw_terrain(tx: int, ty: int) -> int:
	if halls:
		return VictoryLayout.tile(tx, ty)
	return SeafoamLayout.tile(tx, ty, base_terrain(tx, ty)) if foam else base_terrain(tx, ty)


## O sorteio do web, sem o SeafoamLayout e sem cache.
static func base_terrain(tx: int, ty: int) -> int:
	var d2 := tx * tx + ty * ty
	if d2 < 81:
		return FLOOR
	var ramp := 1.0 if d2 >= 289 else clampf((sqrt(float(d2)) - 9.0) / 8.0, 0.0, 1.0)
	if _fbm(float(tx) / 13.0, float(ty) / 13.0, SEED + 101) < 0.04 + 0.23 * ramp:
		return LIQUID
	if _fbm(float(tx) / 8.0, float(ty) / 8.0, SEED + 202) > 1.0 - 0.27 * ramp:
		return WALL
	return FLOOR


## Árvore no tile de chão (world.js placeProps: fora do claro de 7 tiles, com os 8 vizinhos de chão,
## H(seed+404) < 0,07 no bosque e 0,006 fora; os três números vêm do tema, `configure`). `r` = índice do tile em _ring.
## O fbm do bosque só é calculado quando o sorteio ainda pode dar árvore (h < tree_grove_hash); o resultado é o mesmo.
static func _raw_tree(tx: int, ty: int, r: int) -> bool:
	if tx * tx + ty * ty < 49:
		return false
	for b in range(-1, 2):
		for a in range(-1, 2):
			if _ring[r + b * _RING + a] != FLOOR:
				return false
	var h := PmdHash.unit(tx, ty, SEED + 404)
	if h >= tree_grove_hash:
		return false
	if h < tree_lone:
		return true
	return _fbm(float(tx) / 10.0, float(ty) / 10.0, SEED + 505) > tree_grove_fbm


## Ruído de duas oitavas (0..1) do terreno, para quem distribui coisas por tile.
static func fbm(x: float, y: float, s: int) -> float:
	return _fbm(x, y, s)


static func _fbm(x: float, y: float, s: int) -> float:
	return _noise(x, y, s) * 0.65 + _noise(x * 2.13 + 17.0, y * 2.13 - 9.0, s + 1) * 0.35


static func _noise(x: float, y: float, s: int) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var xf := x - float(xi)
	var yf := y - float(yi)
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := PmdHash.unit(xi, yi, s)
	var b := PmdHash.unit(xi + 1, yi, s)
	var c := PmdHash.unit(xi, yi + 1, s)
	var d := PmdHash.unit(xi + 1, yi + 1, s)
	return (a + (b - a) * u) * (1.0 - v) + (c + (d - c) * u) * v
