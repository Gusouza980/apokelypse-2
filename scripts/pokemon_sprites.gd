class_name PokemonSprites
extends RefCounted

## Caminhos das folhas dos Pokémon, normais e brilhantes (plano 2026-12-08-shinies, S1). A folha brilhante fica em
## `assets/pokemon/<dex>/s/` com os mesmos quadros e medidas da normal (tools/copy_sprites.js só copia quando as medidas batem);
## data/shiny_species.json lista as espécies que têm uma. Ponto único: quem desenha lê o caminho daqui.

const ROOT := "res://assets/pokemon/%d/%s.png"
const SHINY_ROOT := "res://assets/pokemon/%d/s/%s.png"

static var _shiny: Dictionary = {}
static var _loaded := false


## A espécie tem folha brilhante?
static func has_shiny(dex: int) -> bool:
	_load()
	return _shiny.has(dex)


## Quantas espécies têm folha brilhante.
static func shiny_count() -> int:
	_load()
	return _shiny.size()


## Caminho da folha `anim` (Idle, Walk, Shoot, Charge); a brilhante só se `shiny` e a espécie tem uma (senão a normal).
static func sheet_path(dex: int, anim: String, shiny := false) -> String:
	if shiny and has_shiny(dex):
		return SHINY_ROOT % [dex, anim]
	return ROOT % [dex, anim]


## Folha Idle (a dos ícones).
static func icon_path(dex: int, shiny := false) -> String:
	return sheet_path(dex, "Idle", shiny)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/shiny_species.json"))
	if parsed is Array:
		for d: Variant in parsed:
			_shiny[int(d)] = true
