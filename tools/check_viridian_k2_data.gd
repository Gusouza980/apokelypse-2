extends SceneTree

## Floresta de Viridian, K2 (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_viridian_k2_data.gd
## Confere: o tema do local lido de data/site_themes.json (Floresta e padrão; local sem tema segue o K1: 15:00 + Mewtwo);
## arquivos do tema (árvores assadas da mata, ambiente de som); o viés do elenco (cota do tema por tramo sem perder
## variedade, raridade, peso dos Insetos na sacola, espécie do enxame fora da sacola, elenco sem tema igual ao de sempre);
## a recompensa da primeira vitória (MT na Mochila, moedas, marca `gift`) e que a segunda vitória não repete; o save com a
## marca passa pelo saneamento e pela ida e volta em JSON; o painel do mapa regional mostra duração, evento e recompensa.

const SITE := "viridian_forest"

var _fail := ""
var _step := 0


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		_theme()
		_files()
		_cast()
		_reward()
		_panel_build()
		return false
	if _step == 3:
		_panel_read()
		return _finish()
	return false


func _theme() -> void:
	var f := SiteTheme.of(SITE)
	_check(is_equal_approx(f.run_s, 720.0) and f.own_finale() and f.finale == "hive_king" and f.finale_name() == "Beedrill-rei",
		"Floresta: duração/final %s %s %s" % [f.run_s, f.finale, f.finale_name()])
	_check(Array(f.cast_types) == ["bug", "normal", "grass"] and is_equal_approx(f.cast_quota, 0.7) and is_equal_approx(f.weight_of(["bug", "poison"]), 2.0)
		and is_equal_approx(f.weight_of(["normal"]), 1.0), "Floresta: elenco %s %s" % [f.cast_types, f.cast_quota])
	_check(f.tree_set == "forest" and f.tree_grove_hash > 0.07 and f.tree_lone > 0.006 and f.tree_grove_fbm < 0.6, "Floresta: árvores mais densas")
	_check(f.deco_grass_fbm < 0.66 and f.deco_fern > 0.3 and f.deco_glow > 0.0 and f.deco_web > 0.0 and f.deco_log > 0.0 and f.deco_bush > 0.0,
		"Floresta: mato mais denso e peças da mata")
	_check(f.ground_style == 1 and f.ground_moss.size() == 5 and f.ground_litter.size() == 4 and f.ground_dapple > 0.0, "Floresta: chão de mata")
	_check(f.fog > 0.0 and f.spores > 0 and f.shafts > 0.16 and f.pollen == 0, "Floresta: neblina, esporos e fachos")
	_check(f.sound_layers.has("forest_insects") and f.event_id == "hive" and f.event_name() == "Colmeia" and not f.hive_cfg().is_empty(),
		"Floresta: som e evento %s %s" % [f.sound_layers, f.event_id])
	for layer: Variant in f.sound_layers.keys():
		_check((preload("res://scripts/audio_director.gd")).LAYERS.has(str(layer)), "camada de som desconhecida: %s" % layer)
	var d := SiteTheme.of("")
	_check(is_equal_approx(d.run_s, 900.0) and not d.own_finale() and d.finale_name() == "Mewtwo" and d.cast_types.is_empty()
		and d.ground_style == 0 and d.fog == 0.0 and d.spores == 0 and d.event_id == "" and d.hive_cfg().is_empty(), "tema padrão = mapa de sempre")
	_check(is_equal_approx(d.tree_lone, 0.006) and is_equal_approx(d.tree_grove_hash, 0.07) and is_equal_approx(d.tree_grove_fbm, 0.6)
		and d.tree_set == "" and d.pollen == 90 and is_equal_approx(d.shafts, 0.16), "tema padrão: números do web")
	# A Caverna Cerúlea (final da região, K7): o Mewtwo de sempre como final, mas com a duração do local (11:00).
	var cave := SiteTheme.of("cerulean_cave")
	_check(is_equal_approx(cave.run_s, 660.0) and not cave.own_finale() and cave.final_ready() and cave.finale == SiteTheme.FINALE_MEWTWO,
		"Caverna Cerúlea: Mewtwo com a duração do local (K7)")
	# Local sem entrada no tema (o padrão): 15:00 + Mewtwo, como no K1.
	var none := SiteTheme.of("")
	_check(is_equal_approx(none.run_s, 900.0) and not none.final_ready(), "sem local: 15:00 + Mewtwo")


func _files() -> void:
	var trees := WorldBake.load_trees("forest")
	var base := WorldBake.load_trees("")
	_check(trees.size() == base.size() and trees.size() == 12, "árvores da mata: %d" % trees.size())
	var bigger := 0
	for i in trees.size():
		if trees[i].get_height() > base[i].get_height():
			bigger += 1
	_check(bigger >= 5, "árvores da mata maiores que as do bosque: %d de 12" % bigger)
	_check(ResourceLoader.exists("res://assets/audio/ambient/forest_insects.wav"), "ambiente forest_insects.wav")
	var wav := FileAccess.get_file_as_bytes("res://assets/audio/ambient/forest_insects.wav")
	_check(wav.size() > 0 and wav.size() < 1024 * 1024, "peso do WAV da mata: %d bytes" % wav.size())


func _cast() -> void:
	var f := SiteTheme.of(SITE)
	var dex_types := {}
	var rarity := {}
	for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json")):
		dex_types[int(p["dex"])] = p["types"]
		rarity[int(p["dex"])] = int(p["rarity"])
	var themed_tiers := 0
	for seed_value in [1, 7, 42]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var cast := RunCast.roll(rng, -1, "normal", 0.85, f)
		var rng_b := RandomNumberGenerator.new()
		rng_b.seed = seed_value
		var plain := RunCast.roll(rng_b, -1, "normal", 0.85, SiteTheme.of(""))
		var rng_c := RandomNumberGenerator.new()
		rng_c.seed = seed_value
		var old := RunCast.roll(rng_c, -1, "normal", 0.85)
		var same := plain.defs.size() == old.defs.size()
		for sid in mini(plain.defs.size(), old.defs.size()):
			same = same and int(plain.defs[sid]["dex"]) == int(old.defs[sid]["dex"]) and plain.species_weight[sid] == 1.0
		_check(same and plain.swarm_sid == -1, "tema padrão muda o elenco de sempre (seed %d)" % seed_value)
		_check(cast.swarm_sid >= 0 and int(cast.defs[cast.swarm_sid]["dex"]) == 15 and cast.species_bag[cast.swarm_sid] == RunCast.BAG_NEVER
			and str(cast.defs[cast.swarm_sid]["behavior"]) == "chase", "enxame: espécie extra do Beedrill fora da sacola")
		_check(cast.defs.size() == cast.species_weight.size() and cast.defs.size() == cast.species_bag.size(), "arrays do elenco alinhados")
		# Por tramo: cota do tema e variedade (há espécie de fora onde o pool tem).
		for ti in cast.tier_count:
			var n := 0
			var inn := 0
			for sid in cast.defs.size():
				if cast.species_tier[sid] != ti or sid == cast.swarm_sid or cast.species_bag[sid] == RunCast.BAG_NEVER:
					continue
				n += 1
				var dex := int(cast.defs[sid]["dex"])
				_check(int(rarity[dex]) < 5, "lendário no elenco: %d" % dex)
				if f.matches(dex_types[dex]):
					inn += 1
				var w := cast.species_weight[sid]
				_check(is_equal_approx(w, 2.0) if (dex_types[dex] as Array).has("bug") else is_equal_approx(w, 1.0), "peso na sacola de %d: %f" % [dex, w])
			if n >= 8 and inn >= roundi(float(n) * 0.6):
				themed_tiers += 1
			_check(n == 0 or inn < n or ti >= 4, "tramo %d só com o tema: %d de %d (seed %d)" % [ti, inn, n, seed_value])
		# A sacola nunca sorteia o enxame; Inseto aparece mais que no elenco sem viés.
		var bag_rng := RandomNumberGenerator.new()
		bag_rng.seed = 99
		var bugs := 0
		for k in 3000:
			var sid := cast.pick(300.0, bag_rng)
			_check(sid != cast.swarm_sid, "a sacola sorteou o enxame")
			if (dex_types[int(cast.defs[sid]["dex"])] as Array).has("bug"):
				bugs += 1
		var plain_rng := RandomNumberGenerator.new()
		plain_rng.seed = 99
		var plain_bugs := 0
		for k in 3000:
			if (dex_types[int(plain.defs[plain.pick(300.0, plain_rng)]["dex"])] as Array).has("bug"):
				plain_bugs += 1
		_check(bugs > plain_bugs, "Inseto devia nascer mais na Floresta: %d contra %d (seed %d)" % [bugs, plain_bugs, seed_value])
	_check(themed_tiers >= 9, "cota do tema em poucos tramos: %d" % themed_tiers)


func _reward() -> void:
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	var coins0 := int(save["coins"])
	# Normal: o Fácil não entrega o prêmio do local (plano dificuldades; coberto em check_difficulty).
	var first := Regions.record_win(save, SITE, "normal", 1000)
	_check(bool(first["first"]) and str(first["tm"]) == "bug-buzz" and int(first["coins"]) == 600 and str(first["tm_name"]) != "", "1ª vitória: %s" % [first])
	_check(KecleonShop.tm_count(save, "bug-buzz") == 1 and int(save["coins"]) == coins0 + 600, "MT e moedas no save")
	var entry: Dictionary = save["regions"]["kanto"]["sites"][SITE]
	_check(bool(entry.get("gift", false)), "marca gift no local")
	var again := Regions.record_win(save, SITE, "hard", 2000)
	_check(not bool(again["first"]) and str(again["tm"]) == "" and int(again["coins"]) == 0 and bool(again["best_up"]), "2ª vitória repetiu: %s" % [again])
	_check(KecleonShop.tm_count(save, "bug-buzz") == 1 and int(save["coins"]) == coins0 + 600, "2ª vitória não pode dar de novo")
	# Ida e volta pelo JSON e saneamento: a marca fica e a recompensa não volta.
	var back: Dictionary = JSON.parse_string(JSON.stringify(save))
	Regions.sanitize(back)
	var third := Regions.record_win(back, SITE, "normal", 3000)
	_check(str(third["tm"]) == "" and int(third["coins"]) == 0 and KecleonShop.tm_count(back, "bug-buzz") == 1, "save relido repetiu a recompensa")
	# Vitória ganha antes de K2 (sem gift): a recompensa sai na próxima vitória, uma vez.
	var early := (root.get_node("SaveGame").call("new_save") as Dictionary)
	early["regions"] = {"kanto": {"sites": {SITE: {"best": 0, "wins": 1, "at": 5}}, "badges": {}}}
	Regions.sanitize(early)
	var late := Regions.record_win(early, SITE, "normal", 6000)
	_check(str(late["tm"]) == "bug-buzz" and KecleonShop.tm_count(early, "bug-buzz") == 1, "vitória de antes de K2 recebe a recompensa uma vez")
	_check(Regions.reward_text(SITE).contains("MT ") and Regions.reward_text(SITE).contains("600 moedas") and Regions.reward_text(SITE).contains("Inseto"),
		"texto da recompensa: %s" % Regions.reward_text(SITE))
	# Desde a K7 todos os locais têm a recompensa ligada; a da Caverna Cerúlea cita a captura de lendários e o selo.
	_check(Regions.reward_text("cerulean_cave").contains("captura de lendários"), "Caverna Cerúlea: %s" % Regions.reward_text("cerulean_cave"))


var _map: Control


func _panel_build() -> void:
	_map = Control.new()
	_map.set_script(load("res://scripts/region_map_ui.gd"))
	root.add_child(_map)


func _panel_read() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(info.contains("Duração: 12 min + Beedrill-rei") and info.contains("Evento: Colmeia"), "painel: %s" % info)
	_check(reward.contains(Regions.reward_text(SITE)) and not reward.contains("ainda"), "recompensa no painel: %s" % reward)
	_map.call("select_site", "cerulean_cave")
	_check(not str((_map.get("_p_info") as Label).text).contains("15 min"), "Caverna Cerúlea ainda com a prévia de 15 min + Mewtwo (a K7 tirou o aviso de prévia)")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_viridian_k2_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
