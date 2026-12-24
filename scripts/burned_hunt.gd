class_name BurnedHunt
extends SiteEvent

## A Torre Queimada (plano docs/plans/2026-12-24-johto.md, J6; números em data/site_themes.json events.burned_hunt; planta em
## BurnedLayout). Dura a run toda, fora do calendário comum:
## - o piso queimado cede em estágios (BurnedFloor) e quem cai vai ao porão, de onde se sobe por qualquer uma das quatro rampas;
## - as vigas dos portais se derrubam andando contra elas (BurnedBeams): esmagam a horda e fecham o portal por alguns segundos;
## - a caçada: aos `at` s Raikou, Entei e Suicune acordam e correm, um de cada vez, pela rota do salão (BurnedBeast). Com duas vigas
##   no chão a rota não dá mais a volta: quando a besta bate numa delas, está encurralada. A viga que cai em cima dela encurralaria
##   sozinha. Cada uma deixa a marca dela (vantagem na luta final) e sai da disputa. Quem escapa volta uma vez, se der tempo.
## A que sobrou é o final (Gyms.pick_legend); com as três encurraladas, a última marcada volta para lutar.

const GROUP := "burned_hunt"
const SITE := BurnedLayout.SITE
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const ChestScript := preload("res://scripts/chest.gd")
enum { CALM, GAP, CHASE, OVER } ## fase da caçada

## Marcas ganhas nesta run, na ordem (índice em BurnedBeast.DEX): a arena lê.
static var marks_won: Array[int] = []

var floor_ := BurnedFloor.new()
var beams: BurnedBeams
var marks: BurnedMarks
var beast: BurnedBeast
var phase := CALM
var turns: Array[int] = [] ## quem ainda corre, na ordem
var seen: Array[int] = [] ## quem já correu
var left := 0.0 ## s da corrida em curso
var below: bool:
	get: return BurnedLayout.below
## Checks.
var falls := 0
var climbs := 0
var escaped := 0

var _c: Dictionary = {}
var _hud: BurnedHud
var _stopped := false
var _moving := false
var _prize := false
var _ramp := 0.0
var _wait := 0.0
var _dmg_k := 1.0
var _beds: Array[PmdSprite] = []
var _from := Vector2.ZERO
var _warned := false


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	_dmg_k = float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat)
	BurnedLayout.begin()
	marks_won.clear()
	turns = [0, 1, 2]
	for i in range(2, 0, -1): # ordem da run
		var j := Rng.elite.randi_range(0, i)
		var v := turns[i]
		turns[i] = turns[j]
		turns[j] = v
	_pick()
	floor_.setup(c["floor"], get_tree())
	beams = BurnedBeams.new()
	beams.name = "BurnedBeams"
	add_child(beams)
	beams.setup(c["beam"])
	for g in 4:
		beams.add(BurnedLayout.post(g), BurnedLayout.GATE_DIR[g], BurnedLayout.strip(g))
		Obstacles.add(BurnedLayout.post(g) + Vector2(0, -6), BurnedBeams.POST_R)
	beams.fell.connect(_shut.bind(true))
	beams.gone.connect(_shut.bind(false))
	_hud = BurnedHud.new()
	_hud.name = "BurnedHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if host == null or _stopped:
		return
	beams.dress(host)
	marks = BurnedMarks.new()
	marks.name = "BurnedMarks"
	host.add_child(marks)
	marks.setup(self)
	for k in 3: # dormem no porão até a caçada
		var s := PmdSprite.new()
		s.name = "BurnedSleeper%d" % k
		s.scale = Vector2(2.4, 2.4)
		var bed := Node2D.new() # o PmdSprite cuida da própria posição
		bed.position = BurnedLayout.BEDS[k]
		host.add_child(bed)
		bed.add_child(s)
		s.use_line(BurnedBeast.DEX[k], book(BurnedBeast.DEX[k]))
		s.use_relief()
		s.loop("Idle", 0.35)
		s.modulate = Color(0.55, 0.60, 0.72)
		_beds.append(s)


## O final começou (GymBattle): tudo que era do salão sai do mapa. As marcas ficam para a arena.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	if is_instance_valid(beast):
		beast.queue_free()
	beast = null
	BurnedLayout.shut.fill(0)
	for s in _beds:
		if is_instance_valid(s):
			s.get_parent().queue_free()
	_beds.clear()
	if beams != null:
		beams.queue_free()
		beams = null
	if marks != null:
		marks.queue_free()
		marks = null
	_dark(-1.0, 0.0)
	_hud.visible = false


func _exit_tree() -> void:
	if beams != null and is_instance_valid(beams):
		beams._exit_tree()


func playing() -> bool:
	return not _stopped and beams != null and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func boss_near() -> bool:
	if Combat.boss_alive(&"milestone") or Combat.boss_alive(&"finale") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend"):
		return true
	var t := float(_run.get("time"))
	return float(_run.call("next_boss_at", t)) - t < float(_c["guard_s"])


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or marks == null:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	for s in _beds:
		s.advance(delta)
	beams.tick(delta, null if below else player)
	_hunt(delta, player)
	if _moving:
		return
	if below:
		_below_tick(delta, player)
		return
	var flies := MapFx.is_airborne(int(player.get("species")), player.call("types_now") as Array)
	var hold := boss_near()
	floor_.tick(delta, player, _horde(), flies, hold)
	if not flies and not hold and BurnedFloor.over_hole(player.global_position):
		fall()


# ---------------------------------------------------------------- vigas

func _shut(g: int, closed: bool) -> void:
	BurnedLayout.shut[g] = 1 if closed else 0
	get_tree().call_group("clearing_map", "retile", BurnedLayout.GATES[g])
	if closed and is_instance_valid(beast) and beast.pinned_by(BurnedLayout.strip(g)):
		beast.catch_now()
		_caught(true)


## A viga `g` ajuda agora? (de pé, com uma besta correndo)
func wanted(g: int) -> bool:
	return is_instance_valid(beast) and beast.busy() and BurnedLayout.shut[g] == 0


func trail_life() -> float:
	return float(_c["beast"]["trail_s"])


# ---------------------------------------------------------------- porão

func fall() -> void:
	falls += 1
	_moving = true
	var player := _player()
	_from = player.global_position
	Sfx.ui(Sfx.LAND)
	Parts.burst(get_tree(), Parts.DUST, _from, 12, 170.0, -PI * 0.5, TAU, Color("848a90"), 9.0, 0.6)
	_announce("O PISO CEDEU! Suba por uma rampa", 2.2, "boss")
	ScreenFade.play(get_tree(), 0.28, 0.25, 0.4, _arrive.bind(BurnedLayout.land(_from), true))


## Sobe pela rampa `r`.
func climb(r: int) -> void:
	climbs += 1
	_moving = true
	ScreenFade.play(get_tree(), 0.28, 0.25, 0.4, _arrive.bind(BurnedLayout.RAMP_UP[r], false))


func _arrive(at: Vector2, down: bool) -> void:
	_moving = false
	var player := _player()
	if player == null or _stopped:
		return
	BurnedLayout.below = down
	_ramp = 0.0
	player.global_position = at
	player.set("velocity", Vector2.ZERO)
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null:
		map.call("warp_to", at)
	PropStream.of(get_tree().get_first_node_in_group("world")).refresh_now()
	_dark(float(_c["base_dark"]) if down else -1.0, float(_c["base_light"]) if down else 0.0)
	Parts.burst(get_tree(), Parts.DUST, at, 9, 150.0, -PI * 0.5, TAU, Color("848a90"), 8.0, 0.5)
	if down and not _prize:
		_prize = true
		var chest := Node2D.new()
		chest.set_script(ChestScript)
		get_tree().get_first_node_in_group("world").add_child(chest)
		chest.call("setup", ChestScript.BIG, Vector2i(((BurnedLayout.BASE_MID + Vector2(0, 160)) / 32.0).floor()))


func _dark(goal: float, light: float) -> void:
	var air := get_tree().get_first_node_in_group("atmosphere")
	if air != null:
		air.set("dark_goal", goal)
		air.set("player_light", light)


func ramp_k() -> float:
	return _ramp


func _near_ramp(p: Vector2) -> int:
	var best := 0
	for r in 4:
		if BurnedLayout.RAMPS[r].distance_squared_to(p) < BurnedLayout.RAMPS[best].distance_squared_to(p):
			best = r
	return best


func _below_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	var r := _near_ramp(p)
	if float(_run.get("run_s")) - float(_run.get("time")) < float(_c["leave_s"]): # o final é lá em cima
		_announce("A torre treme: de volta ao salão!", 2.0)
		climb(r)
		return
	if BurnedLayout.RAMPS[r].distance_squared_to(p) < BurnedLayout.RAMP_R * BurnedLayout.RAMP_R:
		_ramp += delta / float(_c["ramp_s"])
		if _ramp >= 1.0:
			climb(r)
	else:
		_ramp = maxf(0.0, _ramp - delta * 2.0)


# ---------------------------------------------------------------- caçada

func _hunt(delta: float, player: Node2D) -> void:
	var h: Dictionary = _c["hunt"]
	var time := float(_run.get("time"))
	match phase:
		CALM:
			if time >= float(h["at"]):
				wake()
		GAP:
			_wait -= delta
			if _wait > 0.0 or (_wait > -float(h["boss_s"]) and (Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss"))):
				return
			if turns.is_empty() or time > float(h["last"]):
				phase = OVER
				_tell_last()
				return
			release(turns.pop_front())
		CHASE:
			if not is_instance_valid(beast):
				_turn_over()
				return
			if beast.busy():
				left -= delta
			if beast.tick(delta, null if below else player, null if below else _horde()):
				_caught(false)
			elif left <= 0.0 and beast.busy():
				_escape()


## As três acordam no porão.
func wake() -> void:
	phase = GAP
	_wait = float(_c["hunt"]["first_gap"])
	for s in _beds:
		if is_instance_valid(s):
			Parts.burst(get_tree(), Parts.DUST, s.global_position, 14, 220.0, -PI * 0.5, TAU, Color("acafaf"), 10.0, 0.7)
			s.get_parent().queue_free()
	_beds.clear()
	Sfx.ui(Sfx.QUAKE)
	Cam.rumble_in(get_tree(), 4.0, 1.2)
	_announce("AS TRÊS BESTAS ACORDARAM! Feche a rota com as vigas", 4.0, "boss")


## Solta a besta `k` na rota, à vista do jogador mas não em cima dele.
func release(k: int) -> void:
	phase = CHASE
	left = float(_c["hunt"]["run_s"])
	if not seen.has(k):
		seen.append(k)
	var p := _player().global_position
	if below:
		p = _from
	var best := 0.0
	var best_v := INF
	var n := 48
	for i in n:
		var s := BurnedLayout.ring_len() * float(i) / float(n)
		var at := BurnedLayout.ring_at(s)
		var clear := true
		for g in 4:
			clear = clear and absf(wrapf(BurnedLayout.gate_s(g) - s, -BurnedLayout.ring_len() * 0.5, BurnedLayout.ring_len() * 0.5)) > 220.0
		var v := absf(at.distance_to(p) - float(_c["hunt"]["show_px"]))
		if clear and v < best_v:
			best_v = v
			best = s
	var way := 1.0 if BurnedLayout.ring_dir(best).dot(p - BurnedLayout.ring_at(best)) > 0.0 else -1.0
	beast = BurnedBeast.new()
	get_tree().get_first_node_in_group("world").add_child(beast)
	beast.start(k, best, way, _c["beast"], _dmg_k)
	Sfx.ui(Sfx.LEGEND)
	_pick()
	_announce("%s corre pelo salão! Derrube duas vigas" % BurnedBeast.NAMES[k].to_upper(), 3.2, "boss")


## Encurralada: a marca é do jogador.
func _caught(by_hit: bool) -> void:
	var k := beast.kind
	marks_won.append(k)
	turns.erase(k)
	_pick()
	Sfx.ui(Sfx.LEVELUP)
	Cam.kick_in(get_tree(), 8.0)
	_announce("%s ENCURRALADO%s Marca: %s" % [BurnedBeast.NAMES[k].to_upper(), " EM CHEIO!" if by_hit else "!", mark_text(k)], 3.6, "boss")
	_hud.stamp(k)
	var player := _player()
	player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(_c["marks"]["heal_now"])))


func mark_text(k: int) -> String:
	var m: Dictionary = _c["marks"]
	match k:
		0: return "velocidade +%d%% no final" % int(float(m["speed"]) * 100.0)
		1: return "dano +%d%% no final" % int(float(m["damage"]) * 100.0)
	return "um fôlego de %d%% da vida no final" % int(float(m["heal"]) * 100.0)


func _escape() -> void:
	escaped += 1
	var k := beast.kind
	beast.leave()
	if not turns.has(k) and escaped <= 3:
		turns.append(k)
	_announce("%s escapou. Ainda volta" % BurnedBeast.NAMES[k] if turns.has(k) else "%s escapou" % BurnedBeast.NAMES[k], 2.4)


func _turn_over() -> void:
	beast = null
	phase = GAP
	_wait = float(_c["hunt"]["gap_s"])
	if marks_won.size() == 3:
		phase = OVER
		_tell_last()


## A besta do final pela regra de agora.
func champion() -> int:
	if marks_won.size() == 3:
		return marks_won[2]
	for i in range(seen.size() - 1, -1, -1):
		if not marks_won.has(seen[i]):
			return seen[i]
	for k in turns:
		if not marks_won.has(k):
			return k
	return 0


func _pick() -> void:
	Gyms.pick_legend(SITE, BurnedBeast.DEX[champion()])


func _tell_last() -> void:
	if _warned:
		return
	_warned = true
	_pick()
	var name_ := BurnedBeast.NAMES[champion()].to_upper()
	_announce("%s volta para a última luta" % name_ if marks_won.size() == 3 else "%s sobrou: é quem espera no fim" % name_, 3.6)
