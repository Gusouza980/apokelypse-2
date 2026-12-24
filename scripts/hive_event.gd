class_name HiveEvent
extends SiteEvent

## Colmeia, o evento da Floresta de Viridian (plano docs/plans/2026-12-09-kanto.md, fatia K2). Filho "Hive" do
## RunDirector (SiteEvent.make com `event.id = "hive"`); o calendário é o comum dos eventos de local (SiteEvent). O
## Beedrill-rei é um elite sem afixos (Elite.spawn, grito de entrada e espólio de elite); o cérebro HiveKing chama os enxames
## e os ferrões por `secs` s. Derrubado no tempo: espólio de elite e um baú pequeno onde caiu; vivo no fim: vai embora sem
## nada. Números em data/site_themes.json (events.hive).

signal started(king: Node2D)
signal ended(killed: bool)

const GROUP := "hive_king"
const ChestScript := preload("res://scripts/chest.gd")

## Quantos reis caíram e quantos foram embora (checks; os começos estão em SiteEvent.started_n).
var killed_n := 0
var fled_n := 0
var king: Node2D
var brain: HiveKing

var _chests := 1


func _setup(c: Dictionary) -> void:
	_chests = int(c["chest"])


## Colmeia em curso (o rei está no mapa).
func active() -> bool:
	return king != null and is_instance_valid(king) and not king.is_queued_for_deletion()


## O final chegou com o rei no mapa: ele cede a vez (vai embora sem espólio).
func _tick_active(_delta: float) -> void:
	if Combat.boss_alive(&"finale") and not brain.left_area:
		brain.leave()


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
	_scheduled(t)
	if elites != null:
		elites.scream_started.emit(body)
		elites.arrived.emit(body)
	_announce("Colmeia! Derrube o %s" % str(kc["name"]), 3.0, "boss")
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
		_announce("A colmeia caiu!", 2.4, "tide")
		KeyItems.find(get_tree(), "seal_hive") # Estrada Vitória
	else:
		fled_n += 1
		_announce("A colmeia se dispersou", 2.4, "tide")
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
