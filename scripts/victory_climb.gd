class_name VictoryClimb
extends SiteEvent

## Subida da Estrada Vitória (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.4; números em data/site_themes.json
## events.victory_climb; terreno em VictoryLayout). Dura a run toda, fora do calendário comum:
## - portões: aos `at` s as duas portas do salão se abrem. Entrar tranca a sala: a horda some e os guardiões vêm um por vez,
##   com os kits dos líderes (GymMon). Vencer dá a vantagem da porta até o fim da run e abre a saída do norte; passar por
##   ela soterra o salão de trás e troca o elenco da horda;
## - parede trincada entre as duas primeiras portas: empurrar quebra. Lá dentro, um baú grande e o eco: a porta vencida dá
##   também a vantagem da outra;
## - desabamento no segundo salão (e no primeiro, para quem se atrasa): a poeira sobe do sul e soterra o que passou.
## Os guardiões ficam no lugar dos chefes de marco da run. As fichas são só leitura: a vida é daqui.

const GROUP := "victory_climb"
const ChestScript := preload("res://scripts/chest.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Gen := preload("res://scripts/world_gen.gd")
const FAVOR := 3.0
const FAVOR_OFF := 0.35
const BURY_STEP := 4 ## tiles entre dois carimbos do entulho
const BURY_LAG := 6 ## tiles atrás da frente da poeira em que o chão vira entulho


class Guard:
	var member: Gyms.Member
	var hp := 0.0
	var k := 1.0
	var bars_k := 1.0 ## desconta o bônus das barras dos anteriores (ficha da Liga)
	var gym := ""


class Door:
	var room := 0
	var type := ""
	var perk := ""
	var team: Array[Guard] = []
	var node: VictoryDoor


var doors: Array[Door] = []
var gate_open := PackedByteArray([0, 0])
var duel := -1 ## sala em luta (−1: nenhuma)
var body: Node2D
var secret := false
var perks: Array[String] = []
## Desabamento: linha da poeira em px de mundo (INF: parado) e o salão que ela varre.
var dust_y := INF
var dust_hall := -1
var fallen := PackedByteArray([0, 0, 0])
## Checks.
var duels_won := 0
var swept := 0
var dust_ticks := 0

var _c: Dictionary = {}
var _perk_cfg: Dictionary = {}
var _gate_at := PackedFloat32Array()
var _gate_force := PackedFloat32Array()
var _col: Dictionary = {}
var _halls: Array = []
var _lean_s := 1.5
var _lean_r := 54.0
var _lean := 0.0
var _crack: VictoryDoor
var _gap := 0.0
var _gap_s := 1.4
var _warn_s := 1.2
var _next_guard := 0
var _hall_t := 0.0 ## s neste salão
var _dust_warn := 0.0
var _dust_tick := 0.0
var _rock_t := 0.0
var _rocks: VictoryRocks
var _moving := false
var _stopped := false
var _ready_run := false
var _hp_k := 1.0
var _dmg_k := 1.0
var _spd_k := 1.0
var _cd_k := 1.0
var _sheets: Dictionary = {}
var _dust: VictoryDust


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		if not c.has(key):
			c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	_perk_cfg = c["perks"]
	_col = c["collapse"]
	_halls = c["halls"]
	_lean_s = float(c["secret"]["lean_s"])
	_lean_r = float(c["secret"]["reach"])
	_gap_s = float(c["duel"]["gap_s"])
	_warn_s = float(c["duel"]["warn_s"])
	Gyms.ensure()
	var gates: Array = c["gates"]
	for g in gates.size():
		_gate_at.append(float(gates[g]["at"]))
		_gate_force.append(float(gates[g]["force"]))
		for side in 2:
			var dd: Dictionary = gates[g]["doors"][side]
			var d := Door.new()
			d.room = g * 2 + side
			d.type = str(dd["type"])
			d.perk = str(dd["perk"])
			for t: Dictionary in dd["team"]:
				d.team.append(_guard(t))
			doors.append(d)
	_build.call_deferred()


func _guard(t: Dictionary) -> Guard:
	var from := str(t["from"])
	var g: Gyms.Gym = Gyms.league[int(from.get_slice("/", 1))] if from.contains("/") else Gyms.fight_of(from)
	var out := Guard.new()
	out.member = g.team[int(t["i"])]
	out.hp = float(t["hp"])
	out.k = float(t["k"])
	out.gym = g.leader
	if out.member.bars > 1:
		out.bars_k = 1.0 / (1.0 + float(out.member.bars_before) * out.member.bar_bonus)
	return out


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null:
		return
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg != null:
		var threat := float(cfg.get("threat"))
		_hp_k = float(cfg.call("boss_hp_mul")) * threat
		_dmg_k = float(cfg.call("boss_dmg_mul")) * threat
		_spd_k = float(cfg.call("boss_spd_mul"))
		_cd_k = float(cfg.call("boss_cd_mul"))
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for d in doors:
		for g in d.team:
			_sheets[g.member.dex] = (meta as Dictionary).get(str(g.member.dex), {})
		d.node = VictoryDoor.new()
		host.add_child(d.node)
		d.node.setup(d.room, d.type, perk_text(d.perk), d.perk)
	_crack = VictoryDoor.new()
	host.add_child(_crack)
	_crack.setup(VictoryLayout.SECRET, "", "")
	_rocks = VictoryRocks.new()
	_rocks.name = "VictoryRocks"
	_rocks.src = "Desabamento"
	_rocks.cat = Stats.PHYSICAL
	host.add_child(_rocks)
	_dust = VictoryDust.new()
	host.add_child(_dust)


func perk_text(id: String) -> String:
	return str((_perk_cfg[id] as Dictionary)["text"])


## O final começou (GymBattle): nada daqui fica em campo. As vantagens são do jogador.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	remove_from_group("gym_fight")
	dust_y = INF
	for d in doors:
		if d.node != null:
			d.node.queue_free()
			d.node = null
	for n: Node in [_crack, _rocks, _dust]:
		if n != null:
			n.queue_free()
	_crack = null
	_rocks = null
	_dust = null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or _moving or _run == null or str(_run.get("state")) != "playing" or _dust == null:
		return
	if not _ready_run:
		_ready_run = true
		# Os guardiões são os chefes de marco daqui.
		var done: Dictionary = _run.get("_mark_done")
		for slot: Dictionary in _run.get("_MARKS"):
			done[int(slot["at"])] = true
		_set_hall(0)
	var player := _player()
	if player == null or bool(player.get("down")) or get_tree().get_first_node_in_group("rift_hold") != null:
		return
	_hall_t += delta
	var p := player.global_position
	var h := VictoryLayout.hall
	if duel >= 0:
		_duel_tick(delta)
		return
	var room := VictoryLayout.room_at(p)
	if room >= 0 and room != VictoryLayout.SECRET and VictoryLayout.north[room] == 0:
		_enter(room)
		return
	if h < 2 and p.y < float(VictoryLayout.GATE_Y[h] - VictoryLayout.BAND - 1) * 32.0:
		_climb(h)
		return
	var t := float(_run.get("time"))
	if h < 2 and gate_open[h] == 0 and t >= _gate_at[h] and dust_hall != h and (h != 1 or fallen[1] == 1 or _too_late(t)):
		_open_gate(h)
	if h == 0 and not secret:
		_lean_tick(delta, player)
	_collapse_tick(delta, player, t)


## Falta pouco para o final: o desabamento não começa mais.
func _too_late(t: float) -> bool:
	return dust_hall < 0 and float(_run.get("run_s")) - t < float(_col["last_s"]) + 20.0


# ---------------------------------------------------------------- salões e portas

func _set_hall(h: int) -> void:
	VictoryLayout.hall = h
	_hall_t = 0.0
	var cfg: Dictionary = _halls[h]
	SiteTheme.current().horde_k = float(cfg["horde_k"])
	var horde := Combat.horde()
	if horde != null and horde.run_cast != null:
		horde.run_cast.favor(cfg["types"], FAVOR, FAVOR_OFF)


func _open_gate(g: int) -> void:
	gate_open[g] = 1
	for d in doors:
		if VictoryLayout.ROOM_GATE[d.room] == g:
			_door(d.room, false, true)
			d.node.set_open(true)
			Parts.burst(get_tree(), Parts.DUST, d.node.global_position, 10, 120.0, PI * 0.5, 2.4, Color(0.6, 0.54, 0.5), 16.0, 0.8)
	var a := doors[g * 2]
	var b := doors[g * 2 + 1]
	# Curto: a faixa tem uma linha só, e a vantagem está escrita na própria porta.
	_announce("Portas ao norte: %s a oeste, %s a leste" % [MoveText.type_name(a.type), MoveText.type_name(b.type)], 5.0, "shiny")
	Sfx.ui(Sfx.LEGEND)
	Cam.kick_in(get_tree(), 1.5)


func _door(r: int, is_north: bool, on: bool) -> void:
	if is_north:
		VictoryLayout.north[r] = 1 if on else 0
	else:
		VictoryLayout.south[r] = 1 if on else 0
	_retile(VictoryLayout.door_rect(r, is_north))


func _retile(area: Rect2i) -> void:
	get_tree().call_group("clearing_map", "retile", area)


## Entrou na sala: as portas do portão fecham, a horda fica lá fora e o duelo começa.
func _enter(r: int) -> void:
	duel = r
	_next_guard = 0
	_gap = _warn_s
	dust_hall = -1 # quem entrou escapou da poeira
	dust_y = INF
	_dust.settle()
	for d in doors:
		if VictoryLayout.ROOM_GATE[d.room] == VictoryLayout.ROOM_GATE[r]:
			_door(d.room, false, false)
			d.node.set_open(false)
	add_to_group("gym_fight") # nada nasce até o próximo salão
	_sweep()
	_rocks.clear()
	_announce("Guardiões: %s" % _team_text(doors[r]), 2.6, "boss")
	Sfx.ui(Sfx.BOSS)


func _team_text(d: Door) -> String:
	var names := PackedStringArray()
	for g in d.team:
		names.append(g.member.name)
	return ", ".join(names)


func _sweep() -> void:
	for node in Combat.enemy_nodes():
		node.queue_free()
	var horde := Combat.horde()
	if horde != null:
		horde.clear()
		if horde.shots != null:
			horde.shots.clear()
		if horde.hazards != null:
			horde.hazards.clear()
	var elites := _run.get_node_or_null("Elite")
	if elites != null and elites.has_method("reset"):
		elites.call("reset")


func _duel_tick(delta: float) -> void:
	if body != null and is_instance_valid(body) and not body.is_queued_for_deletion() and float(body.get("hp")) > 0.0:
		return
	if body != null:
		body = null
		_gap = _gap_s
	_gap -= delta
	if _gap > 0.0:
		return
	var d := doors[duel]
	if _next_guard < d.team.size():
		_spawn(d.team[_next_guard], _next_guard, d.team.size())
		_next_guard += 1
		return
	_win_door(d)


func _spawn(g: Guard, i: int, n: int) -> void:
	var m := g.member
	var book: Dictionary = _sheets.get(m.dex, {})
	var b := Node2D.new()
	b.set_script(load("res://scripts/wild_enemy.gd"))
	get_tree().get_first_node_in_group("world").add_child(b)
	b.global_position = VictoryLayout.room_px(duel) - Vector2(0, 70)
	b.call("setup", {"dex": m.dex, "name": m.name, "hp": g.hp * _hp_k, "spd": m.spd * _spd_k, "dmg": m.touch * _dmg_k * g.k,
		"xp": Gyms.member_xp, "idle": book.get("Idle", {}), "walk": book.get("Walk", {})})
	var sprite: Node = b.get_node_or_null("Sprite")
	if sprite != null and sprite.has_method("use_line") and not book.is_empty():
		sprite.call("use_line", m.dex, book)
	b.add_to_group("boss")
	b.add_to_group("gym_member")
	b.set_meta("hud_tag", "GUARDIÃO %d/%d" % [i + 1, n])
	HiveEvent.dress(b, m.scale, m.radius_k)
	var brain := GymMon.new()
	brain.name = "Gym"
	brain.set_meta("bar_base", 1.0 / g.bars_k)
	b.add_child(brain)
	var type := doors[duel].type
	brain.setup(m, _dmg_k * g.k * g.bars_k, _cd_k / g.bars_k, Gyms.shot_color(type), (get_node("/root/Journal").get("types") as Array).find(type))
	body = b
	Parts.burst(get_tree(), Parts.DUST, b.global_position, 6, 90.0, -PI * 0.5, TAU, Color(0.7, 0.62, 0.55), 14.0, 0.6)
	Sfx.ui(Sfx.BOSS)


func _win_door(d: Door) -> void:
	duels_won += 1
	duel = -1
	_give(d.perk)
	var text := "Vantagem: %s" % perk_text(d.perk)
	if secret and VictoryLayout.ROOM_GATE[d.room] == 0:
		var other := doors[1 - d.room]
		_give(other.perk)
		text += " e %s" % perk_text(other.perk)
	_door(d.room, true, true)
	d.node.set_exit(true)
	_announce(text + ". Siga ao norte", 4.0, "shiny")
	Sfx.ui(Sfx.LEGEND)


func _give(id: String) -> void:
	perks.append(id)
	_player().call("add_gate_perk", id, float((_perk_cfg[id] as Dictionary)["k"]))


## Passou pela saída do norte do portão `h`: tudo ao sul dela vira entulho.
func _climb(h: int) -> void:
	remove_from_group("gym_fight")
	for r in VictoryLayout.ROOM_GATE.size():
		if VictoryLayout.ROOM_GATE[r] == h:
			VictoryLayout.north[r] = 0
	for d in doors:
		if d.node != null and VictoryLayout.ROOM_GATE[d.room] == h:
			d.node.bury_exit()
	fallen[h] = 1
	_bury(VictoryLayout.GATE_Y[h] + VictoryLayout.NORTH_DOOR.x)
	_set_hall(h + 1)
	Cam.kick_in(get_tree(), 2.5)
	Sfx.ui(Sfx.BREAK)
	_announce("A passagem desabou. %s salão" % ["Segundo", "Terceiro"][h], 3.0, "tide")


## Tudo do tile `y` para o sul vira rocha; refaz só o que está na janela do mapa.
func _bury(y: int) -> void:
	if y >= VictoryLayout.buried:
		return
	var old := mini(VictoryLayout.buried, y + 96)
	VictoryLayout.buried = y
	_retile(Rect2i(-VictoryLayout.HALLS[0].size.x / 2, y, VictoryLayout.HALLS[0].size.x, old - y))


# ---------------------------------------------------------------- parede trincada

func _lean_tick(delta: float, player: Node2D) -> void:
	var at := VictoryLayout.door_px(VictoryLayout.SECRET, false) + Vector2(0, 32)
	var p := player.global_position
	var wish := Vector2(player.get("velocity"))
	var on := absf(p.x - at.x) < 56.0 and p.y > at.y - 8.0 and p.y < at.y + _lean_r and wish.y < -20.0
	if not on:
		if _lean > 0.0 and _lean < _lean_s:
			_lean = maxf(0.0, _lean - delta * 0.3)
			_crack.set_lean(_lean / _lean_s)
		return
	var was := int(_lean / _lean_s * 3.0)
	_lean += delta
	_crack.set_lean(minf(1.0, _lean / _lean_s))
	if int(_lean / _lean_s * 3.0) != was:
		Sfx.at(Sfx.BREAK, at)
		Parts.burst(get_tree(), Parts.DEBRIS, at, 6, 120.0, PI * 0.5, 2.0, Color(0.6, 0.55, 0.52), 4.0, 0.5)
	if _lean < _lean_s:
		return
	secret = true
	_door(VictoryLayout.SECRET, false, true)
	_crack.set_open(true)
	var chest := Node2D.new()
	chest.set_script(ChestScript)
	get_tree().get_first_node_in_group("world").add_child(chest)
	chest.call("setup", ChestScript.BIG, VictoryLayout.center(VictoryLayout.SECRET))
	Cam.kick_in(get_tree(), 2.0)
	Sfx.at(Sfx.LAND, at)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 22, 240.0, -PI * 0.5, TAU, Color(0.6, 0.55, 0.52), 6.0, 0.8)
	_announce("Sala do eco: sua porta dará também a vantagem da outra", 4.0, "shiny")


# ---------------------------------------------------------------- desabamento

func _collapse_tick(delta: float, player: Node2D, t: float) -> void:
	var h := VictoryLayout.hall
	if dust_hall < 0:
		if h > 1 or fallen[h] == 1 or float(_run.get("run_s")) - t < float(_col["last_s"]) or _hall_t < float(_col["grace"]):
			return
		var at := float(_col["at"]) if h == 1 else _gate_force[0]
		if t < at:
			return
		dust_hall = h
		_dust_warn = float(_col["warn_s"])
		_dust.falling = true
		_announce("O teto está cedendo! Corra para o norte!", 3.4, "boss")
		Sfx.ui(Sfx.BOSS)
		Cam.kick_in(get_tree(), 3.0)
		return
	var bounds := VictoryLayout.HALLS[dust_hall]
	if _dust_warn > 0.0:
		_dust_warn -= delta
		if _dust_warn <= 0.0:
			# Começa na borda sul, ou logo atrás do jogador que já subiu muito: a corrida é sempre curta e apertada.
			dust_y = minf(float(bounds.end.y) * 32.0, player.global_position.y + 620.0)
			_dust.global_position = Vector2(player.global_position.x, dust_y)
			_dust.on = true
		return
	var goal := float(bounds.position.y + 12) * 32.0
	dust_y = maxf(goal, dust_y - float(_col["speed"]) * delta)
	_dust.global_position = Vector2(player.global_position.x, dust_y)
	var row := int(ceilf(dust_y / 32.0 / float(BURY_STEP))) * BURY_STEP + BURY_LAG
	if row < bounds.end.y:
		_bury(row)
	_dust_tick -= delta
	if _dust_tick <= 0.0:
		_dust_tick = float(_col["tick_s"])
		_dust_hits(player)
	_rock_t -= delta
	if _rock_t <= 0.0 and dust_y > goal:
		_rock_t = float(_col["rock_every"])
		_drop_rock(player)
	var p := player.global_position
	if p.y > float(VictoryLayout.buried - 1) * 32.0:
		_sweep_player(player)
		return
	if dust_y <= goal:
		fallen[dust_hall] = 1
		_bury(bounds.position.y + 12 + 2)
		if p.y > float(VictoryLayout.buried - 1) * 32.0:
			_sweep_player(player)
		dust_hall = -1
		dust_y = INF
		_dust.settle()
		_rocks.clear()
		_announce("O salão de trás ficou soterrado", 2.6, "tide")


func _dust_hits(player: Node2D) -> void:
	if player.global_position.y > dust_y:
		dust_ticks += 1
		player.call("hurt_area", float(player.get("max_hp")) * float(_col["pct"]), "Desabamento")
	var horde := Combat.horde()
	if horde == null:
		return
	for i in horde.count:
		if horde.pos[i].y > dust_y + 40.0 and (horde.flags[i] & HordeSystem.FLAG_DEAD) == 0:
			horde.hurt(i, horde.hp[i] + 1.0, "Desabamento")


## Pedra do teto perto do caminho do jogador, com círculo de aviso.
func _drop_rock(player: Node2D) -> void:
	var lead := Vector2(player.get("velocity")) * float(_col["rock_warn"])
	var at := player.global_position + lead * Rng.elite.randf_range(0.3, 1.2) + Vector2(Rng.elite.randf_range(-150.0, 150.0), Rng.elite.randf_range(-120.0, 80.0))
	_rocks.add_circle(at, float(_col["rock_r"]), 0.0, float(_col["rock_warn"]), 0.18, float(player.get("max_hp")) * float(_col["rock_pct"]), Color("b8a898"))


## O entulho alcançou o jogador: ele é jogado para a frente do salão e perde vida, mas a run segue.
func _sweep_player(player: Node2D) -> void:
	swept += 1
	_moving = true
	player.call("hurt_area", float(player.get("max_hp")) * float(_col["lose"]), "Desabamento")
	if bool(player.get("down")):
		_moving = false
		return
	_announce("As pedras arrastaram você", 2.0, "boss")
	ScreenFade.play(get_tree(), 0.3, 0.25, 0.4, _land)


func _land() -> void:
	_moving = false
	var player := _player()
	if player == null or _stopped:
		return
	# Na frente das portas do norte, sempre chão livre.
	var h := VictoryLayout.hall
	var at := (Vector2(VictoryLayout.ROOM_X[h * 2], VictoryLayout.GATE_Y[h] + 5) + Vector2(0.5, 0.5)) * 32.0
	player.global_position = at
	player.set("velocity", Vector2.ZERO)
	get_tree().call_group("clearing_map", "warp_to", at)
