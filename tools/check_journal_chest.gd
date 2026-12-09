extends SceneTree

## Missão `chest` do diário (plano 2026-12-08-missao-bau-diario): só o baú com cadeado aberto avança a missão;
## o baú pequeno não; meta batida avisa e fica pronta para resgatar. Só memória.

var _scene: Node
var _step := 0
var _wait := 0


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var j: Node = root.get_node("Journal")
	match _step:
		0:
			root.get_node("SaveGame").call("data")["ach"] = {"own1": 1}
			var mm: Dictionary = j.call("ensure")
			mm["daily"] = [
				{"id": "chest", "goal": 2, "param": null, "prog": 0, "claimed": false, "told": false},
				{"id": "kill", "goal": 300, "param": null, "prog": 0, "claimed": false, "told": false},
				{"id": "boss", "goal": 1, "param": null, "prog": 0, "claimed": false, "told": false},
			]
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			var small: Node2D = null
			var bigs: Array[Node2D] = []
			for c: Node2D in get_nodes_in_group("chest"):
				if int(c.get("kind")) == 1:
					bigs.append(c)
				elif small == null:
					small = c
			if bigs.size() < 2 or small == null:
				return _fail("faltam baús no mapa (%d grandes)" % bigs.size())
			var mm: Dictionary = j.call("ensure")
			small.call("_open")
			if int(mm["daily"][0]["prog"]) != 0:
				return _fail("baú pequeno avançou a missão")
			bigs[0].call("_open")
			bigs[0].call("_open")  # repetir não conta duas vezes
			if int(mm["daily"][0]["prog"]) != 1:
				return _fail("baú com cadeado: prog %s" % mm["daily"][0]["prog"])
			bigs[1].call("_open")
			if int(mm["daily"][0]["prog"]) != 2 or not bool(j.call("is_done", mm["daily"][0])):
				return _fail("meta não bateu: prog %s" % mm["daily"][0]["prog"])
			if not str(j.call("toast_text")).begins_with("Missão concluída"):
				return _fail("aviso: %s" % j.call("toast_text"))
			print("JOURNAL_CHEST_OK")
			quit(0)
	return false


func _fail(msg: String) -> bool:
	print("ERROR: %s" % msg)
	quit(1)
	return true
