class_name TcgCollection
extends RefCounted

## Coleção de cartas TCG por set, sorteio por raridade e Baú de Vitória.
## Lê data/tcg_catalog.json e data/tcg_config.json uma vez e guarda em cache estático.

const CATALOG_PATH := "res://data/tcg_catalog.json"
const CONFIG_PATH := "res://data/tcg_config.json"
const TIER_ORDER: Array[String] = ["common", "uncommon", "rare", "holo", "ultra", "secret"]

static var _catalog: Dictionary = {}
static var _config: Dictionary = {}
static var _sets_cache: Array = []
static var _sets_by_id: Dictionary = {}
static var _cards_by_id: Dictionary = {}
static var _cards_by_tier: Dictionary = {}
static var _total_cards := 0


static func _ensure_loaded() -> void:
	if not _catalog.is_empty():
		return
	var cat_txt := FileAccess.get_file_as_string(CATALOG_PATH)
	var cat_parsed: Variant = JSON.parse_string(cat_txt)
	if cat_parsed is Dictionary:
		_catalog = cat_parsed
	else:
		_catalog = {"sets": []}
	var cfg_txt := FileAccess.get_file_as_string(CONFIG_PATH)
	var cfg_parsed: Variant = JSON.parse_string(cfg_txt)
	if cfg_parsed is Dictionary:
		_config = cfg_parsed
	else:
		_config = {}
	_sets_cache = []
	_sets_by_id = {}
	_cards_by_id = {}
	_cards_by_tier = {}
	for t: String in TIER_ORDER:
		_cards_by_tier[t] = []
	_total_cards = 0
	var raw_sets: Variant = _catalog.get("sets", [])
	if raw_sets is Array:
		for s: Variant in raw_sets:
			if not (s is Dictionary):
				continue
			var sd: Dictionary = s
			var sid := str(sd.get("id", ""))
			if sid == "":
				continue
			_sets_cache.append(sd)
			_sets_by_id[sid] = sd
			var raw_cards: Variant = sd.get("cards", [])
			if raw_cards is Array:
				for c: Variant in raw_cards:
					if not (c is Dictionary):
						continue
					var cd: Dictionary = c
					var cid := str(cd.get("id", ""))
					if cid == "":
						continue
					var enriched := cd.duplicate(false)
					enriched["set_id"] = sid
					enriched["set_name"] = str(sd.get("name", sid))
					enriched["set_total"] = int(sd.get("total", (raw_cards as Array).size()))
					_cards_by_id[cid] = enriched
					var tier := str(cd.get("tier", "common"))
					if not _cards_by_tier.has(tier):
						tier = "common"
					(_cards_by_tier[tier] as Array).append(enriched)
					_total_cards += 1


static func reload_cache() -> void:
	_catalog = {}
	_config = {}
	_ensure_loaded()


static func catalog() -> Dictionary:
	_ensure_loaded()
	return _catalog


static func config() -> Dictionary:
	_ensure_loaded()
	return _config


static func sets() -> Array:
	_ensure_loaded()
	return _sets_cache


static func set_by_id(set_id: String) -> Dictionary:
	_ensure_loaded()
	return _sets_by_id.get(set_id, {}) as Dictionary


static func card_by_id(card_id: String) -> Dictionary:
	_ensure_loaded()
	return _cards_by_id.get(card_id, {}) as Dictionary


static func total_cards() -> int:
	_ensure_loaded()
	return _total_cards


static func tier_info(tier: String) -> Dictionary:
	_ensure_loaded()
	var tiers: Variant = _config.get("tiers", {})
	if tiers is Dictionary and (tiers as Dictionary).has(tier):
		return (tiers as Dictionary)[tier] as Dictionary
	return {"label": "Comum", "shader_tier": 0, "color": "#b4b8c4", "weight": 46.0, "dup_coins": 25}


static func tier_index(tier: String) -> int:
	return int(tier_info(tier).get("shader_tier", 0))


static func sanitize(save: Dictionary) -> void:
	if not save.has("tcg") or not (save["tcg"] is Dictionary):
		save["tcg"] = {"cards": {}, "chests_opened": 0}
		return
	var tcg := save["tcg"] as Dictionary
	if not tcg.has("cards") or not (tcg["cards"] is Dictionary):
		tcg["cards"] = {}
	tcg["chests_opened"] = maxi(0, int(tcg.get("chests_opened", 0)))


static func _cards_dict(save: Dictionary) -> Dictionary:
	sanitize(save)
	return (save["tcg"] as Dictionary)["cards"] as Dictionary


static func card_count(save: Dictionary, card_id: String) -> int:
	var cards := _cards_dict(save)
	if not cards.has(card_id):
		return 0
	var entry: Variant = cards[card_id]
	if entry is Dictionary:
		return maxi(0, int((entry as Dictionary).get("count", 0)))
	return maxi(0, int(entry))


static func has_card(save: Dictionary, card_id: String) -> bool:
	return card_count(save, card_id) > 0


static func owned_total(save: Dictionary) -> int:
	_ensure_loaded()
	var cards := _cards_dict(save)
	var count := 0
	for cid: Variant in cards.keys():
		if _cards_by_id.has(str(cid)) and card_count(save, str(cid)) > 0:
			count += 1
	return count


static func owned_in_set(save: Dictionary, set_id: String) -> int:
	var s := set_by_id(set_id)
	if s.is_empty():
		return 0
	var raw_cards: Variant = s.get("cards", [])
	if not (raw_cards is Array):
		return 0
	var count := 0
	for c: Variant in raw_cards:
		if c is Dictionary and has_card(save, str((c as Dictionary).get("id", ""))):
			count += 1
	return count


static func grant_card(save: Dictionary, card_id: String, now_ms: int = 0) -> Dictionary:
	_ensure_loaded()
	if not _cards_by_id.has(card_id):
		return {}
	var card := _cards_by_id[card_id] as Dictionary
	var tier := str(card.get("tier", "common"))
	var tinfo := tier_info(tier)
	var cards := _cards_dict(save)
	var stamp := now_ms if now_ms > 0 else int(Time.get_unix_time_from_system() * 1000.0)
	var prev_count := card_count(save, card_id)
	var is_new := prev_count == 0
	var new_count := prev_count + 1
	var first_at := stamp
	if not is_new and cards.get(card_id) is Dictionary:
		first_at = int((cards[card_id] as Dictionary).get("at", stamp))
	cards[card_id] = {"count": new_count, "at": first_at}
	var refund := 0 if is_new else int(tinfo.get("dup_coins", 25))
	return {
		"card_id": card_id,
		"is_new": is_new,
		"count": new_count,
		"refund_coins": refund,
		"tier": tier,
		"card": card,
	}


static func _pick_tier(rare_boost: float, rng: RandomNumberGenerator) -> String:
	_ensure_loaded()
	var available: Array[String] = []
	var weights: PackedFloat32Array = PackedFloat32Array()
	var total_w := 0.0
	for t: String in TIER_ORDER:
		var pool := _cards_by_tier.get(t, []) as Array
		if pool.is_empty():
			continue
		var w := float(tier_info(t).get("weight", 1.0))
		if t in ["rare", "holo", "ultra", "secret"]:
			w *= rare_boost
		available.append(t)
		weights.append(w)
		total_w += w
	if available.is_empty():
		return "common"
	var roll := rng.randf() * total_w
	var acc := 0.0
	for i in available.size():
		acc += weights[i]
		if roll <= acc:
			return available[i]
	return available[available.size() - 1]


static func _roll_one_card(save: Dictionary, rare_boost: float, rng: RandomNumberGenerator, now_ms: int) -> Dictionary:
	var tier := _pick_tier(rare_boost, rng)
	var pool := _cards_by_tier.get(tier, []) as Array
	if pool.is_empty():
		return {}
	var idx := rng.randi_range(0, pool.size() - 1)
	var picked := pool[idx] as Dictionary
	var granted := grant_card(save, str(picked.get("id", "")), now_ms)
	if granted.is_empty():
		return {}
	return {
		"kind": "card",
		"card": granted["card"],
		"tier": granted["tier"],
		"is_new": granted["is_new"],
		"count": granted["count"],
		"refund_coins": granted["refund_coins"],
	}


static func _roll_one_coins(coin_range: Array, rng: RandomNumberGenerator) -> Dictionary:
	var lo := int(coin_range[0]) if coin_range.size() >= 1 else 80
	var hi := int(coin_range[1]) if coin_range.size() >= 2 else 160
	var amt := rng.randi_range(mini(lo, hi), maxi(lo, hi))
	amt = maxi(10, int(round(float(amt) / 5.0)) * 5)
	return {"kind": "coins", "amount": amt}


static func roll_victory_chest(save: Dictionary, mode: String = "easy", rng: RandomNumberGenerator = null) -> Dictionary:
	_ensure_loaded()
	if _total_cards <= 0:
		return {}
	sanitize(save)
	var r := rng
	if r == null:
		r = RandomNumberGenerator.new()
		r.randomize()
	var chest_cfg_all: Variant = _config.get("victory_chest", {})
	var mcfg: Dictionary = (chest_cfg_all as Dictionary).get(mode, (chest_cfg_all as Dictionary).get("easy", {})) as Dictionary
	var rolls := maxi(2, int(mcfg.get("rolls", 3)))
	var card_chance := clampf(float(mcfg.get("card_chance", 0.65)), 0.1, 0.95)
	var coin_range: Array = mcfg.get("coin_range", [80, 160]) as Array
	var rare_boost := maxf(0.5, float(mcfg.get("rare_boost", 1.0)))

	# Garante pelo menos 1 carta TCG e 1 prêmio em moedas por baú de vitória;
	# o(s) slot(s) restante(s) sorteiam entre dinheiro e carta conforme `card_chance`.
	var kinds: Array[String] = ["card", "coins"]
	while kinds.size() < rolls:
		kinds.append("card" if r.randf() < card_chance else "coins")
	# Embaralha a ordem de revelação no baú
	for i in range(kinds.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp := kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp

	var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
	var items: Array = []
	var bonus_coins := 0
	var new_cards := 0
	for k: String in kinds:
		if k == "card":
			var item := _roll_one_card(save, rare_boost, r, now_ms)
			if not item.is_empty():
				items.append(item)
				if bool(item.get("is_new", false)):
					new_cards += 1
				bonus_coins += int(item.get("refund_coins", 0))
		else:
			var citem := _roll_one_coins(coin_range, r)
			items.append(citem)
			bonus_coins += int(citem.get("amount", 0))

	var tcg := save["tcg"] as Dictionary
	tcg["chests_opened"] = int(tcg.get("chests_opened", 0)) + 1
	return {
		"mode": mode,
		"items": items,
		"total_bonus_coins": bonus_coins,
		"new_cards": new_cards,
	}
