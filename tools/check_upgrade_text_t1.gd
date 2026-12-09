extends SceneTree

## Texto das melhorias e ícones (plano hud-melhorias, T1): cada `unit` de data/upgrades.json e
## data/trainer.json é analisado (valor por nível, % e resto da frase); total e próximo nível saem certos
## (inteiros, decimais com vírgula, negativos); todo id das melhorias que o port honra tem ícone próprio.

var _wait := 0


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var ui := load("res://scripts/upgrade_text.gd") as GDScript
	# Os casos dos dados: valor por nível, %, resto.
	var cases := {
		"+8 de vida": [8.0, false, " de vida"], "+4% de dano": [4.0, true, " de dano"],
		"-3% de recarga": [-3.0, true, " de recarga"], "+0,2 de vida/s": [0.2, false, " de vida/s"],
		"+40 moedas ao começar": [40.0, false, " moedas ao começar"], "+12% de coleta de orbes e objetos": [12.0, true, " de coleta de orbes e objetos"],
		# Cartas de nível do Treinador (plano cartas-de-nivel, C4).
		"+14% de chance de 4 cartas ao subir de nível": [14.0, true, " de chance de 4 cartas ao subir de nível"],
		"+8% de chance de escolher duas cartas": [8.0, true, " de chance de escolher duas cartas"],
		"+1 troca de cartas de nível por run": [1.0, false, " troca de cartas de nível por run"], "+1 veto de carta por run": [1.0, false, " veto de carta por run"],
	}
	for unit: String in cases:
		var p: Dictionary = ui.call("parse", unit)
		var want: Array = cases[unit]
		if not bool(p["ok"]) or not is_equal_approx(float(p["per"]), float(want[0])) or bool(p["pct"]) != bool(want[1]) or str(p["rest"]) != str(want[2]):
			return _fail("parse de '%s': %s" % [unit, str(p)])
	# Total no nível e próximo.
	var checks := [
		["+8 de vida", 3, "+24 de vida"], ["+8 de vida", 0, "+0 de vida"], ["+4% de dano", 5, "+20% de dano"],
		["-3% de recarga", 2, "-6% de recarga"], ["+0,2 de vida/s", 3, "+0,6 de vida/s"], ["+0,2 de vida/s", 5, "+1 de vida/s"],
		["+40 moedas ao começar", 4, "+160 moedas ao começar"],
		["+14% de chance de 4 cartas ao subir de nível", 5, "+70% de chance de 4 cartas ao subir de nível"],
		["+8% de chance de escolher duas cartas", 5, "+40% de chance de escolher duas cartas"], ["+1 veto de carta por run", 3, "+3 veto de carta por run"],
	]
	for c: Array in checks:
		var got := str(ui.call("total", c[0], c[1]))
		if got != str(c[2]):
			return _fail("total('%s', %d) = '%s', esperado '%s'" % [c[0], c[1], got, c[2]])
	if str(ui.call("amount", "+8 de vida", 3)) != "+24" or str(ui.call("amount", "-3% de recarga", 2)) != "-6%" or str(ui.call("amount", "+0,2 de vida/s", 3)) != "+0,6":
		return _fail("amount sem o resto da frase")
	if str(ui.call("next", "+8 de vida", 3, 10)) != "+32 de vida" or str(ui.call("next", "+8 de vida", 10, 10)) != "":
		return _fail("próximo nível e máximo")
	if not is_equal_approx(float(ui.call("value", "-3% de recarga", 4)), -12.0):
		return _fail("value")
	# Frase sem número: devolve como veio.
	if bool((ui.call("parse", "Sem número") as Dictionary)["ok"]) or str(ui.call("total", "Sem número", 2)) != "Sem número":
		return _fail("frase sem número")
	# Todos os `unit` dos dados que o port honra analisam, e têm ícone.
	for file in ["upgrades", "trainer"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
		for row: Dictionary in data["list"]:
			if not (data["port"] as Array).has(row["id"]):
				continue
			# O Repertório ("Começa com 2 golpes") não tem número: a tela mostra ATIVO; a Sorte de raridade ("Mais chance de
			# raridades altas…") também não: a tela mostra os pontos ("+N").
			# Golpe inicial e Segundo golpe inicial (melhorias-tenda-pokemon, M3) também não: a ficha mostra o ataque escolhido.
			# A Megapulseira (megaevolucao, M4) também não: nível único, a ficha mostra ATIVO.
			if not (row["id"] in ["moves", "luck", "start", "start2", "megabracelet"]) and not bool((ui.call("parse", str(row["unit"])) as Dictionary)["ok"]):
				return _fail("unit sem número: %s" % row["unit"])
			var tex := UiIcons.upgrade_icon(str(row["id"]), "poke" if file == "upgrades" else "trainer")
			if tex == null or tex.get_width() != 12 or tex.get_height() != 12:
				return _fail("ícone de %s" % row["id"])
			if not UiIcons.UPGRADE_ICON.has(row["id"]):
				return _fail("sem ícone mapeado para %s" % row["id"])
	# Os ícones novos são desenhos diferentes entre si.
	var seen := {}
	for id in ["reach", "coin", "ticket", "coins", "tmag", "heart", "paw", "ballplus", "ballfast", "allyeye", "rosette", "ball", "friends", "bond", "shots", "cards", "pair", "reroll", "ban", "clover", "flask", "hourglass", "volley", "flag1", "flag2", "toxin", "clock", "slot_start", "ball_up", "eagle", "treasure_chest", "treasure_map", "mega_bracelet", "mega_luck"]:
		var bytes := UiIcons.stat_icon(id).get_image().get_data()
		if seen.has(bytes):
			return _fail("o ícone %s é igual a %s" % [id, seen[bytes]])
		seen[bytes] = id
	print("UPGRADE_TEXT_T1_OK")
	quit()
	return true
