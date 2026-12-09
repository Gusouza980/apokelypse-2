extends SceneTree

## Gacha guarda o brilhante (plano 2026-12-08-shinies, S4; web gacha.js pull): o brilhante entra na coleção e na linha toda, não paga moedas, não se repete
## (sai outro do banner cuja linha falte; sem nenhum faltando, sai normal) e a versão normal vem junto.
## Uso: godot --headless --path . --script res://tools/check_shiny_s4.gd

var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 3)


func _process(_delta: float) -> bool:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var cfg: Node = root.get_node("RunConfig")
	var bal: Node = root.get_node("Balance")
	bal.set("gacha_shiny_chance", 1.0)
	cfg.set("tickets", 100000)
	var roll := load("res://scripts/gacha_roll.gd") as GDScript
	var banner: Array = roll.call("banner", 1)
	var lines := {}
	for d: int in banner:
		lines[ShinyCollection.family(d)[0]] = true
	var shiny_items := 0
	var normal_after := 0
	var coins0 := int(save.call("coins"))
	var first: Dictionary = {}
	for i in 3000:
		var out: Array = roll.call("pull", 1, 1)
		var item: Dictionary = out[0]
		if bool(item["shiny"]):
			shiny_items += 1
			if first.is_empty():
				first = item
			_check(bool(item["shiny_new"]) and int(item["refund"]) == 0, "brilhante novo não paga moedas (%s)" % item["refund"])
			_check(bool(save.call("owns_shiny", int(item["dex"]))) and bool(cfg.call("owns", int(item["dex"]))), "brilhante e versão normal entram (%s)" % item["dex"])
		elif shiny_items >= lines.size():
			normal_after += 1
	_check(not first.is_empty(), "saiu ao menos um brilhante")
	_check(shiny_items == lines.size(), "um brilhante por linha do banner, sem repetir: %d de %d linhas" % [shiny_items, lines.size()])
	_check(normal_after > 100, "com todos os brilhantes, sai normal (%d)" % normal_after)
	for d: int in banner:
		_check(bool(save.call("owns_shiny", d)), "linha de %d tem o brilhante" % d)
		if _fail != "":
			break
	_check(int(save.call("coins")) >= coins0, "moedas só dos repetidos normais")
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SHINY_S4_OK ", shiny_items, " brilhantes")
		quit()
	return true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
