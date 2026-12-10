extends SceneTree

## Ginásio de Viridian, K5g (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k5g_data.gd
## Confere: data/gyms.json lido para o Gym do Giovanni (equipe de 5 na ordem de regions.json, o ás por último e mais forte,
## vida acima da de Cinnabar, o anel só da fúria do Rhydon, cartão de líder final, frases, mecânica "ground" com script,
## layout próprio sem '#' — 6 zonas de terra solta (`dynamic`), tapete, buracos, escavadeiras, cofres, caixotes e andaimes —,
## nenhum estilo de peça de outra arena, shaders do chão e do ar e números com o critério de justiça); os 8 ginásios de Kanto
## com luta; a grade (zona parada é chão; caixote, cofre e escavadeira bloqueiam corpo e tiro; andaime só o corpo; tapete e
## buraco são chão); o tema do local (final "gym", 8:00, GIOVANNI, chão estilo 9, sem árvores nem mato comum, montes de terra,
## canos, cavaletes e caixotes contados numa área, elenco Terra/Pedra/Veneno, outros temas intocados, dica "Água, Planta e
## Gelo"); a insígnia da Terra (×1,08 só em Terra); a primeira vitória dá insígnia, MT Tremor e 1500 moedas uma vez só (nas 3
## dificuldades); a trava (6 insígnias não abrem, 7 abrem) e o marco de 8 (a 8ª insígnia libera o Campeão e a vaga); a mecânica
## numa GymArena montada à parte com um jogador e um Pokémon do líder de mentira (zonas e buracos; nenhuma combinação de até 3
## zonas prende o jogador e as ondas da fúria abrem pouco chão; aviso sem fosso, desabamento com queda, dano, tontura e o
## jogador cuspido para fora, quem voa não cai, quem está fora não sente, o tiro passa pelo fosso, enchimento e o chão de
## volta; calendário em 60 s na ordem das ondas; fúria com duas zonas opostas; o Dugtrio cava, some (sem alvo), o buraco avisa
## longe do jogador e ele sai lá ferindo quem está perto; outro Pokémon não cava; `stop` fecha tudo); o painel do mapa sem o
## aviso de prévia, com a trava e a recompensa; o Monte Lua segue com o aviso.

const SITE := "viridian_gym"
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
var dex := 51
var hovers := false
var hurts := 0
var dazes := 0
var calls := 0
func hurt(d: float, _src := "", _side := 0, _type := -1) -> void:
	calls += 1
	hurts += 1
	hp -= d
func hurt_area(d: float, _src := "") -> void:
	calls += 1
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


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 2:
		_gym_data()
		_theme()
		_badge()
		_record()
		_lock_and_champion()
		_mechanic()
		root.get_node("SaveGame").call("use_memory_defaults")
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
	_check(g != null, "Viridian sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Giovanni" and g.badge_type == "ground" and g.badge_name == "Insígnia da Terra" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [111, 51, 31, 34, 112] and Array(s.team) == [111, 51, 31, 34, 112], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team_text() == "Rhyhorn, Dugtrio, Nidoqueen, Nidoking e Rhydon (ás)", "texto da equipe: %s" % g.team_text())
	for i in g.team.size():
		_check(g.team[i].ace == (i == 4), "só o último é o ás")
	var prev := 0.0
	for m in g.team:
		_check(not m.attacks.is_empty(), "%s sem ataque" % m.name)
		_check(m.hp > prev, "a vida devia subir na ordem da equipe: %s" % m.name)
		prev = m.hp
		for a in m.attacks:
			_check(a.kind in ["fan", "ring", "dash"] and a.every > 0.0 and a.dmg > 0.0 and a.range_px > 0.0, "ataque inválido de %s: %s" % [m.name, a.kind])
			_check(not a.rage_only or m.ace, "%s tem ataque só de fúria sem ser o ás" % m.name)
	var cin := Gyms.of("cinnabar_gym")
	_check(g.team[0].hp > cin.team[0].hp and g.team[4].hp > cin.team[3].hp, "vida acima da de Cinnabar no 1º e no ás")
	var total := 0.0
	var cin_total := 0.0
	for m in g.team:
		total += m.hp
	for m in cin.team:
		cin_total += m.hp
	_check(total > cin_total * 1.3, "a luta mais longa: %.0f contra %.0f" % [total, cin_total])
	var rage_only := 0
	for a in g.team[4].attacks:
		if a.rage_only:
			rage_only += 1
			_check(a.kind == "ring" and a.n >= 28, "anel da fúria do Rhydon: %s %d" % [a.kind, a.n])
	_check(rage_only == 1, "Rhydon: um ataque só na fúria")
	_check(g.portrait == "res://assets/trainers/giovanni.png" and load(g.portrait) is Texture2D, "retrato do Giovanni: %s" % g.portrait)
	_check(g.quote != "" and g.quote.length() <= 80 and g.title.contains("Viridian"), "frase e título: %s" % g.quote)
	_check(g.card_tag == "O ÚLTIMO LÍDER DE KANTO" and g.card_s > Gyms.intro_s, "cartão de líder final: %s %.1f" % [g.card_tag, g.card_s])
	for other in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym"]:
		_check(Gyms.of(other).card_tag == "" and Gyms.of(other).card_s == 0.0, "%s ganhou o cartão de líder final" % other)
	_check(g.rage_text.to_lower().contains("desaba") and g.rage_text.to_lower().contains("tremores"), "frase da fúria: %s" % g.rage_text)
	_check(g.arena_text.to_lower().contains("fosso") and g.arena_text.contains("Dugtrio") and g.arena_text.length() <= 150, "texto da arena: %s" % g.arena_text)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for m in g.team:
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	_check(g.mechanic == "ground" and ResourceLoader.exists("res://scripts/arena_ground.gd"), "mecânica: %s" % g.mechanic)
	# Layout próprio (regra do dono): sem '#', só as peças do salão do chefe.
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var count := {}
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			_check(ch == "." or g.pieces.has(ch), "peça sem estilo no layout: '%s'" % ch)
			count[ch] = int(count.get(ch, 0)) + 1
	_check(not count.has("#"), "Viridian não usa a rocha/coluna '#'")
	for z in ["1", "2", "3", "4", "5", "6"]:
		_check(int(count.get(z, 0)) >= 12 and int(count.get(z, 0)) <= 18, "zona %s com %d tiles" % [z, int(count.get(z, 0))])
		var pz := g.pieces[z] as Gyms.Piece
		_check(pz.dynamic and pz.flat and not pz.shots and not pz.mark and pz.style == "pit", "zona %s: dinâmica, chata e baixa" % z)
	_check(int(count.get("r", 0)) == 48 and int(count.get("o", 0)) == 8 and int(count.get("E", 0)) == 12 and int(count.get("V", 0)) == 8
		and int(count.get("C", 0)) == 6 and int(count.get("S", 0)) == 6, "peças: %s" % [count])
	var styles := {"r": "carpet", "o": "burrow", "E": "digger", "V": "vault", "C": "crate", "S": "scaffold"}
	for k: String in styles.keys():
		_check((g.pieces[k] as Gyms.Piece).style == styles[k], "estilo de '%s'" % k)
	_check((g.pieces["r"] as Gyms.Piece).mark and (g.pieces["o"] as Gyms.Piece).mark, "tapete e buraco são marcas de chão")
	_check(not (g.pieces["S"] as Gyms.Piece).shots and (g.pieces["E"] as Gyms.Piece).shots and (g.pieces["V"] as Gyms.Piece).shots
		and (g.pieces["C"] as Gyms.Piece).shots, "o tiro passa pelo andaime, não pela escavadeira, cofre e caixotes")
	_check(g.dynamic_chars().length() == 6 and not g.fixed_chars().contains("1") and not g.fixed_chars().contains("r") and not g.fixed_chars().contains("o")
		and g.fixed_chars().contains("E") and g.pass_chars().contains("S") and g.pass_chars().contains("3"), "grupos %s, fixas %s, baixas %s" % [g.dynamic_chars(), g.fixed_chars(), g.pass_chars()])
	# Entradas do líder e do jogador livres (no tapete).
	var c0 := Vector2i(13, 13)
	for t: Vector2i in [c0 + Gyms.enter_tile, c0 + Gyms.player_tile]:
		_check(g.layout[t.y][t.x] == "r", "entrada fora do tapete: %s" % t)
	# Nenhum estilo de peça repetido de outra arena (identidade própria), e nenhuma outra com grupo dinâmico.
	var mine := ["pit", "carpet", "burrow", "digger", "vault", "crate", "scaffold"]
	for other in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym"]:
		var og := Gyms.of(other)
		_check(og.dynamic_chars() == "", "%s ganhou grupo dinâmico" % other)
		for k: String in og.pieces.keys():
			_check(not ((og.pieces[k] as Gyms.Piece).style in mine), "%s usa peça do salão de Viridian" % other)
		for k: String in g.pieces.keys():
			for ok: String in og.pieces.keys():
				_check((g.pieces[k] as Gyms.Piece).style != (og.pieces[ok] as Gyms.Piece).style, "Viridian repete a peça de %s" % other)
	var cfg := g.arena_cfg
	var qk: Dictionary = cfg["quake"]
	var fl: Dictionary = cfg["fall"]
	var bw: Dictionary = cfg["burrow"]
	# Critério de justiça: aviso de pelo menos 1 s, fosso por pouco tempo, queda pequena e curta, saída longe do jogador.
	_check(float(qk["warn"]) >= 1.2 and float(qk["rage_warn"]) >= 1.0 and float(qk["rage_calm"]) < float(qk["calm"]) and float(qk["open"]) <= 8.0
		and float(qk["refill"]) >= 0.5, "tremores: %s" % [qk])
	var seen := {}
	for w: Variant in qk["waves"]:
		_check((w as Array).size() == 1, "fora da fúria, uma zona por tremor")
		seen[str((w as Array)[0])] = true
	_check(seen.size() == 6, "as ondas passam pelas 6 zonas: %s" % [seen.keys()])
	for w: Variant in qk["rage_waves"]:
		_check((w as Array).size() == 2, "na fúria, duas zonas por tremor")
	_check(float(fl["dmg"]) <= 25.0 and float(fl["daze"]) <= 1.0 and float(fl["daze"]) > 0.0, "queda: %s" % [fl])
	_check((bw["dex"] as Array).size() == 1 and int((bw["dex"] as Array)[0]) == 51 and float(bw["warn"]) >= 0.8 and float(bw["min"]) > float(bw["r"]) * 1.8, "Dugtrio: %s" % [bw])
	var floor_cfg: Dictionary = cfg["floor"]
	_check(load(str(floor_cfg["shader"])) is Shader and str(floor_cfg["shader"]).ends_with("gym_floor_ground.gdshader"), "shader do chão")
	_check(load("res://shaders/gym_air_ground.gdshader") is Shader, "shader do ar")
	_check((floor_cfg["stone"] as Array).size() == 5 and (floor_cfg["dirt"] as Array).size() == 5 and (floor_cfg["steel"] as Array).size() == 3
		and (floor_cfg["loose"] as Array).size() == 2 and (floor_cfg["carpet"] as Array).size() == 3 and (floor_cfg["tape"] as Array).size() == 2
		and (floor_cfg["rim"] as Array).size() == 4 and (floor_cfg["block"] as Array).size() == 12, "paletas do chão")
	# Os 8 ginásios de Kanto têm luta agora (nenhum "ainda sem luta").
	for site_id in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym"]:
		_check(Gyms.has_fight(site_id) and SiteTheme.of(site_id).own_finale(), "%s sem luta" % site_id)


func _theme() -> void:
	var t := SiteTheme.of(SITE)
	_check(t.finale == SiteTheme.FINALE_GYM and t.own_finale() and is_equal_approx(t.run_s, 480.0), "tema de Viridian: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Giovanni" and t.finale_clock() == "GIOVANNI", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 9 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4, "chão estilo 9")
	_check(Array(t.cast_types) == ["ground", "rock", "poison"] and t.weight_of(["ground"]) > 1.0 and t.weight_of(["poison"]) > 1.0 and t.weight_of(["water"]) == 1.0,
		"elenco Terra/Pedra/Veneno")
	_check(t.fog > 0.0 and t.pollen == 0 and t.spores > 0 and t.shafts == 0.0, "poeira no ar: %s %s %s" % [t.fog, t.pollen, t.spores])
	_check(t.sound_layers.has("camp_leaves"), "som do local: %s" % [t.sound_layers])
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
			D.BARREL, D.OOZE, D.BANNER, D.THORN, D.LAMPPOST, D.HYDRANT, D.BENCH, D.CONE, D.FUMAROLE, D.MAGMA_ROCK, D.CHAR_STUMP, D.RUBBLE]:
		other += int(kinds.get(k, 0))
	var spoil := int(kinds.get(D.SPOIL, 0))
	var pipes := int(kinds.get(D.PIPES, 0))
	var barrier := int(kinds.get(D.BARRIER, 0))
	var crate := int(kinds.get(D.RCRATE, 0))
	_check(trees == 0 and other == 0 and spoil > 10 and pipes > 3 and barrier > 3 and crate > 3 and spoil + pipes + barrier + crate < 900,
		"Viridian: árvores %d, peças de outro tema %d, montes %d, canos %d, cavaletes %d, caixotes %d" % [trees, other, spoil, pipes, barrier, crate])
	_check(D.CELLS <= 64 and D.EMBER_CELLS.has(D.BARRIER) and D.BARRIER >= 32, "atlas do mato e a lâmpada do cavalete no ember_mask")
	# As peças pintadas no atlas (também as de Cinnabar, que estavam vazias).
	var atlas: Image = deco.call("_paint_atlas")
	for cell: int in [D.FUMAROLE, D.MAGMA_ROCK, D.CHAR_STUMP, D.RUBBLE, D.SPOIL, D.PIPES, D.BARRIER, D.RCRATE]:
		var opaque := 0
		for y in 16:
			for x in 16:
				if atlas.get_pixel(cell * 16 + x, y).a > 0.5:
					opaque += 1
		_check(opaque > 20, "célula %d do atlas vazia (%d px)" % [cell, opaque])
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	for id in ["", "viridian_forest", "pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym"]:
		var o := SiteTheme.of(id)
		_check(o.deco_spoil == 0.0 and o.deco_pipes == 0.0 and o.deco_barrier == 0.0 and o.deco_rcrate == 0.0 and o.ground_style != 9,
			"%s ganhou peças de Viridian" % id)
	_check(Gyms.counter_text("ground") == "Água, Planta e Gelo", "dica: %s" % Gyms.counter_text("ground"))


func _badge() -> void:
	var s := Regions.site(SITE)
	_check(is_equal_approx(s.badge_bonus, 0.08) and s.badge_name == "Insígnia da Terra" and s.badge_type == "ground", "insígnia nos dados")
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, SITE, "normal", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("ground"), 1.08), "Terra com a insígnia: %s" % Regions.badge_mul("ground"))
	for other in ["fire", "psychic", "poison", "water", "electric", "grass", "rock", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia da Terra não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Terra", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save.get("coins", 0))
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia da Terra" and str(out["badge_type"]) == "ground", "vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "ground"), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "bulldoze" and KecleonShop.tm_count(save, "bulldoze") == 1 and int(out["coins"]) == 1500 and int(save["coins"]) == coins0 + 1500,
			"MT e moedas na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["tm"]) == "" and int(again["coins"]) == 0 and KecleonShop.tm_count(save, "bulldoze") == 1
			and int(save["coins"]) == coins0 + 1500, "2ª vitória repetiu a recompensa: %s" % again)
	var rt := Regions.reward_text(SITE)
	_check(rt == "Insígnia da Terra, MT Tremor (Terra) e 1500 moedas", "recompensa: %s" % rt)
	_check(Regions.site(SITE).reward_coins > Regions.site("cinnabar_gym").reward_coins, "moedas acima das de Cinnabar")
	var tms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tms.json"))
	var price := int(tms["price"]["bulldoze"])
	_check(price >= 510 and price <= 750 and ((tms["moves"] as Dictionary).get("bulldoze", []) as Array).size() > 0, "Tremor na faixa de preço e com quem aprenda: %d" % price)


## Trava de 7 insígnias e o marco de 8 (Campeão) de ponta a ponta nas regras.
func _lock_and_champion() -> void:
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, "viridian_forest", "normal", 100)
	Regions.grant_badges_for_test(save, "kanto", 6)
	_check(not Regions.is_open(save, SITE) and Regions.lock_reason(save, SITE) == "Exige 7 insígnias (você tem 6).", "6 insígnias: %s" % Regions.lock_reason(save, SITE))
	Regions.grant_badges_for_test(save, "kanto", 7)
	_check(Regions.is_open(save, SITE) and not Regions.has_badge(save, "kanto", "ground"), "7 insígnias (sem a da Terra) abrem Viridian")
	_check(not Regions.is_open(save, "cerulean_cave"), "a Caverna segue fechada com 7")
	Regions.begin_run(save)
	_check(Regions.slot_dmg == 0, "vaga do Campeão antes da 8ª")
	var out := Regions.record_win(save, SITE, "easy", 1000)
	_check(out.get("sets_new") == ["Campeão"] and Regions.badge_count(save, "kanto") == 8, "8ª insígnia: %s" % [out.get("sets_new")])
	_check(Regions.is_open(save, "cerulean_cave"), "a Caverna abre com as 8")
	Regions.begin_run(save)
	_check(Regions.slot_dmg == 1 and Regions.second_wind != null, "Campeão e Segundo Fôlego na run seguinte: %d" % Regions.slot_dmg)
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


## A mecânica do salão numa arena montada à parte (sem run), com um jogador e um Pokémon do líder de mentira.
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
	_mon.set("dex", 31) # Nidoqueen: não cava
	_mon.add_to_group("gym_member")
	root.add_child(_mon)
	var arena := GymArena.new()
	root.add_child(arena)
	arena.build(g, Vector2i(100, 50), 1.0)
	var mech: Node = arena.mechanic
	_check(mech != null and mech.has_method("force_quake"), "mecânica de Terra")
	if mech == null:
		arena.free()
		return
	var styles := {}
	for b in arena.blocks:
		styles[b.style] = int(styles.get(b.style, 0)) + 1
	_check(styles == {"digger": 2, "vault": 2, "crate": 4, "scaffold": 2}, "peças montadas: %s" % [styles])
	var c := arena.center
	var cfg := g.arena_cfg
	var qk: Dictionary = cfg["quake"]
	var bw: Dictionary = cfg["burrow"]
	var fl: Dictionary = cfg["fall"]
	var tile := func(x: int, y: int) -> Vector2: return c + Vector2(x - 13, y - 13) * 32.0
	# Grade: caixote, cofre e escavadeira bloqueiam corpo e tiro; andaime só o corpo; tapete, buraco e zona parada são chão.
	_check(ArenaGrid.solid_at(tile.call(10, 7)) and ArenaGrid.shot_solid_at(tile.call(10, 7)), "caixote bloqueia corpo e tiro")
	_check(ArenaGrid.solid_at(tile.call(8, 3)) and ArenaGrid.shot_solid_at(tile.call(8, 3)), "cofre bloqueia corpo e tiro")
	_check(ArenaGrid.solid_at(tile.call(2, 12)) and ArenaGrid.shot_solid_at(tile.call(2, 12)), "escavadeira bloqueia corpo e tiro")
	_check(ArenaGrid.solid_at(tile.call(7, 22)) and not ArenaGrid.shot_solid_at(tile.call(7, 22)), "andaime: o tiro passa")
	_check(not ArenaGrid.solid_at(tile.call(13, 5)) and not ArenaGrid.solid_at(tile.call(10, 5)) and not ArenaGrid.solid_at(tile.call(6, 7)), "tapete, buraco e zona parada são chão")
	_check(int(mech.call("zone_count")) == 6 and int(mech.call("hole_count")) == 8, "zonas %d, buracos %d" % [int(mech.call("zone_count")), int(mech.call("hole_count"))])
	# Segurança: nenhuma combinação de até 3 zonas prende o jogador; as ondas da fúria abrem pouco do chão.
	var zn := int(mech.call("zone_count"))
	var worst := 0.0
	for a in zn:
		for b2 in range(a, zn):
			for c3 in range(b2, zn):
				var zs := PackedInt32Array([a])
				if b2 != a:
					zs.append(b2)
				if c3 != b2:
					zs.append(c3)
				var sf: Vector2 = mech.call("safety", zs)
				_check(sf.y == 0.0, "zonas %s prendem o jogador (bolsão)" % [zs])
				worst = maxf(worst, sf.x)
	_check(worst < 0.2, "três zonas abertas cobrem %.2f do chão" % worst)
	for w: PackedInt32Array in mech.call("waves_now"):
		var sf: Vector2 = mech.call("safety", w)
		_check(sf.x <= 0.06 and sf.y == 0.0, "onda %s: fosso %.2f" % [w, sf.x])
	var mat := arena.floor_material()
	_check(mat.shader.resource_path.ends_with("gym_floor_ground.gdshader") and mat.get_shader_parameter("ground_map") is Texture2D
		and int(mat.get_shader_parameter("zone_n")) == 6 and int(mat.get_shader_parameter("lamp_n")) == 7 and int(mat.get_shader_parameter("hole_n")) == 8, "chão do salão e uniforms")
	var air := arena.get_node_or_null("GroundAir") as Polygon2D
	_check(air != null and (air.material as ShaderMaterial).shader.resource_path.ends_with("gym_air_ground.gdshader") and air.z_index == 2, "quad do ar")
	_check(arena.get_node_or_null("GroundMotes") is GPUParticles2D and arena.get_node_or_null("GroundDustFall") is GPUParticles2D, "poeira em GPU")
	_mon.global_position = c + Vector2(0, -300)
	# Tremor: o aviso não abre o fosso; o desabamento derruba quem está na zona (dano, tontura, cuspido para fora).
	var z0 := 0
	var zc: Vector2 = mech.call("zone_center", z0)
	_check(int(mech.call("zone_at", zc)) == z0, "centro da zona 0 fora dela")
	mech.call("quiet", 60.0)
	_fake.global_position = zc
	mech.call("force_quake", PackedInt32Array([z0]))
	_tick(mech, float(qk["warn"]) * 0.5)
	_check(str(mech.call("phase_name")) == "warn" and not bool(mech.call("zone_open", z0)) and not ArenaGrid.solid_at(zc) and int(_fake.get("hurts")) == 0,
		"o aviso não devia abrir o fosso")
	_check(Vector4(mat.get_shader_parameter("zones")[z0]).x > 0.3 and float(mat.get_shader_parameter("tremor")) > 0.0, "o aviso no shader")
	_tick(mech, float(qk["warn"]) * 0.5 + 0.05)
	_check(str(mech.call("phase_name")) == "open" and bool(mech.call("zone_open", z0)) and ArenaGrid.solid_at(zc) and not ArenaGrid.shot_solid_at(zc),
		"o fosso devia abrir (corpo bloqueado, tiro passa)")
	_check(int(_fake.get("hurts")) == 1 and int(_fake.get("dazes")) == 1 and int(mech.get("falls")) == 1, "queda: golpes %d, tonturas %d" % [int(_fake.get("hurts")), int(_fake.get("dazes"))])
	_check(int(mech.call("zone_at", _fake.global_position)) != z0 and not ArenaGrid.blocks(_fake.global_position, 10.0), "o jogador devia ser cuspido para fora do fosso")
	_tick(mech, float(qk["open"]))
	_check(str(mech.call("phase_name")) == "refill" and bool(mech.call("zone_open", z0)), "enchendo: o fosso ainda fecha o caminho")
	_tick(mech, float(qk["refill"]) + 0.05)
	_check(str(mech.call("phase_name")) == "calm" and not bool(mech.call("zone_open", z0)) and not ArenaGrid.solid_at(zc), "o chão devia voltar")
	# Quem voa não cai; quem está fora da zona não sente.
	mech.call("quiet", 60.0)
	_fake.set("hovers", true)
	_fake.global_position = zc
	mech.call("force_quake", PackedInt32Array([z0]))
	_tick(mech, float(qk["warn"]) + 0.05)
	_check(int(_fake.get("hurts")) == 1 and int(mech.get("falls")) == 1 and not ArenaGrid.blocks(_fake.global_position, 10.0), "quem voa caiu no fosso")
	_fake.set("hovers", false)
	mech.call("quiet", 60.0)
	_fake.global_position = c + Vector2(0, 300)
	mech.call("force_quake", PackedInt32Array([z0]))
	_tick(mech, float(qk["warn"]) + 0.05)
	_check(int(_fake.get("hurts")) == 1 and int(mech.get("falls")) == 1, "quem estava fora da zona caiu")
	# Calendário em 60 s: tremores na ordem das ondas.
	mech.call("quiet", 0.1)
	var q0 := int(mech.get("quakes"))
	var order: Array[String] = []
	var was_open := false
	for _i in 60 * 60:
		mech.call("_physics_process", DT)
		var cur: PackedInt32Array = mech.call("current")
		var now_open := str(mech.call("phase_name")) == "open"
		if now_open and not was_open and cur.size() > 0:
			order.append(str(mech.call("zone_char", cur[0])))
		was_open = now_open
	var want: Array[String] = []
	for w: Variant in qk["waves"]:
		want.append(str((w as Array)[0]))
	_check(int(mech.get("quakes")) - q0 >= 3 and order == want.slice(0, order.size()), "em 60 s: tremores %d, ordem %s" % [int(mech.get("quakes")) - q0, order])
	# Fúria: duas zonas opostas por tremor, calma mais curta.
	var calm0 := float(mech.call("calm_s"))
	mech.call("set_rage", true)
	_check(float(mech.call("calm_s")) < calm0 and (mech.call("waves_now") as Array).size() == (qk["rage_waves"] as Array).size(), "fúria do salão")
	mech.call("quiet", 0.1)
	_tick(mech, 0.2 + float(qk["rage_warn"]) + 0.1)
	var opened := 0
	for z in zn:
		if bool(mech.call("zone_open", z)):
			opened += 1
	_check(opened == 2 and float(mat.get_shader_parameter("rage")) > 0.0, "na fúria, duas zonas abertas: %d" % opened)
	mech.call("set_rage", false)
	mech.call("quiet", 60.0)
	# O Dugtrio cava: some (sem alvo), o buraco mais perto do jogador (longe dele) avisa, ele sai lá e fere quem está perto.
	_check(int(mech.get("dives")) == 0, "a Nidoqueen cavou")
	mech.call("force_burrow")
	_tick(mech, 1.0)
	_check(int(mech.get("dives")) == 0, "a Nidoqueen cavou")
	_mon.remove_from_group("gym_member")
	_mon.set("hp", 0.0)
	var dug := Node2D.new()
	dug.set_script(script)
	dug.set("dex", 51)
	dug.add_to_group("gym_member")
	root.add_child(dug)
	dug.global_position = c + Vector2(0, -250)
	_fake.global_position = c + Vector2(0, 150)
	mech.call("quiet", 60.0)
	_tick(mech, 0.05)
	mech.call("force_burrow")
	_tick(mech, 0.05)
	var to := int(mech.call("burrow_target"))
	_check(int(mech.get("dives")) == 1 and to >= 0, "o Dugtrio devia cavar")
	if to >= 0:
		var hole: Vector2 = mech.call("hole_at", to)
		_check(hole.distance_to(_fake.global_position) >= float(bw["min"]), "o buraco escolhido está colado no jogador")
		_tick(mech, float(bw["dive"]))
		_check(not dug.visible and Vector4(mat.get_shader_parameter("burrow")).z > 0.0, "o Dugtrio devia sumir e o buraco avisar")
		# O jogador corre para cima do buraco (não devia: o aviso diz onde ele sai).
		_fake.global_position = hole + Vector2(10, 0)
		var h0 := int(_fake.get("hurts"))
		_tick(mech, float(bw["warn"]) + 0.05)
		_check(dug.visible and dug.global_position.distance_to(hole) < 20.0 and int(mech.get("emerges")) == 1 and int(_fake.get("hurts")) == h0 + 1,
			"o Dugtrio devia sair no buraco e ferir de perto: %s" % [dug.global_position.distance_to(hole)])
		_check(Vector4(mat.get_shader_parameter("burrow")).z == 0.0, "o aviso do buraco devia apagar")
	mech.call("stop")
	var any_open := false
	for z in zn:
		any_open = any_open or bool(mech.call("zone_open", z))
	_check(not any_open and dug.visible, "stop devia fechar os fossos e trazer o Dugtrio")
	arena.free()
	_fake.free()
	_mon.free()
	dug.free()
	ArenaGrid.close()


func _tick(mech: Node, secs: float) -> void:
	for _i in maxi(1, int(round(secs * 60.0))):
		mech.call("_physics_process", DT)


func _panel() -> void:
	var data: Dictionary = root.get_node("SaveGame").call("data")
	Regions.record_win(data, "viridian_forest", "normal", 100)
	Regions.grant_badges_for_test(data, "kanto", 6)
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Giovanni") and info.contains("Tipo do líder: Terra")
		and info.contains("Equipe: Rhyhorn, Dugtrio, Nidoqueen, Nidoking e Rhydon (ás)") and info.contains("Dica: golpes de Água, Planta e Gelo")
		and info.contains("Arena: Terremotos") and info.contains("Insígnia da Terra: +8% no dano de golpes de Terra"), "painel de Viridian: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible and not info.contains("Mewtwo"), "Viridian não devia mostrar o aviso de prévia")
	_check(str((_map.get("_p_state") as Label).text) == "Bloqueado: Exige 7 insígnias (você tem 6).", "trava no painel: %s" % (_map.get("_p_state") as Label).text)
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(reward.contains("Insígnia da Terra") and reward.contains("Tremor") and reward.contains("1500 moedas"), "recompensa no painel: %s" % reward)
	Regions.grant_badges_for_test(data, "kanto", 7)
	_map.call("select_site", SITE)
	_check(str((_map.get("_p_state") as Label).text) == "Aberto", "com 7, Viridian aberto: %s" % (_map.get("_p_state") as Label).text)
	_map.call("select_site", "cerulean_cave")
	_check((_map.get("_p_note") as Label).visible, "a Caverna Cerúlea (sem final próprio até a K7) segue com o aviso de prévia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5g_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
