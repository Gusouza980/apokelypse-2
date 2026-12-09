extends SceneTree

## Maestria (plano 2026-12-09-maestria): os dados de data/mastery.json estão inteiros e o teto de poder vale.
## - 30 níveis, temáticos só nos níveis 10/20/30, 3 temáticos por tipo e só chaves que Mastery.apply conhece;
## - todo tipo tem ao menos um temático de dano direto (DAMAGE_KEYS);
## - com tudo no nível 30, o fator de ataque estimado (Mastery.power) de qualquer Pokémon (um ou dois tipos) fica
##   abaixo de power_cap.offense, e entre os 18 tipos puros a diferença fica abaixo de power_cap.spread;
## - imprime a tabela por tipo e a conta do web (mastery.js com pa ≈ 1) para o plano.

const KEYS := ["hp_add", "cd_normal", "dmg_normal", "burn_dmg", "burn_cd", "soak_dur", "soak_hit", "leech_dmg", "leech_heal",
	"para_stun", "crit_electric", "cold_freeze", "brittle_add", "vuln_mul", "reach_add", "poison_dmg", "poison_dur",
	"root_mul", "guard_add", "spd_add", "blind_mul", "reso_mul", "conf_dur", "infest_spread", "infest_time",
	"shat_share", "shat_cap", "ghost_dot", "crit_ghost", "dragon_k", "wound_add", "crit_dark", "fear_dur", "magnet_mul",
	"weak_mul", "regen_add", "para_hit", "cold_hit", "blind_hit", "dark_hit", "break_hit", "weak_hit"]
## Temáticos que aumentam o dano dos golpes (ou do estado) do tipo: todo tipo precisa de ao menos um (ajuste
## pós-aprovação do plano de maestria).
const DAMAGE_KEYS := ["dmg_normal", "burn_dmg", "soak_hit", "leech_dmg", "para_hit", "cold_hit", "brittle_add", "vuln_mul",
	"poison_dmg", "root_mul", "blind_hit", "reso_mul", "infest_spread", "shat_share", "shat_cap", "ghost_dot", "dragon_k",
	"dark_hit", "break_hit", "magnet_mul", "weak_hit"]

func _fail(msg: String) -> void:
	push_error(msg)
	quit(1)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var d := Mastery.data()
	var levels: Array = d["levels"]
	if levels.size() != Mastery.max_level:
		return _fail("níveis: %d" % levels.size())
	for n in range(1, levels.size() + 1):
		if Mastery.is_theme(n) != (n % 10 == 0):
			return _fail("temático no nível %d" % n)
	var types: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions.json"))["types"]
	if types != Array(Mastery.TYPES):
		return _fail("Mastery.TYPES difere de missions.json")
	var themes: Dictionary = d["themes"]
	for t in Mastery.TYPES:
		if not themes.has(t) or (themes[t]["tiers"] as Array).size() != 3:
			return _fail("temáticos de %s" % t)
		for tier: Dictionary in themes[t]["tiers"]:
			if not KEYS.has(str(tier["key"])) or float(tier["add"]) <= 0.0 or str(tier["text"]) == "":
				return _fail("temático ruim em %s: %s" % [t, str(tier)])
		var direct := false
		for tier: Dictionary in themes[t]["tiers"]:
			direct = direct or DAMAGE_KEYS.has(str(tier["key"]))
		if not direct:
			return _fail("%s sem temático de dano direto" % t)
		if not (d["weak_to"] as Dictionary).has(t):
			return _fail("weak_to sem %s" % t)
	for key: String in Mastery.STATE_HIT_KEYS.keys():
		if not KEYS.has(key) or not DAMAGE_KEYS.has(key):
			return _fail("state_hit sem chave %s" % key)
	for pair: Array in [[Mastery.FIRE, "fire"], [Mastery.ELECTRIC, "electric"], [Mastery.ICE, "ice"], [Mastery.FLYING, "flying"],
			[Mastery.DARK, "dark"], [Mastery.STEEL, "steel"], [Mastery.FAIRY, "fairy"]]:
		if Mastery.TYPES[int(pair[0])] != str(pair[1]):
			return _fail("índice de %s errado em Mastery" % pair[1])
	var cap: Dictionary = d["power_cap"]
	var lo := 9.0
	var hi := 0.0
	var lines: Array[String] = []
	for t in Mastery.TYPES:
		var p := Mastery.power([t], {t: 30})
		var off := float(p["offense"])
		lo = minf(lo, off)
		hi = maxf(hi, off)
		lines.append("%s %.3f def %.3f" % [t, off, float(p["defense"])])
		if off > float(cap["offense"]):
			return _fail("%s passa do teto: %.3f" % [t, off])
	var worst := ""
	var worst_off := 0.0
	for a in Mastery.TYPES:
		for b in Mastery.TYPES:
			if a == b:
				continue
			var p := Mastery.power([a, b], {a: 30, b: 30})
			if float(p["offense"]) > worst_off:
				worst_off = float(p["offense"])
				worst = "%s/%s" % [a, b]
	if worst_off > float(cap["offense"]):
		return _fail("dois tipos passam do teto: %s %.3f" % [worst, worst_off])
	if hi - lo > float(cap["spread"]):
		return _fail("diferença entre tipos %.3f > %.3f" % [hi - lo, float(cap["spread"])])
	# Web (mastery.js, nível 30 num tipo só): pa +0,9 de base com pa ≈ 1 (×1,9), +19% de dano, +3% crítico, −3% recarga.
	var web := 1.9 * 1.19 * (1.0 + 0.03 * 0.5) / 0.97
	print("MASTERY_POWER " + " | ".join(lines))
	print("MASTERY_POWER puros %.3f a %.3f; dois tipos no máximo %s %.3f; web ≈ %.3f" % [lo, hi, worst, worst_off, web])
	print("MASTERY_POWER_OK")
	quit()
