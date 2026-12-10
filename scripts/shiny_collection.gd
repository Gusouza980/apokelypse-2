class_name ShinyCollection
extends RefCounted

## Coleção de brilhantes (plano 2026-12-08-shinies, S2; web: js/core/shiny-family.js). `save["shiny"]` é `{dex: {at, from}}`, como o `save.shiny` do web.
## Ganhar o brilhante de uma forma dá o das demais formas da linha evolutiva (data/evo.json: `root`) que tiverem folha brilhante (PokemonSprites.has_shiny).
## Legendário e mítico (`leg` na Pokédex) não têm brilhante por enquanto: o port ainda não tem as origens que o web exige (fenda e modo difícil; Q7 do plano).

static var _family: Dictionary = {} ## raiz -> Array[int] com as formas da linha
static var _root: Dictionary = {} ## dex -> raiz
static var _legend: Dictionary = {}
static var _loaded := false


## Todas as formas da linha de `dex` (inclui ele mesmo), em ordem; só `dex` se não há dados de evolução.
static func family(dex: int) -> Array[int]:
	_load()
	var out: Array[int] = []
	var root := int(_root.get(dex, dex))
	if _family.has(root):
		out.assign(_family[root])
	if out.is_empty():
		out.append(dex)
	return out


## Raiz da linha evolutiva de `dex` (ele mesmo sem dados de evolução).
static func root_of(dex: int) -> int:
	_load()
	return int(_root.get(dex, dex))


## O jogador pode ter o brilhante de `dex`? Precisa de folha brilhante e não pode ser legendário.
static func can_hold(dex: int) -> bool:
	_load()
	return PokemonSprites.has_shiny(dex) and not _legend.has(dex)


static func owns(save: Dictionary, dex: int) -> bool:
	var shiny: Variant = save.get("shiny")
	return shiny is Dictionary and (shiny as Dictionary).has(str(dex))


## Alguma forma da linha de `dex` já tem o brilhante?
static func line_has(save: Dictionary, dex: int) -> bool:
	for d in family(dex):
		if owns(save, d):
			return true
	return false


## Dá o brilhante a toda a linha de `dex` que faltar (e puder). Devolve true se entrou alguma forma nova.
static func grant_line(save: Dictionary, dex: int, from: String, at: int) -> bool:
	if not (save.get("shiny") is Dictionary):
		save["shiny"] = {}
	var shiny: Dictionary = save["shiny"]
	var any_new := false
	for d in family(dex):
		if not can_hold(d) or shiny.has(str(d)):
			continue
		shiny[str(d)] = {"at": at, "from": from}
		any_new = true
	return any_new


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var evo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
	if evo is Dictionary:
		for key: Variant in (evo as Dictionary).keys():
			var dex := int(str(key))
			var root := int((evo[key] as Dictionary).get("root", dex))
			_root[dex] = root
			if not _family.has(root):
				_family[root] = [] as Array[int]
			(_family[root] as Array[int]).append(dex)
	for list: Variant in _family.values():
		(list as Array[int]).sort()
	var dex_list: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	if dex_list is Array:
		for p: Variant in dex_list:
			if bool((p as Dictionary).get("leg", false)):
				_legend[int((p as Dictionary)["dex"])] = true
