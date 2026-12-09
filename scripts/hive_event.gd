class_name HiveEvent
extends Node

## Colmeia, o evento da Floresta de Viridian (plano docs/plans/2026-12-09-kanto.md, fatia K2). Filho "Hive" do
## RunDirector, criado só quando o tema do local tem `event.id = "hive"` (SiteTheme). Calendário próprio no relógio da
## run (o port não tem a janela de eventos global do web, js/systems/events.js; ver o Registro K2): o 1º em `first` s,
## depois a cada every_lo..every_hi s, nunca com chefe vivo (marco, final, fenda) nem a menos de `clear_of_mark` s do
## próximo chefe de marco ou do final (RunDirector.next_boss_at). O Beedrill-rei é um elite sem afixos (Elite.spawn,
## grito de entrada e espólio de elite); o cérebro HiveKing chama os enxames e os ferrões por `secs` s. Derrubado no
## tempo: espólio de elite e um baú pequeno onde caiu; vivo no fim: vai embora sem nada.
## Sorteios no stream `Rng.elite` (o mesmo dos elites). Números em data/site_themes.json (events.hive).

signal started(king: Node2D)
signal ended(killed: bool)

const GROUP := "hive_king"
const ChestScript := preload("res://scripts/chest.gd")

## Quantas Colmeias começaram, quantos reis caíram e quantos foram embora (checks).
var started_n := 0
var killed_n := 0
var fled_n := 0
var king: Node2D
var brain: HiveKing

var _run: Node
var _cfg: Dictionary = {}
var _next := 0.0
var _first := 150.0
var _every_lo := 170.0
var _every_hi := 210.0
var _retry := 8.0
var _clear := 35.0
var _secs := 30.0
var _chests := 1


func _ready() -> void:
	_run = get_parent()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_cfg = SiteTheme.current().event_cfg
	if _cfg.is_empty():
		set_physics_process(false)
		return
	_first = float(_cfg["first"])
	_every_lo = float(_cfg["every_lo"])
	_every_hi = float(_cfg["every_hi"])
	_retry = float(_cfg["retry"])
	_clear = float(_cfg["clear_of_mark"])
	_secs = float(_cfg["secs"])
	_chests = int(_cfg["chest"])
	_next = _first


## Colmeia em curso (o rei está no mapa).
func active() -> bool:
	return king != null and is_instance_valid(king) and not king.is_queued_for_deletion()


## Segundo da run em que a próxima Colmeia tenta começar.
func next_at() -> float:
	return _next


func _physics_process(_delta: float) -> void:
	if _run == null or str(_run.get("state")) != "playing":
		return
	if active():
		# O final chegou com o rei no mapa: ele cede a vez (vai embora sem espólio).
		if Combat.boss_alive(&"finale") and not brain.left_area:
			brain.leave()
		return
	var t := float(_run.get("time"))
	if t < _next:
		return
	if _blocked(t):
		_next = t + _retry
		return
	if begin(t) == null:
		_next = t + _retry


## Chefe vivo ou chefe chegando: a Colmeia espera.
func _blocked(t: float) -> bool:
	if Combat.boss_alive(&"milestone") or Combat.boss_alive(&"finale") or Combat.boss_alive(&"boss"):
		return true
	if get_tree().get_first_node_in_group("rift_hold") != null:
		return true
	return _run.has_method("next_boss_at") and float(_run.call("next_boss_at", t)) - t < _clear


## Começa a Colmeia agora (calendário, checks e painel DEV). Devolve o rei, ou null se não achou onde pô-lo.
func begin(t: float) -> Node2D:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var horde := _run.get_parent().get_node_or_null("Horda") as HordeSystem if _run.get_parent() != null else null
	if player == null or horde == null or horde.run_cast == null or horde.run_cast.swarm_sid < 0:
		return null
	var cast := horde.run_cast
	var kc: Dictionary = _cfg["king"]
	var def: Dictionary = ShinyWild.def_of(cast, int(kc["dex"]), cast.swarm_sid).duplicate()
	def["name"] = str(kc["name"])
	var elites := _run.get_node_or_null("Elite") as EliteRun
	var at := elites.entry_point(player.global_position, true) if elites != null else player.global_position + Vector2(260, 0)
	if is_nan(at.x):
		return null
	var hp_mul := cast.hp_mul(t) * float(kc["hp_k"])
	var dmg_mul := cast.dmg_mul(t)
	var spd_mul := cast.spd_mul(t)
	var body := Elite.spawn(get_tree(), def, at, hp_mul, dmg_mul, spd_mul, [] as Array[String], cast.swarm_sid)
	if body == null:
		return null
	body.add_to_group(GROUP)
	dress(body, float(kc["scale"]), float(kc["radius_k"]))
	var cry := EliteEntrance.new()
	cry.name = "Entrance"
	body.add_child(cry)
	var b := HiveKing.new()
	b.name = "Hive"
	body.add_child(b)
	var st: Dictionary = _cfg["sting"]
	b.setup(_cfg, {}, cast.swarm_sid, hp_mul, dmg_mul, spd_mul, float(body.get("touch")) * float(st["dmg_k"]), _secs)
	b.finished.connect(_on_finished)
	king = body
	brain = b
	started_n += 1
	_next = t + _secs + Rng.elite.randf_range(_every_lo, _every_hi)
	if elites != null:
		elites.scream_started.emit(body)
		elites.arrived.emit(body)
	if _run.has_method("announce"):
		_run.call("announce", "Colmeia! Derrube o %s" % str(kc["name"]), 3.0, "boss")
	started.emit(body)
	return body


## Rei maior que a espécie comum: escala do sprite e raio do corpo.
static func dress(body: Node2D, art_scale: float, radius_k: float) -> void:
	var sprite := body.get_node_or_null("Sprite")
	if sprite != null:
		sprite.set("art_mul", art_scale)
		sprite.call("_place") # a escala do PmdSprite sai de art_mul no _place
	body.set("radius", float(body.get("radius")) * radius_k)


func _on_finished(killed: bool, at: Vector2) -> void:
	king = null
	brain = null
	if killed:
		killed_n += 1
		_drop_chests.call_deferred(at) # o rei ainda está saindo da árvore
		if _run.has_method("announce"):
			_run.call("announce", "A colmeia caiu!", 2.4, "tide")
	else:
		fled_n += 1
		if _run.has_method("announce") and is_inside_tree():
			_run.call("announce", "A colmeia se dispersou", 2.4, "tide")
	ended.emit(killed)


## Baú pequeno no tile de chão livre mais perto de onde o rei caiu (o espólio de elite já saiu do WildEnemy).
func _drop_chests(at: Vector2) -> void:
	var host := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if host == null or _chests <= 0:
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	var base := Vector2i(floori(at.x / float(WorldGen.TILE)), floori(at.y / float(WorldGen.TILE)))
	var placed := 0
	for r in 4:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if placed >= _chests or (absi(dx) != r and absi(dy) != r):
					continue
				var tile := base + Vector2i(dx, dy)
				var foot := Vector2(tile.x * WorldGen.TILE + WorldGen.TILE / 2, tile.y * WorldGen.TILE + 28)
				if map != null and bool(map.call("solid", foot)):
					continue
				var chest := Node2D.new()
				chest.set_script(ChestScript)
				host.add_child(chest)
				chest.call("setup", ChestScript.SMALL, tile)
				placed += 1
