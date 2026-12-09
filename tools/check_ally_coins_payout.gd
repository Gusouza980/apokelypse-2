extends SceneTree

## Vínculo da Fortuna dos companheiros (AllyBonus.coins) no pagamento do fim da run (plano
## 2026-12-09-correcoes-evolucao-fortuna; web ally-traits.js apply: pl.coinMul *= 1 + v; game.js applyPayout:
## coins = round(soma · coinMul)). Duas traits acumulam multiplicando; o RunDirector passa o bônus do jogador ao
## SaveGame.record_run.
## Uso: godot --headless --path . --script res://tools/check_ally_coins_payout.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _coins_trait(rarity: int) -> AllyTrait:
	var fam: Dictionary = {}
	for f: Dictionary in AllyRoll.data()["families"]:
		if str(f["id"]) == "coins":
			fam = f
	var t := AllyTrait.new()
	t.fam = "coins"
	t.rarity = rarity
	t.value = float((fam["vals"] as Array)[rarity])
	t.kind = str(fam["kind"])
	return t


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	var run: Node = _scene.get_node("RunDirector")
	var save: Node = root.get_node("SaveGame")
	_check(is_equal_approx(float(run.call("_ally_coin_mul")), 1.0), "sem companheiro o fator é 1")
	var t4 := _coins_trait(4)
	var t2 := _coins_trait(2)
	var bonus := AllyBonus.new()
	bonus.add(t4)
	bonus.add(t2)
	var want := (1.0 + t4.amount()) * (1.0 + t2.amount())
	_check(t4.amount() > 0.0 and is_equal_approx(bonus.coins, want), "duas Fortunas multiplicam: %s (esperado %s)" % [bonus.coins, want])
	player.call("set_bonus", bonus)
	var mul := float(run.call("_ally_coin_mul"))
	_check(is_equal_approx(mul, want), "RunDirector lê o bônus do jogador: %s" % mul)
	var c0: Dictionary = save.call("record_run", 600.0, 10, 100, 1, 37)
	var c1: Dictionary = save.call("record_run", 600.0, 10, 100, 1, 37, mul)
	var parts: Dictionary = c0["parts"]
	var raw := int(parts["time"]) + int(parts["kills"]) + int(parts["bosses"]) + int(parts["start"]) + int(parts["pickup"])
	var base_mul := float(c0["coins"]) / float(raw)
	var expect := int(round(float(raw) * base_mul * mul))
	_check(absi(int(c1["coins"]) - expect) <= 1 and int(c1["coins"]) > int(c0["coins"]),
		"pagamento com a Fortuna: %s (esperado %s; sem ela %s)" % [c1["coins"], expect, c0["coins"]])
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ALLY_COINS_PAYOUT_OK")
		quit()
	_done = true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
