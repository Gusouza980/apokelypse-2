extends SceneTree

## Caverna Cerúlea, K7 (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_cerulean_cave_data.gd
## Confere: o local nos dados (final, 8 insígnias, ameaça 1,35, 11:00, recompensa: MT Hiper-Raio, 2000 moedas e 1 ticket ×10) e
## a região (selo, mecânica liberada, aviso de Johto); o tema próprio (Mewtwo com o santuário de cristal, elenco Psíquico/Água/
## Pedra/Elétrico de alto nível, chão 13, peças e ar só dele, som com o arquivo) e nada dele nos outros temas; as 4 peças
## pintadas no atlas (a pedra que flutua com a sombra separada); a trava de 8 insígnias; a vitória em cada dificuldade grava
## a região concluída e libera a captura, com a recompensa uma vez só; a derrota não grava; os saves antigos (Difícil vencido
## antes da K7 continua liberado, os outros começam do zero, vencer o Difícil depois não libera, `done` vindo do local final
## já vencido, ida e volta pelo JSON); o painel do mapa regional (sem a prévia de 15 min, trava, dica, recompensa), o
## mapa-múndi (Kanto concluída e "Johto aberta.") e o selo no estojo de insígnias.

const Deco := preload("res://scripts/scenery_deco.gd")
const SITE := "cerulean_cave"
const NEW_PIECES := [Deco.SPIRE, Deco.FLOATSTONE, Deco.SPRING, Deco.MONOLITH]

var _fail := ""
var _step := 0
var _map: Control
var _case: Control
var _deco: Node


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		_site_data()
		_theme()
		_lock_and_wins()
		_old_saves()
		_deco = MultiMeshInstance2D.new()
		_deco.set_script(Deco)
		root.add_child(_deco)
		root.get_node("SaveGame").call("use_memory_defaults")
		_map = Control.new()
		_map.set_script(load("res://scripts/region_map_ui.gd"))
		root.add_child(_map)
		_case = Control.new()
		_case.set_script(load("res://scripts/badge_case_ui.gd"))
		root.add_child(_case)
		return false
	if _step == 3:
		_atlas()
		_ui()
		return _finish()
	return false


func _site_data() -> void:
	var s := Regions.site(SITE)
	var k := Regions.region("kanto")
	_check(s != null and s.kind == Regions.KIND_FINAL and k.final_site == SITE and s.req_badges == 8 and is_equal_approx(s.threat, 1.35)
		and s.duration_s == 660 and s.boss_name == "Mewtwo", "local nos dados")
	_check(Array(s.types) == ["psychic", "water", "rock", "electric"], "tipos do local: %s" % [s.types])
	_check(s.reward_tm == "hyper-beam" and s.reward_coins == 2000 and s.reward_t10 == 1, "recompensa da primeira vitória")
	var tm := KecleonShop.move_info("hyper-beam")
	_check(not tm.is_empty() and str(tm.get("name", "")) != "", "MT Hiper-Raio existe no port: %s" % [tm])
	_check(k.champion_title == "Campeão de Kanto" and k.unlocks == Regions.UNLOCK_LEGEND and k.next_text == "Johto aberta." and k.done_text != "",
		"região: selo, mecânica e aviso")
	_check(Regions.next_region_text("kanto") == "Johto aberta.", "sem Johto nos dados, o aviso")
	var text := Regions.reward_text(SITE)
	_check(text.begins_with("a captura de lendários, o selo Campeão de Kanto") and text.contains("MT %s" % Regions.tm_name("hyper-beam")) and text.contains("2000 moedas")
		and text.contains("1 ticket ×10"), "texto da recompensa: %s" % text)
	_check(Regions.counter_types(SITE).size() == 3, "dica de tipos: %s" % [Regions.counter_types(SITE)])


func _theme() -> void:
	var f := SiteTheme.of(SITE)
	_check(f.finale == SiteTheme.FINALE_MEWTWO and not f.own_finale() and f.final_ready() and is_equal_approx(f.run_s, 660.0) and f.finale_name() == "Mewtwo"
		and f.finale_clock() == "MEWTWO" and f.mewtwo_arena == "cave", "final: Mewtwo no santuário, 11:00")
	_check(Array(f.cast_types) == ["psychic", "water", "rock", "electric"] and f.cast_quota >= 0.8 and f.cast_tier_k < 1.0 and f.cast_tier_k > 0.5,
		"elenco: %s %f %f" % [f.cast_types, f.cast_quota, f.cast_tier_k])
	_check(f.ground_style == 13 and f.ground_moss.size() == 5 and f.ground_litter.size() == 4, "chão 13")
	_check(f.tree_lone == 0.0 and f.tree_grove_hash == 0.0 and f.deco_flowers == 0.0 and f.deco_reeds == 0.0 and f.deco_pebbles == 0.0 and f.pollen == 0
		and f.deco_grass_hash == 0.0 and f.deco_mushroom == 0.0 and f.deco_crystal == 0.0 and f.deco_glowcap == 0.0, "sem árvores, mato comum nem peças do Monte Lua")
	_check(f.deco_spire > 0.0 and f.deco_floatstone > 0.0 and f.deco_spring > 0.0 and f.deco_monolith > 0.0, "peças da caverna")
	_check(f.psy > 0.0 and f.motes > 0 and f.dark == 0.0 and f.mist == 0.0 and f.alarm == 0.0 and f.fog == 0.0 and f.spores == 0, "ar: só o da caverna")
	_check(f.event_id == "" and f.thief_cfg.is_empty() and f.ambush_cfg.is_empty(), "sem evento/ladrão/emboscada")
	_check(f.sound_layers.has("cerulean_river") and (preload("res://scripts/audio_director.gd")).LAYERS.has("cerulean_river"), "som: %s" % [f.sound_layers])
	var path := "res://assets/audio/ambient/cerulean_river.wav"
	var wav := FileAccess.get_file_as_bytes(path)
	_check(ResourceLoader.exists(path) and wav.size() > 100000 and wav.size() < 1024 * 1024, "arquivo do som (%d bytes)" % wav.size())
	# Nada da caverna nos outros temas (e o estilo 13 é só dela).
	for r in Regions.regions:
		for s in r.sites:
			if s.wip:
				continue # fase em obras: só ganha tema e final quando abrir
			if s.id == SITE:
				continue
			var o := SiteTheme.of(s.id)
			_check(o.ground_style != 13 and o.psy == 0.0 and o.motes == 0 and o.deco_spire == 0.0 and o.deco_floatstone == 0.0 and o.deco_spring == 0.0
				and o.deco_monolith == 0.0 and o.mewtwo_arena == "lab" and is_equal_approx(o.cast_tier_k, 1.0) and not o.sound_layers.has("cerulean_river"),
				"%s com algo da Caverna Cerúlea" % s.id)
			_check(o.final_ready(), "%s ainda na prévia de 15 min" % s.id)
	var none := SiteTheme.of("")
	_check(none.mewtwo_arena == "lab" and none.psy == 0.0 and not none.final_ready() and is_equal_approx(none.run_s, 900.0), "sem local: o de sempre")


func _atlas() -> void:
	var tex := ((_deco as CanvasItem).material as ShaderMaterial).get_shader_parameter("formations") as Texture2D
	var img := tex.get_image()
	for cell: int in NEW_PIECES:
		var solid := 0
		var shadow := 0
		for y in 80:
			for x in 96:
				var a := img.get_pixel((cell - Deco.SPIRE) * 96 + x, y).a
				if a > 0.5:
					solid += 1
				elif a > 0.0:
					shadow += 1
		_check(solid > 30, "peça %d pintada no atlas: %d pixels" % [cell, solid])
		if cell == Deco.FLOATSTONE:
			_check(shadow >= 10, "pedra que flutua sem a sombra separada: %d" % shadow)
		_check(Deco.EMBER_CELLS.has(cell) and cell < 64 and Deco.SWAY[cell] == 0.0, "peça %d: brilho e balanço" % cell)
	_check(Deco.SWAY.size() == Deco.CELLS, "SWAY com uma entrada por célula")
	# O shader do mato só liga a pedra que flutua no tema da caverna.
	var mat := (_deco as CanvasItem).material as ShaderMaterial
	_deco.call("use_theme", SiteTheme.of("mt_moon"))
	_check(int(mat.get_shader_parameter("float_cell")) == -1, "pedra que flutua ligada fora da caverna")
	_deco.call("use_theme", SiteTheme.of(SITE))
	_check(int(mat.get_shader_parameter("float_cell")) == Deco.FLOATSTONE, "pedra que flutua desligada na caverna")


## Save novo com a Floresta vencida e `badges` insígnias.
func _save(badges: int) -> Dictionary:
	var d: Dictionary = _sv().call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4})
	Regions.record_win(d, "viridian_forest", "normal", 10)
	Regions.grant_badges_for_test(d, "kanto", badges)
	return d


func _lock_and_wins() -> void:
	var fresh: Dictionary = _sv().call("new_save")
	_check(fresh.has("legend_legacy") and not bool(fresh["legend_legacy"]) and not Regions.legend_capture_open(fresh), "save novo: captura trancada")
	_check(Regions.lock_reason(fresh, SITE) == "Exige 8 insígnias (você tem 0).", "trava num save novo: %s" % Regions.lock_reason(fresh, SITE))
	var d7 := _save(7)
	_check(Regions.lock_reason(d7, SITE) == "Exige 8 insígnias (você tem 7).", "trava com 7: %s" % Regions.lock_reason(d7, SITE))
	_check(Regions.is_open(_save(8), SITE), "8 insígnias abrem a Caverna")
	# Derrota: o fim de run não chama record_win; nada muda no save.
	var lost := _save(8)
	_check(not Regions.region_done(lost, "kanto") and not Regions.legend_capture_open(lost) and Regions.champion_titles(lost).is_empty(), "antes de vencer: nada")
	# O Fácil não entrega o prêmio do local (plano dificuldades; coberto em check_difficulty): só Normal e Difícil aqui.
	for mode: String in ["normal", "hard"]:
		var d := _save(8)
		var coins := int(d["coins"])
		var out := Regions.record_win(d, SITE, mode, 5000)
		var idx := Regions.mode_index(mode)
		_check(Regions.region_done(d, "kanto") and int(d["regions"]["kanto"]["done"]["mode"]) == idx and int(d["regions"]["kanto"]["done"]["at"]) == 5000,
			"%s: região concluída" % mode)
		_check(Regions.legend_capture_open(d) and Regions.champion_titles(d) == ["Campeão de Kanto"], "%s: captura e selo" % mode)
		_check(str(out["champion"]) == "Campeão de Kanto" and str(out["done_text"]) != "" and str(out["next_text"]) == "Johto aberta." and str(out["tm"]) == "hyper-beam"
			and int(out["coins"]) == 2000 and int(out["ticket10"]) == 1 and str(out["badge"]) == "", "%s: resumo %s" % [mode, out])
		_check(int(d["coins"]) == coins + 2000 and KecleonShop.tm_count(d, "hyper-beam") == 1 and int(d["tickets"]["t10"]) == 1, "%s: recompensa no save" % mode)
		var again := Regions.record_win(d, SITE, "hard", 9000)
		_check(str(again["champion"]) == "" and str(again["next_text"]) == "" and int(again["coins"]) == 0 and str(again["tm"]) == ""
			and int(d["regions"]["kanto"]["done"]["at"]) == 5000 and KecleonShop.tm_count(d, "hyper-beam") == 1, "%s: segunda vitória repetiu algo" % mode)


func _old_saves() -> void:
	# Antes da K7, sem a chave: o Difícil vencido (algum pdiff = 2) segue liberando a captura; o resto começa do zero.
	var hard: Dictionary = _sv().call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4, "pdiff": {"4": 2, "7": 1}})
	_check(bool(hard["legend_legacy"]) and Regions.legend_capture_open(hard) and not Regions.region_done(hard, "kanto")
		and Regions.champion_titles(hard).is_empty(), "save antigo com o Difícil vencido: captura liberada, sem o selo")
	var normal: Dictionary = _sv().call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4, "pdiff": {"4": 1}})
	_check(not bool(normal["legend_legacy"]) and not Regions.legend_capture_open(normal), "save antigo sem o Difícil: trancada")
	var none: Dictionary = _sv().call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4})
	_check(not bool(none["legend_legacy"]), "save antigo sem pdiff: trancada")
	# Depois da K7 (a chave já existe), vencer o Difícil não libera nada.
	normal["pdiff"]["4"] = 2
	var again: Dictionary = _sv().call("migrate", normal)
	_check(not bool(again["legend_legacy"]) and not Regions.legend_capture_open(again), "Difícil vencido depois da K7 liberou a captura")
	# Ida e volta pelo JSON.
	var round_trip: Variant = JSON.parse_string(JSON.stringify(hard))
	var back: Dictionary = _sv().call("migrate", _sv().call("_normalize", round_trip))
	_check(bool(back["legend_legacy"]) and Regions.legend_capture_open(back), "chave herdada perdida no JSON")
	var won := _save(8)
	Regions.record_win(won, SITE, "easy", 700)
	var won_back: Dictionary = _sv().call("migrate", _sv().call("_normalize", JSON.parse_string(JSON.stringify(won))))
	_check(Regions.region_done(won_back, "kanto") and Regions.legend_capture_open(won_back), "região concluída perdida no JSON")
	# Caverna vencida num build de antes da K7 (prévia de 15:00) e sem `done`: o saneamento conclui a região.
	var early: Dictionary = _sv().call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4,
		"regions": {"kanto": {"sites": {SITE: {"best": 1, "wins": 2, "at": 77}}, "badges": {}}}})
	_check(Regions.region_done(early, "kanto") and int(early["regions"]["kanto"]["done"]["mode"]) == 1 and int(early["regions"]["kanto"]["done"]["at"]) == 77
		and Regions.legend_capture_open(early), "Caverna vencida antes da K7 não concluiu a região")
	# `done` estragado sai.
	var bad: Dictionary = _sv().call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4, "regions": {"kanto": {"sites": {}, "badges": {}, "done": 5}}})
	_check(not Regions.region_done(bad, "kanto"), "done estragado ficou")


func _ui() -> void:
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(info.contains("Duração: 11 min + Mewtwo") and not info.contains("15 min") and info.contains("Chefe: Mewtwo")
		and info.contains("Dica: golpes de %s" % Gyms.types_text(Regions.counter_types(SITE))), "painel: %s" % info)
	_check(reward.contains("captura de lendários") and reward.contains("Campeão de Kanto") and reward.contains(Regions.tm_name("hyper-beam")), "recompensa no painel: %s" % reward)
	_check(str((_map.get("_p_state") as Label).text).contains("Exige 8 insígnias") and bool((_map.get("_start") as Button).disabled), "trava no painel")
	_check(_map.get("_p_note") == null, "o aviso de prévia devia ter saído do mapa")
	var johto_card: Button = (_map.get("_cards") as Dictionary)["johto"]
	_map.call("_refresh_world")
	_check(johto_card.disabled and str((johto_card.get_node("Corpo") as Label).text).contains("Vença o final de Kanto"), "Johto antes de vencer Kanto")
	Regions.record_win(data, "viridian_forest", "normal", 10)
	Regions.grant_badges_for_test(data, "kanto", 8)
	_map.call("select_site", SITE)
	_check(str((_map.get("_p_state") as Label).text) == "Aberto" and not bool((_map.get("_start") as Button).disabled), "8 insígnias: aberto")
	_case.call("open", "kanto")
	_check(str(_case.call("champion_text")).contains("vença Caverna Cerúlea"), "estojo antes de vencer: %s" % _case.call("champion_text"))
	Regions.record_win(data, SITE, "normal", 20)
	_map.call("_refresh_world")
	var kanto_card: Button = (_map.get("_cards") as Dictionary)["kanto"]
	_check(str((kanto_card.get_node("Corpo") as Label).text).contains("Campeão de Kanto"), "Kanto concluída no mapa-múndi: %s" % (kanto_card.get_node("Corpo") as Label).text)
	_check(not johto_card.disabled and Regions.current_region(data) == "johto", "Johto abre: %s" % (johto_card.get_node("Corpo") as Label).text)
	_case.call("open", "kanto")
	_check(str(_case.call("champion_text")).begins_with("CAMPEÃO DE KANTO"), "selo no estojo: %s" % _case.call("champion_text"))


## O SaveGame é autoload: chamado pelo nó (o script não compila antes dos autoloads existirem).
func _sv() -> Node:
	return root.get_node("SaveGame")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_cerulean_cave_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
