class_name BellChime
extends Node

## Os sinos da Torre Sino (plano docs/plans/2026-12-24-johto.md, J13), comuns ao mapa (BellSong) e à arena (arena_bell.gd).
## Sem botão: quem anda contra um sino por `push_s` o toca. O toque solta uma onda que se vê (raio `reach`, `speed` px/s); cada sino
## pronto que ela alcança toca também, um passo mais forte, com a própria onda. Depois do toque o sino descansa `rest_s`. Um Grande
## Sino não se toca com o corpo: só acorda com a onda de um sino de passo `need` ou mais. Um sino em fogo sagrado (FIRE) começa um
## passo à frente. Quem usa registra com `add`, chama `tick` por passo de física, ouve `rang` e `dull` e lê as ondas (`w_*`) para
## aplicar o efeito: o que a onda desenha é onde ela age.

signal rang(i: int, step: int, by_fire: bool)
signal dull(i: int, step: int) ## o Grande Sino foi tocado sem força (step 0 = empurrado com o corpo)

enum { READY, SWING, REST, FIRE }
const SONG := preload("res://assets/audio/sfx/temple_bell_0.wav")
const HALF := 44.0 ## meia largura da peça
const SWING_S := 1.0
const NEAR := 250.0
const LADDER: Array[float] = [1.0, 1.125, 1.26, 1.5, 1.68, 2.0, 2.25, 2.52]
const VOICE: Array[float] = [0.80, 1.55, 1.18, 0.46] ## por tipo (BellLayout.GOLD...)

var foot := PackedVector2Array()
var kind := PackedInt32Array()
var need := PackedInt32Array()
var state := PackedByteArray()
var left := PackedFloat32Array() ## s que faltam no estado de agora
var push := PackedFloat32Array() ## 0 a 1
## Ondas no ar.
var w_at := PackedVector2Array()
var w_r := PackedFloat32Array()
var w_mark := PackedFloat32Array() ## até que raio quem lê já aplicou o efeito
var w_max := PackedFloat32Array()
var w_step := PackedInt32Array()
var w_kind := PackedInt32Array()
var w_from := PackedInt32Array()
var w_hit := PackedInt64Array() ## sinos (bits) já alcançados por ela
var near := -1 ## sino pronto perto do jogador: a prévia é a dele
var order := PackedInt32Array() ## prévia: em que passo cada sino tocaria, a partir de `near` (0 = não toca)
var reach := 390.0
var speed := 460.0
var great_r := 900.0
var rest_s := 14.0
var great_rest_s := 45.0
var rest_k := 1.0
var touch := 46.0 ## px até a peça em que dá para empurrar
var locked := false
## Checks.
var rings := 0
var best := 0 ## maior corrente

var _push_s := 0.22
var _voices: Array[AudioStreamPlayer] = []
var _v := 0
var _dirty := true
var _dull_cd := 0.0
var _when := PackedFloat32Array()


func setup(c: Dictionary) -> void:
	reach = float(c["reach"])
	speed = float(c["speed"])
	rest_s = float(c["rest_s"])
	_push_s = float(c["push_s"])
	great_r = float(c.get("great_r", great_r))
	great_rest_s = float(c.get("great_rest_s", great_rest_s))
	for i in 4:
		var v := AudioStreamPlayer.new()
		v.stream = SONG
		v.bus = &"Sfx"
		v.volume_db = -9.0
		add_child(v)
		_voices.append(v)


func add(at: Vector2, k: int, need_ := 0) -> void:
	foot.append(at)
	kind.append(k)
	need.append(need_)
	state.append(READY)
	left.append(0.0)
	push.append(0.0)
	order.append(0)
	_when.append(0.0)


func size() -> int:
	return foot.size()


func tick(delta: float, player: Node2D) -> void:
	_dull_cd = maxf(0.0, _dull_cd - delta)
	for i in state.size():
		if left[i] > 0.0:
			left[i] -= delta
			if left[i] <= 0.0:
				_next(i)
	_push_tick(delta, player)
	for w in range(w_at.size() - 1, -1, -1):
		if w_r[w] >= w_max[w]: # ficou um passo no raio cheio: quem lê já viu
			_drop(w)
			continue
		w_r[w] = minf(w_max[w], w_r[w] + speed * delta)
		if w_kind[w] == BellLayout.GREAT:
			continue # a onda do Grande Sino não toca outros
		for i in foot.size():
			if i == w_from[w] or (w_hit[w] >> i) & 1 != 0 or foot[i].distance_squared_to(w_at[w]) > w_r[w] * w_r[w]:
				continue
			w_hit[w] |= 1 << i
			_reached(i, w_step[w])


func _next(i: int) -> void:
	_dirty = true
	left[i] = 0.0
	if state[i] == SWING:
		state[i] = REST
		left[i] = (great_rest_s if need[i] > 0 else rest_s) * rest_k
	else: # descansou, ou o fogo apagou
		state[i] = READY


func can(i: int) -> bool:
	return state[i] == READY or state[i] == FIRE


func _reached(i: int, step: int) -> void:
	if not can(i):
		return
	if need[i] > 0 and step < need[i]:
		_muffle(i, step)
		return
	ring(i, step + 1)


func _muffle(i: int, step: int) -> void:
	if _dull_cd > 0.0:
		return
	_dull_cd = 2.5
	_sound(kind[i], 0, -16.0)
	dull.emit(i, step)


## Toca o sino `i` com a força `step` (1 = o primeiro da corrente).
func ring(i: int, step := 1) -> void:
	var fire := state[i] == FIRE
	if fire:
		step += 1
	state[i] = SWING
	left[i] = SWING_S
	push[i] = 0.0
	rings += 1
	best = maxi(best, step)
	_dirty = true
	var great := kind[i] == BellLayout.GREAT
	w_at.append(foot[i])
	w_r.append(8.0)
	w_mark.append(0.0)
	w_max.append(great_r if great else reach)
	w_step.append(step)
	w_kind.append(kind[i])
	w_from.append(i)
	w_hit.append(0)
	_sound(kind[i], step - 1, -3.0 if great else -9.0)
	rang.emit(i, step, fire)


## O fogo sagrado pousa num sino pronto por `secs`.
func ignite(i: int, secs: float) -> void:
	if state[i] == READY:
		state[i] = FIRE
		left[i] = secs
		_dirty = true


## Emudece um sino por `secs` (o fogo do Ho-Oh, na luta).
func mute(i: int, secs: float) -> void:
	state[i] = REST
	left[i] = maxf(left[i], secs)
	push[i] = 0.0
	_dirty = true


func quiet() -> void:
	for w in range(w_at.size() - 1, -1, -1):
		_drop(w)


func ready_all() -> void:
	for i in state.size():
		state[i] = READY
		left[i] = 0.0
		push[i] = 0.0
	_dirty = true


func _drop(w: int) -> void:
	w_at.remove_at(w)
	w_r.remove_at(w)
	w_mark.remove_at(w)
	w_max.remove_at(w)
	w_step.remove_at(w)
	w_kind.remove_at(w)
	w_from.remove_at(w)
	w_hit.remove_at(w)


func _push_tick(delta: float, player: Node2D) -> void:
	var at := -1
	var at_d := NEAR * NEAR
	var on := -1
	if player != null and not locked and not bool(player.get("down")):
		var p := player.global_position
		var axis: Vector2 = player.call("_axis")
		var walks := axis.length_squared() > 0.04
		if walks:
			axis = axis.normalized()
		for i in foot.size():
			var to := foot[i] - p
			if absf(to.x) > NEAR or absf(to.y) > NEAR:
				continue
			var d := to.length_squared()
			if d < at_d and can(i) and need[i] == 0:
				at_d = d
				at = i
			if not walks or not can(i):
				continue
			to.x = signf(to.x) * maxf(0.0, absf(to.x) - HALF * (1.6 if need[i] > 0 else 1.0)) # até a peça, e não até o meio dela
			to.y -= 6.0
			if to.length_squared() < touch * touch and axis.dot(to.normalized() if to.length_squared() > 1.0 else axis) > 0.55:
				on = i
	for i in push.size():
		if i != on and push[i] > 0.0:
			push[i] = maxf(0.0, push[i] - delta * 3.0)
	if on >= 0:
		push[on] += delta / _push_s
		if push[on] >= 1.0:
			push[on] = 0.0
			if need[on] > 0:
				_muffle(on, 0)
			else:
				ring(on)
	if at != near or _dirty:
		near = at
		_dirty = false
		_plan()


## A corrente que sairia de `near`: cada sino toca com a primeira onda que o alcança.
func _plan() -> void:
	order.fill(0)
	if near < 0:
		return
	_when.fill(-1.0)
	_when[near] = 0.0
	order[near] = 2 if state[near] == FIRE else 1
	var done := 0
	while true:
		var i := -1
		for k in foot.size(): # o próximo a tocar
			if order[k] > 0 and (done >> k) & 1 == 0 and (i < 0 or _when[k] < _when[i]):
				i = k
		if i < 0:
			return
		done |= 1 << i
		if need[i] > 0:
			continue
		for k in foot.size():
			var d := foot[k].distance_to(foot[i])
			if k == i or not can(k) or d > reach or (done >> k) & 1 != 0:
				continue
			if need[k] > 0 and order[i] < need[k]:
				continue
			var at := _when[i] + d / speed
			if order[k] == 0 or at < _when[k]:
				_when[k] = at
				order[k] = order[i] + (2 if state[k] == FIRE else 1)


func _sound(k: int, step: int, db: float) -> void:
	if not Sfx.on or _voices.is_empty():
		return
	var v := _voices[_v]
	_v = (_v + 1) % _voices.size()
	v.volume_db = db
	v.pitch_scale = VOICE[k] * (LADDER[mini(step, LADDER.size() - 1)] if k != BellLayout.GREAT else 1.0)
	v.play()
