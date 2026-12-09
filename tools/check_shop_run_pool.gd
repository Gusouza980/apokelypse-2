extends SceneTree

## MT na run (plano 2026-12-09-loja-kecleon): o golpe que a linha aprendeu por MT entra no pool da run e sai nas cartas.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_shop_run_pool.gd
## Confere, com o Charmander e seed fixa: sem MT, Garra de Dragão (Dragão) nunca está no pool nem nas cartas; com
## save.ptm["4"] = ["dragon-claw"], o parceiro resolve `tm_moves` no começo da run, o LevelOffer.learnable passa a ter o
## golpe e, em até 60 ofertas com a mesma seed, sai a carta "new:dragon-claw" (e escolhê-la põe o golpe na bolsa); a
## mesma seed dá a mesma primeira oferta com a carta; o Golpe inicial pode ser o de MT (StartPick); o Repertório pode
## sortear o de MT; outro Pokémon (Bulbasaur) não herda a MT do Charmander.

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


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


## Primeira oferta (de até `tries`) que traz a carta "new:<id>"; -1 se nenhuma.
func _first_with(offer: GDScript, bag: Node, id: String, tries: int) -> int:
	for n in tries:
		for card: Dictionary in offer.call("build", bag, {}, [], 3):
			if str(card.get("key", "")) == "new:" + id:
				return n
	return -1


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	var rng: Node = root.get_node("Rng")
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var book: Dictionary = offer.call("_moves_book")
	# Sem MT.
	player.call("_apply_species")
	_check((player.get("tm_moves") as Array).is_empty(), "sem MT, tm_moves vazio")
	_check(not (offer.call("learnable", bag, book) as Array).has("dragon-claw"), "sem MT, Garra de Dragão fora do pool")
	rng.call("begin_run")
	_check(_first_with(offer, bag, "dragon-claw", 60) < 0, "sem MT, Garra de Dragão saiu numa carta")
	# Com a MT na linha (raiz 4).
	data["ptm"] = {"4": ["dragon-claw"]}
	player.call("_apply_species")
	_check(player.get("tm_moves") == (["dragon-claw"] as Array[String]), "tm_moves: %s" % str(player.get("tm_moves")))
	var pool: Array = offer.call("learnable", bag, book)
	_check(pool.has("dragon-claw") and pool.has("ember"), "pool com a MT e os de fogo")
	rng.call("begin_run")
	var first := _first_with(offer, bag, "dragon-claw", 60)
	_check(first >= 0, "Garra de Dragão não saiu em 60 ofertas")
	rng.call("begin_run")
	_check(_first_with(offer, bag, "dragon-claw", 60) == first, "mesma seed, mesma oferta (%d)" % first)
	# Escolher a carta: o golpe entra na bolsa.
	_check(bool(bag.call("try_add", "dragon-claw")) and bool(bag.call("has", "dragon-claw")), "carta escolhida não entrou na bolsa")
	_check(not (offer.call("_pool", bag, book) as Array).has("dragon-claw"), "golpe já na bolsa ainda sai como novo")
	# Golpe inicial de MT (melhoria "Golpe inicial" + pstart).
	var sp := load("res://scripts/start_pick.gd") as GDScript
	_check((sp.call("choices", ["fire"], "ember", book, 4) as Array).has("dragon-claw"), "Golpe inicial: a MT entre as escolhas")
	_check(not (sp.call("choices", ["fire"], "ember", book) as Array).has("dragon-claw"), "sem dex, sem MT nas escolhas")
	(data["pupg"] as Dictionary)["4"] = {"start": 1}
	data["pstart"] = {"4": "dragon-claw"}
	player.call("_apply_species")
	var moves: Array = bag.get("moves")
	_check(not moves.is_empty() and str(moves[0]["id"]) == "dragon-claw", "a run começa com a MT escolhida (%s)" % str(moves[0]["id"] if not moves.is_empty() else ""))
	# Repertório: o sorteio do 2º golpe inclui a MT (game.js poolFor). Com seeds diferentes, uma tira a Garra de Dragão.
	data["pstart"] = {}
	(data["pupg"] as Dictionary)["4"] = {"moves": 1}
	var got := false
	for seed in range(1, 120):
		rng.set("fixed_seed", seed)
		rng.call("begin_run")
		player.call("_apply_species")
		var ms: Array = bag.get("moves")
		if ms.size() == 2 and str(ms[1]["id"]) == "dragon-claw":
			got = true
			break
	_check(got, "Repertório nunca sorteou a MT em 120 seeds")
	# Outra linha não herda.
	_check(KecleonShop.taught(data, 1).is_empty() and KecleonShop.run_tms(1).is_empty(), "Bulbasaur herdou a MT")
	if _fail == "":
		print("check_shop_run_pool: OK (carta na oferta %d)" % first)
	else:
		print("check_shop_run_pool: FALHOU: " + _fail)
	_done = true
	quit(0 if _fail == "" else 1)
