class_name MahoganyCold
extends SiteEvent

## O frio da casa do Pryce (plano docs/plans/2026-12-24-johto.md, J11; números em data/site_themes.json events.mahogany_cold; planta em
## MahoganyLayout). Dura a run toda, fora do calendário comum. Quem para gela (MahoganyShell); quem volta a andar com a casca feita a
## estilhaça, e o estouro congela a horda em volta em blocos que depois se partem. Os fogareiros derretem a casca e curam um pouco,
## enquanto a lenha dura; em volta deles a neve virou poça, e o estouro que alcança uma poça a congela inteira com quem estiver nela, à
## custa do fogo. A casca cheia também parte os blocos com carga. Virada: os geradores da Equipe Rocket estouram e rajadas anunciadas
## apagam parte dos fogos; no vento a casca cresce mesmo andando e estoura sozinha.

const GROUP := "mahogany_cold"
const ChestScript := preload("res://scripts/chest.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const SNOW := Color("e4eef6")
const DIRS: Array[Vector2] = [Vector2(1, 0), Vector2(0.7071, 0.7071), Vector2(-0.7071, 0.7071), Vector2(-1, 0), Vector2(-0.7071, -0.7071), Vector2(0.7071, -0.7071)]
enum { CALM, WARN, BLOW }
const SNAPS := 8 ## blocos que se partem por tique: em cascata, sem 200 mortes no mesmo quadro (46 ms medidos)

var shell := MahoganyShell.new()
var frost: MahoganyFrost
var hud: MahoganyHud
var fuel := PackedFloat32Array() ## s de lenha de cada fogareiro
var out := PackedFloat32Array() ## s até reacender sozinho; 0: aceso
var ice := PackedFloat32Array() ## 1 quando a poça congela, cai a 0
var turned := false
var gust := CALM
var gust_t := 0.0
var chests: Array[Node2D] = []
## Checks.
var frozen_n := 0
var broken_n := 0
var pools := 0
var gusts := 0
var healed := 0.0

var _c: Dictionary = {}
var _hit := PackedFloat32Array([0, 0, 0.3, 0.55])
var _foe_s := 2.4
var _snap_k := 0.4
var _boss_k := 0.012
var _fuel_s := 10.0
var _heal := 0.012
var _relight_s := 20.0
var _touch_s := 0.6
var _touch := PackedFloat32Array()
var _lamps := PackedVector4Array()
var _held := PackedInt32Array() ## handles da horda em bloco, na ordem de frost.iced_at
var _slot_of := PackedByteArray() ## por vaga da horda: 1 em bloco
var _queue: Array[Vector2i] = []
var _tick := 0
var _stopped := false
var _told := 0
var _shape := -1


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	shell.setup(c["shell"])
	var b: Dictionary = c["burst"]
	_hit[2] = float(b["foe_k"][0])
	_hit[3] = float(b["foe_k"][1])
	_foe_s = float(b["foe_s"])
	_snap_k = float(b["snap_k"])
	_boss_k = float(b["boss_k"])
	var h: Dictionary = c["hearth"]
	_fuel_s = float(h["fuel_s"])
	_heal = float(h["heal_per_s"])
	_relight_s = float(h["relight_s"])
	_touch_s = float(h["touch_s"])
	var n := MahoganyLayout.HEARTHS.size()
	fuel.resize(n)
	fuel.fill(_fuel_s)
	out.resize(n)
	ice.resize(n)
	_touch.resize(n)
	_lamps.resize(n)
	_held.resize(MahoganyFrost.ICED)
	_slot_of.resize(HordeSystem.SLOT_MASK + 1)
	hud = MahoganyHud.new()
	hud.name = "MahoganyHud"
	add_child(hud)
	hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	frost = MahoganyFrost.new()
	frost.name = "MahoganyFrost"
	host.add_child(frost)
	var feet := PackedVector2Array()
	for i in out.size():
		feet.append(MahoganyLayout.hearth_px(i))
	frost.setup(shell, feet, 20.0, host)
	frost.burst_r[2] = float(_c["burst"]["r"][0])
	frost.burst_r[3] = float(_c["burst"]["r"][1])
	_floor(&"maho_house", MahoganyArt.HOUSE)
	_paint()


## O final começou (GymBattle): tudo que era da casa sai do mapa.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	shell.drop()
	gust = CALM
	_queue.clear()
	for ch in chests:
		if is_instance_valid(ch):
			ch.queue_free()
	chests.clear()
	if frost != null:
		frost.queue_free()
		frost = null
	hud.visible = false


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or frost == null:
		return
	var player := _player()
	if not playing() or player == null:
		return
	if bool(player.get("down")):
		shell.drop()
		return
	_tick += 1
	var p := player.global_position
	var warm := _tend(delta, player)
	if _shape != int(player.get("species")):
		_shape = int(player.get("species"))
		shell.tough = MahoganyShell.is_tough(player)
	shell.tick(delta, player, warm, gust == BLOW)
	_shell_event(player)
	_thaw(delta)
	_turning(delta, p)
	_retile_step()
	_paint()


# ---------------------------------------------------------------- casca

func _shell_event(player: Node2D) -> void:
	var p := player.global_position
	match shell.event:
		MahoganyShell.GROW:
			if shell.stage >= 2:
				Sfx.ui(Sfx.TEMPLE_CREAK if shell.stage == 3 else Sfx.SELECT)
			if _told == 0 and shell.stage == 2:
				_told = 1
				_announce("Quem para, congela. Ande com a casca feita: ela estoura e congela a horda", 4.0)
		MahoganyShell.SHED:
			shatter(p, shell.shed)
		MahoganyShell.FROZEN:
			Sfx.ui(Sfx.BREAK)
			Cam.kick_in(get_tree(), 5.0)
			Parts.burst(get_tree(), Parts.DUST, p, 12, 120.0, -PI * 0.5, TAU, SNOW, 7.0, 0.5)
			_announce("Congelado! Debata-se para se soltar", 1.6)
		MahoganyShell.THAW:
			Sfx.ui(Sfx.BREAK)
			frost.burst(p, 60.0)
			player.call("grace", 0.8)


## O estouro da casca: gela a horda no alcance, congela as poças que ele toca e, cheio, parte os blocos com carga.
func shatter(p: Vector2, stage: int) -> void:
	var r := frost.radius_of(stage)
	frost.burst(p, r)
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 3.0 if stage == 2 else 6.0)
	Parts.burst(get_tree(), Parts.DUST, p, 14, r * 1.6, -PI * 0.5, TAU, SNOW, 8.0, 0.5)
	freeze_in(p, r, _hit[stage])
	for i in out.size():
		if out[i] <= 0.0 and MahoganyLayout.hearth_px(i).distance_squared_to(p) < pow(r + float(_c["hearth"]["reach"]), 2.0):
			_freeze_pool(i)
	if stage < 3:
		return
	for i in MahoganyLayout.LOOT.size():
		if (MahoganyLayout.opened >> i) & 1 == 0 and MahoganyLayout.loot_px(i).distance_squared_to(p) < pow(r + 40.0, 2.0):
			_open(i)


func _freeze_pool(i: int) -> void:
	var at := MahoganyLayout.hearth_px(i)
	pools += 1
	ice[i] = 1.0
	put_out(i)
	frost.burst(at, MahoganyLayout.WARM_R)
	Sfx.at(Sfx.BREAK, at)
	freeze_in(at, MahoganyLayout.WARM_R, _hit[3])
	if _told == 1:
		_told = 2
		_announce("A poça congelou inteira, com quem estava nela! O fogo volta se você chegar perto", 3.6)


## Todos da horda em `r` px de `at` viram bloco de gelo e apanham `k` da vida.
func freeze_in(at: Vector2, r: float, k: float) -> void:
	var horde := _horde()
	if horde == null:
		return
	var numbers := DamageNumbers.enabled
	var r2 := r * r
	for i in range(horde.count - 1, -1, -1):
		if (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0 or horde.pos[i].distance_squared_to(at) > r2:
			continue
		var slot := horde.handle[i] & HordeSystem.SLOT_MASK
		if _slot_of[slot] == 0 and frost.iced < MahoganyFrost.ICED:
			_slot_of[slot] = 1
			_held[frost.iced] = horde.handle[i]
			frost.iced_at[frost.iced] = horde.pos[i]
			frost.iced_t[frost.iced] = _foe_s
			frost.iced += 1
			frozen_n += 1
		horde.stun_for(i, _foe_s)
		DamageNumbers.enabled = numbers and slot % 5 == 0 # dezenas de uma vez: um número a cada cinco
		horde.hurt(i, horde.max_hp[i] * k, "Casca de gelo")
	DamageNumbers.enabled = numbers
	for body in Combat.enemy_nodes():
		if body.global_position.distance_squared_to(at) < pow(r + 24.0, 2.0) and body.has_method("hurt"):
			body.call("hurt", float(body.get("max_hp")) * _boss_k, "Casca de gelo")


## Os blocos da horda: seguem quem está dentro e se partem no fim, com o resto do dano.
func _thaw(delta: float) -> void:
	var horde := _horde()
	if horde == null or frost.iced == 0:
		return
	var numbers := DamageNumbers.enabled
	var left := SNAPS
	for k in range(frost.iced - 1, -1, -1):
		var i := horde.index_of(_held[k])
		frost.iced_t[k] -= delta
		if i >= 0 and (frost.iced_t[k] > 0.0 or left == 0):
			frost.iced_at[k] = horde.pos[i]
			continue
		if i >= 0:
			left -= 1
			broken_n += 1
			DamageNumbers.enabled = numbers and k % 5 == 0
			if k % 4 == 0:
				Parts.burst(get_tree(), Parts.DEBRIS, horde.pos[i], 4, 130.0, -PI * 0.5, 2.6, Color("a4e0ea"), 4.0, 0.5, horde.pos[i].y + 4.0)
			horde.hurt(i, horde.max_hp[i] * _snap_k, "Gelo partido")
		_slot_of[_held[k] & HordeSystem.SLOT_MASK] = 0
		frost.iced -= 1
		_held[k] = _held[frost.iced]
		frost.iced_at[k] = frost.iced_at[frost.iced]
		frost.iced_t[k] = frost.iced_t[frost.iced]
	DamageNumbers.enabled = numbers


func _open(i: int) -> void:
	MahoganyLayout.opened |= 1 << i
	var l := MahoganyLayout.LOOT[i]
	var at := MahoganyLayout.loot_px(i)
	_queue.append(Vector2i(l.x >> 4, l.y >> 4))
	Sfx.at(Sfx.BREAK, at)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 16, 260.0, -PI * 0.5, 2.8, Color("a4e0ea"), 6.0, 0.8, at.y + 8.0)
	var host := get_tree().get_first_node_in_group("world")
	match l.z:
		MahoganyLayout.CHEST:
			var chest := Node2D.new()
			chest.set_script(ChestScript)
			host.add_child(chest)
			chest.call("setup", ChestScript.BIG, Vector2i(l.x, l.y))
			chests.append(chest)
		MahoganyLayout.FRUIT:
			Wild.drop_item(host, "heal", at)
			Wild.drop_item(host, "heal", at + Vector2(-44, 14))
		MahoganyLayout.GEMS:
			var n := int(_c["gems"])
			for k in n:
				Wild.drop_gem(host, at + Vector2.from_angle(TAU * k / n) * (18.0 + 22.0 * (k % 2)), int(_c["xp"]))


# ---------------------------------------------------------------- fogareiros

## Lenha, calor e reacender. Devolve se o jogador está no calor.
func _tend(delta: float, player: Node2D) -> bool:
	var p := player.global_position
	var warm := false
	for i in out.size():
		ice[i] = maxf(0.0, ice[i] - delta / _foe_s)
		var near := MahoganyLayout.hearth_px(i).distance_squared_to(p) < MahoganyLayout.WARM_R * MahoganyLayout.WARM_R
		if out[i] > 0.0:
			out[i] -= delta
			_touch[i] = _touch[i] + delta if near and ice[i] <= 0.0 and gust != BLOW else 0.0
			if _touch[i] >= _touch_s or out[i] <= 0.0:
				light(i)
			continue
		if not near:
			fuel[i] = minf(_fuel_s, fuel[i] + delta * 0.5)
			continue
		warm = true
		fuel[i] -= delta
		var hp := float(player.get("hp"))
		var top := float(player.get("max_hp"))
		if hp < top:
			var plus := minf(top - hp, top * _heal * delta)
			healed += plus
			player.set("hp", hp + plus)
		if fuel[i] <= 0.0:
			put_out(i)
	return warm


func light(i: int) -> void:
	out[i] = 0.0
	ice[i] = 0.0
	_touch[i] = 0.0
	fuel[i] = _fuel_s
	var at := MahoganyLayout.hearth_px(i)
	Sfx.at(Sfx.SELECT, at)
	Parts.burst(get_tree(), Parts.SPARK, at - Vector2(0, 14), 8, 110.0, -PI * 0.5, 2.0, Color("ffc04c"), 2.0, 0.4)


func put_out(i: int) -> void:
	out[i] = _relight_s
	_touch[i] = 0.0
	var at := MahoganyLayout.hearth_px(i)
	Parts.burst(get_tree(), Parts.DUST, at - Vector2(0, 16), 8, 70.0, -PI * 0.5, 1.4, SNOW, 9.0, 0.9)


# ---------------------------------------------------------------- virada

func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


func _turning(delta: float, p: Vector2) -> void:
	var c: Dictionary = _c["gust"]
	var time := float(_run.get("time"))
	if not turned:
		if time >= float(c["at"]) and (not _any_boss() or time >= float(c["at"]) + float(c["wait_s"])):
			turn()
		return
	gust_t -= delta
	match gust:
		CALM:
			if gust_t <= 0.0 and float(_run.get("run_s")) - time > float(c["warn_s"]) + float(c["blow_s"]) + 3.0:
				gust = WARN
				gust_t = float(c["warn_s"])
				frost.wind = DIRS[Rng.elite.randi() % DIRS.size()]
				Sfx.ui(Sfx.WIND_GUST)
				gusts += 1
		WARN:
			frost.wind_k = clampf(1.0 - gust_t / float(c["warn_s"]), 0.02, 0.99)
			if gust_t <= 0.0:
				gust = BLOW
				gust_t = float(c["blow_s"])
				frost.wind_k = 1.0
				Cam.kick_in(get_tree(), 2.0)
				_blow_out(p, float(c["keep_r"]))
		BLOW:
			if gust_t <= 0.0:
				gust = CALM
				gust_t = float(c["every_s"])
				frost.wind_k = 0.0


## Metade dos fogos se apaga, mas nunca o que aquece o jogador.
func _blow_out(p: Vector2, keep: float) -> void:
	for i in out.size():
		if out[i] <= 0.0 and i % 2 == gusts % 2 and MahoganyLayout.hearth_px(i).distance_squared_to(p) > keep * keep:
			put_out(i)


func turn() -> void:
	turned = true
	gust_t = 3.5
	MahoganyLayout.burst = true
	for g in MahoganyLayout.GENERATORS:
		var c := Vector2i(g.x >> 4, g.y >> 4)
		if not _queue.has(c):
			_queue.append(c)
	Sfx.ui(Sfx.QUAKE)
	Cam.rumble_in(get_tree(), 3.0, 0.8)
	_announce("OS GERADORES ESTOURARAM! No vento a casca cresce sozinha: use o estouro", 4.2, "boss")


func _retile_step() -> void:
	if _queue.is_empty() or _tick % 3 != 0: # refazer um pedaço custa uns 3 ms
		return
	var c: Vector2i = _queue.pop_back()
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and map.has_method("retile"):
		map.call("retile", Rect2i(c * 16, Vector2i(16, 16)))


# ---------------------------------------------------------------- para o MahoganyHud e o piso

func alert() -> bool:
	return gust != CALM


func alert_text() -> String:
	return "RAJADA CHEGANDO|a casca vai crescer sozinha" if gust == WARN else "RAJADA|a casca cresce andando: ela estoura cheia"


func alert_k() -> float:
	return clampf(gust_t / float(_c["gust"]["warn_s" if gust == WARN else "blow_s"]), 0.0, 1.0)


## Estado dos fogareiros para o piso: meio (px de arte), calor 0 a 1 e gelo da poça 0 a 1.
func _paint() -> void:
	for i in out.size():
		var h := 0.0 if out[i] > 0.0 else 0.3 + 0.7 * clampf(fuel[i] / _fuel_s, 0.0, 1.0)
		frost.fires[i].heat = h
		var at := MahoganyLayout.hearth_px(i) * 0.5
		_lamps[i] = Vector4(at.x, at.y, h, ice[i])
	_floor(&"maho_hearth", _lamps)


func _floor(name_: StringName, value: Variant) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map != null and map.has_method("set_tower"):
		map.call("set_tower", name_, value)
