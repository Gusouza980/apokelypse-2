class_name AllyRoll
extends RefCounted

## Sorteio do vínculo e das traits de um companheiro (plano companheiros-captura, T1; web: ally-traits.js
## rollAllyRarity / rollTrait / rollLoad). Tudo com uma RandomNumberGenerator recebida (CLAUDE.md, seção 3) e os
## números de `data/allies.json`, lidos uma vez. As melhorias de treinador deslocam os pesos da raridade Comum para
## as outras (`allytier` no vínculo, `allytrait` nas traits).

const PATH := "res://data/allies.json"
const TRIES := 16 ## tentativas por trait antes de desistir (web: n < 16)

static var _data: Dictionary = {}
static var _fams: Array[Dictionary] = []


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
			for fam in (_data["families"] as Array):
				if bool((fam as Dictionary).get("ready", false)):
					_fams.append(fam)
		else:
			push_error("AllyRoll: não leu %s" % PATH)
	return _data


static func families() -> Array[Dictionary]:
	data()
	return _fams


static func fam_of(id: String) -> Dictionary:
	for fam in (data()["families"] as Array):
		if str((fam as Dictionary)["id"]) == id:
			return fam
	return {}


## Pesos com o deslocamento do treinador (ally-traits.js shiftWeights): cada nível tira 3 pontos do Comum
## (sem deixá-lo abaixo de 5) e divide entre as demais raridades.
static func shifted(base: Array, levels: int) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	for x in base:
		w.append(float(x))
	var shift: Dictionary = data()["shift"]
	var n := clampi(levels, 0, int(shift["max_levels"]))
	if n == 0 or w.size() < 2:
		return w
	var pool := float(n) * float(shift["per_level"]) * 100.0
	var take := minf(pool, maxf(0.0, w[0] - float(shift["floor"])))
	if take <= 0.0:
		return w
	w[0] -= take
	var share := take / float(w.size() - 1)
	for i in range(1, w.size()):
		w[i] += share
	return w


static func pick_weighted(w: PackedFloat32Array, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for x in w:
		total += x
	var roll := rng.randf() * total
	for i in w.size():
		roll -= w[i]
		if roll <= 0.0:
			return i
	return 0


## Raridade do vínculo do companheiro (0 Comum … 3 Lendário); o nº de traits é a raridade + 1.
static func roll_bond(rng: RandomNumberGenerator, tier_shift := 0) -> int:
	return pick_weighted(shifted(data()["bond_rarity"]["weights"], tier_shift), rng)


static func trait_count(bond: int) -> int:
	return bond + 1


## Sorteia as `n` traits de um companheiro de tipos `ally_types`, sem repetir família (nem tipo, nem golpe do Tutor).
## `player_types`: tipos do jogador, que definem quais golpes o Tutor pode ensinar (os da espécie do companheiro que o
## jogador não aprende sozinho).
static func roll_traits(rng: RandomNumberGenerator, n: int, ally_types: Array, player_types: Array, trait_shift := 0) -> Array[AllyTrait]:
	var out: Array[AllyTrait] = []
	var used := {}
	for i in n:
		var t := roll_trait(rng, ally_types, player_types, used, trait_shift)
		if t == null:
			continue
		out.append(t)
		used[t.dup_key()] = true
	return out


static func roll_trait(rng: RandomNumberGenerator, ally_types: Array, player_types: Array, used: Dictionary, trait_shift := 0) -> AllyTrait:
	var weights := shifted(data()["trait_rarity"]["weights"], trait_shift)
	var start := pick_weighted(weights, rng)
	for attempt in TRIES:
		var r := start if attempt == 0 else pick_weighted(weights, rng)
		var pool: Array[Dictionary] = []
		for fam in _fams:
			var vals: Array = fam["vals"]
			if int(fam["min"]) <= r and vals[r] != null:
				pool.append(fam)
		if pool.is_empty():
			continue
		var fam := _pick_family(pool, rng)
		var t := AllyTrait.new()
		t.fam = str(fam["id"])
		t.rarity = r
		t.value = float((fam["vals"] as Array)[r])
		t.kind = str(fam["kind"])
		if bool(fam.get("needs_type", false)):
			var names: Array = MoveText.TYPE_NAME.keys()
			t.type_id = str(names[rng.randi_range(0, names.size() - 1)])
		if t.kind == "move":
			var tutors := tutor_pool(ally_types, player_types, used)
			if tutors.is_empty():
				continue
			t.move_id = tutors[rng.randi_range(0, tutors.size() - 1)]
		if used.has(t.dup_key()):
			continue
		return t
	return null


static func _pick_family(pool: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var total := 0.0
	for fam in pool:
		total += float(fam.get("weight", 1.0))
	var roll := rng.randf() * total
	for fam in pool:
		roll -= float(fam.get("weight", 1.0))
		if roll <= 0.0:
			return fam
	return pool[0]


## Golpes de ataque que o companheiro aprende e o jogador não (ally-traits.js tutorPool), fora os já escolhidos.
static func tutor_pool(ally_types: Array, player_types: Array, used: Dictionary) -> Array[String]:
	# load() em tempo de execução: LevelOffer usa o autoload Balance, que um script -s não enxerga ao compilar.
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var book: Dictionary = offer.call("_moves_book")
	var mine: Array[String] = offer.call("pool_for", ally_types, book)
	var theirs: Array[String] = offer.call("pool_for", player_types, book)
	var out: Array[String] = []
	for id in mine:
		if str((book[id] as Dictionary).get("kind", "")) == "buff" or theirs.has(id) or used.has("learn:" + id):
			continue
		out.append(id)
	return out


## Golpes que um companheiro da espécie de `types` leva (run-ally.js rollLoadout): `attacks` ataques e `buffs`
## potenciadores sorteados do `poolFor` dele. Devolve {"attacks": Array[String], "buffs": Array[String]}.
static func roll_loadout(rng: RandomNumberGenerator, types: Array, attacks: int, buffs: int) -> Dictionary:
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var book: Dictionary = offer.call("_moves_book")
	var pool: Array[String] = offer.call("pool_for", types, book)
	var a: Array[String] = []
	var b: Array[String] = []
	for id in pool:
		if str((book[id] as Dictionary).get("kind", "")) == "buff":
			b.append(id)
		else:
			a.append(id)
	_shuffle(a, rng)
	_shuffle(b, rng)
	return {"attacks": a.slice(0, attacks), "buffs": b.slice(0, buffs)}


static func _shuffle(ids: Array[String], rng: RandomNumberGenerator) -> void:
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := ids[i]
		ids[i] = ids[j]
		ids[j] = held


## Texto da trait (web: name/desc): nome com a raridade, descrição com o valor.
static func trait_name(t: AllyTrait) -> String:
	var fam := fam_of(t.fam)
	var rarity := str((data()["trait_rarity"]["names"] as Array)[t.rarity])
	var base := str(fam.get("name", t.fam))
	if t.move_id != "":
		return base.replace("{m}", _move_name(t.move_id))
	if t.type_id != "":
		base = base.replace("{t}", MoveText.type_name(t.type_id))
	# Valores em % ou vida levam a raridade no nome; vagas, projétil, orbe e Tutor não (web: nome sem `{x}`).
	return "%s %s" % [base, rarity] if t.kind == "pct" or t.kind == "flat" else base


static func trait_desc(t: AllyTrait) -> String:
	var fam := fam_of(t.fam)
	var text := str(fam.get("desc", ""))
	if t.move_id != "":
		return text.replace("{m}", _move_name(t.move_id))
	if t.type_id != "":
		text = text.replace("{t}", MoveText.type_name(t.type_id))
	var v := t.value
	var shown := ("%d" % roundi(v)) if absf(v - roundf(v)) < 1e-4 else ("%.1f" % v)
	return text.replace("{v}", shown)


static func _move_name(id: String) -> String:
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var book: Dictionary = offer.call("_moves_book")
	return str((book.get(id, {}) as Dictionary).get("name", id))
