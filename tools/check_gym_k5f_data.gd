extends SceneTree

## Ginásio de Cinnabar, K5f (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k5f_data.gd
## Confere: data/gyms.json lido para o Gym do Blaine (equipe na ordem de regions.json, o ás por último e mais forte, ataques,
## o anel só da fúria do Arcanine, frases, mecânica "fire" com script, layout próprio sem rocha/coluna '#' — rio de magma,
## ilhas, pontes, muros da mansão, agulhas de obsidiana e gêiseres —, nenhum estilo de peça de outra arena, shaders do chão,
## do ar e do calor e números com o critério de justiça); a grade da arena (rio e gêiser bloqueiam o corpo e deixam o tiro
## passar, ruínas e obsidiana bloqueiam os dois, ilhas e pontes são chão); o tema do local (final "gym", 8:00, BLAINE, chão
## estilo 8, sem árvores nem mato comum, fumarolas/rochas de magma/tocos/entulho contados numa área, elenco Fogo/Pedra, outros
## temas intocados, dica "Água, Terra e Pedra"); bônus e nome da insígnia do Vulcão (×1,08 só em Fogo); primeira vitória dá
## insígnia, MT Ataque de Chamas e 1400 moedas uma vez só (nas 3 dificuldades); a mecânica numa GymArena montada à parte com
## um jogador e um Pokémon do líder de mentira (alturas: rio, ilhas e pontes; a fração seca e a distância até o seco em todos
## os níveis, também na fúria; o ciclo: aviso sem lava, subida, cheia, descida; queimadura: nada antes da exposição, tiques
## pequenos pelo hurt_area, a queimadura que segue ao sair e para, Fogo com metade e sem queimadura, quem voa não sente, o
## Pokémon do líder não é tocado; gêiseres: aviso no bloco, erupção que fere de perto, crosta segura que esfria e volta a ser
## lava; calendário em 40 s; fúria: alvos mais altos, ciclo e gêiseres mais curtos); o painel do mapa sem o aviso de prévia;
## os 8 ginásios com luta (K5g).

const SITE := "cinnabar_gym"
const DT := 1.0 / 60.0
const FAKE := """extends Node2D
var down := false
var hp := 1000.0
var max_hp := 1000.0
var speed := 60.0
var radius := 24.0
var hold_t := 0.0
var velocity := Vector2.ZERO
var species := 7
var hovers := false
var hurts := 0
var areas := 0
var area_dmg := 0.0
var calls := 0
func hurt(d: float, _src := "", _side := 0, _type := -1) -> void:
	calls += 1
	hurts += 1
	hp -= d
func hurt_area(d: float, _src := "") -> void:
	calls += 1
	areas += 1
	area_dmg += d
	hp -= d
func daze(_s: float) -> void:
	calls += 1
"""

var _fail := ""
var _step := 0
var _map: Control
var _fake: Node2D
var _mon: Node2D


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 2:
		_gym_data()
		_theme()
		_badge()
		_record()
		_mechanic()
		_map = Control.new()
		_map.set_script(load("res://scripts/region_map_ui.gd"))
		root.add_child(_map)
		return false
	if _step == 4:
		_panel()
		return _finish()
	return false


func _gym_data() -> void:
	var g := Gyms.of(SITE)
	_check(g != null, "Cinnabar sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Blaine" and g.badge_type == "fire" and g.badge_name == "Insígnia do Vulcão" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [58, 77, 78, 59] and Array(s.team) == [58, 77, 78, 59], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team[0].name == "Growlithe" and g.team[1].name == "Ponyta" and g.team[2].name == "Rapidash" and g.team[3].name == "Arcanine",
		"nomes da equipe: %s %s %s %s" % [g.team[0].name, g.team[1].name, g.team[2].name, g.team[3].name])
	_check(not g.team[0].ace and not g.team[1].ace and not g.team[2].ace and g.team[3].ace, "só o último é o ás")
	var ace := g.team[3]
	var prev := 0.0
	for m in g.team:
		_check(not m.attacks.is_empty(), "%s sem ataque" % m.name)
		_check(m.hp > prev, "a vida devia subir na ordem da equipe: %s" % m.name)
		prev = m.hp
		for a in m.attacks:
			_check(a.kind in ["fan", "ring", "dash"] and a.every > 0.0 and a.dmg > 0.0 and a.range_px > 0.0, "ataque inválido de %s: %s" % [m.name, a.kind])
			_check(not a.rage_only or m.ace, "%s tem ataque só de fúria sem ser o ás" % m.name)
	var saf := Gyms.of("saffron_gym")
	_check(g.team[0].hp > saf.team[0].hp and ace.hp > saf.team[3].hp, "vida acima da de Saffron no 1º e no ás")
	var rage_only := 0
	for a in ace.attacks:
		if a.rage_only:
			rage_only += 1
			_check(a.kind == "ring" and a.n >= 26, "anel da fúria do Arcanine: %s %d" % [a.kind, a.n])
	_check(rage_only == 1, "Arcanine: um ataque só na fúria")
	_check(g.team_text() == "Growlithe, Ponyta, Rapidash e Arcanine (ás)", "texto da equipe: %s" % g.team_text())
	_check(g.portrait == "res://assets/trainers/blaine.png" and load(g.portrait) is Texture2D, "retrato do Blaine: %s" % g.portrait)
	_check(g.quote != "" and g.title.contains("Cinnabar"), "frase e título")
	_check(g.rage_text.to_lower().contains("lava") and g.rage_text.to_lower().contains("gêiser"), "frase da fúria: %s" % g.rage_text)
	_check(g.arena_text.to_lower().contains("lava") and g.arena_text.contains("gêiser") and g.arena_text.length() <= 150, "texto da arena: %s" % g.arena_text)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for m in g.team:
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	_check(g.mechanic == "fire" and ResourceLoader.exists("res://scripts/arena_fire.gd"), "mecânica: %s" % g.mechanic)
	# Layout próprio (regra do dono): sem rocha/coluna '#', só as peças da cratera.
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var count := {}
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			_check(ch == "." or g.pieces.has(ch), "peça sem estilo no layout: '%s'" % ch)
			count[ch] = int(count.get(ch, 0)) + 1
	_check(not count.has("#"), "Cinnabar não usa a rocha/coluna '#'")
	_check(int(count.get("~", 0)) >= 40 and int(count.get("b", 0)) == 16 and int(count.get("=", 0)) >= 12 and int(count.get("M", 0)) == 14
		and int(count.get("O", 0)) == 4 and int(count.get("G", 0)) == 4, "peças: %s" % [count])
	var styles := {"~": "magma", "b": "isle", "=": "bridge", "M": "ruin", "O": "obsidian", "G": "geyser"}
	for k: String in styles.keys():
		_check((g.pieces[k] as Gyms.Piece).style == styles[k], "estilo de '%s'" % k)
	var pm := g.pieces["~"] as Gyms.Piece
	_check(pm.flat and not pm.shots and not pm.mark, "o rio de magma é chato e baixo")
	_check((g.pieces["b"] as Gyms.Piece).mark and (g.pieces["="] as Gyms.Piece).mark, "ilhas e pontes são marcas de chão")
	_check(not (g.pieces["G"] as Gyms.Piece).shots and (g.pieces["M"] as Gyms.Piece).shots and (g.pieces["O"] as Gyms.Piece).shots, "o tiro passa pelo gêiser, não pelas ruínas e agulhas")
	_check(g.pass_chars().length() == 2 and g.pass_chars().contains("~") and g.pass_chars().contains("G"), "peças baixas: %s" % g.pass_chars())
	_check(g.mark_chars().length() == 2 and not g.fixed_chars().contains("b") and not g.fixed_chars().contains("="), "marcas: %s, fixas: %s" % [g.mark_chars(), g.fixed_chars()])
	# Nenhum estilo de peça repetido de outra arena (identidade própria), e nenhuma outra com marca de chão.
	for other in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym"]:
		var og := Gyms.of(other)
		_check(og.mark_chars() == "", "%s ganhou marca de chão" % other)
		for k: String in og.pieces.keys():
			var ost := (og.pieces[k] as Gyms.Piece).style
			_check(not (ost in ["magma", "isle", "bridge", "ruin", "obsidian", "geyser"]), "%s usa peça da cratera" % other)
			for mk: String in g.pieces.keys():
				_check((g.pieces[mk] as Gyms.Piece).style != ost, "Cinnabar repete a peça %s de %s" % [ost, other])
	var cfg := g.arena_cfg
	var lv: Dictionary = cfg["lava"]
	var bn: Dictionary = cfg["burn"]
	var gy: Dictionary = cfg["geyser"]
	# Critério de justiça (plano): aviso de pelo menos 1 s, subida gradual, a fúria só mais alta e mais curta, dano pequeno.
	var levels: Array = lv["levels"]
	var rage_levels: Array = lv["rage_levels"]
	_check(float(lv["warn"]) >= 1.2 and float(lv["rage_warn"]) >= 1.0 and float(lv["rise"]) >= 1.5 and float(lv["rage_rise"]) >= 1.2
		and float(lv["rage_calm"]) < float(lv["calm"]) and float(rage_levels.max()) > float(levels.max()) and float(rage_levels.max()) < float(lv["cap"]),
		"ciclo da lava: %s" % [lv])
	_check(float(bn["expose"]) > 0.0 and float(bn["tick"]) >= 0.4 and float(bn["dmg"]) <= 6.0 and float(bn["after_dmg"]) < float(bn["dmg"])
		and float(bn["after"]) <= 2.5 and float(bn["fire_k"]) < 1.0, "queimadura (dano de área pequeno): %s" % [bn])
	_check(float(gy["warn"]) >= 0.8 and float(gy["cool_r"]) > float(gy["r"]) and float(gy["cool_s"]) >= 4.0 and float(gy["rage_every"]) < float(gy["every"]), "gêiser: %s" % [gy])
	var floor_cfg: Dictionary = cfg["floor"]
	_check(load(str(floor_cfg["shader"])) is Shader and str(floor_cfg["shader"]).ends_with("gym_floor_fire.gdshader"), "shader do chão")
	_check(load("res://shaders/gym_air_fire.gdshader") is Shader and load("res://shaders/gym_haze_fire.gdshader") is Shader, "shaders do ar e do calor")
	_check((floor_cfg["stone"] as Array).size() == 5 and (floor_cfg["lava"] as Array).size() == 5 and (floor_cfg["rim"] as Array).size() == 4
		and (floor_cfg["obsidian"] as Array).size() == 3 and (floor_cfg["marble"] as Array).size() == 2 and (floor_cfg["block"] as Array).size() == 11, "paletas do chão")
	# Fatia K5g: Viridian ganhou a luta dela (os 8 ginásios de Kanto têm luta).
	_check(Gyms.has_fight("viridian_gym") and SiteTheme.of("viridian_gym").own_finale(), "Viridian sem luta")


func _theme() -> void:
	var t := SiteTheme.of(SITE)
	_check(t.finale == SiteTheme.FINALE_GYM and t.own_finale() and is_equal_approx(t.run_s, 480.0), "tema de Cinnabar: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Blaine" and t.finale_clock() == "BLAINE", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 8 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4, "chão estilo 8")
	_check(Array(t.cast_types) == ["fire", "rock"] and t.weight_of(["fire"]) > 1.0 and t.weight_of(["rock"]) > 1.0 and t.weight_of(["water"]) == 1.0, "elenco Fogo/Pedra")
	_check(t.fog > 0.0 and t.pollen == 0 and t.spores > 0 and t.shafts == 0.0, "cinza e brasas no ar: %s %s %s" % [t.fog, t.pollen, t.spores])
	_check(t.sound_layers.has("camp_fire"), "som do local: %s" % [t.sound_layers])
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
	for k: int in [D.TUFT, D.TUFT_SMALL, D.TUFT_WARM, D.FLOWER_Y, D.FLOWER_P, D.FLOWER_W, D.REED, D.MUSHROOM, D.FERN, D.GLOW, D.WEB, D.LOG, D.BUSH, D.BOULDER,
			D.CRACK_TUFT, D.PALM, D.BUOY, D.PUDDLE, D.GENERATOR, D.POLE, D.CABLE, D.SIGN, D.PEBBLE, D.ROCK, D.LANTERN, D.AZALEA, D.BAMBOO, D.IRIS,
			D.BARREL, D.OOZE, D.BANNER, D.THORN, D.LAMPPOST, D.HYDRANT, D.BENCH, D.CONE]:
		other += int(kinds.get(k, 0))
	var fum := int(kinds.get(D.FUMAROLE, 0))
	var rocks := int(kinds.get(D.MAGMA_ROCK, 0))
	var stumps := int(kinds.get(D.CHAR_STUMP, 0))
	var rubble := int(kinds.get(D.RUBBLE, 0))
	_check(trees == 0 and other == 0 and fum > 4 and rocks > 10 and stumps > 4 and rubble > 6 and fum + rocks + stumps + rubble < 900,
		"Cinnabar: árvores %d, peças de outro tema %d, fumarolas %d, rochas %d, tocos %d, entulho %d" % [trees, other, fum, rocks, stumps, rubble])
	_check(D.CELLS <= 64 and D.EMBER_CELLS.has(D.FUMAROLE) and D.EMBER_CELLS.has(D.MAGMA_ROCK) and D.FUMAROLE >= 32, "atlas do mato e as brasas no ember_mask")
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	for id in ["", "viridian_forest", "pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym"]:
		var o := SiteTheme.of(id)
		_check(o.deco_fumarole == 0.0 and o.deco_magma_rock == 0.0 and o.deco_char_stump == 0.0 and o.deco_rubble == 0.0 and o.ground_style != 8,
			"%s ganhou peças de Cinnabar" % id)
	_check(Gyms.counter_text("fire") == "Água, Terra e Pedra", "dica: %s" % Gyms.counter_text("fire"))


func _badge() -> void:
	var s := Regions.site(SITE)
	_check(is_equal_approx(s.badge_bonus, 0.08) and s.badge_name == "Insígnia do Vulcão" and s.badge_type == "fire", "insígnia nos dados")
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, SITE, "normal", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("fire"), 1.08), "Fogo com a insígnia: %s" % Regions.badge_mul("fire"))
	for other in ["psychic", "poison", "water", "electric", "grass", "rock", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia do Vulcão não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Fogo", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save.get("coins", 0))
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia do Vulcão" and str(out["badge_type"]) == "fire", "vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "fire"), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "flame-charge" and KecleonShop.tm_count(save, "flame-charge") == 1 and int(out["coins"]) == 1400 and int(save["coins"]) == coins0 + 1400,
			"MT e moedas na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["tm"]) == "" and int(again["coins"]) == 0 and KecleonShop.tm_count(save, "flame-charge") == 1
			and int(save["coins"]) == coins0 + 1400, "2ª vitória repetiu a recompensa: %s" % again)
	var rt := Regions.reward_text(SITE)
	_check(rt.begins_with("Insígnia do Vulcão, MT Ataque de Chamas") and rt.contains("1400 moedas"), "recompensa: %s" % rt)
	_check(Regions.site(SITE).reward_coins > Regions.site("saffron_gym").reward_coins, "moedas acima das de Saffron")
	var tms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tms.json"))
	var price := int(tms["price"]["flame-charge"])
	_check(price >= 510 and price <= 750 and ((tms["moves"] as Dictionary).get("flame-charge", []) as Array).size() > 0, "Ataque de Chamas na faixa de preço e com quem aprenda: %d" % price)


## A mecânica da cratera numa arena montada à parte (sem run), com um jogador e um Pokémon do líder de mentira.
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
	_check(mech != null and mech.has_method("force_wave"), "mecânica de Fogo")
	if mech == null:
		arena.free()
		return
	var styles := {}
	for b in arena.blocks:
		styles[b.style] = int(styles.get(b.style, 0)) + 1
	_check(styles == {"ruin": 6, "obsidian": 4, "geyser": 4}, "peças montadas: %s" % [styles])
	var c := arena.center
	var cfg := g.arena_cfg
	var lv: Dictionary = cfg["lava"]
	var bn: Dictionary = cfg["burn"]
	var gy: Dictionary = cfg["geyser"]
	# Grade: rio e gêiser bloqueiam o corpo e deixam o tiro passar; ruína e obsidiana bloqueiam os dois; ilha e ponte são chão.
	var river := c + Vector2(-6, -1) * 32.0
	var geyser := c + Vector2(-7, -4) * 32.0
	var ruin := c + Vector2(-4, -9) * 32.0
	var spire := c + Vector2(-9, -6) * 32.0
	var isle := c + Vector2(-4.5, -3.5) * 32.0
	var bridge := c + Vector2(-9, -1) * 32.0
	_check(ArenaGrid.solid_at(river) and not ArenaGrid.shot_solid_at(river), "o rio devia bloquear o corpo e deixar o tiro passar")
	_check(ArenaGrid.solid_at(geyser) and not ArenaGrid.shot_solid_at(geyser), "o gêiser devia bloquear o corpo e deixar o tiro passar")
	_check(ArenaGrid.solid_at(ruin) and ArenaGrid.shot_solid_at(ruin) and ArenaGrid.solid_at(spire) and ArenaGrid.shot_solid_at(spire), "ruína e obsidiana bloqueiam corpo e tiro")
	_check(not ArenaGrid.solid_at(isle) and not ArenaGrid.solid_at(bridge) and not ArenaGrid.solid_at(c + Vector2(0, -320)) and not ArenaGrid.solid_at(c + Vector2(0, 320)),
		"ilha, ponte e entradas deviam ser chão")
	# Alturas: rio −1, ilha e ponte no teto, o chão colado no rio baixo.
	var cap := float(lv["cap"])
	_check(is_equal_approx(float(mech.call("height_at", isle)), cap) and is_equal_approx(float(mech.call("height_at", bridge)), cap), "ilha e ponte no teto")
	var bank := c + Vector2(-8, 0) * 32.0 # chão colado no rio do oeste
	var hb := float(mech.call("height_at", bank))
	_check(hb > 0.3 and hb < 1.6, "altura do chão na margem: %.2f" % hb)
	_check(int(mech.call("geyser_count")) == 4, "gêiseres: %d" % int(mech.call("geyser_count")))
	# Segurança em todos os alvos (também na fúria): fração seca e a maior distância andando até o seco.
	for lvl: Variant in (lv["levels"] as Array) + (lv["rage_levels"] as Array):
		var sf: Vector2 = mech.call("safety", float(lvl))
		_check(sf.x >= 0.35 and sf.x < 0.95 and sf.y <= 8.0, "nível %.1f: seco %.2f, distância %d tiles" % [float(lvl), sf.x, int(sf.y)])
	var mat := arena.floor_material()
	_check(mat.shader.resource_path.ends_with("gym_floor_fire.gdshader") and mat.get_shader_parameter("lava_map") is Texture2D
		and int(mat.get_shader_parameter("gy_n")) == 4, "chão da cratera e uniforms")
	var air := arena.get_node_or_null("FireAir") as Polygon2D
	var haze := arena.get_node_or_null("FireHaze") as Polygon2D
	_check(air != null and haze != null and (air.material as ShaderMaterial).shader.resource_path.ends_with("gym_air_fire.gdshader")
		and (haze.material as ShaderMaterial).shader.resource_path.ends_with("gym_haze_fire.gdshader") and air.z_index == 2 and haze.get_index() < air.get_index(),
		"quads do ar e do calor")
	_check(arena.get_node_or_null("FireEmbers") is GPUParticles2D and arena.get_node_or_null("FireAsh") is GPUParticles2D, "brasas e cinza em GPU")
	_mon.global_position = c + Vector2(0, -300)
	# Ciclo: o aviso não põe lava; a subida enche até o alvo; a cheia segura; a descida esvazia.
	mech.call("quiet", 60.0)
	_check(not bool(mech.call("lava_at", bank)) and not bool(mech.call("lava_at", c)), "sem lava parado")
	mech.call("force_wave", 3.4)
	_tick(mech, float(lv["warn"]) * 0.5)
	_check(str(mech.call("phase_name")) == "warn" and float(mech.call("level")) == 0.0 and not bool(mech.call("lava_at", bank)), "o aviso não devia pôr lava")
	_check(is_equal_approx(float(mat.get_shader_parameter("target")), 3.4) and float(mat.get_shader_parameter("warn_k")) > 0.3, "o aviso no shader")
	_tick(mech, float(lv["warn"]) * 0.5 + float(lv["rise"]) * 0.5)
	var mid := float(mech.call("level"))
	_check(str(mech.call("phase_name")) == "rise" and mid > 1.0 and mid < 2.6, "subida pela metade: %.2f" % mid)
	_tick(mech, float(lv["rise"]) * 0.5 + 0.1)
	_check(str(mech.call("phase_name")) == "hold" and is_equal_approx(float(mech.call("level")), 3.4) and bool(mech.call("lava_at", bank))
		and not bool(mech.call("lava_at", isle)) and not bool(mech.call("lava_at", bridge)), "cheia: lava na margem, ilha e ponte secas")
	_tick(mech, float(lv["hold"]) + float(lv["fall"]) + 0.1)
	_check(str(mech.call("phase_name")) == "calm" and float(mech.call("level")) == 0.0 and not bool(mech.call("lava_at", bank)), "a lava devia recuar")
	# Queimadura: nada antes da exposição; tiques pelo hurt_area; ao sair, a queimadura segue e para.
	mech.call("quiet", 60.0)
	mech.call("set_level", 3.4)
	_fake.global_position = bank
	_tick(mech, float(bn["expose"]) * 0.6)
	_check(int(_fake.get("areas")) == 0, "feriu antes da exposição")
	_tick(mech, float(bn["expose"]) * 0.4 + float(bn["tick"]) * 2.0 + 0.05)
	var ticks := int(_fake.get("areas"))
	_check(ticks >= 2 and ticks <= 4 and int(_fake.get("hurts")) == 0 and is_equal_approx(float(_fake.get("area_dmg")), float(ticks) * float(bn["dmg"])),
		"tiques de lava: %d (dano %.1f)" % [ticks, float(_fake.get("area_dmg"))])
	_check(bool(mech.call("burning")), "devia estar queimando")
	_fake.global_position = isle
	_tick(mech, float(bn["after"]) + 0.3)
	var after := int(_fake.get("areas")) - ticks
	_check(after >= 2 and after <= 4 and not bool(mech.call("burning")), "queimadura depois de sair: %d tiques" % after)
	_tick(mech, 2.0)
	_check(int(_fake.get("areas")) == ticks + after, "a queimadura devia parar")
	# Jogador de Fogo: metade do dano e sem queimadura ao sair.
	_fake.set("species", 4)
	_fake.set("area_dmg", 0.0)
	_fake.set("areas", 0)
	_fake.global_position = bank
	_tick(mech, float(bn["expose"]) + float(bn["tick"]) * 2.0 + 0.05)
	var ft := int(_fake.get("areas"))
	_check(ft >= 2 and is_equal_approx(float(_fake.get("area_dmg")), float(ft) * float(bn["dmg"]) * float(bn["fire_k"])), "Fogo com metade: %d tiques, %.1f" % [ft, float(_fake.get("area_dmg"))])
	_fake.global_position = isle
	_tick(mech, float(bn["after"]) + 0.3)
	_check(int(_fake.get("areas")) == ft and not bool(mech.call("burning")), "Fogo não devia ficar queimando")
	_fake.set("species", 7)
	# Quem voa passa por cima; o Pokémon do líder na lava não é tocado.
	_fake.set("hovers", true)
	_fake.set("areas", 0)
	_fake.global_position = bank
	_mon.global_position = bank + Vector2(0, 6)
	_tick(mech, 1.5)
	_check(int(_fake.get("areas")) == 0, "quem voa sentiu a lava")
	_check(int(_mon.get("calls")) == 0, "o Pokémon do líder foi tocado")
	_fake.set("hovers", false)
	_mon.global_position = c + Vector2(0, -300)
	# Gêiser: o aviso no bloco, a erupção fere de perto e esfria a lava em volta, que volta a ser lava depois.
	mech.call("quiet", 60.0)
	mech.call("set_level", 4.6)
	var gi := 0
	var gp: Vector2 = mech.call("geyser_at", gi)
	var lava_near := Vector2.INF
	for k in 24:
		var at := gp + Vector2.from_angle(float(k) * TAU / 24.0) * 56.0
		if bool(mech.call("lava_at", at)) and not ArenaGrid.blocks(at, 12.0):
			lava_near = at
			break
	_check(lava_near != Vector2.INF, "sem lava perto do gêiser %d" % gi)
	_fake.global_position = gp + Vector2(0, 30)
	var hurts0 := int(_fake.get("hurts"))
	mech.call("force_geyser", gi)
	_tick(mech, float(gy["warn"]) * 0.5)
	var blk: ArenaBlock = null
	for b in arena.blocks:
		if b.style == "geyser" and ((Vector2(b.tiles.position) + Vector2(b.tiles.size) * 0.5) * 32.0).distance_to(gp) < 1.0:
			blk = b
	_check(blk != null and blk.charge > 0.2 and float(mech.call("geyser_warning", gi)) > 0.0 and int(_fake.get("hurts")) == hurts0 and int(mech.get("eruptions")) == 0,
		"aviso do gêiser no bloco")
	_tick(mech, float(gy["warn"]) * 0.5 + 0.05)
	_check(int(mech.get("eruptions")) == 1 and int(_fake.get("hurts")) == hurts0 + 1 and float(mech.call("cooling", gi)) > 0.0 and blk != null and blk.charge == 0.0,
		"erupção: %d, acertos %d" % [int(mech.get("eruptions")), int(_fake.get("hurts")) - hurts0])
	if lava_near != Vector2.INF:
		_check(not bool(mech.call("lava_at", lava_near)), "a lava perto do gêiser devia esfriar")
		_fake.global_position = c + Vector2(0, 300) # longe: o próximo gêiser é outro
		_tick(mech, float(gy["cool_s"]) + 0.1)
		_check(bool(mech.call("lava_at", lava_near)), "a crosta devia voltar a ser lava")
	_fake.global_position = c + Vector2(0, 300)
	# Calendário em 40 s: ondas alternando os alvos e gêiseres no mais perto do jogador.
	mech.call("quiet", 0.1)
	_fake.global_position = c + Vector2(0, 300)
	var w0 := int(mech.get("waves"))
	var e0 := int(mech.get("eruptions"))
	var seen := {}
	for _i in 40 * 60:
		mech.call("_physics_process", DT)
		if str(mech.call("phase_name")) == "hold":
			seen[snappedf(float(mech.call("target")), 0.1)] = true
	_check(int(mech.get("waves")) - w0 >= 2 and seen.size() == 2 and int(mech.get("eruptions")) - e0 >= 5, "em 40 s: ondas %d, alvos %s, erupções %d"
		% [int(mech.get("waves")) - w0, seen.keys(), int(mech.get("eruptions")) - e0])
	# Fúria: alvos mais altos (a lava fecha o espaço), ciclo e gêiseres mais curtos.
	var calm0 := float(mech.call("calm_s"))
	var gy0 := float(mech.call("geyser_every"))
	mech.call("set_rage", true)
	_check(float(mech.call("calm_s")) < calm0 and float(mech.call("geyser_every")) < gy0 and Array(mech.call("levels_now")) == Array(PackedFloat32Array(lv["rage_levels"])), "fúria da cratera")
	mech.call("quiet", 0.1)
	_tick(mech, 0.2)
	_check(float(mech.call("target")) >= float((lv["rage_levels"] as Array).min()) - 0.01, "a onda da fúria devia usar os alvos da fúria: %.1f" % float(mech.call("target")))
	mech.call("stop")
	_check(float(mech.call("level")) == 0.0, "stop devia baixar a lava")
	arena.free()
	_fake.free()
	_mon.free()
	ArenaGrid.close()


func _tick(mech: Node, secs: float) -> void:
	for _i in maxi(1, int(round(secs * 60.0))):
		mech.call("_physics_process", DT)


func _panel() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Blaine") and info.contains("Tipo do líder: Fogo")
		and info.contains("Equipe: Growlithe, Ponyta, Rapidash e Arcanine (ás)") and info.contains("Dica: golpes de Água, Terra e Pedra")
		and info.contains("Arena: A lava sobe") and info.contains("Insígnia do Vulcão: +8% no dano de golpes de Fogo"), "painel de Cinnabar: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible, "Cinnabar não devia mostrar o aviso de prévia")
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(reward.contains("Insígnia do Vulcão") and reward.contains("Ataque de Chamas") and reward.contains("1400 moedas"), "recompensa no painel: %s" % reward)
	# Fatia K5g: os 8 ginásios têm luta; o aviso de prévia segue só nos locais especiais sem final próprio (Monte Lua).
	_map.call("select_site", "cerulean_cave")
	_check((_map.get("_p_note") as Label).visible and str((_map.get("_p_info") as Label).text).contains("15 min + Mewtwo"), "Caverna Cerúlea (sem final próprio até a K7) ainda com o aviso de prévia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5f_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
