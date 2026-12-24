class_name SeafoamTide
extends SiteEvent

## Marés das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.3; números em data/site_themes.json
## events.seafoam_tide; terreno em SeafoamLayout). Dura a run toda, fora do calendário comum:
## - três pedras represam os três canais: rio abaixo a água vira chão de gelo (passagem para o jogador E para a horda), a
##   corrente da galeria enfraquece e a arena do Articuno perde uma zona de gelo;
## - o gelo fino racha sob o jogador (3 estágios) e abre: ele cai na galeria de baixo, com prêmio e saída própria;
## - com chefe vivo ou chegando o gelo aguenta, e a saída da galeria espera a luta acabar.

const GROUP := "seafoam_tide"
const ChestScript := preload("res://scripts/chest.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Gen := preload("res://scripts/world_gen.gd")
const Cam := preload("res://scripts/camera_follow.gd")

var rocks: Array[SeafoamRock] = []
var cracks: Dictionary = {} ## tile -> estágio (1..stages−1)
var below := false
## Checks.
var falls := 0
var climbs := 0
var dams := 0

var _stages := 3
var _stage_s := 0.45
var _mark_guard := 14.0
var _exit_s := 1.4
var _exit_r := 60.0
var _dark := 0.6
var _light := 260.0
var _flow_k := 0.3
var _leave_s := 14.0
var _tile := Vector2i(1 << 20, 0)
var _tile_t := 0.0
var _safe := Vector2.ZERO ## último chão firme da superfície
var _exit_t := 0.0
var _moving := false
var _stopped := false
var _prize := false
var _deep_push := Vector2.ZERO
var _lift: SeafoamLift
var _glow: Glow
## O que o piso já sabe das pedras (SeafoamRock.gone, called, front).
var _gone := Vector3.ZERO
var _call := Vector3.ZERO
var _front := Vector3(-1, -1, -1)


## Claro de onde se cai na galeria (grupo site_light: Atmosphere).
class Glow:
	extends Node2D
	var light_r := 150.0
	var light_tone := 2.0


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		if not c.has(key):
			c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	var ice: Dictionary = c["thin"]
	_stages = int(ice["stages"])
	_stage_s = float(ice["stage_s"])
	_mark_guard = float(ice["boss_guard_s"])
	var g: Dictionary = c["gallery"]
	_exit_s = float(g["exit_s"])
	_exit_r = float(g["exit_r"])
	_dark = float(g["dark"])
	_light = float(g["light_r"])
	_flow_k = float(g["flow_per_dam"])
	_leave_s = float(g["leave_before_end_s"])
	_build.call_deferred(c["rock"])


func _build(c: Dictionary) -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null:
		return
	for i in SeafoamLayout.CANALS.size():
		var r := SeafoamRock.new()
		r.name = "SeafoamRock%d" % i
		host.add_child(r)
		r.setup(i, float(c["r"]), float(c["speed"]))
		rocks.append(r)
	_deep_push = MapFx.push[MapFx.tile_code[SeafoamLayout.G_DEEP]]
	SeafoamArt.cracks = cracks
	_lift = SeafoamLift.new()
	_lift.name = "SeafoamLift"
	host.add_child(_lift)
	_lift.global_position = SeafoamLayout.gallery_px(SeafoamLayout.EXIT)
	_lift.setup(_exit_r)
	_glow = Glow.new()
	_glow.add_to_group("site_light")
	host.add_child(_glow)
	_glow.global_position = SeafoamLayout.gallery_px(SeafoamLayout.LANDING)
	_below_ground(false)


func dam_count() -> int:
	return SeafoamLayout.dam_count()


func dammed(i: int) -> bool:
	return SeafoamLayout.dams[i] == 1


## O final começou (GymBattle): a escuridão da galeria e as marcas saem; a contagem das pedras fica.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	_set_dark(-1.0, 0.0)
	for r in rocks:
		r.queue_free()
	rocks.clear()
	if _lift != null:
		_lift.queue_free()
		_glow.queue_free()
		_lift = null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or _moving or _run == null or str(_run.get("state")) != "playing":
		return
	var player := _player()
	if player == null or bool(player.get("down")) or get_tree().get_first_node_in_group("rift_hold") != null:
		return
	var p := player.global_position
	if below:
		_gallery_tick(delta, player)
		return
	var wish := Vector2(player.get("velocity")).normalized()
	for r in rocks:
		if r.push(p, wish, delta):
			_dam(r)
	_ice_tick(delta, player)
	_tell_floor()


## O piso acompanha as pedras: rastro, setas do sulco e a frente do gelo. Só manda o que mudou.
func _tell_floor() -> void:
	var gone := Vector3.ZERO
	var near := Vector3.ZERO
	var front := Vector3.ZERO
	for i in rocks.size():
		gone[i] = floorf(rocks[i].gone * 0.5)
		near[i] = float(rocks[i].called)
		front[i] = rocks[i].front
	if gone != _gone or near != _call or front != _front:
		_gone = gone
		_call = near
		_front = front
		get_tree().call_group("clearing_map", "set_foam_rails", gone, near, front)


## Luzes da galeria só contam (e só gastam vaga) lá embaixo.
func _below_ground(on: bool) -> void:
	for n: Node2D in [_lift, _glow]:
		if n == null:
			continue
		n.visible = on
		if on and not n.is_in_group("site_light"):
			n.add_to_group("site_light")
		elif not on and n.is_in_group("site_light"):
			n.remove_from_group("site_light")


# ---------------------------------------------------------------- pedras

func _dam(r: SeafoamRock) -> void:
	SeafoamLayout.dams[r.canal] = 1
	dams += 1
	_retile(SeafoamLayout.CANALS[r.canal])
	MapFx.push[MapFx.tile_code[SeafoamLayout.G_DEEP]] = _deep_push * maxf(0.0, 1.0 - _flow_k * float(dam_count()))
	_announce("Canal represado! %d de %d. A água congelou rio abaixo" % [dam_count(), SeafoamLayout.CANALS.size()], 3.2, "shiny")
	Sfx.at(Sfx.LAND, r.global_position)
	Cam.kick_in(get_tree(), 2.0)
	Parts.burst(get_tree(), Parts.DUST, r.global_position, 10, 130.0, -PI * 0.5, TAU, Color(0.8, 0.95, 1.0, 0.8), 6.0, 0.7)


func _retile(area: Rect2i) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null:
		map.call("retile", area)


# ---------------------------------------------------------------- gelo fino

## Chefe vivo ou a menos de `boss_guard_s` de chegar: o gelo não cede e ninguém muda de andar.
func boss_near() -> bool:
	if Combat.boss_alive(&"milestone") or Combat.boss_alive(&"finale") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend"):
		return true
	var t := float(_run.get("time"))
	return float(_run.call("next_boss_at", t)) - t < _mark_guard


func _ice_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	var t := Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
	var kind := SeafoamLayout.ground(t.x, t.y)
	if kind != SeafoamLayout.G_THIN and kind != SeafoamLayout.G_HOLE:
		if Gen.terrain(t.x, t.y) == Gen.FLOOR:
			_safe = p
		_tile = t
		return
	if MapFx.is_airborne(int(player.get("species")), player.call("types_now") as Array) or boss_near():
		_tile = t
		_tile_t = 0.0
		return
	if kind == SeafoamLayout.G_HOLE:
		fall()
		return
	if t != _tile:
		_tile = t
		_tile_t = 0.0
		_crack(t)
	else:
		_tile_t += delta
		if _tile_t >= _stage_s:
			_tile_t = 0.0
			_crack(t)


func _crack(t: Vector2i) -> void:
	var n := int(cracks.get(t, 0)) + 1
	if n >= _stages:
		_open(t)
		return
	cracks[t] = n
	get_tree().call_group("clearing_map", "mark_foam", t)
	var at := Vector2(t) * 32.0 + Vector2(16, 16)
	Sfx.at(Sfx.BREAK, at)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 4 + n * 3, 90.0 + n * 40.0, -PI * 0.5, 2.4, Color(0.93, 1.0, 1.0), 4.0, 0.4, at.y + 12.0)


## O tile vira buraco, com os vizinhos já rachados. Quem está em cima cai no próximo tique.
func _open(t: Vector2i) -> void:
	for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var o := t + d
		if d == Vector2i.ZERO or (cracks.has(o) and SeafoamLayout.thin(o.x, o.y)):
			SeafoamLayout.holes[o] = true
			cracks.erase(o)
	_retile(Rect2i(t - Vector2i.ONE, Vector2i(3, 3)))
	var at := Vector2(t) * 32.0 + Vector2(16, 16)
	Sfx.at(Sfx.LAND, at)
	SeafoamSplash.at(get_tree(), at)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 12, 190.0, -PI * 0.5, 2.8, Color(0.93, 1.0, 1.0), 5.0, 0.6, at.y + 14.0)


# ---------------------------------------------------------------- galeria

func fall() -> void:
	falls += 1
	_moving = true
	var player := _player()
	if player != null:
		SeafoamSplash.at(get_tree(), player.global_position)
	_announce("O gelo cedeu!", 1.6, "boss")
	ScreenFade.play(get_tree(), 0.35, 0.3, 0.45, _arrive.bind(SeafoamLayout.gallery_px(SeafoamLayout.LANDING), true))


func climb() -> void:
	climbs += 1
	_moving = true
	if below and _exit_t >= _exit_s:
		SeafoamSplash.at(get_tree(), SeafoamLayout.gallery_px(SeafoamLayout.EXIT))
	ScreenFade.play(get_tree(), 0.35, 0.3, 0.45, _arrive.bind(_safe, false))


func _arrive(at: Vector2, down: bool) -> void:
	_moving = false
	var player := _player()
	if player == null:
		return
	below = down
	_exit_t = 0.0
	_below_ground(down)
	_lift.show_progress(0.0)
	player.global_position = at
	player.set("velocity", Vector2.ZERO)
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null:
		map.call("warp_to", at)
	PropStream.of(get_tree().get_first_node_in_group("world")).refresh_now()
	_set_dark(_dark if down else -1.0, _light if down else 0.0)
	if down and not _prize:
		_prize = true
		var chest := Node2D.new()
		chest.set_script(ChestScript)
		get_tree().get_first_node_in_group("world").add_child(chest)
		chest.call("setup", ChestScript.BIG, SeafoamLayout.GALLERY + SeafoamLayout.PRIZE)
	if down:
		_announce("Galeria inferior: a corrente arrasta. Ache a subida", 3.2)
	else:
		SeafoamSplash.at(get_tree(), at)


func _gallery_tick(delta: float, player: Node2D) -> void:
	var t := float(_run.get("time"))
	if float(_run.get("run_s")) - t < _leave_s: # o final é lá em cima
		_announce("A maré sobe e leva você de volta", 2.4)
		climb()
		return
	var exit := SeafoamLayout.gallery_px(SeafoamLayout.EXIT)
	if player.global_position.distance_squared_to(exit) > _exit_r * _exit_r:
		_exit_t = maxf(0.0, _exit_t - delta)
		_lift.show_progress(_exit_t / _exit_s)
		return
	if Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend"):
		return
	_exit_t += delta
	_lift.show_progress(minf(1.0, _exit_t / _exit_s))
	if _exit_t >= _exit_s:
		climb()


func _set_dark(goal: float, light: float) -> void:
	var air := get_tree().get_first_node_in_group("atmosphere")
	if air != null:
		air.set("dark_goal", goal)
		air.set("player_light", light)
