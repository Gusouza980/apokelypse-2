extends SceneTree

## Folhas brilhantes (plano 2026-12-08-shinies, S1): as 959 espécies de data/shiny_species.json têm as 4 folhas em assets/pokemon/<dex>/s/ com o mesmo tamanho da normal,
## PokemonSprites devolve o caminho certo, e as 6 espécies com medidas diferentes (Dewott, Archen, Reshiram, Incineroar, Minior, Marshadow) ficam sem brilhante.
## Uso: godot --headless --path . --script res://tools/check_shiny_s1.gd

const ANIMS: Array[String] = ["Idle", "Walk", "Shoot", "Charge"]
const NO_SHINY: Array[int] = [502, 566, 643, 727, 774, 802]

var _fail := ""


func _initialize() -> void:
	var listed: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/shiny_species.json"))
	var dex_list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	_check(listed.size() == 959 and PokemonSprites.shiny_count() == 959, "959 espécies com folha brilhante (%d)" % listed.size())
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	var pairs := 0
	for d: Variant in listed:
		var dex := int(d)
		_check(PokemonSprites.has_shiny(dex), "%d: has_shiny" % dex)
		_check(PokemonSprites.sheet_path(dex, "Idle", true) == "res://assets/pokemon/%d/s/Idle.png" % dex, "%d: caminho brilhante" % dex)
		for anim in ANIMS:
			var normal := PokemonSprites.sheet_path(dex, anim, false)
			if not ResourceLoader.exists(normal):
				_check(not ResourceLoader.exists(PokemonSprites.SHINY_ROOT % [dex, anim]), "%d %s: brilhante sem normal" % [dex, anim])
				continue
			var shiny := PokemonSprites.sheet_path(dex, anim, true)
			_check(shiny != normal and ResourceLoader.exists(shiny), "%d %s: folha brilhante existe" % [dex, anim])
			var a := load(normal) as Texture2D
			var b := load(shiny) as Texture2D
			_check(a != null and b != null and a.get_size() == b.get_size(), "%d %s: mesmo tamanho" % [dex, anim])
			pairs += 1
		if _fail != "":
			break
	_check(pairs > 3500, "pares conferidos (%d)" % pairs)
	for dex in NO_SHINY:
		_check(not PokemonSprites.has_shiny(dex) and PokemonSprites.sheet_path(dex, "Idle", true) == "res://assets/pokemon/%d/Idle.png" % dex, "%d: sem brilhante usa a normal" % dex)
	var without := 0
	for p: Dictionary in dex_list:
		if not PokemonSprites.has_shiny(int(p["dex"])):
			without += 1
	_check(without == 16, "16 espécies sem brilhante (10 sem folha + 6 com medidas diferentes): %d" % without)
	_check(meta.has("25"), "meta existe")
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SHINY_S1_OK ", pairs, " pares")
		quit()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
