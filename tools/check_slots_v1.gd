extends SceneTree

## Vagas de golpe, de potenciador e de melhoria e o Repertório (plano 2026-12-08-vagas-e-repertorio, V1 a V3): base 2 / 2 / 3, mais as melhorias do acampamento e os
## vínculos dos companheiros, com teto 5 / 5 / 7; a bolsa, as cartas de nível, a troca "vagas cheias" e a dock seguem; o Repertório começa a run com 2 ataques.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_slots_v1.gd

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


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	var save: Node = root.get_node("SaveGame")
	var hud: Node = _scene.get_node("HUD")
	var offer := load("res://scripts/level_offer.gd") as GDScript
	# Base: 2 / 2 / 3, como sempre.
	_limits(player, bag, 2, 2, 3, "sem nada")
	# Melhorias do acampamento (3 / 2 / 3 níveis) e Repertório.
	((save.call("data") as Dictionary)["pupg"] as Dictionary)["4"] = {"slotsDmg": 3, "slotsBuf": 2, "slotsStat": 3, "moves": 1}
	player.call("_apply_species")
	_limits(player, bag, 5, 4, 6, "melhorias")
	var moves: Array = bag.get("moves")
	_check(moves.size() == 2, "Repertório: 2 ataques na largada (%d)" % moves.size())
	if moves.size() == 2:
		_check(str(moves[0]["id"]) == "ember" and str(moves[1]["id"]) != "ember" and str(moves[1].get("kind", "")) != "buff", "o segundo é um ataque diferente do inicial (%s)" % str(moves[1]["id"]))
	# Bolsa: cabem 5 golpes, 4 potenciadores; o sexto/quinto não.
	var ids := ["thunder-shock", "gust", "tackle", "water-gun", "vine-whip", "scratch"]
	for id: String in ids:
		bag.call("try_add", id)
	_check((bag.get("moves") as Array).size() == 5, "5 golpes cabem, o sexto não (%d)" % (bag.get("moves") as Array).size())
	var buff_ids := ["work-up", "defense-curl", "wish", "bulk-up", "calm-mind"]
	for id: String in buff_ids:
		bag.call("try_add_buff", id)
	_check((bag.get("buffs") as Array).size() == 4 and bool(bag.call("buffs_full")), "4 potenciadores cabem, o quinto não (%d)" % (bag.get("buffs") as Array).size())
	# Cartas: com 5 golpes a oferta de golpe novo pede troca; com 3 não.
	_check(_new_move_cards(offer, bag, player, true), "com 5 de 5 golpes o golpe novo pede troca")
	var keep: Array = (bag.get("moves") as Array).slice(0, 3)
	(bag.get("moves") as Array).assign(keep)
	_check(_new_move_cards(offer, bag, player, false), "com 3 de 5 golpes o golpe novo entra sem troca")
	# Melhorias: 6 diferentes cabem (stat_order), a sétima não.
	var run: Node = _scene.get_node("RunDirector")
	player.set("stat_stacks", {})
	(player.get("stat_order") as Array).clear()
	var given := 0
	for id in ["atk", "spd", "def", "area", "regen", "cd", "xp"]:
		if bool(run.call("_give_stat", player, id)):
			given += 1
	_check(given == 6, "6 melhorias diferentes cabem, a sétima não (%d)" % given)
	# Vínculos: +1 de cada, tetos 5 / 5 / 7 (o de ataque já está no teto; o de potenciador e o de melhoria sobem).
	var bonus := AllyBonus.new()
	bonus.slot_dmg = 1
	bonus.slot_buf = 1
	bonus.slot_stat = 1
	player.call("set_bonus", bonus)
	_limits(player, bag, 5, 5, 7, "vínculos com o teto")
	# Sem melhorias, só os vínculos: 3 / 3 / 4.
	((save.call("data") as Dictionary)["pupg"] as Dictionary)["4"] = {}
	player.call("_apply_species")
	player.call("set_bonus", bonus)
	_limits(player, bag, 3, 3, 4, "só vínculos")
	# Os vínculos de vaga saem no sorteio dos companheiros.
	var fam_ids: Array[String] = []
	for f: Dictionary in AllyRoll.families():
		fam_ids.append(str(f["id"]))
	_check(fam_ids.has("slotDmg") and fam_ids.has("slotBuf") and fam_ids.has("slotStat"), "os 3 vínculos de vaga entram no sorteio (%s)" % [fam_ids])
	# Dock: o número de vagas de cada grupo acompanha o jogador.
	hud.call("_process", 0.016)
	var dock: Node = hud.call("piece", "Dock")
	var all_slots: Array = dock.call("slots")
	# Vagas totais = 3 golpes + 3 potenciadores + 4 melhorias + 1 mira.
	_check(all_slots.size() == 3 + 3 + 4 + 1, "a dock tem %d vagas (esperado 11)" % all_slots.size())
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SLOTS_V1_OK")
		quit()
	_done = true


## Entre várias ofertas, alguma tem um golpe novo e todos eles pedem troca (`replace` = true) ou nenhum pede (false)?
func _new_move_cards(offer: GDScript, bag: Node, player: Node, want_replace: bool) -> bool:
	var seen := 0
	for k in 40:
		for c: Dictionary in offer.call("build", bag, player.get("stat_stacks"), player.get("stat_order")):
			if str(c.get("kind", "")) == "new" and str(c.get("slot", "")) == "move":
				seen += 1
				if bool(c.get("replace", false)) != want_replace:
					return false
	return seen > 0


func _limits(player: Node, bag: Node, d: int, b: int, s: int, who: String) -> void:
	_check(int(player.get("max_dmg")) == d and int(bag.get("max_dmg")) == d, "%s: golpes %s/%s (esperado %d)" % [who, player.get("max_dmg"), bag.get("max_dmg"), d])
	_check(int(player.get("max_buf")) == b and int(bag.get("max_buf")) == b, "%s: potenciadores %s/%s (esperado %d)" % [who, player.get("max_buf"), bag.get("max_buf"), b])
	_check(int(player.get("max_stat")) == s and int(bag.get("max_stat")) == s, "%s: melhorias %s/%s (esperado %d)" % [who, player.get("max_stat"), bag.get("max_stat"), s])


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
