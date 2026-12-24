class_name BlackthornStatues
extends RefCounted

## As estátuas de dragão do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12): cada uma bebe de uma bacia. Pisar na laje
## ao lado faz a estátua puxar o ar (`inhale` s) e cuspir, numa faixa reta, o que a bacia tem naquele momento. O jato é do jogador:
## fere a horda e os Pokémon da Clair, nunca ele. Depois ela descansa `rest` s. Serve ao salão e à arena.

const PLATE := Vector2(40, 28) ## meia laje (px), já com a folga do corpo

var at := PackedVector2Array() ## pé
var dir := PackedVector2Array()
var plate := PackedVector2Array()
var pool := PackedInt32Array()
var reach := PackedFloat32Array()
var cool := PackedFloat32Array() ## s de descanso que faltam
var t := PackedFloat32Array() ## s desde a pisada; −1 parada
var jet := PackedByteArray() ## elemento do jato em curso
var serial := PackedInt32Array() ## número do jato, para ninguém apanhar duas vezes do mesmo
var on := -1 ## laje debaixo do jogador
var spat := 0
var inhale := 0.35
var blow := 0.9
var rest := 7.0
var half := 38.0
var speed := 1100.0
var mouth := 34.0 ## px do pé até a boca, no rumo do jato


func setup(c: Dictionary) -> void:
	inhale = float(c["inhale_s"])
	blow = float(c["blow_s"])
	rest = float(c["rest_s"])
	half = float(c["half"])
	speed = float(c["speed"])


func add(foot: Vector2, d: Vector2, pool_: int, len_: float, plate_: Vector2) -> void:
	at.append(foot)
	dir.append(d)
	plate.append(foot + plate_)
	pool.append(pool_)
	reach.append(len_)
	cool.append(0.0)
	t.append(-1.0)
	jet.append(0)
	serial.append(0)


func ready(i: int) -> bool:
	return t[i] < 0.0 and cool[i] <= 0.0


## Devolve a estátua que o jogador acabou de acionar, ou −1.
func tick(delta: float, p: Vector2, pools: BlackthornPools) -> int:
	var hit := -1
	on = -1
	for i in at.size():
		cool[i] = maxf(0.0, cool[i] - delta)
		if t[i] >= 0.0:
			t[i] += delta
			if t[i] >= inhale + blow + reach[i] / speed:
				t[i] = -1.0
				cool[i] = rest
		var off := ((p - plate[i]) / PLATE).abs()
		if off.x + off.y * 0.5 < 1.0 and off.y < 1.0:
			on = i
			if ready(i) and pools.live(pool[i]):
				hit = i
				t[i] = 0.0
				jet[i] = pools.el[pool[i]]
				spat += 1
				serial[i] = spat
	return hit


## Trecho da faixa coberto agora: px do começo e do fim a partir da boca; x ≥ y: nada.
func span(i: int) -> Vector2:
	if t[i] < inhale:
		return Vector2.ZERO
	var u := t[i] - inhale
	return Vector2(maxf(0.0, (u - blow) * speed), minf(reach[i], u * speed))


## `p` (com folga `room`) está dentro do jato `i` agora?
func covers(i: int, p: Vector2, room: float) -> bool:
	var s := span(i)
	if s.x >= s.y:
		return false
	var off := p - at[i] - dir[i] * mouth
	var along := off.dot(dir[i])
	return along > s.x - room and along < s.y + room and absf(off.cross(dir[i])) < half + room


func quiet() -> void:
	on = -1
	for i in at.size():
		t[i] = -1.0
