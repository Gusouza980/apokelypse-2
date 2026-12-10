extends SceneTree

## Ginásio de Saffron, K5e (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k5e_data.gd
## Confere: data/gyms.json lido para o Gym da Sabrina (equipe na ordem de regions.json, o ás por último e mais forte, ataques,
## o anel só da fúria do Alakazam, frases, mecânica "psychic" com script, layout próprio sem rocha/coluna '#' — estantes,
## cristais e estátuas da colher —, nenhum estilo de peça de outra arena, shader do chão e números com o critério de
## justiça); a grade da arena (as três peças bloqueiam corpo e tiro; portais e objetos em chão livre); o tema do local
## (final "gym", 8:00, SABRINA, chão estilo 7, sem árvores nem mato comum, postes/hidrantes/bancos/cones contados numa área,
## elenco Psíquico/Lutador, outros temas intocados, dica "Inseto, Fantasma e Sombrio"); bônus e nome da insígnia do Pântano
## (×1,08 só em Psíquico); primeira vitória dá insígnia, MT Psíquico e 1300 moedas uma vez só (nas 3 dificuldades); a
## mecânica numa GymArena montada à parte com um jogador e um Pokémon da líder de mentira (portais: pares nas diagonais, o
## jogador passa e sai na direção em que andava, a proteção depois, o tiro passa e sai com a mesma velocidade, a troca de
## pares fecha os portais antes e muda os pares; salto: o Pokémon para, o portal mais perto do jogador a pelo menos `min` px
## acende e ele aparece nele; telecinese: o objeto sobe antes de voar, a linha segue o jogador e trava, voa reto, fere e
## dá o tranco, quebra no obstáculo e volta ao lugar, não pega objeto colado no jogador, o Pokémon da líder não é tocado;
## fúria: trocas, saltos e objetos mais frequentes, dois objetos por leva e mais rápidos); o painel do mapa sem o aviso de
## prévia; os 8 ginásios têm luta (K5g).

const SITE := "saffron_gym"
const DT := 1.0 / 60.0
const FAKE := """extends Node2D
var down := false
var hp := 1000.0
var max_hp := 1000.0
var speed := 60.0
var radius := 24.0
var hold_t := 0.0
var velocity := Vector2.ZERO
var hurts := 0
var dazes := 0
var calls := 0
func hurt(d: float, _src := "", _side := 0, _type := -1) -> void:
	calls += 1
	hurts += 1
	hp -= d
func daze(_s: float) -> void:
	calls += 1
	dazes += 1
"""

var _fail := ""
var _step := 0
var _map: Control
var _fake: Node2D
var _mon: Node2D
var _horde: Node2D


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		# O lote de tiros (HordeSystem parado) já existe quando o Combat procura a horda pela primeira vez.
		_horde = _shots_host()
		return false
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
	_check(g != null, "Saffron sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Sabrina" and g.badge_type == "psychic" and g.badge_name == "Insígnia do Pântano" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [64, 122, 49, 65] and Array(s.team) == [64, 122, 49, 65], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team[0].name == "Kadabra" and g.team[1].name == "Mr. Mime" and g.team[2].name == "Venomoth" and g.team[3].name == "Alakazam",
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
	var fuc := Gyms.of("fuchsia_gym")
	_check(g.team[0].hp > fuc.team[0].hp and ace.hp > fuc.team[3].hp, "vida acima da de Fuchsia no 1º e no ás")
	var rage_only := 0
	for a in ace.attacks:
		if a.rage_only:
			rage_only += 1
			_check(a.kind == "ring" and a.n >= 26, "anel da fúria do Alakazam: %s %d" % [a.kind, a.n])
	_check(rage_only == 1, "Alakazam: um ataque só na fúria")
	_check(g.team_text() == "Kadabra, Mr. Mime, Venomoth e Alakazam (ás)", "texto da equipe: %s" % g.team_text())
	_check(g.portrait == "res://assets/trainers/sabrina.png" and load(g.portrait) is Texture2D, "retrato da Sabrina: %s" % g.portrait)
	_check(g.quote != "" and g.title.contains("Saffron"), "frase e título")
	_check(g.rage_text.to_lower().contains("portais") and g.rage_text.to_lower().contains("objetos"), "frase da fúria: %s" % g.rage_text)
	_check(g.arena_text.to_lower().contains("portais") and g.arena_text.contains("linha rosa") and g.arena_text.length() <= 150, "texto da arena: %s" % g.arena_text)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for m in g.team:
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	_check(g.mechanic == "psychic" and ResourceLoader.exists("res://scripts/arena_psychic.gd"), "mecânica: %s" % g.mechanic)
	# Layout próprio (regra do dono): sem rocha/coluna '#', só as peças do salão.
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var count := {}
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			_check(ch == "." or g.pieces.has(ch), "peça sem estilo no layout: '%s'" % ch)
			count[ch] = int(count.get(ch, 0)) + 1
	_check(not count.has("#"), "Saffron não usa a rocha/coluna '#'")
	_check(int(count.get("E", 0)) == 12 and int(count.get("Q", 0)) == 4 and int(count.get("U", 0)) == 8, "peças: %s" % [count])
	var styles := {"E": "shelf", "Q": "crystal", "U": "spoon"}
	for k: String in styles.keys():
		var pc := g.pieces[k] as Gyms.Piece
		_check(pc.style == styles[k] and pc.shots and not pc.flat, "%s: bloqueia o tiro e tem bloco" % styles[k])
	_check(g.pass_chars() == "", "peças baixas: %s" % g.pass_chars())
	# Nenhum estilo de peça repetido de outra arena (identidade própria).
	for other in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym"]:
		for k: String in Gyms.of(other).pieces.keys():
			_check(not ((Gyms.of(other).pieces[k] as Gyms.Piece).style in ["shelf", "crystal", "spoon"]), "%s usa peça do salão" % other)
		for k: String in g.pieces.keys():
			var st := (g.pieces[k] as Gyms.Piece).style
			for ok: String in Gyms.of(other).pieces.keys():
				_check((Gyms.of(other).pieces[ok] as Gyms.Piece).style != st, "Saffron repete a peça %s de %s" % [st, other])
	var cfg := g.arena_cfg
	var pc: Dictionary = cfg["portals"]
	# Critério de justiça (plano): troca avisada, proteção depois de passar, o miolo menor que o portal.
	_check((pc["at"] as Array).size() == 4 and float(pc["rage_shift"]) < float(pc["shift"]) and float(pc["warn"]) >= 1.0
		and float(pc["grace"]) >= 0.5 and float(pc["core"]) < 1.0 and float(pc["exit"]) > 0.0, "portais: %s" % [pc])
	var bl: Dictionary = cfg["blink"]
	_check(float(bl["rage_every"]) < float(bl["every"]) and float(bl["warn"]) >= 0.6 and float(bl["min"]) >= 120.0, "salto: %s" % [bl])
	var tk: Dictionary = cfg["telekinesis"]
	_check(float(tk["rage_every"]) < float(tk["every"]) and int(tk["rage_n"]) > int(tk["n"]) and float(tk["lift"]) >= 0.8
		and float(tk["lock"]) > 0.0 and float(tk["lock"]) < float(tk["rage_lift"]) and float(tk["rage_speed"]) > float(tk["speed"])
		and float(tk["min"]) >= 80.0 and float(tk["daze"]) <= 0.5 and float(tk["dmg"]) > 0.0, "telecinese: %s" % [tk])
	var kinds := {}
	for od: Dictionary in cfg["objects"]:
		kinds[str(od["kind"])] = true
	_check((cfg["objects"] as Array).size() == 12 and kinds.size() == 4, "objetos: %d, tipos %s" % [(cfg["objects"] as Array).size(), kinds.keys()])
	var floor_cfg: Dictionary = cfg["floor"]
	_check(load(str(floor_cfg["shader"])) is Shader and str(floor_cfg["shader"]).ends_with("gym_floor_psychic.gdshader"), "shader do chão")
	_check(load("res://shaders/gym_air_psychic.gdshader") is Shader, "shader do ar")
	_check((floor_cfg["stone"] as Array).size() == 5 and (floor_cfg["rim"] as Array).size() == 4 and (floor_cfg["portal"] as Array).size() == 3
		and (floor_cfg["block"] as Array).size() == 11, "paletas do chão")
	# Fatia K5g: os 8 ginásios de Kanto têm luta (nenhum "ainda sem luta").
	for site_id in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym"]:
		_check(Gyms.has_fight(site_id) and SiteTheme.of(site_id).own_finale(), "%s sem luta" % site_id)


func _theme() -> void:
	var t := SiteTheme.of(SITE)
	_check(t.finale == SiteTheme.FINALE_GYM and t.own_finale() and is_equal_approx(t.run_s, 480.0), "tema de Saffron: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Sabrina" and t.finale_clock() == "SABRINA", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 7 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4, "chão estilo 7")
	_check(Array(t.cast_types) == ["psychic", "fighting"] and t.weight_of(["psychic"]) > 1.0 and t.weight_of(["fighting"]) > 1.0 and t.weight_of(["fire"]) == 1.0, "elenco Psíquico/Lutador")
	_check(t.fog > 0.0 and t.pollen == 0 and t.spores > 0 and t.shafts == 0.0, "névoa rosada e partículas: %s %s %s" % [t.fog, t.pollen, t.spores])
	_check(not t.sound_layers.is_empty(), "som do local")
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
			D.BARREL, D.OOZE, D.BANNER, D.THORN]:
		other += int(kinds.get(k, 0))
	var lamps := int(kinds.get(D.LAMPPOST, 0))
	var hydrants := int(kinds.get(D.HYDRANT, 0))
	var benches := int(kinds.get(D.BENCH, 0))
	var cones := int(kinds.get(D.CONE, 0))
	_check(trees == 0 and other == 0 and lamps > 10 and hydrants > 4 and benches > 4 and cones > 10 and lamps + hydrants + benches + cones < 900,
		"Saffron: árvores %d, peças de outro tema %d, postes %d, hidrantes %d, bancos %d, cones %d" % [trees, other, lamps, hydrants, benches, cones])
	_check(D.CELLS <= 64 and not D.BLINK_CELLS.has(D.LAMPPOST), "atlas do mato e a lanterna fora do blink_mask")
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	for id in ["", "viridian_forest", "pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym"]:
		var o := SiteTheme.of(id)
		_check(o.deco_lamppost == 0.0 and o.deco_hydrant == 0.0 and o.deco_bench == 0.0 and o.deco_cone == 0.0 and o.ground_style != 7,
			"%s ganhou peças de Saffron" % id)
	_check(Gyms.counter_text("psychic") == "Inseto, Fantasma e Sombrio", "dica: %s" % Gyms.counter_text("psychic"))


func _badge() -> void:
	var s := Regions.site(SITE)
	_check(is_equal_approx(s.badge_bonus, 0.08) and s.badge_name == "Insígnia do Pântano" and s.badge_type == "psychic", "insígnia nos dados")
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, SITE, "normal", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("psychic"), 1.08), "Psíquico com a insígnia: %s" % Regions.badge_mul("psychic"))
	for other in ["fire", "poison", "water", "electric", "grass", "fighting", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia do Pântano não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Psíquico", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save.get("coins", 0))
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia do Pântano" and str(out["badge_type"]) == "psychic", "vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "psychic"), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "psychic" and KecleonShop.tm_count(save, "psychic") == 1 and int(out["coins"]) == 1300 and int(save["coins"]) == coins0 + 1300,
			"MT e moedas na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["tm"]) == "" and int(again["coins"]) == 0 and KecleonShop.tm_count(save, "psychic") == 1
			and int(save["coins"]) == coins0 + 1300, "2ª vitória repetiu a recompensa: %s" % again)
	var rt := Regions.reward_text(SITE)
	_check(rt.begins_with("Insígnia do Pântano, MT Psíquico") and rt.contains("1300 moedas"), "recompensa: %s" % rt)
	_check(Regions.site(SITE).reward_coins > Regions.site("fuchsia_gym").reward_coins, "moedas acima das de Fuchsia")
	var tms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tms.json"))
	_check(int(tms["price"]["psychic"]) > 0 and ((tms["moves"] as Dictionary).get("psychic", []) as Array).size() > 0, "Psíquico na loja e com quem aprenda")


## A mecânica do salão numa arena montada à parte (sem run), com um jogador e um Pokémon da líder de mentira.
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
	_check(mech != null and mech.has_method("force_lift") and arena.blocks.size() == 4 + 4 + 2, "mecânica e 10 peças: %d" % arena.blocks.size())
	if mech == null:
		arena.free()
		return
	var styles := {}
	for b in arena.blocks:
		styles[b.style] = int(styles.get(b.style, 0)) + 1
	_check(styles == {"shelf": 4, "crystal": 4, "spoon": 2}, "estilos montados: %s" % [styles])
	var c := arena.center
	var cfg := g.arena_cfg
	var pc: Dictionary = cfg["portals"]
	var tk: Dictionary = cfg["telekinesis"]
	var bl: Dictionary = cfg["blink"]
	# Grade: as três peças bloqueiam corpo e tiro; o meio, as entradas, os portais e os objetos em chão livre.
	for at: Vector2 in [c + Vector2(-6, -8) * 32.0, c + Vector2(4, 4) * 32.0, c + Vector2(-9.5, -0.5) * 32.0]:
		_check(ArenaGrid.solid_at(at) and ArenaGrid.shot_solid_at(at), "peça devia bloquear corpo e tiro em %s" % [(at - c) / 32.0])
	_check(not ArenaGrid.solid_at(c) and not ArenaGrid.solid_at(c + Vector2(0, -320)) and not ArenaGrid.solid_at(c + Vector2(0, 320)), "o meio e as entradas deviam ser chão")
	var n := int(mech.call("portal_count"))
	_check(n == 4, "portais: %d" % n)
	for i in n:
		_check(not ArenaGrid.blocks(mech.call("portal_at", i), 30.0), "portal %d em cima de peça" % i)
	for k in int(mech.call("object_count")):
		_check(not ArenaGrid.solid_at(mech.call("object_rest", k)) and ArenaGrid.inside(mech.call("object_rest", k)), "objeto %d fora do chão livre" % k)
	# Pares iniciais nas diagonais (NO↔SE, NE↔SO), cada par com a sua cor.
	_check(int(mech.call("partner_of", 0)) == 3 and int(mech.call("partner_of", 1)) == 2 and int(mech.call("color_of", 0)) == int(mech.call("color_of", 3))
		and int(mech.call("color_of", 0)) != int(mech.call("color_of", 1)), "pares iniciais: %d %d" % [mech.call("partner_of", 0), mech.call("partner_of", 1)])
	var mat := arena.floor_material()
	_check(mat.shader.resource_path.ends_with("gym_floor_psychic.gdshader") and int(mat.get_shader_parameter("portal_n")) == 4 and int(mat.get_shader_parameter("rest_n")) == 12, "chão do salão e uniforms")
	var air := arena.get_node_or_null("PsychicAir") as Polygon2D
	_check(air != null and (air.material as ShaderMaterial).shader.resource_path.ends_with("gym_air_psychic.gdshader") and air.z_index == 2, "quad do ar")
	_mon.global_position = c + Vector2(0, -300)
	# Portal com o jogador: entra no NO andando para a direita e sai do SE, à direita dele.
	mech.call("quiet", 60.0)
	var p0: Vector2 = mech.call("portal_at", 0)
	var p3: Vector2 = mech.call("portal_at", 3)
	_fake.set("velocity", Vector2(200, 0))
	_fake.global_position = p0 + Vector2(-4, 0)
	_tick(mech, DT * 2.0)
	var out := _fake.global_position
	_check(int(mech.get("warps")) == 1 and out.distance_to(p3) < 30.0 + float(pc["exit"]) + 4.0 and out.x > p3.x + 25.0, "o jogador devia sair pelo par, à frente: %s" % [out - p3])
	# Proteção: de volta no portal logo depois, não passa; depois da proteção, passa de novo.
	_fake.global_position = p3
	_tick(mech, float(pc["grace"]) * 0.5)
	_check(int(mech.get("warps")) == 1, "passou de novo durante a proteção")
	_fake.global_position = p3 + Vector2(2, 0)
	_tick(mech, float(pc["grace"]) * 0.6)
	_check(int(mech.get("warps")) == 2 and _fake.global_position.distance_to(p0) < 60.0, "devia voltar pelo par depois da proteção")
	_fake.set("velocity", Vector2.ZERO)
	_fake.global_position = c + Vector2(0, 300)
	# Tiro: um tiro que entra no portal NE sai do SO com a mesma velocidade.
	var shots: Node2D = _horde.get("shots")
	var p1: Vector2 = mech.call("portal_at", 1)
	var p2: Vector2 = mech.call("portal_at", 2)
	shots.call("clear")
	shots.call("add", p1 + Vector2(0, -40), Vector2.DOWN, 5.0, Color.WHITE, 0)
	var v0: Vector2 = (shots.get("vel") as PackedVector2Array)[0]
	var crossed := false
	for _i in 40:
		shots.call("_physics_process", DT)
		mech.call("_physics_process", DT)
		if int(shots.get("count")) > 0 and (shots.get("pos") as PackedVector2Array)[0].distance_to(p2) < 40.0:
			crossed = true
			break
	_check(crossed and int(mech.get("shots_warped")) == 1 and (shots.get("vel") as PackedVector2Array)[0] == v0, "o tiro devia sair pelo par com a mesma velocidade: %d" % int(mech.get("shots_warped")))
	shots.call("clear")
	# Troca de pares: os portais fecham no aviso (o jogador não passa) e reabrem com outro par.
	mech.call("quiet", 60.0)
	var before := int(mech.call("partner_of", 0))
	mech.call("force_shift")
	_tick(mech, DT * 2.0)
	_check(not bool(mech.call("portals_open")), "os portais deviam fechar no aviso da troca")
	_fake.global_position = p0
	_tick(mech, 0.1)
	_check(int(mech.get("warps")) == 2, "o jogador passou com o portal fechado")
	_fake.global_position = c + Vector2(0, 300)
	_tick(mech, float(pc["warn"]))
	_check(bool(mech.call("portals_open")) and int(mech.get("shifts")) == 1 and int(mech.call("partner_of", 0)) != before
		and int(mech.call("color_of", 0)) == int(mech.call("color_of", int(mech.call("partner_of", 0)))), "troca de pares: %d → %d" % [before, mech.call("partner_of", 0)])
	# Salto: o Pokémon para, o portal mais perto do jogador (a mais de `min` px) acende e ele aparece nele.
	mech.call("quiet", 60.0)
	_fake.global_position = p1 + Vector2(-60, 160)
	_mon.global_position = c + Vector2(0, -300)
	mech.call("force_blink")
	_tick(mech, 0.05)
	var target := int(mech.call("blink_target"))
	_check(target >= 0 and float(_mon.get("hold_t")) > 0.0 and (mech.call("portal_at", target) as Vector2).distance_to(_fake.global_position) >= float(bl["min"]),
		"aviso do salto: alvo %d" % target)
	var near := -1
	var near_d := INF
	for i in n:
		var dd := (mech.call("portal_at", i) as Vector2).distance_to(_fake.global_position)
		if dd >= float(bl["min"]) and dd < near_d:
			near_d = dd
			near = i
	_check(target == near, "o salto devia ir ao portal válido mais perto do jogador: %d (esperado %d)" % [target, near])
	_tick(mech, float(bl["warn"]))
	_check(int(mech.get("blinks")) == 1 and target >= 0 and _mon.global_position.distance_to(mech.call("portal_at", target)) < 40.0, "o Pokémon devia aparecer no portal")
	# Telecinese: levanta antes de voar, a linha segue o jogador e trava, voa reto e fere com o tranco.
	mech.call("quiet", 60.0)
	_mon.global_position = c + Vector2(0, -300)
	var k0 := 4 # cadeira do noroeste
	var rest: Vector2 = mech.call("object_rest", k0)
	_fake.global_position = c + Vector2(-120, 0)
	mech.call("force_lift", k0)
	_tick(mech, DT * 2.0)
	_check(int(mech.call("object_state", k0)) == 1 and int(_fake.get("hurts")) == 0, "o objeto devia levantar antes de voar")
	_fake.global_position = c + Vector2(-140, 60)
	_tick(mech, 0.3)
	var e1: Vector2 = mech.call("object_lane_end", k0)
	var dir1 := (e1 - rest).normalized()
	_check(dir1.dot((_fake.global_position - rest).normalized()) > 0.99, "a linha devia seguir o jogador")
	var lift := float(tk["lift"])
	_tick(mech, lift - 0.3 - float(tk["lock"]) * 0.5)
	var e2: Vector2 = mech.call("object_lane_end", k0)
	var hurts0 := int(_fake.get("hurts"))
	_fake.global_position += Vector2(0, 90) # tarde demais para mudar a linha (travada)
	_tick(mech, DT * 3.0)
	_check((mech.call("object_lane_end", k0) as Vector2) == e2 and int(_fake.get("hurts")) == hurts0, "a linha devia travar antes do voo")
	_fake.global_position -= Vector2(0, 90) # volta para a linha: o objeto acerta
	_tick(mech, float(tk["lock"]) + 0.6)
	_check(int(mech.get("throws")) == 1 and int(mech.get("object_hits")) == 1 and int(_fake.get("hurts")) == hurts0 + 1 and int(_fake.get("dazes")) == 1
		and int(mech.call("object_state", k0)) == 3, "o objeto devia acertar, ferir e dar o tranco: lançados %d, acertos %d" % [mech.get("throws"), mech.get("object_hits")])
	_check(int(_mon.get("calls")) == 0, "o Pokémon da líder foi tocado")
	# Quebra e volta ao lugar depois de `back` s.
	_tick(mech, float(tk["back"]) + 0.1)
	_check(int(mech.call("object_state", k0)) == 0 and (mech.call("object_pos", k0) as Vector2) == rest, "o objeto devia voltar ao lugar")
	# Sem jogador na linha: voa até a peça/anel e quebra.
	mech.call("quiet", 60.0)
	_fake.global_position = c + Vector2(-100, 30)
	mech.call("force_lift", k0)
	_tick(mech, lift - float(tk["lock"]) - 0.05)
	_fake.global_position = c + Vector2(200, 300)
	_tick(mech, 3.0)
	_check(int(mech.get("crashes")) == 2 and int(mech.get("object_hits")) == 1, "sem ninguém na linha, o objeto devia quebrar na ponta")
	# Calendário: não pega objeto colado no jogador; levas seguem em 30 s.
	mech.call("quiet", 0.2)
	var books: Vector2 = mech.call("object_rest", 0)
	_fake.global_position = books + Vector2(0, 10)
	var lifts0 := int(mech.get("lifts"))
	_tick(mech, 0.3)
	_check(int(mech.get("lifts")) == lifts0 + 1 and int(mech.call("object_state", 0)) == 0, "a leva não devia pegar o objeto colado no jogador")
	mech.call("quiet", 0.2)
	_fake.global_position = c + Vector2(0, 200)
	_tick(mech, 30.0)
	_check(int(mech.get("lifts")) >= 7 and int(mech.get("blinks")) >= 3 and int(mech.get("shifts")) >= 3, "em 30 s: levantados %d, saltos %d, trocas %d"
		% [mech.get("lifts"), mech.get("blinks"), mech.get("shifts")])
	# Fúria: trocas, saltos e levas mais frequentes, dois objetos por leva, mais rápidos.
	var s0 := float(mech.call("shift_every"))
	var b0 := float(mech.call("blink_every"))
	var t0 := float(mech.call("tk_every"))
	var v_0 := float(mech.call("throw_speed"))
	mech.call("set_rage", true)
	_check(float(mech.call("shift_every")) < s0 and float(mech.call("blink_every")) < b0 and float(mech.call("tk_every")) < t0
		and int(mech.call("throws_per_wave")) == int(tk["rage_n"]) and float(mech.call("throw_speed")) > v_0, "fúria do salão")
	mech.call("quiet", 0.1)
	var l1 := int(mech.get("lifts"))
	_tick(mech, 0.2)
	_check(int(mech.get("lifts")) == l1 + int(tk["rage_n"]), "leva da fúria: %d objetos" % (int(mech.get("lifts")) - l1))
	mech.call("stop")
	var flying := 0
	for k in int(mech.call("object_count")):
		if int(mech.call("object_state", k)) in [1, 2]:
			flying += 1
	_check(flying == 0, "stop devia derrubar os objetos no ar")
	arena.free()
	_fake.free()
	_mon.free()
	_horde.free()
	ArenaGrid.close()


## Um HordeSystem mínimo com o lote de tiros, registrado no Combat (o portal desvia os tiros do lote).
func _shots_host() -> Node2D:
	var h := (load("res://scripts/horde_system.gd") as GDScript).new() as Node2D
	h.set("render", false)
	h.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(h)
	return h


func _tick(mech: Node, secs: float) -> void:
	for _i in maxi(1, int(round(secs * 60.0))):
		_mon.set("hold_t", maxf(0.0, float(_mon.get("hold_t")) - DT))
		mech.call("_physics_process", DT)


func _panel() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Sabrina") and info.contains("Tipo do líder: Psíquico")
		and info.contains("Equipe: Kadabra, Mr. Mime, Venomoth e Alakazam (ás)") and info.contains("Dica: golpes de Inseto, Fantasma e Sombrio")
		and info.contains("Arena: Portais da mesma cor") and info.contains("Insígnia do Pântano: +8% no dano de golpes de Psíquico"), "painel de Saffron: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible, "Saffron não devia mostrar o aviso de prévia")
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(reward.contains("Insígnia do Pântano") and reward.contains("Psíquico") and reward.contains("1300 moedas"), "recompensa no painel: %s" % reward)
	# Fatia K5g: os 8 ginásios têm luta; o aviso de prévia segue só nos locais especiais sem final próprio (Monte Lua).
	_map.call("select_site", "cerulean_cave")
	_check((_map.get("_p_note") as Label).visible and str((_map.get("_p_info") as Label).text).contains("15 min + Mewtwo"), "Caverna Cerúlea (sem final próprio até a K7) ainda com o aviso de prévia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5e_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
