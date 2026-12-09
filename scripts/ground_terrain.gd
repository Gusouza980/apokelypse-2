extends RefCounted

## Terreno dos golpes de Terra (plano 2026-12-05-golpes-terra, T2; web: combat-ground.js terrain/tickTerrain):
## círculos parados no chão que, a cada tique, prendem (Ancorado) e, conforme o golpe, ferem e atrasam quem está
## dentro. Em arrays de capacidade fixa; no máximo `terrain_cap` por lado (jogador ou companheiros) e, à parte,
## `stake_cap` estacas; o mais velho some. Quem chama de fora é o Combat (`Combat.terrain`).

const CAP := 48 ## 2 lados × (6 terrenos + 12 estacas) e folga
const TerrainFx := preload("res://scripts/terrain_fx.gd") ## desenho (T5): lê estes arrays, não muda nada
const MAIN := 0
const STAKE := 1
## Aspecto, só para o desenho.
const MUD := 0
const ROCK := 1
const SAND := 2

var count := 0
var pos := PackedVector2Array()
var radius := PackedFloat32Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var wait := PackedFloat32Array() ## até o próximo tique
var every := PackedFloat32Array()
var root := PackedInt32Array()
var slow := PackedFloat32Array()
var dmg := PackedFloat32Array() ## 0 = só prende
var prof := PackedInt32Array()
var ally := PackedByteArray()
var kit := PackedInt32Array()
var group := PackedByteArray()
var look := PackedByteArray()
var serial := PackedInt32Array() ## ordem de criação (o mais velho sai primeiro)
var collapse := PackedFloat32Array() ## ×dano do desabamento ao acabar (0 = não desaba)
var host: Array[Node2D] = [] ## quem o terreno segue (null = parado)
var names: Array[String] = []
var _next := 0
var _foes := PackedInt32Array()


func _init() -> void:
	pos.resize(CAP)
	radius.resize(CAP)
	age.resize(CAP)
	life.resize(CAP)
	wait.resize(CAP)
	every.resize(CAP)
	root.resize(CAP)
	slow.resize(CAP)
	dmg.resize(CAP)
	prof.resize(CAP)
	ally.resize(CAP)
	kit.resize(CAP)
	group.resize(CAP)
	look.resize(CAP)
	serial.resize(CAP)
	collapse.resize(CAP)
	host.resize(CAP)
	names.resize(CAP)
	_foes.resize(Combat.MAX_REFS)


func reset() -> void:
	count = 0


## Novo terreno em `at`; o lado (jogador ou companheiros) é o de quem está lançando agora (Combat.by_ally).
## `first` = espera até o primeiro tique (< 0 = a padrão). Devolve o índice, ou -1 sem vaga.
func add(at: Vector2, r: float, life_: float, root_: int, slow_: float, dmg_: float, prof_: int, nome: String,
		look_ := MUD, first := -1.0, group_ := MAIN, every_ := -1.0, collapse_ := 0.0, host_: Node2D = null) -> int:
	var side := 1 if Combat.by_ally else 0
	var cap := int(Balance.ground["stake_cap" if group_ == STAKE else "terrain_cap"])
	var live := 0
	var oldest := -1
	for k in count:
		if ally[k] == side and group[k] == group_:
			live += 1
			if oldest < 0 or serial[k] < serial[oldest]:
				oldest = k
	if live >= cap:
		_remove(oldest)
	if count >= CAP:
		return -1
	var i := count
	count += 1
	pos[i] = at
	radius[i] = r
	age[i] = 0.0
	life[i] = life_
	wait[i] = first if first >= 0.0 else float(Balance.ground["terrain_first"])
	every[i] = every_ if every_ > 0.0 else float(Balance.ground["terrain_every"])
	root[i] = root_
	slow[i] = slow_
	dmg[i] = dmg_
	prof[i] = prof_
	ally[i] = side
	kit[i] = Combat.ally_kit
	group[i] = group_
	look[i] = look_
	names[i] = nome
	collapse[i] = collapse_
	host[i] = host_
	serial[i] = _next
	_next += 1
	TerrainFx.ensure(Engine.get_main_loop() as SceneTree)
	return i


func tick(delta: float) -> void:
	if count == 0:
		return
	var was_ally := Combat.by_ally
	var was_kit := Combat.ally_kit
	var i := count - 1
	while i >= 0:
		age[i] += delta
		if host[i] != null and is_instance_valid(host[i]):
			pos[i] = host[i].global_position
		if age[i] >= life[i]:
			if collapse[i] > 0.0:
				_collapse(i)
				TerrainFx.collapse_fx(Engine.get_main_loop() as SceneTree, pos[i], radius[i])
			_remove(i)
		else:
			wait[i] -= delta
			if wait[i] <= 0.0:
				wait[i] = every[i]
				_pulse(i)
		i -= 1
	Combat.by_ally = was_ally
	Combat.ally_kit = was_kit


func _pulse(i: int) -> void:
	Combat.by_ally = ally[i] == 1
	Combat.ally_kit = kit[i]
	var at := pos[i]
	var r := radius[i]
	var n := Combat.each_in_circle(at, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if at.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		if dmg[i] > 0.0:
			Combat.strike(ref, dmg[i], names[i], prof[i], false, root[i])
		elif root[i] > 0:
			Combat.anchor(ref, root[i])
		if slow[i] > 0.0 and Combat.is_alive(ref):
			Combat.slow(ref, minf(Balance.slow_hit_cap, slow[i]), float(Balance.ground["terrain_slow_dur"]))


## Zona de Areia evoluída: ao acabar, desaba com ×collapse do dano numa vez (combat-ground.js terrainEnd).
func _collapse(i: int) -> void:
	Combat.by_ally = ally[i] == 1
	Combat.ally_kit = kit[i]
	var at := pos[i]
	var r := radius[i]
	var n := Combat.each_in_circle(at, r, _foes)
	for k in n:
		var ref := _foes[k]
		var rr := r + Combat.radius(ref)
		if at.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, dmg[i] * collapse[i], names[i], prof[i])


func _remove(i: int) -> void:
	var last := count - 1
	if i != last:
		pos[i] = pos[last]
		radius[i] = radius[last]
		age[i] = age[last]
		life[i] = life[last]
		wait[i] = wait[last]
		every[i] = every[last]
		root[i] = root[last]
		slow[i] = slow[last]
		dmg[i] = dmg[last]
		prof[i] = prof[last]
		ally[i] = ally[last]
		kit[i] = kit[last]
		group[i] = group[last]
		look[i] = look[last]
		names[i] = names[last]
		collapse[i] = collapse[last]
		host[i] = host[last]
		serial[i] = serial[last]
	count = last
	host[last] = null
