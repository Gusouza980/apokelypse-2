class_name OlivineBeacon
extends SiteEvent

## O farol do Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9; números em data/site_themes.json events.olivine_beacon;
## planta em OlivineLayout, luz em OlivineLight). Dura a run toda, fora do calendário comum. A lanterna solta dois fachos opostos, que
## param num rumo por alguns segundos e giram 45 graus. Todo espelho que recebe luz a solta pela seta dele, um nível mais forte, e a
## luz concentrada queima a horda. O jogador vira o espelho andando contra ele: a seta aponta para onde ele empurra, e o caminho
## inteiro aparece tracejado antes. No facho cru o Aço reflete: leva menos dano e devolve um tiro anunciado; quando o facho sai, a
## guarda dele fica aberta. Barcos chamam numa janela: levar a luz até ela traz carga. Virada: o Ampharos adoece e a lanterna apaga
## de tempos em tempos; só as correntes de espelhos já alinhadas seguem acesas. O barco do remédio traz a lanterna forte de volta.
## A luz nunca fere o jogador. Aqui moram as regras; o desenho é do OlivineBeamView, do OlivineMarks, das vistas e do OlivineHud.

const GROUP := "olivine_beacon"
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const ChestScript := preload("res://scripts/chest.gd")
const GOLD := Color("ffe08a")
const FOOT := Vector2(0, -6) ## meio da base do espelho
const PHASES := 16 ## cada inimigo é testado contra a luz a cada 16 passos
const REACH := 1000.0 ## só a horda a menos disto do jogador é testada
const CHARGERS := 3 ## tiros refletidos sendo anunciados ao mesmo tempo
const PORT_ROOM := 60.0
## Bando do apagão: a primeira destas espécies que estiver no elenco.
const PACK: Array[int] = [81, 100, 179, 82, 205]
enum { AWAY, CALLING, LEAVING, SERVED } ## barco

## Quem mexe no dano da horda agora (HordeSystem.hurt); null fora do ginásio.
static var live: OlivineBeacon

var light := OlivineLight.new()
var lamp := OlivineLamp.new()
var grip := OlivineGrip.new()
var raw_half := 28.0
var gold_half := 24.0
var version := 0 ## sobe a cada traçado novo
var turned := false ## a virada já veio
var dark := 0.0 ## s que faltam de apagão
var dim := 0.0 ## 0 acesa .. 1 apagada, em degraus (desenho)
var bright := 0.0 ## s que faltam de lanterna forte
var ship := AWAY
var port := -1
var ship_t := 0.0
var ship_len := 1.0
var ship_k := 0.0 ## luz já entregue, 0 a 1
var medicine := false
## Aço no facho: por vaga da horda, quem é, até quando a guarda está aberta e o último passo em que o facho o tocou.
var steel_own := PackedInt32Array()
var steel_open := PackedFloat32Array()
var steel_lit := PackedFloat32Array()
## Tiros sendo anunciados: handle, s que faltam e rumo travado.
var charge_h := PackedInt32Array()
var charge_t := PackedFloat32Array()
var charge_d := PackedVector2Array()
var charge_len := 0.8
var now := 0.0 ## relógio próprio
## Checks.
var burned_n := 0
var shots_n := 0
var served_n := 0
var cured_n := 0
var darks_n := 0

var _c: Dictionary = {}
var _tick := 0
var _foe_k := PackedFloat32Array()
var _boss_k := 0.0
var _guard := 0.55
var _open := 1.4
var _open_s := 3.0
var _shot_dmg := 10.0
var _shot_cd := 0.0
var _kept := PackedInt32Array()
var _lit_left := 3
var _next_ship := 45.0
var _ships := 0
var _stopped := false
var _built := false
var _nodes: Array[Node] = []
var _chests: Array[Node] = []
var _hud: OlivineHud


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	live = self
	_c = c
	raw_half = float(c["lamp"]["raw_half"])
	gold_half = float(c["burn"]["gold_half"])
	for v: float in c["burn"]["foe_k"]:
		_foe_k.append(v)
	_boss_k = float(c["burn"]["boss_k"])
	var st: Dictionary = c["steel"]
	_guard = float(st["guard"])
	_open = float(st["open"])
	_open_s = float(st["open_s"])
	charge_len = float(st["charge_s"])
	_shot_dmg = float(st["dmg"]) * float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat)
	_next_ship = float(c["ship"]["first"])
	_lit_left = int(c["sick"]["lit"])
	steel_own.resize(HordeSystem.SLOT_MASK + 1)
	steel_own.fill(-1)
	steel_open.resize(steel_own.size())
	steel_lit.resize(steel_own.size())
	light.setup(PackedVector2Array(OlivineLayout.MIRRORS), PackedInt32Array(OlivineLayout.FACING), OlivineLayout.inside)
	lamp.setup(c["lamp"], 1)
	grip.setup(light, c["mirror"], FOOT)
	retrace()
	_hud = OlivineHud.new()
	_hud.name = "OlivineHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _exit_tree() -> void:
	if live == self:
		live = null


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	_floor(&"oliv_house", OlivineArt.HOUSE)
	_floor(&"oliv_rose", OlivineArt.ROSE)
	_floor(&"oliv_dark", 0.0)
	var beams := OlivineBeamView.new()
	var marks := OlivineMarks.new()
	var lens := OlivineLampView.new()
	var boat := OlivineShip.new()
	for n: Node2D in [beams, marks, lens, boat]:
		host.add_child(n)
		n.call("setup", self)
		_nodes.append(n)
	for m in light.at.size():
		var v := OlivineMirrorView.new()
		host.add_child(v)
		v.setup(self, m)
		_nodes.append(v)
	_built = true


## O final começou (GymBattle): tudo que era do farol sai do mapa.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	if live == self:
		live = null
	light.clear()
	grip.drop()
	ship = AWAY
	charge_h.clear()
	charge_t.clear()
	charge_d.clear()
	for list: Array in [_nodes, _chests]:
		for n: Variant in list:
			if is_instance_valid(n):
				(n as Node).queue_free()
		list.clear()
	_floor(&"oliv_dark", 0.0)
	_hud.visible = false


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _floor(key: StringName, value: Variant) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map != null:
		map.call("set_tower", key, value)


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
	var sick: Dictionary = _c["sick"]
	if not turned and time >= float(sick["at"]) and (not _any_boss() or time >= float(sick["at"]) + float(sick["wait_s"])):
		turn()
	_lamp_tick(delta)
	_mirror_tick(delta, player)
	_burn(player.global_position, delta)
	_steel_tick(delta, player)
	_ship_tick(delta, time, player)


func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


# ---------------------------------------------------------------- lanterna

## Refaz os trechos de luz: os dois fachos opostos, ou, no apagão, só as correntes guardadas.
func retrace() -> void:
	version += 1
	light.clear()
	if lamp.swing > 0.0:
		return
	if dark > 0.0:
		for m in _kept:
			light.shine_from(m, 1)
		return
	light.shine(lamp.bearing)
	light.shine((lamp.bearing + 4) % 8)


func _lamp_tick(delta: float) -> void:
	bright = maxf(0.0, bright - delta)
	var want := 1.0 if dark > 0.0 else 0.0
	if dim != want:
		dim = move_toward(dim, want, delta / 0.8)
		_floor(&"oliv_dark", floorf(dim * 5.0) / 5.0)
	if dark > 0.0:
		dark -= delta
		if dark <= 0.0:
			dark = 0.0
			_kept.clear()
			_lit_left = int(_c["sick"]["lit"])
			lamp.hold = false
			lamp.rest()
			Sfx.ui(Sfx.CONFIRM)
			retrace()
		return
	match lamp.tick(delta):
		OlivineLamp.WARN:
			Sfx.at(Sfx.CLICK, Vector2.ZERO)
		OlivineLamp.STOP:
			retrace()
		OlivineLamp.SWING:
			if turned and bright <= 0.0:
				_lit_left -= 1
				if _lit_left <= 0:
					lamp.rest()
					blackout()
					return
			retrace()


# ---------------------------------------------------------------- espelhos

func _mirror_tick(delta: float, player: Node2D) -> void:
	if grip.tick(delta, player, version):
		mirror_turned(grip.near)


func turn_mirror(m: int, d: int) -> void:
	light.dir[m] = d
	mirror_turned(m)


func mirror_turned(m: int) -> void:
	retrace()
	Sfx.at(Sfx.TEMPLE_CREAK, light.at[m])
	Parts.burst(get_tree(), Parts.SPARK, light.at[m] + Vector2(0, -50), 7, 150.0, float(light.dir[m]) * PI / 4.0, 1.0, GOLD, 3.0, 0.35)


# ---------------------------------------------------------------- horda na luz

## Uma fatia da horda por passo: a luz concentrada queima; o facho cru marca o Aço. Queimar é contínuo: sem número por batida, e a
## piscada do acerto só uma vez a cada duas (a barra de vida já mostra).
func _burn(eye: Vector2, delta: float) -> void:
	var horde := _horde()
	if horde == null or light.from.is_empty():
		return
	var secs := delta * float(PHASES)
	var k_all := float(_c["sick"]["cure_k"]) if bright > 0.0 else 1.0
	var numbers := DamageNumbers.enabled
	DamageNumbers.enabled = false
	var still := (_tick / PHASES) % 2 == 1
	for i in range(horde.count - 1 - (_tick + horde.count) % PHASES, -1, -PHASES):
		if (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0 or eye.distance_squared_to(horde.pos[i]) > REACH * REACH:
			continue
		var lv := light.lit(horde.pos[i] + FOOT, raw_half, gold_half)
		if lv < 0:
			continue
		if lv == 0:
			if (horde.flags[i] & HordeSystem.FLAG_STEEL) != 0:
				_shine(horde, i, eye)
			continue
		burned_n += 1
		horde.hurt(i, maxf(1.0, horde.max_hp[i] * _foe_k[lv - 1] * secs * k_all), "Luz do farol")
		if still:
			horde.flash[i] = 0.0
	DamageNumbers.enabled = numbers
	if _tick % 15 == 0:
		for body in Combat.enemy_nodes():
			var lv := light.lit(body.global_position + FOOT, raw_half, gold_half)
			if lv > 0:
				body.call("hurt", float(body.get("max_hp")) * _boss_k * float(lv) * 0.25 * k_all, "Luz do farol")


## Aço no facho cru: brilha e, se há vaga, começa a devolver um tiro.
func _shine(horde: HordeSystem, i: int, eye: Vector2) -> void:
	var own := horde.handle[i]
	var slot := own & HordeSystem.SLOT_MASK
	steel_own[slot] = own
	steel_lit[slot] = now
	steel_open[slot] = now + _open_s
	if _shot_cd > 0.0 or charge_h.size() >= CHARGERS or charge_h.has(own):
		return
	var st: Dictionary = _c["steel"]
	var d := eye.distance_to(horde.pos[i])
	if d < float(st["near"]) or d > float(st["far"]):
		return
	charge_h.append(own)
	charge_t.append(charge_len)
	charge_d.append(horde.pos[i].direction_to(eye))
	_shot_cd = float(st["every_s"])


## Fator do dano que o inimigo leva (HordeSystem.hurt): menos com o facho nele, mais com a guarda aberta.
func guard(own: int) -> float:
	var slot := own & HordeSystem.SLOT_MASK
	if steel_own[slot] != own or steel_open[slot] <= now:
		return 1.0
	return _guard if now - steel_lit[slot] < 0.35 else _open


func _steel_tick(delta: float, player: Node2D) -> void:
	_shot_cd = maxf(0.0, _shot_cd - delta)
	var horde := _horde()
	for k in range(charge_h.size() - 1, -1, -1):
		var i := horde.index_of(charge_h[k]) if horde != null else -1
		if i >= 0:
			charge_t[k] -= delta
			if charge_t[k] > charge_len * 0.45: # depois disto o rumo não muda mais: dá para sair da linha
				charge_d[k] = horde.pos[i].direction_to(player.global_position)
			if charge_t[k] > 0.0:
				continue
			shots_n += 1
			horde.shots.add(horde.pos[i] + Vector2(0, -12), charge_d[k], _shot_dmg, GOLD, Stats.SPECIAL, Mastery.type_index("steel"))
			horde.shots.vel[horde.shots.count - 1] *= float(_c["steel"]["slow"])
			Sfx.at(Sfx.SHINY, horde.pos[i])
		charge_h.remove_at(k)
		charge_t.remove_at(k)
		charge_d.remove_at(k)


# ---------------------------------------------------------------- barcos

func _ship_tick(delta: float, time: float, player: Node2D) -> void:
	match ship:
		AWAY:
			if time >= _next_ship and not _any_boss():
				call_ship(_pick_port(player.global_position))
		CALLING:
			ship_t -= delta
			if port_lit():
				ship_k += delta / float(_c["ship"]["hold_s"])
				if ship_k >= 1.0:
					_serve(player)
					return
			if ship_t <= 0.0:
				_leave(LEAVING)
		_:
			ship_t -= delta
			if ship_t <= 0.0:
				ship = AWAY
				port = -1


func _leave(how: int) -> void:
	ship = how
	ship_t = 3.0
	ship_len = 3.0
	_next_ship = float(_run.get("time")) + float(_c["ship"]["every_s"]) * (0.6 if turned else 1.0)


## A janela mais perto, que não seja a de agora nem a última; a primeira é a do norte ou a do sul, a um espelho da lanterna.
func _pick_port(p: Vector2) -> int:
	if _ships == 0:
		return 0 if p.y < 0.0 else 3
	var best := 0
	var least := INF
	for i in OlivineLayout.PORTS.size():
		var q := OlivineLayout.PORTS[i]
		var d := p.distance_to(Vector2(q.x, q.y)) + Rng.elite.randf() * 500.0
		if i != port and d > 380.0 and d < least:
			least = d
			best = i
	return best


func call_ship(i: int) -> void:
	port = i
	_ships += 1
	ship = CALLING
	ship_len = float(_c["ship"]["stay_s"])
	ship_t = ship_len
	ship_k = 0.0
	medicine = turned
	Sfx.ui(Sfx.TEMPLE_BELL)
	_announce("O barco do remédio chama! Leve a luz à janela" if medicine else "Um barco chama! Leve a luz à janela dele", 2.8)


func port_at() -> Vector2:
	return Vector2(OlivineLayout.PORTS[port].x, OlivineLayout.PORTS[port].y)


## A luz concentrada atravessa a janela do barco?
func port_lit() -> bool:
	if port < 0:
		return false
	var at := port_at()
	for k in light.from.size():
		if light.into[k] < 0 and light.power[k] > 0 and light.way[k] == int(OlivineLayout.PORTS[port].z) and light.to[k].distance_squared_to(at) < PORT_ROOM * PORT_ROOM:
			return true
	return false


func _serve(player: Node2D) -> void:
	var c: Dictionary = _c["ship"]
	served_n += 1
	var at := port_at() - OlivineLayout.heading(int(OlivineLayout.PORTS[port].z)) * 150.0
	_leave(SERVED)
	Sfx.ui(Sfx.LEVELUP)
	player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(c["heal"])))
	SiteBoon.grant("", 0.0, float(c["boon"]), float(c["boon_s"]), "CARGA")
	var chest := Node2D.new()
	chest.set_script(ChestScript)
	get_tree().get_first_node_in_group("world").add_child(chest)
	chest.call("setup", ChestScript.SMALL, Vector2i((at / 32.0).floor()))
	_chests.append(chest)
	Parts.burst(get_tree(), Parts.SPARK, at, 16, 220.0, -PI * 0.5, TAU, GOLD, 4.0, 0.6)
	if medicine:
		cure()
	else:
		_announce("Barco guiado! Dano +%d%% e carga na janela" % int(float(c["boon"]) * 100.0), 2.2)


# ---------------------------------------------------------------- virada

func turn() -> void:
	turned = true
	_lit_left = 1
	_next_ship = minf(_next_ship, float(_run.get("time")) + 14.0)
	Sfx.ui(Sfx.QUAKE)
	Cam.rumble_in(get_tree(), 2.5, 0.7)
	_announce("O AMPHAROS ADOECEU! Dois espelhos alinhados seguem acesos no escuro", 4.2, "boss")


## A lanterna apaga: ficam as correntes de dois espelhos ou mais que ela alimentava, e um bando chega no escuro.
func blackout() -> void:
	darks_n += 1
	_kept.clear()
	for k in light.from.size():
		if light.power[k] == 1 and light.into[k] >= 0:
			for m in light.at.size():
				if light.at[m] == light.from[k]:
					_kept.append(m)
	dark = float(_c["sick"]["dark_s"])
	lamp.hold = true
	retrace()
	Sfx.ui(Sfx.RIFT)
	var horde := _horde()
	var player := _player()
	if horde == null:
		return
	var sid := -1
	for dex in PACK:
		if sid < 0:
			sid = horde.species_index(dex)
	var n := int(_c["sick"]["pack"])
	var turn_ := Rng.elite.randf() * TAU
	for k in n:
		var at := player.global_position + Vector2.from_angle(turn_ + 0.16 * float(k)) * (430.0 + 26.0 * float(k % 3))
		if OlivineLayout.inside(at) and not Obstacles.blocks(at, 16.0):
			horde.spawn(maxi(sid, 0), at, 1.0)


func cure() -> void:
	cured_n += 1
	bright = float(_c["sick"]["cure_s"])
	if dark > 0.0:
		dark = 0.001
	Sfx.ui(Sfx.EVOLVE)
	_announce("REMÉDIO ENTREGUE! A lanterna brilha forte", 2.6)


# ---------------------------------------------------------------- para o HUD

func alert() -> bool:
	return ship == CALLING
