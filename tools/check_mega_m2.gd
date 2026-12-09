extends SceneTree

## Megaevolução, sprites (plano 2026-12-08-megaevolucao, M2): as 35 folhas carregam, batem com os metadados e o jogador troca de sprite.

var _scene: Node
var _frames := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		var M := load("res://scripts/mega_evo.gd")
		M.call("ensure")
		M.call("add", 6, "c", 1)
		M.call("equip", 4, 6, "c")
		_sheets()
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	_player()
	print("ERROR: %s" % _fail if _fail != "" else "MEGA_M2_OK")
	quit(1 if _fail != "" else 0)
	return true


func _sheets() -> void:
	var M := load("res://scripts/mega_evo.gd")
	var MS := load("res://scripts/mega_sprites.gd")
	var shiny_ok := 0
	for dex: int in M.get("dexes"):
		_check(bool(MS.call("has", dex)), "sem folha mega %d" % dex)
		var book: Dictionary = MS.call("book", dex)
		for anim: String in ["Idle", "Walk", "Shoot", "Charge"]:
			_check(book.has(anim), "%d sem %s" % [dex, anim])
			var tex := load(str(MS.call("sheet_path", dex, anim))) as Texture2D
			_check(tex != null, "%d %s não carrega" % [dex, anim])
			if tex == null or not book.has(anim):
				continue
			var m: Dictionary = book[anim]
			_check(tex.get_width() == int(m["w"]) * int(m["n"]) and tex.get_height() == int(m["h"]) * int(m["r"]), "%d %s: folha %dx%d, meta %dx%d" % [dex, anim, tex.get_width(), tex.get_height(), int(m["w"]) * int(m["n"]), int(m["h"]) * int(m["r"])])
		if str(MS.call("sheet_path", dex, "Idle", true)).contains("/s/"):
			shiny_ok += 1
		var slug: String = M.get("stones")[dex]
		_check(ResourceLoader.exists("res://assets/items/mega/%s.png" % slug), "ícone da pedra %s" % slug)
	_check(shiny_ok == 8, "8 brilhantes (%d)" % shiny_ok)
	_check(ResourceLoader.exists("res://assets/ui/mega-symbol.png"), "símbolo Mega")
	_check(float(MS.call("visual_scale", 249)) < 0.5 and bool(MS.call("hovers", 487)) and not bool(MS.call("hovers", 6)), "escala e voo")


func _player() -> void:
	var p: Node = get_first_node_in_group("player")
	var mr: Node = p.get_node("MegaRun")
	var spr := p.get("body_sprite") as PmdSprite
	_check(not spr.mega, "começa normal")
	p.get("perks").set("mega_bracelet", true)
	p.set("species", 6)
	for k in 100:
		mr.call("on_kill", 0, false)
	root.get_node("SaveGame").call("data")["pbond"]["4"] = 15000.0
	_check(bool(mr.call("trigger")), "disparou")
	# Desde a M3 o disparo abre a cinemática (mega_cinematic.gd); pular troca a forma na hora.
	var cine: Node = get_first_node_in_group("mega_cine")
	if cine and bool(cine.call("running")):
		cine.call("skip")
	_check(spr.mega and spr.dex == 6, "sprite mega")
	_check(spr.texture != null and spr.texture.resource_path.contains("/6/mega/"), "textura mega %s" % spr.texture.resource_path if spr.texture else "sem textura")
