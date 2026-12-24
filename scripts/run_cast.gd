class_name RunCast
extends RefCounted

## Elenco de inimigos da run (plano horda-variada, T1): 6 tramos de força que entram com o tempo, 10 espécies por
## tramo sorteadas com seed entre os Pokémon da região (não lendários), stats do tramo ajustados à espécie, sacola
## de spawn por tempo e escala de vida/dano/velocidade ao longo da partida. Números em data/enemies.json (origem no
## web: js/data/enemies.js e js/systems/spawner.js). O `HordeSystem` recebe `defs` (set_cast) e o `EasyPhase` sorteia
## a espécie e aplica os fatores de escala no nascimento. Nada aqui roda por entidade por tick.

const DATA_PATH := "res://data/enemies.json"
const DEX_PATH := "res://data/pokedex.json"
const SHEETS_PATH := "res://data/sprites_meta.json"
const HOVERS_PATH := "res://data/hovers.json"
const EVO_PATH := "res://data/evo.json"
var tier_from := PackedFloat32Array()
var tier_count := 0
## Espécies do elenco, na ordem dos tramos: o índice é o `sid` da horda.
var defs: Array[Dictionary] = []
## Tramo de cada espécie (índice = sid).
var species_tier := PackedInt32Array()
## Como a espécie entra na sacola: normal, apoio (peso × papéis × modo) ou nunca (a cria do invocador).
var species_bag := PackedInt32Array()
## Peso extra de cada espécie na sacola (viés do tema do local, SiteTheme.cast_weight; 1 sem viés).
var species_weight := PackedFloat32Array()
## Espécie do enxame do local (Colmeia e final da Floresta; fora da sacola), -1 se o local não tem enxame.
var swarm_sid := -1
## Uma sacola por onda da Liga. Os sprites das quatro câmaras entram no mesmo atlas ao carregar a run.
var _league_bags: Array[PackedInt32Array] = []
var _league_bag := -1
const BAG_NORMAL := 0
const BAG_SUPPORT := 1
const BAG_NEVER := 2
var support_extra := 0
var support_mul := 1.0
## Rampa da dificuldade (desvio do web, data/difficulty.json wild.ramp; só o Fácil tem): vida e dano dos inimigos nascem
## com este fator e sobem linearmente até 1 em `_ramp_secs`. Com `_ramp_secs` 0 o fator é sempre 1.
## Ameaça do local (roll): multiplica vida e dano de toda a horda, elites e brilhantes (que nascem por hp_mul/dmg_mul).
var threat := 1.0
var _ramp_hp := 1.0
var _ramp_dmg := 1.0
var _ramp_secs := 0.0
## × vida e dano da horda pela dificuldade (data/difficulty.json wild.hp/dmg), junto com a ameaça.
var _mode_hp := 1.0
var _mode_dmg := 1.0

## Números dos comportamentos (data/enemies.json "behaviors"), lidos pelo HordeSystem em set_cast.
var behaviors: Dictionary
var _cfg: Dictionary
var _evo: Dictionary
var _old_after := 0.0
var _w_new := 0
var _w_old := 0
var _hp_div := 0.0
var _dmg_div := 0.0
var _spd_div := 0.0
var _spd_cap := 0.0
var _hp_base := 0.0
var _hp_add_max := 0.0
var _hp_k_div := 0.0
var _dmg_base := 0.0
var _dmg_add_max := 0.0
var _dmg_k_div := 0.0
var _xp_k := 0.0
var _miles := PackedFloat32Array() # pares (tempo, fator)


## Sorteia o elenco da run. `region_gen`: geração da região (Kanto = 1); -1 usa a de data/enemies.json. `mode`
## ("easy", "normal", "hard") lê data/difficulty.json: apoios, rampa e × vida/dano da horda (plano dificuldades).
## `site_threat`: ameaça do local do mapa regional (data/regions.json; plano kanto, K1), × vida e dano no nascimento.
## `theme`: tema do local (SiteTheme, plano kanto K2): viés de tipos (cota por tramo, como o pickQuota do web), peso
## extra na sacola e a espécie do enxame. Null ou sem tipos = o sorteio de sempre (mesma sequência do `rng`).
static func roll(rng: RandomNumberGenerator, region_gen: int = -1, mode: String = "normal", site_threat: float = 1.0, theme: SiteTheme = null) -> RunCast:
	var cast := RunCast.new()
	cast._read_config()
	cast._read_mode(mode)
	cast.threat = site_threat
	cast._roll(rng, region_gen, theme)
	return cast


## Espécie (sid) que nasce no segundo `t`: cada espécie dos tramos já abertos pesa `weight_new`, e `weight_old` quando
## o tramo abriu há mais de `old_after` s.
func pick(t: float, rng: RandomNumberGenerator) -> int:
	if _league_bag >= 0:
		var bag := _league_bags[_league_bag]
		return bag[rng.randi() % bag.size()]
	var total := 0
	for sid in defs.size():
		total += _weight(sid, t)
	if total <= 0:
		return 0
	var r := rng.randi() % total
	for sid in defs.size():
		r -= _weight(sid, t)
		if r < 0:
			return sid
	return 0


## Fator da vida no nascimento: scale(t) × hpK(t) × picos de vida (spawner.js:28-47 e enemies.js:297).
func hp_mul(t: float) -> float:
	return (1.0 + t / _hp_div) * (_hp_base + minf(_hp_add_max, t / _hp_k_div)) * _milestone(t) * _ramp(_ramp_hp, t) * threat * _mode_hp


## Só o `scale(t)` do dano (e a rampa do Fácil), sem o dmgK: o que a cria do invocador herda (enemy.js: sc.dmg).
func scale_dmg(t: float) -> float:
	return (1.0 + t / _dmg_div) * _ramp(_ramp_dmg, t) * threat * _mode_dmg


## Fator do dano no nascimento: scale(t) × dmgK(t).
func dmg_mul(t: float) -> float:
	return (1.0 + t / _dmg_div) * (_dmg_base + minf(_dmg_add_max, t / _dmg_k_div)) * _ramp(_ramp_dmg, t) * threat * _mode_dmg


## Fator da velocidade no nascimento: scale(t).
## Fator da rampa do Fácil no segundo `t`: de `start` até 1 em `_ramp_secs` (sempre 1 fora do Fácil).
func _ramp(start: float, t: float) -> float:
	if _ramp_secs <= 0.0:
		return 1.0
	return lerpf(start, 1.0, clampf(t / _ramp_secs, 0.0, 1.0))


func spd_mul(t: float) -> float:
	return 1.0 + minf(_spd_cap, t / _spd_div)


## Tramo que vale no segundo `t`.
func tier_at(t: float) -> int:
	var ti := 0
	for i in tier_count:
		if t >= tier_from[i]:
			ti = i
	return ti


## Salões da Estrada Vitória: as espécies dos tipos `types` pesam `k` vezes mais, e as outras `off`, na sacola.
func favor(types: Array, k: float, off: float) -> void:
	for sid in defs.size():
		species_weight[sid] = k if _has(Stats.mon_of(int(defs[sid]["dex"])).get("types", []), types) else off


func _weight(sid: int, t: float) -> int:
	var from := tier_from[species_tier[sid]]
	if t < from or species_bag[sid] == BAG_NEVER:
		return 0
	var w := _w_old if t - from > _old_after else _w_new
	if species_weight[sid] != 1.0:
		w = roundi(float(w) * species_weight[sid])
	if species_bag[sid] == BAG_SUPPORT:
		# Apoio: peso × (1 + papéis extras) × modo, nunca abaixo de 1 (enemies.js:339-348).
		var sup := float(1 + support_extra) * support_mul
		return maxi(1 if sup > 0.0 else 0, roundi(float(w) * sup))
	return w


## Papel extra para um nascimento comum no segundo `t` (spawner.js:196-216), ou "" se não há. `alive`: quantos vivos
## de cada papel (shielder, summoner, runner, bomber) para os tetos. Dois sorteios, um de apoio e um dos outros.
func wild_role(t: float, rng: RandomNumberGenerator, alive: Dictionary) -> String:
	var roles: Dictionary = behaviors["roles"]
	if t < float(roles["from"]):
		return ""
	var caps: Dictionary = roles["caps"]
	var sup: Array = []
	for id: String in roles["support"]:
		if int(alive.get(id, 0)) < int(caps[id]):
			sup.append(id)
	var oth: Array = []
	for id: String in roles["other"]:
		if int(alive.get(id, 0)) < int(caps[id]):
			oth.append(id)
	var p := float(roles["p"])
	var hit_sup := not sup.is_empty() and rng.randf() < p * support_mul
	var hit_oth := not oth.is_empty() and rng.randf() < p
	if hit_sup and hit_oth:
		return str(sup[rng.randi() % sup.size()] if rng.randf() < 0.5 else oth[rng.randi() % oth.size()])
	if hit_sup:
		return str(sup[rng.randi() % sup.size()])
	if hit_oth:
		return str(oth[rng.randi() % oth.size()])
	return ""


func _milestone(t: float) -> float:
	var n := _miles.size() / 2
	if t < _miles[0]:
		return 1.0
	if t >= _miles[(n - 1) * 2]:
		return _miles[(n - 1) * 2 + 1]
	for i in n:
		if t < _miles[i * 2]:
			var lo_t := _miles[(i - 1) * 2] if i > 0 else 0.0
			var lo_v := _miles[(i - 1) * 2 + 1] if i > 0 else 1.0
			var f := (t - lo_t) / (_miles[i * 2] - lo_t)
			return lo_v + (_miles[i * 2 + 1] - lo_v) * f
	return _miles[(n - 1) * 2 + 1]


func _read_mode(mode: String) -> void:
	var d := Difficulty.of(mode)
	support_extra = d.support_extra
	support_mul = d.support_mul
	_ramp_hp = d.ramp_hp
	_ramp_dmg = d.ramp_dmg
	_ramp_secs = d.ramp_secs
	_mode_hp = d.wild_hp
	_mode_dmg = d.wild_dmg


func _read_config() -> void:
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	behaviors = _cfg["behaviors"]
	var bag: Dictionary = _cfg["bag"]
	_w_new = int(bag["weight_new"])
	_w_old = int(bag["weight_old"])
	_old_after = float(bag["old_after"])
	var scale: Dictionary = _cfg["scale"]
	_hp_div = float(scale["hp_div"])
	_dmg_div = float(scale["dmg_div"])
	_spd_div = float(scale["spd_div"])
	_spd_cap = float(scale["spd_cap"])
	var k: Dictionary = _cfg["spawn_k"]
	_hp_base = float(k["hp_base"])
	_hp_add_max = float(k["hp_add_max"])
	_hp_k_div = float(k["hp_div"])
	_dmg_base = float(k["dmg_base"])
	_dmg_add_max = float(k["dmg_add_max"])
	_dmg_k_div = float(k["dmg_div"])
	_xp_k = float(k["xp_k"])
	for pair: Array in _cfg["hp_milestones"]:
		_miles.append(float(pair[0]))
		_miles.append(float(pair[1]))


func _roll(rng: RandomNumberGenerator, region_gen: int, theme: SiteTheme) -> void:
	var gens := PackedInt32Array([int(_cfg["region_gen"]) if region_gen < 0 else region_gen])
	if theme != null and not theme.cast_gens.is_empty():
		gens = theme.cast_gens
	var dex_list: Array = JSON.parse_string(FileAccess.get_file_as_string(DEX_PATH))
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEETS_PATH))
	var dex_by := {}
	for p: Dictionary in dex_list:
		dex_by[int(p["dex"])] = p
	_evo = JSON.parse_string(FileAccess.get_file_as_string(EVO_PATH))
	var hovers := {}
	for dex: Variant in (JSON.parse_string(FileAccess.get_file_as_string(HOVERS_PATH)) as Dictionary)["dex"]:
		hovers[int(dex)] = true
	var tiers: Array = _cfg["tiers"]
	tier_count = tiers.size()
	if theme != null and theme.finale == SiteTheme.FINALE_LEAGUE:
		_roll_league(tiers, dex_by, sheets, hovers)
		return
	var size := int(_cfg["cast_size"])
	for ti in tier_count:
		var tier: Dictionary = tiers[ti]
		# Tema com elenco de alto nível (Caverna Cerúlea, fatia K7): os tramos chegam antes (cast.tier_k < 1).
		tier_from.append(float(tier["from"]) * (theme.cast_tier_k if theme != null else 1.0))
		var pool := _candidates(dex_list, sheets, gens, float(tier["bst_lo"]), float(tier["bst_hi"]))
		if ti == 0:
			var plain: Array = _cfg["plain_behaviors"]
			pool = pool.filter(func(p: Dictionary) -> bool: return plain.has(behavior_of(p)))
		var entries: Array = []
		var picked := _pick_quota(pool, size, rng, theme) if theme != null and not theme.cast_types.is_empty() else _pick_n(pool, size, rng)
		if theme != null and not theme.cast_stars.is_empty():
			_seat_stars(picked, dex_by, sheets, theme, float(tier["bst_lo"]), float(tier["bst_hi"]))
		for p: Dictionary in picked:
			entries.append(p.duplicate())
		_stamp_roles(entries, rng, theme)
		for p: Dictionary in entries:
			# Sem curandeiros por ora (enemies.js:151, NO_HEAL): o papel ocupa a vaga e a espécie nunca nasce.
			if str(p.get("role", "")) == "healer":
				continue
			var def := _def_for(p, tier, sheets, hovers, ti)
			defs.append(def)
			species_tier.append(ti)
			species_bag.append(BAG_SUPPORT if def["behavior"] in ["shielder", "summoner"] else BAG_NORMAL)
			species_weight.append(theme.weight_of(p["types"]) * theme.star_weight(int(p["dex"])) if theme != null else 1.0)
	# A cria de cada invocador é uma espécie à parte (a folha da forma básica), fora da sacola, com os stats do
	# invocador: o nascimento aplica os fatores da cria (vida 0,35, dano 0,6, velocidade 1,1).
	var base_count := defs.size()
	for sid in base_count:
		if defs[sid]["behavior"] != "summoner":
			continue
		var twin: Dictionary = defs[sid].duplicate()
		var root_dex := _minion_dex(int(defs[sid]["dex"]), dex_by, sheets)
		var meta: Dictionary = sheets[str(root_dex)]
		twin["dex"] = root_dex
		twin["name"] = str((dex_by[root_dex] as Dictionary)["name"])
		twin["behavior"] = "chase"
		twin["hovers"] = hovers.has(root_dex)
		var su: Dictionary = behaviors["summoner"]
		twin["xp"] = maxi(1, roundi(float(defs[sid]["xp"]) / _xp_k * float(su["xp"])))
		twin["idle"] = meta["Idle"]
		twin["walk"] = meta["Walk"]
		twin["shoot"] = meta["Shoot"]
		twin["charge"] = meta["Charge"]
		defs[sid]["minion_sid"] = defs.size()
		defs.append(twin)
		species_tier.append(species_tier[sid])
		species_bag.append(BAG_NEVER)
		species_weight.append(1.0)
	# Enxame do local (Colmeia; plano kanto, K2): uma espécie à parte, fora da sacola, que persegue, com os stats do tramo
	# `swarm.tier`. Vem por último, então os sid das outras não mudam; não usa o `rng`.
	var hive := theme.hive_cfg() if theme != null else {}
	if not hive.is_empty():
		var sw: Dictionary = hive["swarm"]
		var sdex := int(sw["dex"])
		if dex_by.has(sdex) and sheets.has(str(sdex)):
			var ti := clampi(int(sw["tier"]), 0, tier_count - 1)
			var def := _def_for(dex_by[sdex], tiers[ti], sheets, hovers, ti)
			def["behavior"] = "chase"
			swarm_sid = defs.size()
			defs.append(def)
			species_tier.append(ti)
			species_bag.append(BAG_NEVER)
			species_weight.append(1.0)


func _roll_league(tiers: Array, dex_by: Dictionary, sheets: Dictionary, hovers: Dictionary) -> void:
	for tier: Dictionary in tiers:
		tier_from.append(float(tier["from"]))
	for g in Gyms.league:
		for i in g.waves.size():
			var ti := g.wave_tiers[i]
			var bag := PackedInt32Array()
			for dex in g.waves[i]:
				bag.append(defs.size())
				defs.append(_def_for(dex_by[dex], tiers[ti], sheets, hovers, ti))
				species_tier.append(ti)
				species_bag.append(BAG_NORMAL)
				species_weight.append(1.0)
			_league_bags.append(bag)
	_league_bag = 0


func set_league_wave(stage: int, wave: int) -> void:
	if _league_bags.is_empty():
		return
	_league_bag = wave
	for i in stage:
		_league_bag += Gyms.league[i].waves.size()


## Papéis do elenco de um tramo (enemies.js:146-190): `1 + extra` apoios distintos em espécies sorteadas e, entre as
## que sobram, o corredor: a mais rápida das que perseguem, investem ou são tanques.
func _stamp_roles(entries: Array, rng: RandomNumberGenerator, theme: SiteTheme = null) -> void:
	var roles: Dictionary = behaviors["roles"]
	var kinds: Array = ["healer", "shielder", "summoner"]
	for i in range(kinds.size() - 1, 0, -1):
		var j := int(rng.randi() % (i + 1))
		var tmp: Variant = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	var used := {}
	for k in mini(int(roles["support_kinds"]), 1 + support_extra):
		var free: Array = []
		for i in entries.size():
			if not used.has(i) and not (theme != null and theme.cast_stars.has(int(entries[i]["dex"]))): # destaque é sempre comum
				free.append(i)
		if free.is_empty():
			break
		var pick: int = free[int(rng.randi() % free.size())]
		used[pick] = true
		(entries[pick] as Dictionary)["role"] = kinds[k]
	var best := -1
	var best_spd := -INF
	for i in entries.size():
		if used.has(i):
			continue
		var b := behavior_of(entries[i])
		if b != "chase" and b != "charger" and b != "tank":
			continue
		var sp := _base_spd(entries[i])
		if sp > best_spd:
			best_spd = sp
			best = i
	if best >= 0:
		(entries[best] as Dictionary)["role"] = "runner"


func _evo_root(dex: int) -> int:
	return int((_evo.get(str(dex), {"root": dex}) as Dictionary)["root"])


## Forma básica de quem invoca (a cria, enemies.js:92-100): a cria da lista fixa, senão a raiz da evolução,
## senão ele mesmo.
func _minion_dex(dex: int, dex_by: Dictionary, sheets: Dictionary) -> int:
	var summon: Dictionary = _cfg["summon_dex"]
	if summon.has(str(dex)) and sheets.has(str(int(summon[str(dex)]))):
		return int(summon[str(dex)])
	var root_dex := _evo_root(dex)
	return root_dex if root_dex != dex and sheets.has(str(root_dex)) and dex_by.has(root_dex) else dex


## Pokémon da região, não lendários, com folha, num intervalo de `bst`. Se a região deixar menos de 4, alarga em 80.
func _candidates(dex_list: Array, sheets: Dictionary, gens: PackedInt32Array, lo: float, hi: float) -> Array:
	var ok := func(p: Dictionary) -> bool:
		return int(p["rarity"]) < 5 and sheets.has(str(int(p["dex"]))) and (gens.has(0) or gens.has(int(p["gen"])))
	var list := dex_list.filter(func(p: Dictionary) -> bool: return ok.call(p) and float(p["bst"]) >= lo and float(p["bst"]) <= hi)
	if not gens.has(0) and list.size() < 4:
		list = dex_list.filter(func(p: Dictionary) -> bool: return ok.call(p) and float(p["bst"]) >= lo - 80.0 and float(p["bst"]) <= hi + 80.0)
	return list


## n espécies com a cota do tema (js/data/enemies.js pickQuota): round(n × quota) do tema e o resto de fora; faltando de
## fora, completa com o tema. Menos de `cast_min` do tema no pool: sorteio uniforme (como o web).
func _pick_quota(pool: Array, n: int, rng: RandomNumberGenerator, theme: SiteTheme) -> Array:
	var inn: Array = []
	var out: Array = []
	for p: Dictionary in pool:
		if theme.matches(p["types"]):
			inn.append(p)
		else:
			out.append(p)
	if inn.size() < theme.cast_min:
		return _pick_n(pool, n, rng)
	var themed := mini(inn.size(), roundi(float(n) * theme.cast_quota))
	var got := _pick_n(inn, themed, rng)
	var rest := _pick_n(out, n - themed, rng)
	got.append_array(rest)
	if got.size() < n:
		var left := inn.filter(func(p: Dictionary) -> bool: return not got.has(p))
		got.append_array(_pick_n(left, n - got.size(), rng))
	return got


## Destaques do local (`cast.stars`): cada um entra no tramo em que o `bst` dele cabe, na vaga do último sorteado comum.
func _seat_stars(picked: Array, dex_by: Dictionary, sheets: Dictionary, theme: SiteTheme, lo: float, hi: float) -> void:
	for dex: int in theme.cast_stars:
		var p: Dictionary = dex_by.get(dex, {})
		if p.is_empty() or not sheets.has(str(dex)) or float(p["bst"]) < lo or float(p["bst"]) > hi or picked.has(p):
			continue
		for i in range(picked.size() - 1, -1, -1):
			if not theme.cast_stars.has(int(picked[i]["dex"])):
				picked[i] = p
				break


## n distintos do pool, sem repetir (sorteio parcial, na ordem do dex para a seed valer).
func _pick_n(pool: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var bag := pool.duplicate()
	var out: Array = []
	for i in mini(n, bag.size()):
		var j := i + int(rng.randi() % (bag.size() - i))
		var tmp: Variant = bag[i]
		bag[i] = bag[j]
		bag[j] = tmp
		out.append(bag[i])
	return out


func _base_hp(p: Dictionary) -> float:
	var s: Dictionary = _cfg["species"]
	return (float(p["hp"]) - float(s["hp_base_sub"])) / float(s["hp_base_div"])


func _base_spd(p: Dictionary) -> float:
	var s: Dictionary = _cfg["species"]
	return (float(p["spd"]) - float(s["spd_base_sub"])) / float(s["spd_base_div"])


## Personalidade pelo tipo e por um hash do dex (enemies.js:60-76).
func behavior_of(p: Dictionary) -> String:
	var s: Dictionary = _cfg["species"]
	var h := PmdHash.unit(int(p["dex"]), int(s["behavior_hash_y"]), int(s["behavior_hash_salt"]))
	var th: Dictionary = s["behavior_h"]
	var types: Array = p["types"]
	if (_cfg["bomber_dex"] as Array).has(int(p["dex"])):
		return "bomber"
	if _has(types, ["electric", "psychic", "dragon", "ice"]) and h < float(th["beamer"]):
		return "beamer"
	if _has(types, ["fire", "ground", "poison"]) and h < float(th["zoner"]):
		return "zoner"
	if _has(types, ["water", "grass", "bug", "fairy"]) and h >= float(th["fan_lo"]) and h < float(th["fan_hi"]):
		return "fan"
	if _has(types, ["fighting", "ground", "normal", "rock"]) and h >= float(th["jumper_lo"]) and h < float(th["jumper_hi"]):
		return "jumper"
	if _has(types, ["psychic", "electric", "ghost", "fairy"]) and h < float(th["ranged_a"]):
		return "ranged"
	if _has(types, ["fire", "water", "poison", "ice"]) and h < float(th["ranged_b"]):
		return "ranged"
	if _has(types, ["fighting", "normal", "ground", "rock", "dragon", "steel", "dark"]) and h < float(th["charger"]):
		return "charger"
	if _base_hp(p) > float(s["tank_hp_base"]) and _base_spd(p) < float(s["tank_spd_base"]):
		return "tank"
	return "chase"


static func _has(types: Array, wanted: Array) -> bool:
	for t: Variant in types:
		if wanted.has(t):
			return true
	return false


## Definição da espécie no tramo (enemies.js:99-121), no formato que o HordeSystem lê (como wild_easy.json).
func _def_for(p: Dictionary, tier: Dictionary, sheets: Dictionary, hovers: Dictionary, ti: int) -> Dictionary:
	var s: Dictionary = _cfg["species"]
	var behavior := str(p.get("role", "")) if p.has("role") else behavior_of(p)
	var hp_k := clampf(_base_hp(p) / float(s["hp_k_div"]), float(s["hp_k_lo"]), float(s["hp_k_hi"]))
	var spd_k := clampf(float(s["spd_k_add"]) + _base_spd(p) / float(s["spd_k_div"]), float(s["spd_k_lo"]), float(s["spd_k_hi"]))
	var tank := behavior == "tank"
	var hp := roundi(float(tier["hp"]) * hp_k * (float(s["tank_hp"]) if tank else 1.0))
	var spd := roundi(float(tier["spd"]) * spd_k * (float(s["tank_spd"]) if tank else 1.0))
	var dmg := roundi(float(tier["dmg"]) * (float(s["tank_dmg"]) if tank else 1.0))
	var xp := maxi(3, roundi(float(tier["xp"]) * (float(s["tank_xp"]) if tank else 1.0)))
	if behavior == "bomber":
		spd = roundi(float(spd) * float(s["bomber_spd"]))
		hp = roundi(float(hp) * float(s["bomber_hp"]))
	if behavior == "runner":
		spd = roundi(float(spd) * float((behaviors["roles"] as Dictionary)["runner_spd"]))
		hp = roundi(float(hp) * float((behaviors["roles"] as Dictionary)["runner_hp"]))
	var meta: Dictionary = sheets[str(int(p["dex"]))]
	var def := {
		"dex": int(p["dex"]), "name": str(p["name"]), "tier": ti, "behavior": behavior, "types": (p["types"] as Array).duplicate(),
		"hp": hp, "spd": spd, "dmg": dmg, "xp": roundi(float(xp) * _xp_k),
		"hovers": hovers.has(int(p["dex"])),
		"idle": meta["Idle"], "walk": meta["Walk"],
		"shoot": meta["Shoot"], "charge": meta["Charge"],
		"shot_dmg": 0.0, "shot_cd": 0.0, "range": 0.0, "fan_n": 0, "zones": 0, "minion_sid": -1,
	}
	var sh: Dictionary = behaviors["shooters"]
	if sh.has(behavior):
		# Os que atacam de longe: dano do disparo, recarga e alcance por tramo (enemies.js:108-117).
		var cfg: Dictionary = sh[behavior]
		def["shot_dmg"] = float(roundi(float(tier["dmg"]) * float(cfg["dmg_k"])))
		def["shot_cd"] = float(cfg["cd"]) - float(ti) * float(cfg["cd_step"])
		def["range"] = float(cfg["range"]) + float(ti) * float(sh["range_step"])
		def["fan_n"] = int(sh["fan_n_near"]) if ti < int(sh["fan_near_tiers"]) else int(sh["fan_n_far"])
		def["zones"] = 1 if ti < int(sh["zones_one_tiers"]) else (2 if ti < int(sh["zones_two_tiers"]) else int(sh["zones_max"]))
	return def
