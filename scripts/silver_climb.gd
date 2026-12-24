class_name SilverClimb
extends SiteEvent

## A subida do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15; números em data/site_themes.json events.silver_climb;
## terreno em SilverLayout). Dura a run toda, fora do calendário comum:
## - pegadas: o jogador deixa rastro na neve; fechado sobre si, a placa de dentro se solta e leva a horda (SilverField);
## - cada trecho usa isso contra um perigo que o anterior ensinou: na mata, pinheiros carregados derrubam a neve (sombra no chão), e
##   laçar um pinheiro derruba a dele; na gruta o que cai é estalactite, e a placa fechada chama as de cima; na encosta, rajadas
##   apagam o rastro e avalanches descem em faixas que param na rocha à mostra, então a placa solta vira abrigo;
## - acampamentos: a passagem do norte abre numa hora marcada; lá dentro a horda some, e uma das três ofertas fica com o jogador até o
##   fim da run. Sair pelo norte soterra o que ficou para trás. Quem se atrasa é levado pela nevasca, e perde vida;
## - o cume não tem horda: andar até o meio dele começa o final.

const GROUP := "silver_climb"
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
enum { SHUT, OPEN, INSIDE, PICKED }
enum { SNOW, SPIKE }
const NAMES: Array[String] = ["Mata nevada", "Gruta de prata", "Encosta aberta", "Cume"]
const SOURCES: Array[String] = ["Neve do pinheiro", "Estalactite"]
const OFFER_X := 150.0

var field := SilverField.new()
var camp := SHUT ## estado do acampamento ao norte do trecho
var picked: Array[String] = []
var pick := -1 ## oferta em que o jogador está
var pick_t := 0.0
var offers: Array[Dictionary] = []
var offer_at := PackedVector2Array()
# --- o que cai ---
var drop_at := PackedVector2Array()
var drop_t := PackedFloat32Array()
var drop_len := PackedFloat32Array()
var drop_r := PackedFloat32Array()
var drop_kind := PackedByteArray()
var drop_harm := PackedByteArray() ## 1: fere o jogador; 0: caiu pela placa, só a horda
# --- encosta ---
var gust_warn := 0.0
var gust_t := 0.0
var gust_dir := 1.0
var lane_x := PackedFloat32Array()
var lane_y0 := 0.0
var lane_y1 := 0.0
var lane_warn := 0.0
var lane_y := INF ## frente da avalanche (INF: nenhuma)
var lane_w := 220.0
## Checks.
var slides := 0
var slid := 0 ## inimigos pegos por placa
var hits := 0
var swept := 0
var aval_n := 0
var aval_foes := 0
var gusts := 0
var stage_t := 0.0

var _c: Dictionary = {}
var _drop_cd := 5.0
var _gust_cd := 10.0
var _aval_cd := 14.0
var _aval_hit := false
var _force := PackedFloat32Array()
var _open := PackedFloat32Array()
var _camp_t := 0.0
var _moving := false
var _stopped := false
var _built := false
var _done := false
var _bald := PackedVector2Array()
var _nodes: Array[Node] = []
var _hud: SilverHud
var _tick := 0


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	field.setup(c["trail"])
	for k: Dictionary in c["camps"]:
		_open.append(float(k["at"]))
		_force.append(float(k["force"]))
	lane_w = float(c["avalanche"]["width"])
	_drop_cd = float(c["pine"]["first"])
	for p in SilverArt.all():
		if p.z == SilverArt.Piece.BALD:
			_bald.append(Vector2(p.x, p.y))
	_hud = SilverHud.new()
	_hud.name = "SilverHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	_floor(&"sv_house", SilverArt.HOUSE)
	_floor(&"sv_snow", field.snow.tex)
	var marks := SilverMarks.new()
	host.add_child(marks)
	marks.setup(self)
	_nodes.append(marks)
	var wind := SilverWind.new()
	host.add_child(wind)
	wind.setup(self)
	_nodes.append(wind)
	_built = true


## O final começou (GymBattle): nada da subida fica em campo. As ofertas escolhidas são do jogador.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	remove_from_group("gym_fight")
	_clear_danger()
	field.wipe()
	field.slab_t = -9.0
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	_hud.visible = false


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _floor(key: StringName, value: Variant) -> void:
	get_tree().call_group("clearing_map", "set_tower", key, value)


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or _moving or not _built:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	if stage_t == 0.0 and SilverLayout.stage == 0:
		_set_stage(0)
	_tick += 1
	stage_t += delta
	var p := player.global_position
	if field.tick(delta, p):
		_release(player)
	_sync_snow()
	_camp_tick(delta, player)
	if _moving or _stopped:
		return
	if camp < INSIDE:
		match SilverLayout.stage:
			SilverLayout.FOREST:
				_forest_tick(delta, player)
			SilverLayout.CAVE:
				_cave_tick(delta, player)
			SilverLayout.SLOPE:
				_slope_tick(delta, player)
			SilverLayout.SUMMIT:
				_summit_tick(p)
	_drop_tick(delta, player)


var _seen := -1


func _sync_snow() -> void:
	if _seen != field.snow.version:
		_seen = field.snow.version
		_floor(&"sv_origin", field.snow.origin * 0.5)


func _set_stage(s: int) -> void:
	SilverLayout.stage = s
	stage_t = 0.001
	var cfg: Dictionary = _c["stages"][s]
	SiteTheme.current().horde_k = float(cfg["horde_k"])
	var horde := _horde()
	if horde != null and horde.run_cast != null and not (cfg["types"] as Array).is_empty():
		horde.run_cast.favor(cfg["types"], 3.0, 0.35)


# ---------------------------------------------------------------- a placa

## A placa se soltou: leva quem estava em cima. Nunca fere o jogador.
func _release(player: Node2D) -> void:
	slides += 1
	var mid := field.slab_mid()
	Sfx.at(Sfx.QUAKE, mid)
	Cam.kick_in(get_tree(), 4.0)
	for k in range(0, field.slab.size(), 5):
		Parts.burst(get_tree(), Parts.DUST, field.slab[k], 2, 90.0, PI * 0.5, 1.6, Color("dfe8f6"), 12.0, 0.7)
	var c: Dictionary = _c["slab"]
	_foes_in(field.in_slab, float(c["foe_k"]), float(c["boss_k"]), float(c["stun_s"]), "Placa")
	match SilverLayout.stage:
		SilverLayout.FOREST: # pinheiro laçado larga a neve toda em volta
			for q in SilverArt.pines():
				if absf(q.x - mid.x) < 700.0 and absf(q.y - mid.y) < 700.0 and field.in_slab(q):
					_drop(q + Vector2(0, 18), 0.5, float(_c["pine"]["loop_r"]), SNOW, 0)
		SilverLayout.CAVE: # o tranco solta as de cima, dentro da placa
			var n := int(_c["spike"]["loop_n"])
			var step := maxi(1, field.slab.size() / n)
			for k in n:
				_drop(field.slab[(k * step) % field.slab.size()].lerp(mid, 0.45 + 0.25 * float(k % 2)), 0.3 + 0.10 * float(k), float(_c["spike"]["r"]) + 14.0, SPIKE, 0)
	if SilverLayout.stage < SilverLayout.SUMMIT:
		player.set("hp", maxf(float(player.get("hp")), minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * float(c["heal"]))))


## Fere quem está na área (`inside`): fração da vida na horda e nos chefes.
func _foes_in(inside: Callable, foe_k: float, boss_k: float, stun: float, src: String) -> int:
	var n := 0
	var horde := _horde()
	if horde != null:
		for i in range(horde.count - 1, -1, -1):
			if (horde.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_AIRBORNE)) == 0 and bool(inside.call(horde.pos[i])):
				n += 1
				if stun > 0.0:
					horde.stun_for(i, stun)
				horde.hurt(i, horde.max_hp[i] * foe_k, src)
	slid += n
	for b in Combat.enemy_nodes():
		if is_instance_valid(b) and bool(inside.call((b as Node2D).global_position)):
			b.call("hurt", float(b.get("max_hp")) * boss_k, src)
	return n


# ---------------------------------------------------------------- o que cai

func _drop(at: Vector2, warn: float, r: float, kind: int, harm: int) -> void:
	drop_at.append((at * 0.5).round() * 2.0)
	drop_t.append(warn)
	drop_len.append(warn)
	drop_r.append(r)
	drop_kind.append(kind)
	drop_harm.append(harm)


func _drop_tick(delta: float, player: Node2D) -> void:
	for i in range(drop_at.size() - 1, -1, -1):
		drop_t[i] -= delta
		if drop_t[i] > 0.0:
			continue
		var at := drop_at[i]
		var r := drop_r[i]
		var kind := int(drop_kind[i])
		var c: Dictionary = _c["pine"] if kind == SNOW else _c["spike"]
		Sfx.at(Sfx.LAND if kind == SNOW else Sfx.BREAK, at)
		Parts.burst(get_tree(), Parts.DUST, at, 6, 130.0, -PI * 0.5, TAU, Color("e8f0fa") if kind == SNOW else Color("a8a2b4"), 11.0, 0.6)
		if kind == SPIKE:
			Parts.burst(get_tree(), Parts.DEBRIS, at, 5, 200.0, -PI * 0.5, 2.4, Color("5a5670"), 4.0, 0.6, at.y + 6.0)
			field.snow.open_disc(at, r * 0.8, 6.0)
		if drop_harm[i] == 1 and player.global_position.distance_squared_to(at) < pow(r + 7.0, 2.0):
			_hurt(player, float(c["dmg"]), SOURCES[kind])
			if kind == SNOW:
				player.call("wade", 0.6, 1.4)
		var r2 := r * r
		_foes_in(func(q: Vector2) -> bool: return q.distance_squared_to(at) < r2, float(c["foe_k"]), 0.01, 0.8, SOURCES[kind])
		drop_at.remove_at(i)
		drop_t.remove_at(i)
		drop_len.remove_at(i)
		drop_r.remove_at(i)
		drop_kind.remove_at(i)
		drop_harm.remove_at(i)


func _hurt(player: Node2D, dmg: float, src: String) -> void:
	hits += 1
	player.call("hurt", dmg * float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat), src, Stats.PHYSICAL, Mastery.type_index("ice" if src != "Estalactite" else "rock"))


## Mata: o pinheiro carregado mais perto do caminho larga a neve do lado do jogador.
func _forest_tick(delta: float, player: Node2D) -> void:
	_drop_cd -= delta
	if _drop_cd > 0.0:
		return
	var c: Dictionary = _c["pine"]
	var p := player.global_position
	var best := 330.0 * 330.0
	var at := Vector2.INF
	for q in SilverArt.pines():
		var d := q.distance_squared_to(p)
		if d < best and d > 60.0 * 60.0:
			best = d
			at = q
	if at == Vector2.INF:
		_drop_cd = 1.0
		return
	_drop_cd = float(c["every"]) * Rng.elite.randf_range(0.8, 1.2)
	_drop(at + (p - at).limit_length(74.0), float(c["warn"]), float(c["r"]), SNOW, 1)
	Sfx.at(Sfx.TEMPLE_CREAK, at)


## Gruta: três estalactites em fila, no rumo do jogador.
func _cave_tick(delta: float, player: Node2D) -> void:
	_drop_cd -= delta
	if _drop_cd > 0.0:
		return
	var c: Dictionary = _c["spike"]
	_drop_cd = float(c["every"]) * Rng.elite.randf_range(0.8, 1.2)
	var p := player.global_position
	var v := Vector2(player.get("velocity"))
	var d := v.normalized() if v.length_squared() > 100.0 else Vector2.from_angle(Rng.elite.randf() * TAU)
	for k in int(c["n"]):
		var at := p + d * (float(k) * float(c["gap"]))
		if SilverLayout.inside(at):
			_drop(at, float(c["warn"]) + 0.22 * float(k), float(c["r"]), SPIKE, 1)
	Sfx.at(Sfx.SHAKE, p)


# ---------------------------------------------------------------- encosta

## A rocha à mostra é abrigo: a que a placa descobriu e a que o vento já tinha descoberto (peça BALD).
func sheltered(p: Vector2) -> bool:
	if field.snow.bare(p):
		return true
	for q in _bald:
		var d := (p - q) / Vector2(64.0, 30.0)
		if d.length_squared() < 1.0:
			return true
	return false


func _slope_tick(delta: float, player: Node2D) -> void:
	var g: Dictionary = _c["gust"]
	if gust_warn > 0.0:
		gust_warn -= delta
		if gust_warn <= 0.0:
			gusts += 1
			gust_t = float(g["secs"])
			Sfx.ui(Sfx.SURGE)
	elif gust_t > 0.0:
		gust_t -= delta
		field.wipe()
	else:
		_gust_cd -= delta
		if _gust_cd <= 0.0 and lane_y == INF and lane_warn <= 0.0:
			_gust_cd = float(g["every"])
			gust_warn = float(g["warn"])
			gust_dir = 1.0 if Rng.elite.randf() < 0.5 else -1.0
	_avalanche_tick(delta, player)


func _avalanche_tick(delta: float, player: Node2D) -> void:
	var c: Dictionary = _c["avalanche"]
	var p := player.global_position
	if lane_warn > 0.0:
		lane_warn -= delta
		if _tick % 9 == 0:
			for x in lane_x:
				Parts.burst(get_tree(), Parts.DUST, Vector2(x + Rng.elite.randf_range(-90.0, 90.0), maxf(lane_y0, p.y - 300.0)), 1, 60.0, PI * 0.5, 1.0, Color("f8e8e4"), 9.0, 0.6)
		if lane_warn <= 0.0:
			lane_y = lane_y0
			_aval_hit = false
			aval_n += 1
			Sfx.ui(Sfx.QUAKE)
			Cam.rumble_in(get_tree(), 3.0, 1.2)
		return
	if lane_y != INF:
		var was := lane_y
		lane_y += float(c["speed"]) * delta
		if not _aval_hit and in_lane(p.x, 7.0) and p.y > was - 70.0 and p.y < lane_y + 8.0 and not sheltered(p):
			_aval_hit = true
			_hurt(player, float(c["dmg"]), "Avalanche")
			player.call("wade", 0.5, 1.2)
		if _tick % 2 == 0:
			var lo := was - 60.0
			var hi := lane_y + 10.0
			var before := slid
			_foes_in(func(q: Vector2) -> bool: return q.y > lo and q.y < hi and in_lane(q.x, 0.0) and not field.snow.bare(q), float(c["foe_k"]) * 0.34, 0.002, 0.7, "Avalanche")
			aval_foes += slid - before
			slid = before
		if lane_y >= lane_y1:
			lane_y = INF
		return
	_aval_cd -= delta
	if _aval_cd > 0.0 or gust_warn > 0.0:
		return
	_aval_cd = float(c["every"])
	begin_avalanche(p)


func in_lane(x: float, more: float) -> bool:
	for c in lane_x:
		if absf(x - c) < lane_w * 0.5 + more:
			return true
	return false


## Anuncia as faixas: a do meio no jogador, as outras com um vão certo entre elas.
func begin_avalanche(p: Vector2) -> void:
	var c: Dictionary = _c["avalanche"]
	var n := mini(3, 1 + int(stage_t / float(c["step_s"])))
	lane_x.clear()
	var gap := lane_w + float(c["gap"])
	for k in n:
		var off := 0.0 if k == 0 else gap * (1.0 if k == 1 else -1.0)
		lane_x.append(roundf((p.x + off) * 0.5) * 2.0)
	var b := SilverLayout.STAGES[SilverLayout.SLOPE]
	lane_y0 = maxf(float(b.position.y) * 32.0, p.y - 640.0)
	lane_y1 = minf(float(b.end.y) * 32.0, p.y + 640.0)
	lane_warn = float(c["warn"])
	Sfx.ui(Sfx.BOSS)


func _clear_danger() -> void:
	drop_at.clear()
	drop_t.clear()
	drop_len.clear()
	drop_r.clear()
	drop_kind.clear()
	drop_harm.clear()
	gust_warn = 0.0
	gust_t = 0.0
	lane_warn = 0.0
	lane_y = INF


# ---------------------------------------------------------------- acampamentos

func _door(c: int, is_north: bool, on: bool) -> void:
	if is_north:
		SilverLayout.north[c] = 1 if on else 0
	else:
		SilverLayout.south[c] = 1 if on else 0
	get_tree().call_group("clearing_map", "retile", SilverLayout.door_rect(c, is_north))


func _boss_near() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss")


## Segundos até a nevasca alcançar quem não entrou (INF: a passagem ainda não abriu).
func deadline() -> float:
	return _force[SilverLayout.stage] - float(_run.get("time")) if camp == OPEN else INF


func _camp_tick(delta: float, player: Node2D) -> void:
	var s := SilverLayout.stage
	if s >= SilverLayout.CAMPS:
		return
	var t := float(_run.get("time"))
	var p := player.global_position
	match camp:
		SHUT:
			if t >= _open[s] and (not _boss_near() or t >= _open[s] + float(_c["camps"][s]["wait"])):
				camp = OPEN
				_door(s, false, true)
				_announce("Passagem aberta ao norte: há um acampamento", 4.0, "shiny")
				Sfx.ui(Sfx.LEGEND)
		OPEN:
			if SilverLayout.camp_at(p) == s:
				_enter(s)
			elif t >= _force[s]:
				_sweep_player(player)
		INSIDE:
			_camp_t += delta
			_pick_tick(delta, p, player)
		PICKED:
			_camp_t += delta
			if p.y < float(SilverLayout.top(s) - SilverLayout.BAND) * 32.0:
				_climb(s)
			elif _camp_t >= float(_c["camp"]["push_s"]): # ficar para sempre na fogueira não vale
				_moving = true
				_announce("A nevasca empurra você montanha acima", 2.4, "tide")
				ScreenFade.play(get_tree(), 0.3, 0.2, 0.4, _land_north)


func _enter(s: int) -> void:
	camp = INSIDE
	_camp_t = 0.0
	pick = -1
	pick_t = 0.0
	_clear_danger()
	field.wipe()
	_door(s, false, false)
	add_to_group("gym_fight") # nada nasce até sair
	for node in Combat.enemy_nodes():
		node.queue_free()
	var horde := _horde()
	if horde != null:
		horde.clear()
		if horde.shots != null:
			horde.shots.clear()
		if horde.hazards != null:
			horde.hazards.clear()
	var elites := _run.get_node_or_null("Elite")
	if elites != null and elites.has_method("reset"):
		elites.call("reset")
	offers.clear()
	offer_at.clear()
	var c := SilverLayout.camp_px(s)
	for id: String in _c["camps"][s]["offers"]:
		offer_at.append(c + Vector2((float(offers.size()) - 1.0) * OFFER_X, -14.0))
		offers.append((_c["offers"] as Dictionary)[id])
		offers[-1]["id"] = id
	player_heal(float(_c["camp"]["heal"]))


func player_heal(k: float) -> void:
	var player := _player()
	player.set("hp", maxf(float(player.get("hp")), minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * k)))
	Sfx.ui(Sfx.HEAL)


func _pick_tick(delta: float, p: Vector2, player: Node2D) -> void:
	var on := -1
	for k in offer_at.size():
		if absf(p.x - offer_at[k].x) < 46.0 and absf(p.y - offer_at[k].y - 8.0) < 38.0:
			on = k
	if on != pick:
		pick = on
		pick_t = 0.0
	if on >= 0:
		pick_t += delta
	if pick_t >= float(_c["camp"]["pick_s"]):
		take(on, player)
	elif _camp_t >= float(_c["camp"]["stay_s"]):
		take(0, player)


## Fica com a oferta `k`; as outras o vento leva, e a passagem do norte abre.
func take(k: int, player: Node2D) -> void:
	var o := offers[k]
	picked.append(str(o["id"]))
	for gain: Array in o["perks"]:
		player.call("add_gate_perk", str(gain[0]), float(gain[1]))
	for q in offer_at.size():
		Parts.burst(get_tree(), Parts.SPARK if q == k else Parts.DUST, offer_at[q], 12, 170.0, -PI * 0.5 if q == k else 0.0, TAU if q == k else 0.7, Color("ffd968") if q == k else Color("eaf0fa"), 5.0 if q == k else 12.0, 0.8)
	pick = k
	camp = PICKED
	_camp_t = 0.0
	_door(SilverLayout.stage, true, true)
	_announce("%s: %s. Siga ao norte" % [o["name"], o["text"]], 3.6, "shiny")
	Sfx.ui(Sfx.LEVELUP)


## Passou do acampamento: o que ficou ao sul é neve, e o trecho seguinte começa.
func _climb(s: int) -> void:
	remove_from_group("gym_fight")
	_door(s, true, false)
	camp = SHUT
	offers.clear()
	offer_at.clear()
	var old := mini(SilverLayout.buried, SilverLayout.top(s) + 90)
	SilverLayout.buried = SilverLayout.top(s) + SilverLayout.NORTH_DOOR.y + 1
	get_tree().call_group("clearing_map", "retile", Rect2i(-50, SilverLayout.buried, 100, old - SilverLayout.buried))
	_set_stage(s + 1)
	_drop_cd = 5.0
	field.wipe()
	Cam.kick_in(get_tree(), 2.0)
	Sfx.ui(Sfx.LAND)
	if s + 1 < SilverLayout.SUMMIT:
		_announce(NAMES[s + 1], 2.6, "tide")
	else:
		add_to_group("gym_fight") # silêncio: ninguém nasce no cume


## A nevasca alcança quem ficou: perde vida e acorda na boca do acampamento.
func _sweep_player(player: Node2D) -> void:
	swept += 1
	_moving = true
	player.call("hurt_area", float(player.get("max_hp")) * float(_c["camp"]["lose"]), "Nevasca")
	if bool(player.get("down")):
		_moving = false
		return
	_announce("A nevasca levou você montanha acima", 2.4, "boss")
	ScreenFade.play(get_tree(), 0.3, 0.25, 0.4, _land_camp)


func _put(at: Vector2) -> void:
	_moving = false
	var player := _player()
	if player == null or _stopped:
		return
	player.global_position = at
	player.set("velocity", Vector2.ZERO)
	field.wipe()
	get_tree().call_group("clearing_map", "warp_to", at)


func _land_camp() -> void:
	_put(SilverLayout.camp_px(SilverLayout.stage) + Vector2(0, 70))


func _land_north() -> void:
	_put(Vector2(0, float(SilverLayout.top(SilverLayout.stage) - SilverLayout.BAND) * 32.0 - 40.0))


## Cume: do meio para o norte, o Red está lá.
func _summit_tick(p: Vector2) -> void:
	var b := SilverLayout.STAGES[SilverLayout.SUMMIT]
	if _done or p.y > float(b.get_center().y + 4) * 32.0:
		return
	_done = true
	_run.set("time", maxf(float(_run.get("time")), float(_run.get("run_s"))))
