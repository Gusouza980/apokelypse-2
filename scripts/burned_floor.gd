class_name BurnedFloor
extends RefCounted

## O piso queimado do salão (plano docs/plans/2026-12-24-johto.md, J6): cada mancha de BurnedLayout.WEAK acumula carga com o peso do
## jogador e da horda em cima dela. Racha, afunda (brilha e bate por `warn_s`) e só então vira buraco. Quem é da horda e está em cima
## cai; o jogador que estiver em cima cai no porão (quem decide é o BurnedHunt, por `over_hole`). A carga alivia sozinha se ninguém
## pisa. Longe da vista, depois de `mend_s`, a cinza e as tábuas de cima tapam o buraco, já rachado.

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const PHASES := 6 ## a horda é contada a cada 6 passos

var charge := PackedFloat32Array() ## 0 a 1 por mancha
var hole_t := PackedFloat32Array()
var warn_t := PackedFloat32Array()
var opened := 0
var fallen := 0
var _c: Dictionary = {}
var _tick := 0
var _weight := PackedInt32Array()
var _tree: SceneTree


func setup(c: Dictionary, tree: SceneTree) -> void:
	_c = c
	_tree = tree
	charge.resize(BurnedLayout.WEAK.size())
	hole_t.resize(charge.size())
	warn_t.resize(charge.size())
	_weight.resize(charge.size())


## Um passo. `flies`: o jogador não pesa. `hold`: chefe por perto, nada cede.
func tick(delta: float, player: Node2D, horde: HordeSystem, flies: bool, hold: bool) -> void:
	_tick += 1
	var p := player.global_position
	if horde != null and _tick % PHASES == 0:
		_count(horde)
	var under := BurnedLayout.weak_at(BurnedLayout.tile_of(p))
	for k in charge.size():
		var mid := BurnedLayout.weak_mid(k)
		var s := int(BurnedLayout.stage[k])
		if s == 3:
			hole_t[k] += delta
			if hole_t[k] >= float(_c["mend_s"]) and p.distance_squared_to(mid) > pow(float(_c["mend_far"]), 2.0):
				charge[k] = float(_c["crack"]) + 0.02
				set_stage(k, 1)
			continue
		if hold:
			continue
		var gain := 0.0
		if under == k and not flies:
			gain += 1.0 / float(_c["player_s"])
		gain += minf(1.0, float(_weight[k]) / float(_c["horde_n"])) / float(_c["horde_s"])
		if gain <= 0.0:
			charge[k] = maxf(float(_c["crack"]) if s > 0 else 0.0, charge[k] - delta / float(_c["ease_s"]))
			if s == 2 and charge[k] < float(_c["sag"]) - 0.12:
				set_stage(k, 1)
			continue
		charge[k] = minf(1.0, charge[k] + gain * delta)
		if s == 0 and charge[k] >= float(_c["crack"]):
			set_stage(k, 1)
		elif s == 1 and charge[k] >= float(_c["sag"]):
			set_stage(k, 2)
			warn_t[k] = float(_c["warn_s"])
		elif s == 2:
			warn_t[k] -= delta
			if charge[k] >= 1.0 and warn_t[k] <= 0.0:
				open(k, horde)


func _count(horde: HordeSystem) -> void:
	_weight.fill(0)
	for i in horde.count:
		if (horde.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE)) != 0:
			continue
		var q := horde.pos[i]
		if absf(q.x) > 1300.0 or absf(q.y) > 1000.0:
			continue
		var k := BurnedLayout.weak_at(Vector2i(floori(q.x / 32.0), floori(q.y / 32.0)))
		if k >= 0:
			_weight[k] += 1


func set_stage(k: int, s: int) -> void:
	var was := int(BurnedLayout.stage[k])
	BurnedLayout.stage[k] = s
	var mid := BurnedLayout.weak_mid(k)
	var r := BurnedLayout.WEAK[k]
	if s == 3 or was == 3:
		_tree.call_group("clearing_map", "retile", r)
	else:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				_tree.call_group("clearing_map", "mark_burned", Vector2i(x, y))
	if s == 1 and was == 0:
		Sfx.at(Sfx.TEMPLE_CREAK, mid)
	elif s == 2:
		Sfx.at(Sfx.BREAK, mid)
	if s > was:
		Parts.burst(_tree, Parts.DEBRIS, mid, 5 + s * 5, 110.0 + 40.0 * s, -PI * 0.5, 2.4, Color("6b7682"), 4.0, 0.5, mid.y + 20.0)


## Abre o buraco: a horda em cima cai.
func open(k: int, horde: HordeSystem) -> void:
	opened += 1
	hole_t[k] = 0.0
	charge[k] = 1.0
	set_stage(k, 3)
	var mid := BurnedLayout.weak_mid(k)
	Sfx.at(Sfx.LAND, mid)
	Cam.kick_in(_tree, 4.0)
	for q in 5:
		Parts.burst(_tree, Parts.DUST, mid + Vector2(q - 2, (q % 2) - 0.5) * 30.0, 5, 170.0, -PI * 0.5, 2.6, Color("848a90"), 10.0, 0.8)
	if horde == null:
		return
	for i in range(horde.count - 1, -1, -1):
		if (horde.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE)) == 0 \
				and BurnedLayout.weak_at(BurnedLayout.tile_of(horde.pos[i])) == k:
			fallen += 1
			horde.hurt(i, horde.hp[i] + horde.shield[i] * 4.0 + 1.0, "Queda")


## O pé `p` está mesmo dentro do buraco (não só na beira)?
static func over_hole(p: Vector2) -> bool:
	var t := BurnedLayout.tile_of(p)
	if BurnedLayout.tile(t.x, t.y) != BurnedLayout.Gen.LIQUID:
		return false
	for d: Vector2 in [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)]:
		var q := BurnedLayout.tile_of(p + d)
		if BurnedLayout.tile(q.x, q.y) != BurnedLayout.Gen.LIQUID:
			return false
	return true
