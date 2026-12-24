class_name SilverField
extends RefCounted

## As pegadas do jogador e a placa que elas soltam (Monte Prateado, J15). Andar na neve deixa rastro; quando ele se fecha sobre si, a
## placa de dentro racha por `crack_s` e desce: a rocha fica à mostra (SilverSnow) e quem o criou decide o que ela arrasta. Na rocha
## não há pegada, então ali não se fecha outra até a neve voltar. Serve à subida (SilverClimb) e à arena do Red.

const STEP := 15.0 ## px entre duas pegadas
const MAX := 110
const NEAR := 27.0 ## px entre as duas pontas para o rastro fechar
const RUN_MIN := 250.0
const AREA_MIN := 8500.0
const BRIDGE := 52.0 ## px de rocha que o rastro atravessa sem se perder

var snow := SilverSnow.new()
var pts := PackedVector2Array()
var born := PackedFloat32Array()
var now := 0.0
var life := 8.0
var crack_s := 0.35
var bare_s := 13.0
## Placa em curso: polígono, segundos até soltar (negativo: já desceu, e o desenho a acompanha).
var slab := PackedVector2Array()
var slab_t := -9.0
var goal := -1 ## pegada que fecharia o rastro agora (−1: nenhuma por perto)
var closed_n := 0
var wiped_n := 0


func setup(c: Dictionary) -> void:
	life = float(c["life_s"])
	crack_s = float(c["crack_s"])
	bare_s = float(c["bare_s"])


## Um passo. Devolve true no instante em que a placa se solta (o polígono está em `slab`).
func tick(delta: float, p: Vector2) -> bool:
	now += delta
	snow.follow(p)
	snow.tick()
	var out := false
	if slab_t > -1.0:
		var was := slab_t
		slab_t -= delta
		if was > 0.0 and slab_t <= 0.0:
			snow.open(slab, bare_s)
			out = true
	while not pts.is_empty() and now - born[0] > life:
		pts.remove_at(0)
		born.remove_at(0)
	if snow.bare(p):
		if not pts.is_empty() and pts[-1].distance_squared_to(p) > BRIDGE * BRIDGE:
			wipe()
		return out
	if not pts.is_empty():
		var d := pts[-1].distance_to(p)
		if d < STEP:
			return out
		if d > BRIDGE * 1.6: # teleporte ou empurrão: outro rastro
			wipe()
	pts.append(p)
	born.append(now)
	if pts.size() > MAX:
		pts.remove_at(0)
		born.remove_at(0)
	if slab_t <= 0.0:
		_try_close(p)
	return out


func wipe() -> void:
	if pts.size() > 4:
		wiped_n += 1
	pts.clear()
	born.clear()
	goal = -1


## Procura, da pegada mais nova para a mais velha, a que fecha o rastro; guarda a mais perto como alvo.
func _try_close(p: Vector2) -> void:
	goal = -1
	var run := 0.0
	var best := 200.0 * 200.0
	for i in range(pts.size() - 2, -1, -1):
		run += pts[i].distance_to(pts[i + 1])
		if run < RUN_MIN:
			continue
		var d := pts[i].distance_squared_to(p)
		if d < NEAR * NEAR:
			var poly := pts.slice(i)
			if absf(area(poly)) >= AREA_MIN:
				slab = poly
				slab_t = crack_s
				closed_n += 1
				wipe()
				return
		if d < best:
			best = d
			goal = i


static func area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	var a := poly[-1]
	for b in poly:
		sum += a.x * b.y - b.x * a.y
		a = b
	return sum * 0.5


func in_slab(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, slab)


## Meio da placa.
func slab_mid() -> Vector2:
	var sum := Vector2.ZERO
	for q in slab:
		sum += q
	return sum / float(maxi(1, slab.size()))
