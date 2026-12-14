class_name ShinyWild
extends RefCounted

## Inimigo brilhante da run (plano 2026-12-08-shinies, S3; web: spawner.js rollShiny e spawnOne, enemy.js makeShiny, game.js onShinyCaught).
## Um inimigo que nasce na horda sorteia a chance (1 em `Balance.shiny.wild_one_in`, stream próprio `Rng.shiny`); se sai brilhante, em vez de
## entrar na horda em lote vira UM nó (WildEnemy: raro, nunca passa de poucos ao mesmo tempo) com a folha brilhante, vida ×2 e XP ×5.
## Ao morrer, o jogador ganha o brilhante (e a versão normal, se não tinha) ou 300 moedas se já o tinha.

const ShinyFx := preload("res://scripts/shiny_fx.gd")

## Testes: os próximos N inimigos que puderem ser brilhantes saem brilhantes.
static var force_next := 0


## Sorteia um brilhante para a espécie `dex` (um sorteio por inimigo, sempre, para o stream não depender de quem pode ser brilhante).
static func roll(dex: int) -> bool:
	var r := Rng.shiny.randf()
	if not ShinyCollection.can_hold(dex):
		return false
	if force_next > 0:
		force_next -= 1
		return true
	var up: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Upgrades")
	var luck := float(up.get("run_shiny_luck")) if up != null else 0.0
	# Emblema Brilhante (traits.js shiny: +0,2/4096 absoluto, como o shinyBonus do treinador).
	return r < (1.0 + luck) / float(Balance.shiny["wild_one_in"]) + Traits.shiny


## Ficha da espécie para o nó: a do elenco da run (`cast.defs[sid]`) ou, sem elenco (cena de teste), a de data/wild_easy.json. {} se não achar.
static func def_of(cast: RunCast, dex: int, sid: int) -> Dictionary:
	if cast != null and sid >= 0 and sid < cast.defs.size():
		return cast.defs[sid]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	if parsed is Array:
		for item: Variant in parsed:
			if item is Dictionary and int((item as Dictionary).get("dex", 0)) == dex:
				return item
	return {}


## Cria o nó brilhante com os números do inimigo comum daquele tempo (`hp_mul`, `dmg_mul`, `spd_mul`), vida e XP maiores. false se não achou onde pôr.
static func spawn(phase: Node, def: Dictionary, at: Vector2, hp_mul: float, dmg_mul: float, spd_mul: float) -> bool:
	var host: Node = phase.get_tree().get_first_node_in_group("world")
	if host == null or def.is_empty():
		return false
	Sfx.ui(Sfx.SHINY) # o brilhante chegou (events.js:315)
	var info := def.duplicate(true)
	info["hp"] = float(def.get("hp", 12)) * hp_mul * float(Balance.shiny["hp_mul"])
	info["dmg"] = float(def.get("dmg", 6)) * dmg_mul
	info["spd"] = float(def.get("spd", 56)) * spd_mul
	info["xp"] = roundi(float(def.get("xp", 4)) * float(Balance.shiny["xp_mul"]))
	info["shiny"] = true
	var body := Node2D.new()
	body.set_script(load("res://scripts/wild_enemy.gd"))
	host.add_child(body)
	body.global_position = at
	body.call("setup", info)
	body.add_to_group("shiny")
	_say(phase.get_tree(), "Um %s brilhante anda por perto!" % str(info.get("name", "Pokémon")), 3.4)
	return true


## O brilhante morreu: entra na coleção (e a versão normal), ou +moedas se já o tinha. Grava.
static func caught(enemy: Node) -> void:
	Sfx.ui(Sfx.SHINY_GET)
	var save: Node = enemy.get_tree().root.get_node_or_null("SaveGame")
	if save == null:
		return
	var dex := int(enemy.get("dex"))
	var name := str(enemy.get("mon_name"))
	ShinyFx.caught(enemy.get_tree(), (enemy as Node2D).global_position)
	var is_new := bool(save.call("grant_shiny", dex, "wild"))
	var stats: Dictionary = (save.call("data") as Dictionary)["stats"]
	stats["shinies"] = int(stats.get("shinies", 0)) + 1
	if is_new:
		_say(enemy.get_tree(), "Você conseguiu %s brilhante!" % name, 4.0)
	else:
		save.call("add_coins", int(Balance.shiny["repeat_coins"]))
		_say(enemy.get_tree(), "Outro %s brilhante! (+%d moedas)" % [name, int(Balance.shiny["repeat_coins"])], 4.0)
	save.call("economy_event", {"kind":"wild","dex":dex})
	save.call("commit", "wild")


static func _say(tree: SceneTree, text: String, secs: float) -> void:
	var run := tree.get_first_node_in_group("run")
	if run != null and run.has_method("announce"):
		run.call("announce", text, secs, "shiny")
