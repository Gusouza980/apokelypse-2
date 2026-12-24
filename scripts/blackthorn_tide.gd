class_name BlackthornTide
extends SiteEvent

## A Toca dos Dragões, mapa do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12; números em data/site_themes.json
## events.blackthorn_tide; planta em BlackthornLayout, relógio das bacias em BlackthornPools, jatos em BlackthornStatues). Dura a run
## toda. Metade das bacias tem lava, metade água, e elas trocam: três segundos de aviso, um choque térmico que fere tudo o que estiver
## dentro, a casca de pedra e o elemento novo. A lava queima quem pisa; a água segura. Pisar na laje de uma estátua a faz cuspir o que a
## bacia dela tem, só contra a horda. O dragão que se banha fica com o elemento da bacia: solta tiros anunciados e estoura, ferindo os
## vizinhos, se levar o jato do outro. Os ovos dos ninhos chamam um por vez: querem uma chama e uma gota. Virada: as bacias passam a
## trocar uma depois da outra, em volta, e um bando salta da que trocou.

const GROUP := "blackthorn_tide"
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const ChestScript := preload("res://scripts/chest.gd")
const Pools := preload("res://scripts/blackthorn_pools.gd")
const PHASES := 16 ## cada inimigo é testado contra as bacias a cada 16 passos
const REACH := 1100.0
const CHARGERS := 3 ## tiros de dragão sendo anunciados ao mesmo tempo
const TINT: Array[Color] = [Color("ff802e"), Color("8ae0d2")]
const NAMES: Array[String] = ["Lava da toca", "Água da toca"]
## Bando da virada: a primeira destas espécies que estiver no elenco.
const PACK: Array[int] = [147, 148, 116, 129, 4]
enum { ASLEEP, AWAKE, HATCHED } ## ninho

var pools := BlackthornPools.new()
var statues := BlackthornStatues.new()
var rims: Array[PackedVector2Array] = []
var turned := false
var now := 0.0
## Por vaga da horda: quem é, a bacia em que está (0 nenhuma, 1 + bacia), o último jato que o acertou.
var own := PackedInt32Array()
var wet := PackedByteArray()
var jetted := PackedInt32Array()
## Dragões banhados: elemento e até quando.
var bath_el := PackedByteArray()
var bath_t := PackedFloat32Array()
## Tiros sendo anunciados: handle, s que faltam, rumo travado, elemento.
var charge_h := PackedInt32Array()
var charge_t := PackedFloat32Array()
var charge_d := PackedVector2Array()
var charge_e := PackedByteArray()
var charge_len := 0.85
## Ninho da vez.
var nest := -1
var nest_state := ASLEEP
var nest_t := 0.0
var nest_len := 1.0
var got := [false, false]
var burning := 0.0 ## s de queimadura que restam no jogador
## Checks.
var shocked_n := 0
var jet_n := 0
var burst_n := 0
var shots_n := 0
var hatched_n := 0
var leapt_n := 0
var player_burns := 0
var player_shocks := 0

var _c: Dictionary = {}
var _tick := 0
var _shock := PackedInt32Array() ## passos que faltam do choque de cada bacia
var _burn_k := PackedFloat32Array() ## por espécie: quanto a lava fere
var _dragon := PackedByteArray()
var _water_k := PackedFloat32Array() ## por espécie: quanto a água fere (só Fogo)
var _airborne := false
var _fireproof := false
var _shot_cd := 0.0
var _next_nest := 40.0
var _last_nest := -1
var _swaps_since := 0
var _stopped := false
var _built := false
var _nodes: Array[Node] = []
var _chests: Array[Node] = []
var _hud: BlackthornHud


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	pools.setup(BlackthornLayout.START, c["pools"])
	_shock.resize(pools.count)
	statues.setup(c["statue"])
	for s in BlackthornLayout.STATUES:
		statues.add(s["at"], s["dir"], int(s["pool"]), float(s["len"]), s["plate"])
	rims = BlackthornLayout.rim(BlackthornLayout.POOLS, BlackthornLayout.pool, Rect2(-1240, -840, 2480, 1680))
	own.resize(HordeSystem.SLOT_MASK + 1)
	own.fill(-1)
	wet.resize(own.size())
	bath_el.resize(own.size())
	jetted.resize(own.size())
	bath_t.resize(own.size())
	charge_len = float(c["dragon"]["charge_s"])
	_next_nest = float(c["nest"]["first"])
	_hud = BlackthornHud.new()
	_hud.name = "BlackthornHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	_floor(&"bt_house", BlackthornArt.HOUSE)
	_floor(&"bt_liquid", BlackthornArt.LIQUID)
	_floor(&"bt_state", pools.state)
	var marks := BlackthornMarks.new()
	host.add_child(marks)
	marks.setup(self)
	_nodes.append(marks)
	var pearl := BlackthornPearl.new()
	host.add_child(pearl)
	pearl.setup(self, Vector2(0, 14))
	_nodes.append(pearl)
	for k in BlackthornLayout.NESTS.size():
		var egg := BlackthornEgg.new()
		host.add_child(egg)
		egg.setup(self, k)
		_nodes.append(egg)
	var player := _player()
	if player != null:
		var types: Array = player.call("types_now")
		_airborne = MapFx.is_airborne(int(player.get("species")), types)
		_fireproof = types.has("fire") or types.has("dragon")
	_built = true


## Por espécie, uma vez: o que a lava e a água fazem com ela.
func _learn(horde: HordeSystem) -> void:
	var fire := Mastery.type_index("fire")
	var dragon := Mastery.type_index("dragon")
	for k in range(_burn_k.size(), horde.species_count()):
		var a := int(horde.species_type_a[k])
		var b := int(horde.species_type_b[k])
		_dragon.append(1 if a == dragon or b == dragon else 0)
		_burn_k.append(0.0 if a == fire or b == fire or _dragon[k] == 1 else 1.0)
		_water_k.append(1.0 if (a == fire or b == fire) and _dragon[k] == 0 else 0.0)


## O final começou (GymBattle): tudo que era da toca sai do mapa.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	pools.stop = true
	statues.quiet()
	nest = -1
	nest_state = ASLEEP
	burning = 0.0
	charge_h.clear()
	charge_t.clear()
	charge_d.clear()
	charge_e.clear()
	for list: Array in [_nodes, _chests]:
		for n: Variant in list:
			if is_instance_valid(n):
				(n as Node).queue_free()
		list.clear()
	_hud.visible = false


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _floor(key: StringName, value: Variant) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map != null:
		map.call("set_tower", key, value)


func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or not _built:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	_tick += 1
	now += delta
	var time := float(_run.get("time"))
	var v: Dictionary = _c["turn"]
	if not turned and time >= float(v["at"]) and (not _any_boss() or time >= float(v["at"]) + float(v["wait_s"])):
		turn()
	_pool_tick(delta, player)
	_statue_tick(delta, player)
	_horde_tick(delta, player)
	_boss_tick()
	_charge_tick(delta, player)
	_nest_tick(delta, time, player)
	# O chão só muda de fato no aviso e na casca: fora disso, nada a mandar.
	if _tick % 3 == 0:
		pools.publish()
		_floor(&"bt_state", pools.state)


# ---------------------------------------------------------------- bacias

func at_pool(p: Vector2) -> int:
	return BlackthornLayout.pool(p)


func _pool_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	var out := pools.tick(delta)
	if out != 0:
		if out & 0xff:
			Sfx.at(Sfx.TEMPLE_BELL, p)
		for i in pools.count:
			if out & (1 << (Pools.SHOCKED + i)):
				shock(i, player)
	for i in _shock.size():
		_shock[i] = maxi(0, _shock[i] - 1)
	var here := BlackthornLayout.pool(p)
	if here >= 0 and not _airborne and pools.live(here):
		if pools.el[here] == Pools.LAVA:
			burning = float(_c["lava"]["linger_s"])
		else:
			burning = 0.0
			player.call("wade", float(_c["water"]["player_k"]), 0.12)
	if burning > 0.0:
		burning -= delta
		if _tick % 15 == 0:
			var hot := here >= 0 and pools.live(here) and pools.el[here] == Pools.LAVA
			var k := float(_c["lava"]["player_k"]) * (1.0 if hot else 0.4) * (0.5 if _fireproof else 1.0)
			player_burns += 1
			player.call("hurt_area", float(player.get("max_hp")) * k * 0.25, NAMES[0])


## O choque térmico da bacia `i`: um instante, com vapor em toda ela.
func shock(i: int, player: Node2D) -> void:
	_shock[i] = PHASES
	var p := player.global_position
	if BlackthornLayout.pool(p) == i and not _airborne:
		player_shocks += 1
		burning = 0.0
		player.call("hurt", float(_c["shock"]["dmg"]) * float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat), "Choque térmico", Stats.SPECIAL, Mastery.type_index("water"))
	var shown := 0
	for q in rims[i]:
		if absf(q.x - p.x) < 660.0 and absf(q.y - p.y) < 420.0 and shown < 5:
			shown += 1
			Parts.burst(get_tree(), Parts.DUST, q.move_toward(_mid(i), 60.0), 3, 90.0, -PI * 0.5, 1.2, Color("efeaf2"), 9.0, 0.7)
	if shown > 0:
		Sfx.at(Sfx.BREAK, p)
		Cam.kick_in(get_tree(), 3.0)
	if turned:
		_swaps_since += 1
		if _swaps_since >= int(_c["turn"]["pack_every"]):
			_swaps_since = 0
			leap(i, player)


func _mid(i: int) -> Vector2:
	var s := Vector2(-1.0 if i & 1 else 1.0, -1.0 if i & 2 else 1.0)
	return s * (Vector2(272, 250) if i < 4 else Vector2(840, 620))


# ---------------------------------------------------------------- estátuas

func _statue_tick(delta: float, player: Node2D) -> void:
	var i := statues.tick(delta, player.global_position, pools)
	if i >= 0:
		Sfx.at(Sfx.SURGE, statues.at[i])
	for s in statues.at.size():
		if statues.t[s] >= statues.inhale and statues.t[s] - delta < statues.inhale:
			Sfx.at(Sfx.BOSS, statues.at[s])
			Cam.kick_in(get_tree(), 3.0)
			if s - 4 == nest and nest_state == AWAKE:
				_feed(int(statues.jet[s]))


# ---------------------------------------------------------------- horda

func _keep(horde: HordeSystem, i: int) -> int:
	var h := horde.handle[i]
	var slot := h & HordeSystem.SLOT_MASK
	if own[slot] != h:
		own[slot] = h
		wet[slot] = 0
		jetted[slot] = 0
		bath_t[slot] = 0.0
	return slot


func _horde_tick(delta: float, player: Node2D) -> void:
	var horde := _horde()
	if horde == null:
		return
	if _burn_k.size() < horde.species_count():
		_learn(horde)
	var eye := player.global_position
	var numbers := DamageNumbers.enabled
	var secs := delta * float(PHASES)
	var lava := float(_c["lava"]["foe_k"]) * secs
	var cold := float(_c["water"]["fire_k"]) * secs
	var slow := float(_c["water"]["foe_slow"])
	var bath := float(_c["dragon"]["bath_s"])
	DamageNumbers.enabled = false
	for i in range(horde.count - 1 - (_tick + horde.count) % PHASES, -1, -PHASES):
		if (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0 or eye.distance_squared_to(horde.pos[i]) > REACH * REACH:
			continue
		var slot := _keep(horde, i)
		var here := BlackthornLayout.pool(horde.pos[i]) if (horde.flags[i] & HordeSystem.FLAG_AIRBORNE) == 0 else -1
		wet[slot] = here + 1
		if here < 0:
			continue
		var sid := horde.species[i]
		if _shock[here] > 0:
			shocked_n += 1
			horde.stun_for(i, float(_c["shock"]["stun_s"]))
			horde.hurt(i, horde.max_hp[i] * float(_c["shock"]["foe_k"]), "Choque térmico")
			continue
		if not pools.live(here):
			continue
		if _dragon[sid] == 1:
			bath_el[slot] = pools.el[here]
			bath_t[slot] = now + bath
		elif pools.el[here] == Pools.LAVA:
			if _burn_k[sid] > 0.0:
				horde.hurt(i, maxf(1.0, horde.max_hp[i] * lava), NAMES[0])
		else:
			if (horde.flags[i] & HordeSystem.FLAG_SWIMS) == 0:
				horde.slow_add(i, slow, secs * 1.5)
			if _water_k[sid] > 0.0:
				horde.hurt(i, maxf(1.0, horde.max_hp[i] * cold), NAMES[1])
	_jets(horde)
	DamageNumbers.enabled = numbers
	if _shot_cd > 0.0:
		_shot_cd -= delta
	elif charge_h.size() < CHARGERS and horde.count > 0:
		_aim(horde, eye)


## Jatos em curso: passo sim, passo não, a horda inteira contra a faixa de cada um (só há conta enquanto um jato corre).
func _jets(horde: HordeSystem) -> void:
	if _tick % 2 == 0:
		return
	for s in statues.at.size():
		var span := statues.span(s)
		if span.x >= span.y:
			continue
		var from := statues.at[s] + statues.dir[s] * statues.mouth
		var d := statues.dir[s]
		var num := statues.serial[s]
		var el := int(statues.jet[s])
		var half := statues.half + 14.0
		for i in range(horde.count - 1, -1, -1):
			var off := horde.pos[i] - from
			var along := off.dot(d)
			if along < span.x - 12.0 or along > span.y + 12.0 or absf(off.cross(d)) > half or (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
				continue
			var slot := _keep(horde, i)
			if jetted[slot] == num:
				continue
			jetted[slot] = num
			_douse(horde, i, slot, el)


## Um inimigo leva o jato: dano, e o estouro se era um dragão banhado no outro elemento.
func _douse(horde: HordeSystem, i: int, slot: int, el: int) -> void:
	jet_n += 1
	var c: Dictionary = _c["statue"]
	var sid := horde.species[i]
	var at := horde.pos[i]
	if _dragon[sid] == 1 and bath_t[slot] > now and bath_el[slot] != el:
		burst_n += 1
		bath_t[slot] = 0.0
		Parts.burst(get_tree(), Parts.SPARK, at + Vector2(0, -16), 9, 230.0, 0.0, TAU, TINT[el], 4.0, 0.5)
		var r2 := pow(float(c["burst_r"]), 2.0)
		for k in range(horde.count - 1, -1, -1):
			if k != i and horde.pos[k].distance_squared_to(at) < r2 and (horde.flags[k] & HordeSystem.FLAG_DEAD) == 0:
				horde.hurt(k, horde.max_hp[k] * float(c["burst_k"]), "Estouro de vapor")
		horde.hurt(i, horde.max_hp[i] * 1.2, "Estouro de vapor")
		return
	var same := (_burn_k[sid] <= 0.0) if el == Pools.LAVA else (horde.flags[i] & HordeSystem.FLAG_SWIMS) != 0
	if el == Pools.WATER:
		horde.slow_add(i, float(_c["water"]["foe_slow"]), 2.0)
	horde.hurt(i, horde.max_hp[i] * float(c["foe_k"]) * (0.35 if same else 1.0), "Sopro da estátua")


## Marcos e elites em nó: a lava, o choque e o jato também valem, em fração pequena.
func _boss_tick() -> void:
	if _tick % 15 != 0:
		return
	for body in Combat.enemy_nodes():
		var at := body.global_position
		var full := float(body.get("max_hp"))
		var here := BlackthornLayout.pool(at)
		if here >= 0 and pools.live(here) and pools.el[here] == Pools.LAVA:
			body.call("hurt", full * float(_c["lava"]["boss_k"]) * 0.25, NAMES[0])
		for s in statues.at.size():
			if statues.covers(s, at, 20.0):
				body.call("hurt", full * float(_c["statue"]["boss_k"]) * 0.25, "Sopro da estátua")


# ---------------------------------------------------------------- dragões banhados

func bathed(horde: HordeSystem, i: int) -> int:
	var slot := horde.handle[i] & HordeSystem.SLOT_MASK
	return int(bath_el[slot]) if own[slot] == horde.handle[i] and bath_t[slot] > now else -1


## Procura, a partir de um ponto sorteado, um dragão banhado a meia distância: ele anuncia um tiro.
func _aim(horde: HordeSystem, eye: Vector2) -> void:
	var c: Dictionary = _c["dragon"]
	var start := _tick * 7 % horde.count
	for k in mini(24, horde.count):
		var i := (start + k) % horde.count
		if _dragon[horde.species[i]] == 0 or bathed(horde, i) < 0 or charge_h.has(horde.handle[i]) or (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		var d := eye.distance_to(horde.pos[i])
		if d < float(c["near"]) or d > float(c["far"]):
			continue
		charge_h.append(horde.handle[i])
		charge_t.append(charge_len)
		charge_d.append(horde.pos[i].direction_to(eye))
		charge_e.append(bathed(horde, i))
		_shot_cd = float(c["every_s"])
		return


func _charge_tick(delta: float, player: Node2D) -> void:
	var horde := _horde()
	var c: Dictionary = _c["dragon"]
	for k in range(charge_h.size() - 1, -1, -1):
		var i := horde.index_of(charge_h[k]) if horde != null else -1
		if i >= 0:
			charge_t[k] -= delta
			if charge_t[k] > charge_len * 0.45:
				charge_d[k] = horde.pos[i].direction_to(player.global_position)
			if charge_t[k] > 0.0:
				continue
			var el := int(charge_e[k])
			var n := 1 if el == Pools.LAVA else 3
			for q in n:
				shots_n += 1
				horde.shots.add(horde.pos[i] + Vector2(0, -12), charge_d[k].rotated((float(q) - float(n - 1) * 0.5) * 0.30),
					float(c["dmg"]) * float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat), TINT[el], Stats.SPECIAL, Mastery.type_index("dragon"))
				horde.shots.vel[horde.shots.count - 1] *= float(c["speed"][el])
		charge_h.remove_at(k)
		charge_t.remove_at(k)
		charge_d.remove_at(k)
		charge_e.remove_at(k)


# ---------------------------------------------------------------- ovos

func _nest_tick(delta: float, time: float, player: Node2D) -> void:
	match nest_state:
		ASLEEP:
			if time >= _next_nest and not _any_boss():
				wake(_pick_nest(player.global_position))
		_:
			nest_t -= delta
			if nest_t <= 0.0:
				if nest_state == AWAKE:
					_announce("O ovo voltou a dormir", 1.6)
				_last_nest = nest
				nest = -1
				nest_state = ASLEEP
				_next_nest = time + float(_c["nest"]["every_s"])


func _pick_nest(p: Vector2) -> int:
	var best := 0
	var least := INF
	for k in BlackthornLayout.NESTS.size():
		var d := p.distance_to(BlackthornLayout.NESTS[k]) + Rng.elite.randf() * 300.0
		if k != _last_nest and d < least:
			least = d
			best = k
	return best


func wake(k: int) -> void:
	nest = k
	nest_state = AWAKE
	nest_len = float(_c["nest"]["stay_s"])
	nest_t = nest_len
	got = [false, false]
	Sfx.ui(Sfx.TEMPLE_BELL)
	_announce("Um ovo de dragão acordou! Dê a ele uma chama e uma gota", 3.0)


func _feed(el: int) -> void:
	if bool(got[el]):
		return
	got[el] = true
	Sfx.ui(Sfx.CONFIRM)
	Parts.burst(get_tree(), Parts.SPARK, BlackthornLayout.NESTS[nest] + Vector2(0, -50), 10, 170.0, -PI * 0.5, TAU, TINT[el], 4.0, 0.5)
	if bool(got[0]) and bool(got[1]):
		hatch()


func hatch() -> void:
	hatched_n += 1
	nest_state = HATCHED
	nest_t = 5.0
	var c: Dictionary = _c["nest"]
	var player := _player()
	if player != null:
		player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(c["heal"])))
	SiteBoon.grant("", 0.0, float(c["boon"]), float(c["boon_s"]), "DRATINI")
	Sfx.ui(Sfx.LEVELUP)
	var at := BlackthornLayout.NESTS[nest]
	var chest := Node2D.new()
	chest.set_script(ChestScript)
	get_tree().get_first_node_in_group("world").add_child(chest)
	chest.call("setup", ChestScript.SMALL, Vector2i(((at + Vector2(-64.0 * signf(at.x), 62.0)) / 32.0).floor()))
	_chests.append(chest)
	_announce("O Dratini nasceu! Dano +%d%%" % int(float(c["boon"]) * 100.0), 2.6)


# ---------------------------------------------------------------- virada

func turn() -> void:
	turned = true
	pools.spread(BlackthornLayout.ROUND, float(_c["turn"]["dwell_s"]))
	Sfx.ui(Sfx.QUAKE)
	Cam.rumble_in(get_tree(), 2.5, 0.7)
	_announce("OS DRAGÕES ANCIÕES ACORDARAM! As bacias trocam uma depois da outra", 4.2, "boss")


## O bando salta da bacia que acabou de trocar, se ela está perto e não debaixo do jogador.
func leap(i: int, player: Node2D) -> void:
	var horde := _horde()
	if horde == null or rims[i].is_empty():
		return
	var sid := -1
	for dex in PACK:
		if sid < 0:
			sid = horde.species_index(dex)
	var p := player.global_position
	for k in int(_c["turn"]["pack"]):
		var at := rims[i][k * 3 % rims[i].size()].move_toward(_mid(i), 40.0)
		var d := at.distance_to(p)
		if d < 230.0 or d > 900.0:
			continue
		leapt_n += 1
		horde.spawn(maxi(sid, 0), at, 1.0)
		Parts.burst(get_tree(), Parts.DUST, at, 4, 150.0, -PI * 0.5, 1.4, Color("efeaf2"), 8.0, 0.5)


# ---------------------------------------------------------------- para o HUD e as marcas

## A laje que resolve agora: a do ninho acordado, se a bacia dela tem o que falta.
func wants(s: int) -> bool:
	return nest_state == AWAKE and s - 4 == nest and pools.live(statues.pool[s]) and not bool(got[pools.el[statues.pool[s]]])


func alert() -> bool:
	return nest_state == AWAKE


## Bacia de que o painel fala: a debaixo do jogador, ou a mais perto dele.
func near_pool(p: Vector2) -> int:
	var here := BlackthornLayout.pool(p)
	if here >= 0:
		return here
	var q := p.abs()
	return (1 if p.x < 0.0 else 0) + (2 if p.y < 0.0 else 0) + (0 if Vector2(q.x, q.y * BlackthornLayout.SQUASH).length() < 590.0 else 4)
