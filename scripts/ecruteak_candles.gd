class_name EcruteakCandles
extends SiteEvent

## As velas do teatro de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7; números em data/site_themes.json
## events.ecruteak_candles; terreno em EcruteakLayout). Dura a run toda, fora do calendário comum. Passar por um castiçal o acende: a luz
## desfaz o chão falso em volta e mostra o buraco. A horda fantasma sopra: três chamas, uma de cada vez. Quem flutua sobre um buraco
## aberto pela luz perde a sustentação e cai. A vela de mão leva a luz consigo, com o passo um pouco mais lento. Virada: de tempos
## em tempos os biombos e parte do chão falso trocam de lugar, com aviso, e o vento apaga as velas longe do jogador.

const GROUP := "ecruteak_candles"
const ChestScript := preload("res://scripts/chest.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const LIGHTS := 8 ## luzes na escuridão ao mesmo tempo (nós do grupo site_light)
const OPEN_K := 0.6 ## força da luz a partir da qual o buraco derruba quem flutua

var marks: EcruteakMarks
var flames: EcruteakFlames
var chests: Array[Node2D] = []
var lives := PackedInt32Array() ## chamas de cada castiçal, 0 a 3
var power := PackedFloat32Array() ## força da luz, 0 a 1
var hand := 0.0 ## s de vela na mão
var turned := false
var warning := 0.0 ## s até a troca anunciada
var clock := 0.0 ## s até o próximo aviso de troca
## Checks.
var lit_n := 0
var blown := 0
var foe_falls := 0
var swaps := 0

var _r2 := 4900.0
var _blow_r := 58.0
var _blow_s := 2.0
var _mend_s := 3.0
var _smoke_s := 1.6
var _open_s := 0.45
var _fall: Dictionary = {}
var _hand: Dictionary = {}
var _twist: Dictionary = {}
var _drop_gap := 0.2
var _drop_t := 0.0
var _breath := PackedFloat32Array() ## s de sopro acumulado; negativo: calmaria
var _cool := PackedFloat32Array() ## s até poder reacender
var _back := PackedFloat32Array() ## s até o suporte ter outra vela
var _cells := PackedByteArray() ## por tile do salão: 0 firme, vela + 1 no chão falso
var _plans: Array[PackedByteArray] = []
var _lamps := PackedVector4Array()
var _lamps_dirty := true
var _ghost := PackedByteArray() ## por espécie do elenco
var _near := PackedInt32Array()
var _glows: Array[Node2D] = []
var _queue: Array[Vector2i] = []
var _tick := 0
var _freed := 60 ## tiques desde o último pedaço refeito
var _stopped := false
var _told := 0
var _held := false


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_r2 = float(c["light_r"]) * float(c["light_r"])
	_blow_r = float(c["blow_r"])
	_blow_s = float(c["blow_s"])
	_mend_s = float(c["mend_s"])
	_smoke_s = float(c["smoke_s"])
	_open_s = float(c["open_s"])
	_fall = c["fall"]
	_hand = c["hand"]
	_twist = c["twist"]
	_drop_gap = 1.0 / float(c["foe_fall"]["per_s"])
	var n := EcruteakLayout.CANDLES.size()
	lives.resize(n)
	power.resize(n)
	_breath.resize(n)
	_cool.resize(n)
	_lamps.resize(n)
	_back.resize(EcruteakLayout.HANDS.size())
	_near.resize(64)
	_read_cells()
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	marks = EcruteakMarks.new()
	host.add_child(marks)
	marks.setup(self, _fall, _player().global_position if _player() != null else Vector2.ZERO)
	flames = EcruteakFlames.new()
	flames.smoke_s = _smoke_s
	host.add_child(flames)
	var feet := PackedVector2Array()
	for i in lives.size():
		feet.append(EcruteakLayout.candle_px(i))
	flames.begin(feet, EcruteakArt.WICKS)
	for k in LIGHTS:
		var g := EcruteakGlow.new()
		host.add_child(g)
		_glows.append(g)
	_floor(&"ecru_house", EcruteakArt.HOUSE)
	_floor(&"ecru_hand", Vector4.ZERO)
	for v in EcruteakLayout.VAULTS:
		var chest := Node2D.new()
		chest.set_script(ChestScript)
		host.add_child(chest)
		chest.call("setup", ChestScript.BIG, EcruteakLayout.world(v, Vector2i(0, 1)))
		chests.append(chest)
	_paint()


## O final começou (GymBattle): tudo que era do mapa sai.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	_drop_hand()
	warning = 0.0
	_queue.clear()
	for n: Node in chests + _glows:
		if is_instance_valid(n):
			n.queue_free()
	chests.clear()
	_glows.clear()
	if marks != null:
		marks.queue_free()
		marks = null
		flames.queue_free()
		flames = null
	lives.fill(0)
	power.fill(0.0)
	_lamps_dirty = true
	_paint()


func _exit_tree() -> void:
	if _held:
		AlphWords.heavy = 1.0


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or marks == null:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	_tick += 1
	var p := player.global_position
	marks.step(delta, player)
	_tend(delta, p)
	_carry(delta, p)
	_blow(delta)
	_drop_foes(delta)
	_turning(delta, p)
	_retile_step()
	if _tick % 12 == 0:
		_place_glows(p)
	_paint()


# ---------------------------------------------------------------- velas

## Acende por onde o jogador passa e anima a força de cada luz.
func _tend(delta: float, p: Vector2) -> void:
	var touch := float(_hand["touch"]) if hand > 0.0 else 0.0
	var r2 := maxf(_r2, touch * touch)
	for i in lives.size():
		_cool[i] = maxf(0.0, _cool[i] - delta)
		if lives[i] == 0 and _cool[i] <= 0.0 and EcruteakLayout.candle_px(i).distance_squared_to(p) < r2:
			light(i)
		var want := 1.0 if lives[i] > 0 else 0.0
		if power[i] != want:
			power[i] = move_toward(power[i], want, delta / _open_s)
			_lamps_dirty = true


func light(i: int) -> void:
	lives[i] = 3
	_breath[i] = 0.0
	lit_n += 1
	flames.smoke[i] = 0.0
	var at := EcruteakLayout.candle_px(i)
	Sfx.at(Sfx.SELECT, at)
	Parts.burst(get_tree(), Parts.SPARK, at + EcruteakArt.WICKS[0], 8, 110.0, -PI * 0.5, 2.0, Color("ffc04c"), 2.0, 0.4)
	if _told == 0:
		_told = 1
		_announce("A luz mostra a verdade: onde o chão se desfez, era ilusão", 3.6)
	elif _told == 1:
		_told = 2
		_announce("Os fantasmas sopram as velas. Mas, na luz, os que flutuam sobre o buraco caem", 4.0)


func snuff(i: int) -> void:
	if lives[i] == 0:
		return
	lives[i] = 0
	blown += 1
	_cool[i] = _smoke_s
	flames.smoke[i] = _smoke_s
	flames.windy[i] = 0


## Um castiçal por tique: fantasmas por perto tiram uma chama a cada `blow_s`; sem ninguém, ela volta. A vela de mão protege.
func _blow(delta: float) -> void:
	var horde := _horde()
	if horde == null:
		return
	_know(horde)
	var n := lives.size()
	var i := _tick % n
	if lives[i] == 0:
		return
	var step := delta * n
	var ghosts := 0
	var at := EcruteakLayout.candle_px(i)
	var found := horde.grid.query_circle(at, _blow_r, _near)
	for k in found:
		var e := _near[k]
		if e < horde.count and (horde.flags[e] & HordeSystem.FLAG_DEAD) == 0 and _ghost[horde.species[e]] == 1:
			ghosts += 1
			if ghosts >= 2:
				break
	var player := _player()
	if hand > 0.0 and at.distance_squared_to(player.global_position) < 40000.0:
		ghosts = 0
	flames.windy[i] = 1 if ghosts > 0 else 0
	if ghosts > 0:
		_breath[i] = maxf(0.0, _breath[i]) + step * (1.5 if ghosts > 1 else 1.0)
		if _breath[i] >= _blow_s:
			_breath[i] = 0.0
			if lives[i] == 1:
				snuff(i)
			else:
				lives[i] -= 1
	elif lives[i] < 3:
		_breath[i] = minf(0.0, _breath[i]) - step
		if _breath[i] <= -_mend_s:
			_breath[i] = 0.0
			lives[i] += 1


## Quem do elenco é Fantasma (refeito só quando o elenco muda).
func _know(horde: HordeSystem) -> void:
	if _ghost.size() == horde.species_dex.size():
		return
	var journal := get_node("/root/Journal")
	var ghost := (journal.get("types") as Array).find("ghost")
	marks.warm(horde.species_dex)
	_ghost.resize(horde.species_dex.size())
	for s in _ghost.size():
		var t: Vector2i = journal.call("dex_types", horde.species_dex[s])
		_ghost[s] = 1 if t.x == ghost or t.y == ghost else 0


# ---------------------------------------------------------------- vela de mão

func _carry(delta: float, p: Vector2) -> void:
	for i in _back.size():
		if _back[i] > 0.0:
			_back[i] -= delta
			if _back[i] <= 0.0:
				marks.hands[i] = 1
				marks.queue_redraw()
		elif (Vector2(EcruteakLayout.HANDS[i]) * 32.0 + Vector2(16, 24)).distance_squared_to(p) < 1600.0:
			_back[i] = float(_hand["secs"]) + float(_hand["back_s"])
			marks.hands[i] = 0
			marks.queue_redraw()
			take()
	if hand <= 0.0:
		return
	hand -= delta
	if hand <= 0.0:
		_drop_hand()


func take() -> void:
	hand = float(_hand["secs"])
	_held = true
	AlphWords.heavy = float(_hand["speed"])
	_air_light(float(_hand["light"]))
	Sfx.ui(Sfx.HEAL)
	_announce("Vela na mão: a luz anda com você, e o passo fica mais curto", 3.0)


func _drop_hand() -> void:
	hand = 0.0
	if not _held:
		return
	_held = false
	AlphWords.heavy = 1.0
	_air_light(0.0)
	if flames != null:
		flames.hand = 0.0
	_floor(&"ecru_hand", Vector4.ZERO)


func _air_light(r: float) -> void:
	var air := get_tree().get_first_node_in_group("atmosphere") if is_inside_tree() else null
	if air != null:
		air.set("player_light", r)


# ---------------------------------------------------------------- chão falso

## Para EcruteakFall: o chão deste ponto é falso?
func fake(at: Vector2) -> bool:
	return _cell(at) > 0


func _cell(at: Vector2) -> int:
	var x := floori(at.x / 32.0) - EcruteakLayout.HALL.position.x
	var y := floori(at.y / 32.0) - EcruteakLayout.HALL.position.y
	if x < 0 or y < 0 or x >= EcruteakLayout.HALL.size.x or y >= EcruteakLayout.HALL.size.y:
		return 0
	return _cells[y * EcruteakLayout.HALL.size.x + x]


## As três arrumações de uma vez, ao montar o mapa: a troca só muda de tabela.
func _read_cells() -> void:
	var h := EcruteakLayout.HALL
	for p in EcruteakLayout.PLANS:
		var c := PackedByteArray()
		c.resize(h.size.x * h.size.y)
		for j in h.size.y:
			for i in h.size.x:
				c[j * h.size.x + i] = EcruteakLayout.false_candle(p, h.position + Vector2i(i, j)) + 1
		_plans.append(c)
	_cells = _plans[EcruteakLayout.plan]


## O buraco deste ponto está aberto pela luz (de vela ou de mão)?
func opened(at: Vector2) -> bool:
	var c := _cell(at)
	if c == 0:
		return false
	if power[c - 1] > OPEN_K:
		return true
	var reach := float(_hand["reach"]) * 0.7
	return hand > 0.0 and at.distance_squared_to(_player().global_position) < reach * reach


## A horda que flutua sobre um buraco aberto cai: um oitavo dela por tique, com teto de quedas por segundo.
func _drop_foes(delta: float) -> void:
	_drop_t = maxf(0.0, _drop_t - delta)
	var horde := _horde()
	if horde == null or _drop_t > 0.0:
		return
	for i in range(_tick & 7, horde.count, 8):
		var f := horde.flags[i]
		if (f & HordeSystem.FLAG_DEAD) != 0 or not opened(horde.pos[i]):
			continue
		marks.fall(horde.species_dex[horde.species[i]], horde.pos[i], Vector2.DOWN)
		horde.hurt(i, horde.hp[i] + horde.shield[i] * 4.0 + 1.0, "Queda")
		foe_falls += 1
		_drop_t = _drop_gap
		return


# ---------------------------------------------------------------- virada

func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


func _turning(delta: float, p: Vector2) -> void:
	var time := float(_run.get("time"))
	if not turned:
		if time >= float(_twist["at"]) and (not _any_boss() or time >= float(_twist["at"]) + float(_twist["wait_s"])):
			turned = true
			_announce("MUDANÇA DE CENA! Os biombos e o chão falso trocam de lugar", 4.2, "boss")
			Sfx.ui(Sfx.TEMPLE_BELL)
			warn()
		return
	if warning > 0.0:
		warning -= delta
		marks.near = 1.0 - maxf(0.0, warning) / float(_twist["warn_s"])
		if warning <= 0.0:
			_swap(p)
		return
	clock -= delta
	if clock <= 0.0 and _queue.is_empty() and float(_run.get("run_s")) - time > float(_twist["warn_s"]) + 4.0:
		warn()


## Anuncia a próxima arrumação.
func warn() -> void:
	warning = float(_twist["warn_s"])
	marks.warn((EcruteakLayout.plan + 1) % EcruteakLayout.PLANS)
	_floor(&"ecru_hush", 1.0)
	Sfx.ui(Sfx.TEMPLE_CREAK)
	if swaps > 0:
		_announce("Mudança de cena!", 1.8, "tide")


func _swap(p: Vector2) -> void:
	var old := EcruteakLayout.plan
	EcruteakLayout.plan = (old + 1) % EcruteakLayout.PLANS
	swaps += 1
	clock = float(_twist["every_s"])
	marks.next = -1
	marks.hold = float(_fall["grace_s"])
	_cells = _plans[EcruteakLayout.plan]
	_floor(&"ecru_hush", 0.0)
	# Só os pedaços do mapa que mudam, do mais perto ao mais longe (_retile_step).
	var chunks: Dictionary = {}
	for i in EcruteakLayout.FALSE.size():
		if (EcruteakLayout.FALSE_PLANS[i] >> old) & 1 != (EcruteakLayout.FALSE_PLANS[i] >> EcruteakLayout.plan) & 1:
			var r := EcruteakLayout.FALSE[i]
			for y in range(r.position.y >> 4, ((r.end.y - 1) >> 4) + 1):
				for x in range(r.position.x >> 4, ((r.end.x - 1) >> 4) + 1):
					chunks[Vector2i(x, y)] = true
	for q in [old, EcruteakLayout.plan]:
		for i in EcruteakLayout.SCREENS[q].size():
			var at := EcruteakLayout.screen_px(q, i)
			chunks[Vector2i(int(at.x) >> 9, int(at.y) >> 9)] = true
			if absf(at.x - p.x) < 720.0 and absf(at.y - p.y) < 440.0:
				Parts.burst(get_tree(), Parts.DUST, at - Vector2(0, 20), 10, 150.0, -PI * 0.5, TAU, Color(0.78, 0.72, 0.86, 0.85), 8.0, 0.6)
	_queue.assign(chunks.keys())
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (Vector2(a) * 512.0 + Vector2(256, 256)).distance_squared_to(p) > (Vector2(b) * 512.0 + Vector2(256, 256)).distance_squared_to(p))
	# O vento da troca apaga o que está longe.
	var keep := float(_twist["keep_r"]) * float(_twist["keep_r"])
	for i in lives.size():
		if EcruteakLayout.candle_px(i).distance_squared_to(p) > keep:
			snuff(i)
	Sfx.ui(Sfx.WIND_GUST)
	Cam.kick_in(get_tree(), 3.0)


func _retile_step() -> void:
	if _queue.is_empty():
		# As peças novas entram na colisão uns tiques depois do último pedaço: quem ficou dentro de um biombo sai ao lado dele.
		if _freed < 60:
			_freed += 1
			var player := _player()
			if _freed % 10 == 0 and Obstacles.blocks(player.global_position, 8.0):
				player.global_position = EcruteakFall.clear_of(player.global_position)
		return
	if _tick & 1 == 1: # refazer um pedaço custa uns 3 ms: um a cada dois tiques
		return
	var c: Vector2i = _queue.pop_back()
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and map.has_method("retile"):
		map.call("retile", Rect2i(c * 16, Vector2i(16, 16)))
	_freed = 0


# ---------------------------------------------------------------- tela

## As luzes da escuridão ficam nos castiçais acesos mais perto da tela.
func _place_glows(p: Vector2) -> void:
	var k := 0
	for i in lives.size():
		var at := EcruteakLayout.candle_px(i)
		if k < _glows.size() and lives[i] > 0 and absf(at.x - p.x) < 1000.0 and absf(at.y - p.y) < 700.0:
			_glows[k].position = at - Vector2(0, 20)
			(_glows[k] as EcruteakGlow).set_on(true, EcruteakLayout.light_r(i))
			k += 1
	while k < _glows.size():
		(_glows[k] as EcruteakGlow).set_on(false, 0.0)
		k += 1


func _paint() -> void:
	if _lamps_dirty:
		_lamps_dirty = false
		for i in power.size():
			var at := EcruteakLayout.candle_px(i) * 0.5
			_lamps[i] = Vector4(at.x, at.y - 4.0, EcruteakLayout.light_r(i) * 0.5, power[i])
		_floor(&"ecru_lamp", _lamps)
	if flames == null:
		return
	for i in lives.size():
		flames.lives[i] = lives[i]
	if hand > 0.0:
		flames.hand = hand / float(_hand["secs"])
		var p := _player().global_position
		_floor(&"ecru_hand", Vector4(p.x * 0.5, p.y * 0.5, float(_hand["reach"]) * 0.5, minf(1.0, hand * 1.5)))


func _floor(name_: StringName, value: Variant) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map != null and map.has_method("set_tower"):
		map.call("set_tower", name_, value)
