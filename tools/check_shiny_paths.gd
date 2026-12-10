extends SceneTree

## Shiny visível nos três lugares (plano 2026-12-10-correcoes-pos-release, item 1). Sorteia um brilhante no gacha (GachaRoll, chance
## 1) com save em memória e confere a folha usada: (1) no gacha, na tiragem única e na de 10; (2) na ficha da Pokédex, ao abrir o
## Pokémon recém-tirado; (3) na partida, jogando com ele. Falha se algum caminho usar a folha normal (sem `/s/`).
## Também confere que os shaders por onde o brilhante passa (revelação do gacha, brilho da Pokédex e do selvagem) não multiplicam a
## folha pelo COLOR do fragment() (que já traz a textura): isso elevava as cores ao quadrado e o brilhante parecia a paleta normal.
## Uso: godot --headless --path . --script res://tools/check_shiny_paths.gd

var _fail := ""
var _frame := 0
var _title: Node
var _gacha: Node
var _dex_ui: Node
var _shiny_dex := 0
var _ten_dex := 0
var _run: Node
var _log: Array[String] = []


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node("Rng").set("fixed_seed", 7)
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)


static func _sheet_of(tex: Texture2D) -> String:
	var t := tex
	while t is AtlasTexture:
		t = (t as AtlasTexture).atlas
	return t.resource_path if t else "<nula>"


func _check(ok: bool, msg: String) -> void:
	_log.append(("ok   " if ok else "FALHA ") + msg)
	if not ok and _fail == "":
		_fail = msg


func _process(_delta: float) -> bool:
	_frame += 1
	var cfg: Node = root.get_node("RunConfig")
	var save: Node = root.get_node("SaveGame")
	match _frame:
		2:
			for sp in ["res://shaders/gacha_reveal.gdshader", "res://shaders/shiny_glint.gdshader"]:
				var code := (load(sp) as Shader).code
				var frag := code.substr(code.find("void fragment()"))
				var re := RegEx.create_from_string("(=|\\*)\\s*COLOR\\b")
				_check(re.search(frag) == null, "%s: o fragment() não multiplica pela COLOR (que já traz a textura)" % sp)
			save.call("use_memory_defaults")
			cfg.set("dex", 4)
			cfg.set("tickets", 100)
			root.get_node("Balance").set("gacha_shiny_chance", 1.0)
		4:
			_title.call("open_gacha")
			_gacha = _title.get("_gacha")
			_gacha.call("_spin", 1)
		10:
			_gacha.call("_skip")
			var mon := _gacha.get("_mon") as TextureRect
			var got: Dictionary = _gacha.get("_iv_item")
			_shiny_dex = int(got.get("dex", 0)) if bool(got.get("shiny", false)) else 0
			var path := _sheet_of(mon.texture)
			_check(_shiny_dex > 0, "o gacha deu um brilhante (dex %d)" % _shiny_dex)
			_check(path.contains("/s/"), "gacha ×1: folha %s" % path)
		14:
			_gacha.call("_advance")
		18:
			_gacha.call("_spin", 10)
		24:
			_gacha.call("_skip")
		26:
			var items: Array = _gacha.get("_items")
			var slots: Array = _gacha.get("_slots")
			var shinies := 0
			for i in items.size():
				var it: Dictionary = items[i]
				if not bool(it["shiny"]):
					continue
				shinies += 1
				_ten_dex = int(it["dex"])
				var spr := (slots[i] as Dictionary)["mon"] as TextureRect
				var p := _sheet_of(spr.texture)
				_check(p.contains("/s/"), "gacha ×10 casa %d (dex %d): folha %s" % [i, it["dex"], p])
			var mon := _gacha.get("_mon") as TextureRect
			var best: Dictionary = items[int(_gacha.get("_best"))]
			if bool(best["shiny"]):
				_check(_sheet_of(mon.texture).contains("/s/"), "gacha ×10 melhor no centro: folha %s" % _sheet_of(mon.texture))
			_check(shinies > 0, "a tiragem de 10 teve brilhante (%d)" % shinies)
			_gacha.call("_advance")
		30:
			_title.call("back_to_title")
			_title.call("open_dex")
			_dex_ui = _title.get("_dex")
			_dex_ui.call("_select", _shiny_dex)
		34:
			var hero := _dex_ui.get("_hero_sprite") as TextureRect
			var p := _sheet_of(hero.texture)
			_check(p.contains("/s/"), "Pokédex, ficha do brilhante recém-tirado (dex %d): folha %s" % [_shiny_dex, p])
		36:
			cfg.call("choose_partner", _shiny_dex)
			_title.queue_free()
			_run = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_run)
		44:
			var player: Node = _run.get_node("Charmander")
			var spr := player.get_node("Sprite") as Sprite2D
			var p := _sheet_of(spr.texture)
			_check(int(player.get("species")) == _shiny_dex, "a partida usa o parceiro escolhido (%d)" % int(player.get("species")))
			_check(p.contains("/s/"), "partida com o brilhante recém-tirado: folha %s" % p)
			for l in _log:
				print(l)
			if _fail != "":
				push_error(_fail)
				quit(1)
			else:
				print("SHINY_PATHS_OK")
				quit()
			return true
	return false

