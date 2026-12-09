class_name MegaEvo
extends RefCounted

## Catálogo e estado salvo da megaevolução (plano 2026-12-08-megaevolucao, M1; js/data/mega.js).
## Dados em data/mega.json; no save: `pbond` (raiz da linha → segundos de vínculo), `mstones` (dex → raridade → quantidade)
## e `mseq` (raiz da linha → {dex, tier} equipada). Sem laço quente: só consulta no abate e no tique do vínculo.

const PATH := "res://data/mega.json"

static var _loaded := false
static var dexes := PackedInt32Array()
static var sufs: Dictionary = {} ## dex → sufixo ("X", "Y" ou "")
static var stones: Dictionary = {} ## dex → slug do item (ícone)
static var tiers: Array[String] = []
static var tier_names: Dictionary = {}
static var tier_max: Dictionary = {}
static var tier_w: Dictionary = {}
static var tier_next: Dictionary = {}
static var bond_full := 15000.0
static var bond_min := 0.5
static var kills_need := 100
static var drop_base := 0.002
static var drop_cap := 0.01
static var drop_boss := 0.30
static var drop_per_luck := 0.0016
static var fuse_cost := 10
static var stack_max := 999
static var types_by_dex: Dictionary = {}
static var _charizard: Dictionary = {}
static var _evo: Dictionary = {}
static var _reach: Dictionary = {} ## dex → [dex de mega alcançáveis a partir dele]
static var run_loot: Array[Dictionary] = [] ## pedras achadas na run: {dex, tier, n}


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_error("MegaEvo: %s inválido" % PATH)
		return
	var d: Dictionary = parsed
	for row: Dictionary in d["species"]:
		dexes.append(int(row["dex"]))
		sufs[int(row["dex"])] = str(row["suf"])
		stones[int(row["dex"])] = str(row["stone"])
	tiers.assign(d["tiers"])
	tier_names = d["tier_name"]
	tier_max = d["tier_max"]
	tier_w = d["tier_w"]
	tier_next = d["tier_next"]
	bond_full = float(d["bond_full"])
	bond_min = float(d["bond_min"])
	kills_need = int(d["kills_need"])
	drop_base = float(d["drop"])
	drop_cap = float(d["drop_max"])
	drop_boss = float(d["drop_boss"])
	drop_per_luck = float(d["drop_per_luck"])
	fuse_cost = int(d["fuse_cost"])
	stack_max = int(d["stack_max"])
	for k: String in d["types"].keys():
		types_by_dex[int(k)] = d["types"][k]
	_charizard = d["charizard_types"]


static func is_mega_species(dex: int) -> bool:
	ensure()
	return sufs.has(dex)


static func root_of(dex: int) -> int:
	_load_evo()
	var row: Variant = _evo.get(str(dex))
	return int((row as Dictionary).get("root", dex)) if row is Dictionary else dex


static func _load_evo() -> void:
	if _evo.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
		_evo = parsed if parsed is Dictionary else {}


## Formas da linha de `root` que têm mega.
static func species_for_root(root: int) -> Array[int]:
	ensure()
	var out: Array[int] = []
	for d in ShinyCollection.family(root):
		if sufs.has(d):
			out.append(d)
	return out


## Última forma da linha (só ela megaevolui).
static func final_dex_of(root: int) -> int:
	var fam := ShinyCollection.family(root)
	return fam[fam.size() - 1]


static func form_name(dex: int) -> String:
	ensure()
	var mon := Stats.mon_of(dex)
	var n := str(mon.get("name", "#%d" % dex))
	var suf := str(sufs.get(dex, ""))
	return "Mega %s %s" % [n, suf] if suf != "" else "Mega %s" % n


## Tipos da forma mega (null = os do Pokémon base).
static func types_for(stone_dex: int) -> Array:
	ensure()
	if stone_dex == 6:
		return _charizard.get(str(stones.get(6, "")), [])
	return types_by_dex.get(stone_dex, [])


## Bônus de atributos: 0 abaixo de 50% de vínculo; depois sobe de 2/3 a 1 do teto da raridade.
static func bonus(bond01: float, tier: String) -> float:
	ensure()
	if bond01 < bond_min or not tier_max.has(tier):
		return 0.0
	var t := clampf((bond01 - bond_min) / (1.0 - bond_min), 0.0, 1.0)
	return float(tier_max[tier]) * (10.0 / 15.0 + t * (5.0 / 15.0))


static func roll_tier(rng: RandomNumberGenerator) -> String:
	ensure()
	var r := rng.randf() * 100.0
	for id in tiers:
		r -= float(tier_w[id])
		if r < 0.0:
			return id
	return tiers[0]


## Chance de uma megapedra num abate: a base mais a sorte (nível de megaluck), com teto; chefe de espécie mega vale mais.
static func drop_chance(luck_level: int, boss: bool, victim_dex: int) -> float:
	ensure()
	if boss and sufs.has(victim_dex):
		return drop_boss
	return minf(drop_cap, drop_base + drop_per_luck * float(luck_level))


## Megas que a linha evolutiva de `victim` alcança (ele mesmo, se for uma mega).
static func stone_species_for_victim(victim: int) -> Array:
	ensure()
	if _reach.has(victim):
		return _reach[victim]
	var out: Array[int] = []
	for m in dexes:
		if _reaches(victim, m):
			out.append(m)
	_reach[victim] = out
	return out


static func _reaches(from: int, target: int) -> bool:
	if from == target:
		return true
	_load_evo()
	var row: Variant = _evo.get(str(from))
	if not row is Dictionary:
		return false
	for n: Variant in (row as Dictionary).get("next", []):
		if _reaches(int(n), target):
			return true
	return false


# --- Save ------------------------------------------------------------------------------------

static func _save() -> Dictionary:
	return (Engine.get_main_loop() as SceneTree).root.get_node("SaveGame").call("data")


static func bond_of(root: int) -> float:
	var s := _save()
	return maxf(0.0, float((s["pbond"] as Dictionary).get(str(root), 0.0)))


static func bond01(root: int) -> float:
	ensure()
	return minf(1.0, bond_of(root) / bond_full)


static func add_bond(root: int, secs: float) -> void:
	if secs <= 0.0:
		return
	ensure()
	var bonds: Dictionary = _save()["pbond"]
	bonds[str(root)] = minf(bond_full, float(bonds.get(str(root), 0.0)) + secs)


static func count(dex: int, tier: String) -> int:
	var bag: Variant = (_save()["mstones"] as Dictionary).get(str(dex))
	return maxi(0, int((bag as Dictionary).get(tier, 0))) if bag is Dictionary else 0


static func add(dex: int, tier: String, n: int) -> int:
	ensure()
	if not sufs.has(dex) or not tiers.has(tier) or n <= 0:
		return 0
	var all: Dictionary = _save()["mstones"]
	if not all.has(str(dex)):
		all[str(dex)] = {}
	var bag: Dictionary = all[str(dex)]
	bag[tier] = mini(stack_max, int(bag.get(tier, 0)) + n)
	return int(bag[tier])


static func take(dex: int, tier: String, n: int) -> bool:
	if n <= 0 or count(dex, tier) < n:
		return false
	var all: Dictionary = _save()["mstones"]
	var bag: Dictionary = all[str(dex)]
	bag[tier] = int(bag[tier]) - n
	if int(bag[tier]) <= 0:
		bag.erase(tier)
	if bag.is_empty():
		all.erase(str(dex))
	return true


## Pedra equipada da linha `root`: {dex, tier} ou {}.
static func equipped(root: int) -> Dictionary:
	ensure()
	var e: Variant = (_save()["mseq"] as Dictionary).get(str(root))
	if not e is Dictionary or not sufs.has(int((e as Dictionary).get("dex", 0))) or not tiers.has(str((e as Dictionary).get("tier", ""))):
		return {}
	return {"dex": int(e["dex"]), "tier": str(e["tier"])}


static func equip(root: int, dex: int, tier: String) -> bool:
	ensure()
	if not sufs.has(dex) or not tiers.has(tier) or not species_for_root(root).has(dex):
		return false
	var eq: Dictionary = _save()["mseq"]
	if eq.has(str(root)) or not take(dex, tier, 1):
		return false
	eq[str(root)] = {"dex": dex, "tier": tier}
	return true


static func unequip(root: int) -> bool:
	var eq: Dictionary = _save()["mseq"]
	if not eq.has(str(root)):
		return false
	var e: Dictionary = eq[str(root)]
	eq.erase(str(root))
	add(int(e["dex"]), str(e["tier"]), 1)
	return true


## Funde `fuse_cost` pedras da mesma espécie e raridade em uma da seguinte (a lendária não funde).
static func fuse(dex: int, tier: String) -> bool:
	ensure()
	if not tier_next.has(tier) or count(dex, tier) < fuse_cost or not take(dex, tier, fuse_cost):
		return false
	add(dex, str(tier_next[tier]), 1)
	return true


## Arruma o save: chaves que faltam, valores fora da faixa, pedras de espécie sem mega, pedra equipada de outra linha.
static func sanitize(save: Dictionary) -> void:
	ensure()
	for key: String in ["pbond", "mstones", "mseq"]:
		if not (save.get(key) is Dictionary):
			save[key] = {}
	var bonds: Dictionary = save["pbond"]
	for k: String in bonds.keys():
		var v := float(bonds[k])
		if v <= 0.0:
			bonds.erase(k)
		else:
			bonds[k] = minf(bond_full, v)
	var all: Dictionary = save["mstones"]
	for k: String in all.keys():
		if not sufs.has(int(k)) or not (all[k] is Dictionary):
			all.erase(k)
			continue
		var bag: Dictionary = all[k]
		for t: String in bag.keys():
			var n := clampi(int(bag[t]), 0, stack_max)
			if not tiers.has(t) or n <= 0:
				bag.erase(t)
			else:
				bag[t] = n
		if bag.is_empty():
			all.erase(k)
	var eq: Dictionary = save["mseq"]
	for k: String in eq.keys():
		var e: Variant = eq[k]
		if not e is Dictionary or not sufs.has(int((e as Dictionary).get("dex", 0))) or not tiers.has(str((e as Dictionary).get("tier", ""))) or root_of(int(e["dex"])) != int(k):
			eq.erase(k)


## Nome da megapedra em português ("charizardite-x" → "Charizardita X", "alakazite" → "Alakazita").
static func stone_name(dex: int) -> String:
	ensure()
	var slug := str(stones.get(dex, ""))
	if slug == "":
		return "Megapedra"
	var parts := slug.split("-")
	var base := parts[0]
	if base.ends_with("ite"):
		base = base.substr(0, base.length() - 3) + "ita"
	var out := base.capitalize()
	for k in range(1, parts.size()):
		out += " " + parts[k].to_upper()
	return out


static func stone_icon_path(dex: int) -> String:
	ensure()
	return "res://assets/items/mega/%s.png" % str(stones.get(dex, ""))


## Cor da raridade da pedra: as mesmas cinco cores das raridades das cartas (balance.json rarity.color).
static func tier_color(tier: String) -> Color:
	ensure()
	var cols: Array = Balance.rarity["color"]
	var i := tiers.find(tier)
	return Color(str(cols[i])) if i >= 0 and i < cols.size() else Color.WHITE


static func log_loot(dex: int, tier: String) -> void:
	for row in run_loot:
		if int(row["dex"]) == dex and str(row["tier"]) == tier:
			row["n"] = int(row["n"]) + 1
			return
	run_loot.append({"dex": dex, "tier": tier, "n": 1})
