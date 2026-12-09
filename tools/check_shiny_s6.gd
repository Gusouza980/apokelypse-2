extends SceneTree

## Sorte brilhante do treinador (plano 2026-12-08-shinies, S6; web trainer.js shinyBonus): cada nível soma 0,2 à chance de brilhante selvagem (nível 5: o dobro).
## Aparece no painel das melhorias do treinador.
## Uso: godot --headless --path . --script res://tools/check_shiny_s6.gd

var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 5)


func _process(_delta: float) -> bool:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var up: Node = root.get_node("Upgrades")
	var sw := load("res://scripts/shiny_wild.gd") as GDScript
	_check((up.call("ids", "trainer") as Array).has("shiny"), "a melhoria aparece no painel do treinador")
	var counts: Array[int] = []
	for level in [0, 5]:
		(save.call("data") as Dictionary)["tupg"] = {"shiny": level} if level > 0 else {}
		up.call("begin_run", 4)
		_check(absf(float(up.get("run_shiny_luck")) - 0.2 * float(level)) < 0.0001, "nível %d: sorte %s" % [level, up.get("run_shiny_luck")])
		root.get_node("Rng").call("begin_run", 11)
		var n := 0
		for k in 160000:
			if bool(sw.call("roll", 25)):
				n += 1
		counts.append(n)
	_check(counts[0] > 25 and counts[0] < 55, "sem nível: ~39 em 160000 (%s)" % counts[0])
	_check(float(counts[1]) > float(counts[0]) * 1.5 and float(counts[1]) < float(counts[0]) * 2.6, "nível 5 dobra: %s contra %s" % [counts[1], counts[0]])
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SHINY_S6_OK ", counts)
		quit()
	return true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
