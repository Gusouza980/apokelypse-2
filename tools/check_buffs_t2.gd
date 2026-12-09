extends SceneTree

## Vagas e cartas dos potenciadores (plano 2026-12-03-potenciadores, T2): pool do web (universais + tipo do Pokémon;
## Normal só para Normal; clima fora), 2 vagas separadas dos ataques, troca com vaga cheia, escada `ups` (acúmulo,
## potência, duração), nada de evolução, e a carta monta na UI.
## Uso: godot --headless --path . --script res://tools/check_buffs_t2.gd

var _fail := ""
var _scene: Node
var _frame := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame < 4:
		return false
	_run()
	if _fail != "":
		push_error(_fail)
		quit(1)
		return true
	print("BUFFS_T2_OK")
	quit()
	return true


func _run() -> void:
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var player := _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	var book: Dictionary = offer.call("_moves_book")
	# Pool do Charmander (fogo): universais + buffs de fogo; nada de outros tipos, de Normal não universal, nem clima.
	var ids: Array = offer.call("_pool", bag, book)
	for want in ["work-up", "defense-curl", "wish", "sunny-day", "morning-sun"]:
		_check(ids.has(want), "pool de fogo sem %s" % want)
	for no in ["swords-dance", "belly-drum", "charge", "tailwind", "sandstorm-ground"]:
		_check(not ids.has(no), "pool de fogo com %s" % no)
	# Pokémon Normal ganha os buffs Normal.
	var old_species: Variant = player.get("species")
	player.set("species", 133)
	var normal_ids: Array = offer.call("_pool", bag, book)
	player.set("species", old_species)
	_check(normal_ids.has("swords-dance") and normal_ids.has("belly-drum"), "Normal sem buffs Normal")
	# Vagas: separadas dos ataques.
	_check(bag.call("is_buff", "wish") and not bag.call("is_buff", "ember"), "is_buff")
	_check(bool(bag.call("try_add", "flamethrower")), "ataque não entrou")
	_check(bool(bag.call("try_add_buff", "work-up")) and bool(bag.call("try_add_buff", "wish")), "2 buffs não couberam")
	_check(not bool(bag.call("try_add_buff", "sunny-day")), "3º buff entrou")
	_check(bool(bag.call("buffs_full")), "buffs_full")
	_check(bool(bag.call("has", "work-up")) and not (bag.call("get_move", "wish") as Dictionary).is_empty(), "has/get_move não acham buff")
	# Ofertas: buff novo com vaga cheia pede troca; nunca passam de 2 buffs; evolução nunca.
	var saw_buff_new := false
	var saw_buff_up := false
	for i in 200:
		var cards: Array = offer.call("build", bag, {}, [])
		_check(cards.size() == 3, "oferta com %d cartas" % cards.size())
		for card: Dictionary in cards:
			var kind := str(card["kind"])
			if kind == "new" and bool(bag.call("is_buff", str(card["id"]))):
				saw_buff_new = true
				_check(bool(card["replace"]) and str(card["slot"]) == "buff", "buff novo sem troca com vagas cheias")
				_check(not bag.call("has", str(card["id"])), "ofereceu buff que já tem")
			if kind == "up" and bool(bag.call("is_buff", str(card["id"]))):
				saw_buff_up = true
			_check(kind != "evo" or not bool(bag.call("is_buff", str(card["id"]))), "buff evoluiu")
	_check(saw_buff_new, "nenhuma oferta de buff novo em 200 rodadas")
	_check(saw_buff_up, "nenhuma melhora de buff em 200 rodadas")
	# Troca: sunny-day entra no lugar de work-up.
	var run := _scene.get_node("RunDirector")
	_check(bool(run.call("replace_with", {"kind": "new", "id": "sunny-day"}, "work-up")), "troca falhou")
	_check(not bool(bag.call("has", "work-up")) and bool(bag.call("has", "sunny-day")), "troca não trocou")
	_check((bag.get("buffs") as Array).size() == 2, "troca mudou o número de vagas")
	_check(not bool(bag.call("try_add", "sunny-day")), "buff entrou pelas vagas de ataque")
	# Escada: +1 acúmulo, +40% potência (stats/amount/typeBoost), +50% duração, +1 acúmulo e +40%.
	var wish: Dictionary = bag.call("get_move", "wish")
	var stacks0 := int(wish["stacks"])
	var amount0 := float(wish["amount"])
	var dur0 := float(wish["dur"])
	_check(bool(bag.call("level_up", "wish")), "nv 2")
	wish = bag.call("get_move", "wish")
	_check(int(wish["stacks"]) == stacks0 + 1 and is_equal_approx(float(wish["amount"]), amount0), "nv2: acúmulo")
	bag.call("level_up", "wish")
	wish = bag.call("get_move", "wish")
	_check(is_equal_approx(float(wish["amount"]), amount0 * 1.4), "nv3: potência %f" % float(wish["amount"]))
	bag.call("level_up", "wish")
	wish = bag.call("get_move", "wish")
	_check(is_equal_approx(float(wish["dur"]), dur0 * 1.5), "nv4: duração")
	bag.call("level_up", "wish")
	wish = bag.call("get_move", "wish")
	_check(int(wish["stacks"]) == stacks0 + 2 and is_equal_approx(float(wish["amount"]), amount0 * 1.96) and int(wish["lvl"]) == 5, "nv5")
	_check(not bool(bag.call("level_up", "wish")), "passou do nível máximo")
	_check(not bool(bag.call("evolve", "wish")), "buff evoluiu")
	# O catálogo não foi alterado pela escada (cópia profunda).
	_check(is_equal_approx(float((offer.call("_moves_book") as Dictionary)["wish"]["amount"]), amount0), "escada mexeu no catálogo")
	# typeBoost escala (Dia Ensolarado).
	bag.call("level_up", "sunny-day")
	bag.call("level_up", "sunny-day")
	var sun: Dictionary = bag.call("get_move", "sunny-day")
	_check(is_equal_approx(float((sun["typeBoost"] as Dictionary)["fire"]), 0.1 * 1.4), "typeBoost não escalou")
	_check(is_equal_approx(float(((offer.call("_moves_book") as Dictionary)["sunny-day"]["typeBoost"] as Dictionary)["fire"]), 0.1), "catálogo do typeBoost mexido")
	# A carta monta na UI (novo, melhora, troca).
	var ui := _scene.get_node("LevelUI")
	for card: Dictionary in [{"kind": "new", "id": "tailwind", "replace": true}, {"kind": "up", "id": "wish"}]:
		var view: Dictionary = ui.call("_card_view", card)
		_check(str(view.get("name", "")) != "", "carta %s sem nome" % str(card["id"]))
	# Apply pelo diretor: buff novo sem troca entra; com troca exigida o diretor pede troca antes.
	bag.set("buffs", [] as Array[Dictionary])
	_check(bool(run.call("apply_card", {"kind": "new", "id": "wish", "replace": false})), "apply_card buff")
	_check(bool(bag.call("has", "wish")), "apply_card não equipou")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
