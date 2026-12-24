class_name PropStream
extends Node

## Peças únicas do mapa aberto em volta do jogador (plano 2026-12-08-mapa-infinito): baús (ChestField) e altares,
## fontes e armadilhas (SpecialField). O mapa é infinito, então elas não são mais postas uma vez no começo da run:
## cada pedaço de 16 × 16 tiles a até `load_radius` pedaços do jogador (distância de Chebyshev) ganha as peças dos
## sorteios por tile do web (WorldGen.chest_at / special_at) e as perde ao passar de `load_radius` + UNLOAD_PAD.
## São nós (poucas dezenas por vez, seção 1.1 do CLAUDE.md), criados na entrada do pedaço e liberados na saída. O que
## o jogador já fez com uma peça (baú aberto, armadilha disparada, altar usado, fonte gasta) fica guardado por tile
## durante a run e volta quando o pedaço volta. Carrega no máximo LOAD_USEC µs por quadro, o pedaço mais perto
## primeiro; refresh_now() carrega tudo de uma vez (começo da run e checks).

const ChestScript := preload("res://scripts/chest.gd")
const AltarScript := preload("res://scripts/altar.gd")
const SpringScript := preload("res://scripts/spring.gd")
const TrapScript := preload("res://scripts/trap.gd")
const GROUP := "prop_stream"
## Raio mínimo em pedaços (±2048 px); com o Mapa do tesouro cresce até cobrir o alcance do radar.
const LOAD_RADIUS := 4
const UNLOAD_PAD := 2
const LOAD_USEC := 1000
const _OFF := 0x40000000
const GONE := -1.0

var chests_on := false
var chest_mul := 1.0
var specials_on := false
## Pedaços com peças: chave do pedaço → [nós criados nele, chave do tile de cada um].
var _loaded := {}
## Estado por tile do que mudou: GONE (aberto/disparado), 1.0 altar usado, carga da fonte (0..1).
var _state := {}
var _host: Node
var _player: Node2D
var _center := Vector2i(0x7FFFFFFF, 0)
var _pending: Array[Vector2i] = []
## Zona sem peças (arena de fenda ou de ginásio): baús, altares, fontes e armadilhas cujo tile cai nela não nascem. Quadrada:
## centro e meia-largura em px de mundo; `_hold_half` < 0 = sem zona.
var _hold_at := Vector2.ZERO
var _hold_half := -1.0


## O fluxo do mundo (cria na primeira vez, filho de `host`).
static func of(host: Node) -> PropStream:
	for child in host.get_children():
		if child is PropStream:
			return child
	var stream := PropStream.new()
	stream.name = "PropStream"
	stream._host = host
	Specials.ensure()
	host.add_child(stream)
	return stream


func _ready() -> void:
	add_to_group(GROUP)
	_host = get_parent()
	Specials.ensure()


func _process(_delta: float) -> void:
	_step(LOAD_USEC)


## Refaz tudo agora (chamado quando um tipo de peça é ligado: os pedaços já carregados ganham as peças novas).
func refresh_now() -> void:
	_unload_far(Vector2i.ZERO, -1)
	_center = Vector2i(0x7FFFFFFF, 0)
	_step(1 << 40)


## Raio de carga atual em pedaços.
func load_radius() -> int:
	var map_range := float(Upgrades.run_map_range) if Upgrades != null else 0.0
	return maxi(LOAD_RADIUS, ceili(map_range / float(WorldGen.CHUNK_PX)) + 1)


## Tira as peças da zona quadrada de meia-largura `half` em volta de `center` (a arena cobre o mapa de baixo) e impede que
## nasçam enquanto ela existir. O que já foi feito com cada peça fica guardado e volta com `release`.
func hold(center: Vector2, half: float) -> void:
	_hold_at = center
	_hold_half = half
	refresh_now()


## Fim da arena: as peças da zona voltam.
func release() -> void:
	_hold_half = -1.0
	refresh_now()


## O tile (tx, ty) cai na zona sem peças?
func _held(tx: int, ty: int) -> bool:
	return _hold_half >= 0.0 and absf(float(tx) * 32.0 + 16.0 - _hold_at.x) < _hold_half and absf(float(ty) * 32.0 + 16.0 - _hold_at.y) < _hold_half


## Quantos pedaços estão com peças (checks).
func loaded_count() -> int:
	return _loaded.size()


func _step(budget: int) -> void:
	if not chests_on and not specials_on:
		return
	var t0 := Time.get_ticks_usec()
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var at := _player.global_position if _player != null else Vector2.ZERO
	var c := WorldGen.chunk_of(at)
	var radius := load_radius()
	if c != _center:
		_center = c
		_unload_far(c, radius + UNLOAD_PAD)
		_pending.clear()
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var k := Vector2i(c.x + dx, c.y + dy)
				if not _loaded.has(_key(k.x, k.y)):
					_pending.append(k)
		_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return maxi(absi(a.x - c.x), absi(a.y - c.y)) < maxi(absi(b.x - c.x), absi(b.y - c.y)))
	while not _pending.is_empty():
		var k: Vector2i = _pending.pop_front()
		_load(k.x, k.y)
		if Time.get_ticks_usec() - t0 >= budget:
			break


func _load(cx: int, cy: int) -> void:
	var key := _key(cx, cy)
	if _loaded.has(key):
		return
	var nodes: Array = []
	var tiles := PackedInt64Array()
	_loaded[key] = [nodes, tiles]
	if _host == null:
		return
	var mode := SpecialField.mode
	for j in WorldGen.CHUNK:
		for i in WorldGen.CHUNK:
			var tx := cx * WorldGen.CHUNK + i
			var ty := cy * WorldGen.CHUNK + j
			var tile_key := _key(tx, ty)
			var st: float = _state.get(tile_key, 0.0)
			if st == GONE or _held(tx, ty) or (WorldGen.halls and VictoryLayout.in_gate(ty)) \
				or (WorldGen.tower and SproutArt.taken(tx, ty)) or (WorldGen.aerie and VioletArt.taken(tx, ty)) or (WorldGen.ruins and AlphArt.taken(tx, ty)) or (WorldGen.mall and GoldenrodArt.taken(tx, ty)) or (WorldGen.theater and EcruteakArt.taken(tx, ty)) \
				or (WorldGen.glasshouse and AzaleaArt.taken(tx, ty)) or (WorldGen.dojo and CianwoodArt.taken(tx, ty)) or (WorldGen.burned and BurnedArt.taken(tx, ty)) or (WorldGen.winterhouse and MahoganyArt.taken(tx, ty)) \
				or (WorldGen.beacon and OlivineArt.taken(tx, ty)) or (WorldGen.lake and RageArt.taken(tx, ty)) or (WorldGen.whirl and WhirlArt.taken(tx, ty)) \
				or (WorldGen.dragon_den and BlackthornArt.taken(tx, ty)) or (WorldGen.bell and BellArt.taken(tx, ty)) \
				or (WorldGen.mountain and SilverArt.taken(tx, ty)): # salas de duelo e peças da torre
				continue
			if chests_on:
				var kind := WorldGen.chest_at(tx, ty, chest_mul)
				if kind >= 0:
					var chest := Node2D.new()
					chest.set_script(ChestScript)
					_host.add_child(chest)
					chest.call("setup", kind, Vector2i(tx, ty))
					nodes.append(chest)
					tiles.append(tile_key)
					continue
			if specials_on and mode != 0:
				var code := WorldGen.special_at(tx, ty)
				if code < 0:
					continue
				var type := code / 4
				if mode == 2 and type != Specials.ALTAR:
					continue
				var piece := Node2D.new()
				piece.set_script(AltarScript if type == Specials.ALTAR else (SpringScript if type == Specials.SPRING else TrapScript))
				_host.add_child(piece)
				piece.call("setup", code % 4, Vector2i(tx, ty))
				if mode == 2 or (type == Specials.ALTAR and st > 0.0):
					piece.set("used", true)
				elif type == Specials.SPRING and _state.has(tile_key):
					piece.set("charge", st)
				nodes.append(piece)
				tiles.append(tile_key)


func _unload_far(c: Vector2i, keep: int) -> void:
	var drop: Array = []
	for key: int in _loaded:
		var cx := key / 0x80000000 - _OFF
		var cy := key % 0x80000000 - _OFF
		if maxi(absi(cx - c.x), absi(cy - c.y)) > keep:
			drop.append(key)
	for key: int in drop:
		var entry: Array = _loaded[key]
		var nodes: Array = entry[0]
		var tiles: PackedInt64Array = entry[1]
		for i in nodes.size():
			_remember(nodes[i], tiles[i])
		_loaded.erase(key)


## Guarda o que mudou na peça e a tira do mapa. A que já sumiu sozinha (baú aberto, armadilha disparada) não volta.
func _remember(node: Variant, key: int) -> void:
	if not is_instance_valid(node) or (node as Node).is_queued_for_deletion():
		_state[key] = GONE
		return
	if node.is_in_group("altar") and bool(node.get("used")):
		_state[key] = 1.0
	elif node.is_in_group("spring") and float(node.get("charge")) < 1.0:
		_state[key] = maxf(0.0, float(node.get("charge")))
	node.queue_free()


static func _key(x: int, y: int) -> int:
	return (x + _OFF) * 0x80000000 + (y + _OFF)
