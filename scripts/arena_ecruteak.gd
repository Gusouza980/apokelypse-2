extends Node

## Arena do Morty, final do Ginásio de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7; números em
## data/legend_finales.json `arenas.ecruteak`). Palco giratório com quatro castiçais. A regra do mapa volta: há quatro alçapões
## disfarçados de tábua, um por castiçal, e a vela dele mostra o buraco. As velas queimam por um tempo; com as quatro acesas ao
## mesmo tempo, a luz fixa o Pokémon no corpo e ele fica Exposto; depois todas se apagam e os alçapões mudam de lugar. No Mergulho
## na Sombra o corpo do Gengar some e a sombra dele persegue o jogador: ela não entra no círculo de luz, e acender um castiçal com a
## sombra por perto a arranca do chão. Fúria: as velas queimam mais depressa. O desenho é do EcruteakArenaArt.

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const POSTS := 4
const AMBER := Color("ffc04c")
enum { NONE, SINK, CHASE, BITE }

var arena: GymArena
var art: EcruteakArenaArt
var marks: EcruteakFall
var flames: EcruteakFlames
var post_at := PackedVector2Array() ## centro de cada castiçal
var burn := PackedFloat32Array() ## s de vela que faltam
var power := PackedFloat32Array()
var trap_at := PackedVector2Array() ## centro do alçapão de cada castiçal
var dark := 0.0 ## s em que nenhuma vela pega, depois de as quatro queimarem juntas
## Mergulho na Sombra.
var dive := NONE
var shade := Vector2.ZERO
var dive_t := 0.0
## Checks.
var lits := 0
var binds := 0
var yanks := 0
var dives := 0

var _c: Dictionary = {}
var _dmg_k := 1.0
var _slot := 0
var _rage := false
var _stopped := false
var _body: Node2D
var _brain: GymMon
var _act := 0.0
var _dmg := 0.0
var _hand_t := 0.0
var _floor_post := PackedVector4Array()
var _floor_trap := PackedVector4Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	_c = cfg
	_dmg_k = dmg_k
	for p: Array in cfg["pillars"]:
		post_at.append(a.center + Vector2((float(p[0]) + 0.5) * 32.0, (float(p[1]) + 0.5) * 32.0))
	burn.resize(POSTS)
	power.resize(POSTS)
	trap_at.resize(POSTS)
	_floor_post.resize(POSTS)
	_floor_trap.resize(POSTS)
	marks = EcruteakFall.new()
	a.add_child(marks)
	marks.setup(self, cfg["fall"], a.center)
	art = EcruteakArenaArt.new()
	a.add_child(art)
	art.begin(self, a)
	flames = EcruteakFlames.new()
	a.add_child(flames)
	var feet := PackedVector2Array()
	for p in post_at:
		feet.append(p + Vector2(0, 32))
	flames.begin(feet, EcruteakArenaArt.WICKS)
	_place_traps()
	_paint()


func set_rage(on: bool) -> void:
	_rage = on


func playing() -> bool:
	return not _stopped and _battle() != null


func stop() -> void:
	_stopped = true
	reset()


## Velas apagadas, alçapões na primeira posição e sombra no corpo.
func reset() -> void:
	_surface()
	burn.fill(0.0)
	power.fill(0.0)
	dark = 0.0
	_slot = 0
	_place_traps()
	_paint()


## O combate em curso, só durante a luta (nem cartão, nem troca).
func _battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight") if is_inside_tree() else null
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func _physics_process(delta: float) -> void:
	if _stopped:
		return
	var battle := _battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if battle == null or player == null or bool(player.get("down")):
		_surface()
		_paint()
		return
	marks.step(delta, player)
	dark = maxf(0.0, dark - delta)
	var p := player.global_position
	var r2 := float(_c["light_r"]) * float(_c["light_r"])
	var up := 0
	for i in POSTS:
		if burn[i] > 0.0:
			burn[i] -= delta
			if burn[i] <= 0.0:
				_out(i)
		if dark <= 0.0 and not marks.falling and post_at[i].distance_squared_to(p) < r2:
			if burn[i] <= 0.0:
				light(i)
			else:
				burn[i] = _burn_s() # ficar ao lado mantém a vela
		up += int(burn[i] > 0.0)
		power[i] = move_toward(power[i], 1.0 if burn[i] > 0.0 else 0.0, delta / float(_c["open_s"]))
	if up == POSTS:
		_bind(battle.get("brain") as GymMon)
	_dive_tick(delta, player)
	_paint()


# ---------------------------------------------------------------- velas

func _burn_s() -> float:
	return float(_c["rage_burn_s" if _rage else "burn_s"])


func light(i: int) -> void:
	burn[i] = _burn_s()
	flames.smoke[i] = 0.0
	lits += 1
	Sfx.at(Sfx.SELECT, post_at[i])
	Parts.burst(get_tree(), Parts.SPARK, post_at[i] - Vector2(0, 90), 10, 130.0, -PI * 0.5, 2.0, AMBER, 2.0, 0.45)
	var yank := float(_c["dive"]["yank_r"])
	if (dive == CHASE or dive == BITE) and shade.distance_squared_to(post_at[i]) < yank * yank:
		yanks += 1
		var brain := _brain
		_surface()
		brain.stagger(float(_c["dive"]["yank_s"]))
		_flash(shade)


func _out(i: int) -> void:
	burn[i] = 0.0
	flames.smoke[i] = flames.smoke_s


## As quatro acesas: o Pokémon fica preso no corpo. A sombra que mergulhou volta também, e por mais tempo.
func _bind(brain: GymMon) -> void:
	var dived := dive != NONE
	_surface()
	if brain.stagger(float(_c["bind_dive_s" if dived else "bind_s"])):
		binds += 1
		_flash((brain.body as Node2D).global_position)
	for i in POSTS:
		_out(i)
	dark = float(_c["rest_s"])
	_slot += 1
	_place_traps()
	marks.hold = float(_c["fall"]["grace_s"])
	Sfx.ui(Sfx.TEMPLE_BELL)


func _flash(at: Vector2) -> void:
	Cam.kick_in(get_tree(), 4.0)
	Sfx.at(Sfx.BOSS_DOWN, at)
	Parts.burst(get_tree(), Parts.SPARK, at, 18, 280.0, 0.0, TAU, AMBER, 3.0, 0.5)
	Parts.burst(get_tree(), Parts.DUST, at, 10, 140.0, -PI * 0.5, TAU, Color(0.45, 0.34, 0.68, 0.9), 8.0, 0.6)


# ---------------------------------------------------------------- alçapões

func _place_traps() -> void:
	for i in POSTS:
		var list: Array = _c["traps"][i]
		var o: Array = list[_slot % list.size()]
		trap_at[i] = arena.center + Vector2(float(o[0]), float(o[1]))


## Para EcruteakFall.
func fake(at: Vector2) -> bool:
	var h := float(_c["trap_half"]) - 4.0
	for i in POSTS:
		var d := (at - trap_at[i]).abs()
		if d.x < h and d.y < h:
			return true
	return false


# ---------------------------------------------------------------- Mergulho na Sombra

func cast_move(mv: Gyms.Move, body: Node2D, tele: float, dmg: float, _ty: int) -> float:
	var battle := _battle()
	if battle == null or dive != NONE:
		return -1.0
	_body = body
	_brain = battle.get("brain") as GymMon
	_act = mv.act
	_dmg = dmg
	dive = SINK
	dive_t = tele
	shade = body.global_position
	dives += 1
	Sfx.at(Sfx.TEMPLE_CREAK, shade)
	return tele + mv.act + float(_c["dive"]["bite_wait"]) + 0.35


func _dive_tick(delta: float, player: Node2D) -> void:
	if dive == NONE:
		return
	if not is_instance_valid(_body) or not is_instance_valid(_brain):
		dive = NONE
		return
	var d: Dictionary = _c["dive"]
	var p := player.global_position
	dive_t -= delta
	if dive == SINK:
		shade = _body.global_position
		if dive_t <= 0.0:
			dive = CHASE
			dive_t = _act
			_hand_t = 0.35
			_brain._hide(true)
			Parts.burst(get_tree(), Parts.DUST, shade, 14, 160.0, -PI * 0.5, TAU, Color(0.35, 0.26, 0.56, 0.9), 8.0, 0.6)
		return
	if dive == CHASE:
		shade = _out_of_light(shade.move_toward(p, float(d["rage_speed" if _rage else "speed"]) * delta), float(d["body_r"]))
		_body.global_position = shade
		_hand_t -= delta
		if _hand_t <= 0.0 and dive_t > 0.9:
			_hand_t = float(d["rage_every" if _rage else "every"])
			_strike(_out_of_light(p, float(d["hand_r"])), float(d["hand_r"]), float(d["hand_wait"]), float(d["hand_k"]), "@reach")
		if dive_t <= 0.0:
			dive = BITE
			dive_t = float(d["bite_wait"]) + 0.3
			_strike(shade, float(d["bite_r"]), float(d["bite_wait"]), 1.0, "@bite")
			Sfx.at(Sfx.BOSS, shade)
	elif dive_t <= 0.0: # o bote acabou: ele sobe, cansado (`recover` do golpe)
		_surface()


func _strike(at: Vector2, r: float, wait: float, k: float, skin: String) -> void:
	var hz := _brain.hazards
	var i := hz.add_circle(at, r, 0.0, wait, 0.25, _dmg * k, Color("b48cf0"))
	if i >= 0:
		hz.skin[i] = _brain._e4_skin(skin)


## O ponto mais perto de `at` que fica fora de todo círculo de luz.
func _out_of_light(at: Vector2, r: float) -> Vector2:
	var safe := float(_c["dive"]["safe_r"]) + r
	for i in POSTS:
		if burn[i] > 0.0 and at.distance_squared_to(post_at[i]) < safe * safe:
			var d := at - post_at[i]
			at = post_at[i] + (d.normalized() if d.length_squared() > 1.0 else Vector2.DOWN) * safe
	return at


## O corpo volta ao palco, onde a sombra está.
func _surface() -> void:
	if (dive == CHASE or dive == BITE) and is_instance_valid(_body) and is_instance_valid(_brain):
		_brain._hide(false)
		var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
		if map != null:
			_body.global_position = map.call("push_out", shade, float(_body.get("radius")))
	dive = NONE


func _paint() -> void:
	for i in POSTS:
		flames.lives[i] = clampi(int(ceilf(burn[i] / _burn_s() * 3.0)), 0, 3)
		var out := burn[i] > 0.0 and burn[i] < 1.6 and int(burn[i] * 8.0) % 2 == 0 # pisca antes de acabar
		_floor_post[i] = Vector4(post_at[i].x, post_at[i].y + 20.0, float(_c["glow_r"]), power[i] * (0.7 if out else 1.0))
		_floor_trap[i] = Vector4(trap_at[i].x, trap_at[i].y, float(_c["trap_half"]), power[i])
	var mat := arena.floor_material()
	mat.set_shader_parameter("ecru_post", _floor_post)
	mat.set_shader_parameter("ecru_trap", _floor_trap)
