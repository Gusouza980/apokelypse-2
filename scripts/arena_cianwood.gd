extends Node

## Arena do Chuck, final do Ginásio de Cianwood (plano docs/plans/2026-12-24-johto.md, J8; números em data/legend_finales.json
## `arenas.cianwood`). Tatame redondo cortado por dois leitos, com duas alavancas em cada um. A regra do mapa volta: puxar uma alavanca
## solta a água no leito dela, depois do aviso; a frente derruba o Pokémon do Chuck que estiver ali e leva o jogador para o sul. O
## Poliwrath vive na água: a cheia comum não o derruba e ainda o protege. No Mergulho na Cachoeira ele entra num leito, enche-o e nada
## atrás do jogador, soltando gêiseres; puxar uma alavanca desse leito fecha a comporta e ele encalha, Exposto por mais tempo. Fúria: as
## cheias vêm sozinhas, alternadas. O desenho é do CianwoodArenaArt e do piso (shaders/cianwood_floor.gdshader).

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const BEDS := 2
const DROP := Color("9ce0dc")
enum { DRY, WARN, FLOOD }
enum { NONE, ENTER, SWIM, LEAP }

var arena: GymArena
var art: CianwoodArenaArt
var post_at := PackedVector2Array() ## centro de cada alavanca
var post_bed := PackedInt32Array([0, 0, 1, 1])
var phase := PackedInt32Array([DRY, DRY])
var clock := PackedFloat32Array([0, 0])
var front := PackedFloat32Array([0, 0]) ## px do norte da arena até a frente da água
var tail := PackedFloat32Array([0, 0])
var rest := PackedFloat32Array([0, 0]) ## s até a alavanca voltar
var hold := 0.0 ## 0 a 1
var lever := -1
## Mergulho na Cachoeira.
var dive := NONE
var dive_bed := 0
var dive_t := 0.0
var armored := false ## a cheia comum cobre o Poliwrath
## Checks.
var pulls := 0
var knocks := 0
var strands := 0
var dives := 0
var hero_hits := 0

var _c: Dictionary = {}
var _rage := false
var _stopped := false
var _body: Node2D
var _brain: GymMon
var _act := 0.0
var _dmg := 0.0
var _jet_t := 0.0
var _auto := 0.0
var _auto_bed := 0
var _hit_foe := PackedByteArray([0, 0])
var _hit_hero := PackedByteArray([0, 0])
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _floor_bed := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])
var _floor_post := PackedVector4Array()


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	for p: Array in cfg["pillars"]:
		post_at.append(a.center + Vector2((float(p[0]) + 0.5) * 32.0, (float(p[1]) + 0.5) * 32.0))
	for p in post_at:
		_floor_post.append(Vector4(p.x, p.y + 20.0, 0, 0))
	art = CianwoodArenaArt.new()
	a.add_child(art)
	art.begin(self, a)
	_paint()


func set_rage(on: bool) -> void:
	_rage = on
	_auto = 3.0


func playing() -> bool:
	return not _stopped and _battle() != null


func stop() -> void:
	_stopped = true
	reset()


## Leitos secos, alavancas prontas e ninguém nadando.
func reset() -> void:
	_leave()
	phase = PackedInt32Array([DRY, DRY])
	rest = PackedFloat32Array([0, 0])
	hold = 0.0
	lever = -1
	_auto = float(_c["rage_every"])
	_paint()


func _battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight") if is_inside_tree() else null
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func bed_x(b: int) -> float:
	return arena.center.x + float(_c["bed_x"]) * (-1.0 if b == 0 else 1.0)


## A água deste leito cobre o ponto?
func wet(b: int, p: Vector2) -> bool:
	if phase[b] != FLOOD or absf(p.x - bed_x(b)) > float(_c["bed_half"]):
		return false
	var s := p.y - arena.center.y + arena.radius
	return s <= front[b] and s >= tail[b]


func _physics_process(delta: float) -> void:
	if _stopped:
		return
	var battle := _battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if battle == null or player == null or bool(player.get("down")):
		_leave()
		_paint()
		return
	_brain = battle.get("brain") as GymMon
	_body = _brain.body as Node2D
	_pull(delta, player.global_position)
	for b in BEDS:
		_flow(b, delta)
		if phase[b] == FLOOD:
			_push_hero(b, delta, player)
			_strike_foe(b)
	if _rage and dive == NONE:
		_auto -= delta
		if _auto <= 0.0:
			_auto = float(_c["rage_every"])
			open(_auto_bed)
			_auto_bed = 1 - _auto_bed
	if dive == NONE and _water_mon():
		_armor(wet(0, _body.global_position) or wet(1, _body.global_position))
	_dive_tick(delta, player)
	_paint()


# ---------------------------------------------------------------- alavancas e água

## A alavanca responde agora? No leito em que ele nada, sempre.
func ready_post(i: int) -> bool:
	var b := post_bed[i]
	return (dive == SWIM and dive_bed == b) or (phase[b] == DRY and rest[b] <= 0.0)


func _pull(delta: float, p: Vector2) -> void:
	var at := -1
	var best := float(_c["hold_r"]) * float(_c["hold_r"])
	for i in post_at.size():
		var d := post_at[i].distance_squared_to(p)
		if d < best and ready_post(i):
			best = d
			at = i
	if at != lever:
		lever = at
		hold = 0.0
	if at < 0:
		return
	hold += delta / float(_c["hold_s"])
	if hold < 1.0:
		return
	pulls += 1
	var b := post_bed[at]
	Sfx.at(Sfx.TEMPLE_CREAK, post_at[at])
	Parts.burst(get_tree(), Parts.SPARK, post_at[at] - Vector2(0, 50), 10, 140.0, -PI * 0.5, 2.2, Color("ecc460"), 2.0, 0.45)
	lever = -1
	hold = 0.0
	if dive == SWIM and dive_bed == b:
		_strand()
	else:
		open(b)


func open(b: int) -> bool:
	if phase[b] != DRY:
		return false
	phase[b] = WARN
	clock[b] = float(_c["warn_s"])
	front[b] = 0.0
	tail[b] = 0.0
	_hit_foe[b] = 0
	_hit_hero[b] = 0
	Sfx.ui(Sfx.FLOOD)
	return true


func _flow(b: int, delta: float) -> void:
	rest[b] = maxf(0.0, rest[b] - delta)
	if phase[b] == WARN:
		clock[b] -= delta
		if clock[b] <= 0.0:
			phase[b] = FLOOD
			clock[b] = 0.0
			Cam.kick_in(get_tree(), 3.0)
		return
	if phase[b] != FLOOD:
		return
	clock[b] += delta
	var step := float(_c["speed"]) * delta
	var end := arena.radius * 2.0
	front[b] = minf(end, front[b] + step)
	if dive != NONE and dive_bed == b:
		return # enquanto ele nada, a comporta segue aberta
	if clock[b] > float(_c["flow_s"]):
		tail[b] += step * 1.3
	if tail[b] >= end:
		phase[b] = DRY
		rest[b] = float(_c["rest_s"])


func _push_hero(b: int, delta: float, player: Node2D) -> void:
	var p := player.global_position
	if not wet(b, p) or VioletRide.flies(player):
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	var to := p + Vector2(0, float(_c["hero"]["push"]) * delta)
	player.global_position = map.call("push_out", to, 12.0) if map != null else to
	if _hit_hero[b] == 0:
		_hit_hero[b] = 1
		hero_hits += 1
		player.call("hurt", float(player.get("max_hp")) * float(_c["hero"]["pct"]), "Enxurrada")


func _water_mon() -> bool:
	return _brain.member.dex == int(_c["swimmer"])


## A frente derruba quem não é da água; a ele, a cheia só protege.
func _strike_foe(b: int) -> void:
	if dive != NONE or not wet(b, _body.global_position):
		return
	if _water_mon():
		return
	if _hit_foe[b] == 1:
		return
	_hit_foe[b] = 1
	if _brain.stagger(float(_c["knock_s"])):
		knocks += 1
		_flash(_body.global_position)


## Armadura d'água: só enquanto a correnteza cobre o Poliwrath, e nunca na janela de punição.
func _armor(on: bool) -> void:
	if _brain.exposed():
		armored = false
	elif on != armored:
		armored = on
		_body.set("taken_k", (float(_c["armor_k"]) if on else 1.0) * _brain._taken_base)


func _flash(at: Vector2) -> void:
	Cam.kick_in(get_tree(), 4.0)
	Sfx.at(Sfx.BOSS_DOWN, at)
	art.splash(at)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 16, 260.0, -PI * 0.5, TAU, DROP, 4.0, 0.6)


# ---------------------------------------------------------------- Mergulho na Cachoeira

func cast_move(mv: Gyms.Move, body: Node2D, tele: float, dmg: float, _ty: int) -> float:
	var battle := _battle()
	if battle == null or dive != NONE:
		return -1.0
	_body = body
	_brain = battle.get("brain") as GymMon
	_act = mv.act
	_dmg = dmg
	# O leito mais perto dele que não esteja escorrendo.
	dive_bed = 0 if body.global_position.x < arena.center.x else 1
	if phase[dive_bed] == FLOOD:
		dive_bed = 1 - dive_bed
	phase[dive_bed] = DRY
	open(dive_bed)
	clock[dive_bed] = tele
	armored = false
	dive = ENTER
	dive_t = tele
	dives += 1
	_from = body.global_position
	_to = Vector2(bed_x(dive_bed), clampf(_from.y, arena.center.y - 330.0, arena.center.y + 200.0))
	return tele + mv.act + float(_c["dive"]["splash_wait"]) + 0.35


func _dive_tick(delta: float, player: Node2D) -> void:
	if dive == NONE:
		return
	var d: Dictionary = _c["dive"]
	var p := player.global_position
	dive_t -= delta
	match dive:
		ENTER:
			_body.global_position = _from.lerp(_to, smoothstep(0.0, 1.0, 1.0 - maxf(0.0, dive_t) / 0.9))
			if dive_t <= 0.0:
				dive = SWIM
				dive_t = _act
				_jet_t = 0.5
				art.splash(_to)
		SWIM:
			_body.set("taken_k", float(d["taken_k"]) * _brain._taken_base)
			var room := arena.radius - 110.0
			var want := clampf(p.y, arena.center.y - room, arena.center.y + room)
			var at := _body.global_position
			at.y = move_toward(at.y, want, float(d["rage_speed" if _rage else "speed"]) * delta)
			at.x = bed_x(dive_bed) + sin(dive_t * 3.0) * 22.0
			_body.global_position = at
			_jet_t -= delta
			if _jet_t <= 0.0 and dive_t > 0.7:
				_jet_t = float(d["rage_every" if _rage else "every"])
				_strike(p, float(d["jet_r"]), float(d["jet_wait"]), float(d["jet_k"]), "@geyser")
				var lead := Vector2(player.get("velocity")) * float(d["jet_wait"]) * 0.9
				if lead.length_squared() > 3600.0:
					_strike(p + lead, float(d["jet_r"]), float(d["jet_wait"]) + 0.2, float(d["jet_k"]), "@geyser")
			if dive_t <= 0.0:
				dive = LEAP
				dive_t = float(d["splash_wait"])
				_from = at
				_to = _floor_point(p)
				_brain._hide(true)
				art.splash(at)
				_strike(_to, float(d["splash_r"]), dive_t, 1.0, "@splash")
		LEAP:
			if dive_t <= 0.0:
				_leave()
				Cam.kick_in(get_tree(), 5.0)


func _floor_point(p: Vector2) -> Vector2:
	var map := get_tree().get_first_node_in_group("clearing_map")
	return map.call("push_out", p, float(_body.get("radius"))) if map != null else p


func _strike(at: Vector2, r: float, wait: float, k: float, skin: String) -> void:
	var hz := _brain.hazards
	var i := hz.add_circle(at, r, 0.0, wait, 0.28, _dmg * k, Color("9ce0dc"))
	if i >= 0:
		hz.skin[i] = _brain._e4_skin(skin)


## A comporta fecha com ele dentro: a água escoa e ele fica no seco.
func _strand() -> void:
	var b := dive_bed
	dive = NONE
	clock[b] = 1.0e3
	strands += 1
	var brain := _brain
	brain._hide(false)
	brain.stagger(float(_c["dive"]["strand_s"]))
	_flash(_body.global_position)


## O mergulho acaba (pousou, trocou de Pokémon ou a luta terminou): corpo à vista, no piso.
func _leave() -> void:
	if dive != NONE and is_instance_valid(_body) and is_instance_valid(_brain):
		_brain._hide(false)
		if dive == LEAP:
			_body.global_position = _to
		_body.set("taken_k", _brain._taken_base)
	dive = NONE


func _paint() -> void:
	for b in BEDS:
		var warn := 0.0
		if phase[b] == WARN:
			warn = clampf(1.0 - clock[b] / float(_c["warn_s"]), 0.02, 1.0)
		_floor_bed[b] = Vector4(front[b], tail[b], warn, bed_x(b)) if phase[b] != DRY else Vector4(-1, -1, 0, bed_x(b))
	var mat := arena.floor_material()
	mat.set_shader_parameter("cian_bed", _floor_bed)
	mat.set_shader_parameter("cian_post", _floor_post)
