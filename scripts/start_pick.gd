class_name StartPick
extends RefCounted

const LevelOffer := preload("res://scripts/level_offer.gd")

## Golpe inicial e Segundo golpe inicial (js/data/starters.js startChoices/startMoveOf/startMove2Of).
## A escolha fica no save por Pokémon (pstart, pstart2: dex -> id). Só vale com a melhoria comprada
## e se o golpe ainda for dos que o Pokémon aprende.


## Golpe de série do Pokémon (js/data/starters.js startMoveOf): o de data/starters.json, senão o do 1º tipo.
static func base_of(dex: int, types: Array) -> String:
	var starts: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/starters.json"))
	if starts is Dictionary and (starts as Dictionary).has(str(dex)):
		return str((starts as Dictionary)[str(dex)])
	var table := {
		"fire": "ember", "water": "water-gun", "grass": "vine-whip", "electric": "thunder-shock",
		"psychic": "confusion", "poison": "sludge", "ground": "mud-shot", "flying": "gust",
		"bug": "bug-bite", "rock": "rock-throw", "ice": "ice-beam", "fighting": "karate-chop",
		"ghost": "shadow-ball", "dragon": "dragon-rage", "fairy": "fairy-wind", "steel": "metal-claw",
		"dark": "bite", "normal": "tackle",
	}
	var first := str(types[0]) if types.size() > 0 else "normal"
	return str(table.get(first, "tackle"))


## Ataques que se pode escolher: os do Pokémon, sem potenciador, mais o de série (para voltar a ele). Com `dex`, também
## os golpes que a linha aprendeu por MT (starters.js startChoices usa Moves.poolFor, que inclui os de MT).
static func choices(types: Array, base: String, book: Dictionary, dex := -1) -> Array[String]:
	var ids: Array[String] = []
	var pool: Array[String] = LevelOffer.pool_for(types, book)
	if dex > 0:
		for id in KecleonShop.run_tms(dex):
			if not pool.has(id):
				pool.append(id)
	for id in pool:
		if str((book[id] as Dictionary).get("kind", "")) != "buff":
			ids.append(id)
	if not ids.has(base):
		ids.append(base)
	return ids


static func _pick(key: String, dex: int) -> String:
	var save: Node = Engine.get_main_loop().root.get_node_or_null("SaveGame")
	if save == null:
		return ""
	var bag: Variant = (save.call("data") as Dictionary).get(key, {})
	return str((bag as Dictionary).get(str(dex), "")) if bag is Dictionary else ""


static func set_pick(key: String, dex: int, id: String) -> void:
	var save: Node = Engine.get_main_loop().root.get_node_or_null("SaveGame")
	if save == null:
		return
	var data: Dictionary = save.call("data")
	if not (data.get(key) is Dictionary):
		data[key] = {}
	if id == "":
		(data[key] as Dictionary).erase(str(dex))
	else:
		(data[key] as Dictionary)[str(dex)] = id
	save.call("save_file")


## O golpe com que a run começa: o escolhido (se a melhoria vale e ele ainda é válido) ou o de série.
static func first(dex: int, types: Array, base: String, book: Dictionary, bought: bool) -> String:
	var pick := _pick("pstart", dex)
	if bought and pick != "" and choices(types, base, book, dex).has(pick):
		return pick
	return base


## O segundo golpe escolhido, ou "" se sai ao acaso (sem Repertório + melhoria, igual ao primeiro ou inválido).
static func second(dex: int, types: Array, base: String, book: Dictionary, bought: bool, first_id: String) -> String:
	var pick := _pick("pstart2", dex)
	if not bought or pick == "" or pick == first_id or not choices(types, base, book, dex).has(pick):
		return ""
	return pick
