class_name EliteRun
extends Node

## Calendário dos elites (plano 2026-12-08-elites, E1; js/systems/elite.js update). Filho do RunDirector, grupo "elite_run".
## O primeiro vem aos 3 min (+0–20 s), depois um a cada 80–100 s; 1 vivo até o min 12 e 2 depois; nunca em luta de chefe.
## Sorteia tudo no stream `Rng.elite`. O elite nasce dentro da vista (desvio intencional do web, que nasce fora): ver `entry_point`.
##
## Entrada épica sem pausa (E3): quando chega a hora, o calendário chama `herald`, que sorteia a espécie, o ponto e os afixos
## e põe o PRESSÁGIO (EliteOmen) no ponto; `omen_secs` s depois (relógio deste nó, passo fixo) o elite surge e grita
## (EliteEntrance). Um presságio em curso conta como elite vivo para o limite de 1 ou 2. `summon` (checks, dev) cria o
## elite na hora, já gritando. Nada aqui pausa a árvore nem mexe na escala de tempo.

signal arrived(elite: Node2D)
## O elite surgiu e começou a gritar (gancho para o som, quando houver; plano E3, decisão 8).
signal scream_started(elite: Node2D)

const GROUP := "elite_run"
const SCAN_EVERY := 0.5

var _next := 0.0
var _scan := 0.0
var live := 0 ## elites vivos mais presságios em curso (lido a cada SCAN_EVERY s)
var _run: Node
## Presságios em curso: {def, at, hp, dmg, spd, ids, sid, left, omen}. No máximo 2 (peça única, não é laço de massa).
var _pending: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(GROUP)
	_run = get_parent()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	reset()


func reset() -> void:
	_next = Elite.f("first") + Rng.elite.randf_range(0.0, Elite.f("first_jitter"))
	live = 0
	_scan = 0.0
	for pl in _pending:
		var omen: Variant = pl.get("omen")
		if omen is Node and is_instance_valid(omen):
			(omen as Node).queue_free()
	_pending.clear()


func _physics_process(delta: float) -> void:
	if _run == null:
		return
	var state := str(_run.get("state"))
	# A cena de estresse ("stress") também deixa o presságio correr, para medir a entrada.
	if state == "playing" or state == "stress":
		_tick_pending(delta)
	if state != "playing":
		return
	Elite.clock += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN_EVERY
		live = alive().size() + _pending.size()
	var t := float(_run.get("time"))
	if t < _next or boss_fight():
		return
	if live >= Elite.max_alive(t):
		_next = t + Elite.f("retry_full")
		return
	var ok := herald(t)
	_next = t + (Rng.elite.randf_range(Elite.f("every_lo"), Elite.f("every_hi")) if ok else Elite.f("retry_fail"))


## Elites vivos (nós do grupo "elite").
func alive() -> Array[Node]:
	var out: Array[Node] = []
	for n in get_tree().get_nodes_in_group("elite"):
		if n.is_inside_tree() and not n.is_queued_for_deletion():
			out.append(n)
	return out


## Presságios em curso (o elite ainda vai surgir).
func pending() -> int:
	return _pending.size()


## Luta de chefe em curso: o web não solta elite nessas horas (`bossFight`).
func boss_fight() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"finale") or Combat.boss_alive(&"boss") \
		or get_tree().get_first_node_in_group("rift_hold") != null or get_tree().get_first_node_in_group("gym_fight") != null


## Põe um elite agora, já gritando (checks e dev). `ids` força os afixos. Null se não achou onde pôr.
func summon(t: float, ids: Array[String] = []) -> Node2D:
	var plan := _plan(t, ids)
	return _arrive(plan) if not plan.is_empty() else null


## Começa a entrada: sorteia tudo agora e põe o presságio; o elite surge `omen_secs` s depois. false se não achou onde pôr.
func herald(t: float, ids: Array[String] = []) -> bool:
	var plan := _plan(t, ids)
	if plan.is_empty():
		return false
	var host: Node = get_tree().get_first_node_in_group("world")
	var secs := Elite.en("omen_secs")
	plan["left"] = secs
	if host != null:
		var omen := EliteOmen.new()
		omen.name = "EliteOmen"
		omen.setup(plan["ids"], secs)
		host.add_child(omen)
		omen.global_position = plan["at"]
		plan["omen"] = omen
	_pending.append(plan)
	live += 1
	return true


func _tick_pending(delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var pl := _pending[i]
		var left := float(pl["left"]) - delta
		pl["left"] = left
		if left > 0.0:
			continue
		_pending.remove_at(i)
		var omen: Variant = pl.get("omen")
		if omen is EliteOmen and is_instance_valid(omen):
			(omen as EliteOmen).release()
		_arrive(pl)


## Sorteia espécie, ponto e afixos (nesta ordem no `Rng.elite`). {} se não achou onde pôr.
func _plan(t: float, ids: Array[String]) -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return {}
	var horde := _run.get_parent().get_node_or_null("Horda") as HordeSystem
	var cast: RunCast = horde.run_cast if horde != null else null
	var sid := -1
	var dex := 19
	var hp_mul := 1.0
	var dmg_mul := 1.0
	var spd_mul := 1.0
	if cast != null and horde != null and horde.species_count() > 0:
		sid = cast.pick(t, Rng.elite)
		dex = int(horde.species_dex[sid])
		hp_mul = cast.hp_mul(t)
		dmg_mul = cast.dmg_mul(t)
		spd_mul = cast.spd_mul(t)
	var def := ShinyWild.def_of(cast, dex, sid)
	var flies := bool(def.get("hovers", false))
	var at := entry_point(player.global_position, flies)
	if is_nan(at.x):
		return {}
	var affixes := ids if not ids.is_empty() else Elite.pick_affixes(Elite.affix_count(t), Rng.elite)
	return {"def": def, "at": at, "hp": hp_mul, "dmg": dmg_mul, "spd": spd_mul, "ids": affixes, "sid": sid}


## O elite surge do plano e grita (EliteEntrance). O nome e os afixos em letras grandes são da HUD (hud_elites.gd), que
## ouve `scream_started`; o aviso de texto do web (`run.announce`) saiu.
func _arrive(plan: Dictionary) -> Node2D:
	var ids: Array[String] = plan["ids"]
	var e := Elite.spawn(get_tree(), plan["def"], plan["at"], float(plan["hp"]), float(plan["dmg"]), float(plan["spd"]), ids, int(plan["sid"]))
	if e == null:
		return null
	live = alive().size() + _pending.size()
	var cry := EliteEntrance.new()
	cry.name = "Entrance"
	e.add_child(cry)
	scream_started.emit(e)
	arrived.emit(e)
	return e


## Ponto de chegada: `entry_dist` px do jogador num ângulo sorteado, em chão livre (voador não precisa). NaN se não achou.
func entry_point(origin: Vector2, flies: bool) -> Vector2:
	var map := get_tree().get_first_node_in_group("clearing_map")
	var d := Elite.f("entry_dist")
	for i in int(Elite.f("entry_tries")):
		var a := Rng.elite.randf() * TAU
		var at := origin + Vector2(cos(a) * d, sin(a) * d * 0.9)
		if flies or map == null or not map.has_method("solid") or not map.solid(at):
			return at
	return Vector2(NAN, NAN)
