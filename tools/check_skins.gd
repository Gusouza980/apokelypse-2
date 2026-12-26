extends SceneTree

## Skins e escolha de aparência (plano 2026-12-12-skins-e-shinies-do-web, F2 e F3). Uso:
##   godot --headless --path . --script res://tools/check_skins.gd   (tools/run_checks.sh skins isola o save)
## Confere:
## - dados: as 7 skins do web com id, formas, variante do brilhante e mega; a ficha esconde a variante na versão normal;
## - folhas: cada skin de cada forma tem Idle/Walk/Shoot/Charge no caminho certo (normal em <id>/, brilhante em <id>/s/, a
##   variante só em s/, a mega da Aurora Boreal em <id>/mega/s/), com a largura que a geometria pede; sem skin, a folha comum;
## - posse e escolha (regras do web): ganhar vale para a linha, a escolha só vale se tem, a run leva a skin na evolução quando
##   a forma nova a tem, a variante do brilhante só com o brilhante; set_appearance recusa o que não tem e grava shinyOff/skinPick;
## - save: migrate completa a linha e limpa lixo; o arquivo guarda e relê skins e skinPick; a importação do web leva a
##   escolha e o `partnerShiny` do web vira a versão da linha do parceiro;
## - desenho: PmdSprite com a skin (folha, geometria e escala da Giratina), cores do ataque (attack_tint) e a run: o
##   jogador começa com a skin escolhida, o ShotSystem pinta o tipo dela e a evolução segue ou larga a skin.

var _fail := ""
var _scene: Node
var _started := false
var _done := false

const ANIMS: Array[String] = ["Idle", "Walk", "Shoot", "Charge"]


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _run() -> void:
	_data()
	_paths()
	_rules()
	_base_form()
	_save_file()
	_web()
	_sprite()
	if _fail == "":
		await _in_run()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SKINS_OK")
		quit()
	_done = true


func _data() -> void:
	var ids: Array[String] = []
	for sk in Skins.all():
		ids.append(sk.id)
	_check(ids == ["halloween", "pao-de-mel", "boneco-de-neve", "sueter-natalino", "floco-de-neve", "toxico-aurora", "gelo-aurora", "cobre", "savana", "aurora", "campeao", "caldeira", "sineiro", "brasa-velha", "tempestade", "vitral", "abissal", "cume"], "as 7 skins do web e as 5 do port, na ordem (%s)" % [ids])
	_check(Skins.shiny_only("gelo-aurora") and Skins.shiny_only("toxico-aurora") and not Skins.shiny_only("halloween"), "variantes do brilhante")
	_check(Skins.has_mega("gelo-aurora", 6) and not Skins.has_mega("halloween", 6), "só a Aurora Boreal tem folha mega")
	var of4: Array[String] = []
	for sk in Skins.of(4):
		of4.append(sk.id)
	_check(of4 == ["halloween", "gelo-aurora"], "skins do Charmander (%s)" % [of4])
	_check(Skins.of(4, 0).size() == 1 and Skins.of(4, 0)[0].id == "halloween", "versão normal esconde a variante do brilhante")
	_check(Skins.of(133).is_empty(), "Eevee sem skin")
	var fire := Skins.attack_tint(4, "halloween", "fire")
	_check(fire.size() == 5 and fire[2].is_equal_approx(Color("30be4e")), "Halloween pinta o Fogo do Charmander de verde (%s)" % [fire])
	_check(Skins.attack_tint(4, "halloween", "water").is_empty() and Skins.attack_tint(7, "gelo-aurora", "water").is_empty(), "sem cor fora do tipo e da forma")
	_check(Skins.tinted_types(487, "halloween") == PackedStringArray(["dragon", "ghost"]), "Giratina Halloween pinta Dragão e Fantasma")
	var r := Skins.ramp("#ff0000")
	_check(r.size() == 5 and r[2] == Color("ff0000") and r[0].r < r[1].r, "ramp de um hex (%s)" % [r])
	_check(Skins.how_text("gelo-aurora").contains("Suicune") and Skins.how_text("halloween").contains("Halloween"), "como conseguir")


func _paths() -> void:
	var checked := 0
	for sk in Skins.all():
		for d in sk.dex:
			var book := Skins.book(d, sk.id)
			if book.is_empty():
				book = _meta(d)
			for anim in ANIMS:
				var lit := Skins.sheet_path(d, sk.id, anim, true)
				_check(lit == "res://assets/pokemon/%d/%s/s/%s.png" % [d, sk.id, anim] and ResourceLoader.exists(lit), "folha brilhante %s" % lit)
				var plain := Skins.sheet_path(d, sk.id, anim, false)
				if sk.shiny:
					_check(plain == PokemonSprites.sheet_path(d, anim, false), "variante do brilhante na versão normal usa a folha comum (%s)" % plain)
				else:
					_check(plain == "res://assets/pokemon/%d/%s/%s.png" % [d, sk.id, anim] and ResourceLoader.exists(plain), "folha normal %s" % plain)
				if anim == "Idle" and book.has("Idle"):
					var tex := load(lit) as Texture2D
					var spec: Dictionary = book["Idle"]
					_check(tex != null and tex.get_width() == int(spec["w"]) * int(spec["n"]) and tex.get_height() == int(spec["h"]) * int(spec["r"]),
						"geometria da folha %s (%dx%d)" % [lit, tex.get_width() if tex else 0, tex.get_height() if tex else 0])
				checked += 1
	_check(checked == 55 * 4, "55 formas com skin × 4 animações (%d)" % checked)
	_check(Skins.sheet_path(6, "gelo-aurora", "Idle", true, true) == "res://assets/pokemon/6/gelo-aurora/mega/s/Idle.png" and ResourceLoader.exists("res://assets/pokemon/6/gelo-aurora/mega/s/Idle.png"), "mega da Aurora Boreal")
	_check(Skins.sheet_path(6, "halloween", "Idle", true, true) == MegaSprites.sheet_path(6, "Idle", true), "mega com skin sem folha mega usa a mega comum")
	_check(Skins.sheet_path(7, "halloween", "Idle", false) == "res://assets/pokemon/7/halloween/Idle.png", "Squirtle Halloween")
	_check(Skins.sheet_path(133, "halloween", "Idle", false) == PokemonSprites.sheet_path(133, "Idle"), "forma sem a skin usa a folha comum")
	_check(Skins.book(487, "halloween")["Idle"]["w"] == 146 and is_equal_approx(Skins.visual_scale(487, "halloween"), 0.5), "geometria e escala da Giratina Halloween")
	_check(Skins.book(4, "halloween").is_empty() and Skins.visual_scale(4, "halloween") == 1.0, "o resto usa a geometria da forma")


func _rules() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var d: Dictionary = save.call("data")
	_check(d.get("skins") == {} and d.get("skinPick") == {}, "save novo com skins e skinPick vazios")
	_check(not Skins.owns(d, 4, "halloween") and Skins.selected(d, 4) == "", "sem skin no começo")
	_check(not Skins.select(d, 4, "halloween") and not (d["skinPick"] as Dictionary).has("4"), "não escolhe skin que não tem")
	_check(Skins.grant_line(d, 5, "halloween", 1000), "ganhar a skin")
	_check(Skins.owns(d, 4, "halloween") and Skins.owns(d, 5, "halloween") and Skins.owns(d, 6, "halloween"), "ganhar vale para a linha toda")
	_check(int(d["skins"]["4"]["halloween"]["at"]) == 1000, "data guardada como no web ({at})")
	_check(not Skins.grant_line(d, 4, "halloween", 2000), "ganhar de novo não muda nada")
	_check(not Skins.grant_line(d, 7, "pao-de-mel", 1), "skin que a forma não tem não entra")
	_check(Skins.select(d, 4, "halloween") and Skins.selected(d, 4) == "halloween" and Skins.selected(d, 5) == "", "a escolha é por forma")
	_check(Skins.for_run(d, 5, "halloween") == "halloween", "na run a skin segue na evolução")
	_check(Skins.for_run(d, 5, "") == "", "sem skin na run, a escolhida da forma (nenhuma)")
	# Brilhante e variante do brilhante (pelo ponto único do SaveGame).
	_check(not bool(save.call("set_appearance", 4, true, "")), "não usa brilhante que não tem")
	Skins.grant_line(d, 4, "gelo-aurora", 1000)
	_check(not bool(save.call("set_appearance", 4, false, "gelo-aurora")), "variante do brilhante não vale na versão normal")
	_check(not bool(save.call("set_appearance", 4, true, "gelo-aurora")), "nem sem ter o brilhante")
	save.call("grant_shiny", 4, "test")
	_check(bool(save.call("set_appearance", 4, true, "gelo-aurora")), "brilhante + Aurora Boreal")
	_check(str(save.call("plays_skin", 4)) == "gelo-aurora" and bool(save.call("plays_shiny", 4)) and str(save.call("partner_skin")) == "gelo-aurora", "a aparência escolhida vale")
	_check(bool(save.call("set_appearance", 4, false, "halloween")) and not bool(save.call("plays_shiny", 5)) and str(save.call("plays_skin", 4)) == "halloween",
		"Halloween normal: a versão normal vale para a linha")
	_check(bool(save.call("set_appearance", 4, true, "halloween")) and bool(save.call("plays_shiny", 4)) and str(save.call("plays_skin", 4)) == "halloween", "Halloween brilhante")
	(d["skinPick"] as Dictionary)["4"] = "gelo-aurora"
	save.call("set_plays_shiny", 4, false)
	_check(str(save.call("plays_skin", 4)) == "", "variante do brilhante escolhida some se a linha usa a normal")
	_check(bool(save.call("set_appearance", 4, false, "")) and Skins.selected(d, 4) == "" and not (d["skinPick"] as Dictionary).has("4"), "voltar ao normal limpa a escolha")
	# Migrate: completa a linha (backfill) e limpa lixo (sanitize).
	var old := {"owned": {"4": {"at": 1}}, "partner": 4, "skins": {"5": {"halloween": {"at": 50}, "naoexiste": {"at": 1}}, "99999": {"halloween": {"at": 1}}, "133": {"halloween": {"at": 1}}},
		"skinPick": {"6": "halloween", "7": "halloween", "4": 3}}
	var m: Dictionary = root.get_node("SaveGame").call("migrate", old)
	_check((m["skins"] as Dictionary).has("4") and (m["skins"] as Dictionary).has("6") and int(m["skins"]["4"]["halloween"]["at"]) == 50, "migrate completa a linha com a data mais antiga")
	_check(not (m["skins"]["5"] as Dictionary).has("naoexiste") and not (m["skins"] as Dictionary).has("99999") and not (m["skins"] as Dictionary).has("133"), "migrate limpa skin e forma inválidas")
	_check(m["skinPick"] == {"6": "halloween"}, "migrate limpa a escolha que não vale (%s)" % [m["skinPick"]])
	_check(not (m["skinPick"] as Dictionary).has("7"), "escolha sem a skin sai")


## Só a forma inicial é parceiro, e a aparência vale para a linha toda (regra do dono, igual à do web).
func _base_form() -> void:
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	save.call("use_memory_defaults")
	var d: Dictionary = save.call("data")
	# Pikachu escolhido como parceiro num save antigo: passa ao Pichu, que o jogador ganha junto.
	var old := {"owned": {"25": {"at": 7}, "6": {"at": 3}}, "partner": 25}
	var m: Dictionary = save.call("migrate", old)
	_check(int(m["partner"]) == 172 and int(m["owned"]["172"]["at"]) == 7 and (m["owned"] as Dictionary).has("4"), "migrate leva o parceiro à forma inicial (%s)" % [m])
	save.call("grant_shiny", 6, "test")
	_check((cfg.get("owned") as Array).has(4), "ganhar o brilhante de uma forma evoluída dá a inicial")
	cfg.call("grant", 6)
	cfg.call("grant", 4)
	_check(not bool(cfg.call("choose_partner", 6)) and bool(cfg.call("choose_partner", 4)), "só a forma inicial vira parceiro")
	# A skin escolhida numa forma vale para a linha toda (a run começa no Pichu e evolui com ela).
	Skins.grant_line(d, 25, "pao-de-mel", 1)
	save.call("set_appearance", 26, false, "pao-de-mel")
	_check(Skins.selected(d, 172) == "pao-de-mel" and Skins.selected(d, 25) == "pao-de-mel" and Skins.selected(d, 26) == "pao-de-mel", "Pão de Mel vale para a linha (%s)" % [d["skinPick"]])
	save.call("set_appearance", 172, false, "")
	_check(Skins.selected(d, 25) == "" and Skins.selected(d, 26) == "", "voltar ao normal limpa a linha")
	save.call("use_memory_defaults")


func _save_file() -> void:
	var save: Node = root.get_node("SaveGame")
	var path0 := str(save.get("path"))
	var enabled0 := bool(save.get("enabled"))
	save.call("use_memory_defaults")
	save.set("path", "user://check_skins_save.json")
	save.set("enabled", true)
	var d: Dictionary = save.call("data")
	Skins.grant_line(d, 4, "halloween", 777)
	_check(bool(save.call("set_appearance", 4, false, "halloween")), "escolhe o Halloween")
	_check(bool(save.call("save_file")), "grava o arquivo")
	save.call("use_memory_defaults")
	save.set("enabled", true)
	save.call("load_file")
	var back: Dictionary = save.call("data")
	_check(Skins.owns(back, 6, "halloween") and int(back["skins"]["6"]["halloween"]["at"]) == 777, "skins voltam do arquivo")
	_check(str(back["skinPick"].get("4", "")) == "halloween" and str(save.call("plays_skin", 4)) == "halloween", "skinPick volta do arquivo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://check_skins_save.json"))
	save.set("path", path0)
	save.set("enabled", enabled0)
	save.call("use_memory_defaults")


func _web() -> void:
	var local: Dictionary = root.get_node("SaveGame").call("migrate", root.get_node("SaveGame").call("new_save"))
	var web := {"owned": {"4": {"at": 1}, "5": {"at": 1}}, "partner": 5, "partnerShiny": false, "shiny": {"4": {"at": 1, "from": "gacha"}},
		"skins": {"5": {"gelo-aurora": {"at": 9}}}, "skinPick": {"5": "gelo-aurora"}}
	WebImport.merge(local, web)
	root.get_node("SaveGame").call("migrate", local)
	_check((local["shinyOff"] as Dictionary).has(str(ShinyCollection.root_of(5))), "partnerShiny falso do web: a linha do parceiro usa a normal")
	_check(not local.has("partnerShiny"), "partnerShiny do web não fica no save")
	_check(Skins.owns(local, 4, "gelo-aurora") and Skins.owns(local, 6, "gelo-aurora") and Skins.selected(local, 5) == "gelo-aurora", "skins e escolha do web entram e completam a linha")
	web["partnerShiny"] = true
	WebImport.merge(local, web)
	_check(not (local["shinyOff"] as Dictionary).has(str(ShinyCollection.root_of(5))), "partnerShiny verdadeiro: a linha volta ao brilhante")


func _sprite() -> void:
	var spr := PmdSprite.new()
	root.add_child(spr)
	spr.use_line(487, _meta(487))
	spr.skin = "halloween"
	_check(_tex_path(spr).ends_with("487/halloween/Idle.png"), "Giratina com a folha Halloween (%s)" % _tex_path(spr))
	_check(int(spr.sheet_book()["Idle"]["w"]) == 146 and is_equal_approx(spr.scale.x, PmdSprite.ART * 0.5), "geometria e escala da Giratina Halloween")
	spr.shiny = true
	_check(_tex_path(spr).ends_with("487/halloween/s/Idle.png"), "Giratina Halloween brilhante")
	spr.skin = ""
	_check(_tex_path(spr).ends_with("487/s/Idle.png") and is_equal_approx(spr.scale.x, PmdSprite.ART) and int(spr.sheet_book()["Idle"]["w"]) != 146, "sem skin volta à folha e escala comuns")
	spr.use_line(109, _meta(109))
	spr.shiny = false
	spr.skin = "toxico-aurora"
	_check(_tex_path(spr).ends_with("109/Idle.png"), "Tóxico Aurora some na versão normal (%s)" % _tex_path(spr))
	spr.shiny = true
	_check(_tex_path(spr).ends_with("109/toxico-aurora/s/Idle.png"), "Tóxico Aurora com o brilhante (%s)" % _tex_path(spr))
	spr.queue_free()


func _in_run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var d: Dictionary = save.call("data")
	Skins.grant_line(d, 4, "halloween", 1)
	save.call("set_appearance", 4, false, "halloween")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for k in 6:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	var body := player.get_node("Sprite") as PmdSprite
	_check(str(player.get("run_skin")) == "halloween" and body.skin == "halloween", "a run começa com a skin escolhida")
	_check(_tex_path(body).contains("/4/halloween/"), "corpo com a folha Halloween (%s)" % _tex_path(body))
	var tints: Dictionary = player.get("skin_tints")
	_check(tints.has("fire") and Color(player.call("attack_color", "fire", Color.RED)).is_equal_approx(Color("30be4e")), "o Fogo muda de cor")
	_check(Color(player.call("attack_color", "water", Color.BLUE)) == Color.BLUE, "outro tipo fica como é")
	# Sem referência à classe ShotSystem (ela usa autoloads que o script de teste ainda não vê ao compilar).
	var shots: Node = _scene.find_child("ShotSystem", true, false)
	if shots == null:
		player.get_node("MoveBag").call("equip_initial", "ember")
		for k in 30:
			await physics_frame
		shots = _scene.find_child("ShotSystem", true, false)
	_check(shots != null and int(shots.call("skin_slot_of_type", "fire")) == 1 and int(shots.call("skin_slot_of_type", "water")) == 0, "o ShotSystem pinta só o Fogo")
	# Evolução: Charmeleon tem a skin e a leva; o Squirtle (outra linha, sem a skin) a larga.
	player.call("apply_skin", 5)
	_check(str(player.get("run_skin")) == "halloween", "a skin segue na evolução")
	player.call("apply_skin", 7)
	_check(str(player.get("run_skin")) == "" and (player.get("skin_tints") as Dictionary).is_empty() and int(shots.call("skin_slot_of_type", "fire")) == 0, "forma sem a skin a larga")
	# Atalho do dev_panel: veste a Caldeira sem tocar no save.
	player.call("debug_wear", 146, "caldeira", true)
	_check(_tex_path(body).contains("/146/caldeira/s/") and (player.get("skin_tints") as Dictionary).has("flying") and not Skins.owns(d, 146, "caldeira"), "Moltres Caldeira pelo atalho (%s)" % _tex_path(body))
	_scene.queue_free()
	await process_frame


func _meta(dex: int) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	return ((parsed as Dictionary).get(str(dex), {}) as Dictionary) if parsed is Dictionary else {}


func _tex_path(spr: PmdSprite) -> String:
	return spr.texture.resource_path if spr.texture != null else ""


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
