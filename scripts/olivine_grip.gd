class_name OlivineGrip
extends RefCounted

## O jogador e os espelhos do farol, sem botão novo: andar contra um espelho por um instante vira a seta dele para o lado do empurrão
## (oito rumos). Guarda o espelho perto, o rumo que ele tomaria e o caminho previsto da luz. Serve ao salão e à arena.

var near := -1 ## espelho perto (-1: nenhum)
var near_dir := 0 ## rumo que o empurrão daria
var push := 0.0 ## 0 a 1
var preview := PackedVector2Array()
var turns := 0 ## espelhos virados pelo jogador
var lift := Vector2.ZERO ## do pé do espelho ao meio da base

var _l: OlivineLight
var _push_s := 0.26
var _wait_s := 0.45
var _reach := 46.0
var _look := 150.0
var _cd := 0.0
var _seen := -1


func setup(light: OlivineLight, c: Dictionary, lift_: Vector2) -> void:
	_l = light
	lift = lift_
	_push_s = float(c["push_s"])
	_wait_s = float(c["wait_s"])
	_reach = float(c["reach"])
	_look = float(c["look"])


func drop() -> void:
	near = -1
	push = 0.0


func aiming() -> bool:
	return near >= 0 and near_dir != _l.dir[near]


## Rumo que a seta do espelho `m` toma para quem empurra a partir de `p`.
func aim_from(m: int, p: Vector2) -> int:
	return posmod(roundi((_l.at[m] + lift - p).angle() / (PI / 4.0)), 8)


## Devolve true no passo em que o jogador virou o espelho `near`; quem chama refaz a luz. `version` é a do traçado de agora.
func tick(delta: float, player: Node2D, version: int) -> bool:
	_cd = maxf(0.0, _cd - delta)
	var p := player.global_position
	var least := _look * _look
	var was := near
	var old := near_dir
	near = -1
	for m in _l.at.size():
		var d := p.distance_squared_to(_l.at[m] + lift)
		if d < least:
			least = d
			near = m
	if near < 0:
		push = 0.0
		return false
	near_dir = aim_from(near, p)
	if near != was or near_dir != old or version != _seen:
		_seen = version
		_l.preview(near, near_dir, preview)
	var axis: Vector2 = player.call("_axis")
	if near_dir == _l.dir[near] or _cd > 0.0 or least > _reach * _reach or axis.dot((_l.at[near] + lift - p).normalized()) < 0.6:
		push = maxf(0.0, push - delta * 4.0)
		return false
	push += delta / _push_s
	if push < 1.0:
		return false
	push = 0.0
	_cd = _wait_s
	_l.dir[near] = near_dir
	turns += 1
	return true
