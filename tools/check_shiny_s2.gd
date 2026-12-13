extends SceneTree

## Coleção de brilhantes no save (plano 2026-12-08-shinies, S2): grant_shiny dá a versão normal junto e propaga pela linha evolutiva (só formas com folha brilhante),
## legendário é recusado, partner_shiny só vale com o brilhante (ligado por padrão, `shinyOff` por linha), o save antigo abre sem perder nada e o round-trip no disco guarda tudo.
## Uso: godot --headless --path . --script res://tools/check_shiny_s2.gd

var _fail := ""
var _started := false
var _done := false


func _initialize() -> void:
	pass


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var cfg: Node = root.get_node("RunConfig")
	# Linha do Charmander: 4, 5, 6 (todas com folha brilhante).
	_check(str(ShinyCollection.family(5)) == "[4, 5, 6]", "linha do Charmeleon (%s)" % [ShinyCollection.family(5)])
	_check(not bool(save.call("owns_shiny", 4)) and not bool(save.call("partner_shiny")), "começa sem brilhante")
	var new_line := bool(save.call("grant_shiny", 5, "wild"))
	_check(new_line, "grant_shiny devolve true com forma nova")
	for d in [4, 5, 6]:
		_check(bool(save.call("owns_shiny", d)), "linha inteira: %d" % d)
	_check(bool(cfg.call("owns", 5)), "a versão normal de quem caiu entra junto")
	_check(not bool(save.call("grant_shiny", 6, "wild")), "repetido não é novo")
	var entry: Dictionary = (save.call("data") as Dictionary)["shiny"]["5"]
	_check(entry.has("at") and str(entry["from"]) == "wild", "guarda `at` e `from`")
	# Espécie do meio sem folha brilhante (Dewott 502): a linha 501 e 503 entra, a 502 não.
	_check(str(ShinyCollection.family(502)) == "[501, 502, 503]", "linha do Dewott (%s)" % [ShinyCollection.family(502)])
	save.call("grant_shiny", 501, "wild")
	_check(bool(save.call("owns_shiny", 501)) and bool(save.call("owns_shiny", 503)) and not bool(save.call("owns_shiny", 502)), "forma sem folha brilhante fica de fora")
	# Legendário (Articuno 144): recusado, mas o grant do normal não se perde.
	var leg_new := bool(save.call("grant_shiny", 144, "wild"))
	_check(not leg_new and not bool(save.call("owns_shiny", 144)), "legendário não tem brilhante")
	# Parceiro brilhante.
	cfg.call("choose_partner", 5)
	# Quem tem o brilhante joga com ele por padrão (plano 2026-12-10-correcoes-pos-release, item 1).
	_check(bool(save.call("partner_shiny")), "parceiro brilhante ligado por padrão")
	save.call("set_partner_shiny", false)
	_check(not bool(save.call("partner_shiny")) and not bool(save.call("plays_shiny", 4)), "versão normal escolhida vale para a linha toda")
	save.call("set_partner_shiny", true)
	_check(bool(save.call("partner_shiny")), "parceiro brilhante ligado")
	cfg.call("choose_partner", 144)
	_check(not bool(save.call("partner_shiny")), "parceiro sem o brilhante da forma não usa o brilhante")
	cfg.call("choose_partner", 4)
	save.call("set_partner_shiny", false)
	save.call("set_partner_shiny", true)
	_check(bool(save.call("partner_shiny")), "volta com o brilhante do 4")
	save.call("set_plays_shiny", 503, false)
	# Round-trip no disco.
	var path := "user://check_shiny_s2.json"
	save.set("path", path)
	save.set("enabled", true)
	save.call("commit", "wild")
	save.set("enabled", false)
	var again: Dictionary = save.get_script().call("migrate", JSON.parse_string(FileAccess.get_file_as_string(path)))
	_check((again["shiny"] as Dictionary).size() == 5 and (again["shinyOff"] as Dictionary).has(str(ShinyCollection.root_of(503))) and not (again["shinyOff"] as Dictionary).has("4"), "round-trip: 5 brilhantes e a versão de cada linha (%s)" % [(again["shiny"] as Dictionary).keys()])
	_check((again["owned"] as Dictionary).has("5") and (again["owned"] as Dictionary).has("144"), "owned preservado")
	# Save antigo (sem as chaves novas) abre sem perda.
	var old := {"v": 4, "coins": 77, "owned": {"4": {"at": 1, "from": "starter"}, "25": {"at": 2, "from": "gacha"}}, "partner": 25, "seen": {}, "starter": 4,
		"tickets": {"t1": 1, "t10": 0}, "pupg": {}, "tupg": {}, "pdiff": {}, "stats": {"runs": 3}}
	var mig: Dictionary = save.get_script().call("migrate", old)
	_check((mig["shiny"] as Dictionary).is_empty() and (mig["shinyOff"] as Dictionary).is_empty() and int(mig["coins"]) == 77 and (mig["owned"] as Dictionary).size() == 3 and int(mig["partner"]) == 172, "save antigo abre sem perda (e ganha o Pichu, inicial do Pikachu)")
	# `partnerShiny` antigo sai na migração (virou `shinyOff`, com o brilhante ligado por padrão).
	var bad := old.duplicate(true)
	bad["partnerShiny"] = false
	var fixed: Dictionary = save.get_script().call("migrate", bad)
	_check(not fixed.has("partnerShiny") and (fixed["shinyOff"] as Dictionary).is_empty(), "partnerShiny antigo sai na migração")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SHINY_S2_OK")
		quit()
	_done = true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
