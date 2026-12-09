extends SceneTree

## Maestria (plano 2026-12-09-maestria): medalhas, níveis e persistência, com os números de js/data/mastery.js.
## Save só na memória (SaveGame desligado em -s): nada do disco de quem joga é lido ou gravado.

func _fail(msg: String) -> void:
	push_error(msg)
	quit(1)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var sg := root.get_node("SaveGame")
	sg.call("use_memory_defaults")
	var save: Dictionary = sg.call("data")
	for key in ["pmastery", "pmasteryXp", "pmasteryOver"]:
		if not (save.get(key) is Dictionary):
			return _fail("save novo sem %s" % key)
	# Limiar por nível (killsForLevelUp): 1500 até o 10, 3000 até o 20, 4500 até o 30.
	if Mastery.kills_for_level_up(0) != 1500 or Mastery.kills_for_level_up(9) != 1500 or Mastery.kills_for_level_up(10) != 3000 or Mastery.kills_for_level_up(19) != 3000 or Mastery.kills_for_level_up(20) != 4500:
		return _fail("killsForLevelUp errado")
	# Charmander: 1499 abates não dão medalha; o 1500º dá a 1ª (Fogo nível 1).
	var r := Mastery.end_run(4, 1499)
	if not (r["medals"] as Array).is_empty() or Mastery.level("fire") != 0 or Mastery.kills_of(4) != 1499:
		return _fail("1499 abates: %s" % str(r))
	r = Mastery.end_run(4, 1)
	if (r["medals"] as Array).size() != 1 or Mastery.level("fire") != 1 or not Mastery.done(4):
		return _fail("1500 abates: %s, nível %d" % [str(r), Mastery.level("fire")])
	if int((r["rows"] as Array)[0]["lv_from"]) != 0 or int((r["rows"] as Array)[0]["lv_to"]) != 1 or int((r["rows"] as Array)[0]["need"]) != 3000:
		return _fail("linha do fim da run: %s" % str(r["rows"]))
	# Barra: limiar de cada medalha (1×, 2×, 4× do nível atual), a ganha congelada.
	var m := Mastery.marks(4, false)
	if (m["marks"] as Array) != [1500, 3000, 6000] or int(m["count"]) != 1:
		return _fail("marcas: %s" % str(m))
	# Uma run de 4500 (total 6000) dá a 2ª (3000) e a 3ª (6000) de uma vez: Fogo nível 3; a 4ª não existe.
	r = Mastery.end_run(4, 4500)
	if (r["medals"] as Array).size() != 2 or Mastery.level("fire") != 3 or Mastery.medals(4) != Vector2i(3, 0) or Mastery.next_need(4, false) != 0:
		return _fail("6000 abates: %s, nível %d" % [str(r), Mastery.level("fire")])
	r = Mastery.end_run(4, 50000)
	if not (r["medals"] as Array).is_empty() or Mastery.level("fire") != 3:
		return _fail("medalha além da 3ª")
	# Evolução conta na linha: Charmeleon (5) soma no Charmander.
	Mastery.end_run(5, 10)
	if Mastery.kills_of(4) != 56010 or Mastery.of(5) != Mastery.of(4):
		return _fail("abates da linha: %d" % Mastery.kills_of(4))
	# Dois tipos (Bulbasaur, Planta/Veneno): 3000 abates dão Planta 1ª (1500) e 2ª (2×1500); Veneno 1ª pede o dobro (3000).
	r = Mastery.end_run(1, 3000)
	if Mastery.medals(1) != Vector2i(2, 1) or Mastery.level("grass") != 2 or Mastery.level("poison") != 1:
		return _fail("Bulbasaur: medalhas %s, Planta %d, Veneno %d" % [Mastery.medals(1), Mastery.level("grass"), Mastery.level("poison")])
	if int((r["rows"] as Array)[1]["need"]) != 6000 or not bool((r["rows"] as Array)[1]["sec"]):
		return _fail("linha do secundário: %s" % str(r["rows"]))
	if Mastery.total_levels() != 6 or Mastery.medal_count() != 6:
		return _fail("totais: %d níveis, %d medalhas" % [Mastery.total_levels(), Mastery.medal_count()])
	# Nível 10 muda o limiar: com Fogo 10, a próxima medalha de um Pokémon de Fogo pede 3000.
	(save["pmasteryOver"] as Dictionary)["fire"] = 1500 * 7
	Mastery.rebuild_xp(save)
	if Mastery.level("fire") != 10 or Mastery.need_in(save, 37, false, 0) != 3000:
		return _fail("barra antiga: Fogo %d, limiar %d" % [Mastery.level("fire"), Mastery.need_in(save, 37, false, 0)])
	(save["pmasteryOver"] as Dictionary).erase("fire")
	Mastery.rebuild_xp(save)
	# Persistência: o save vira texto e volta (SaveGame._normalize + migrate) com as mesmas medalhas e níveis.
	var text := JSON.stringify(save)
	var back: Dictionary = sg.call("migrate", sg.call("_normalize", JSON.parse_string(text)))
	if Mastery.level_in(back, "fire") != 3 or Mastery.level_in(back, "grass") != 2 or Mastery.level_in(back, "poison") != 1:
		return _fail("persistência: níveis %s" % str(back.get("pmasteryXp")))
	if (back["pmastery"]["4"]["pm"] as Array) != [1500, 3000, 6000] or int(back["pmastery"]["1"]["kills"]) != 3000:
		return _fail("persistência: registro %s" % str(back["pmastery"]))
	# Save antigo do web (done + medalNeed) e limiar pendente: sanitize normaliza e dá o que os abates já pagam.
	var old := {"pmastery": {"7": {"kills": 3100, "done": 123, "medalNeed": 1500}, "99999": {"kills": 1}}, "pmasteryXp": {}, "pmasteryOver": {"xx": 3}}
	Mastery.sanitize(old)
	if (old["pmastery"]["7"]["pm"] as Array) != [1500, 3000] or Mastery.level_in(old, "water") != 2 or old["pmastery"].has("99999") or old["pmasteryOver"].has("xx"):
		return _fail("sanitize: %s" % str(old))
	# Escala dos bônus: só a partir do nível 1; os temáticos nos níveis 10, 20 e 30.
	if not Mastery.is_theme(10) or not Mastery.is_theme(20) or not Mastery.is_theme(30) or Mastery.is_theme(9):
		return _fail("níveis temáticos fora de 10/20/30")
	var rows := Mastery.level_rows("fire")
	if rows.size() != 30 or not bool(rows[2]["got"]) or bool(rows[3]["got"]) or str(rows[9]["text"]) == "" or str(rows[0]["text"]) == "":
		return _fail("linhas do Fogo: %s" % str(rows.slice(0, 4)))
	print("MASTERY_MEDALS_OK")
	quit()
