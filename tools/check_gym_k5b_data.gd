extends SceneTree

## Ginásio de Vermilion, K5b (plano docs/plans/2026-12-09-kanto.md), parte de dados (sem cena de jogo).
## Uso: godot --headless --path . --script res://tools/check_gym_k5b_data.gd
## Confere: data/gyms.json lido para o Gym do Lt. Surge (equipe na ordem de regions.json, o ás por último e mais forte,
## Voltorb com investida e anel, Pikachu com leques, Raichu com o Trovão só na fúria, frase da fúria, mecânica "electric"
## com script, layout próprio sem rocha '#' — bobinas, transformadores e latas como peças da arena —, shader do chão e
## números); o tema do local (final "gym", 8:00, LT. SURGE no placar, piso de aço estilo 4, sem árvores nem mato, com
## geradores, postes, cabos e placas de perigo, elenco Elétrico/Normal); bônus e nome da insígnia do Trovão (×1,08 só em
## Elétrico); primeira vitória dá insígnia, MT Bola Elétrica e 1000 moedas uma vez só (nas 3 dificuldades); a mecânica das
## placas numa GymArena montada à parte (grade sem placa sob bobina/transformador, com placa sob as latas; ordem da
## varredura de colunas e de linhas nos dois sentidos, xadrez em dois tempos, a peça certa alimenta cada onda antes das
## placas, estados no shader, fúria com carga mais curta e padrão novo); o painel do mapa regional sem o aviso de prévia;
## os 8 ginásios têm luta (K5g).

const SITE := "vermilion_gym"
const DT := 1.0 / 60.0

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
	_check(g != null, "Vermilion sem luta em data/gyms.json")
	if g == null:
		return
	var s := Regions.site(SITE)
	_check(g.leader == "Lt. Surge" and g.badge_type == "electric" and g.badge_name == "Insígnia do Trovão" and is_equal_approx(g.horde_s, 480.0),
		"líder/insígnia/horda: %s %s %s %s" % [g.leader, g.badge_type, g.badge_name, g.horde_s])
	var dexes: Array[int] = []
	for m in g.team:
		dexes.append(m.dex)
	_check(dexes == [100, 25, 26] and Array(s.team) == [100, 25, 26], "equipe fora da ordem de regions.json: %s" % [dexes])
	_check(g.team[0].name == "Voltorb" and g.team[1].name == "Pikachu" and g.team[2].name == "Raichu", "nomes da equipe")
	_check(not g.team[0].ace and not g.team[1].ace and g.team[2].ace, "só o último é o ás")
	var ace := g.team[2]
	for m in g.team:
		_check(not m.attacks.is_empty(), "%s sem ataque" % m.name)
		for a in m.attacks:
			_check(a.kind in ["fan", "ring", "dash"] and a.every > 0.0 and a.dmg > 0.0 and a.range_px > 0.0, "ataque inválido de %s: %s" % [m.name, a.kind])
			_check(not a.rage_only or m.ace, "%s tem ataque só de fúria sem ser o ás" % m.name)
		if not m.ace:
			_check(m.hp < ace.hp, "o ás devia ter mais vida: %s" % m.name)
	_check(_kinds(g.team[0]) == ["dash", "ring"], "Voltorb: investida e anel de faíscas: %s" % [_kinds(g.team[0])])
	_check(_kinds(g.team[1]).count("fan") == 2, "Pikachu: leque e raios: %s" % [_kinds(g.team[1])])
	var rage_only := 0
	for a in ace.attacks:
		if a.rage_only:
			rage_only += 1
			_check(a.kind == "ring" and a.n >= 16, "Trovão do Raichu: %s %d" % [a.kind, a.n])
	_check(rage_only == 1 and ace.attacks.size() == 3, "Raichu: 2 ataques e o Trovão só na fúria")
	_check(g.team_text() == "Voltorb, Pikachu e Raichu (ás)", "texto da equipe: %s" % g.team_text())
	_check(g.portrait == "res://assets/trainers/lt-surge.png" and load(g.portrait) is Texture2D, "retrato do Surge: %s" % g.portrait)
	_check(g.quote != "" and g.title.contains("Vermilion"), "frase e título")
	_check(g.rage_text.to_lower().contains("placas"), "frase da fúria: %s" % g.rage_text)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	for m in g.team:
		_check(meta.has(str(m.dex)) and (meta[str(m.dex)] as Dictionary).has("Idle") and (meta[str(m.dex)] as Dictionary).has("Walk"), "sem folha de %s" % m.name)
		_check(ResourceLoader.exists(PokemonSprites.sheet_path(m.dex, "Idle", false)), "sem sprite de %s" % m.name)
	_check(g.mechanic == "electric" and ResourceLoader.exists("res://scripts/arena_electric.gd"), "mecânica: %s" % g.mechanic)
	# Layout próprio (pedido do dono): sem a rocha '#' nem muros, só as peças do tema.
	_check(g.layout.size() == 27, "layout com %d linhas" % g.layout.size())
	var count := {}
	for line in g.layout:
		_check(line.length() == 27, "linha do layout com %d colunas" % line.length())
		for ch in line:
			_check(ch == "." or g.pieces.has(ch), "peça sem estilo no layout: '%s'" % ch)
			count[ch] = int(count.get(ch, 0)) + 1
	_check(not count.has("#"), "Vermilion não usa a rocha/coluna '#'")
	_check(int(count.get("T", 0)) == 12 and int(count.get("G", 0)) == 16 and int(count.get("c", 0)) == 15, "peças: %s" % [count])
	_check((g.pieces["T"] as Gyms.Piece).style == "coil" and (g.pieces["G"] as Gyms.Piece).style == "machine" and (g.pieces["c"] as Gyms.Piece).style == "can",
		"estilos das peças")
	var cfg := g.arena_cfg
	_check(int(cfg["plates"]["grid"]) <= 9 and float(cfg["charge"]) > 0.5 and float(cfg["hold"]) > 0.1 and float(cfg["zap"]) > 0.0, "tempos das placas")
	_check(Array(cfg["patterns"]) == ["cols", "rows"] and (cfg["rage"]["patterns"] as Array).has("checker") and float(cfg["rage"]["charge_k"]) < 1.0
		and float(cfg["rage"]["step_k"]) < 1.0, "padrões e fúria: %s %s" % [cfg["patterns"], cfg["rage"]])
	_check(float(cfg["player"]["dmg"]) > 0.0 and float(cfg["player"]["daze"]) > 0.2 and float(cfg["player"]["daze"]) < 1.5 and float(cfg["foe"]["dmg"]) > 0.0,
		"choque: %s %s" % [cfg["player"], cfg["foe"]])
	var floor_cfg: Dictionary = cfg["floor"]
	_check(load(str(floor_cfg["shader"])) is Shader and str(floor_cfg["shader"]).ends_with("gym_floor_electric.gdshader"), "shader do chão")
	_check((floor_cfg["plate"] as Array).size() == 4 and (floor_cfg["copper"] as Array).size() == 3 and (floor_cfg["block"] as Array).size() == 6, "paletas do chão")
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
	_check(t.finale == SiteTheme.FINALE_GYM and t.own_finale() and is_equal_approx(t.run_s, 480.0), "tema de Vermilion: %s %s %s" % [t.finale, t.own_finale(), t.run_s])
	_check(t.finale_name() == "Lt. Surge" and t.finale_clock() == "LT. SURGE", "nome do final: %s %s" % [t.finale_name(), t.finale_clock()])
	_check(t.ground_style == 4 and t.ground_moss.size() == 5 and t.ground_litter.size() == 4, "piso de aço")
	_check(Array(t.cast_types) == ["electric", "normal"] and t.weight_of(["electric"]) > 1.0 and t.weight_of(["fire"]) == 1.0, "elenco Elétrico/Normal")
	_check(t.pollen == 0 and t.fog == 0.0, "sem pólen nem neblina")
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
	for k: int in [D.TUFT, D.TUFT_SMALL, D.TUFT_WARM, D.FLOWER_Y, D.FLOWER_P, D.FLOWER_W, D.FERN, D.MUSHROOM, D.BUSH, D.LOG, D.REED, D.PEBBLE, D.ROCK, D.CRACK_TUFT, D.PALM, D.BUOY, D.PUDDLE]:
		green += int(kinds.get(k, 0))
	var gens := int(kinds.get(D.GENERATOR, 0))
	var poles := int(kinds.get(D.POLE, 0))
	var cables := int(kinds.get(D.CABLE, 0))
	var signs := int(kinds.get(D.SIGN, 0))
	_check(trees == 0 and green == 0 and gens > 15 and poles > 10 and cables > 20 and signs > 8 and gens + poles + cables + signs < 900,
		"Vermilion: árvores %d, mato %d, geradores %d, postes %d, cabos %d, placas %d" % [trees, green, gens, poles, cables, signs])
	_check(D.BLINK_CELLS.has(D.GENERATOR) and D.BLINK_CELLS.has(D.POLE), "lâmpadas que piscam")
	deco.free()
	WorldGen.configure(SiteTheme.of(""))
	for id in ["", "pewter_gym", "cerulean_gym"]:
		var o := SiteTheme.of(id)
		_check(o.deco_generator == 0.0 and o.deco_pole == 0.0 and o.deco_cable == 0.0 and o.deco_sign == 0.0 and o.ground_style != 4, "%s ganhou peças de Vermilion" % id)
	_check(Gyms.counter_text("electric") == "Terra", "dica: %s" % Gyms.counter_text("electric"))


func _badge() -> void:
	var s := Regions.site(SITE)
	_check(is_equal_approx(s.badge_bonus, 0.08) and s.badge_name == "Insígnia do Trovão" and s.badge_type == "electric", "insígnia nos dados")
	var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.record_win(save, SITE, "normal", 1000)
	Regions.begin_run(save)
	_check(is_equal_approx(Regions.badge_mul("electric"), 1.08), "Elétrico com a insígnia: %s" % Regions.badge_mul("electric"))
	for other in ["fire", "rock", "water", "grass", ""]:
		_check(is_equal_approx(Regions.badge_mul(other), 1.0), "a insígnia do Trovão não devia valer em %s" % other)
	_check(Regions.badge_bonus_text(SITE) == "+8% no dano de golpes de Elétrico", "texto do bônus: %s" % Regions.badge_bonus_text(SITE))
	Regions.begin_run((root.get_node("SaveGame").call("new_save") as Dictionary))


func _record() -> void:
	for mode in ["easy", "normal", "hard"]:
		var save := (root.get_node("SaveGame").call("new_save") as Dictionary)
		var coins0 := int(save.get("coins", 0))
		var out := Regions.record_win(save, SITE, mode, 1000)
		_check(str(out["badge"]) == "Insígnia do Trovão" and str(out["badge_type"]) == "electric", "vitória no %s: %s" % [mode, out])
		_check(Regions.has_badge(save, "kanto", "electric"), "insígnia gravada no %s" % mode)
		_check(str(out["tm"]) == "electro-ball" and KecleonShop.tm_count(save, "electro-ball") == 1 and int(out["coins"]) == 1000 and int(save["coins"]) == coins0 + 1000,
			"MT e moedas na 1ª vitória: %s" % out)
		var again := Regions.record_win(save, SITE, "hard", 2000)
		_check(str(again["badge"]) == "" and str(again["tm"]) == "" and int(again["coins"]) == 0 and KecleonShop.tm_count(save, "electro-ball") == 1
			and int(save["coins"]) == coins0 + 1000, "2ª vitória repetiu a recompensa: %s" % again)
	var rt := Regions.reward_text(SITE)
	_check(rt.begins_with("Insígnia do Trovão, MT Bola Elétrica") and rt.contains("1000 moedas"), "recompensa: %s" % rt)
	_check(Regions.site(SITE).reward_coins > Regions.site("cerulean_gym").reward_coins, "moedas acima das de Cerulean")
	var price := int((JSON.parse_string(FileAccess.get_file_as_string("res://data/tms.json")) as Dictionary)["price"]["electro-ball"])
	_check(price >= 510 and price <= 660, "MT fora da faixa de Pewter/Cerulean: %d" % price)


## A mecânica das placas numa arena montada à parte (sem run).
func _mechanic() -> void:
	var g := Gyms.of(SITE)
	if g == null:
		return
	var arena := GymArena.new()
	root.add_child(arena)
	arena.build(g, Vector2i(100, 50), 1.0)
	var mech: Node = arena.mechanic
	_check(mech != null and mech.has_method("plate_at") and arena.blocks.size() == 2 + 4 + 15, "mecânica e 21 peças: %d" % arena.blocks.size())
	if mech == null:
		arena.free()
		return
	var styles := {}
	for b in arena.blocks:
		styles[b.style] = int(styles.get(b.style, 0)) + 1
	_check(styles == {"coil": 2, "machine": 4, "can": 15}, "estilos montados: %s" % [styles])
	var mat := arena.floor_material()
	_check(mat.shader.resource_path.ends_with("gym_floor_electric.gdshader") and int(mat.get_shader_parameter("grid_n")) == 9, "chão elétrico")
	var n := int(mech.call("grid"))
	var plates := int(mech.call("plate_count"))
	_check(plates >= 60 and plates <= 75, "placas: %d" % plates)
	# Sem placa sob a bobina e o transformador; com placa sob a lata e no centro.
	for b in arena.blocks:
		var under := int(mech.call("plate_at", b.global_position - Vector2(0, 8)))
		if b.style == "can":
			_check(under >= 0, "a lata devia ficar sobre uma placa")
		elif b.style == "coil":
			_check(under < 0, "placa sob a bobina")
	_check(int(mech.call("plate_at", arena.center)) == (n * n) / 2, "placa do centro")
	# Colunas sem `rev`: a bobina do oeste alimenta, depois as colunas descarregam da esquerda para a direita.
	mech.call("force_wave", "cols", false)
	_tick(mech, 0.3)
	var west := _coil(arena, -1)
	var east := _coil(arena, 1)
	_check(west.charge > 0.0 and east.charge == 0.0 and str(mech.get("last_feed")) == "cols-", "bobina do oeste alimenta: %s %s" % [west.charge, east.charge])
	_check(int(mech.get("zaps")) == 0, "placa descarregou durante a alimentação")
	_tick(mech, 8.0)
	_check(_order(mech, n, true, false), "colunas fora de ordem (oeste → leste)")
	_check(west.charge == 0.0, "a bobina devia apagar no fim da onda")
	mech.call("force_wave", "cols", true)
	_tick(mech, 0.3)
	_check(east.charge > 0.0 and west.charge == 0.0, "colunas ao contrário: bobina do leste")
	_tick(mech, 8.0)
	_check(_order(mech, n, true, true), "colunas fora de ordem (leste → oeste)")
	mech.call("force_wave", "rows", false)
	_tick(mech, 0.3)
	var lit_n := 0
	for b in arena.blocks:
		if b.charge > 0.0:
			lit_n += 1
			_check(b.style == "machine" and b.global_position.y < arena.center.y, "linhas de cima: só os transformadores do norte")
	_check(lit_n == 2, "transformadores acesos: %d" % lit_n)
	_tick(mech, 8.0)
	_check(_order(mech, n, false, false), "linhas fora de ordem (norte → sul)")
	# Xadrez: as casas de uma cor juntas, as da outra `checker_step` s depois.
	var cfg := g.arena_cfg
	mech.call("force_wave", "checker", false)
	_tick(mech, 8.0)
	var t_even := -1.0
	var t_odd := -1.0
	var same := true
	for i in n * n:
		if int(mech.call("plate_state", i)) < 0:
			continue
		var tz := float(mech.call("zapped_at", i))
		if ((i % n + i / n) & 1) == 0:
			same = same and (t_even < 0.0 or absf(tz - t_even) < 0.02)
			t_even = tz
		else:
			same = same and (t_odd < 0.0 or absf(tz - t_odd) < 0.02)
			t_odd = tz
	_check(same and absf(t_odd - t_even - float(cfg["checker_step"])) < 0.05, "xadrez: par %.2f, ímpar %.2f" % [t_even, t_odd])
	# Estados no shader: carregando → carregada → descarga → brilho.
	mech.call("force_wave", "cols", false)
	var feed := float(cfg["feeders"]["feed"])
	_tick(mech, feed + 0.5)
	var p0 := _first_in_col(mech, n, 0)
	var st: PackedVector4Array = mat.get_shader_parameter("pstate")
	var v := _enc(st, p0)
	_check(int(mech.call("plate_state", p0)) == 1 and v > 1.0 and v < 2.0, "carregando no shader: %.2f" % v)
	_tick(mech, float(cfg["charge"]) - 0.4)
	v = _enc(mat.get_shader_parameter("pstate"), p0)
	_check(int(mech.call("plate_state", p0)) == 2 and v > 2.0 and v < 3.0, "carregada no shader: %.2f" % v)
	_tick(mech, float(cfg["hold"]))
	v = _enc(mat.get_shader_parameter("pstate"), p0)
	_check(int(mech.call("plate_state", p0)) == 3 and v > 3.0 and v < 4.0, "descarga no shader: %.2f" % v)
	_check(_enc(mat.get_shader_parameter("pstate"), _first_in_col(mech, n, 4) - 0) >= 0.0, "placa sem estado")
	_tick(mech, 8.0)
	# Fúria: carga e passo mais curtos e o xadrez na próxima onda.
	var c0 := float(mech.call("charge_time"))
	var s0 := float(mech.call("step_time"))
	mech.call("set_rage", true)
	_check(float(mech.call("charge_time")) < c0 and float(mech.call("step_time")) < s0, "fúria: carga %.2f, passo %.2f" % [mech.call("charge_time"), mech.call("step_time")])
	# A onda em curso termina e a próxima já sai no padrão da fúria.
	var w_r := int(mech.get("waves"))
	for _i in 900:
		mech.call("_physics_process", DT)
		if int(mech.get("waves")) > w_r:
			break
	_check(str(mech.get("pattern")) == "checker", "fúria devia trocar para o xadrez: %s" % mech.get("pattern"))
	# Ciclo sozinho: ondas se sucedem.
	var w0 := int(mech.get("waves"))
	_tick(mech, 30.0)
	_check(int(mech.get("waves")) >= w0 + 3, "ciclo: %d ondas em 30 s" % (int(mech.get("waves")) - w0))
	arena.free()
	ArenaGrid.close()


func _tick(mech: Node, secs: float) -> void:
	for _i in int(secs * 60.0):
		mech.call("_physics_process", DT)


func _coil(arena: GymArena, side: int) -> ArenaBlock:
	for b in arena.blocks:
		if b.style == "coil" and signf(b.global_position.x - arena.center.x) == float(side):
			return b
	return null


func _first_in_col(mech: Node, n: int, c: int) -> int:
	for r in n:
		if int(mech.call("plate_state", r * n + c)) >= 0:
			return r * n + c
	return -1


## Descargas em ordem de coluna (cols) ou de linha (rows), crescente ou decrescente; o mesmo grupo junto.
func _order(mech: Node, n: int, cols: bool, rev: bool) -> bool:
	var last := -1.0
	for k in n:
		var g := (n - 1 - k) if rev else k
		var tg := -1.0
		for j in n:
			var i := (j * n + g) if cols else (g * n + j)
			if int(mech.call("plate_state", i)) < 0:
				continue
			var tz := float(mech.call("zapped_at", i))
			if tz < 0.0:
				return false
			if tg < 0.0:
				tg = tz
			elif absf(tz - tg) > 0.02:
				return false
		if tg < 0.0:
			continue
		if tg <= last:
			return false
		last = tg
	return true


func _enc(st: PackedVector4Array, i: int) -> float:
	var v := st[i / 4]
	return [v.x, v.y, v.z, v.w][i % 4]


func _panel() -> void:
	_map.call("open_region", "kanto")
	_map.call("select_site", SITE)
	var info := str((_map.get("_p_info") as Label).text)
	_check(info.contains("Duração: 8 min de horda + luta contra Lt. Surge") and info.contains("Tipo do líder: Elétrico")
		and info.contains("Equipe: Voltorb, Pikachu e Raichu (ás)") and info.contains("Dica: golpes de Terra")
		and info.contains("Arena: Bobinas e transformadores") and info.contains("Insígnia do Trovão: +8% no dano de golpes de Elétrico"), "painel de Vermilion: %s" % info)
	_check(not (_map.get("_p_note") as Label).visible, "Vermilion não devia mostrar o aviso de prévia")
	var reward := str((_map.get("_p_reward") as Label).text)
	_check(reward.contains("Insígnia do Trovão") and reward.contains("Bola Elétrica") and reward.contains("1000 moedas"), "recompensa no painel: %s" % reward)
	# Fatia K5g: os 8 ginásios têm luta; o aviso de prévia segue só nos locais especiais sem final próprio (Monte Lua).
	_map.call("select_site", "cerulean_cave")
	_check((_map.get("_p_note") as Label).visible and str((_map.get("_p_info") as Label).text).contains("15 min + Mewtwo"), "Caverna Cerúlea (sem final próprio até a K7) ainda com o aviso de prévia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5b_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
