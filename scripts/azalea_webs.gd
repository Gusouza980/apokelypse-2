class_name AzaleaWebs
extends SiteEvent

## Teias e casulos do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4; números em data/site_themes.json
## events.azalea_webs; planta em AzaleaLayout). Dura a run toda, fora do calendário comum. O jogador anda contra uma teia, ela
## estica, e ao soltar ele voa atropelando a horda (AzaleaSling). A horda que encosta fica presa por alguns segundos e o estalo do
## disparo fere quem estava preso nela. O voo que acerta um casulo solto o arremessa como bola. Virada: de tempos em tempos um
## casulo grande amadurece; se ninguém o rompe com um arremesso, a ninhada sai e devora quem estiver preso nas teias por perto,
## crescendo a cada presa. Aqui moram as regras; o desenho é do AzaleaWebView, do AzaleaMarks e do AzaleaHud.

const GROUP := "azalea_webs"
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const LOOSE_TEX := preload("res://assets/maps/azalea_loose.png")
const SILK := Color("e6eef2")
const GOO := Color("b36fe0")
const PHASES := 3 ## cada inimigo é testado contra as teias a cada 3 passos
const REACH := 900.0 ## teias a menos disto do jogador prendem a horda
const COCOON_R := 64.0 ## px do meio do casulo em que o arremesso o rompe
const COCOON_MID := Vector2(0, -20)
const LOOSE_BODY := 16.0
## Ninhada: a primeira destas espécies que estiver no elenco (Ariados, Spinarak, Beedrill, Venomoth, Weedle).
const BROOD: Array[int] = [168, 167, 15, 49, 13]
enum { SHUT, RIPE, OPEN } ## estado do casulo grande
enum { STILL, ROLL, GONE } ## casulo solto

var sling := AzaleaSling.new()
var turned := false
## Presos: vaga (teia × cap) -> handle do inimigo e s que faltam (> 0 preso; < 0 solto, imune até 0).
var prey := PackedInt32Array()
var prey_t := PackedFloat32Array()
var prey_at := PackedVector2Array() ## onde ficou, para o desenho
var ripe := -1 ## casulo grande amadurecendo
var ripe_t := 0.0
var ripe_len := 5.5
var state := PackedByteArray() ## por casulo grande
var loose_at := PackedVector2Array()
var loose_v := PackedVector2Array()
var loose_state := PackedByteArray()
var marks: AzaleaMarks
## Checks.
var caught_n := 0
var hits_n := 0
var burst_n := 0
var hatched := 0
var devoured := 0
var bowled := 0

var _c: Dictionary = {}
var _cap := 14
var _hold_s := 3.5
var _free_s := 4.0
var _hit_r := 46.0
var _tick := 0
var _next_ripe := 0.0
var _open_t := PackedFloat32Array()
var _loose_t := PackedFloat32Array()
var _loose_run := PackedFloat32Array()
var _loose_ob := PackedInt32Array()
var _loose_node: Array[Sprite2D] = []
var _husk: Array[Sprite2D] = []
var _views: Array[AzaleaWebView] = []
var _near := PackedInt32Array()
var _skid_k := 0.0
var _stopped := false
var _hud: AzaleaHud


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	sling.setup(c["sling"])
	for w in AzaleaLayout.WEBS.size():
		sling.add(AzaleaLayout.post(w, 0), AzaleaLayout.post(w, 1))
	_cap = int(c["snare"]["cap"])
	_hold_s = float(c["snare"]["hold_s"])
	_free_s = float(c["snare"]["free_s"])
	_hit_r = float(c["hit"]["r"])
	ripe_len = float(c["ripe"]["warn_s"])
	prey.resize(sling.size() * _cap)
	prey.fill(-1)
	prey_t.resize(prey.size())
	prey_at.resize(prey.size())
	state.resize(AzaleaLayout.COCOONS.size())
	_open_t.resize(state.size())
	loose_at = PackedVector2Array(AzaleaLayout.LOOSE)
	loose_v.resize(loose_at.size())
	loose_state.resize(loose_at.size())
	_loose_t.resize(loose_at.size())
	_loose_run.resize(loose_at.size())
	_loose_ob.resize(loose_at.size())
	_loose_ob.fill(-1)
	_hud = AzaleaHud.new()
	_hud.name = "AzaleaHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	marks = AzaleaMarks.new()
	marks.name = "AzaleaMarks"
	host.add_child(marks)
	marks.setup(self)
	for w in sling.size():
		var v := AzaleaWebView.new()
		host.add_child(v)
		v.setup(sling, w)
		_views.append(v)
	for i in loose_at.size():
		var s := _sprite(LOOSE_TEX, host, "AzaleaLoose%d" % i)
		s.region_rect = Rect2(0, 0, 32, 32)
		s.offset = Vector2(-16, -26)
		_loose_node.append(s)
		_rest_loose(i)
	for i in state.size():
		var s := _sprite(AzaleaArt.ART, host, "AzaleaHusk%d" % i)
		s.offset = -AzaleaArt.FOOT
		s.position = AzaleaLayout.COCOONS[i] + Vector2(0, 0.5) # logo na frente da peça, que tem a mesma silhueta
		s.visible = false
		_husk.append(s)


func _sprite(tex: Texture2D, host: Node, label: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = label
	s.texture = tex
	s.region_enabled = true
	s.centered = false
	s.scale = Vector2(2, 2)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(s)
	return s


## O final começou (GymBattle): tudo que era da estufa sai do mapa.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	sling.drop()
	ripe = -1
	prey.fill(-1)
	for id in _loose_ob:
		if id >= 0:
			Obstacles.remove(id)
	_loose_ob.fill(-1)
	loose_state.fill(GONE)
	for list: Array in [_views, _loose_node, _husk]:
		for n: Node in list:
			n.queue_free()
		list.clear()
	if marks != null:
		marks.queue_free()
		marks = null
	_floor(&"az_skid_k", 0.0)
	_floor(&"az_ripe", Vector4.ZERO)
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
	if _stopped or marks == null:
		return
	var player := _player()
	if not playing() or player == null:
		return
	if bool(player.get("down")):
		sling.drop()
		return
	_tick += 1
	var time := float(_run.get("time"))
	var twist: Dictionary = _c["ripe"]
	if not turned and time >= float(twist["at"]) and (not _any_boss() or time >= float(twist["at"]) + float(twist["wait_s"])):
		turn()
	sling.lure = _lure(player.global_position)
	sling.tick(delta, player, get_tree().get_first_node_in_group("clearing_map"))
	_sling_event(player)
	if sling.flying or sling.event == AzaleaSling.LAND or sling.event == AzaleaSling.BUMP:
		_plow(player.global_position)
	_snare(delta, player.global_position)
	_loose_tick(delta)
	_ripe_tick(delta, player)
	if _skid_k > 0.0 and not sling.flying:
		_skid_k = maxf(0.0, _skid_k - delta / 3.0)
		_floor(&"az_skid_k", ceilf(_skid_k * 6.0) / 6.0)


## O que atrai a mira de quem estica: o casulo maduro ou, sem ele, o casulo solto mais perto do rumo.
func _lure(p: Vector2) -> Vector2:
	if sling.held < 0:
		return Vector2.INF
	if ripe >= 0:
		return AzaleaLayout.COCOONS[ripe] + Vector2(0, 6)
	var best := Vector2.INF
	var least := 0.5
	for i in loose_at.size():
		var to := loose_at[i] - p
		if loose_state[i] == STILL and to.length_squared() < 520.0 * 520.0 and absf(sling.aim.angle_to(to)) < least:
			least = absf(sling.aim.angle_to(to))
			best = loose_at[i]
	return best


func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


# ---------------------------------------------------------------- estilingue

func _sling_event(player: Node2D) -> void:
	var p := player.global_position
	match sling.event:
		AzaleaSling.GRAB:
			Sfx.ui(Sfx.TEMPLE_CREAK)
		AzaleaSling.LAUNCH:
			Sfx.ui(Sfx.SURGE)
			Cam.kick_in(get_tree(), 3.5)
			Parts.burst(get_tree(), Parts.DUST, p, 10, 190.0, (-sling.fly_dir).angle(), 1.2, SILK, 7.0, 0.5)
			_snap(sling.fly_web)
			_skid_k = 1.0
			_floor(&"az_skid", Vector4(p.x, p.y, p.x, p.y) * 0.5)
			_floor(&"az_skid_k", 1.0)
		AzaleaSling.LAND, AzaleaSling.BUMP:
			Sfx.ui(Sfx.LAND)
			Cam.kick_in(get_tree(), 4.0 if sling.event == AzaleaSling.BUMP else 2.0)
			Parts.burst(get_tree(), Parts.DUST, p, 12, 170.0, -PI * 0.5, TAU, SILK, 8.0, 0.5)
	if sling.flying:
		_floor(&"az_skid", Vector4(sling.fly_from.x, sling.fly_from.y, p.x, p.y) * 0.5)


## O estalo da teia: quem estava preso nela apanha e se solta.
func _snap(w: int) -> void:
	var horde := _horde()
	for k in range(w * _cap, (w + 1) * _cap):
		if prey[k] < 0 or prey_t[k] <= 0.0:
			continue
		var i := horde.index_of(prey[k])
		_let_go(k)
		if i >= 0:
			hits_n += 1
			horde.hurt(i, horde.max_hp[i] * float(_c["snare"]["snap_k"]), "Estalo da teia")


## O jogador em voo: fere a horda no caminho, arremessa o casulo solto e rompe o maduro.
func _plow(p: Vector2) -> void:
	var horde := _horde()
	var hit: Dictionary = _c["hit"]
	var r2 := _hit_r * _hit_r
	if horde != null:
		var k := float(hit["foe_k"])
		var stun := float(hit["stun"])
		for i in range(horde.count - 1, -1, -1):
			if (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0 or p.distance_squared_to(horde.pos[i]) > r2 or horde.shield[i] < 0.0:
				continue
			if horde.stun[i] > stun - 0.3 and horde.stun[i] <= stun: # já apanhou neste voo
				continue
			hits_n += 1
			horde.stun[i] = stun
			horde.hurt(i, horde.max_hp[i] * k, "Estilingue")
	for body in Combat.enemy_nodes():
		var room := _hit_r + 14.0
		if p.distance_squared_to(body.global_position) < room * room and int(body.get_meta("azalea_hit", -1)) != sling.launches:
			body.set_meta("azalea_hit", sling.launches)
			body.call("hurt", float(body.get("max_hp")) * float(hit["boss_k"]), "Estilingue")
	for i in loose_at.size():
		if loose_state[i] == STILL and p.distance_squared_to(loose_at[i]) < 44.0 * 44.0:
			_bowl(i, sling.fly_dir)
	if ripe >= 0 and p.distance_squared_to(AzaleaLayout.COCOONS[ripe] + COCOON_MID) < COCOON_R * COCOON_R:
		burst()


# ---------------------------------------------------------------- horda presa

func _snare(delta: float, from: Vector2) -> void:
	var horde := _horde()
	if horde == null:
		return
	for k in prey.size():
		if prey[k] < 0:
			continue
		if prey_t[k] > 0.0:
			prey_t[k] -= delta
			var i := horde.index_of(prey[k])
			if i < 0:
				prey[k] = -1
				continue
			prey_at[k] = horde.pos[i]
			if prey_t[k] <= 0.0:
				_let_go(k)
		else:
			prey_t[k] += delta
			if prey_t[k] >= 0.0:
				prey[k] = -1
	_near.clear()
	for w in sling.size():
		if sling.usable(w) and sling.mid[w].distance_squared_to(from) < REACH * REACH:
			_near.append(w)
	if _near.is_empty():
		return
	for i in range(_tick % PHASES, horde.count, PHASES):
		if (horde.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE)) != 0 or horde.stun[i] > 0.0:
			continue
		var p := horde.pos[i] + AzaleaSling.LIFT
		for w in _near:
			var off := p - sling.mid[w]
			var h := sling.half[w]
			if absf(off.x) > h or absf(off.y) > h:
				continue
			var t := sling.along[w]
			if absf(off.dot(t)) < h - 16.0 and absf(off.x * -t.y + off.y * t.x) < 9.0:
				_catch(horde, i, w)
				break


func _catch(horde: HordeSystem, i: int, w: int) -> void:
	var own := horde.handle[i]
	var slot := -1
	for k in range(w * _cap, (w + 1) * _cap):
		if prey[k] == own:
			return
		if prey[k] < 0 and slot < 0:
			slot = k
	if slot < 0:
		return
	prey[slot] = own
	prey_t[slot] = _hold_s
	prey_at[slot] = horde.pos[i]
	caught_n += 1
	horde.stun_for(i, _hold_s)


func _let_go(k: int) -> void:
	prey_t[k] = -_free_s


# ---------------------------------------------------------------- casulo solto

func _rest_loose(i: int) -> void:
	loose_at[i] = AzaleaLayout.LOOSE[i]
	loose_v[i] = Vector2.ZERO
	loose_state[i] = STILL
	_loose_ob[i] = Obstacles.add(loose_at[i] + Vector2(0, -6), LOOSE_BODY)
	_loose_node[i].position = loose_at[i]
	_loose_node[i].visible = true


func _bowl(i: int, d: Vector2) -> void:
	var c: Dictionary = _c["loose"]
	bowled += 1
	loose_state[i] = ROLL
	loose_v[i] = d * float(c["speed"])
	_loose_run[i] = float(c["range"])
	Obstacles.remove(_loose_ob[i])
	_loose_ob[i] = -1
	Sfx.at(Sfx.BALL, loose_at[i])


func _loose_tick(delta: float) -> void:
	var c: Dictionary = _c["loose"]
	var horde := _horde()
	for i in loose_at.size():
		if loose_state[i] == GONE:
			_loose_t[i] -= delta
			if _loose_t[i] <= 0.0 and _player().global_position.distance_squared_to(AzaleaLayout.LOOSE[i]) > 90.0 * 90.0:
				_rest_loose(i)
				Parts.burst(get_tree(), Parts.DUST, loose_at[i], 6, 80.0, -PI * 0.5, TAU, SILK, 6.0, 0.5)
			continue
		if loose_state[i] != ROLL:
			continue
		var step := loose_v[i] * delta
		loose_at[i] += step
		_loose_run[i] -= step.length()
		var at := loose_at[i]
		_loose_node[i].position = (at * 0.5).round() * 2.0
		_loose_node[i].region_rect = Rect2(posmod(int(_loose_run[i] / 22.0), 4) * 32, 0, 32, 32)
		var burst_now := _loose_run[i] <= 0.0 or Obstacles.blocks(at + Vector2(0, -6), 14.0) or not AzaleaLayout.inside(at + step.normalized() * 14.0)
		if ripe >= 0 and at.distance_squared_to(AzaleaLayout.COCOONS[ripe] + COCOON_MID) < COCOON_R * COCOON_R:
			burst()
			burst_now = true
		if horde != null:
			var r := float(c["r"])
			for e in range(horde.count - 1, -1, -1):
				if (horde.flags[e] & HordeSystem.FLAG_DEAD) == 0 and at.distance_squared_to(horde.pos[e]) < r * r and horde.stun[e] < 0.5:
					horde.stun_for(e, 0.8)
					horde.hurt(e, horde.max_hp[e] * float(c["foe_k"]), "Casulo")
		if burst_now:
			loose_state[i] = GONE
			_loose_t[i] = float(c["back_s"])
			_loose_node[i].visible = false
			_blast(at, float(c["burst_r"]), float(c["burst_k"]), "Casulo")


## Estouro de seda: fere e prende a horda em volta.
func _blast(at: Vector2, r: float, k: float, label: String) -> void:
	Sfx.at(Sfx.BREAK, at)
	Cam.kick_in(get_tree(), 3.0)
	marks.burst_at(at, r)
	Parts.burst(get_tree(), Parts.DUST, at, 14, 210.0, -PI * 0.5, TAU, SILK, 9.0, 0.6)
	Parts.burst(get_tree(), Parts.DEBRIS, at, 12, 260.0, -PI * 0.5, TAU, Color("e6d9be"), 4.0, 0.7, at.y + 6.0)
	var horde := _horde()
	if horde == null:
		return
	for e in range(horde.count - 1, -1, -1):
		if (horde.flags[e] & HordeSystem.FLAG_DEAD) == 0 and at.distance_squared_to(horde.pos[e]) < r * r:
			horde.stun_for(e, 1.0)
			horde.hurt(e, horde.max_hp[e] * k, label)


# ---------------------------------------------------------------- virada

func turn() -> void:
	turned = true
	_next_ripe = 3.0
	Sfx.ui(Sfx.QUAKE)
	Cam.rumble_in(get_tree(), 3.0, 0.8)
	_announce("OS CASULOS ACORDAM! Arremesse-se no que brilha", 3.6, "boss")


func _ripe_tick(delta: float, player: Node2D) -> void:
	for i in state.size():
		if state[i] == OPEN:
			_open_t[i] -= delta
			if _open_t[i] <= 0.0 and player.global_position.distance_squared_to(AzaleaLayout.COCOONS[i]) > 700.0 * 700.0: # refeito longe da vista
				_set_cocoon(i, SHUT)
	if not turned:
		return
	if ripe < 0:
		_next_ripe -= delta
		if _next_ripe <= 0.0:
			_next_ripe = 2.0
			begin_ripe(_pick(player.global_position))
		return
	ripe_t -= delta
	_floor(&"az_ripe", Vector4(AzaleaLayout.COCOONS[ripe].x * 0.5, AzaleaLayout.COCOONS[ripe].y * 0.5, 74.0 * ceilf((1.0 - ripe_t / ripe_len) * 8.0) / 8.0, 1.0))
	if ripe_t <= 0.0:
		_hatch(player)


## O casulo fechado mais perto, nem em cima do jogador nem longe demais para chegar.
func _pick(p: Vector2) -> int:
	var best := -1
	var best_d := float(_c["ripe"]["far"])
	for i in state.size():
		var d := p.distance_to(AzaleaLayout.COCOONS[i])
		if state[i] == SHUT and d > float(_c["ripe"]["near"]) and d < best_d:
			best = i
			best_d = d
	return best


func begin_ripe(i: int) -> void:
	if i < 0:
		return
	ripe = i
	ripe_t = ripe_len
	_set_cocoon(i, RIPE)
	Sfx.at(Sfx.SELECT, AzaleaLayout.COCOONS[i])


func _set_cocoon(i: int, s: int) -> void:
	state[i] = s
	_husk[i].visible = s != SHUT
	_husk[i].region_rect = AzaleaArt.region(AzaleaArt.Piece.RIPE if s == RIPE else AzaleaArt.Piece.OPEN)
	if s == OPEN:
		_open_t[i] = float(_c["ripe"]["again_s"])


func _end_ripe() -> int:
	var i := ripe
	_set_cocoon(i, OPEN)
	ripe = -1
	_next_ripe = float(_c["ripe"]["every_s"])
	_floor(&"az_ripe", Vector4.ZERO)
	return i


## Rompido a tempo pelo arremesso: a seda estoura na horda e o jogador ganha a bênção.
func burst() -> void:
	var c: Dictionary = _c["ripe"]
	var i := _end_ripe()
	burst_n += 1
	SiteBoon.grant("", 0.0, float(c["boon"]), float(c["boon_s"]), "SEDA")
	var player := _player()
	player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(c["heal"])))
	Sfx.ui(Sfx.LEVELUP)
	_blast(AzaleaLayout.COCOONS[i] + COCOON_MID, float(c["burst_r"]), float(c["burst_k"]), "Casulo")
	_announce("Casulo rompido! Dano +%d%%" % int(float(c["boon"]) * 100.0), 1.8)


## A ninhada sai, come quem está preso por perto e cresce a cada presa. O jogador esticando uma teia ali é derrubado dela.
func _hatch(player: Node2D) -> void:
	var c: Dictionary = _c["ripe"]
	var i := _end_ripe()
	hatched += 1
	var at := AzaleaLayout.COCOONS[i]
	var horde := _horde()
	if horde == null:
		return
	var ate := 0
	var r2 := float(c["prey_r"]) * float(c["prey_r"])
	for k in prey.size():
		if prey[k] < 0 or prey_t[k] <= 0.0 or ate >= int(c["prey_cap"]) or prey_at[k].distance_squared_to(at) > r2:
			continue
		var e := horde.index_of(prey[k])
		if e < 0:
			continue
		ate += 1
		marks.lash(at + COCOON_MID, prey_at[k])
		_let_go(k)
		horde.hurt(e, horde.hp[e] + horde.shield[e] * 4.0 + 1.0, "Ninhada")
	devoured += ate
	if sling.held >= 0 and player.global_position.distance_squared_to(at) < r2:
		marks.lash(at + COCOON_MID, player.global_position)
		sling.rest[sling.held] = 2.0
		sling.drop()
		player.set("slow_t", maxf(float(player.get("slow_t")), 1.5))
	var sid := -1
	for dex in BROOD:
		if sid < 0:
			sid = horde.species_index(dex)
	var n := int(c["brood"]) + ate
	var strong := 1.0 + float(c["prey_hp"]) * float(ate)
	for k in n:
		var spot := at + Vector2.from_angle(TAU * float(k) / float(n)) * Vector2(58, 40) + Vector2(0, 14)
		horde.spawn(maxi(sid, 0), spot, strong)
	Sfx.at(Sfx.BREAK, at)
	Parts.burst(get_tree(), Parts.DEBRIS, at + COCOON_MID, 14, 240.0, -PI * 0.5, 2.6, Color("e6d9be"), 5.0, 0.8, at.y + 8.0)
	Parts.burst(get_tree(), Parts.DUST, at, 10, 150.0, -PI * 0.5, TAU, GOO, 8.0, 0.6)


# ---------------------------------------------------------------- para o AzaleaHud e o AzaleaMarks

func alert() -> bool:
	return ripe >= 0


func alert_at() -> Vector2:
	return AzaleaLayout.COCOONS[ripe] + COCOON_MID


func alert_k() -> float:
	return ripe_t / ripe_len
