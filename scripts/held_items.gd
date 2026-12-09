class_name HeldItems
extends RefCounted

## Catálogo dos objetos equipáveis da run (data/held_items.json; js/data/items.js). Carrega uma vez, na primeira consulta.
## O comportamento de combate de cada um vive em held_state.gd; aqui só dados e o sorteio.

const PATH := "res://data/held_items.json"
const NONE := -1

static var _loaded := false
static var ids: Array[String] = []
static var names: Array[String] = []
static var descs: Array[String] = []
static var rarities := PackedInt32Array() ## 0 comum, 1 raro, 2 épico, 3 lendário
static var types: Array[String] = [] ## "" ou o tipo do objeto de tipo
static var muls: Array[Dictionary] = []
static var adds: Array[Dictionary] = []
static var hooks: Array[String] = [] ## "" ou o nome do gancho
static var params: Array[Dictionary] = []
static var conds: Array[String] = []
static var regen_types: Array[Dictionary] = []
static var rarity_names: Array[String] = []
static var rarity_colors: Array[Color] = []
static var rarity_w := PackedFloat32Array()
static var type_boost := 1.18
static var type_useful_w := 2.0
static var type_useless_w := 0.5
static var drop_small := 0.08
static var drop_big := 0.5
static var _index: Dictionary = {}

const RARITY_ORDER: Array[String] = ["common", "rare", "epic", "legend"]


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_error("HeldItems: %s inválido" % PATH)
		return
	var d: Dictionary = parsed
	for r in RARITY_ORDER:
		var row: Dictionary = d["rarity"][r]
		rarity_names.append(str(row["name"]))
		rarity_colors.append(Color(str(row["color"])))
		rarity_w.append(float(row["w"]))
	type_boost = float(d["type_boost"])
	type_useful_w = float(d["type_useful_w"])
	type_useless_w = float(d["type_useless_w"])
	drop_small = float(d["drop"]["small_chest"])
	drop_big = float(d["drop"]["big_chest"])
	for row: Dictionary in d["list"]:
		_index[str(row["id"])] = ids.size()
		ids.append(str(row["id"]))
		names.append(str(row["name"]))
		descs.append(str(row["desc"]))
		rarities.append(RARITY_ORDER.find(str(row["rarity"])))
		types.append(str(row.get("type", "")))
		muls.append(row.get("mul", {}))
		adds.append(row.get("add", {}))
		hooks.append(str(row.get("hook", "")))
		params.append(row.get("p", {}))
		conds.append(str(row.get("cond", "")))
		regen_types.append(row.get("regen_type", {}))


static func index_of(id: String) -> int:
	ensure()
	return int(_index.get(id, NONE))


static func color_of(i: int) -> Color:
	ensure()
	return rarity_colors[rarities[i]]


## Sorteia um objeto fora de `owned` (índices). Lendários só com `boss`. Os de tipo pesam ×2 se servem ao build
## (`useful` = tipos do Pokémon e dos golpes) e ×0,5 se não. NONE se não sobra nenhum.
static func roll(owned: Array[int], boss: bool, useful: Dictionary, rng: RandomNumberGenerator) -> int:
	ensure()
	var pool := PackedInt32Array()
	var weights := PackedFloat32Array()
	var total := 0.0
	for i in ids.size():
		if owned.has(i) or (rarities[i] == 3 and not boss):
			continue
		var w := rarity_w[rarities[i]]
		if types[i] != "":
			w *= type_useful_w if useful.has(types[i]) else type_useless_w
		pool.append(i)
		weights.append(w)
		total += w
	if pool.is_empty():
		return NONE
	var r := rng.randf() * total
	for k in pool.size():
		r -= weights[k]
		if r <= 0.0:
			return pool[k]
	return pool[pool.size() - 1]
