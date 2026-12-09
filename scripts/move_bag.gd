extends Node

## Golpes equipados nesta run. Começa só com Ascuas. Quantos cabem: `max_dmg` (base 2 + melhorias e vínculos, teto Balance.slots.dmg_cap).

## Vaga base de golpes (também a dos companheiros de run, que não têm melhorias nem vínculos).
const MAX_DMG := 2

## Vagas de agora (o jogador as recalcula em rebuild_stats): golpes, potenciadores e melhorias diferentes.
var max_dmg := MAX_DMG
var max_buf := 2
var max_stat := 3

## Potenciadores equipados (plano potenciadores): vagas separadas das de ataque, no máximo `Balance.buff_max_slots`.
var buffs: Array[Dictionary] = []

var moves: Array[Dictionary] = []
var _defs: Dictionary = {}


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	if parsed is Dictionary:
		_defs = parsed
	max_buf = Balance.buff_max_slots
	max_stat = int(Balance.slots["stat_base"])
	try_add("ember")


func has(id: String) -> bool:
	return not get_move(id).is_empty()


func get_move(id: String) -> Dictionary:
	for item in moves:
		if str(item.get("id", "")) == id:
			return item
	for item in buffs:
		if str(item.get("id", "")) == id:
			return item
	return {}


## O golpe `id` é um potenciador (do catálogo, esteja equipado ou não)?
func is_buff(id: String) -> bool:
	return _defs.has(id) and str((_defs[id] as Dictionary).get("kind", "")) == "buff"


## Vagas de potenciador cheias?
func buffs_full() -> bool:
	return buffs.size() >= max_buf


func equip_initial(id: String) -> void:
	moves.clear()
	if _defs.has(id):
		var inst: Dictionary = (_defs[id] as Dictionary).duplicate(true)
		inst["lvl"] = 1
		inst["evolved"] = false
		moves.append(inst)
		return
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	if catalog is Dictionary and (catalog as Dictionary).has(id):
		var inst: Dictionary = ((catalog as Dictionary)[id] as Dictionary).duplicate(true)
		inst["lvl"] = 1
		inst["evolved"] = false
		moves.append(inst)
		return
	moves.append({
		"id": id, "name": id, "lvl": 1, "evolved": false,
		"ups": [], "max_lvl": 1, "count": 1, "dmg": 10, "cd": 0.6,
	})


## Campos que a raridade multiplica na base do golpe (moves.js TIER_BASE); a recarga divide; contagens e `spread` ficam.
const TIER_BASE: Array[String] = ["dmg", "amount", "speed", "radius", "dur", "arc", "width", "life", "size", "pull", "knock", "stun", "charge"]


## Dá a raridade ao golpe recém-criado (moves.js applyTierBase): `tier` fica guardado no golpe e os números base saem
## × o multiplicador. Raridade 0 (×1,0) não muda nada.
static func apply_tier_base(item: Dictionary, tier: int) -> void:
	item["tier"] = tier
	var mult := CardRarity.mult(tier)
	if is_equal_approx(mult, 1.0):
		return
	for key in TIER_BASE:
		if item.has(key) and float(item[key]) != 0.0:
			item[key] = float(item[key]) * mult
	if item.has("cd") and float(item["cd"]) != 0.0:
		item["cd"] = float(item["cd"]) / mult
	for key: String in ["stats", "typeBoost", "defType"]:
		if item.has(key):
			var scaled: Dictionary = (item[key] as Dictionary).duplicate()
			for k: Variant in scaled:
				scaled[k] = float(scaled[k]) * mult
			item[key] = scaled


func try_add(id: String, tier := 0) -> bool:
	if has(id) or moves.size() >= max_dmg or not _defs.has(id):
		return false
	var inst: Dictionary = (_defs[id] as Dictionary).duplicate(true)
	inst["lvl"] = 1
	inst["evolved"] = false
	apply_tier_base(inst, tier)
	moves.append(inst)
	return true


## Equipa um potenciador (golpe `kind: "buff"`); falha com as vagas cheias, repetido ou id que não é buff.
func try_add_buff(id: String, tier := 0) -> bool:
	if not is_buff(id) or has(id) or buffs_full():
		return false
	var inst: Dictionary = (_defs[id] as Dictionary).duplicate(true)
	inst["lvl"] = 1
	apply_tier_base(inst, tier)
	buffs.append(inst)
	return true


## Doce Raro (actives.js rankUp): recria o golpe uma raridade acima, com o mesmo nível e a mesma evolução, e guarda os
## campos de combate que o golpe já tinha. Falha se já está no teto.
func rank_up(id: String) -> bool:
	var list: Array[Dictionary] = buffs if is_buff(id) else moves
	for i in list.size():
		var old: Dictionary = list[i]
		if str(old.get("id", "")) != id:
			continue
		var tier := int(old.get("tier", 0))
		if tier >= CardRarity.MAX_TIER or not _defs.has(id):
			return false
		var made: Dictionary = (_defs[id] as Dictionary).duplicate(true)
		made["lvl"] = 1
		made["evolved"] = false
		apply_tier_base(made, tier + 1)
		var ups: Array = made.get("ups", [])
		for step in int(old.get("lvl", 1)) - 1:
			if step < ups.size():
				apply_mods(made, ups[step])
			made["lvl"] = int(made["lvl"]) + 1
		if bool(old.get("evolved", false)):
			apply_mods(made, made.get("evo_mods", {}))
			made["evolved"] = true
		for key: Variant in old:
			if not made.has(key):
				made[key] = old[key]
		list[i] = made
		return true
	return false


func evolve(id: String) -> bool:
	for item in moves:
		if str(item.get("id", "")) != id:
			continue
		if bool(item.get("evolved", false)):
			return false
		apply_mods(item, item.get("evo_mods", {}))
		item["evolved"] = true
		return true
	return false


## Aplica uma melhoria (um passo de `ups` ou o `evo_mods`) ao golpe, como o web (moves.js applyMods): os campos de
## balance.json move_mods.mult multiplicam (se o golpe tem o campo; a recarga nunca encolhe abaixo do piso), os de
## move_mods.add somam, e o resto substitui. `amount` de potenciador também escala os mapas stats/typeBoost/defType.
static func apply_mods(item: Dictionary, mods: Dictionary) -> void:
	for key: Variant in mods:
		var name := str(key)
		if name == "text":
			continue
		var value: Variant = mods[key]
		if name == "amount" and str(item.get("kind", "")) == "buff":
			_scale_buff(item, _tiered(float(value), item))
		elif Balance.move_mult.has(name) and item.has(name):
			var factor := _tiered(float(value), item) if name != "spread" else float(value)
			if name == "cd":
				factor = maxf(Balance.move_cd_floor, factor)
			item[name] = float(item[name]) * factor
		elif Balance.move_add.has(name):
			var sum := float(item.get(name, 0.0)) + float(value)
			item[name] = roundi(sum) if is_equal_approx(sum, roundf(sum)) else sum
		elif name != "amount":
			item[name] = value


func level_up(id: String) -> bool:
	for item in moves + buffs:
		if str(item.get("id", "")) != id:
			continue
		var next := leveled(item)
		if next.is_empty():
			return false
		item.merge(next, true)
		return true
	return false


## O golpe no nível seguinte (a próxima melhora de `ups` aplicada), sem mexer no original; {} se já
## está no máximo. Usada por level_up e pela ficha da subida de nível (plano hud-subida-de-nivel, T2).
static func leveled(move: Dictionary) -> Dictionary:
	var lvl := int(move.get("lvl", 1))
	if lvl >= int(move.get("max_lvl", 5)):
		return {}
	var ups: Array = move.get("ups", [])
	if lvl - 1 < 0 or lvl - 1 >= ups.size():
		return {}
	var item := move.duplicate()
	apply_mods(item, ups[lvl - 1])
	item["lvl"] = lvl + 1
	return item


## A raridade agranda o bônus de um passo: ×1,4 com raridade ×1,4 vira ×1,56 (moves.js applyMods `tf`).
static func _tiered(factor: float, item: Dictionary) -> float:
	var mult := CardRarity.mult(int(item.get("tier", 0)))
	return factor if is_equal_approx(mult, 1.0) else 1.0 + (factor - 1.0) * mult


## `amount` de um potenciador (moves.js applyMods): multiplica a quantia única e os mapas stats, typeBoost e defType.
## Copia os mapas antes (o item é um duplicate raso do golpe, os mapas seriam compartilhados com o original).
static func _scale_buff(item: Dictionary, factor: float) -> void:
	if item.has("amount"):
		item["amount"] = float(item["amount"]) * factor
	for key: String in ["stats", "typeBoost", "defType"]:
		if not item.has(key):
			continue
		var scaled: Dictionary = (item[key] as Dictionary).duplicate()
		for k: Variant in scaled:
			scaled[k] = float(scaled[k]) * factor
		item[key] = scaled


func replace(old_id: String, new_id: String, tier := 0) -> bool:
	if is_buff(new_id):
		if not is_buff(old_id) or not has(old_id) or has(new_id):
			return false
		var left: Array[Dictionary] = []
		for item in buffs:
			if str(item.get("id", "")) != old_id:
				left.append(item)
		buffs = left
		return try_add_buff(new_id, tier)
	if old_id == new_id or not has(old_id) or has(new_id) or not _defs.has(new_id):
		return false
	var kept: Array[Dictionary] = []
	for item in moves:
		if str(item.get("id", "")) != old_id:
			kept.append(item)
	moves = kept
	return try_add(new_id, tier)
