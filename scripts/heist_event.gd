class_name HeistEvent
extends SiteEvent

## Assalto, o evento do Esconderijo Rocket (plano docs/plans/2026-12-09-kanto.md, fatia K6; números em
## data/site_themes.json events.heist; calendário comum em SiteEvent). Um recruta da Equipe Rocket (RocketGrunt) aparece perto
## do jogador e solta um Meowth (ThiefMeowth, modo assalto) que corre até ele sem ferir e, ao encostar, rouba uma parte das
## moedas pegas na run; depois foge em zigue-zague como o Meowth ladrão. Derrubado com as moedas: devolve o roubado em dobro
## (moedas no chão). Escapou: as moedas se vão. O recruta foge assim que o Meowth sai.

const VARIANTS: Array[String] = ["m", "f"]
## Item-chave que o recruta deixa cair quando as moedas são recuperadas (KeyItems; plano 2026-12-22-kanto-mapas-secretos).
const CARD := "plant_card"
const CARD_DIST := 150.0 ## px entre onde o Meowth caiu e onde o recruta reaparece

## Assaltos em que o Meowth roubou, foi derrubado com as moedas, escapou com elas, caiu antes de roubar e desistiu (checks).
var robbed_n := 0
var recovered_n := 0
var lost_n := 0
var foiled_n := 0
var gave_up_n := 0
## Moedas roubadas no último assalto (checks e o aviso).
var last_stolen := 0
var meowth: Node2D
var brain: ThiefMeowth
var grunt: RocketGrunt

var _dist := Vector2(240, 300)
var _variant := "m"


func _setup(c: Dictionary) -> void:
	_dist = Vector2(float(c["dist"][0]), float(c["dist"][1]))


func active() -> bool:
	return meowth != null and is_instance_valid(meowth) and not meowth.is_queued_for_deletion()


func begin(t: float) -> Node2D:
	var player := _player()
	var host := get_tree().get_first_node_in_group("world")
	if player == null or host == null:
		return null
	var at := free_spot(player.global_position, _dist.x, _dist.y, 24.0)
	if is_nan(at.x):
		return null
	grunt = RocketGrunt.new()
	grunt.name = "HeistGrunt"
	host.add_child(grunt)
	grunt.global_position = at
	_variant = VARIANTS[Rng.elite.randi() % VARIANTS.size()]
	grunt.setup(_variant)
	var drop := at + (player.global_position - at).normalized() * 34.0
	grunt.throw_to(drop)
	var body := ThiefMeowth.spawn_body(get_tree(), _cfg, drop, t)
	if body == null:
		grunt.leave()
		return null
	body.add_to_group("rocket_alert")
	brain = ThiefMeowth.new()
	brain.name = "Thief"
	body.add_child(brain)
	brain.setup_heist(_cfg)
	brain.stole.connect(_on_stole)
	brain.finished.connect(_on_finished)
	meowth = body
	_scheduled(t)
	_announce("Assalto! O Meowth da Equipe Rocket vem atrás das suas moedas", 3.2, "boss")
	Sfx.ui(Sfx.BOSS)
	return body


func _tick_active(_delta: float) -> void:
	# O final chegando: o Meowth vai embora com o que tiver.
	if Combat.boss_alive(&"finale") and brain != null and not brain.escaped:
		brain.escape()


func _on_stole(amount: int) -> void:
	robbed_n += 1
	last_stolen = amount
	_announce("O Meowth roubou %d moedas! Derrube-o para recuperar o dobro" % amount, 3.0, "tide")
	if grunt != null and is_instance_valid(grunt):
		grunt.leave()


func _on_finished(caught: bool, at: Vector2) -> void:
	var b := brain
	meowth = null
	brain = null
	if grunt != null and is_instance_valid(grunt):
		grunt.leave()
	grunt = null
	if b == null:
		return
	if not b.robbed:
		if caught:
			foiled_n += 1 # derrubado antes de roubar: nada a devolver
		else:
			gave_up_n += 1
		return
	if caught:
		recovered_n += 1
		_drop.call_deferred(at, b.drop_total, b.drop_n)
		_lose_card.call_deferred(at)
		_announce("Moedas recuperadas: o Meowth devolve %d!" % b.drop_total, 2.8, "shiny")
	else:
		lost_n += 1
		_announce("O Meowth fugiu com %d moedas" % b.carried, 2.6, "tide")


func _drop(at: Vector2, total: int, n: int) -> void:
	ThiefMeowth.drop_coins(get_tree(), at, total, n)


## O recruta volta correndo atrás das moedas, tropeça e perde o crachá: o Cartão da Usina fica no chão até o fim da run.
func _lose_card(at: Vector2) -> void:
	if not is_inside_tree() or not KeyItems.available(get_tree(), CARD):
		return
	var host := get_tree().get_first_node_in_group("world")
	if host == null:
		return
	var from := free_spot(at, CARD_DIST, CARD_DIST + 60.0, 24.0)
	if is_nan(from.x):
		KeyItems.drop(get_tree(), CARD, at)
		return
	var clumsy := RocketGrunt.new()
	clumsy.name = "CardGrunt"
	host.add_child(clumsy)
	clumsy.global_position = from
	clumsy.setup(_variant)
	clumsy.tripped.connect(func(spot: Vector2) -> void: KeyItems.drop(get_tree(), CARD, spot))
	clumsy.stumble_to(at)
