extends SceneTree

## Ginásio de Cerulean, K5 (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k5_data.gd
## Confere: data/gyms.json lido para o Gym da Misty (equipe na ordem de regions.json, o ás por último e mais forte,
## ataques de Água coerentes com leque/anel/investida, o Surfar do Gyarados só na fúria, layout sem muros, frase da fúria,
## mecânica "water" com script, shader do chão e números); o tema do local (final "gym", 8:00, MISTY no placar, piso de
## cerâmica, sem árvores nem mato comum, palmeirinhas, boias e poças, elenco de Água/Voador, som de água); bônus e nome da
## insígnia da Cascata nos dados (×1,08 só em Água); primeira vitória dá insígnia, MT Redemoinho e 900 moedas uma vez só
## (nas 3 dificuldades); a mecânica da maré numa GymArena montada à parte (poças que enchem pelo limiar, piscina sempre
## com água, faixas de correnteza que só empurram correndo e dentro da faixa, força maior na fúria, uniforms do chão); o
## painel do mapa regional sem o aviso de prévia.

const SITE := "cerulean_gym"

var _fail := ""
var _step := 0
var _map: Control


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		_gym_data()
		_theme()
		_badge()
		_record()
		_mechanic()
		_map = Control.new()
		_map.set_script(load("res://scripts/region_map_ui.gd"))
		root.add_child(_map)
		return false
	if _step == 3:
		_panel()
		return _finish()
	return false


func _gym_data() -> void:
	var g := Gyms.of(SITE)
	_check(g != null, "Cerulean sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Misty" and g.badge_type == "water" and g.badge_name == "Insígnia da Cascata" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [54, 121, 130] and Array(s.team) == [54, 121, 130], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team[0].name == "Psyduck" and g.team[1].name == "Starmie" and g.team[2].name == "Gyarados", "nomes da equipe")
	_check(not g.team[0].ace and not g.team[1].ace and g.team[2].ace, "só o último é o ás")
	var ace := g.team[2]
	var kinds := {}
	for m in g.team:
		_check(not m.attacks.is_empty(), "%s sem ataque" % m.name)
		for a in m.attacks:
			_check(a.kind in ["fan", "ring", "dash"] and a.every > 0.0 and a.dmg > 0.0 and a.range_px > 0.0, "ataque inválido de %s: %s" % [m.name, a.kind])
			kinds[a.kind] = true
			_check(not a.rage_only or m.ace, "%s tem ataque só de fúria sem ser o ás" % m.name)
		if not m.ace:
			_check(m.hp < ace.hp, "o ás devia ter mais vida: %s" % m.name)
	_check(kinds.size() == 3, "os três padrões de tiro (leque, anel, investida): %s" % [kinds.keys()])
	var rage_only := 0
	for a in ace.attacks:
		if a.rage_only:
			rage_only += 1
			_check(a.kind == "ring" and a.n >= 16, "Surfar do Gyarados: %s %d" % [a.kind, a.n])
	_check(rage_only == 1 and ace.attacks.size() == 3, "Gyarados: 2 ataques e o Surfar só na fúria")
	_check(g.team_text() == "Psyduck, Starmie e Gyarados (ás)", "texto da equipe: %s" % g.team_text())
	_check(g.portrait == "res://assets/trainers/misty.png" and load(g.portrait) is Texture2D, "retrato da Misty: %s" % g.portrait)
	_check(g.quote != "" and g.title.contains("Cerulean"), "frase e título")
	_check(g.rage_text != "" and g.rage_text.to_lower().contains("maré") and Gyms.of("pewter_gym").rage_text == "As pedras caem mais rápido",
		"frase da fúria: %s / %s" % [g.rage_text, Gyms.of("pewter_gym").rage_text])
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for m in g.team:
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	_check(g.mechanic == "water" and ResourceLoader.exists("res://scripts/arena_water.gd"), "mecânica: %s" % g.mechanic)
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var pillars := 0
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			_check(ch == "." or ch == "#", "Cerulean não tem muros que abrem: '%s'" % ch)
			if ch == "#":
				pillars += 1
	_check(pillars == 16, "4 colunas 2×2: %d tiles" % pillars)
	var cfg := g.arena_cfg
	var tide: Dictionary = cfg["tide"]
	_check(float(tide["rage_period"]) < float(tide["period"]) and float(tide["period"]) > 4.0, "maré: %s" % [tide])
	var puds: Array = cfg["puddles"]
	_check(puds.size() >= 6 and puds.size() <= 12, "poças: %d (o shader aceita até 12)" % puds.size())
	for pd: Dictionary in puds:
		_check(float(pd["r"]) > 0.0 and float(pd["from"]) >= 0.0 and float(pd["from"]) < 1.0, "poça inválida: %s" % [pd])
	var sl: Dictionary = cfg["slow"]
	_check(float(sl["player"]) > 0.3 and float(sl["player"]) < 1.0 and float(sl["foe"]) > 0.0 and is_equal_approx(float(sl["boss"]), 0.0) and float(sl["hold"]) > 0.0,
		"lentidão: %s" % [sl])
	var cur: Dictionary = cfg["current"]
	var lanes: Array = cur["lanes"]
	_check(lanes.size() >= 2 and lanes.size() <= 4 and float(cur["rage_push"]) > float(cur["push"]) and float(cur["warn"]) > 0.5, "correnteza: %s" % [cur])
	for ld: Dictionary in lanes:
		_check(str(ld["axis"]) in ["h", "v"] and absf(float(ld["dir"])) == 1.0 and float(ld["on"]) > 0.0 and float(ld["first"]) >= float(cur["warn"]), "faixa inválida: %s" % [ld])
	var floor_cfg: Dictionary = cfg["floor"]
	var shader_path := str(floor_cfg.get("shader", ""))
	_check(shader_path != "" and load(shader_path) is Shader, "shader do chão: %s" % shader_path)
	_check((floor_cfg["stone"] as Array).size() == 5 and (floor_cfg["water"] as Array).size() == 4 and (floor_cfg["rim"] as Array).size() == 4
		and (floor_cfg["coping"] as Array).size() == 3, "paletas do chão")
	# Os ginásios sem fatia seguem sem luta (K1; Vermilion ganhou a dela na K5b).
	for other in ["celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym"]:
		_check(Gyms.of(other) == null, "%s não devia ter luta ainda" % other)
		var o := SiteTheme.of(other)
		_check(is_equal_approx(o.run_s, 900.0) and not o.own_finale() and o.finale_name() == "Mewtwo", "%s devia seguir 15:00 + Mewtwo" % other)


func _theme() -> void:
	var t := SiteTheme.of(SITE)
	_check(t.finale == SiteTheme.FINALE_GYM and t.gym_finale() and t.own_finale() and is_equal_approx(t.run_s, 480.0),
		"tema de Cerulean: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Misty" and t.finale_clock() == "MISTY", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 3 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4, "piso do ginásio aquático")
	_check(Array(t.cast_types) == ["water", "flying"] and t.weight_of(["water"]) > 1.0 and t.weight_of(["fire"]) == 1.0, "elenco de Água/Voador")
	_check(t.sound_layers.has("camp_water") and t.pollen == 0, "som de água e sem pólen")
	_check(t.tree_lone == 0.0 and t.tree_grove_hash == 0.0 and t.deco_grass_hash == 0.0 and t.deco_loose_tuft == 0.0 and t.deco_flowers == 0.0
		and t.deco_reeds == 0.0 and t.deco_fern == 0.0 and t.deco_pebbles == 0.0 and t.deco_palm > 0.0 and t.deco_buoy > 0.0 and t.deco_puddle > 0.0,
		"Cerulean: sem árvores nem mato, com palmeiras, boias e poças")
	WorldGen.configure(t)
	var trees := 0
	for ty in range(-120, 120):
		for tx in range(-120, 120):
			if WorldGen.is_tree(tx, ty):
				trees += 1
	var deco: Node = load("res://scripts/scenery_deco.gd").new()
	deco.call("use_theme", t)
	var spots: Array[Vector3] = []
	for ty in range(0, 100):
		for tx in range(0, 100):
			deco.call("tile", tx, ty, spots)
	var kinds := {}
	for sp in spots:
		kinds[int(sp.z)] = int(kinds.get(int(sp.z), 0)) + 1
	const D := preload("res://scripts/scenery_deco.gd")
	var green := 0
	for k: int in [D.TUFT, D.TUFT_SMALL, D.TUFT_WARM, D.FLOWER_Y, D.FLOWER_P, D.FLOWER_W, D.FERN, D.MUSHROOM, D.BUSH, D.LOG, D.REED, D.PEBBLE, D.ROCK, D.CRACK_TUFT]:
		green += int(kinds.get(k, 0))
	var palms := int(kinds.get(D.PALM, 0))
	var buoys := int(kinds.get(D.BUOY, 0))
	var puddles := int(kinds.get(D.PUDDLE, 0))
	_check(trees == 0 and green == 0 and palms > 20 and palms < 400 and buoys > 10 and puddles > 50,
		"Cerulean: árvores %d, mato/pedras %d, palmeiras %d, boias %d, poças %d" % [trees, green, palms, buoys, puddles])
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	# O mapa de sempre e Pewter não ganham as peças novas.
	var d := SiteTheme.of("")
	_check(d.deco_palm == 0.0 and d.deco_buoy == 0.0 and d.deco_puddle == 0.0 and d.deco_pebbles == 1.0 and d.ground_style == 0, "padrão intocado")
	_check(SiteTheme.of("pewter_gym").deco_pebbles == 1.0 and SiteTheme.of("pewter_gym").ground_style == 2, "Pewter intocado")
	_check(Gyms.counter_text("water") == "Planta e Elétrico", "dica: %s" % Gyms.counter_text("water"))


func _badge() -> void:
	var s := Regions.site(SITE)
	_check(is_equal_approx(s.badge_bonus, 0.08) and s.badge_name == "Insígnia da Cascata" and s.badge_type == "water", "insígnia nos dados: %s %s %s" % [s.badge_bonus, s.badge_name, s.badge_type])
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, SITE, "normal", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("water"), 1.08), "Água com a insígnia: %s" % Regions.badge_mul("water"))
	for other in ["fire", "rock", "grass", "electric", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia da Cascata não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Água", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save.get("coins", 0))
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia da Cascata" and str(out["badge_type"]) == "water" and str(out["badge_bonus"]).contains("8%"),
			"vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "water") and int(save["regions"]["kanto"]["badges"]["water"]["mode"]) == Regions.mode_index(mode), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "whirlpool" and KecleonShop.tm_count(save, "whirlpool") == 1 and int(out["coins"]) == 900 and int(save["coins"]) == coins0 + 900,
			"MT e moedas na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["tm"]) == "" and int(again["coins"]) == 0 and KecleonShop.tm_count(save, "whirlpool") == 1
			and int(save["coins"]) == coins0 + 900, "2ª vitória repetiu a recompensa: %s" % again)
	var rt := Regions.reward_text(SITE)
	_check(rt.begins_with("Insígnia da Cascata, MT Redemoinho") and rt.contains("900 moedas"), "recompensa: %s" % rt)
	_check(Regions.site(SITE).reward_coins > Regions.site("pewter_gym").reward_coins, "moedas acima das de Pewter")


## A mecânica da maré numa arena montada à parte (sem run): poças, piscina, correnteza e uniforms.
func _mechanic() -> void:
	var g := Gyms.of(SITE)
	if g == null:
		return
	var arena := GymArena.new()
	root.add_child(arena)
	arena.build(g, Vector2i(100, 50), 1.0)
	var mech: Node = arena.mechanic
	_check(mech != null and mech.has_method("water_at") and arena.blocks.size() == 4, "mecânica e 4 colunas: %s" % [arena.blocks.size()])
	if mech == null:
		arena.free()
		return
	var mat := arena.floor_material()
	_check(mat != null and mat.shader.resource_path.ends_with("gym_floor_water.gdshader"), "chão de Água")
	_check(mat.get_shader_parameter("water") is PackedVector3Array and (mat.get_shader_parameter("water") as PackedVector3Array).size() == 4, "paleta da água no shader")
	var pool: Rect2 = mech.call("pool_rect")
	_check(pool.has_point(arena.center) and is_equal_approx(pool.size.x, 8.0 * 32.0), "piscina: %s" % pool)
	var n := (g.arena_cfg["puddles"] as Array).size()
	# Vazante: só a piscina tem água.
	mech.call("force_level", 0.0)
	_check(bool(mech.call("water_at", arena.center)) and not bool(mech.call("water_at", mech.call("puddle_at", 0))), "vazante: piscina com água, poça seca")
	for k in n:
		_check(float(mech.call("puddle_r", k)) == 0.0, "poça %d com água na vazante" % k)
	# Meia maré: as poças de limiar baixo já enchem, as de limiar alto não.
	mech.call("force_level", 0.4)
	var froms: Array = []
	for pd: Dictionary in g.arena_cfg["puddles"]:
		froms.append(float(pd["from"]))
	for k in n:
		var r := float(mech.call("puddle_r", k))
		_check((r > 0.0) == (float(froms[k]) < 0.4), "poça %d na meia maré: r %.1f (limiar %.2f)" % [k, r, froms[k]])
	_check(is_equal_approx(float(mech.get("level")), 0.4), "nível forçado: %s" % mech.get("level"))
	# Cheia: todas no raio máximo; o centro de cada uma tem água.
	mech.call("force_level", 1.0)
	for k in n:
		var pd: Dictionary = (g.arena_cfg["puddles"] as Array)[k]
		_check(is_equal_approx(float(mech.call("puddle_r", k)), float(pd["r"])) and bool(mech.call("water_at", mech.call("puddle_at", k))), "poça %d na cheia" % k)
	var puds: PackedVector4Array = mat.get_shader_parameter("puds")
	_check(puds.size() == 12 and is_equal_approx(puds[0].z, float((g.arena_cfg["puddles"] as Array)[0]["r"])) and is_equal_approx(float(mat.get_shader_parameter("tide")), 1.0),
		"poças no shader: %s" % [puds[0]])
	# Correnteza: parada não empurra; correndo, só dentro da faixa e no sentido dela; mais forte na fúria.
	var cur: Dictionary = g.arena_cfg["current"]
	var p0: Vector2 = mech.call("lane_point", 0, 0.0)
	_check((mech.call("push_at", p0) as Vector2) == Vector2.ZERO and not bool(mech.call("lane_running", 0)), "faixa parada empurrou")
	mech.call("force_lane", 0, 3.0)
	var lane0: Dictionary = (cur["lanes"] as Array)[0]
	var want := Vector2(float(lane0["dir"]), 0.0) * float(cur["push"]) if str(lane0["axis"]) == "h" else Vector2(0.0, float(lane0["dir"])) * float(cur["push"])
	_check((mech.call("push_at", p0) as Vector2).is_equal_approx(want), "empurrão da faixa: %s (esperado %s)" % [mech.call("push_at", p0), want])
	var off_band := p0 + Vector2(0, float(cur["half"]) + 6.0) if str(lane0["axis"]) == "h" else p0 + Vector2(float(cur["half"]) + 6.0, 0)
	_check((mech.call("push_at", off_band) as Vector2) == Vector2.ZERO, "fora da faixa não devia empurrar")
	mech.call("set_rage", true)
	_check(is_equal_approx((mech.call("push_at", p0) as Vector2).length(), float(cur["rage_push"])), "fúria: correnteza mais forte")
	# O ciclo sozinho: 30 s de tiques com a fúria desligada enchem a maré e correm as faixas.
	mech.call("set_rage", false)
	mech.call("force_level", 0.0)
	var floods0 := int(mech.get("floods"))
	var surges0 := int(mech.get("surges"))
	for _i in 1800:
		mech.call("_physics_process", 1.0 / 60.0)
	_check(int(mech.get("floods")) >= floods0 + 2 and int(mech.get("surges")) >= surges0 + 3, "ciclo: cheias %d, faixas %d" % [int(mech.get("floods")) - floods0, int(mech.get("surges")) - surges0])
	var st: PackedFloat32Array = mat.get_shader_parameter("lane_state")
	_check(st.size() == 4, "estado das faixas no shader")
	arena.free()
	ArenaGrid.close()


func _panel() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Misty") and info.contains("Tipo do líder: Água")
		and info.contains("Equipe: Psyduck, Starmie e Gyarados (ás)") and info.contains("Dica: golpes de Planta e Elétrico")
		and info.contains("Arena: A maré sobe e desce") and info.contains("Insígnia da Cascata: +8% no dano de golpes de Água"), "painel de Cerulean: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible, "Cerulean não devia mostrar o aviso de prévia")
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(reward.contains("Insígnia da Cascata") and reward.contains("Redemoinho") and reward.contains("900 moedas"), "recompensa no painel: %s" % reward)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
