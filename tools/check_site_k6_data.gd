extends SceneTree

## Locais especiais da K6 (plano docs/plans/2026-12-09-kanto.md): Monte Lua, Esconderijo Rocket e Torre Pokémon, parte de
## dados (sem cena de jogo). Uso: godot --headless --path . --script res://tools/check_site_k6_data.gd
## Confere: o tema de cada local (12:00 com o final próprio e o nome dele, evento próprio, chão 10/11/12, peças do mato só
## dele, ar próprio — escuridão, alarme, névoa e Fantasmas que só aparecem perto —, som próprio com o arquivo, elenco com o
## viés de tipos e a espécie do séquito do final fora da sacola); as peças novas pintadas no atlas e as luzes da escuridão
## só no tema escuro; o Meowth ladrão e as emboscadas só no Esconderijo; a recompensa da primeira vitória de cada um (MT e
## moedas; moedas e ticket ×10 no save e no RunConfig) uma vez só; a bênção (SiteBoon) por tipo e por tempo; a dica de tipos
## (data/mastery.json weak_to); o painel do mapa regional com duração, evento, dica e recompensa; a Caverna Cerúlea sem
## a prévia de 15 min (o aviso de prévia saiu na K7).

const Deco := preload("res://scripts/scenery_deco.gd")
const SITES := {
	"mt_moon": {"finale": "moon_clefable", "name": "Clefable da Lua", "boss": 36, "swarm": 35, "event": "Dança da Lua", "style": 10,
		"layer": "cave_drips", "types": ["rock", "fairy", "flying"], "hint": ["steel", "water", "grass"], "tm": "dazzling-gleam", "coins": 1000, "t10": 0},
	"rocket_hideout": {"finale": "rocket_weezing", "name": "Weezing do Executivo", "boss": 110, "swarm": 109, "event": "Assalto", "style": 11,
		"layer": "hideout_hum", "types": ["normal", "poison", "dark"], "hint": ["fighting", "ground", "psychic"], "tm": "", "coins": 1100, "t10": 1},
	"pokemon_tower": {"finale": "tower_gengar", "name": "Gengar da Torre", "boss": 94, "swarm": 92, "event": "Marowak fantasma", "style": 12,
		"layer": "tower_wind", "types": ["ghost", "poison"], "hint": ["ghost", "dark", "ground"], "tm": "shadow-ball", "coins": 1150, "t10": 0},
}
const PIECES := {
	"mt_moon": [Deco.CRYSTAL, Deco.GLOWCAP, Deco.STALAG, Deco.MOONROCK],
	"rocket_hideout": [Deco.CONSOLE, Deco.BEACON, Deco.RACK, Deco.VALVE],
	"pokemon_tower": [Deco.GRAVE, Deco.CANDLES, Deco.INCENSE, Deco.WREATH],
}

var _fail := ""
var _step := 0
var _map: Control


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		_themes()
		_atlas_and_pieces()
		_cast()
		_rewards()
		_boon()
		_panel_build()
		return false
	if _step == 3:
		_panel_read()
		return _finish()
	return false


func _themes() -> void:
	var styles := {}
	for id: String in SITES:
		var e: Dictionary = SITES[id]
		var f := SiteTheme.of(id)
		_check(is_equal_approx(f.run_s, 720.0) and f.own_finale() and f.finale == str(e["finale"]) and f.finale_name() == str(e["name"]),
			"%s: duração/final %s %s %s" % [id, f.run_s, f.finale, f.finale_name()])
		_check(f.event_name() == str(e["event"]) and f.event_id in ["moon_dance", "heist", "marowak"], "%s: evento %s" % [id, f.event_name()])
		_check(f.ground_style == int(e["style"]) and f.ground_moss.size() == 5 and f.ground_litter.size() == 4, "%s: chão %d" % [id, f.ground_style])
		styles[f.ground_style] = true
		_check(Array(f.cast_types) == e["types"] and is_equal_approx(f.cast_quota, 0.7), "%s: elenco %s" % [id, f.cast_types])
		_check(f.tree_lone == 0.0 and f.tree_grove_hash == 0.0 and f.deco_flowers == 0.0 and f.deco_reeds == 0.0 and f.deco_pebbles == 0.0
			and f.pollen == 0, "%s: sem árvores, flores, juncos, pedrinhas nem pólen" % id)
		_check(f.sound_layers.has(str(e["layer"])) and (preload("res://scripts/audio_director.gd")).LAYERS.has(str(e["layer"])), "%s: som %s" % [id, f.sound_layers])
		var path := "res://assets/audio/ambient/%s.wav" % str(e["layer"])
		var wav := FileAccess.get_file_as_bytes(path)
		_check(ResourceLoader.exists(path) and wav.size() > 100000 and wav.size() < 1024 * 1024, "%s: arquivo %s (%d bytes)" % [id, path, wav.size()])
		var fin: Dictionary = f.hive_cfg()
		_check(int((fin.get("swarm", {}) as Dictionary).get("dex", -1)) == int(e["swarm"]) and int(f.finale_cfg["dex"]) == int(e["boss"]),
			"%s: séquito do final %s" % [id, fin.get("swarm")])
		# O mapa de sempre e a Floresta não ganham nada da K6.
	_check(styles.size() == 3 and not styles.has(0) and not styles.has(1) and not styles.has(9), "estilos de chão próprios: %s" % [styles.keys()])
	var moon := SiteTheme.of("mt_moon")
	var rocket := SiteTheme.of("rocket_hideout")
	var tower := SiteTheme.of("pokemon_tower")
	_check(moon.dark > 0.5 and moon.light_r > 100.0 and moon.alarm == 0.0 and moon.mist == 0.0 and moon.phantom_far == 0.0 and moon.fog == 0.0,
		"Monte Lua: só a escuridão")
	_check(rocket.alarm > 0.0 and rocket.dark == 0.0 and rocket.mist == 0.0 and rocket.phantom_far == 0.0, "Esconderijo: só as luzes de alerta")
	_check(tower.mist > 0.0 and tower.wisps > 0 and tower.phantom_near > 0.0 and tower.phantom_far > tower.phantom_near and tower.dark == 0.0
		and tower.alarm == 0.0 and tower.fog == 0.0, "Torre: névoa, fogos-fátuos e Fantasmas de perto")
	_check(not rocket.thief_cfg.is_empty() and not rocket.ambush_cfg.is_empty(), "Esconderijo: Meowth ladrão e emboscadas ligados")
	for id: String in ["", "viridian_forest", "mt_moon", "pokemon_tower", "viridian_gym", "fuchsia_gym"]:
		var o := SiteTheme.of(id)
		_check(o.thief_cfg.is_empty() and o.ambush_cfg.is_empty(), "%s: sem Meowth ladrão nem emboscada" % id)
		if id == "" or id == "viridian_forest" or id.ends_with("_gym"):
			_check(o.dark == 0.0 and o.alarm == 0.0 and o.mist == 0.0 and o.phantom_far == 0.0, "%s: sem o ar da K6" % id)
	# Meowth ladrão mais frequente que o do web (o padrão do bloco tem os números do web).
	var base := SiteTheme.of("").thief_cfg
	_check(base.is_empty(), "ladrão desligado no mapa de sempre")
	_check(float(rocket.thief_cfg["every_hi"]) < 240.0 and float((rocket.thief_cfg["first"] as Array)[1]) < 120.0, "ladrão mais frequente no Esconderijo")


func _atlas_and_pieces() -> void:
	var deco: Node = Deco.new()
	root.add_child(deco)
	var img: Image = (deco.get("texture") as Texture2D).get_image()
	var all_new: Array[int] = []
	for id: String in PIECES:
		for c: int in PIECES[id]:
			all_new.append(c)
			var px := 0
			for y in Deco.CELL:
				for x in Deco.CELL:
					if img.get_pixel(c * Deco.CELL + x, y).a > 0.05:
						px += 1
			_check(px > 20, "célula %d sem pintura (%d px)" % [c, px])
	_check(Deco.SWAY.size() == Deco.CELLS, "SWAY com %d valores para %d células" % [Deco.SWAY.size(), Deco.CELLS])
	for id: String in ["", "viridian_forest", "mt_moon", "rocket_hideout", "pokemon_tower", "viridian_gym"]:
		deco.call("use_theme", SiteTheme.of(id))
		var spots: Array[Vector3] = []
		for ty in range(20, 130):
			for tx in range(20, 130):
				if WorldGen.terrain(tx, ty) == WorldGen.FLOOR:
					deco.call("tile", tx, ty, spots)
		var found := {}
		for s in spots:
			found[int(s.z)] = true
		var mine: Array = PIECES.get(id, [])
		for c: int in all_new:
			_check(found.has(c) == mine.has(c), "%s: peça %d %s" % [id, c, "faltou" if mine.has(c) else "de outro local"])
		# Luzes da escuridão: só no tema escuro, e são as peças que brilham.
		deco.call("apply", deco.call("pack", spots), Rect2(0, 0, 4000, 4000))
		var lights: PackedVector4Array = deco.get("lights")
		if id == "mt_moon":
			_check(lights.size() > 10, "Monte Lua: luzes das peças que brilham: %d" % lights.size())
			for l in lights:
				_check(l.z >= 40.0 and l.z <= 120.0, "raio de luz %f" % l.z)
		else:
			_check(lights.is_empty(), "%s: luzes da escuridão fora da caverna (%d)" % [id, lights.size()])
	deco.queue_free()


func _cast() -> void:
	var dex_types := {}
	for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json")):
		dex_types[int(p["dex"])] = p["types"]
	for id: String in SITES:
		var f := SiteTheme.of(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var cast := RunCast.roll(rng, -1, "normal", Regions.threat_of(id), f)
		_check(cast.swarm_sid >= 0 and int(cast.defs[cast.swarm_sid]["dex"]) == int(SITES[id]["swarm"]) and cast.species_bag[cast.swarm_sid] == RunCast.BAG_NEVER,
			"%s: séquito fora da sacola" % id)
		var inn := 0
		var n := 0
		for sid in cast.defs.size():
			if sid == cast.swarm_sid or cast.species_bag[sid] == RunCast.BAG_NEVER:
				continue
			n += 1
			if f.matches(dex_types[int(cast.defs[sid]["dex"])]):
				inn += 1
		_check(n > 0 and float(inn) / float(n) > 0.55 and inn < n, "%s: viés de tipos %d de %d" % [id, inn, n])


func _rewards() -> void:
	var cfg := root.get_node("RunConfig")
	for id: String in SITES:
		var e: Dictionary = SITES[id]
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save["coins"])
		var t10_cfg0 := int(cfg.get("tickets_ten"))
		var first := Regions.record_win(save, id, "normal", 1000) # o Fácil guarda o prêmio (plano dificuldades)
		_check(bool(first["first"]) and str(first["tm"]) == str(e["tm"]) and int(first["coins"]) == int(e["coins"]) and int(first["ticket10"]) == int(e["t10"])
			and str(first["badge"]) == "", "%s: 1ª vitória %s" % [id, first])
		_check(int(save["coins"]) == coins0 + int(e["coins"]) and int(save["tickets"]["t10"]) == int(e["t10"]) and int(cfg.get("tickets_ten")) == t10_cfg0 + int(e["t10"]),
			"%s: moedas/tickets no save e no RunConfig" % id)
		if str(e["tm"]) != "":
			_check(KecleonShop.tm_count(save, str(e["tm"])) == 1 and KecleonShop.move_info(str(e["tm"])).get("type", "") in ["fairy", "ghost"], "%s: MT na Mochila" % id)
		var again := Regions.record_win(save, id, "hard", 2000)
		_check(str(again["tm"]) == "" and int(again["coins"]) == 0 and int(again["ticket10"]) == 0 and int(save["tickets"]["t10"]) == int(e["t10"]),
			"%s: 2ª vitória repetiu %s" % [id, again])
		var text := Regions.reward_text(id)
		_check(text.contains("%d moedas" % int(e["coins"])) and (int(e["t10"]) == 0 or text.contains("ticket ×10"))
			and (str(e["tm"]) == "" or text.contains("MT ")), "%s: texto %s" % [id, text])
		var back: Dictionary = JSON.parse_string(JSON.stringify(save))
		Regions.sanitize(back)
		var third := Regions.record_win(back, id, "normal", 3000)
		_check(int(third["coins"]) == 0 and int(third["ticket10"]) == 0, "%s: save relido repetiu" % id)
		_check(Regions.counter_types(id) == e["hint"], "%s: dica %s" % [id, Regions.counter_types(id)])


func _boon() -> void:
	SiteBoon.reset()
	_check(is_equal_approx(SiteBoon.mul("fairy"), 1.0) and not SiteBoon.on(), "sem bênção")
	SiteBoon.grant("fairy", 0.3, 0.1, 30.0, "Bênção da Lua")
	_check(is_equal_approx(SiteBoon.mul("fairy"), 1.3) and is_equal_approx(SiteBoon.mul("fire"), 1.1), "bênção da lua: %f %f" % [SiteBoon.mul("fairy"), SiteBoon.mul("fire")])
	SiteBoon.tick(29.9)
	_check(SiteBoon.on(), "bênção acabou cedo")
	SiteBoon.tick(0.2)
	_check(not SiteBoon.on() and is_equal_approx(SiteBoon.mul("fairy"), 1.0), "bênção não acabou")
	SiteBoon.grant("", 0.0, 0.15, 45.0, "Paz do Marowak")
	_check(is_equal_approx(SiteBoon.mul("ghost"), 1.15) and is_equal_approx(SiteBoon.mul("fairy"), 1.15), "paz do Marowak")
	SiteBoon.reset()


func _panel_build() -> void:
	_map = Control.new()
	_map.set_script(load("res://scripts/region_map_ui.gd"))
	root.add_child(_map)


func _panel_read() -> void:
	_map.call("open_region", "kanto")
	for id: String in SITES:
		var e: Dictionary = SITES[id]
		_map.call("select_site", id)
		var info := str((_map.get("_p_info") as Label).text)
		var reward := str((_map.get("_p_reward") as Label).text)
		var hint := Gyms.types_text(Regions.counter_types(id))
		_check(info.contains("Duração: 12 min + %s" % str(e["name"])) and info.contains("Evento: %s" % str(e["event"]))
			and info.contains("Dica: golpes de %s" % hint), "%s: painel %s" % [id, info])
		_check(reward.contains(Regions.reward_text(id)), "%s: recompensa no painel %s" % [id, reward])
		_check(str((_map.get("_p_state") as Label).text).begins_with("Bloqueado"), "%s: save novo devia mostrar a trava da Floresta" % id)
	_map.call("select_site", "cerulean_cave")
	_check(not str((_map.get("_p_info") as Label).text).contains("15 min"), "Caverna Cerúlea ainda com a prévia de 15 min + Mewtwo (a K7 tirou o aviso de prévia)")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_site_k6_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
