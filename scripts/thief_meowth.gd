class_name ThiefMeowth
extends Node

## Cérebro do Meowth ladrão (plano docs/plans/2026-12-09-kanto.md, fatia K6). Filho "Thief" do corpo (WildEnemy em nó: é
## raro, 1 por vez). Dois usos, o mesmo cérebro:
## - Duende do tesouro (ThiefSchedule; web js/systems/events.js spawnThief e js/entities/enemy.js behavior 'thief'): nasce
##   carregado de moedas e foge em zigue-zague (WildEnemy.flee_t); escapa em `life` s; derrubado, solta as moedas.
## - Assalto (HeistEvent): corre até o jogador sem ferir (WildEnemy.harmless), rouba uma parte das moedas pegas na run ao
##   encostar e foge do mesmo jeito; derrubado, devolve o roubado multiplicado; escapou, as moedas se vão.
## As moedas no chão são pickups de moeda (WildEnemy.drop_coin), que somam em RunDirector.pickup_coins ao pegar.

## O Meowth saiu: `caught` = derrubado (o corpo caiu com vida 0); senão escapou. `at` = onde. Quem o criou solta as moedas
## (`drop_total` em `drop_n` pilhas, `drop_coins`) num call_deferred: o corpo ainda está saindo da árvore.
signal finished(caught: bool, at: Vector2)
## Roubou `amount` moedas (Assalto).
signal stole(amount: int)

const Parts := preload("res://scripts/fx_particles.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const GOLD := Color(1.0, 0.84, 0.3)
const TWINKLE_EVERY := 0.18

enum { GOBLIN, HEIST }

var body: Node2D
var mode := GOBLIN
## Moedas que ele leva (duende: coins × coin_value; assalto: o roubado) e o que solta se cair.
var carried := 0
var drop_total := 0
var drop_n := 0
var caught := false
var escaped := false
## Assalto: já roubou?
var robbed := false

var _left := 0.0
var _flee_s := 15.0
var _approach_s := 14.0
var _reach2 := 900.0
var _steal := 0.35
var _steal_min := 25
var _refund_k := 2.0
var _base_spd := 92.0
var _run_k := 1.35
var _tw := 0.0
var _run: Node


## Duende: foge já, com `coins` moedas de `value`; escapa em `life` s.
func setup_goblin(life: float, coins: int, value: int, flee_r: float, slow_k: float) -> void:
	body = get_parent() as Node2D
	mode = GOBLIN
	carried = coins * value
	drop_total = carried
	drop_n = coins
	_left = life
	body.set("harmless", true)
	body.set("flee_r", flee_r)
	body.set("flee_slow", slow_k)
	body.set("flee_t", life + 1.0)


## Assalto: corre até o jogador (a `spd × run_k`), rouba ao encostar (`reach` px) e foge por `flee_s` s.
func setup_heist(c: Dictionary) -> void:
	body = get_parent() as Node2D
	mode = HEIST
	_flee_s = float(c["flee_s"])
	_approach_s = float(c["approach_s"])
	_reach2 = float(c["reach"]) * float(c["reach"])
	_steal = float(c["steal"])
	_steal_min = int(c["steal_min"])
	_refund_k = float(c["refund_k"])
	drop_n = int(c["refund_drops"])
	_base_spd = float(body.get("speed"))
	_run_k = float(c["run_k"])
	_left = _approach_s
	body.set("harmless", true)
	body.set("flee_r", float(c["flee_r"]))
	body.set("flee_slow", float(c["slow_k"]))
	body.set("speed", _base_spd * _run_k)


func _ready() -> void:
	_run = get_tree().get_first_node_in_group("run")


func _exit_tree() -> void:
	if body == null or escaped:
		return
	caught = float(body.get("hp")) <= 0.0
	finished.emit(caught, body.global_position)


func _physics_process(delta: float) -> void:
	if body == null or float(body.get("hp")) <= 0.0 or escaped:
		return
	_left -= delta
	if drop_total > 0:
		_tw -= delta
		if _tw <= 0.0:
			_tw = TWINKLE_EVERY
			Parts.burst(get_tree(), Parts.MOTE, body.global_position - Vector2(0, 18), 1, 30.0, -PI * 0.5, 1.5, GOLD, 2.0, 0.5)
	if mode == HEIST and not robbed:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null and body.global_position.distance_squared_to(player.global_position) < _reach2:
			_rob()
			return
		if _left <= 0.0:
			escape()
		return
	if _left <= 0.0:
		escape()


## Rouba `steal` das moedas pegas na run (no mínimo `steal_min`; o que faltar vira dívida no pagamento) e foge.
func _rob() -> void:
	robbed = true
	var have := int(_run.get("pickup_coins")) if _run != null else 0
	carried = maxi(_steal_min, roundi(float(maxi(have, 0)) * _steal))
	drop_total = roundi(float(carried) * _refund_k)
	if _run != null:
		_run.set("pickup_coins", have - carried)
	body.set("speed", _base_spd)
	body.set("flee_t", _flee_s + 1.0)
	_left = _flee_s
	Parts.burst(get_tree(), Parts.MOTE, body.global_position - Vector2(0, 16), 16, 150.0, -PI * 0.5, PI, GOLD, 2.0, 0.6)
	Sfx.at(Sfx.COIN, body.global_position)
	stole.emit(carried)


## O tempo acabou: some num pó dourado com o que leva.
func escape() -> void:
	escaped = true
	Parts.burst(get_tree(), Parts.MOTE, body.global_position - Vector2(0, 12), 16, 140.0, -PI * 0.5, PI, GOLD, 2.0, 0.6)
	finished.emit(false, body.global_position)
	body.queue_free()


## As moedas espalhadas onde ele caiu (`n` pilhas que somam `total`).
static func drop_coins(tree: SceneTree, at: Vector2, total: int, n: int) -> void:
	var host := tree.get_first_node_in_group("world") if tree != null else null
	if host == null or n <= 0 or total <= 0:
		return
	var each := total / n
	var extra := total - each * n
	for k in n:
		var ang := float(k) / float(n) * TAU
		var off := Vector2(cos(ang) * 30.0, sin(ang) * 22.0)
		Wild.drop_coin(host, at + off, each + (extra if k == 0 else 0))
	Parts.burst(tree, Parts.MOTE, at - Vector2(0, 10), 20, 180.0, -PI * 0.5, TAU, GOLD, 2.0, 0.7)


## Corpo do Meowth (WildEnemy em nó, grupo "thief") com os números do ladrão do web: vida hp × (1 + t / hp_t), velocidade
## spd, sem dano, 10 de XP. Null sem mundo.
static func spawn_body(tree: SceneTree, c: Dictionary, at: Vector2, t: float) -> Node2D:
	var host := tree.get_first_node_in_group("world")
	if host == null:
		return null
	var dex := int(c["dex"])
	var bk := SiteEvent.book(dex)
	var info := {
		"dex": dex, "name": "Meowth", "hp": float(c["hp"]) * (1.0 + t / float(c["hp_t"])), "spd": float(c["spd"]), "dmg": 0.0,
		"xp": 10, "idle": bk.get("Idle", {}), "walk": bk.get("Walk", {}), "hovers": false,
	}
	var body := Node2D.new()
	body.set_script(Wild)
	host.add_child(body)
	body.global_position = at
	body.call("setup", info)
	body.add_to_group("thief")
	Parts.burst(tree, Parts.MOTE, at - Vector2(0, 12), 14, 120.0, -PI * 0.5, TAU, GOLD, 2.0, 0.5)
	return body
