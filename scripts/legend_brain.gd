class_name LegendBrain
extends Node

## Cérebro dos lendários da fenda (plano docs/plans/2026-12-10-ataques-dos-lendarios.md). Filho "Brain" do corpo
## (WildEnemy, peça única: nó permitido, CLAUDE.md 1.1). Alterna: ataque especial (o corpo pára
## em Idle durante o aviso) · pausa `rest`. Os ataques liberados dependem de `legend_phase` do corpo (1, 2, 3) e vêm de
## data/legend_attacks.json (carregado uma vez). O dano é `power × k` do ataque; `power` sobe por fase em
## wild_enemy._legend_advance (×1,12, ×1,2). A pausa e o aviso encurtam por fase (phases[].rest, tele_k).
## Cada ataque só solta perigos em LegendHazards; o aviso vem sempre antes do golpe.

static var _book: Dictionary = {}

var power := 18.0
var gap := 0.9
var dex := 0
var cat := Stats.SPECIAL
## Para os checks e a HUD: último ataque, quantos saíram de cada id.
var last_id := ""
var fired := {}
var hazards: LegendHazards
var enabled := true

var attacks: Array[Dictionary] = []
var phases: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _body: Node2D
var _player: Node2D
var _opened_phase := 0
var _previous_target := Vector2.ZERO
var _motion := Vector2.ZERO
var _pattern: Dictionary
var _beat := 0.0
var _lead := 0.0
var _rest := 1.6
var _busy := false
var _center := Vector2.ZERO
var _arena_r := 352.0
var _tint := Color(0.7, 0.85, 1.0)
var _safe := 0 ## setor seguro do último ataque de setores
var _points := PackedVector2Array() ## pontos de cenário da arena (hastes, ...), em mundo
var _events: Array[Dictionary] = [] ## passos do ataque em curso: {t, op, ...}
var _ev_t := 0.0
var _dash_left := 0.0
var _dash_v := Vector2.ZERO
var _tk := 1.0 ## aviso base do ataque em curso (já com tele_k da fase)
var _block_hp := 2.0
var orbit_radius := 0.0
var pace := 1.0 ## multiplica a pausa (dificuldade do Mewtwo: boss_cd_mul)
var finale := false ## Mewtwo: sem arena; fases pela vida (70 % e 35 %)


static func _load_book() -> void:
	if not _book.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/legend_attacks.json"))
	if parsed is Dictionary:
		_book = parsed


## Tem ficha de ataques? (os outros lendários seguem no tiro simples)
static func has_kit(dex_id: int) -> bool:
	_load_book()
	return (_book.get("legends", {}) as Dictionary).has(str(dex_id))


## `wait`: pausa do tiro (gap da fase 1); `amount`: dano do tiro base; `dex_id`: ficha; `tint`: cor do tipo.
func setup(wait: float, amount: float, dex_id := 0, tint := Color(0.7, 0.85, 1.0), side := Stats.SPECIAL) -> void:
	_load_book()
	gap = wait
	power = amount
	dex = dex_id
	_tint = tint
	cat = side
	if hazards != null:
		hazards.cat = side
	_body = get_parent() as Node2D
	_rng.seed = int(dex_id) * 7919 + 17
	attacks.clear()
	phases.clear()
	var kit: Dictionary = (_book.get("legends", {}) as Dictionary).get(str(dex_id), {})
	for ph in kit.get("phases", _book.get("phases", [])):
		phases.append(ph as Dictionary)
	for a in kit.get("attacks", []):
		attacks.append(a as Dictionary)
	orbit_radius = float(kit.get("orbit_radius", 0.0))
	_rest = float(kit.get("opening_rest", 1.8))
	_opened_phase = 0
	finale = _body != null and _body.is_in_group("finale")
	_block_hp = 999.0 if dex_id == 145 else (3.0 if dex_id == 151 else 2.0) # as hastes do Zapdos não quebram
	if hazards != null:
		_bind_arena()


func _ready() -> void:
	var world := get_tree().get_first_node_in_group("world")
	var arena: Node = world.get_node_or_null("RiftArena") if world != null else null
	hazards = LegendHazards.new()
	hazards.name = "LegendHazards"
	hazards.cat = cat
	var host: Node = arena if arena != null else world
	if host != null:
		host.add_child(hazards)


## Lê da arena o centro, os bloqueadores e os pontos de cenário (depois do setup, que sabe qual é o lendário).
func _bind_arena() -> void:
	var world := get_tree().get_first_node_in_group("world")
	var arena: Node = world.get_node_or_null("RiftArena") if world != null else null
	var blocks := PackedVector3Array()
	if arena != null and arena.has_method("hazard_blockers"):
		blocks = arena.call("hazard_blockers")
	_center = (arena as Node2D).global_position if arena is Node2D else Vector2.ZERO
	_points = arena.call("hazard_points") if arena != null and arena.has_method("hazard_points") else PackedVector2Array()
	hazards.set_arena(_center, 0.0 if finale else _arena_r + 40.0, blocks, _block_hp)
	if arena != null and arena.has_method("bind_hazards"): arena.call("bind_hazards", hazards) # a arena mostra a vida dos bloqueadores


func _exit_tree() -> void:
	if hazards != null and is_instance_valid(hazards):
		hazards.clear()


func phase() -> int:
	if finale and _body != null:
		var r := float(_body.get("hp")) / maxf(float(_body.get("max_hp")), 1.0)
		return 1 if r > 0.70 else (2 if r > 0.35 else 3)
	return clampi(int(_body.get("legend_phase")) if _body != null else 1, 1, 3)


## Ataques liberados na fase atual.
func available() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ph := phase()
	for a in attacks:
		if int(a.get("phase", 1)) <= ph:
			out.append(a)
	return out


func _physics_process(delta: float) -> void:
	if _body == null or hazards == null or not enabled:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player != null:
			_previous_target = _player.global_position
		return
	if dex == 150:
		_motion = _motion.lerp((_player.global_position - _previous_target) / delta, 0.25)
		_previous_target = _player.global_position
	if float(_body.get("hp")) <= 0.0:
		return
	if float(_body.get("legend_lock")) > 0.0:
		return # mudando de fase: nada de ataque
	if _dash_left > 0.0:
		_dash_left -= delta
		_body.global_position += _dash_v * delta
		_body.set("hold_t", maxf(float(_body.get("hold_t")), 0.1))
	if _busy:
		_ev_t += delta
		_run_events()
		if hazards.busy() == 0 and _events.is_empty():
			_busy = false
			hazards.drop_temp_blockers()
			_rest = _pick_rest()
		return
	_rest -= delta
	if _rest <= 0.0 and not attacks.is_empty():
		start(_pick())


func _phase_num(key: String, fallback: float) -> float:
	var i := phase() - 1
	if i < phases.size():
		return float(phases[i].get(key, fallback))
	return fallback


func _pick_rest() -> float:
	return _phase_num("rest", 2.4) * _rng.randf_range(0.9, 1.15) * pace


func _pick() -> Dictionary:
	var pool := available()
	var ph := phase()
	if dex == 150 and ph > _opened_phase:
		_opened_phase = ph
		for a in pool:
			if a["id"] == phases[ph - 1]["opening"]:
				return a
	var total := 0.0
	for a in pool:
		if str(a.get("id", "")) == last_id and pool.size() > 1:
			continue
		total += _weight(a, ph)
	var roll := _rng.randf() * total
	for a in pool:
		if str(a.get("id", "")) == last_id and pool.size() > 1:
			continue
		roll -= _weight(a, ph)
		if roll <= 0.0:
			return a
	return pool[pool.size() - 1]


func _weight(a: Dictionary, ph: int) -> float:
	var w := float(a.get("w", 1.0))
	if ph > 1 and int(a.get("phase", 1)) == ph:
		w *= 1.6 # o que acabou de ser liberado aparece mais
	return w


## Dispara um ataque (também usado pelos checks e pelo painel de desenvolvimento).
func start(a: Dictionary) -> void:
	var id := str(a.get("id", ""))
	var wait := float(a.get("tele", 1.0)) * _phase_num("tele_k", 1.0)
	var dmg := power * float(a.get("k", 1.0))
	if finale:
		dmg *= [1.0, 1.12, 1.2][phase() - 1] # o lendário da fenda recebe isto em wild_enemy._legend_advance
		_center = _player.global_position
	if dex == 150:
		_pattern = a["pattern"]
		_beat = _phase_num("beat", 0.34)
		_lead = _phase_num("lead", 0.18)
	last_id = id
	fired[id] = int(fired.get(id, 0)) + 1
	_busy = true
	_tk = wait
	_ev_t = 0.0
	_events.clear()
	# O chefe fica parado, de frente, até o aviso acabar.
	_body.set("hold_t", wait + 0.25)
	var o := _body.global_position
	var p := _player.global_position
	match id:
		"blizzard":
			_cast_blizzard(o, p, wait, dmg)
		"shards":
			_cast_shards(o, wait, dmg)
		"twisters":
			_cast_twisters(wait, dmg)
		"spikes":
			_cast_spikes(wait, dmg, false)
		"polar":
			_cast_polar(o, wait, dmg)
		"freeze":
			_cast_spikes(wait, dmg, true)
		"shock":
			_cast_shock(o, p, wait, dmg)
		"drill":
			_cast_drill(o, p, wait, dmg)
		"thunder":
			_cast_thunder(wait, dmg)
		"orbs":
			_cast_orbs(o, p, wait, dmg)
		"rods":
			_cast_rods(wait, dmg)
		"volt":
			_cast_volt(wait, dmg)
		"flare":
			_cast_flare(o, p, wait, dmg)
		"twister":
			_cast_fire_twister(wait, dmg)
		"fissure":
			_cast_fissure(wait, dmg)
		"feather":
			_cast_feather(o, p, wait, dmg)
		"blaze":
			_cast_blaze(p, wait, dmg)
		"embers":
			_cast_embers(p, wait, dmg)
		"fan":
			_cast_fan(o, p, wait, dmg)
		"twins":
			_cast_twins(p, wait, dmg)
		"cshards":
			_cast_cshards(p, wait, dmg)
		"decoys":
			_cast_decoys(p, wait, dmg)
		"rings":
			_cast_psy_rings(wait, dmg)
		"rupture":
			_cast_rupture(wait, dmg)
		"shadow_ball":
			_cast_shadow_ball(o, p, wait, dmg)
		"psychic":
			_cast_marks(wait, dmg, false)
		"barrier":
			_cast_barrier(o, p, wait, dmg)
		"mind_wave":
			_cast_wave(o, wait, dmg, false)
		"confuse":
			_cast_confuse(o, p, wait, dmg)
		"siege":
			_cast_siege(p, wait, dmg)
		"clones":
			_cast_clones(p, wait, dmg)
		"pulse":
			_cast_wave(o, wait, dmg, true)
		"shatter":
			_cast_shatter(o, wait, dmg)
		"storm":
			_cast_marks(wait, dmg, true)
		_:
			_busy = false


func _skin(i: int, sk: int) -> void:
	if i >= 0:
		hazards.skin[i] = sk


# --- Articuno ---

func _cast_blizzard(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	var d := p - o
	var swing := 1.9 * (1.0 if _rng.randf() < 0.5 else -1.0)
	var i := hazards.add_cone(o, d, 0.44, 430.0, 0.0, wait, 2.0, dmg, _tint, LegendHazards.F_AIM)
	if i >= 0:
		hazards.skin[i] = LegendHazards.SK_BLIZZARD
		hazards.spin[i] = swing
		hazards.ring0[i] = 0.3


func _cast_shards(o: Vector2, wait: float, dmg: float) -> void:
	var off := _rng.randf() * TAU
	for w in 3:
		for n in 12:
			var ang := off + float(w) * 0.26 + TAU * float(n) / 12.0
			_skin(hazards.add_bolt(o, Vector2.from_angle(ang) * 150.0, 7.0, 0.55 * float(w), wait, 3.2, dmg, _tint, LegendHazards.F_BLOCK), LegendHazards.SK_SHARD)


func _cast_twisters(wait: float, dmg: float) -> void:
	var base := _rng.randf() * TAU
	for n in 3:
		var ang := base + TAU * float(n) / 3.0
		var at := _center + Vector2.from_angle(ang) * 230.0
		var i := hazards.add_circle(at, 44.0, 0.0, wait, 5.0, dmg, _tint, LegendHazards.F_ZONE | LegendHazards.F_PULL)
		if i >= 0:
			hazards.skin[i] = LegendHazards.SK_TWISTER
			hazards.vel[i] = (_center - at).normalized().rotated(0.7) * 46.0
			hazards.thick[i] = 70.0


## Quatro setores de 90° em volta do centro da arena; um é seguro. Com `close`, o anel de gelo fecha em seguida
## (abertura no setor seguro).
func _cast_spikes(wait: float, dmg: float, close: bool) -> void:
	_safe = _rng.randi() % 4
	for s in 4:
		if s == _safe:
			continue
		var mid := -PI + (PI / 2.0) * (float(s) + 0.5)
		_skin(hazards.add_cone(_center, Vector2.from_angle(mid), PI / 4.0 + 0.02, _arena_r + 30.0, 0.0, wait, 0.4, dmg, _tint), LegendHazards.SK_SPIKE)
	if close:
		var gap_mid := -PI + (PI / 2.0) * (float(_safe) + 0.5)
		_skin(hazards.add_ring(_center, _arena_r + 20.0, 36.0, 26.0, gap_mid, 0.38, wait + 0.5, wait, 1.7, dmg * 0.9, _tint), LegendHazards.SK_FREEZE)


func _cast_polar(o: Vector2, wait: float, dmg: float) -> void:
	var d := (_player.global_position - o)
	var i := hazards.add_line(o, d, 760.0, 70.0, 0.0, wait, 0.45, dmg, _tint, LegendHazards.F_AIM | LegendHazards.F_BLOCK)
	if i >= 0:
		hazards.skin[i] = LegendHazards.SK_POLAR
		hazards.ring0[i] = 0.4


# --- Passos com tempo ---

func _at(secs: float, op: String, data := {}) -> void:
	var e := {"t": secs, "op": op}
	e.merge(data)
	_events.append(e)


func _hold(secs: float) -> void:
	_body.set("hold_t", maxf(float(_body.get("hold_t")), secs))


func _run_events() -> void:
	var i := _events.size() - 1
	while i >= 0:
		var e := _events[i]
		if _ev_t >= float(e["t"]):
			_events.remove_at(i)
			_do_event(e)
		i -= 1


func _do_event(e: Dictionary) -> void:
	var dmg: float = float(e.get("dmg", 0.0))
	match str(e["op"]):
		"dash":
			var d := Vector2.RIGHT
			for h in hazards.count:
				if hazards.skin[h] == int(e["skin"]):
					d = hazards.dir[h]
			_dash_v = d * float(e.get("speed", 1500.0))
			_dash_left = float(e.get("dur", 0.35))
			_hold(_dash_left + 0.2)
		"strike":
			var at := _player.global_position
			_skin(hazards.add_circle(at, 52.0, 0.0, _tk * 0.85, 0.3, dmg, _tint), LegendHazards.SK_THUNDER)
		"twins":
			_spawn_twins(dmg, _tk * 0.7)
		"psychic", "storm":
			# A previsão trava assim que a marca aparece. Mudar de direção é uma defesa.
			var storm: bool = e["op"] == "storm"
			var n := int(e["n"])
			var at := _player.global_position
			if n % 2 == 1:
				at += _motion * _lead * float(_pattern["anticipation"])
			var radius := float(_pattern["radius"])
			_skin(hazards.add_circle(at, radius, 0.0, _tk, 0.22, dmg, _tint), LegendHazards.SK_STORM if storm else LegendHazards.SK_PSYCHIC)
			if storm and n % 3 == 0:
				var side := _motion.normalized().orthogonal() if _motion.length_squared() > 1.0 else Vector2.RIGHT
				for sign_x: int in [-1, 1]:
					var flank := at + side * float(_pattern["offset"]) * sign_x
					_skin(hazards.add_circle(flank, radius, 0.0, _tk, 0.22, dmg, _tint), LegendHazards.SK_STORM)


func _angle_to(a: Vector2, b: Vector2) -> float:
	return (b - a).angle()


# --- Zapdos ---

func _cast_shock(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	var base := _angle_to(o, p)
	for n in 7:
		var a := base + deg_to_rad(12.0) * float(n - 3)
		_skin(hazards.add_line(o, Vector2.from_angle(a), 560.0, 22.0, 0.0, wait, 0.3, dmg, _tint, LegendHazards.F_BLOCK), LegendHazards.SK_SHOCK)


func _cast_drill(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	var i := hazards.add_line(o, p - o, 640.0, 44.0, 0.0, wait, 0.35, dmg, _tint, LegendHazards.F_AIM)
	if i >= 0:
		hazards.skin[i] = LegendHazards.SK_DRILL
		hazards.ring0[i] = 0.25
	_at(wait, "dash", {"skin": LegendHazards.SK_DRILL, "speed": 1700.0, "dur": 0.35})


func _cast_thunder(wait: float, dmg: float) -> void:
	_hold(0.5 * 5.0 + wait)
	for n in 5:
		_at(0.5 * float(n), "strike", {"dmg": dmg})


func _cast_orbs(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	for n in 2:
		var at := o + Vector2.from_angle(_rng.randf() * TAU) * 60.0
		_skin(hazards.add_bolt(at, (p - at).normalized() * 70.0, 20.0, 0.5 * float(n), wait, 4.5, dmg, _tint,
				LegendHazards.F_BLOCK | LegendHazards.F_HOME), LegendHazards.SK_ORB)


## Para-raios (cenário): duas hastes vizinhas acendem e ligam um arco entre elas; as hastes também descarregam em volta.
func _cast_rods(wait: float, dmg: float) -> void:
	if _points.size() < 4:
		_busy = false
		return
	var a := _rng.randi() % 4
	for round_ in 2:
		var ia := (a + 2 * round_) % 4
		var ib := (ia + 1) % 4
		var delay := float(round_) * (wait + 1.3)
		var pa := _points[ia]
		var pb := _points[ib]
		_skin(hazards.add_line(pa, pb - pa, pa.distance_to(pb), 36.0, delay, wait, 1.0, dmg * 0.8, _tint), LegendHazards.SK_ARC)
		for pt in [pa, pb]:
			_skin(hazards.add_circle(pt, 58.0, delay, wait, 0.5, dmg, _tint), LegendHazards.SK_THUNDER)
	_hold(wait * 2.0 + 2.4)


## Alta Voltagem: três faixas do circuito; em cada rodada uma fica sem carga (a laje segura).
func _cast_volt(wait: float, dmg: float) -> void:
	var radii := [60.0, 165.0, 270.0]
	for r in 3:
		var safe := _rng.randi() % 3
		var delay := float(r) * (wait + 0.7 + 0.4)
		for b in 3:
			if b != safe:
				_skin(hazards.add_ring(_center, float(radii[b]), float(radii[b]), 100.0, 0.0, 0.0, delay, wait, 0.7, dmg, _tint), LegendHazards.SK_VOLT)
	_hold(3.0 * (wait + 1.1))


# --- Moltres ---

func _cast_flare(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	var base := _angle_to(o, p)
	for n in 3:
		var a := base + deg_to_rad(14.0) * float(n - 1)
		_skin(hazards.add_line(o, Vector2.from_angle(a), 560.0, 30.0, 0.0, wait, 0.35, dmg, _tint), LegendHazards.SK_FLARE)


func _cast_fire_twister(wait: float, dmg: float) -> void:
	var at := _center + Vector2.from_angle(_rng.randf() * TAU) * 300.0
	var i := hazards.add_circle(at, 54.0, 0.0, wait, 6.0, dmg, _tint, LegendHazards.F_ZONE | LegendHazards.F_PULL)
	if i >= 0:
		hazards.skin[i] = LegendHazards.SK_FIRE_TWISTER
		hazards.vel[i] = (_center - at + Vector2.from_angle(_rng.randf() * TAU) * 90.0).normalized() * 70.0
		hazards.thick[i] = 60.0


## Fissura e Pista (cenário): cinco fendas saem do centro uma a uma e a pista do estádio acende; o chão entre as fendas, dentro do campo, é seguro.
func _cast_fissure(wait: float, dmg: float) -> void:
	var off := _rng.randf() * TAU
	for n in 5:
		_skin(hazards.add_line(_center, Vector2.from_angle(off + TAU * float(n) / 5.0), 380.0, 46.0, 0.3 * float(n), wait, 0.6, dmg, _tint), LegendHazards.SK_FISSURE)
	_skin(hazards.add_ring(_center, 330.0, 330.0, 70.0, 0.0, 0.0, 0.7, wait, 0.9, dmg * 0.8, _tint), LegendHazards.SK_TRACK)
	_hold(wait + 2.0)


func _cast_feather(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	for n in 2:
		var side := 1.0 if n == 0 else -1.0
		var v := Vector2.from_angle(_angle_to(o, p) + 0.5 * side) * 120.0
		var i := hazards.add_bolt(o, v, 14.0, 0.0, wait, 3.5, dmg, _tint, LegendHazards.F_TRAIL)
		if i >= 0:
			hazards.skin[i] = LegendHazards.SK_FEATHER
			hazards.spin[i] = -0.8 * side


func _cast_blaze(p: Vector2, wait: float, dmg: float) -> void:
	var ang := _angle_to(_center, p)
	_skin(hazards.add_cone(_center, Vector2.from_angle(ang), 0.55, _arena_r + 30.0, 0.0, wait, 1.0, dmg, _tint), LegendHazards.SK_BLAZE)
	_skin(hazards.add_circle(_center, 120.0, wait + 0.5, wait * 0.8, 1.2, dmg, _tint), LegendHazards.SK_BLAZE)
	_hold(wait * 1.8 + 2.0)


func _cast_embers(p: Vector2, wait: float, dmg: float) -> void:
	for n in 14:
		var at := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20.0, 150.0) if _rng.randf() < 0.6 \
				else _center + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, _arena_r - 30.0)
		var delay := 0.14 * float(n)
		_skin(hazards.add_circle(at, 30.0, delay, wait, 0.3, dmg, _tint), LegendHazards.SK_EMBER)
		_skin(hazards.add_circle(at, 26.0, delay + wait + 0.3, 0.05, 2.0, dmg * 0.5, _tint, LegendHazards.F_ZONE), LegendHazards.SK_PUDDLE)
	_hold(14.0 * 0.14 + wait)


# --- Mew ---

func _cast_fan(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	var base := _angle_to(o, p)
	for n in 5:
		_skin(hazards.add_line(o, Vector2.from_angle(base + deg_to_rad(11.0) * float(n - 2)), 540.0, 14.0, 0.0, wait, 0.25, dmg, _tint), LegendHazards.SK_FAN)


func _spawn_twins(dmg: float, wait: float) -> void:
	var p := _player.global_position
	var a := _rng.randf() * TAU
	for n in 2:
		var at := p + Vector2.from_angle(a + PI * float(n)) * 150.0
		_skin(hazards.add_bolt(at, (p - at).normalized() * 260.0, 11.0, 0.0, wait, 1.4, dmg, _tint), LegendHazards.SK_TWIN)


func _cast_twins(p: Vector2, wait: float, dmg: float) -> void:
	_spawn_twins(dmg, wait)
	_at(0.7, "twins", {"dmg": dmg})
	_hold(wait + 1.2)


func _cast_cshards(p: Vector2, wait: float, dmg: float) -> void:
	var a := _rng.randf() * TAU
	for n in 3:
		var at := _center + Vector2.from_angle(a + TAU * float(n) / 3.0) * 260.0
		var i := hazards.add_line(at, p - at, 700.0, 16.0, 0.0, wait, 0.3, dmg, _tint, LegendHazards.F_AIM | LegendHazards.F_BLOCK)
		if i >= 0:
			hazards.skin[i] = LegendHazards.SK_CRYSTAL_SHOT
			hazards.ring0[i] = 0.3


func _cast_decoys(p: Vector2, wait: float, dmg: float) -> void:
	var a := _rng.randf() * TAU
	var real := _rng.randi() % 3
	for n in 3:
		var at := p + Vector2.from_angle(a + TAU * float(n) / 3.0) * 170.0
		var i := hazards.add_circle(at, 44.0 if n == real else 30.0, 0.0, wait, 0.35, 0.0, _tint)
		if i >= 0:
			hazards.skin[i] = LegendHazards.SK_DECOY
			hazards.thick[i] = 1.0 if n == real else 0.0
		if n == real:
			_body.global_position = at
			var l := hazards.add_line(at, p - at, 560.0, 40.0, 0.0, wait, 0.35, dmg, _tint, LegendHazards.F_AIM)
			if l >= 0:
				hazards.skin[l] = LegendHazards.SK_PSY_DASH
				hazards.ring0[l] = 0.25
	_at(wait, "dash", {"skin": LegendHazards.SK_PSY_DASH, "speed": 1500.0, "dur": 0.35})


func _cast_psy_rings(wait: float, dmg: float) -> void:
	var g := _rng.randf() * TAU
	for n in 3:
		_skin(hazards.add_ring(_center, 24.0, 390.0, 26.0, g, 0.42, 1.1 * float(n), wait * 0.9, 1.7, dmg, _tint), LegendHazards.SK_PSY_RING)
		g += PI * 0.66 * (1.0 if _rng.randf() < 0.5 else -1.0)
	_hold(2.2 + wait)


## Ruptura (cenário criado pelo chefe): três cristais saem do chão; a onda do centro só é cortada por quem está atrás de um.
func _cast_rupture(wait: float, dmg: float) -> void:
	_body.global_position = _center + Vector2(0, -40)
	var a := _rng.randf() * TAU
	for n in 3:
		hazards.add_blocker(_center + Vector2.from_angle(a + TAU * float(n) / 3.0) * 190.0, 26.0, 2.0)
	_skin(hazards.add_ring(_center, 20.0, 410.0, 60.0, 0.0, 0.0, 0.0, wait, 1.1, dmg, _tint, LegendHazards.F_BLOCK), LegendHazards.SK_RUPTURE)
	_hold(wait + 1.4)


# --- Mewtwo (boss da região; sem arena: o centro é o jogador no momento do ataque) ---

func _cast_shadow_ball(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	# Os leques se intercalam por meio intervalo. O alvo é travado antes da primeira salva.
	var base := _angle_to(o, p + _motion * _lead)
	var speed := _phase_num("speed", 370.0)
	var volleys := int(_phase_num("volleys", 2))
	var step := deg_to_rad(float(_pattern["spread_deg"]))
	var count := int(_pattern["count"])
	for j in volleys:
		var n := count - j % 2
		for i in n:
			var ray := Vector2.from_angle(base + step * (i - (n - 1) * 0.5))
			var z := hazards.add_bolt(o + ray * 34.0, ray * speed, float(_pattern["radius"]), j * _beat, wait, float(_pattern["range"]) / speed, dmg, _tint)
			_skin(z, LegendHazards.SK_SHADOW_BALL)
	_hold(wait + (volleys - 1) * _beat)


func _cast_marks(wait: float, dmg: float, storm: bool) -> void:
	var count := int(_pattern["count"])
	var beat := _beat * (0.8 if storm else 1.0)
	_hold((count - 1) * beat + wait)
	for n in count:
		_at(beat * n, "storm" if storm else "psychic", {"dmg": dmg, "n": n})


## O vão central fica exposto. Quem entra na sombra de uma coluna evita o disparo.
func _cast_barrier(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	var d := Vector2.from_angle(_angle_to(o, p))
	for side: int in [-1, 1]:
		hazards.add_blocker(o + d * float(_pattern["depth"]) + d.orthogonal() * float(_pattern["offset"]) * side, 22.0, 2.0)
	var i := hazards.add_line(o, d, float(_pattern["range"]), float(_pattern["width"]), 0.0, wait, 0.36, dmg, _tint, LegendHazards.F_AIM | LegendHazards.F_BLOCK)
	if i >= 0:
		hazards.skin[i] = LegendHazards.SK_BARRIER
		hazards.ring0[i] = float(_pattern["lock"])
	_hold(wait + 0.36)


func _cast_wave(o: Vector2, wait: float, dmg: float, double: bool) -> void:
	# A saída sempre fica perto do eixo do alvo. No pulso ela troca de lado.
	var axis := _angle_to(o, _player.global_position)
	var offset := float(_pattern["offset"]) * (-1 if _rng.randi() % 2 else 1)
	var reach := float(_pattern["range"])
	var life := reach / _phase_num("speed", 445)
	for n in (2 if double else 1):
		var delay := float(_pattern["interval"]) * n if double else 0.0
		var gap := axis + offset * (1 - 2 * n)
		var i := hazards.add_ring(o, 20, reach, float(_pattern["width"]), gap, float(_pattern["gap"]), delay, wait, life, dmg, _tint)
		_skin(i, LegendHazards.SK_PULSE if double else LegendHazards.SK_MIND_WAVE)
	_hold(wait + life)


func _cast_confuse(o: Vector2, p: Vector2, wait: float, dmg: float) -> void:
	var sweep := float(_pattern["sweep"]) * (-1 if _rng.randi() % 2 else 1)
	var axis := _angle_to(o, p)
	var duration := 4.0 * _beat
	for n in 2:
		var ray := Vector2.from_angle(axis - sweep + signf(sweep) * float(_pattern["overshoot"]) + n * PI)
		var i := hazards.add_line(o, ray, float(_pattern["range"]), float(_pattern["width"]), 0.0, wait, duration, dmg, _tint, LegendHazards.F_AIM)
		if i >= 0:
			hazards.skin[i] = LegendHazards.SK_CONFUSE
			hazards.ring0[i] = wait # sem girar antes de disparar
			hazards.spin[i] = sweep / duration
	_hold(wait + duration)


## O anel explode primeiro. A marca central força uma saída depois da detonação.
func _cast_siege(p: Vector2, wait: float, dmg: float) -> void:
	var a := _rng.randf() * TAU
	var count := int(_pattern["count"])
	for n in count:
		var at := p + Vector2.from_angle(a + TAU * n / count) * float(_pattern["orbit"])
		_skin(hazards.add_circle(at, float(_pattern["radius"]), 0.0, wait, 0.25, dmg, _tint), LegendHazards.SK_SIEGE)
	_skin(hazards.add_circle(p, float(_pattern["radius"]), wait, wait, 0.24, dmg, _tint), LegendHazards.SK_PSYCHIC)
	_hold(2.0 * wait)


func _cast_clones(p: Vector2, wait: float, dmg: float) -> void:
	var axis := _angle_to(_body.global_position, p)
	var sign_y := 1 if _rng.randi() % 2 else -1
	for n in 3:
		var d := Vector2.from_angle(axis + sign_y * n * PI / 3.0)
		var at := _body.global_position if n == 0 else p - d * float(_pattern["offset"])
		_skin(hazards.add_line(at, d, float(_pattern["range"]), float(_pattern["width"]), n * _beat, wait, 0.24, dmg, _tint), LegendHazards.SK_CLONE)
	_hold(wait + 2 * _beat)


## Alternância em três tempos. O terceiro repete os setores da primeira batida.
func _cast_shatter(o: Vector2, wait: float, dmg: float) -> void:
	var count := int(_pattern["count"])
	var step := TAU / count
	var axis := _angle_to(o, _player.global_position)
	# Sempre há uma fronteira a um passo do alvo, inclusive quando ele está longe.
	axis += (step * 0.5 - float(_pattern["margin"])) * (-1 if _rng.randi() % 2 else 1)
	for beat in 3:
		for n in range(beat % 2, count, 2):
			var ray := Vector2.from_angle(axis + step * n)
			var i := hazards.add_cone(o, ray, step * 0.5, float(_pattern["range"]), beat * (wait + 0.24), wait, 0.24, dmg, _tint)
			_skin(i, LegendHazards.SK_SHATTER)
	_hold(3 * (wait + 0.24))
