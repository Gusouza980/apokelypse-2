extends SceneTree

## Moldura do ginásio + Pewter, K3 (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k3_data.gd
## Confere: data/gyms.json lido para o Gym tipado (equipe na ordem de regions.json, o ás por último, ataques, layout da
## arena, mecânica "rock" com script e números); o tema de Pewter (final "gym", 8:00 de horda, Brock no placar, chão de
## pedra, pedras no mato); os outros ginásios seguem o K1 (15:00 + Mewtwo); a dica de contra-tipo; o bônus de tipo das
## insígnias (número por insígnia em regions.json; ×1,08 só no tipo, nada sem insígnia, qualquer dificuldade); a vitória
## no ginásio grava a insígnia (uma vez) com o tipo e o bônus no resumo e a MT da Pedra; a ArenaGrid (pilares sólidos,
## muros abrem e fecham, anel do disco, empurrão e saída de quem estava no muro); o painel do mapa regional de Pewter.

const SITE := "pewter_gym"

var _fail := ""
var _step := 0
var _map: Control


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		_gym_data()
		_theme()
		_badge_bonus()
		_record()
		_grid()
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
	_check(g != null, "Pewter sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Brock" and g.badge_type == "rock" and g.badge_name == "Insígnia da Rocha" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [74, 95, 141] and Array(s.team) == [74, 95, 141], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team[0].name == "Geodude" and g.team[1].name == "Onix" and g.team[2].name == "Kabutops", "nomes da equipe")
	_check(not g.team[0].ace and not g.team[1].ace and g.team[2].ace, "só o último é o ás")
	var ace := g.team[2]
	for m in g.team:
		_check(not m.attacks.is_empty(), "%s sem ataque" % m.name)
		for a in m.attacks:
			_check(a.kind in ["fan", "ring", "dash"] and a.every > 0.0 and a.dmg > 0.0, "ataque inválido de %s: %s" % [m.name, a.kind])
		if not m.ace:
			_check(m.hp < ace.hp and m.scale <= ace.scale, "o ás devia ser o mais forte: %s" % m.name)
	_check(is_equal_approx(Gyms.rage_at, 0.5) and Gyms.rage_cd_k < 1.0 and Gyms.rage_spd_k > 1.0 and Gyms.rage_extra > 0, "fúria do ás na metade da vida")
	_check(g.team_text() == "Geodude, Onix e Kabutops (ás)", "texto da equipe: %s" % g.team_text())
	_check(g.portrait != "" and ResourceLoader.exists(g.portrait) and load(g.portrait) is Texture2D, "retrato do Brock: %s" % g.portrait)
	for m in g.team:
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	# Arena: layout quadrado, só '.', '#' e letras com ciclo; mecânica com script e números.
	_check(g.mechanic == "rock" and ResourceLoader.exists("res://scripts/arena_rock.gd"), "mecânica: %s" % g.mechanic)
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var letters := {}
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			if ch != "." and ch != "#":
				letters[ch] = true
	var cycled := {}
	for gd: Dictionary in g.arena_cfg["gates"]:
		cycled[str(gd["group"])] = true
	_check(letters.keys().size() == 2 and cycled.has("A") and cycled.has("B") and letters.has("A") and letters.has("B"), "grupos de muro: %s %s" % [letters.keys(), cycled.keys()])
	var b: Dictionary = g.arena_cfg["boulders"]
	_check(float(b["warn"]) > float(b["fall"]) and float(b["radius"]) > 0.0 and float(b["dmg"]) > 0.0 and float(b["rage_every"]) < float(b["every"]), "pedregulhos: %s" % [b])
	_check((g.arena_cfg["floor"] as Dictionary).has("stone") and (g.arena_cfg["floor"]["stone"] as Array).size() == 5, "paleta do chão da arena")
	# Os ginásios sem fatia ainda não têm luta (K1; Cerulean ganhou a dela na K5).
	for other in ["vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym"]:
		_check(Gyms.of(other) == null, "%s não devia ter luta ainda" % other)


func _theme() -> void:
	var t := SiteTheme.of(SITE)
	_check(t.finale == SiteTheme.FINALE_GYM and t.gym_finale() and t.own_finale() and is_equal_approx(t.run_s, 480.0),
		"tema de Pewter: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Brock" and t.finale_clock() == "BROCK", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 2 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4 and t.wall_moss > 0.5, "chão de pedra")
	_check(t.deco_stones > 0.0 and t.deco_boulder > 0.0 and t.deco_mushroom == 0.0 and t.pollen == 0, "mato de pedra")
	# Decisão do dono: sem árvores; só poucos matinhos saindo das frestas do piso (sem capim, flores nem samambaia).
	_check(t.tree_lone == 0.0 and t.tree_grove_hash == 0.0 and t.deco_grass_hash == 0.0 and t.deco_loose_tuft == 0.0
		and t.deco_flowers == 0.0 and t.deco_reeds == 0.0 and t.deco_fern == 0.0 and t.deco_crack_tuft > 0.0 and t.deco_crack_tuft < 0.06, "Pewter: sem árvores, só matinhos de fresta")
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
	for k: int in [D.TUFT, D.TUFT_SMALL, D.TUFT_WARM, D.FLOWER_Y, D.FLOWER_P, D.FLOWER_W, D.FERN, D.MUSHROOM, D.BUSH, D.LOG, D.REED]:
		green += int(kinds.get(k, 0))
	var cracks := int(kinds.get(D.CRACK_TUFT, 0))
	_check(trees == 0 and green == 0 and cracks > 50 and cracks < 700, "Pewter: árvores %d, mato comum %d, matinhos de fresta %d" % [trees, green, cracks])
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	_check(Array(t.cast_types) == ["rock", "ground", "bug"] and t.weight_of(["rock"]) > 1.0, "elenco de Pedra/Terra/Inseto")
	for other in ["vermilion_gym", "saffron_gym", "viridian_gym"]:
		var o := SiteTheme.of(other)
		_check(is_equal_approx(o.run_s, 900.0) and not o.own_finale() and o.finale_name() == "Mewtwo", "%s devia seguir 15:00 + Mewtwo" % other)
	var d := SiteTheme.of("")
	_check(d.deco_stones == 0.0 and d.deco_boulder == 0.0 and d.ground_style == 0, "padrão sem pedras")
	_check(Gyms.counter_text("rock") == "Água, Planta, Lutador, Terra e Aço", "dica: %s" % Gyms.counter_text("rock"))


func _badge_bonus() -> void:
	for s in Regions.region("kanto").sites:
		if s.kind == Regions.KIND_GYM:
			_check(is_equal_approx(s.badge_bonus, 0.08), "bônus da insígnia de %s: %s" % [s.id, s.badge_bonus])
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("rock"), 1.0) and is_equal_approx(Regions.badge_mul("fire"), 1.0), "sem insígnia devia ser neutro")
	Regions.record_win(save, SITE, "easy", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("rock"), 1.08), "Pedra com a insígnia: %s" % Regions.badge_mul("rock"))
	for other in ["fire", "water", "ground", "normal", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia da Rocha não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Pedra", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia da Rocha" and str(out["badge_type"]) == "rock" and str(out["badge_bonus"]).contains("8%"),
			"vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "rock") and int(save["regions"]["kanto"]["badges"]["rock"]["mode"]) == Regions.mode_index(mode), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "rock-tomb" and KecleonShop.tm_count(save, "rock-tomb") == 1, "MT da Pedra na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["badge_bonus"]) == "" and str(again["tm"]) == "", "2ª vitória repetiu a insígnia: %s" % again)
	_check(Regions.reward_text(SITE).begins_with("Insígnia da Rocha, MT ") and Regions.reward_text(SITE).contains("800 moedas"), "recompensa: %s" % Regions.reward_text(SITE))


func _grid() -> void:
	var g := Gyms.of(SITE)
	if g == null:
		return
	var c := Vector2i(100, 50)
	ArenaGrid.build(c, 13.0 * 32.0, g.layout)
	_check(ArenaGrid.active and ArenaGrid.cols == 27 and ArenaGrid.rows == 27 and ArenaGrid.groups == PackedStringArray(["A", "B"]), "grade: %d×%d %s" % [ArenaGrid.cols, ArenaGrid.rows, ArenaGrid.groups])
	_check(ArenaGrid.center == Vector2(c * 32) + Vector2(16, 16), "centro da arena")
	# Pilar do canto da sala (-6, -6) sólido; muro A aberto; o centro livre.
	_check(ArenaGrid.tile_solid(c.x - 6, c.y - 6) and not ArenaGrid.tile_solid(c.x, c.y - 6) and not ArenaGrid.tile_solid(c.x, c.y), "pilar/muro/centro")
	var gate_pt := Vector2((c.x) * 32 + 16, (c.y - 6) * 32 + 16)
	_check(not ArenaGrid.blocks(gate_pt, 12.0), "muro aberto não devia bloquear")
	ArenaGrid.set_group("A", true)
	_check(ArenaGrid.group_closed("A") and not ArenaGrid.group_closed("B") and ArenaGrid.blocks(gate_pt, 12.0) and ArenaGrid.solid_at(gate_pt), "muro A fechado")
	_check(ArenaGrid.tile_solid(c.x, c.y + 5) and not ArenaGrid.tile_solid(c.x - 6, c.y), "A fecha em cima e embaixo, B continua aberto")
	var out := ArenaGrid.nearest_free(gate_pt, 12.0)
	_check(not ArenaGrid.blocks(out, 12.0) and out.distance_to(gate_pt) < 96.0, "saída de quem estava no muro: %s" % out)
	var pushed := ArenaGrid.push(gate_pt + Vector2(0, 40), 12.0)
	_check(not ArenaGrid.blocks(pushed, 11.0), "empurrão para fora do muro")
	ArenaGrid.set_group("A", false)
	_check(not ArenaGrid.blocks(gate_pt, 12.0), "muro A abriu")
	# Anel do disco: fora é muro; o caminho também.
	_check(ArenaGrid.blocks(ArenaGrid.center + Vector2(13.0 * 32.0 - 10.0, 0), 4.0) and ArenaGrid.tile_blocked(c.x + 13, c.y) and not ArenaGrid.tile_blocked(c.x + 8, c.y + 2),
		"anel do disco")
	ArenaGrid.close()
	_check(not ArenaGrid.active, "grade fechada")


func _panel() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Brock") and info.contains("Tipo do líder: Pedra")
		and info.contains("Equipe: Geodude, Onix e Kabutops (ás)") and info.contains("Dica: golpes de Água, Planta, Lutador, Terra e Aço")
		and info.contains("Arena: Pedregulhos caem") and info.contains("Insígnia da Rocha: +8% no dano de golpes de Pedra"), "painel de Pewter: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible, "Pewter não devia mostrar o aviso de prévia")
	_map.call("select_site", "vermilion_gym")
	_check((_map.get("_p_note") as Label).visible and str((_map.get("_p_info") as Label).text).contains("15 min + Mewtwo"), "Vermilion ainda com o aviso de prévia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k3_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
