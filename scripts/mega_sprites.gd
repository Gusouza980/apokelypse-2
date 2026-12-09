class_name MegaSprites
extends RefCounted

## Folhas das formas mega (plano 2026-12-08-megaevolucao, M2): data/mega_sprites.json, gerado por tools/copy_mega_sprites.js.
## As folhas ficam em assets/pokemon/<dex>/mega/ (Idle, Walk, Shoot, Charge), a brilhante em mega/s/.

const ROOT := "res://assets/pokemon/%d/mega/%s.png"
const SHINY_ROOT := "res://assets/pokemon/%d/mega/s/%s.png"

static var _loaded := false
static var _sheets: Dictionary = {}
static var _vs: Dictionary = {}
static var _hv: Dictionary = {}
static var _shiny: Dictionary = {}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/mega_sprites.json"))
	if not parsed is Dictionary:
		push_error("MegaSprites: data/mega_sprites.json inválido")
		return
	var d: Dictionary = parsed
	_sheets = d["sheets"]
	_vs = d["vs"]
	for dex: Variant in d["hv"]:
		_hv[int(dex)] = true
	for dex: Variant in d["shiny"]:
		_shiny[int(dex)] = true


static func has(dex: int) -> bool:
	_load()
	return _sheets.has(str(dex))


## Quadros por animação da forma mega (formato do sprites_meta.json).
static func book(dex: int) -> Dictionary:
	_load()
	return _sheets.get(str(dex), {})


## Escala visual extra da forma (sprites grandes demais para o mundo); 1 se não há.
static func visual_scale(dex: int) -> float:
	_load()
	return float(_vs.get(str(dex), 1.0))


static func hovers(dex: int) -> bool:
	_load()
	return _hv.has(dex)


static func sheet_path(dex: int, anim: String, shiny := false) -> String:
	_load()
	return (SHINY_ROOT if shiny and _shiny.has(dex) else ROOT) % [dex, anim]
