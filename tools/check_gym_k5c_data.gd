extends SceneTree

## Ginásio de Celadon, K5c (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k5c_data.gd
## Confere: data/gyms.json lido para o Gym da Erika (equipe na ordem de regions.json, o ás por último e mais forte,
## Tangela com chicotes em leque, Victreebel com folhas, anel de pólen e investida, Vileplume com os esporos só na fúria,
## frase da fúria, mecânica "grass" com script, layout próprio sem rocha '#' — flores gigantes, canteiros e o lago —,
## peça baixa e chata, shader do chão e números); a grade da arena (lago e canteiro bloqueiam o corpo e deixam o tiro
## passar, a flor bloqueia os dois, a ponte é chão); o tema do local (final "gym", 8:00, ERIKA no placar, jardim estilo 5,
## árvores do jardim assadas e esparsas, lanternas, azaleias, bambus e íris, elenco Planta/Veneno/Inseto, outros temas
## intocados); bônus e nome da insígnia do Arco-Íris (×1,08 só em Planta); primeira vitória dá insígnia, MT Gigadreno e
## 1100 moedas uma vez só (nas 3 dificuldades); a mecânica numa GymArena montada à parte com um jogador de mentira
## (pólen: as flores puxam o ar e sopram, a nuvem vaga e fica no disco, exposição antes da confusão, confusão com o tempo
## dos dados e carência; trepadeiras: saem do canteiro mais perto, o aviso no shader, prendem e ferem só no círculo e só
## ao irromper, carência, recolhem e somem; fúria: nuvens maiores e mais frequentes, trepadeiras mais rápidas e em maior
## número, o ás solta pólen; imunidade: o Pokémon da líder no pólen e na trepadeira não é tocado); o painel do mapa
## regional sem o aviso de prévia; os 8 ginásios têm luta (K5g).

const SITE := "celadon_gym"
const DT := 1.0 / 60.0
const FAKE := """extends Node2D
var down := false
var conf_t := 0.0
var daze_t := 0.0
var hp := 1000.0
var velocity := Vector2.ZERO
var hurts := 0
var calls := 0
func confuse(s: float) -> void:
	calls += 1
	conf_t = maxf(conf_t, s)
func daze(s: float) -> void:
	calls += 1
	daze_t = maxf(daze_t, s)
func hurt(d: float, _src := "", _side := 0, _type := -1) -> void:
	calls += 1
	hurts += 1
	hp -= d
func slow_add(_f: float, _s: float) -> void:
	calls += 1
"""

var _fail := ""
var _step := 0
var _map: Control
var _fake: Node2D
var _mon: Node2D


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
	_check(g != null, "Celadon sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Erika" and g.badge_type == "grass" and g.badge_name == "Insígnia do Arco-Íris" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [114, 71, 45] and Array(s.team) == [114, 71, 45], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team[0].name == "Tangela" and g.team[1].name == "Victreebel" and g.team[2].name == "Vileplume", "nomes da equipe")
	_check(not g.team[0].ace and not g.team[1].ace and g.team[2].ace, "só o último é o ás")
	var ace := g.team[2]
	for m in g.team:
		_check(not m.attacks.is_empty(), "%s sem ataque" % m.name)
		for a in m.attacks:
			_check(a.kind in ["fan", "ring", "dash"] and a.every > 0.0 and a.dmg > 0.0 and a.range_px > 0.0, "ataque inválido de %s: %s" % [m.name, a.kind])
			_check(not a.rage_only or m.ace, "%s tem ataque só de fúria sem ser o ás" % m.name)
		if not m.ace:
			_check(m.hp < ace.hp, "o ás devia ter mais vida: %s" % m.name)
	# Vida um pouco acima da de Vermilion em cada posição.
	var verm := Gyms.of("vermilion_gym")
	for i in 3:
		_check(g.team[i].hp > verm.team[i].hp, "vida de %s devia passar a do %s de Vermilion" % [g.team[i].name, verm.team[i].name])
	# Tangela: chicotes (leque largo e par longo); Victreebel: folhas, anel de pólen e investida; Vileplume: esporos na fúria.
	_check(_kinds(g.team[0]) == ["fan", "fan"] and g.team[0].attacks[0].n >= 5 and g.team[0].attacks[1].range_px > g.team[0].attacks[0].range_px,
		"Tangela: chicotes em leque: %s" % [_kinds(g.team[0])])
	_check(_kinds(g.team[1]) == ["fan", "ring", "dash"], "Victreebel: folhas, anel e investida: %s" % [_kinds(g.team[1])])
	var rage_only := 0
	for a in ace.attacks:
		if a.rage_only:
			rage_only += 1
			_check(a.kind == "ring" and a.n >= 20, "esporos da Vileplume: %s %d" % [a.kind, a.n])
	_check(rage_only == 1 and ace.attacks.size() == 3 and _kinds(ace).count("ring") == 2, "Vileplume: pólen, pétalas e os esporos só na fúria")
	_check(g.team_text() == "Tangela, Victreebel e Vileplume (ás)", "texto da equipe: %s" % g.team_text())
	_check(g.portrait == "res://assets/trainers/erika.png" and load(g.portrait) is Texture2D, "retrato da Erika: %s" % g.portrait)
	_check(g.quote != "" and g.title.contains("Celadon"), "frase e título")
	_check(g.rage_text.to_lower().contains("pólen") and g.rage_text.to_lower().contains("trepadeiras"), "frase da fúria: %s" % g.rage_text)
	_check(g.arena_text.to_lower().contains("pólen") and g.arena_text.to_lower().contains("trepadeiras"), "texto da arena: %s" % g.arena_text)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for m in g.team:
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	_check(g.mechanic == "grass" and ResourceLoader.exists("res://scripts/arena_grass.gd"), "mecânica: %s" % g.mechanic)
	# Layout próprio (regra do dono): sem rocha/coluna '#', só as peças do jardim.
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var count := {}
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			_check(ch == "." or g.pieces.has(ch), "peça sem estilo no layout: '%s'" % ch)
			count[ch] = int(count.get(ch, 0)) + 1
	_check(not count.has("#"), "Celadon não usa a rocha/coluna '#'")
	_check(int(count.get("F", 0)) == 16 and int(count.get("B", 0)) == 18 and int(count.get("w", 0)) > 40, "peças: %s" % [count])
	var f := g.pieces["F"] as Gyms.Piece
	var b := g.pieces["B"] as Gyms.Piece
	var w := g.pieces["w"] as Gyms.Piece
	_check(f.style == "bloom" and f.shots and not f.flat, "flor gigante: bloqueia o tiro e tem bloco")
	_check(b.style == "bed" and not b.shots and not b.flat, "canteiro: baixo (o tiro passa), com bloco")
	_check(w.style == "pond" and not w.shots and w.flat, "lago: baixo e chato")
	_check(g.pass_chars().contains("B") and g.pass_chars().contains("w") and not g.pass_chars().contains("F"), "peças baixas: %s" % g.pass_chars())
	# Os outros ginásios não ganharam peça baixa.
	for other in ["pewter_gym", "cerulean_gym", "vermilion_gym"]:
		_check(Gyms.of(other).pass_chars() == "", "%s ganhou peça baixa" % other)
	var cfg := g.arena_cfg
	var pc: Dictionary = cfg["pollen"]
	_check(float(pc["rage_every"]) < float(pc["every"]) and float(pc["rage_r"]) > float(pc["r"]) and float(pc["rage_drift"]) > float(pc["drift"])
		and int(pc["rage_max"]) >= int(pc["max"]) and int(pc["max"]) <= 12, "pólen e fúria: %s" % [pc])
	var cf: Dictionary = cfg["confusion"]
	# Critério de justiça (plano): confusão curta, nunca instantânea e com carência depois.
	_check(float(cf["secs"]) >= 1.0 and float(cf["rage_secs"]) <= 3.5 and float(cf["expose"]) >= 0.2 and float(cf["grace"]) >= 1.0 and float(cf["core"]) <= 1.0,
		"confusão: %s" % [cf])
	var vd: Dictionary = cfg["vines"]
	_check(float(vd["rage_every"]) < float(vd["every"]) and int(vd["rage_n"]) > int(vd["n"]) and float(vd["rage_warn"]) < float(vd["warn"])
		and float(vd["warn"]) >= 0.9 and float(vd["rage_r"]) > float(vd["r"]) and int(vd["max"]) <= 8, "trepadeiras: %s" % [vd])
	_check(float(cfg["player"]["dmg"]) > 0.0 and float(cfg["player"]["root"]) > 0.3 and float(cfg["player"]["root"]) < 1.6 and float(cfg["player"]["grace"]) > 0.5,
		"prisão do jogador: %s" % [cfg["player"]])
	_check((cfg["bridge"] as Array).size() == 4, "ponte")
	var floor_cfg: Dictionary = cfg["floor"]
	_check(load(str(floor_cfg["shader"])) is Shader and str(floor_cfg["shader"]).ends_with("gym_floor_grass.gdshader"), "shader do chão")
	_check(ResourceLoader.exists("res://shaders/gym_air_grass.gdshader"), "shader das nuvens")
	_check((floor_cfg["water"] as Array).size() == 4 and (floor_cfg["vine"] as Array).size() == 4 and (floor_cfg["pollen"] as Array).size() == 3
		and (floor_cfg["block"] as Array).size() == 7 and (floor_cfg["rim"] as Array).size() == 4, "paletas do chão")
	# Fatia K5g: os 8 ginásios de Kanto têm luta (nenhum "ainda sem luta").
	for site_id in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym"]:
		_check(Gyms.has_fight(site_id) and SiteTheme.of(site_id).own_finale(), "%s sem luta" % site_id)


func _kinds(m: Gyms.Member) -> Array[String]:
	var out: Array[String] = []
	for a in m.attacks:
		out.append(a.kind)
	return out


func _theme() -> void:
	var t := SiteTheme.of(SITE)
	_check(t.finale == SiteTheme.FINALE_GYM and t.own_finale() and is_equal_approx(t.run_s, 480.0), "tema de Celadon: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Erika" and t.finale_clock() == "ERIKA", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 5 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4, "jardim estilo 5")
	_check(Array(t.cast_types) == ["grass", "poison", "bug"] and t.weight_of(["grass"]) > 1.0 and t.weight_of(["fire"]) == 1.0, "elenco Planta/Veneno/Inseto")
	_check(t.tree_set == "garden" and FileAccess.file_exists(WorldBake.path_of("garden")) and WorldBake.load_trees("garden").size() == 12, "árvores do jardim assadas")
	_check(t.sound_layers.has("camp_leaves") and t.sound_layers.has("camp_water"), "som do jardim: %s" % [t.sound_layers])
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
	var other := 0
	for k: int in [D.REED, D.MUSHROOM, D.GLOW, D.WEB, D.LOG, D.BUSH, D.BOULDER, D.CRACK_TUFT, D.PALM, D.BUOY, D.PUDDLE, D.GENERATOR, D.POLE, D.CABLE, D.SIGN, D.PEBBLE, D.ROCK]:
		other += int(kinds.get(k, 0))
	var lanterns := int(kinds.get(D.LANTERN, 0))
	var azaleas := int(kinds.get(D.AZALEA, 0))
	var bamboos := int(kinds.get(D.BAMBOO, 0))
	_check(trees > 50 and trees < 1500 and other == 0 and lanterns > 10 and azaleas > 40 and bamboos > 15 and lanterns + azaleas + bamboos < 900,
		"Celadon: árvores %d, peças de outro tema %d, lanternas %d, azaleias %d, bambus %d" % [trees, other, lanterns, azaleas, bamboos])
	# Íris só na beira da água.
	var iris := 0
	for sp in spots:
		if int(sp.z) == D.IRIS:
			iris += 1
			var tx := floori(sp.x / 32.0)
			var ty := floori(sp.y / 32.0)
			var wet := false
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if WorldGen.terrain(tx + o.x, ty + o.y) == WorldGen.LIQUID:
					wet = true
			_check(wet, "íris longe da água em %d, %d" % [tx, ty])
	_check(iris > 0, "sem íris na beira do lago")
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	for id in ["", "viridian_forest", "pewter_gym", "cerulean_gym", "vermilion_gym"]:
		var o := SiteTheme.of(id)
		_check(o.deco_lantern == 0.0 and o.deco_azalea == 0.0 and o.deco_bamboo == 0.0 and o.deco_iris == 0.0 and o.ground_style != 5 and o.tree_set != "garden",
			"%s ganhou peças de Celadon" % id)
	_check(Gyms.counter_text("grass") == "Fogo, Gelo, Veneno, Voador e Inseto", "dica: %s" % Gyms.counter_text("grass"))


func _badge() -> void:
	var s := Regions.site(SITE)
	_check(is_equal_approx(s.badge_bonus, 0.08) and s.badge_name == "Insígnia do Arco-Íris" and s.badge_type == "grass", "insígnia nos dados")
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, SITE, "normal", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("grass"), 1.08), "Planta com a insígnia: %s" % Regions.badge_mul("grass"))
	for other in ["fire", "rock", "water", "electric", "poison", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia do Arco-Íris não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Planta", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save.get("coins", 0))
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia do Arco-Íris" and str(out["badge_type"]) == "grass", "vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "grass"), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "giga-drain" and KecleonShop.tm_count(save, "giga-drain") == 1 and int(out["coins"]) == 1100 and int(save["coins"]) == coins0 + 1100,
			"MT e moedas na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["tm"]) == "" and int(again["coins"]) == 0 and KecleonShop.tm_count(save, "giga-drain") == 1
			and int(save["coins"]) == coins0 + 1100, "2ª vitória repetiu a recompensa: %s" % again)
	var rt := Regions.reward_text(SITE)
	_check(rt.begins_with("Insígnia do Arco-Íris, MT Gigadreno") and rt.contains("1100 moedas"), "recompensa: %s" % rt)
	_check(Regions.site(SITE).reward_coins > Regions.site("vermilion_gym").reward_coins, "moedas acima das de Vermilion")
	var tms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tms.json"))
	var price := int(tms["price"]["giga-drain"])
	_check(price >= 660 and price <= 840, "MT fora da faixa dos ginásios: %d" % price)
	_check(((tms["moves"] as Dictionary).get("giga-drain", []) as Array).size() > 0, "Gigadreno sem quem aprenda")


## A mecânica do jardim numa arena montada à parte (sem run), com um jogador e um Pokémon da líder de mentira.
func _mechanic() -> void:
	var g := Gyms.of(SITE)
	if g == null:
		return
	var script := GDScript.new()
	script.source_code = FAKE
	script.reload()
	_fake = Node2D.new()
	_fake.set_script(script)
	_fake.add_to_group("player")
	root.add_child(_fake)
	_mon = Node2D.new()
	_mon.set_script(script)
	_mon.add_to_group("gym_member")
	root.add_child(_mon)
	var arena := GymArena.new()
	root.add_child(arena)
	arena.build(g, Vector2i(100, 50), 1.0)
	var mech: Node = arena.mechanic
	_check(mech != null and mech.has_method("force_cloud") and arena.blocks.size() == 4 + 6, "mecânica e 10 peças: %d" % arena.blocks.size())
	if mech == null:
		arena.free()
		return
	var styles := {}
	for b in arena.blocks:
		styles[b.style] = int(styles.get(b.style, 0)) + 1
	_check(styles == {"bloom": 4, "bed": 6}, "estilos montados: %s" % [styles])
	_check(int(mech.call("flower_count")) == 4 and int(mech.call("bed_count")) == 6, "flores e canteiros na mecânica")
	var c := arena.center
	# Grade: lago e canteiro bloqueiam o corpo e deixam o tiro passar; a flor bloqueia os dois; a ponte e o centro são chão.
	var pond := c + Vector2(-6, 0) * 32.0
	var bed := c + Vector2(-10, 0) * 32.0
	var bloom := c + Vector2(-6.5, -7.5) * 32.0
	_check(ArenaGrid.solid_at(pond) and not ArenaGrid.shot_solid_at(pond), "lago: corpo bloqueia, tiro passa")
	_check(ArenaGrid.solid_at(bed) and not ArenaGrid.shot_solid_at(bed), "canteiro: corpo bloqueia, tiro passa")
	_check(ArenaGrid.solid_at(bloom) and ArenaGrid.shot_solid_at(bloom), "flor: bloqueia corpo e tiro")
	_check(not ArenaGrid.solid_at(c) and not ArenaGrid.solid_at(c + Vector2(0, -96)) and not ArenaGrid.solid_at(c + Vector2(0, 96)), "a ponte devia ser chão")
	_check(ArenaGrid.tile_blocked(floori(pond.x / 32.0), floori(pond.y / 32.0)), "o caminho dos chefes devia contornar o lago")
	var mat := arena.floor_material()
	_check(mat.shader.resource_path.ends_with("gym_floor_grass.gdshader"), "chão do jardim")
	var rows: PackedInt32Array = mat.get_shader_parameter("pond_rows")
	_check(rows.size() >= 27 and rows[13] != 0 and rows[0] == 0, "máscara do lago no shader")
	var br: Vector4 = mat.get_shader_parameter("bridge")
	_check(br.z > br.x and br.w > br.y and Rect2(br.x, br.y, br.z - br.x, br.w - br.y).has_point(c), "ponte no shader: %s" % br)
	var air := arena.get_node_or_null("PollenAir") as Polygon2D
	_check(air != null and (air.material as ShaderMaterial).shader.resource_path.ends_with("gym_air_grass.gdshader") and air.z_index == 2, "quad das nuvens no ar")
	var cfg := g.arena_cfg
	# Pólen pelo calendário: as flores puxam o ar (brilham) e depois sopram, uma nuvem por flor.
	mech.call("quiet", 0.5)
	_fake.global_position = c + Vector2(0, 300)
	_tick(mech, 0.5 + 0.3)
	var lit := 0
	for b in arena.blocks:
		if b.style == "bloom" and b.charge > 0.0:
			lit += 1
	_check(lit == 1 and int(mech.call("cloud_count")) == 0, "a flor devia puxar o ar antes do sopro: acesas %d, nuvens %d" % [lit, mech.call("cloud_count")])
	_tick(mech, float(cfg["pollen"]["inhale"]))
	_check(int(mech.call("cloud_count")) == 1, "a flor devia soprar uma nuvem: %d" % mech.call("cloud_count"))
	var p0: Vector2 = mech.call("cloud_pos", 0)
	_tick(mech, 2.0)
	var p1: Vector2 = mech.call("cloud_pos", 0)
	var speed := p0.distance_to(p1) / 2.0
	_check(speed > float(cfg["pollen"]["drift"]) * 0.8 and speed < float(cfg["pollen"]["drift"]) * 1.2, "a nuvem devia vagar a %s px/s: %.1f" % [cfg["pollen"]["drift"], speed])
	# Exposição: no núcleo, não confunde antes de `expose` s; depois confunde pelo tempo dos dados; carência.
	mech.call("quiet", 60.0)
	_fake.global_position = c + Vector2(100, 220)
	mech.call("force_cloud", _fake.global_position)
	var expose := float(cfg["confusion"]["expose"])
	_tick_fake(mech, expose * 0.6)
	_check(float(_fake.get("conf_t")) == 0.0 and float(mech.call("exposure_k")) > 0.4, "confundiu antes da exposição: %s" % mech.call("exposure_k"))
	_tick_fake(mech, expose * 0.6)
	var secs := float(cfg["confusion"]["secs"])
	_check(int(mech.get("confusions")) == 1 and absf(float(_fake.get("conf_t")) - secs) < 0.2, "confusão de %s s: %s" % [secs, _fake.get("conf_t")])
	_tick_fake(mech, secs + float(cfg["confusion"]["grace"]) * 0.8)
	_check(int(mech.get("confusions")) == 1 and float(_fake.get("conf_t")) == 0.0, "pegou pólen de novo na carência")
	_tick_fake(mech, float(cfg["confusion"]["grace"]) * 0.2 + 0.1)
	mech.call("quiet", 60.0)
	mech.call("force_cloud", _fake.global_position)
	_tick_fake(mech, expose + 0.1)
	_check(int(mech.get("confusions")) == 2, "depois da carência o pólen devia confundir de novo")
	# Fora do núcleo: a exposição cai e nada acontece.
	mech.call("quiet", 60.0)
	_fake.set("conf_t", 0.0)
	_tick_fake(mech, float(cfg["confusion"]["grace"]) + secs)
	var n0 := int(mech.get("confusions"))
	mech.call("force_cloud", c + Vector2(-250, 230))
	_fake.global_position = c + Vector2(250, 230)
	_tick_fake(mech, 2.0)
	_check(int(mech.get("confusions")) == n0 and float(mech.call("exposure_k")) == 0.0, "confundiu fora da nuvem")
	# Imunidade: o Pokémon da líder no núcleo da nuvem e no círculo da trepadeira não é tocado.
	mech.call("quiet", 60.0)
	_fake.global_position = c + Vector2(260, -200)
	_mon.global_position = c + Vector2(0, 200)
	mech.call("force_cloud", _mon.global_position)
	mech.call("force_vine", _mon.global_position)
	_tick_fake(mech, 3.5)
	_check(int(_mon.get("calls")) == 0, "o Pokémon da líder foi tocado: %d" % int(_mon.get("calls")))
	# Trepadeira no jogador: sai do canteiro mais perto, avisa no shader, só prende ao irromper, fere e prende; carência.
	mech.call("quiet", 60.0)
	_fake.global_position = c + Vector2(-210, 140)
	var hp0 := float(_fake.get("hp"))
	var roots0 := int(mech.get("roots"))
	mech.call("force_vine", _fake.global_position)
	var vi := int(mech.call("vine_count")) - 1
	var from: Vector2 = mech.call("vine_from", vi)
	var src := arena.blocks[int(mech.call("vine_bed", vi))]
	var near := INF
	for b in arena.blocks:
		if b.style == "bed":
			near = minf(near, (Vector2(b.tiles.position) * 32.0 + Vector2(b.tiles.size) * 16.0).distance_to(_fake.global_position))
	var src_c := Vector2(src.tiles.position) * 32.0 + Vector2(src.tiles.size) * 16.0
	_check(src.style == "bed" and is_equal_approx(src_c.distance_to(_fake.global_position), near) and Rect2(Vector2(src.tiles.position) * 32.0, Vector2(src.tiles.size) * 32.0).grow(1.0).has_point(from),
		"a trepadeira devia sair da borda do canteiro mais perto")
	var warn := float(cfg["vines"]["warn"])
	_tick_fake(mech, warn * 0.5)
	var st: PackedVector4Array = mat.get_shader_parameter("vines")
	_check(st[vi].w > 0.3 and st[vi].w < 0.7 and src.charge > 0.0, "aviso da trepadeira no shader: %s" % st[vi].w)
	_check(float(_fake.get("daze_t")) == 0.0 and float(_fake.get("hp")) == hp0, "prendeu antes de irromper")
	_tick_fake(mech, warn * 0.5 + 0.05)
	var dmg := float(cfg["player"]["dmg"])
	_check(int(mech.get("roots")) == roots0 + 1 and absf(float(_fake.get("daze_t")) - float(cfg["player"]["root"])) < 0.1 and is_equal_approx(hp0 - float(_fake.get("hp")), dmg),
		"trepadeira no jogador: presa %s, vida %s" % [_fake.get("daze_t"), hp0 - float(_fake.get("hp"))])
	st = mat.get_shader_parameter("vines")
	_check(st[vi].w >= 1.0 and st[vi].w < 2.0, "trepadeira presa no shader: %s" % st[vi].w)
	mech.call("force_vine", _fake.global_position)
	_tick_fake(mech, warn + 0.05)
	_check(int(mech.get("roots")) == roots0 + 1, "prendeu de novo na carência")
	_tick_fake(mech, float(cfg["vines"]["hold"]) + float(cfg["vines"]["retract"]) + 0.2)
	_check(int(mech.call("vine_count")) == 0, "as trepadeiras deviam recolher e sumir: %d" % mech.call("vine_count"))
	# Fora do círculo: nada.
	_tick_fake(mech, 2.0)
	var r0 := int(mech.get("roots"))
	mech.call("force_vine", c + Vector2(-210, 140))
	_fake.global_position = c + Vector2(-210, 140) + Vector2(float(cfg["vines"]["r"]) + 40.0, 0.0)
	_tick_fake(mech, warn + 0.1)
	_check(int(mech.get("roots")) == r0, "prendeu fora do círculo")
	# Calendário das trepadeiras: `n` por leva, a primeira no jogador.
	mech.call("quiet", 0.1)
	_fake.global_position = c + Vector2(150, 240)
	_tick_fake(mech, 0.15)
	_check(int(mech.call("vine_count")) == int(cfg["vines"]["n"]) and (mech.call("vine_at", 0) as Vector2).distance_to(_fake.global_position) < 2.0,
		"leva de trepadeiras: %d, a primeira em %s" % [mech.call("vine_count"), mech.call("vine_at", 0)])
	# Nuvens ficam no disco depois de muito tempo vagando.
	mech.call("quiet", 0.5)
	_tick_fake(mech, 40.0)
	var inside := true
	for i in int(mech.call("cloud_count")):
		inside = inside and (mech.call("cloud_pos", i) as Vector2).distance_to(c) < arena.radius
	_check(int(mech.get("puffs")) >= 8 and inside, "pólen em 40 s: %d sopros, dentro do disco %s" % [mech.get("puffs"), inside])
	# Fúria: mais rápido, maior, mais trepadeiras; o ás solta pólen.
	var e0 := float(mech.call("puff_every"))
	var r_0 := float(mech.call("cloud_radius"))
	var w0 := float(mech.call("vine_warn"))
	var n_0 := int(mech.call("vines_per_wave"))
	var ve0 := float(mech.call("vine_every"))
	mech.call("set_rage", true)
	_check(float(mech.call("puff_every")) < e0 and float(mech.call("cloud_radius")) > r_0 and float(mech.call("vine_warn")) < w0
		and int(mech.call("vines_per_wave")) > n_0 and float(mech.call("vine_every")) < ve0 and float(mech.call("conf_secs")) > secs, "fúria do jardim")
	mech.call("quiet", 0.2)
	mech.set("_ace_left", 0.1)
	_mon.global_position = c + Vector2(0, -250)
	_tick_fake(mech, 0.3)
	_check(int(mech.get("ace_puffs")) == 1, "o ás em fúria devia soltar pólen: %d" % int(mech.get("ace_puffs")))
	_tick_fake(mech, 1.0)
	_check(int(mech.call("vine_count")) == int(cfg["vines"]["rage_n"]), "leva da fúria: %d" % mech.call("vine_count"))
	mech.call("stop")
	arena.free()
	_fake.free()
	_mon.free()
	ArenaGrid.close()


func _tick(mech: Node, secs: float) -> void:
	for _i in int(secs * 60.0):
		mech.call("_physics_process", DT)


## Avança a mecânica e o relógio dos estados do jogador de mentira.
func _tick_fake(mech: Node, secs: float) -> void:
	for _i in int(secs * 60.0):
		_fake.set("conf_t", maxf(0.0, float(_fake.get("conf_t")) - DT))
		_fake.set("daze_t", maxf(0.0, float(_fake.get("daze_t")) - DT))
		mech.call("_physics_process", DT)


func _panel() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Erika") and info.contains("Tipo do líder: Planta")
		and info.contains("Equipe: Tangela, Victreebel e Vileplume (ás)") and info.contains("Dica: golpes de Fogo, Gelo, Veneno, Voador e Inseto")
		and info.contains("Arena: Flores gigantes") and info.contains("Insígnia do Arco-Íris: +8% no dano de golpes de Planta"), "painel de Celadon: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible, "Celadon não devia mostrar o aviso de prévia")
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(reward.contains("Insígnia do Arco-Íris") and reward.contains("Gigadreno") and reward.contains("1100 moedas"), "recompensa no painel: %s" % reward)
	# Fatia K5g: os 8 ginásios têm luta; o aviso de prévia segue só nos locais especiais sem final próprio (Monte Lua).
	_map.call("select_site", "cerulean_cave")
	_check((_map.get("_p_note") as Label).visible and str((_map.get("_p_info") as Label).text).contains("15 min + Mewtwo"), "Caverna Cerúlea (sem final próprio até a K7) ainda com o aviso de prévia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5c_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
