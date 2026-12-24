class_name BlackthornPools
extends RefCounted

## O relógio das bacias do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12). Cada bacia tem lava ou água por `dwell` s;
## no aviso (`warn` s) ela ainda vale, mas já ferve ou racha; na troca (`flip` s) vira casca de pedra, firme e sem perigo, e só então
## enche com o outro elemento. O choque da troca é um instante só, no começo da casca. Serve ao salão e à arena da Clair.
## Forma e movimento dizem o elemento, nunca só a cor: lava em placas que pulsam, água em cristas que correm, casca em escamas paradas.

enum { LAVA, WATER }
enum { HOLD, WARN, FLIP }
## Bits que `tick` devolve, 8 bacias por tipo: começou o aviso, deu o choque, encheu de novo.
const WARNED := 0
const SHOCKED := 8
const FILLED := 16

var count := 0
var el := PackedByteArray()
var phase := PackedByteArray()
var left := PackedFloat32Array() ## s que faltam na fase
var dwell := 12.0
var warn := 3.0
var flip := 1.4
var stop := false ## relógio parado (checks, duelo)
var swaps := 0
var state := PackedVector4Array() ## para os shaders: elemento, aviso 0..1, troca 0..1, 0


func setup(start: Array[int], c: Dictionary) -> void:
	count = start.size()
	dwell = float(c["dwell_s"])
	warn = float(c["warn_s"])
	flip = float(c["flip_s"])
	el.resize(count)
	phase.resize(count)
	left.resize(count)
	state.resize(count)
	for i in count:
		el[i] = start[i]
		phase[i] = HOLD
		left[i] = float(c.get("first_s", dwell))
	publish()


func tick(delta: float) -> int:
	if stop:
		return 0
	var out := 0
	for i in count:
		left[i] -= delta
		if left[i] > 0.0:
			continue
		match phase[i]:
			HOLD:
				phase[i] = WARN
				left[i] += warn
				out |= 1 << (WARNED + i)
			WARN:
				phase[i] = FLIP
				left[i] += flip
				el[i] = 1 - el[i]
				swaps += 1
				out |= 1 << (SHOCKED + i)
			FLIP:
				phase[i] = HOLD
				left[i] += dwell
				out |= 1 << (FILLED + i)
	return out


## A bacia `i` queima ou molha agora? (Na casca, não.)
func live(i: int) -> bool:
	return phase[i] != FLIP


func warning() -> bool:
	return phase.has(WARN)


## S até a próxima troca de `i` (0 se ela já está em casca).
func until(i: int) -> float:
	return left[i] + warn if phase[i] == HOLD else left[i] if phase[i] == WARN else 0.0


## Adianta tudo para o aviso.
func hurry() -> void:
	for i in count:
		if phase[i] == HOLD:
			left[i] = 0.0


## A troca passa a correr de bacia em bacia, na ordem `order`, com folga igual entre elas.
func spread(order: Array[int], dwell_: float) -> void:
	dwell = dwell_
	var gap := (dwell + warn + flip) / float(count)
	for k in order.size():
		var i := order[k]
		if phase[i] == HOLD:
			left[i] = gap * float(k + 1)


func publish() -> void:
	for i in count:
		state[i] = Vector4(el[i], 1.0 - left[i] / warn if phase[i] == WARN else 0.0, maxf(0.01, 1.0 - left[i] / flip) if phase[i] == FLIP else 0.0, 0.0)
