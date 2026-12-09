extends SceneTree

## Acampamento mostra o progresso salvo (plano persistencia, T4): painel de recordes na aba
## Jogar (js/ui/menu.js:107-110) e moedas no rodapé. Só memória: nenhum arquivo é tocado.

var _scene: Node
var _step := 0
var _wait := 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var save: Node = root.get_node("SaveGame")
	match _step:
		0:
			var data: Dictionary = save.call("data")
			data["coins"] = 1234
			data["stats"]["runs"] = 7
			data["stats"]["bestTime"] = 512
			data["stats"]["bestLevel"] = 23
			data["stats"]["totalKills"] = 12345
			_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			var menu: Node = _scene.get_node("UI/Menu")
			var want := {"runs": "7", "best_time": "8:32", "best_level": "23", "kills": "12.345"}
			for key: String in want.keys():
				var label := menu.find_child("Recorde_" + key, true, false) as Label
				if label == null or label.text != str(want[key]):
					return _fail("recorde %s = %s" % [key, label.text if label else "?"])
			var footer: Label = menu.get("_footer")
			if not footer.text.contains("Moedas: 1.234"):
				return _fail("rodape sem moedas: %s" % footer.text)
			print("SAVE_T4_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
