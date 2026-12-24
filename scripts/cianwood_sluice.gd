class_name CianwoodSluice
extends SiteEvent

## As comportas do dojo de Cianwood (plano docs/plans/2026-12-24-johto.md, J8; números em data/site_themes.json
## events.cianwood_sluice; terreno em CianwoodLayout). Dura a run toda, fora do calendário comum. A represa enche até três marcas.
## Puxar uma alavanca solta tudo no leito dela: um aviso percorre o leito, e então a frente desce, apanha quem está nele e arrasta para o
## mar. O jogador também é levado, mas sai de lado. Por que escolher: onde está a horda, o leito curto e rápido ou o longo que pega
## mais gente, e a carga presa no alto de cada um (baú, cura, cristais), que só uma cheia de duas marcas traz. Cheia demais, a represa
## transborda sozinha. Virada: as comportas quebram e a água alterna sem parar, cada vez mais depressa; a alavanca passa a antecipar.

const GROUP := "cianwood_sluice"
const ChestScript := preload("res://scripts/chest.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const BEDS := 2
const OVER := 100 ## na ponte: só passa quem a água já trazia
enum { DRY, WARN, FLOOD }
enum { CHEST, FRUIT, GEMS }

var surge: CianwoodSurge
var hud: CianwoodHud
var level := 1.0 ## marcas de água, 0 a 3
var phase := PackedInt32Array([DRY, DRY])
var clock := PackedFloat32Array([0, 0]) ## s que faltam do aviso; na cheia, s desde a abertura
var front := PackedFloat32Array([0, 0]) ## tiles da represa até a frente
var tail := PackedFloat32Array([0, 0]) ## e até o fim da água
var power := PackedFloat32Array([0, 0]) ## marcas gastas nesta cheia
var damp := PackedFloat32Array([0, 0]) ## quanto o fundo segue molhado, 0 a 1
var cargo := PackedInt32Array([CHEST, GEMS]) ## carga no alto; −1: a caminho ou por vir
var riding := PackedFloat32Array([-1, -1]) ## a carga na água, em tiles
var hold := 0.0 ## 0 a 1, a alavanca sendo puxada
var lever := -1
var turned := false
var next_bed := 0 ## na virada: o leito que vem sozinho
## Checks.
var floods := 0
var foe_hits := 0
var foe_drowned := 0
var hero_hits := 0
var landed := 0

var _fill_s := 9.0
var _brim_s := 16.0
var _warn_s := 1.5
var _hold_s := 0.55
var _hold_r2 := 3844.0
var _speed := PackedFloat32Array([15, 17])
var _long := PackedFloat32Array([0, 8, 14, 22])
var _hit := PackedFloat32Array([0, 0.5, 1.0, 1.6])
var _drag := 0.9
var _hero: Dictionary = {}
var _cargo: Dictionary = {}
var _twist: Dictionary = {}
var _brim := 0.0
var _auto := 0.0 ## s até a próxima cheia sozinha
var _gap := 15.0
var _load_t := PackedFloat32Array([0, 0])
var _loads := 0
var _chests := 0
var chests: Array[Node2D] = [] ## os que a água largou
var _struck := PackedByteArray([0, 0]) ## o jogador já apanhou desta cheia
var _cells := PackedByteArray() ## por tile do salão: trecho + 1 (0 fora do leito), mais OVER na ponte
var _wave := PackedInt32Array() ## por vaga da horda: a última cheia que a feriu
var _surge_no := PackedInt32Array([0, 0])
var _splash_t := 0.0
var _queue: Array[Vector2i] = []
var _tick := 0
var _stopped := false
var _told := 0
var _bed_v := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_fill_s = float(c["fill_s"])
	_brim_s = float(c["brim_s"])
	_warn_s = float(c["warn_s"])
	_hold_s = float(c["hold_s"])
	_hold_r2 = float(c["hold_r"]) * float(c["hold_r"])
	for i in BEDS:
		_speed[i] = float(c["speed"][i])
	for i in 4:
		_long[i] = float(c["long"][i])
		_hit[i] = float(c["foe_k"][i])
	_drag = float(c["drag"])
	_hero = c["hero"]
	_cargo = c["cargo"]
	_twist = c["twist"]
	_gap = float(_twist["every_s"])
	_wave.resize(1 << HordeSystem.SLOT_BITS)
	var h := CianwoodLayout.HALL
	_cells.resize(h.size.x * h.size.y)
	for y in h.size.y:
		for x in h.size.x:
			var t := h.position + Vector2i(x, y)
			_cells[y * h.size.x + x] = CianwoodLayout.seg(t) + 1 + (OVER if CianwoodLayout.bridge(t) else 0)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	surge = CianwoodSurge.new()
	host.add_child(surge)
	surge.setup(self)
	hud = CianwoodHud.new()
	add_child(hud)
	hud.setup(self)
	_floor(&"cian_house", CianwoodArt.HOUSE)
	_floor(&"cian_seg", CianwoodLayout.segs)
	_paint()


## O final começou (GymBattle): tudo que era do mapa sai.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	phase = PackedInt32Array([DRY, DRY])
	hold = 0.0
	lever = -1
	_queue.clear()
	for c in chests:
		if is_instance_valid(c):
			c.queue_free()
	chests.clear()
	if surge != null:
		surge.queue_free()
		surge = null
		hud.queue_free()
		hud = null
	damp = PackedFloat32Array([0, 0])
	_paint()


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or surge == null:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	_tick += 1
	_splash_t = maxf(0.0, _splash_t - delta)
	_fill(delta)
	_pull(delta, player.global_position)
	_load(delta)
	for b in BEDS:
		_flow(b, delta)
	if phase[0] == FLOOD or phase[1] == FLOOD:
		_sweep(delta)
		_carry_hero(delta, player)
	_turning(delta)
	_retile_step()
	_paint()


# ---------------------------------------------------------------- represa e alavancas

func busy() -> bool:
	return phase[0] == WARN or phase[1] == WARN


func _fill(delta: float) -> void:
	if phase[0] != DRY or phase[1] != DRY:
		return # a cachoeira toda desce pelo leito
	level = minf(3.0, level + delta / _fill_s)
	if turned or level < 3.0:
		return
	_brim += delta
	if _brim >= _brim_s:
		_announce("A represa transbordou!", 1.8, "tide")
		open(next_bed)
		next_bed = 1 - next_bed


## Marcas inteiras: é o que a alavanca solta.
func marks() -> int:
	return int(level + 0.001)


func _pull(delta: float, p: Vector2) -> void:
	var at := -1
	if marks() > 0:
		var best := _hold_r2
		for i in CianwoodLayout.LEVERS.size():
			var d := CianwoodLayout.lever_px(i).distance_squared_to(p)
			if d < best and phase[CianwoodLayout.LEVERS[i].z] == DRY:
				best = d
				at = i
	if at != lever:
		lever = at
		hold = 0.0
	if at < 0:
		return
	hold += delta / _hold_s
	if hold >= 1.0:
		var b := CianwoodLayout.LEVERS[at].z
		Sfx.at(Sfx.TEMPLE_CREAK, p)
		Parts.burst(get_tree(), Parts.SPARK, CianwoodLayout.lever_px(at) - Vector2(0, 34), 8, 130.0, -PI * 0.5, 2.2, Color("ecc460"), 2.0, 0.4)
		if turned:
			next_bed = 1 - b
			_auto = _gap
		open(b)


## Solta a represa no leito `b`: o aviso começa agora. Devolve se havia água.
func open(b: int) -> bool:
	if phase[b] != DRY:
		return false
	power[b] = maxf(1.0, marks())
	level = 0.0
	_brim = 0.0
	phase[b] = WARN
	clock[b] = _warn_s
	front[b] = 0.0
	tail[b] = 0.0
	_struck[b] = 0
	lever = -1
	hold = 0.0
	CianwoodLayout.pulled[b] = 1
	_redo(b)
	Sfx.ui(Sfx.FLOOD)
	if _told == 0:
		_told = 1
		_announce("Saia do leito com as setas acesas: a água desce por ele até o mar", 3.4)
	return true


func _flow(b: int, delta: float) -> void:
	damp[b] = maxf(0.0, damp[b] - delta * 0.12)
	if phase[b] == WARN:
		clock[b] -= delta
		if clock[b] <= 0.0:
			phase[b] = FLOOD
			clock[b] = 0.0
			floods += 1
			_surge_no[b] = floods
			Cam.kick_in(get_tree(), 2.0 + power[b])
			Sfx.ui(Sfx.SURGE)
		return
	if phase[b] != FLOOD:
		return
	damp[b] = 1.0
	clock[b] += delta
	front[b] = minf(CianwoodLayout.total[b], front[b] + _speed[b] * delta)
	if clock[b] * _speed[b] > _long[int(power[b])]:
		tail[b] += _speed[b] * delta
	if riding[b] >= 0.0:
		_ride(b)
	elif cargo[b] >= 0 and power[b] >= 2.0 and front[b] >= berth(b):
		riding[b] = berth(b)
	if tail[b] >= CianwoodLayout.total[b]:
		phase[b] = DRY
		CianwoodLayout.pulled[b] = 0
		_redo(b)


# ---------------------------------------------------------------- a cheia

func _cell(p: Vector2) -> int:
	var h := CianwoodLayout.HALL
	var x := floori(p.x / 32.0) - h.position.x
	var y := floori(p.y / 32.0) - h.position.y
	return _cells[y * h.size.x + x] if x >= 0 and y >= 0 and x < h.size.x and y < h.size.y else 0


## A água cobre este ponto?
func wet(p: Vector2) -> bool:
	var c := _cell(p)
	if c == 0 or c > OVER:
		return false
	var b := CianwoodLayout.bed_of[c - 1]
	if phase[b] != FLOOD:
		return false
	var s := CianwoodLayout.course(c - 1, p / 32.0).x
	return s <= front[b] and s >= tail[b]


## Leva a horda: quem a frente alcança apanha uma vez; quem está na água vai com ela; quem chega ao mar não volta.
func _sweep(delta: float) -> void:
	var horde := _horde()
	if horde == null:
		return
	var skip := HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE
	var i := horde.count - 1
	while i >= 0:
		var p := horde.pos[i]
		var c := _cell(p)
		if c == 0 or (horde.flags[i] & skip) != 0:
			i -= 1
			continue
		var slot := horde.handle[i] & HordeSystem.SLOT_MASK
		if c > OVER:
			c -= OVER
			if _wave[slot] == 0 or _wave[slot] != _surge_no[CianwoodLayout.bed_of[c - 1]]:
				i -= 1
				continue
		var b := CianwoodLayout.bed_of[c - 1]
		if phase[b] != FLOOD:
			i -= 1
			continue
		var g := CianwoodLayout.course(c - 1, p / 32.0)
		if g.x > front[b] or g.x < tail[b]:
			i -= 1
			continue
		var step := _speed[b] * delta
		if g.x >= CianwoodLayout.total[b] - 1.2:
			if _splash_t <= 0.0:
				_splash_t = 0.09
				surge.splash(p)
			foe_drowned += 1
			var numbers := DamageNumbers.enabled # muitos caem no mesmo ponto: o respingo basta
			DamageNumbers.enabled = false
			horde.hurt(i, horde.hp[i] + horde.shield[i] * 4.0 + 1.0, "Enxurrada")
			DamageNumbers.enabled = numbers
		else:
			# Recentra devagar, para fazer a curva com o leito.
			var mid := CianwoodLayout.at(b, g.x)
			var seg := CianwoodLayout.segs[c - 1]
			var pull := step * _drag * 32.0
			if seg.w >= 3.0: # na volta, o lado de dentro anda menos: ninguém passa à frente da água
				pull *= clampf(p.distance_to(Vector2(seg.x, seg.y) * 32.0) / (CianwoodLayout.BED * 16.0), 0.15, 1.0)
			var to := p + Vector2(g.y, g.z) * pull + (Vector2(mid.x, mid.y) - p) * minf(1.0, delta * 1.6)
			horde.pos[i] = to
			horde.stun[i] = maxf(horde.stun[i], 0.12) # rolando na água, não anda
			if _wave[slot] != _surge_no[b]: # uma pancada por cheia
				_wave[slot] = _surge_no[b]
				foe_hits += 1
				var k := _hit[int(power[b])]
				var numbers := DamageNumbers.enabled
				DamageNumbers.enabled = numbers and slot % 5 == 0 # a frente fere dezenas juntos: um número a cada cinco
				horde.hurt(i, horde.max_hp[i] * k, "Enxurrada")
				DamageNumbers.enabled = numbers
			elif (_tick + i) % 7 == 0:
				surge.wake(to)
		i -= 1


func _carry_hero(delta: float, player: Node2D) -> void:
	var p := player.global_position
	if not wet(p) or VioletRide.flies(player):
		return
	var c := _cell(p) - 1
	var b := CianwoodLayout.bed_of[c]
	var g := CianwoodLayout.course(c, p / 32.0)
	var map := get_tree().get_first_node_in_group("clearing_map")
	var to := p + Vector2(g.y, g.z) * float(_hero["push"]) * delta
	player.global_position = map.call("push_out", to, 12.0) if map != null else to
	if _struck[b] == 0:
		_struck[b] = 1
		hero_hits += 1
		player.call("hurt", float(player.get("max_hp")) * float(_hero["pct"]), "Enxurrada")
		surge.splash(p)


# ---------------------------------------------------------------- carga

func _load(delta: float) -> void:
	for b in BEDS:
		if cargo[b] >= 0 or riding[b] >= 0.0:
			continue
		_load_t[b] -= delta
		if _load_t[b] <= 0.0 and phase[b] == DRY:
			_loads += 1
			var kind := _loads % 3
			cargo[b] = kind if kind != CHEST or _chests < int(_cargo["chests"]) else GEMS


## Onde a carga espera, em tiles da represa.
func berth(b: int) -> float:
	return float(_cargo["at"][b])


## Distância em que a água encosta na margem de chegada.
func _landing(b: int) -> float:
	return float(_cargo["land"][b])


func _ride(b: int) -> void:
	riding[b] = front[b] - 1.4
	if riding[b] < _landing(b):
		return
	riding[b] = -1.0
	_load_t[b] = float(_cargo["back_s"])
	var kind := cargo[b]
	cargo[b] = -1
	landed += 1
	var host := get_tree().get_first_node_in_group("world")
	var t: Vector2i = CianwoodLayout.LANDING[b]
	var at := Vector2(t) * 32.0 + Vector2(16, 24)
	surge.toss(CianwoodLayout.at(b, _landing(b)), at, kind)
	match kind:
		CHEST:
			_chests += 1
			var chest := Node2D.new()
			chest.set_script(ChestScript)
			host.add_child(chest)
			chest.call("setup", ChestScript.BIG, t)
			chests.append(chest)
		FRUIT:
			Wild.drop_item(host, "heal", at)
			Wild.drop_item(host, "heal", at + Vector2(44, 10))
		GEMS:
			var n := int(_cargo["gems"])
			for k in n:
				Wild.drop_gem(host, at + Vector2.from_angle(TAU * k / n) * (18.0 + 22.0 * (k % 2)), int(_cargo["xp"]))


# ---------------------------------------------------------------- virada

func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


func _turning(delta: float) -> void:
	var time := float(_run.get("time"))
	if not turned:
		if time >= float(_twist["at"]) and (not _any_boss() or time >= float(_twist["at"]) + float(_twist["wait_s"])):
			turned = true
			level = 3.0
			_auto = 3.0
			_announce("AS COMPORTAS QUEBRARAM! A água desce sozinha, um leito de cada vez", 4.2, "boss")
			Sfx.ui(Sfx.TEMPLE_CREAK)
			Cam.kick_in(get_tree(), 5.0)
		return
	if float(_run.get("run_s")) - time < 6.0:
		return
	_auto -= delta
	if _auto <= 0.0 and phase[next_bed] == DRY and not busy():
		_gap = maxf(float(_twist["least_s"]), _gap * float(_twist["faster"]))
		_auto = _gap
		level = maxf(level, 2.0)
		open(next_bed)
		next_bed = 1 - next_bed


## s até a próxima cheia sozinha (−1: ninguém sabe).
func due() -> float:
	return maxf(0.0, _auto) if turned else (_brim_s - _brim if level >= 3.0 else -1.0)


# ---------------------------------------------------------------- tela

func _redo(b: int) -> void:
	for i in CianwoodLayout.LEVERS.size():
		var v := CianwoodLayout.LEVERS[i]
		if v.z == b and not _queue.has(Vector2i(v.x >> 4, v.y >> 4)):
			_queue.append(Vector2i(v.x >> 4, v.y >> 4))


func _retile_step() -> void:
	if _queue.is_empty() or _tick % 3 != 0: # refazer um pedaço custa uns 3 ms
		return
	var c: Vector2i = _queue.pop_back()
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and map.has_method("retile"):
		map.call("retile", Rect2i(c * 16, Vector2i(16, 16)))


## Estado do leito para o piso: frente e fim da água (tiles), aviso (0 a 1; 0 sem) e fundo molhado.
func _paint() -> void:
	for b in BEDS:
		var warn := 0.0
		if phase[b] == WARN:
			warn = clampf(1.0 - clock[b] / _warn_s, 0.02, 1.0)
		_bed_v[b] = Vector4(front[b], tail[b], warn, damp[b]) if phase[b] != DRY else Vector4(-1, -1, 0, damp[b])
	_floor(&"cian_bed", _bed_v)
	_floor(&"cian_level", -1.0 if turned else level)


func _floor(name_: StringName, value: Variant) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map != null and map.has_method("set_tower"):
		map.call("set_tower", name_, value)
