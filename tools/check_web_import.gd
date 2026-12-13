extends SceneTree

## Importação da partida do web (plano docs/plans/2026-12-13-importar-partida-web.md). Uso:
##   godot --headless --path . --script res://tools/check_web_import.gd
## Confere: o arquivo de exportação é lido (envelope e save cru) e os não-web são recusados; a fusão leva o máximo
## (moedas, vínculo, megapedras), a menor data (`at`), o IV de maior soma, o booleano em "ou", a união das listas de
## texto e mantém o que o Godot já tinha quando o web não tem; chave só do web (skins) entra como veio; `v`/`name`
## não entram; importar duas vezes dá o mesmo save; e `apply` grava no SaveGame com cópia de segurança.

const SAMPLE := "res://tools/fixtures/web_export_sample.json"

var _fail := ""


func _initialize() -> void:
	# Os autoloads só se enxergam (SaveGame → RunConfig) com a árvore ativa.
	await process_frame
	var save: Node = root.get_node("SaveGame")
	# Rodando como script o save vem desligado; liga num arquivo próprio, nunca o da partida.
	save.set("path", "user://check_web_import.json")
	save.set("enabled", true)
	var text := FileAccess.get_file_as_string(SAMPLE)
	# Leitura: envelope válido; recusas.
	var ok := WebImport.read_export(text)
	_check(ok["ok"], "envelope devia ser lido: %s" % ok["error"])
	_check(WebImport.read_export("não é json")["ok"] == false, "texto que não é JSON devia ser recusado")
	_check(WebImport.read_export('{"app":"outro","format":1,"save":{"owned":{"4":{}}}}')["ok"] == false, "outro app devia ser recusado")
	_check(WebImport.read_export('{"app":"apokelypse-web","format":9,"save":{"owned":{"4":{}}}}')["ok"] == false, "formato 9 devia ser recusado")
	_check(WebImport.read_export('{"app":"apokelypse-web","format":1,"save":{"owned":{}}}')["ok"] == false, "sem Pokémon devia ser recusado")
	_check(WebImport.read_export('{"owned":{"4":{"at":5}},"coins":3}')["ok"], "save cru devia ser lido")
	# Fusão contra um save novo do Godot com as mesmas coisas em valores diferentes.
	var local: Dictionary = save.call("migrate", save.call("new_save"))
	local["coins"] = 900
	local["owned"]["4"] = {"at": 200, "from": "starter", "iv": {"hp": 10, "atk": 10, "spd": 10}}
	local["pbond"] = {"6": 1500}
	local["mstones"] = {"6": {"c": 1}}
	local["ptm"] = ["ember"]
	local["pnat"] = ["Modest", 42]
	local["tickets"] = {"t1": 0, "t10": 0}
	local["partner"] = 25
	var web: Dictionary = WebImport.read_export(text)["save"]
	WebImport.merge(local, web)
	_check(int(local["coins"]) == 900, "moedas: máximo (900), veio %s" % local["coins"])
	_check(int(local["owned"]["4"]["at"]) == 100, "data de conquista: a menor (100), veio %s" % local["owned"]["4"]["at"])
	_check(int(local["owned"]["4"]["iv"]["hp"]) == 31, "IV: o de maior soma (31), veio %s" % local["owned"]["4"]["iv"])
	_check(local["owned"].has("25") and int(local["owned"]["25"]["at"]) == 50, "Pokémon só do web entra")
	_check(local["shiny"].has("4"), "brilhante do web entra")
	_check(int(local["pbond"]["6"]) == 1500, "vínculo: máximo (1500), veio %s" % local["pbond"])
	_check(int(local["mstones"]["6"]["c"]) == 3 and int(local["mstones"]["6"]["u"]) == 2, "megapedras: máximo por raridade: %s" % local["mstones"])
	_check(bool(local["pmastery"]["4"]["done"]) and int(local["pmastery"]["4"]["kills"]) == 40, "maestria: entra")
	_check(local["ptm"] == ["ember", "flamethrower"], "lista de golpes: união, veio %s" % [local["ptm"]])
	_check(local["pnat"] == ["Modest", 42], "lista mista fica a do Godot: %s" % [local["pnat"]])
	_check(int(local["tickets"]["t1"]) == 2, "tickets: máximo (2), veio %s" % local["tickets"])
	_check(int(local["stats"]["runs"]) >= 7 and int(local["stats"]["bestTime"]) >= 300, "estatísticas: máximo: %s" % local["stats"])
	_check(local["skins"]["4"]["halloween"]["at"] == 300 and local["skinPick"]["4"] == "halloween", "skins e skinPick do web entram como vieram")
	_check(int(local["v"]) == 4 and int(local["updated"]) != 1702000000000 and not local.has("name"),"v, name e updated não vêm do web")
	_check(int(local["partner"]) == 4, "parceiro: o do web (4), veio %s" % local["partner"])
	# Idempotente: importar de novo não muda nada.
	var once := JSON.stringify(local)
	WebImport.merge(local, web)
	_check(JSON.stringify(local) == once, "importar duas vezes devia dar o mesmo save")
	# O save do web não é mexido pela fusão (cópias, não referências).
	local["ptm"].append("nova")
	_check(not (web["ptm"] as Array).has("nova"), "a fusão não pode compartilhar listas com o arquivo")
	# apply: grava no SaveGame e diz o que entrou (isolado pelo run_checks: save próprio).
	var applied := WebImport.apply(save, text)
	_check(applied["ok"], "apply devia gravar: %s" % applied["error"])
	_check(int(applied["owned_added"]) >= 1, "apply: Pokémon novos: %s" % applied)
	_check((save.call("data")["owned"] as Dictionary).has("25"), "apply: 25 no save do Godot")
	# O jogo aberto passa a ver a partida importada, e o commit seguinte não a desfaz.
	var cfg: Node = root.get_node("RunConfig")
	_check((cfg.get("owned") as Array).has(25), "apply: 25 no RunConfig")
	_check(int(cfg.get("dex")) == 4, "apply: parceiro no RunConfig: %s" % cfg.get("dex"))
	save.call("pull_from_config")
	_check(int(save.call("data")["partner"]) == 4 and int(save.call("data")["tickets"]["t1"]) >= 2, "commit depois de importar mantém parceiro e tickets")
	var bad := WebImport.apply(save, "{}")
	_check(not bad["ok"], "apply recusa arquivo ruim")

	if _fail == "":
		print("check_web_import: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
