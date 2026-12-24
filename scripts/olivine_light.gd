class_name OlivineLight
extends RefCounted

## A luz do farol (plano 2026-12-24-johto, J9), sem nós: de onde sai, em que espelho bate e por onde sai. Serve ao salão
## (OlivineBeacon) e à arena da Jasmine (arena_olivine.gd). Regra: toda luz que bate num espelho sai pela seta dele, um nível mais
## forte. O nível 0 é o facho cru da lanterna; de 1 em diante é a luz concentrada dos espelhos. Um espelho já aceso apaga o caminho
## (não há volta infinita). Os trechos ficam em arrays reaproveitados: `trace` roda quando algo gira, não por inimigo.

const REACH := 26.0 ## distância do meio do espelho em que o facho entra nele
const TOP := 3 ## maior nível

## Espelhos: pé, rumo (0 a 7) e nível da luz que chega agora (-1: nenhuma).
var at := PackedVector2Array()
var dir := PackedInt32Array()
var level := PackedInt32Array()
## Trechos acesos: de, até, nível (0 cru), rumo, e o espelho em que o trecho acaba (-1: parede ou janela).
var from := PackedVector2Array()
var to := PackedVector2Array()
var power := PackedInt32Array()
var way := PackedInt32Array()
var into := PackedInt32Array()
var core := Vector2.ZERO ## meio da lanterna
var core_r := 60.0
## Onde a luz para: Callable(ponto) -> bool, só no traçado.
var open: Callable


func setup(mirrors: PackedVector2Array, facing: PackedInt32Array, is_open: Callable) -> void:
	at = mirrors
	dir = facing.duplicate()
	level.resize(at.size())
	level.fill(-1)
	open = is_open


func clear() -> void:
	from.clear()
	to.clear()
	power.clear()
	way.clear()
	into.clear()
	level.fill(-1)


## Acrescenta o caminho que sai da lanterna no rumo `d`.
func shine(d: int) -> void:
	_run(core + OlivineLayout.heading(d) * core_r, d, 0, -1)


## Acrescenta o caminho que sai do espelho `m` já aceso no nível `lv`.
func shine_from(m: int, lv: int) -> void:
	if level[m] >= 0:
		return
	level[m] = lv - 1
	_run(at[m], dir[m], lv, m)


## Só para o desenho: pontos do caminho que o espelho `m` daria virado para `d`, sem mexer no que está aceso.
func preview(m: int, d: int, out: PackedVector2Array) -> void:
	out.clear()
	out.append(at[m])
	var seen := 1 << m
	var p := at[m]
	var way_ := d
	var own := m
	for _k in at.size():
		var hit := _next(p, way_, own)
		if hit >= 0:
			out.append(at[hit])
			if (seen >> hit) & 1 == 1:
				return
			seen |= 1 << hit
			p = at[hit]
			own = hit
			way_ = dir[hit]
		else:
			out.append(_wall(p, way_, true))
			return


func _run(start: Vector2, d: int, lv: int, own: int) -> void:
	var p := start
	for _k in at.size() + 1:
		var hit := _next(p, d, own)
		from.append(p)
		way.append(d)
		power.append(mini(lv, TOP))
		into.append(hit)
		if hit < 0:
			to.append(_wall(p, d, own >= 0))
			return
		to.append(at[hit])
		if level[hit] >= 0:
			return
		level[hit] = lv
		p = at[hit]
		own = hit
		d = dir[hit]
		lv += 1


## Primeiro espelho no rumo `d`, ou -1. A lanterna, no meio, também barra a luz dos espelhos.
func _next(p: Vector2, d: int, own: int) -> int:
	var v := OlivineLayout.heading(d)
	var best := -1
	var least := INF
	for i in at.size():
		if i == own:
			continue
		var off := at[i] - p
		var s := off.dot(v)
		if s > 8.0 and s < least and absf(off.cross(v)) < REACH:
			least = s
			best = i
	if own >= 0:
		var off := core - p
		if off.dot(v) > 0.0 and off.dot(v) < least and absf(off.cross(v)) < core_r * 0.6:
			return -1
	return best


func _wall(p: Vector2, d: int, past_core: bool) -> Vector2:
	var v := OlivineLayout.heading(d)
	var q := p + v * 24.0
	for _k in 200:
		if not bool(open.call(q)) or (past_core and q.distance_squared_to(core) < core_r * core_r):
			return q
		q += v * 16.0
	return q


## Nível mais forte da luz concentrada em `p` (1 em diante), 0 no facho cru, -1 no escuro. `half`: meia largura dos dois tipos.
func lit(p: Vector2, half_raw: float, half_gold: float) -> int:
	var best := -1
	for k in from.size():
		if power[k] <= best:
			continue
		var a := from[k]
		var v := OlivineLayout.heading(way[k])
		var off := p - a
		var s := off.dot(v)
		if s < 0.0 or s > a.distance_to(to[k]):
			continue
		if absf(off.cross(v)) < (half_raw if power[k] == 0 else half_gold):
			best = power[k]
	return best
