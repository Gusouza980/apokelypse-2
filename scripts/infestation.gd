extends RefCounted

## Infestação (golpes de Inseto; plano golpes-inseto, T1; web: js/entities/enemy.js applyInfest/infestSpread):
## um acerto liga o alvo a vizinhos num grupo, e o dano que um leva, os outros levam em parte. Vale para a
## horda em lote e para os nós (chefes), pela referência do Combat. Vive em `Combat.infest`.
## Todos os membros de um grupo são renovados juntos, então o tempo é do grupo; o alvo só guarda o número do
## grupo (HordeSystem.infest e wild_enemy.infest; 0 = fora). Sem sorteio: os grupos saem das posições.

const SLOTS := 12 ## vagas por grupo (teto do web)
## Cada grupo tem ao menos um alvo, então nunca há mais grupos que alvos. O índice 0 fica sem uso.
const GROUPS := Combat.MAX_REFS + 1
const NAME := "Infestação"
## Desenho (T4): enxame nos infestados e fio do dano repartido. Só desenho; não muda a regra.
const BugFx := preload("res://scripts/bug_fx.gd")
const COLOR := Color(0.776, 0.91, 0.416)

var _member := PackedInt32Array() ## GROUPS × SLOTS referências
var _size := PackedInt32Array()
var _want := PackedInt32Array() ## quantos o grupo comporta
var _left := PackedFloat64Array()
var _live := PackedInt32Array() ## grupos em uso, para o relógio
var _live_at := PackedInt32Array()
var _live_n := 0
var _free := PackedInt32Array()
var _free_n := 0
var _near := PackedInt32Array()
var _pick := PackedInt32Array()
var _pick_d := PackedFloat32Array()
var _echo := PackedInt32Array()
var _sharing := false


func _init() -> void:
	_member.resize(GROUPS * SLOTS)
	_size.resize(GROUPS)
	_want.resize(GROUPS)
	_left.resize(GROUPS)
	_live.resize(GROUPS)
	_live_at.resize(GROUPS)
	_free.resize(GROUPS)
	_near.resize(Combat.MAX_REFS)
	_pick.resize(SLOTS)
	_pick_d.resize(SLOTS)
	_echo.resize(SLOTS)
	reset()


## Começo de partida: nenhum grupo.
func reset() -> void:
	_size.fill(0)
	_live_n = 0
	_free_n = GROUPS - 1
	for k in _free_n:
		_free[k] = GROUPS - 1 - k
	_sharing = false


func tick(delta: float) -> void:
	for k in range(_live_n - 1, -1, -1):
		var g := _live[k]
		_left[g] -= delta
		if _left[g] <= 0.0:
			for m in _size[g]:
				_mark(_member[g * SLOTS + m], 0)
			_size[g] = 0
			_close(g)


func group_count() -> int:
	return _live_n


## Grupo vivo número `k` (0 .. group_count() − 1), para quem percorre os grupos (desenho do enxame).
func live_group(k: int) -> int:
	return _live[k]


## Referência do membro `k` (0 .. size_of(g) − 1) do grupo `g`.
func member(g: int, k: int) -> int:
	return _member[g * SLOTS + k]


## Quantos estão no grupo (0 = grupo livre).
func size_of(g: int) -> int:
	return _size[g] if g > 0 else 0


func time_left(g: int) -> float:
	return _left[g] if size_of(g) > 0 else 0.0


## Grupo do alvo, ou 0.
func group_of(ref: int) -> int:
	if ref >= 0:
		var h := Combat.horde()
		var i := h.index_of(ref) if h else -1
		return h.infest[i] if i >= 0 else 0
	var node := Combat.node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("infest")
	return int(v) if v != null else 0


## applyInfest: liga o alvo a até `slots` inimigos (ele incluído). Quem ainda não tem grupo entra num grupo
## vizinho com vaga ou abre um; o grupo se completa com os soltos mais próximos, e o tempo de todos recomeça.
func apply(ref: int, slots: int) -> void:
	if not _can_join(ref):
		return
	slots = clampi(slots, 1, mini(SLOTS, Balance.infest_cap))
	var at := Combat.pos(ref)
	var g := group_of(ref)
	if g == 0:
		var r2 := Balance.infest_radius * Balance.infest_radius
		var n := Combat.each_in_circle(at, Balance.infest_radius, _near)
		for k in n:
			var other := _near[k]
			var og := group_of(other)
			if other == ref or og == 0 or _size[og] >= _want[og] or at.distance_squared_to(Combat.pos(other)) > r2:
				continue
			g = og
			break
		if g == 0:
			g = _open()
			if g == 0:
				return
		_add(g, ref)
	_want[g] = maxi(_want[g], slots)
	_left[g] = Balance.infest_time * Mastery.infest_time # maestria de Inseto: dura mais
	if _size[g] < _want[g]:
		_fill(g, at)


## Tira o alvo do grupo `g` (morreu ou saiu da cena). Quem chama zera a marca dele.
func leave(ref: int, g: int) -> void:
	if g <= 0:
		return
	var base := g * SLOTS
	var n := _size[g]
	for k in n:
		if _member[base + k] != ref:
			continue
		_member[base + k] = _member[base + n - 1]
		_size[g] = n - 1
		if n == 1:
			_close(g)
		return


## infestSpread: os outros do grupo levam a fração do dano que `from` realmente perdeu. As cópias não voltam a
## se repartir, não passam por defesa nem estados e não empurram. `at`: onde `from` está (só para o desenho do fio:
## quem acabou de morrer já não tem posição pela referência).
func share(g: int, from: int, taken: float, at := Vector2.INF) -> void:
	if _sharing or g <= 0:
		return
	var amount := roundi(taken * Combat.infest_spread())
	if amount <= 0:
		return
	# Cópia: uma morte pela cópia mexe no grupo enquanto se reparte.
	var n := 0
	for k in _size[g]:
		var m := _member[g * SLOTS + k]
		if m != from:
			_echo[n] = m
			n += 1
	if n == 0:
		return
	_sharing = true
	var h := Combat.horde()
	for k in n:
		var m := _echo[k]
		if at.is_finite():
			BugFx.link(at, Combat.pos(m))
		if m >= 0:
			var i := h.index_of(m) if h and not h.stashed else -1
			if i >= 0:
				h.hurt(i, float(amount), NAME, true)
		else:
			var node := Combat.node_of(m)
			if node != null and float(node.get("hp")) > 0.0:
				node.call("hurt", float(amount), NAME, true)
	_sharing = false


## Completa o grupo com os soltos mais próximos de `at` (inserção ordenada nas vagas que faltam).
func _fill(g: int, at: Vector2) -> void:
	var room := _want[g] - _size[g]
	var r2 := Balance.infest_radius * Balance.infest_radius
	var found := 0
	var n := Combat.each_in_circle(at, Balance.infest_radius, _near)
	for k in n:
		var other := _near[k]
		if group_of(other) != 0:
			continue
		var d := at.distance_squared_to(Combat.pos(other))
		if d > r2 or (found == room and d >= _pick_d[found - 1]) or not _can_join(other):
			continue
		var j := mini(found, room - 1)
		while j > 0 and _pick_d[j - 1] > d:
			_pick[j] = _pick[j - 1]
			_pick_d[j] = _pick_d[j - 1]
			j -= 1
		_pick[j] = other
		_pick_d[j] = d
		found = mini(found + 1, room)
	for k in found:
		_add(g, _pick[k])


func _can_join(ref: int) -> bool:
	if ref >= 0:
		return Combat.is_alive(ref)
	var node := Combat.node_of(ref)
	return node != null and node.get("infest") != null and float(node.get("hp")) > 0.0


func _add(g: int, ref: int) -> void:
	_member[g * SLOTS + _size[g]] = ref
	_size[g] += 1
	_mark(ref, g)


func _mark(ref: int, g: int) -> void:
	if ref >= 0:
		var h := Combat.horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.infest[i] = g
		return
	var node := Combat.node_of(ref)
	if node != null:
		node.set("infest", g)


func _open() -> int:
	if _free_n == 0:
		return 0
	_free_n -= 1
	BugFx.ensure(Engine.get_main_loop() as SceneTree)
	var g := _free[_free_n]
	_size[g] = 0
	_want[g] = 0
	_live_at[g] = _live_n
	_live[_live_n] = g
	_live_n += 1
	return g


func _close(g: int) -> void:
	var k := _live_at[g]
	_live_n -= 1
	var moved := _live[_live_n]
	_live[k] = moved
	_live_at[moved] = k
	_free[_free_n] = g
	_free_n += 1
