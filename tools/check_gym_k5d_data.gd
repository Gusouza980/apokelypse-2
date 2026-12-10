extends SceneTree

## Ginásio de Fuchsia, K5d (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k5d_data.gd
## Confere: data/gyms.json lido para o Gym do Koga (equipe na ordem de regions.json, o ás por último e mais forte, ataques,
## o anel só da fúria do Weezing, frases, mecânica "poison" com script, layout próprio sem rocha/coluna '#' — biombos,
## barris e poças —, peça chata, shader do chão e números com o critério de justiça); a grade da arena (poça bloqueia o
## corpo e deixa o tiro passar, biombo e barril bloqueiam os dois); o tema do local (final "gym", 8:00, KOGA, chão estilo 6,
## sem árvores nem mato comum, barris/poças/estandartes/arbustos secos contados numa área, elenco Veneno/Inseto, outros
## temas intocados); bônus e nome da insígnia da Alma (×1,08 só em Veneno); primeira vitória dá insígnia, MT Tóxico e 1200
## moedas uma vez só (nas 3 dificuldades); a mecânica numa GymArena montada à parte com um jogador e um Pokémon do líder de
## mentira (gás: o barril chia antes, a nuvem nasce na frente dele, cresce e não vaga, exposição antes de ferir, fere a cada
## tique, fecha a visão e abre depois, fora nada, o Pokémon do líder não é tocado; fumaça: aviso parado, o verdadeiro e os
## clones em volta do jogador à mesma distância, clones no Combat, um golpe desfaz, andam até o jogador, somem com o tempo;
## fúria: gás maior e mais frequente, 2 barris e uma poça por leva, mais clones e mais frequentes); o painel do mapa sem o
## aviso de prévia; os 8 ginásios têm luta (K5g).

const SITE := "fuchsia_gym"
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
var calls := 0
func hurt(d: float, _src := "", _side := 0, _type := -1) -> void:
	calls += 1
	hurts += 1
	hp -= d
func poison_add(_n: int) -> void:
	calls += 1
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
	_check(g != null, "Fuchsia sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Koga" and g.badge_type == "poison" and g.badge_name == "Insígnia da Alma" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [109, 49, 89, 110] and Array(s.team) == [109, 49, 89, 110], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team[0].name == "Koffing" and g.team[1].name == "Venomoth" and g.team[2].name == "Muk" and g.team[3].name == "Weezing", "nomes da equipe")
	_check(not g.team[0].ace and not g.team[1].ace and not g.team[2].ace and g.team[3].ace, "só o último é o ás")
	var ace := g.team[3]
	var prev := 0.0
	for m in g.team:
		_check(not m.attacks.is_empty(), "%s sem ataque" % m.name)
		_check(m.hp > prev, "a vida devia subir na ordem da equipe: %s" % m.name)
		prev = m.hp
		var fans := 0
		for a in m.attacks:
			_check(a.kind in ["fan", "ring", "dash"] and a.every > 0.0 and a.dmg > 0.0 and a.range_px > 0.0, "ataque inválido de %s: %s" % [m.name, a.kind])
			_check(not a.rage_only or m.ace, "%s tem ataque só de fúria sem ser o ás" % m.name)
			if a.kind == "fan":
				fans += 1
		# Todo Pokémon do Koga tem leque: é o que os clones repetem.
		_check(fans > 0, "%s sem leque para os clones repetirem" % m.name)
	var cel := Gyms.of("celadon_gym")
	_check(g.team[0].hp > cel.team[0].hp and ace.hp > cel.team[2].hp, "vida acima da de Celadon no 1º e no ás")
	var rage_only := 0
	for a in ace.attacks:
		if a.rage_only:
			rage_only += 1
			_check(a.kind == "ring" and a.n >= 24, "anel da fúria do Weezing: %s %d" % [a.kind, a.n])
	_check(rage_only == 1, "Weezing: um ataque só na fúria")
	_check(g.team_text() == "Koffing, Venomoth, Muk e Weezing (ás)", "texto da equipe: %s" % g.team_text())
	_check(g.portrait == "res://assets/trainers/koga.png" and load(g.portrait) is Texture2D, "retrato do Koga: %s" % g.portrait)
	_check(g.quote != "" and g.title.contains("Fuchsia"), "frase e título")
	_check(g.rage_text.to_lower().contains("gás") and g.rage_text.to_lower().contains("clones"), "frase da fúria: %s" % g.rage_text)
	_check(g.arena_text.to_lower().contains("gás") and g.arena_text.to_lower().contains("clones") and g.arena_text.contains("barra de vida"), "texto da arena: %s" % g.arena_text)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for m in g.team:
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	_check(g.mechanic == "poison" and ResourceLoader.exists("res://scripts/arena_poison.gd"), "mecânica: %s" % g.mechanic)
	# Layout próprio (regra do dono): sem rocha/coluna '#', só as peças do dojo.
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var count := {}
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			_check(ch == "." or g.pieces.has(ch), "peça sem estilo no layout: '%s'" % ch)
			count[ch] = int(count.get(ch, 0)) + 1
	_check(not count.has("#"), "Fuchsia não usa a rocha/coluna '#'")
	_check(int(count.get("S", 0)) == 22 and int(count.get("K", 0)) == 8 and int(count.get("p", 0)) == 24, "peças: %s" % [count])
	var sc := g.pieces["S"] as Gyms.Piece
	var kb := g.pieces["K"] as Gyms.Piece
	var po := g.pieces["p"] as Gyms.Piece
	_check(sc.style == "screen" and sc.shots and not sc.flat, "biombo: bloqueia o tiro e tem bloco")
	_check(kb.style == "barrel" and kb.shots and not kb.flat, "barril: bloqueia o tiro e tem bloco")
	_check(po.style == "ooze" and not po.shots and po.flat, "poça: baixa e chata")
	_check(g.pass_chars() == "p", "peças baixas: %s" % g.pass_chars())
	# Nenhum estilo de peça repetido de outra arena (identidade própria).
	for other in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym"]:
		for k: String in Gyms.of(other).pieces.keys():
			_check(not ((Gyms.of(other).pieces[k] as Gyms.Piece).style in ["screen", "barrel", "ooze"]), "%s usa peça do dojo" % other)
	var cfg := g.arena_cfg
	var gc: Dictionary = cfg["gas"]
	_check(float(gc["rage_every"]) < float(gc["every"]) and float(gc["rage_r"]) > float(gc["r"]) and int(gc["rage_per"]) > 1
		and int(gc["rage_max"]) >= int(gc["max"]) and int(gc["rage_max"]) <= 10 and float(gc["r0"]) < float(gc["r"]) and float(gc["hiss"]) >= 0.6, "gás e fúria: %s" % [gc])
	var tx: Dictionary = cfg["toxic"]
	# Critério de justiça (plano): nunca fere na hora, tique espaçado, visão nunca fecha toda.
	_check(float(tx["expose"]) >= 0.2 and float(tx["tick"]) >= 0.4 and float(tx["dmg"]) > 0.0 and float(tx["vision"]) >= 100.0
		and float(tx["core"]) <= 1.0 and float(tx["blind_out"]) > 0.0, "gás no jogador: %s" % [tx])
	var sm: Dictionary = cfg["smoke"]
	_check(float(sm["rage_every"]) < float(sm["every"]) and int(sm["rage_n"]) > int(sm["n"]) and int(sm["rage_n"]) <= 4 and float(sm["warn"]) >= 0.5
		and float(sm["dmg_k"]) > 0.0 and float(sm["dmg_k"]) < 1.0 and float(sm["ring"]) > float(sm["keep"]) and float(sm["rage_life"]) >= float(sm["life"]), "fumaça: %s" % [sm])
	var floor_cfg: Dictionary = cfg["floor"]
	_check(load(str(floor_cfg["shader"])) is Shader and str(floor_cfg["shader"]).ends_with("gym_floor_poison.gdshader"), "shader do chão")
	for sh in ["res://shaders/gym_air_poison.gdshader", "res://shaders/gym_smoke_clone.gdshader"]:
		_check(load(sh) is Shader, "shader: %s" % sh)
	_check((floor_cfg["tatami"] as Array).size() == 5 and (floor_cfg["ooze"] as Array).size() == 5 and (floor_cfg["gas"] as Array).size() == 4
		and (floor_cfg["smoke"] as Array).size() == 3 and (floor_cfg["block"] as Array).size() == 8 and (floor_cfg["rim"] as Array).size() == 4, "paletas do chão")
	# Fatia K5g: os 8 ginásios de Kanto têm luta (nenhum "ainda sem luta").
	for site_id in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym"]:
		_check(Gyms.has_fight(site_id) and SiteTheme.of(site_id).own_finale(), "%s sem luta" % site_id)


func _theme() -> void:
	var t := SiteTheme.of(SITE)
	_check(t.finale == SiteTheme.FINALE_GYM and t.own_finale() and is_equal_approx(t.run_s, 480.0), "tema de Fuchsia: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Koga" and t.finale_clock() == "KOGA", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 6 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4, "chão estilo 6")
	_check(Array(t.cast_types) == ["poison", "bug"] and t.weight_of(["poison"]) > 1.0 and t.weight_of(["fire"]) == 1.0, "elenco Veneno/Inseto")
	_check(t.fog > 0.0 and t.pollen == 0 and t.spores > 0, "névoa roxa e partículas: %s %s %s" % [t.fog, t.pollen, t.spores])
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
			D.CRACK_TUFT, D.PALM, D.BUOY, D.PUDDLE, D.GENERATOR, D.POLE, D.CABLE, D.SIGN, D.PEBBLE, D.ROCK, D.LANTERN, D.AZALEA, D.BAMBOO, D.IRIS]:
		other += int(kinds.get(k, 0))
	var barrels := int(kinds.get(D.BARREL, 0))
	var oozes := int(kinds.get(D.OOZE, 0))
	var banners := int(kinds.get(D.BANNER, 0))
	var thorns := int(kinds.get(D.THORN, 0))
	_check(trees == 0 and other == 0 and barrels > 10 and oozes > 40 and banners > 5 and thorns > 60 and barrels + oozes + banners + thorns < 900,
		"Fuchsia: árvores %d, peças de outro tema %d, barris %d, poças %d, estandartes %d, arbustos %d" % [trees, other, barrels, oozes, banners, thorns])
	_check(D.BLINK_CELLS.has(D.OOZE), "a bolha da poça devia piscar no shader")
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	for id in ["", "viridian_forest", "pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym"]:
		var o := SiteTheme.of(id)
		_check(o.deco_barrel == 0.0 and o.deco_ooze == 0.0 and o.deco_banner == 0.0 and o.deco_thorn == 0.0 and o.ground_style != 6,
			"%s ganhou peças de Fuchsia" % id)
	_check(Gyms.counter_text("poison") == "Terra e Psíquico", "dica: %s" % Gyms.counter_text("poison"))


func _badge() -> void:
	var s := Regions.site(SITE)
	_check(is_equal_approx(s.badge_bonus, 0.08) and s.badge_name == "Insígnia da Alma" and s.badge_type == "poison", "insígnia nos dados")
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, SITE, "normal", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("poison"), 1.08), "Veneno com a insígnia: %s" % Regions.badge_mul("poison"))
	for other in ["fire", "rock", "water", "electric", "grass", "bug", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia da Alma não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Veneno", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save.get("coins", 0))
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia da Alma" and str(out["badge_type"]) == "poison", "vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "poison"), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "toxic" and KecleonShop.tm_count(save, "toxic") == 1 and int(out["coins"]) == 1200 and int(save["coins"]) == coins0 + 1200,
			"MT e moedas na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["tm"]) == "" and int(again["coins"]) == 0 and KecleonShop.tm_count(save, "toxic") == 1
			and int(save["coins"]) == coins0 + 1200, "2ª vitória repetiu a recompensa: %s" % again)
	var rt := Regions.reward_text(SITE)
	_check(rt.begins_with("Insígnia da Alma, MT Tóxico") and rt.contains("1200 moedas"), "recompensa: %s" % rt)
	_check(Regions.site(SITE).reward_coins > Regions.site("celadon_gym").reward_coins, "moedas acima das de Celadon")
	var tms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tms.json"))
	_check(int(tms["price"]["toxic"]) > 0 and ((tms["moves"] as Dictionary).get("toxic", []) as Array).size() > 0, "Tóxico na loja e com quem aprenda")


## A mecânica do dojo numa arena montada à parte (sem run), com um jogador e um Pokémon do líder de mentira.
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
	_check(mech != null and mech.has_method("force_gas") and arena.blocks.size() == 6 + 4, "mecânica e 10 peças: %d" % arena.blocks.size())
	if mech == null:
		arena.free()
		return
	var styles := {}
	for b in arena.blocks:
		styles[b.style] = int(styles.get(b.style, 0)) + 1
	_check(styles == {"screen": 6, "barrel": 4}, "estilos montados: %s" % [styles])
	_check(int(mech.call("barrel_count")) == 4 and int(mech.call("pool_count")) == 2, "barris e poças na mecânica")
	var c := arena.center
	# Grade: poça bloqueia o corpo e deixa o tiro passar; biombo e barril bloqueiam os dois; o meio é chão.
	var pool := c + Vector2(-6, 0) * 32.0
	var screen := c + Vector2(0, -6) * 32.0
	var barrel := c + Vector2(-5.5, -8) * 32.0
	_check(ArenaGrid.solid_at(pool) and not ArenaGrid.shot_solid_at(pool), "poça: corpo bloqueia, tiro passa")
	_check(ArenaGrid.solid_at(screen) and ArenaGrid.shot_solid_at(screen), "biombo: bloqueia corpo e tiro")
	_check(ArenaGrid.solid_at(barrel) and ArenaGrid.shot_solid_at(barrel), "barril: bloqueia corpo e tiro")
	_check(not ArenaGrid.solid_at(c) and not ArenaGrid.solid_at(c + Vector2(0, -320)) and not ArenaGrid.solid_at(c + Vector2(0, 320)), "o meio e as entradas deviam ser chão")
	var mat := arena.floor_material()
	_check(mat.shader.resource_path.ends_with("gym_floor_poison.gdshader"), "chão do dojo")
	var rows: PackedInt32Array = mat.get_shader_parameter("pool_rows")
	_check(rows.size() >= 27 and rows[12] != 0 and rows[0] == 0, "máscara das poças no shader")
	_check(int(mat.get_shader_parameter("spill_n")) == 4, "manchas dos barris no shader")
	var air := arena.get_node_or_null("GasAir") as Polygon2D
	_check(air != null and (air.material as ShaderMaterial).shader.resource_path.ends_with("gym_air_poison.gdshader") and air.z_index == 2, "quad do gás no ar")
	var cfg := g.arena_cfg
	var gc: Dictionary = cfg["gas"]
	var tx: Dictionary = cfg["toxic"]
	_mon.global_position = c + Vector2(0, -300)
	# Gás pelo calendário: o barril chia antes (brilha), depois solta uma nuvem na frente dele, que cresce e não vaga.
	mech.call("quiet", 0.5)
	_fake.global_position = c + Vector2(0, 300)
	_tick(mech, 0.5 + 0.3)
	var lit := -1
	for k in arena.blocks.size():
		if arena.blocks[k].style == "barrel" and arena.blocks[k].charge > 0.0:
			lit = k if lit == -1 else -2
	_check(lit >= 0 and int(mech.call("gas_count")) == 0, "um barril devia chiar antes do gás: %d, nuvens %d" % [lit, mech.call("gas_count")])
	_tick(mech, float(gc["hiss"]))
	_check(int(mech.call("gas_count")) == 1, "o barril devia soltar uma nuvem: %d" % mech.call("gas_count"))
	if lit >= 0 and int(mech.call("gas_count")) == 1:
		var b := arena.blocks[lit]
		var bc := Vector2(b.tiles.position) * 32.0 + Vector2(b.tiles.size) * 16.0
		var g0: Vector2 = mech.call("gas_pos", 0)
		_check(g0.distance_to(bc) < 70.0 and g0.distance_to(c) < bc.distance_to(c), "a nuvem devia nascer na frente do barril: %s" % [g0.distance_to(bc)])
		var r0 := float(mech.call("gas_radius", 0))
		_tick(mech, 2.0)
		_check((mech.call("gas_pos", 0) as Vector2) == g0, "o gás não devia vagar")
		_check(r0 < float(mech.call("gas_radius", 0)) and is_equal_approx(float(mech.call("gas_radius", 0)), float(gc["r"])), "o gás devia crescer até o raio cheio: %s → %s" % [r0, mech.call("gas_radius", 0)])
	# Exposição: no núcleo, não fere antes de `expose` s; depois fere a cada `tick` s e fecha a visão; fora, a visão abre.
	mech.call("quiet", 60.0)
	_fake.global_position = c + Vector2(100, 220)
	mech.call("force_gas", _fake.global_position)
	var expose := float(tx["expose"])
	var hp0 := float(_fake.get("hp"))
	_tick(mech, expose * 0.6)
	_check(int(_fake.get("hurts")) == 0 and float(mech.call("exposure_k")) > 0.4, "feriu antes da exposição: %s" % mech.call("exposure_k"))
	_tick(mech, expose * 0.5)
	_check(int(_fake.get("hurts")) == 1 and is_equal_approx(hp0 - float(_fake.get("hp")), float(tx["dmg"])), "1º tique do gás: %d, %s" % [_fake.get("hurts"), hp0 - float(_fake.get("hp"))])
	_tick(mech, float(tx["tick"]) * 2.0 + 0.05)
	_check(int(_fake.get("hurts")) == 3 and int(mech.get("gas_ticks")) == 3, "tiques a cada %s s: %d" % [tx["tick"], _fake.get("hurts")])
	_check(float(mech.call("blind")) >= 0.99, "a visão devia fechar no gás: %s" % mech.call("blind"))
	var eye: Vector2 = (air.material as ShaderMaterial).get_shader_parameter("eye")
	_check(eye == _fake.global_position and float((air.material as ShaderMaterial).get_shader_parameter("blind")) >= 0.99, "visão no shader")
	_fake.global_position = c + Vector2(-250, 230)
	_tick(mech, float(tx["blind_out"]) * 0.5)
	var half := float(mech.call("blind"))
	_tick(mech, float(tx["blind_out"]) * 0.6)
	_check(half > 0.2 and half < 0.8 and float(mech.call("blind")) == 0.0 and int(_fake.get("hurts")) == 3, "fora do gás a visão abre e não fere: %s %s" % [half, mech.call("blind")])
	# Imunidade: o Pokémon do líder no núcleo do gás não é tocado.
	mech.call("quiet", 60.0)
	_mon.global_position = c + Vector2(0, 200)
	mech.call("force_gas", _mon.global_position)
	_tick(mech, 3.0)
	_check(int(_mon.get("calls")) == 0, "o Pokémon do líder foi tocado: %d" % int(_mon.get("calls")))
	# Gás em 40 s: as levas seguem e a nuvem fica onde nasceu (dentro do disco).
	mech.call("quiet", 0.5)
	_fake.global_position = c + Vector2(0, 330)
	_tick(mech, 40.0)
	var inside := true
	for i in int(mech.call("gas_count")):
		inside = inside and (mech.call("gas_pos", i) as Vector2).distance_to(c) < arena.radius
	_check(int(mech.get("vents")) >= 8 and inside, "gás em 40 s: %d levas, dentro do disco %s" % [mech.get("vents"), inside])
	# Fumaça: aviso parado, depois o verdadeiro e os clones em volta do jogador, à mesma distância.
	var sm: Dictionary = cfg["smoke"]
	mech.call("quiet", 60.0)
	_fake.global_position = c + Vector2(0, 60)
	_mon.global_position = c + Vector2(0, -280)
	var bombs0 := int(mech.get("bombs"))
	var pops0 := int(mech.get("clone_pops"))
	mech.call("force_bomb")
	_tick(mech, 0.1)
	_check(int(mech.call("smoke_phase")) == 1 and float(_mon.get("hold_t")) > 0.0 and int(mech.get("bombs")) == bombs0, "aviso da bomba: o Pokémon devia parar")
	_tick(mech, float(sm["warn"]))
	_check(int(mech.get("bombs")) == bombs0 + 1 and int(mech.call("clone_count")) == int(sm["n"]), "bomba: %d, clones %d" % [mech.get("bombs"), mech.call("clone_count")])
	var pts: Array[Vector2] = [_mon.global_position]
	for k in 4:
		var cl: Node2D = mech.call("clone_node", k)
		if cl != null:
			pts.append(cl.global_position)
			_check(int(root.get_node("Combat").call("ref_of", cl)) != -1 and cl.visible, "clone fora do Combat")
	var ring := float(sm["ring"])
	for p in pts:
		var dd := p.distance_to(_fake.global_position)
		_check(dd > ring * 0.5 and dd < ring * 1.4, "o verdadeiro e os clones deviam ficar em volta do jogador: %.0f" % dd)
		_check(not ArenaGrid.blocks(p, 10.0), "clone/verdadeiro dentro de peça")
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			_check(pts[i].distance_to(pts[j]) > 100.0, "clones encavalados")
	# Um golpe desfaz o clone (sai do Combat); os outros andam até o jogador.
	var c0: Node2D = mech.call("clone_node", 0)
	var c1: Node2D = mech.call("clone_node", 1)
	if c0 != null and c1 != null:
		c0.call("hurt", 5.0, "check")
		_check(int(mech.call("clone_count")) == int(sm["n"]) - 1 and int(mech.get("clone_pops")) == pops0 + 1 and int(root.get_node("Combat").call("ref_of", c0)) == -1, "golpe devia desfazer o clone")
		var d0 := c1.global_position.distance_to(_fake.global_position)
		_tick(mech, 1.0)
		_check(c1.global_position.distance_to(_fake.global_position) < d0 - 20.0, "o clone devia andar até o jogador")
		_tick(mech, float(sm["life"]))
		_check(int(mech.call("clone_count")) == 0 and int(mech.get("clone_fades")) >= 1 and not c1.visible, "os clones deviam sumir com o tempo")
	# Fúria: gás maior e mais frequente, 2 barris e uma poça por leva, mais clones, mais frequentes, que duram mais.
	var e0 := float(mech.call("gas_every"))
	var r_0 := float(mech.call("gas_full_radius"))
	var s0 := float(mech.call("smoke_every"))
	var n0 := int(mech.call("clones_per_bomb"))
	var l0 := float(mech.call("clone_life"))
	mech.call("set_rage", true)
	_check(float(mech.call("gas_every")) < e0 and float(mech.call("gas_full_radius")) > r_0 and int(mech.call("gas_per_wave")) == int(gc["rage_per"])
		and float(mech.call("smoke_every")) < s0 and int(mech.call("clones_per_bomb")) > n0 and float(mech.call("clone_life")) > l0, "fúria do dojo")
	mech.call("quiet", 0.1)
	mech.set("_sm_left", 60.0)
	_tick(mech, 0.2 + float(gc["hiss"]))
	_check(int(mech.call("gas_count")) == int(gc["rage_per"]) + 1 and int(mech.get("pool_vents")) == 1, "leva da fúria: %d nuvens, poças %d" % [mech.call("gas_count"), mech.get("pool_vents")])
	mech.call("quiet", 60.0)
	mech.call("force_bomb")
	_tick(mech, float(sm["warn"]) + 0.1)
	_check(int(mech.call("clone_count")) == int(sm["rage_n"]), "clones da fúria: %d" % mech.call("clone_count"))
	mech.call("stop")
	_check(int(mech.call("clone_count")) == 0, "stop devia desligar os clones")
	arena.free()
	_fake.free()
	_mon.free()
	ArenaGrid.close()


func _tick(mech: Node, secs: float) -> void:
	for _i in int(secs * 60.0):
		_mon.set("hold_t", maxf(0.0, float(_mon.get("hold_t")) - DT))
		mech.call("_physics_process", DT)


func _panel() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Koga") and info.contains("Tipo do líder: Veneno")
		and info.contains("Equipe: Koffing, Venomoth, Muk e Weezing (ás)") and info.contains("Dica: golpes de Terra e Psíquico")
		and info.contains("Arena: Barris de veneno") and info.contains("Insígnia da Alma: +8% no dano de golpes de Veneno"), "painel de Fuchsia: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible, "Fuchsia não devia mostrar o aviso de prévia")
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(reward.contains("Insígnia da Alma") and reward.contains("Tóxico") and reward.contains("1200 moedas"), "recompensa no painel: %s" % reward)
	# Fatia K5g: os 8 ginásios têm luta; o aviso de prévia segue só nos locais especiais sem final próprio (Monte Lua).
	_map.call("select_site", "cerulean_cave")
	_check((_map.get("_p_note") as Label).visible and str((_map.get("_p_info") as Label).text).contains("15 min + Mewtwo"), "Caverna Cerúlea (sem final próprio até a K7) ainda com o aviso de prévia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5d_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
