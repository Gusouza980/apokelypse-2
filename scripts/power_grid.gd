class_name PowerGrid
extends SiteEvent

## Religar a Usina (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.1; números em data/site_themes.json
## events.power_grid). Não usa o calendário comum: dura a run toda. Quatro geradores (PlantGenerator, peças únicas) em tiles
## fixos; ficar no anel enche a carga (`fill` s) e chama uma investida de Elétricos; sair esvazia devagar. Ligado, o gerador
## ilumina o setor, dá choque na horda perto dele e aumenta o peso dos Elétricos na sacola. Aos `blackout.at` s tudo apaga
## por `secs` s: só os setores ligados seguem acesos, e caem Pokébolas de verdade e Voltorb disfarçados (PlantBall).
## A arena do Zapdos lê `lit_count` (cada gerador ligado tira vida dele).

const GROUP := "power_grid"
const Parts := preload("res://scripts/fx_particles.gd")
const BallScript := preload("res://scripts/plant_ball.gd")
const SCRATCH := 256
enum { DAY, WARN, OUT, DONE }

var generators: Array[PlantGenerator] = []
var phase := DAY
var phase_left := 0.0
## Checks.
var rushed := 0
var shocks := 0
var balls_n := 0

var _ring := 70.0
var _fill := 8.0
var _drain := 0.35
var _rush_every := 2.6
var _rush_n := 4
var _rush_r := 430.0
var _arc_every := 2.0
var _arc_n := 3
var _arc_r := 220.0
var _arc_dmg := 34.0
var _arc_stun := 0.5
var _weight_add := 0.08
var _out_at := 400.0
var _out_secs := 20.0
var _out_warn := 3.0
var _out_dark := 0.95
var _out_light := 150.0
var _out_arc_k := 0.5
var _balls: Dictionary = {}
var _rush_t := 0.0
var _stopped := false
var _scratch := PackedInt32Array()
var _base_w := PackedFloat32Array() ## peso de cada Elétrico antes dos geradores
var _elec := PackedInt32Array() ## sid dos Elétricos do elenco


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_ring = float(c["ring"])
	_fill = float(c["fill"])
	_drain = float(c["drain"])
	_rush_every = float(c["rush_every"])
	_rush_n = int(c["rush_n"])
	_rush_r = float(c["rush_r"])
	_arc_every = float(c["arc_every"])
	_arc_n = int(c["arc_n"])
	_arc_r = float(c["arc_r"])
	_arc_dmg = float(c["arc_dmg"])
	_arc_stun = float(c["arc_stun"])
	_weight_add = float(c["weight_add"])
	var b: Dictionary = c["blackout"]
	_out_at = float(b["at"])
	_out_secs = float(b["secs"])
	_out_warn = float(b["warn"])
	_out_dark = float(b["dark"])
	_out_light = float(b["light_r"])
	_out_arc_k = float(b["arc_k"])
	_balls = c["balls"]
	_scratch.resize(SCRATCH)
	_build.call_deferred(c)


## O evento da run toda não traz os números do calendário comum.
func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		if not c.has(key):
			c[key] = 0.0
	return c


func _build(c: Dictionary) -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null:
		return
	for t: Array in c["tiles"]:
		var g := PlantGenerator.new()
		g.name = "Generator%d" % generators.size()
		host.add_child(g)
		g.global_position = Vector2(float(t[0]) + 0.5, float(t[1]) + 0.5) * 32.0
		g.setup(_ring, float(c["light_r"]), float(c["body_r"]))
		generators.append(g)


func lit_count() -> int:
	var n := 0
	for g in generators:
		if g.lit:
			n += 1
	return n


func blackout() -> bool:
	return phase == OUT


## O final começou (GymBattle): os geradores saem do mapa (a arena cobre o terreno), a contagem fica.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	if phase == WARN or phase == OUT:
		_set_dark(-1.0, 0.0)
	phase = DONE
	for g in generators:
		g.stash()
	get_tree().call_group(PlantBall.GROUP, "queue_free")


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or _run == null or str(_run.get("state")) != "playing":
		return
	var player := _player()
	if player == null or get_tree().get_first_node_in_group("rift_hold") != null:
		return # na fenda o jogador está fora do mapa
	_blackout_tick(delta, player)
	var filling := false
	for g in generators:
		if g.lit:
			g.arc_t -= delta
			if g.arc_t <= 0.0:
				g.arc_t = _arc_every * (_out_arc_k if phase == OUT else 1.0)
				_shock(g)
			continue
		var inside := player.global_position.distance_squared_to(g.global_position) < _ring * _ring
		if inside:
			filling = true
			g.charge = minf(1.0, g.charge + delta / _fill)
			if g.charge >= 1.0:
				_light(g)
		elif g.charge > 0.0:
			g.charge = maxf(0.0, g.charge - delta * _drain / _fill)
		g.filling = inside
	if filling:
		_rush_t -= delta
		if _rush_t <= 0.0:
			_rush_t = _rush_every
			_rush(player.global_position)
	else:
		_rush_t = minf(_rush_t, 0.6)


func _light(g: PlantGenerator) -> void:
	g.turn_on()
	var n := lit_count()
	_weigh(n)
	_announce("Gerador ligado! %d de %d" % [n, generators.size()], 2.6, "shiny")
	Sfx.ui(Sfx.LEGEND)


## Peso dos Elétricos na sacola: +`weight_add` por gerador ligado, sobre o do tema.
func _weigh(n: int) -> void:
	var horde := _horde()
	if horde == null or horde.run_cast == null:
		return
	var w := horde.run_cast.species_weight
	_find_electric(horde)
	for k in _elec.size():
		w[_elec[k]] = _base_w[k] * (1.0 + _weight_add * float(n))
	horde.run_cast.species_weight = w


func _find_electric(horde: HordeSystem) -> void:
	if not _elec.is_empty():
		return
	var ix := (get_node("/root/Journal").get("types") as Array).find("electric")
	var w := horde.run_cast.species_weight
	for sid in mini(w.size(), horde.species_type_a.size()):
		if horde.species_type_a[sid] == ix or horde.species_type_b[sid] == ix:
			_elec.append(sid)
			_base_w.append(w[sid])


## Investida enquanto o anel enche: `rush_n` Elétricos do tramo já aberto em volta do gerador.
func _rush(at: Vector2) -> void:
	var horde := _horde()
	if horde == null or horde.run_cast == null or Combat.common_alive() > RunConfig.diff.alive_cap + 24:
		return
	var t := float(_run.get("time"))
	var cast := horde.run_cast
	_find_electric(horde)
	var tier := cast.tier_at(t)
	var map := get_tree().get_first_node_in_group("clearing_map")
	var a0 := Rng.elite.randf() * TAU
	for k in _rush_n:
		var p := at + Vector2.from_angle(a0 + TAU * float(k) / float(_rush_n)) * _rush_r
		if map != null and bool(map.call("solid", p)):
			continue
		var sid := -1
		for _try in 6:
			if _elec.is_empty():
				break
			var s := _elec[Rng.elite.randi_range(0, _elec.size() - 1)]
			if cast.species_tier[s] <= tier and cast.species_bag[s] == RunCast.BAG_NORMAL:
				sid = s
				break
		if sid < 0:
			sid = cast.pick(t, Rng.elite)
		if sid >= 0 and horde.spawn(sid, p, cast.hp_mul(t), cast.dmg_mul(t), cast.spd_mul(t)) >= 0:
			rushed += 1


## Choque do gerador ligado nos `arc_n` primeiros da horda no alcance.
func _shock(g: PlantGenerator) -> void:
	var horde := _horde()
	if horde == null or horde.run_cast == null:
		return
	var found := Combat.each_in_circle(g.global_position, _arc_r, _scratch, false)
	if found <= 0:
		return
	var dmg := _arc_dmg * horde.run_cast.hp_mul(float(_run.get("time")))
	g.arcs_begin()
	var hits := 0
	var from := Rng.elite.randi_range(0, found - 1)
	for k in found:
		var ref := _scratch[(from + k) % found]
		if not Combat.is_alive(ref):
			continue
		g.arc_to(Combat.pos(ref))
		Combat.stun(ref, _arc_stun)
		Combat.hurt(ref, dmg, "Gerador")
		shocks += 1
		hits += 1
		if hits >= _arc_n:
			break
	Sfx.at(Sfx.shot_id("chain", "electric"), g.global_position)


# ---------------------------------------------------------------- apagão

func _blackout_tick(delta: float, player: Node2D) -> void:
	match phase:
		DAY:
			if float(_run.get("time")) >= _out_at - _out_warn:
				phase = WARN
				phase_left = _out_warn
				_announce("A rede está falhando...", _out_warn, "boss")
		WARN:
			phase_left -= delta
			_set_dark(_out_dark if fmod(phase_left, 0.7) < 0.3 else -1.0, 0.0) # as luzes piscam antes de cair
			if phase_left <= 0.0:
				begin_blackout(player)
		OUT:
			phase_left -= delta
			if phase_left <= 0.0:
				phase = DONE
				_set_dark(-1.0, 0.0)
				_announce("A luz voltou", 2.0)


func begin_blackout(player: Node2D) -> void:
	phase = OUT
	phase_left = _out_secs
	_set_dark(_out_dark, _out_light)
	_announce("Apagão! Só os setores ligados seguem acesos" if lit_count() > 0 else "Apagão! Nenhum setor está aceso", 3.0, "boss")
	Sfx.ui(Sfx.BREAK)
	var host := get_tree().get_first_node_in_group("world")
	if host == null:
		return
	var dist: Array = _balls["dist"]
	var real := int(_balls["real"])
	for k in real + int(_balls["fakes"]):
		var at := free_spot(player.global_position, float(dist[0]), float(dist[1]), 14.0)
		if is_nan(at.x):
			continue
		var ball: PlantBall = BallScript.new()
		host.add_child(ball)
		ball.global_position = at
		ball.setup(k >= real, _balls, float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat))
		balls_n += 1


func _set_dark(goal: float, light: float) -> void:
	var air := get_tree().get_first_node_in_group("atmosphere")
	if air != null:
		air.set("dark_goal", goal)
		air.set("player_light", light)
