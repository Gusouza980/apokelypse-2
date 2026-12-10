class_name ThiefSchedule
extends SiteEvent

## Meowth ladrão, o duende do tesouro do web (plano docs/plans/2026-12-09-kanto.md, fatia K6; js/systems/events.js
## THIEF_FIRST/THIEF_NEXT/THIEF_LIFE e spawnThief). Filho "Thief" do RunDirector quando o tema liga o bloco `thief`
## (Esconderijo Rocket: mais frequente que no web). Calendário comum (SiteEvent) com os números do bloco: um Meowth
## carregado de moedas nasce a 230–300 px do jogador, foge em zigue-zague e escapa em `life` s (ThiefMeowth); derrubado,
## solta as moedas.

const DIST := Vector2(230, 300) ## web spawnThief: G.U.rand(230, 300)

## Meowth que nasceram, que caíram e que escaparam (checks).
var caught_n := 0
var escaped_n := 0
var thief: Node2D


func _config() -> Dictionary:
	return SiteTheme.current().thief_cfg


func active() -> bool:
	return thief != null and is_instance_valid(thief) and not thief.is_queued_for_deletion()


func begin(t: float) -> Node2D:
	var player := _player()
	if player == null:
		return null
	var at := free_spot(player.global_position, DIST.x, DIST.y, 14.0)
	if is_nan(at.x):
		return null
	var body := ThiefMeowth.spawn_body(get_tree(), _cfg, at, t)
	if body == null:
		return null
	var brain := ThiefMeowth.new()
	brain.name = "Thief"
	body.add_child(brain)
	brain.setup_goblin(float(_cfg["life"]), int(_cfg["coins"]), int(_cfg["coin_value"]), float(_cfg["flee_r"]), float(_cfg["slow_k"]))
	brain.finished.connect(_on_finished.bind(brain))
	thief = body
	_scheduled(t)
	_announce("Um Meowth cheio de moedas! Pegue antes que fuja", 3.2, "shiny")
	Sfx.ui(Sfx.SHINY)
	return body


func _on_finished(caught: bool, at: Vector2, brain: ThiefMeowth) -> void:
	thief = null
	if caught:
		caught_n += 1
		_drop.call_deferred(at, brain.drop_total, brain.drop_n)
	else:
		escaped_n += 1
		_announce("O Meowth escapou!", 2.4, "tide")


func _drop(at: Vector2, total: int, n: int) -> void:
	ThiefMeowth.drop_coins(get_tree(), at, total, n)
