extends SceneTree

## Naturezas: tabela, efeitos e sorteio (plano 2026-12-09-naturezas-e-vitaminas).
## Uso: godot --headless --path . --script res://tools/check_nature_table.gd
## Confere: 25 naturezas, 5 neutras, cada atributo sobe em 4 e desce em 4, nenhuma sobe e desce o mesmo; os nomes do web
## (abil-pt.js), sem repetidos (Dócil e Acanhada no lugar do segundo "Mansa" e do segundo "Tímida"); Natures.apply dá ×1,1 / ×0,9 sem tocar a vida nem o pokedex.json e refaz `atk`; o hash bate bit a bit com
## o mons.js (valores tirados do Node com o código do web); created 0 = neutra; a Menta (pnat) manda; a forma evoluída usa a
## natureza da raiz; o mesmo save dá sempre a mesma natureza (sorteio determinístico).

var _fail := ""


func _initialize() -> void:
	Natures.ensure()
	_check(Natures.count() == 25, "naturezas: %d" % Natures.count())
	var neutral := 0
	var ups := {}
	var downs := {}
	for id in ["hardy", "docile", "bashful", "quirky", "serious"]:
		_check(str(Natures.info(id).get("up", "x")) == "", "%s devia ser neutra" % id)
	for key in Natures.STATS:
		ups[key] = 0
		downs[key] = 0
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/natures.json"))
	for n: Dictionary in parsed["list"]:
		var up := str(n["up"])
		var down := str(n["down"])
		if up == "":
			neutral += 1
			continue
		_check(up != down, "%s sobe e desce %s" % [n["id"], up])
		ups[up] = int(ups[up]) + 1
		downs[down] = int(downs[down]) + 1
	_check(neutral == 5, "neutras: %d" % neutral)
	for key in Natures.STATS:
		_check(int(ups[key]) == 4 and int(downs[key]) == 4, "%s sobe %d / desce %d" % [key, ups[key], downs[key]])
	_check(str(Natures.info("bold")["name"]) == "Ousada" and str(Natures.info("adamant")["name"]) == "Impassível", "nomes do web")
	# Nomes únicos (dono, 2026-12-09): o web repete "Mansa" e "Tímida"; aqui docile = "Dócil" e bashful = "Acanhada".
	var names := {}
	for n: Dictionary in parsed["list"]:
		_check(not names.has(str(n["name"])), "nome repetido: %s" % n["name"])
		names[str(n["name"])] = true
	_check(str(Natures.info("docile")["name"]) == "Dócil" and str(Natures.info("bashful")["name"]) == "Acanhada"
		and str(Natures.info("mild")["name"]) == "Mansa" and str(Natures.info("timid")["name"]) == "Tímida", "nomes das neutras renomeadas")
	# Efeito: Ousada (+Defesa −Ataque) no Charmander.
	var charm := Stats.mon_of(4)
	var bold := Natures.apply(charm, "bold")
	_check(is_equal_approx(float(bold["df"]), float(charm["df"]) * 1.1) and is_equal_approx(float(bold["pa"]), float(charm["pa"]) * 0.9), "Ousada: %s" % str(bold))
	_check(is_equal_approx(float(bold["hp"]), float(charm["hp"])) and is_equal_approx(float(bold["spd"]), float(charm["spd"])), "Ousada mexeu na vida/velocidade")
	_check(is_equal_approx(float(bold["atk"]), maxf(float(bold["pa"]), float(bold["sa"]))), "atk refeito")
	_check(is_equal_approx(float(Stats.mon_of(4)["df"]), float(charm["df"])) and not Stats.mon_of(4).has("nature"), "apply mexeu no pokedex.json")
	var modest := Stats.play_stats(Natures.apply(charm, "modest"), Ivs.neutral())
	var plain := Stats.play_stats(charm, Ivs.neutral())
	_check(float(modest["sa"]) > float(plain["sa"]) and float(modest["pa"]) < float(plain["pa"]), "Modesta nos atributos de jogo")
	_check(Natures.apply(charm, "hardy") == charm, "neutra devolve a espécie")
	_check(is_equal_approx(Natures.factor("timid", "spd"), 1.1) and is_equal_approx(Natures.factor("timid", "pa"), 0.9) and is_equal_approx(Natures.factor("timid", "df"), 1.0), "fatores")
	# Hash do mons.js (Node, código do web): created:raiz:nat → natureza.
	var web := [[1700000000000, 4, "careful"], [1700000000000, 1, "quiet"], [42, 7, "jolly"], [1764000000123, 25, "hasty"], [1, 152, "brave"]]
	for row: Array in web:
		_check(Natures.rolled(int(row[0]), int(row[1])) == str(row[2]), "hash %s:%s → %s (web %s)" % [row[0], row[1], Natures.rolled(int(row[0]), int(row[1])), row[2]])
	_check(absf(Natures.hash01("1700000000000:4:nat") - 0.53202447691001) < 1e-9, "hash01 %.12f" % Natures.hash01("1700000000000:4:nat"))
	_check(Natures.rolled(0, 4) == "hardy", "created 0 devia dar neutra")
	# Save: sorteio fixo, forma evoluída = raiz, Menta manda.
	var save := {"created": 1700000000000}
	_check(Natures.of_save(save, 4) == "careful" and Natures.of_save(save, 5) == "careful" and Natures.of_save(save, 6) == "careful", "linha do Charmander: %s %s %s" % [Natures.of_save(save, 4), Natures.of_save(save, 5), Natures.of_save(save, 6)])
	_check(Natures.of_save(save, 4) == Natures.of_save(save.duplicate(), 4), "mesmo save, mesma natureza")
	save["pnat"] = {"4": ["jolly", 123]}
	_check(Natures.of_save(save, 5) == "jolly", "Menta devia mandar: %s" % Natures.of_save(save, 5))
	save["pnat"] = {"4": ["nada", 123]}
	_check(Natures.of_save(save, 4) == "careful", "Menta inválida devia ser ignorada")
	# Distribuição: com várias contas, todas as 25 aparecem (o índice cobre a lista toda).
	var hit := {}
	for c in 400:
		hit[Natures.rolled(1000 + c * 7919, 4)] = true
	_check(hit.size() == 25, "só %d naturezas em 400 contas" % hit.size())
	_check(Natures.effect_text("bold") == "+10% Defesa · -10% Ataque", "texto: %s" % Natures.effect_text("bold"))
	_check(Natures.desc("bold").begins_with("Aguenta mais golpes físicos"), "descrição: %s" % Natures.desc("bold"))
	if _fail == "":
		print("check_nature_table: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
