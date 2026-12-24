extends SceneTree

## Regiões, K0 (plano docs/plans/2026-12-09-kanto.md): dados e progresso, sem UI.
## Uso: godot --headless --path . --script res://tools/check_regions_k0.gd
## Confere: data/regions.json vira estruturas tipadas (Kanto, 14 locais na ordem e com a ameaça e o tipo do plano, 8
## ginásios com líder, insígnia e equipe da tabela, rotas válidas); regras de abertura (Floresta abre tudo; Viridian
## exige as outras 7 insígnias; Caverna Cerúlea as 8; ordem livre); record_win (melhor dificuldade, contagem,
## insígnia só no ginásio e uma vez, a insígnia vale em qualquer dificuldade); save novo com `regions` vazio; ida e
## volta pelo JSON; save antigo sem o campo abre e começa do zero; saneamento do que veio estragado; termômetro.

const ORDER: Array[String] = ["viridian_forest", "pewter_gym", "mt_moon", "cerulean_gym", "vermilion_gym", "rocket_hideout",
	"celadon_gym", "pokemon_tower", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym", "cerulean_cave", "elite_four"]
const THREAT: Array[float] = [0.85, 0.90, 0.95, 1.00, 1.05, 1.10, 1.12, 1.15, 1.18, 1.22, 1.26, 1.30, 1.35, 1.40]
const KINDS: Array[String] = ["special", "gym", "special", "gym", "gym", "special", "gym", "special", "gym", "gym", "gym", "gym", "final", "league"]
## Plano de Kanto, tabela "Ginásios" (equipes aprovadas pelo dono).
const TEAMS := {
	"pewter_gym": ["Brock", "rock", [74, 95, 141]],
	"cerulean_gym": ["Misty", "water", [54, 121, 130]],
	"vermilion_gym": ["Lt. Surge", "electric", [100, 25, 26]],
	"celadon_gym": ["Erika", "grass", [114, 71, 45]],
	"fuchsia_gym": ["Koga", "poison", [109, 49, 89, 110]],
	"saffron_gym": ["Sabrina", "psychic", [64, 122, 49, 65]],
	"cinnabar_gym": ["Blaine", "fire", [58, 77, 78, 59]],
	"viridian_gym": ["Giovanni", "ground", [111, 51, 31, 34, 112]],
}

var _fail := ""


func _initialize() -> void:
	var save: Node = root.get_node("SaveGame")
	_check_data()
	# Save novo: campo aditivo vazio; tudo fechado menos a Floresta.
	var fresh: Dictionary = save.call("new_save")
	_check(fresh.get("regions") is Dictionary and (fresh["regions"] as Dictionary).is_empty(), "save novo sem regions vazio")
	var d: Dictionary = save.call("migrate", save.call("new_save"))
	_check(Regions.region_open(d, "kanto") and not Regions.region_open(d, "johto"), "Kanto aberta, Johto fechada até o final de Kanto")
	for id in ORDER:
		var reason := Regions.lock_reason(d, id)
		_check((reason == "") == (id == "viridian_forest"), "save novo: %s '%s'" % [id, reason])
	_check(Regions.lock_reason(d, "pewter_gym").contains("Floresta de Viridian"), "motivo cita a Floresta: %s" % Regions.lock_reason(d, "pewter_gym"))
	# Derrota não grava nada (quem chama só grava vitória); a Floresta abre só Pewter (cadeia dos ginásios).
	var r := Regions.record_win(d, "viridian_forest", "easy", 1000)
	_check(bool(r["first"]) and bool(r["best_up"]) and str(r["badge"]) == "", "1ª vitória da Floresta: %s" % [r])
	for id in ORDER:
		var open_now := Regions.is_open(d, id)
		_check(open_now == (id == "viridian_forest" or id == "pewter_gym"), "depois da Floresta: %s aberto=%s" % [id, open_now])
	_check(Regions.lock_reason(d, "cerulean_gym").contains("Pewter"), "motivo de Cerulean cita Pewter: %s" % Regions.lock_reason(d, "cerulean_gym"))
	# Cadeia de Kanto: cada local abre ao vencer o da tabela; os opcionais não travam ninguém.
	var chain := {"pewter_gym": ["mt_moon", "cerulean_gym"], "cerulean_gym": ["vermilion_gym"], "vermilion_gym": ["pokemon_tower", "celadon_gym"],
		"celadon_gym": ["rocket_hideout", "fuchsia_gym"], "fuchsia_gym": ["saffron_gym"], "saffron_gym": ["cinnabar_gym"]}
	var probe: Dictionary = save.call("migrate", save.call("new_save"))
	Regions.record_win(probe, "viridian_forest", "normal", 1)
	for from: String in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym"]:
		var targets: Array = chain[from]
		for opens: String in targets:
			_check(not Regions.is_open(probe, opens), "antes de vencer %s, %s fechado" % [from, opens])
		Regions.record_win(probe, from, "normal", 2)
		for opens: String in targets:
			_check(Regions.is_open(probe, opens), "vencer %s abre %s" % [from, opens])
	_check(not Regions.is_open(probe, "viridian_gym"), "Viridian segue fechado: cinnabar e 7 insígnias")
	_check(Regions.lock_reason(d, "viridian_gym") == "Exige 7 insígnias (você tem 0).", "motivo Viridian: %s" % Regions.lock_reason(d, "viridian_gym"))
	# Ginásio: insígnia em qualquer dificuldade, só uma vez; repetir sobe a melhor dificuldade e conta.
	r = Regions.record_win(d, "cinnabar_gym", "easy", 2000)
	_check(str(r["badge"]) == "Insígnia do Vulcão" and Regions.has_badge(d, "kanto", "fire"), "insígnia no Fácil: %s" % [r])
	r = Regions.record_win(d, "cinnabar_gym", "hard", 3000)
	_check(not bool(r["first"]) and bool(r["best_up"]) and str(r["badge"]) == "", "repetir no Difícil: %s" % [r])
	r = Regions.record_win(d, "cinnabar_gym", "normal", 4000)
	_check(not bool(r["best_up"]) and Regions.site_best(d, "cinnabar_gym") == 2, "Normal depois do Difícil não baixa: %d" % Regions.site_best(d, "cinnabar_gym"))
	var e: Dictionary = (((d["regions"] as Dictionary)["kanto"] as Dictionary)["sites"] as Dictionary)["cinnabar_gym"]
	_check(int(e["wins"]) == 3 and int(e["at"]) == 2000, "registro do local: %s" % [e])
	_check(int((((d["regions"] as Dictionary)["kanto"] as Dictionary)["badges"] as Dictionary)["fire"]["mode"]) == 0, "insígnia guarda a dificuldade da 1ª")
	_check(Regions.badge_count(d, "kanto") == 1 and Regions.badge_total(d) == 1, "1 insígnia")
	# Especial não dá insígnia.
	r = Regions.record_win(d, "mt_moon", "normal", 5000)
	_check(str(r["badge"]) == "" and Regions.badge_count(d, "kanto") == 1, "especial sem insígnia")
	# 7 insígnias abrem Viridian; a 8ª (Viridian) abre a Caverna.
	for id in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym"]:
		Regions.record_win(d, id, "normal", 6000)
	_check(not Regions.is_open(d, "viridian_gym"), "6 insígnias ainda não abrem Viridian")
	Regions.record_win(d, "saffron_gym", "normal", 7000)
	_check(Regions.is_open(d, "viridian_gym") and not Regions.is_open(d, "cerulean_cave"), "7 insígnias: Viridian sim, Caverna não")
	_check(Regions.lock_reason(d, "cerulean_cave") == "Exige 8 insígnias (você tem 7).", "motivo Caverna: %s" % Regions.lock_reason(d, "cerulean_cave"))
	Regions.record_win(d, "viridian_gym", "hard", 8000)
	_check(Regions.is_open(d, "cerulean_cave") and Regions.badge_count(d, "kanto") == 8, "8 insígnias abrem a Caverna")
	_check(Regions.sites_won(d, "kanto") == 10, "10 locais vencidos: %d" % Regions.sites_won(d, "kanto"))
	_check(Regions.record_win(d, "nada", "easy", 1).is_empty(), "local desconhecido não grava")
	# Ida e volta pelo JSON (como o arquivo).
	var back: Dictionary = save.call("migrate", save.call("_normalize", JSON.parse_string(JSON.stringify(d))))
	_check(Regions.badge_count(back, "kanto") == 8 and Regions.sites_won(back, "kanto") == 10, "JSON ida e volta")
	_check(Regions.site_best(back, "cinnabar_gym") == 2 and Regions.site_best(back, "viridian_forest") == 0, "JSON melhores")
	_check(back["regions"] == d["regions"], "JSON igual: %s" % [back["regions"]])
	# Save antigo (sem o campo, como os de antes de K0, e um com regionUnlock do web): abre e começa do zero.
	var old := {"v": 4, "created": 1, "owned": {"4": {"at": 1}}, "partner": 4, "coins": 321, "pdiff": {"4": 2}, "regionUnlock": 3}
	var o: Dictionary = save.call("migrate", old)
	_check(int(o["coins"]) == 321 and int(o["regionUnlock"]) == 3, "save antigo preservado")
	_check(o["regions"] is Dictionary and (o["regions"] as Dictionary).is_empty(), "save antigo ganha regions vazio")
	_check(Regions.is_open(o, "viridian_forest") and not Regions.is_open(o, "pewter_gym") and Regions.badge_total(o) == 0, "save antigo começa do zero")
	# Saneamento do que veio estragado; região e local desconhecidos ficam.
	var dirty := {"v": 4, "created": 1, "owned": {"4": {"at": 1}}, "partner": 4, "regions": {"kanto": {"sites": {
		"viridian_forest": {"best": 9, "wins": 0}, "pewter_gym": "ruim", "futuro": {"best": 1, "wins": 2, "at": 5}}, "badges": {"rock": {"at": 3, "mode": -4}, "water": 7}},
		"johto": {"sites": {}, "badges": {}}, "lixo": 3}}
	var m: Dictionary = save.call("migrate", dirty)
	var mk: Dictionary = (m["regions"] as Dictionary)["kanto"]
	_check(Regions.site_best(m, "viridian_forest") == 2 and int(((mk["sites"] as Dictionary)["viridian_forest"] as Dictionary)["wins"]) == 1, "saneia best/wins: %s" % [mk])
	_check(not (mk["sites"] as Dictionary).has("pewter_gym") and (mk["sites"] as Dictionary).has("futuro"), "tira o ruim, mantém o desconhecido")
	_check((mk["badges"] as Dictionary).keys() == ["rock"] and int((mk["badges"] as Dictionary)["rock"]["mode"]) == 0, "saneia insígnias: %s" % [mk["badges"]])
	_check((m["regions"] as Dictionary).has("johto") and not (m["regions"] as Dictionary).has("lixo"), "regiões: %s" % [(m["regions"] as Dictionary).keys()])
	_check(Regions.badge_count(m, "kanto") == 1, "insígnia saneada conta")
	var broken: Dictionary = save.call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4, "regions": [1, 2]})
	_check(broken["regions"] is Dictionary and (broken["regions"] as Dictionary).is_empty(), "regions que não é dicionário volta vazio")
	_check_power()
	if _fail == "":
		print("check_regions_k0: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)


func _check_data() -> void:
	Regions.ensure()
	_check(Regions.regions.size() == 2, "Kanto e Johto: %d" % Regions.regions.size())
	var k := Regions.region("kanto")
	_check(k != null and k.gen == 1 and k.name == "Kanto" and k.final_site == "cerulean_cave", "Kanto")
	if k == null:
		return
	_check(k.sites.size() == 18 and k.gyms() == 8, "14 locais, 4 secretos e 8 ginásios: %d %d" % [k.sites.size(), k.gyms()])
	for i in ORDER.size():
		var s := k.sites[i]
		_check(s.id == ORDER[i] and s.order == i + 1, "ordem %d: %s" % [i, s.id])
		_check(is_equal_approx(s.threat, THREAT[i]), "ameaça de %s: %f" % [s.id, s.threat])
		_check(s.kind == KINDS[i], "tipo de %s: %s" % [s.id, s.kind])
		_check(s.name != "" and s.theme != "" and s.reward != "" and not s.types.is_empty() and s.duration_s > 0, "campos de %s" % s.id)
		_check(Rect2(Vector2.ZERO, k.map_size).has_point(s.pos), "%s fora do mapa" % s.id)
		# A Caverna Cerúlea (final) passou de 15 min a 11 min na fatia K7.
		var dur := 660 if s.kind == "final" else (480 if s.kind == "gym" else 600)
		_check(s.duration_s == dur, "duração de %s: %d" % [s.id, s.duration_s])
		if TEAMS.has(s.id):
			var t: Array = TEAMS[s.id]
			_check(s.leader == str(t[0]) and s.badge_type == str(t[1]) and Array(s.team) == t[2] and s.badge_name != "" and s.arena != "",
				"ginásio %s: %s %s %s" % [s.id, s.leader, s.badge_type, s.team])
			_check(Stats.mon_of(s.team[s.team.size() - 1]).size() > 0, "ás de %s existe na Pokédex" % s.id)
		else:
			_check(s.leader == "" and s.team.is_empty(), "%s não é ginásio" % s.id)
	_check(Regions.site("cerulean_cave").boss_name == "Mewtwo" and Regions.site("cerulean_cave").req_badges == 8, "Caverna: Mewtwo, 8 insígnias")
	_check(Regions.site("viridian_gym").req_badges == 7, "Viridian: 7 insígnias")
	_check(k.links.size() >= k.sites.size() - 1, "rotas: %d" % k.links.size())
	# Todo local alcançável pelas rotas a partir da Floresta (o mapa é ligado).
	var seen := {0: true}
	var grew := true
	while grew:
		grew = false
		for l in k.links:
			if seen.has(l.x) != seen.has(l.y):
				seen[l.x] = true
				seen[l.y] = true
				grew = true
	_check(seen.size() == k.sites.size(), "mapa desconexo: %d" % seen.size())
	_check(is_equal_approx(Regions.threat_of("mt_moon"), 0.95) and is_equal_approx(Regions.threat_of(""), 1.0), "threat_of")
	_check(Regions.upcoming.size() == 7 and int(Regions.upcoming[0][0]) == 3, "regiões que virão")


func _check_power() -> void:
	# Fórmula de data/regions.json: base 100 + 0,5/ponto + 1,5/nível de maestria + 4/insígnia; recomendado 100 · ameaça² · modo.
	_check(Regions.player_power(0, 0, 0) == 100, "poder base")
	_check(Regions.player_power(20, 10, 3) == 100 + 10 + 15 + 12, "poder somado: %d" % Regions.player_power(20, 10, 3))
	_check(Regions.recommended_power("viridian_forest", "normal") == roundi(100.0 * 0.85 * 0.85 * 1.15), "recomendado Floresta")
	_check(Regions.recommended_power("cerulean_cave", "hard") > Regions.recommended_power("cerulean_cave", "normal"), "Difícil pede mais")
	_check(Regions.recommended_power("cerulean_cave", "easy") < Regions.recommended_power("cerulean_cave", "normal"), "Fácil pede menos")
	_check(Regions.verdict(100, Regions.recommended_power("viridian_forest", "normal")) == Regions.COMFORTABLE, "jogador novo tranquilo na Floresta")
	_check(Regions.verdict(100, Regions.recommended_power("cerulean_cave", "normal")) == Regions.RISKY, "jogador novo arriscado na Caverna")
	_check(Regions.verdict(100, 105) == Regions.EVEN, "equilibrado")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
