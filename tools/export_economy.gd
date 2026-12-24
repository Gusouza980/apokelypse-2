extends SceneTree

## Gera o módulo de dados da Edge Function com os mesmos filtros de sprites, MTs e banners do cliente.
const Roll := preload("res://scripts/gacha_roll.gd")


func _initialize() -> void:
	_generate.call_deferred()


func _json(key: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + key + ".json"))


func _generate() -> void:
	var rules: Dictionary = _json("online_economy")
	var bal: Dictionary = _json("balance")
	for key: String in ["ivs", "gacha", "payout"]:
		rules[key] = bal[key]
		rules[key].erase("_src")
	rules.repeat_coins = bal.shiny.repeat_coins
	rules.tcg = _json("tcg_config")
	rules.cards = {}
	for album: Dictionary in _json("tcg_catalog").sets:
		if not (rules.card_sets as Array).has(album.id):
			continue # carta fora do catálogo do banco derruba a gravação da vitória
		for card: Dictionary in album.cards:
			if not rules.cards.has(card.tier):
				rules.cards[card.tier] = []
			rules.cards[card.tier].append(card.id)
	rules.erase("card_sets")
	rules.erase("_card_sets_doc")
	rules.modes = {}
	var modes: Dictionary = _json("difficulty").modes
	for mode: String in modes:
		rules.modes[mode] = modes[mode].reward
	rules.sites = {"":{"duration_s":SiteTheme.of("").run_s}}
	for region: Dictionary in _json("regions").regions:
		for site: Dictionary in region.sites:
			rules.sites[site.id] = {"region":region.id, "duration_s":SiteTheme.of(site.id).run_s,
				"reward":site.get("first_reward", {}), "requires":site.requires, "kind":site.kind}
			if site.get("wip", false):
				rules.sites[site.id].wip = true
	rules.key_items = {}
	for item: Dictionary in _json("key_items").items:
		if item.get("on_win", false):
			rules.key_items[item.id] = {"source":item.source, "on_win":true}
			continue
		rules.key_items[item.id] = {"source":item.source, "min_s":item.min_s, "needs_sites":item.needs_sites}
	rules.cap = _json("upgrades").cap
	var up := root.get_node("Upgrades")
	for kind: String in ["poke","trainer"]:
		rules[kind] = {}
		for id: String in up.ids(kind):
			var prices: Array[int] = []
			for level in up.max_level(kind,id):
				prices.append(up.cost(kind,id,level))
			rules[kind][id] = {"prices":prices, "needs":up.info(kind,id).get("needs","")}
	rules.banners = {}
	rules.shiny = {}
	rules.names = {}
	rules.learn = {}
	rules.roots = {}
	var moves := KecleonShop.sellable()
	rules.moves = moves
	rules.prices = {}
	for id: String in moves:
		rules.prices[id] = KecleonShop.tm_price(id)
	for gen in range(1, 10):
		rules.banners[str(gen)] = Roll.banner(gen)
	for mon: Dictionary in _json("pokedex"):
		var dex := int(mon.dex)
		var key := str(dex)
		rules.names[key] = mon.name
		rules.roots[key] = ShinyCollection.root_of(dex)
		var family: Array[int] = []
		for member: int in ShinyCollection.family(dex):
			if ShinyCollection.can_hold(member):
				family.append(member)
		if ShinyCollection.can_hold(dex):
			rules.shiny[key] = family
		var indices: Array[int] = []
		for move: String in KecleonShop.learnable({},dex):
			if moves.has(move):
				indices.append(moves.find(move))
		rules.learn[key] = indices
	rules.shop = _json("shop")
	rules.shop.erase("_src")
	rules.natures = []
	for nature: Dictionary in _json("natures").list:
		rules.natures.append(nature.id)
	rules.traits = []
	Traits.ensure()
	rules.trait_chance = Traits.chance
	rules.trait_weights = Traits.rarity_weights
	rules.types = Mastery.TYPES
	for i in Traits.rarity_weights.size():
		var pool: Array[String] = []
		for fam: String in Traits.pool(i):
			pool.append(fam + (":" if Traits.family(fam).get("type",false) else ""))
		rules.traits.append(pool)
	rules.weights = []
	for i in range(int(AllyRoll.data().shift.max_levels) + 1):
		rules.weights.append(AllyRoll.shifted(rules.ivs.ball_weights,i))
	rules.missions = {}
	var mm: Dictionary = _json("missions")
	for mission: Dictionary in mm.daily + mm.weekly:
		rules.missions[mission.id] = {"reward":mission.reward,"goals":mission.goals}
	rules.ach = {}
	var aa: Dictionary = _json("achievements")
	for a: Dictionary in aa.list:
		if aa.port.has(a.id):
			rules.ach[a.id] = {"goal":a.goal, "value":a.value, "reward":a.reward}
	var out := FileAccess.open("res://supabase/functions/economy/rules.js",FileAccess.WRITE)
	out.store_string("// Gerado por tools/export_economy.gd\nexport default " + JSON.stringify(rules,"",true,true) + ";\n")
	out.close()
	print("ECONOMY_EXPORT_OK")
	quit()
