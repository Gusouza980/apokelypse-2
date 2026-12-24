extends SceneTree

## Seis espécies trazidas do SpriteCollab (plano 2026-12-24-seis-pokemon-spritecollab): folhas, atributos, evolução, gacha e
## habilidade. Uso: godot --headless --path . --script res://tools/check_new_mons.gd

const MONS: Array[int] = [593, 838, 865, 879, 948, 1025]
const Roll := preload("res://scripts/gacha_roll.gd")
const EVOLVES := {837: 838, 83: 865, 878: 879}

var _fail := ""


func _initialize() -> void:
	var evo: Dictionary = _json("evo")
	var abilities: Dictionary = _json("abilities")["by_dex"]
	var meta: Dictionary = _json("sprites_meta")
	for dex in MONS:
		_check(str(Stats.mon_of(dex).get("name", "")) != "", "%d sem atributos" % dex)
		_check(abilities.has(str(dex)), "%d sem habilidade" % dex)
		for anim: String in ["Idle", "Walk", "Shoot", "Charge"]:
			var tex := load(PokemonSprites.sheet_path(dex, anim, false)) as Texture2D
			var m: Dictionary = meta[str(dex)][anim]
			_check(tex != null and tex.get_size() == Vector2(m["w"] * m["n"], m["h"] * m["r"]), "%d %s: folha não bate com os quadros" % [dex, anim])
			_check((m["d"] as Array).size() == int(m["n"]), "%d %s: durações" % [dex, anim])
	for from: int in EVOLVES:
		var row: Dictionary = evo[str(from)]
		_check(int(row["next"][0]) == EVOLVES[from] and int(row["at"]) == 20, "%d não evolui para %d no 20" % [from, EVOLVES[from]])
		_check(ShinyCollection.root_of(EVOLVES[from]) == from, "%d fora da linha de %d" % [EVOLVES[from], from])
	_check(Roll.banner(5).has(593) and Roll.banner(9).has(948), "Jellicent e Toedscool no gacha")
	for dex: int in [838, 865, 879, 1025]:
		for gen in range(1, 10):
			_check(not Roll.banner(gen).has(dex), "%d não sai no gacha" % dex)
	if _fail != "":
		printerr("CHECK_NEW_MONS_FAIL: ", _fail)
		quit(1)
	else:
		print("CHECK_NEW_MONS_OK")
		quit()


func _json(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % id))


func _check(ok: bool, what: String) -> void:
	if not ok and _fail == "":
		_fail = what
