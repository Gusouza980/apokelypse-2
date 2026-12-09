class_name ActiveItems
extends RefCounted

## Catálogo dos itens ativos da run (data/actives.json; js/data/actives.js). Carrega uma vez, na primeira consulta,
## e guarda tudo em campos tipados. A bolsa e os efeitos vivem em active_bag.gd.

const PATH := "res://data/actives.json"
const NONE := -1

static var _loaded := false
static var base_slots := 3
static var max_slots := 6
static var ids: Array[String] = []
static var names: Array[String] = []
static var descs: Array[String] = []
static var icons: Array[String] = []
static var kinds: Array[String] = []
static var rarities := PackedInt32Array() ## ordem da raridade: 0 comum … 3 lendário
static var durs := PackedFloat32Array()
static var weathers: Array[String] = [] ## clima que a pedra força ("" = não é pedra do clima)
static var rarity_names: Array[String] = []
static var rarity_colors: Array[Color] = []
static var flash_stun := 4.0
static var xspeed_mul := 0.6
static var lure_stun_mul := 4.0
static var lure_capture := 0.2
static var lure_legend := 0.1 ## Isca Dourada: + na captura de lendário (actives.js LURE_LEGEND)
static var potion_heal := 0.5
static var drop_cap := 0.95
## Fontes de drop: "legend" e "boss" → {chance, extra, master, w: PackedFloat32Array por raridade}.
static var drops: Dictionary = {}
static var _index: Dictionary = {}


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_error("ActiveItems: %s inválido" % PATH)
		return
	var d: Dictionary = parsed
	base_slots = int(d["bag"]["base_slots"])
	max_slots = int(d["bag"]["max_slots"])
	var order: Array[String] = []
	var rar: Dictionary = d["rarity"]
	var by_order: Array = rar.keys()
	by_order.sort_custom(func(a: Variant, b: Variant) -> bool: return int(rar[a]["order"]) < int(rar[b]["order"]))
	for key: Variant in by_order:
		order.append(str(key))
		rarity_names.append(str(rar[key]["name"]))
		rarity_colors.append(Color(str(rar[key]["color"])))
	var fx: Dictionary = d["effects"]
	flash_stun = float(fx["flash_stun"])
	xspeed_mul = float(fx["xspeed_mul"])
	lure_stun_mul = float(fx["lure_stun_mul"])
	lure_capture = float(fx["lure_capture"])
	lure_legend = float(fx.get("lure_legend", 0.0))
	potion_heal = float(fx["potion_heal"])
	drop_cap = float(d["drop_cap"])
	var port: Array = d["port"]
	for row: Dictionary in d["list"]:
		var id := str(row["id"])
		if not port.has(id):
			continue
		_index[id] = ids.size()
		ids.append(id)
		names.append(str(row["name"]))
		descs.append(str(row["desc"]))
		icons.append(str(row["icon"]))
		kinds.append(str(row["kind"]))
		rarities.append(order.find(str(row["rarity"])))
		durs.append(float(row.get("dur", 0.0)))
		weathers.append(str(row.get("weather", "")))
	for src: String in d["drop"].keys():
		var row: Dictionary = d["drop"][src]
		var w := PackedFloat32Array()
		for r in order:
			w.append(float((row["w"] as Dictionary).get(r, 0.0)))
		drops[src] = {"chance": float(row["chance"]), "extra": float(row["extra"]), "master": float(row.get("master", 0.0)), "w": w}


## Índice do item `id` (NONE se não existe no port).
static func index_of(id: String) -> int:
	ensure()
	return int(_index.get(id, NONE))


static func color_of(i: int) -> Color:
	ensure()
	return rarity_colors[rarities[i]]


## Sorteia um item da fonte `src` pelos pesos de raridade (cada item da raridade pesa igual). NONE se a fonte não existe.
static func pick(src: String, rng: RandomNumberGenerator) -> int:
	ensure()
	if not drops.has(src):
		return NONE
	var w: PackedFloat32Array = drops[src]["w"]
	var total := 0.0
	for i in ids.size():
		total += w[rarities[i]]
	var r := rng.randf() * total
	for i in ids.size():
		r -= w[rarities[i]]
		if r <= 0.0:
			return i
	return ids.size() - 1


## Quantos itens a fonte solta (0, 1 ou 2), com o Faro de tesouro `luck` (1 = sem melhoria).
static func roll_count(src: String, luck: float, rng: RandomNumberGenerator) -> int:
	ensure()
	if not drops.has(src):
		return 0
	var d: Dictionary = drops[src]
	if rng.randf() >= minf(drop_cap, float(d["chance"]) * luck):
		return 0
	return 2 if rng.randf() < minf(drop_cap, float(d["extra"]) * luck) else 1


## Master Ball (plano 2026-12-09-captura-de-lendarios; actives.js roll): antes do sorteio por raridade, a fonte `src` solta
## a Master Ball com a chance `master` dela se o jogador ainda não leva uma (`have`). Sem o Faro de tesouro, como no web.
## Fonte sem Master Ball (elite) ou jogador que já leva uma: não gasta o RNG.
static func roll_master(src: String, have: bool, rng: RandomNumberGenerator) -> int:
	ensure()
	if have or not drops.has(src):
		return NONE
	var chance := float(drops[src]["master"])
	if chance <= 0.0:
		return NONE
	return index_of("masterball") if rng.randf() < chance else NONE
