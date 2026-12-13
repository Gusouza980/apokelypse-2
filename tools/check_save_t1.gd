extends SceneTree

## Save em disco (plano persistencia, T1): formato do web, ida e volta pelo RunConfig, chaves
## desconhecidas preservadas, migração e recuperação de arquivo corrompido. Usa arquivos próprios
## e apaga no fim; o save de quem joga não é tocado.

const FILE := "user://save_check.json"
const SIDES: Array[String] = ["user://save_check.json", "user://save_check.tmp.json", "user://save_check.bak.json", "user://save_check.bad.json"]

var _wait := 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	if bool(save.get("enabled")):
		return _fail("script -s nao desligou o disco")
	_clean()
	save.set("path", FILE)
	save.set("enabled", true)
	# 1. Sem arquivo: save novo do web (500 moedas, Charmander de início).
	save.call("load_file")
	if str(save.get("last_load")) != "new" or int(save.call("coins")) != 500 or int(cfg.dex) != 4 or cfg.owned != ([4] as Array[int]):
		return _fail("save novo")
	# 2. Ida e volta: ganha o Bulbasaur, troca o parceiro, pega tickets, grava e relê.
	cfg.grant(1)
	cfg.choose_partner(1)
	cfg.tickets = 3
	cfg.tickets_ten = 1
	if not bool(save.call("commit", "gacha")) or not FileAccess.file_exists(FILE):
		return _fail("nao gravou")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets = 0
	cfg.tickets_ten = 0
	save.call("load_file")
	if int(cfg.dex) != 1 or cfg.owned != ([1, 4] as Array[int]) or int(cfg.tickets) != 3 or int(cfg.tickets_ten) != 1:
		return _fail("ida e volta: dex %s owned %s t %s/%s" % [cfg.dex, cfg.owned, cfg.tickets, cfg.tickets_ten])
	var owned: Dictionary = save.call("data")["owned"]
	if str(owned["1"]["from"]) != "gacha" or str(owned["4"]["from"]) != "starter":
		return _fail("origem dos pokemon")
	if FileAccess.file_exists("user://save_check.tmp.json"):
		return _fail("sobrou .tmp")
	# 3. Save do web com chaves que o port não usa: preservadas; faltantes completadas; inteiros
	#    continuam inteiros no arquivo.
	var web := {"v": 4, "coins": 1234, "partner": 25, "owned": {"25": {"at": 1732900000123, "from": "gacha", "iv": {"hp": 3}}},
		"shiny": {"25": {"at": 1732900000456, "from": "gacha"}}, "pupg": {"25": {"dmg": 2}},
		"tickets": {"t1": 2, "t10": 0}, "stats": {"runs": 7, "bestTime": 512}}
	_write(FILE, JSON.stringify(web))
	save.call("load_file")
	if int(cfg.dex) != 172 or int(save.call("coins")) != 1234 or int(save.call("stat", "pulls")) != 0 or int(save.call("stat", "runs")) != 7:
		return _fail("migracao do save do web")
	save.call("save_file")
	var text := FileAccess.get_file_as_string(FILE)
	if not text.contains("\"shiny\"") or not text.contains("\"pupg\"") or not text.contains("\"iv\""):
		return _fail("perdeu chaves desconhecidas")
	if not text.contains("\"coins\": 1234,") or not text.contains("1732900000123") or text.contains("1234.0"):
		return _fail("inteiros viraram float")
	# 4. Arquivo corrompido com .bak bom: usa o .bak e guarda o ruim em .bad.
	DirAccess.copy_absolute(ProjectSettings.globalize_path(FILE), ProjectSettings.globalize_path("user://save_check.bak.json"))
	_write(FILE, "{nao e json")
	save.call("load_file")
	if str(save.get("last_load")) != "backup" or int(cfg.dex) != 172:
		return _fail("nao usou o backup: %s" % save.get("last_load"))
	if FileAccess.get_file_as_string("user://save_check.bad.json") != "{nao e json":
		return _fail("nao guardou o .bad")
	# 5. Corrompido sem .bak: começa limpo, sem travar.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_check.bak.json"))
	_write(FILE, "[1, 2")
	save.call("load_file")
	if str(save.get("last_load")) != "fresh_after_bad" or int(cfg.dex) != 4:
		return _fail("sem backup")
	_clean()
	save.set("enabled", false)
	print("SAVE_T1_OK")
	quit()
	return true

func _write(file: String, text: String) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _clean() -> void:
	for f in SIDES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

func _fail(msg: String) -> bool:
	push_error(msg)
	_clean()
	quit(1)
	return true
