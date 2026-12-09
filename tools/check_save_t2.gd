extends SceneTree

## Gravação nos eventos (plano persistencia, T2): tirada de gacha, troca de parceiro e ticket
## pego vão para o disco, e uma tirada de 10 grava uma vez só.

const FILE := "user://save_check2.json"
const SIDES: Array[String] = ["user://save_check2.json", "user://save_check2.tmp.json", "user://save_check2.bak.json", "user://save_check2.bad.json"]

var _step := 0
var _wait := 0
var _save: Node
var _cfg: Node
var _got: Array = []

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	match _step:
		0:
			_save = root.get_node("SaveGame")
			_cfg = root.get_node("RunConfig")
			_clean()
			_save.set("path", FILE)
			_save.set("enabled", true)
			_save.call("load_file")
			_cfg.tickets = 15
			# load() e não preload: gacha_roll usa o autoload Rng, que um script -s não enxerga ao compilar.
			_got = (load("res://scripts/gacha_roll.gd") as GDScript).call("pull", 10, 1)
			if _got.size() != 10:
				return _fail("tirada de 10 falhou")
			_step = 1
			_wait = 0
		1:
			if int(_save.get("writes")) != 1:
				return _fail("tirada de 10 gravou %d vezes" % int(_save.get("writes")))
			var disk := _disk()
			if int(disk["stats"]["pulls"]) != 10 or int(disk["tickets"]["t1"]) != 5:
				return _fail("pulls %s t1 %s" % [disk["stats"]["pulls"], disk["tickets"]["t1"]])
			var fresh := 0
			for row in _got:
				if bool(row["fresh"]):
					fresh += 1
					if not (disk["owned"] as Dictionary).has(str(int(row["dex"]))) or str(disk["owned"][str(int(row["dex"]))]["from"]) != "gacha":
						return _fail("pokemon novo nao salvo")
			if fresh == 0:
				return _fail("nenhum pokemon novo na tirada")
			var pick := int(_got[0]["dex"])
			_cfg.choose_partner(pick)
			_cfg.add_ticket(true)
			_step = 2
			_wait = 0
		2:
			var disk := _disk()
			if int(disk["partner"]) != int(_got[0]["dex"]) or int(disk["tickets"]["t10"]) != 1:
				return _fail("parceiro ou ticket nao gravou")
			if int(_save.get("writes")) != 2:
				return _fail("parceiro + ticket no mesmo quadro deviam gravar 1 vez (writes %d)" % int(_save.get("writes")))
			# Disco desligado (testes, estresse): nada é gravado.
			_save.set("enabled", false)
			_cfg.add_ticket(false)
			_step = 3
			_wait = 0
		3:
			if int(_save.get("writes")) != 2 or int(_disk()["tickets"]["t1"]) != 5:
				return _fail("gravou com o disco desligado")
			_clean()
			print("SAVE_T2_OK")
			quit()
			return true
	return false

func _disk() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return parsed if parsed is Dictionary else {}

func _clean() -> void:
	for f in SIDES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

func _fail(msg: String) -> bool:
	push_error(msg)
	_clean()
	quit(1)
	return true
