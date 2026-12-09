class_name WeatherRun
extends Node

## Clima na run (plano 2026-12-08-clima, W1; js/systems/weather.js update). Filho do RunDirector, grupo "weather_run".
## Sorteia o clima (stream Rng.weather), avança o relógio, avisa e aplica o dano de areia e neve a cada `chip_every` s.

signal started(kind: String)
signal ended

const GROUP := "weather_run"
const NAME := "Clima"

var _check_t := 0.0
var _chip_t := 0.0
var _run: Node
var _player: Node
var _horde: HordeSystem
var _seen := "" ## último clima avisado em `started` (pega também quem chama Weather.start direto: estresse, checks)


func _ready() -> void:
	add_to_group(GROUP)
	Weather.reset()
	Weather.sand_boost_t = 0.0
	_check_t = Weather.f("check")
	_chip_t = Weather.f("chip_every")
	_run = get_parent()
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _physics_process(delta: float) -> void:
	if Weather.kind != _seen:
		_seen = Weather.kind
		if _seen != "":
			started.emit(_seen)
	if _run == null or str(_run.get("state")) != "playing":
		return
	if Weather.sand_boost_t > 0.0:
		Weather.sand_boost_t = maxf(0.0, Weather.sand_boost_t - delta) # combat-ground.js:141
	if Weather.kind != "":
		if Weather.advance(delta):
			ended.emit()
	elif float(_run.get("time")) > Weather.f("from") and _can_roll():
		_check_t -= delta
		if _check_t <= 0.0:
			_check_t = Weather.f("check")
			if Rng.weather.randf() < Weather.f("chance"):
				begin(_pick(), Rng.weather.randf_range(Weather.f("dur_min"), Weather.f("dur_max")))
	_chip_t -= delta
	if _chip_t <= 0.0:
		_chip_t = Weather.f("chip_every")
		_chip()


func _can_roll() -> bool:
	var rift := _run.get_node_or_null("Rift")
	return rift == null or float(rift.call("arena_left")) < 0.0


## Põe o clima agora, com aviso. `quiet`: sem aviso (arena, testes).
func begin(k: String, d: float, quiet := false) -> void:
	Weather.start(k, d)
	_seen = k
	started.emit(k)
	if not quiet:
		var def: Dictionary = Weather.kinds[k]
		# Ícone procedural do clima (UiIcons "wx_<clima>"): o Journal resolve o prefixo "ui:" (W3).
		Journal.toast_item(str(def["name"]), str(def["hint"]), "ui:wx_" + k, Color(str(def["color"])))


## Já há esse clima: só o alarga até `d` s a partir de agora; senão põe com aviso (Tempestade de Areia).
func ensure_kind(k: String, d: float) -> void:
	if Weather.ensure_kind(k, d):
		begin(k, d)


func _pick() -> String:
	var w: Dictionary = Weather.cfg["weights"]
	var total := 0.0
	for k: Variant in w:
		total += float(w[k])
	var r := Rng.weather.randf() * total
	for k: Variant in w:
		r -= float(w[k])
		if r <= 0.0:
			return str(k)
	return "rain"


## Areia e neve tiram um pouco de vida de quem não é imune (o jogador nunca morre; chefes escapam).
func _chip() -> void:
	if Weather.kind == "" or Weather.lvl <= Weather.f("chip_level") or Weather.hurt_idx.is_empty():
		return
	if not (Weather.kinds[Weather.kind] as Dictionary)["safe"].size() > 0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player != null and not bool(_player.get("down")) and not bool(_player.get("weather_immune")):
		var types: Array = (_player.call("_mon", int(_player.get("species"))) as Dictionary).get("types", [])
		var a := Journal.types.find(str(types[0])) if types.size() > 0 else -1
		var b := Journal.types.find(str(types[1])) if types.size() > 1 else -1
		if Weather.hurts(a, b):
			var cost := maxf(1.0, float(_player.get("max_hp")) * Weather.f("chip_player"))
			if float(_player.get("hp")) > cost + 1.0:
				_player.set("hp", float(_player.get("hp")) - cost)
				DamageNumbers.emit(get_tree(), (_player as Node2D).global_position + Vector2(0.0, -40.0), "-%d" % roundi(cost), 14, Color(str((Weather.kinds[Weather.kind] as Dictionary)["color"])), true)
	if _horde == null or not is_instance_valid(_horde):
		_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	if _horde != null:
		_horde.weather_chip(Weather.f("chip_enemy"), Weather.f("chip_enemy_flat"))
