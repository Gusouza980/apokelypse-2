extends SceneTree

## Diário, dados e regras (plano diario-missoes, T1): sorteio igual ao do web (vetores gerados
## rodando js/systems/progress.js no node), semana ISO, avanço, prêmio, troca e conquistas.
## Só memória.

## Saída do node com o código do web (rng, pickSet e os modelos de js/data/missions.js).
const REF := '[{"seed":"d202611291732900000123","firsts":[0.1439751572906971,0.0752004508394748,0.6272846406791359],"daily":[["killType",30,"bug"],["boss",2,null],["chest",1,null]]},{"seed":"d202611301732900000123","firsts":[0.8440187333617359,0.2141465183813125,0.9362297251354903],"daily":[["item",1,null],["evolve",1,null],["playType",3,"fire"]]},{"seed":"d2027010142","firsts":[0.3733876571059227,0.5990958069451153,0.5685658329166472],"daily":[["level",12,null],["coins",300,null],["kill",300,null]]},{"seed":"d202612011764000000000","firsts":[0.2570129274390638,0.9829512247815728,0.3996911011636257],"daily":[["survive",9,null],["boss",2,null],["playType",3,"poison"]]},{"seed":"d202612157","firsts":[0.9594236032571644,0.8306072563864291,0.7795549423899502],"daily":[["evolve",1,null],["playType",3,"psychic"],["kill",300,null]]},{"seed":"d202611290","firsts":[0.9734360894653946,0.5135481138713658,0.8698119462933391],"daily":[["evolve",1,null],["playType",3,"fire"],["item",1,null]]},{"seed":"w2026-481732900000123","weekly":[["wrift",2,null],["wkill",4000,null]]},{"seed":"w2027-0142","weekly":[["wevolve",3,null],["wdaily",8,null]]},{"seed":"w2026-500","weekly":[["wsurvive",12,null],["wboss",6,null]]}]'
const UNSUPPORTED: Array[String] = []

var _wait := 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var j: Node = root.get_node("Journal")
	var ref: Array = JSON.parse_string(REF)
	for row: Dictionary in ref:
		var seed := str(row["seed"])
		if row.has("firsts"):
			var r: RefCounted = j.get_script().WebRng.new(seed)
			for want in row["firsts"]:
				var got: float = r.call("next")
				if absf(got - float(want)) > 1e-12:
					return _fail("gerador %s: %s != %s" % [seed, got, want])
		var key := "daily" if row.has("daily") else "weekly"
		var defs: Array = j.get("_daily") if key == "daily" else j.get("_weekly")
		var n := 3 if key == "daily" else 2
		var got_set: Array = j.call("pick_set", defs, n, j.get_script().WebRng.new(seed))
		var web: Array = row[key]
		# Igual ao web até o primeiro sorteio que o port não avança; depois, só ids suportados.
		for i in web.size():
			if UNSUPPORTED.has(str(web[i][0])):
				break
			var m: Dictionary = got_set[i]
			var same_param: bool = (m["param"] == null and web[i][2] == null) or str(m["param"]) == str(web[i][2])
			if str(m["id"]) != str(web[i][0]) or int(m["goal"]) != int(web[i][1]) or not same_param:
				return _fail("sorteio %s pos %d: %s != %s" % [seed, i, m, web[i]])
		if got_set.size() != n:
			return _fail("faltou missao %s" % seed)
		for m in got_set:
			if UNSUPPORTED.has(str(m["id"])):
				return _fail("sorteou missao sem sistema %s" % seed)
	# Semana ISO: 29/11/2026 domingo = 2026-W48; 01/01/2027 sexta = 2026-W53.
	if j.call("iso_week", 2026, 11, 29) != Vector2i(2026, 48) or j.call("iso_week", 2027, 1, 1) != Vector2i(2026, 53) or j.call("iso_week", 2026, 12, 28) != Vector2i(2026, 53):
		return _fail("semana iso")
	# Missões do save: dia fixo, mesma semente do web (id do dia + created).
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	data["created"] = 42
	data["missions"] = {}
	j.set("today_override", "2027-01-01")
	var mm: Dictionary = j.call("ensure")
	if str(mm["day"]) != "d20270101" or str(mm["week"]) != "w2026-53":
		return _fail("periodos %s %s" % [mm["day"], mm["week"]])
	var ids: Array = []
	for m in mm["daily"]:
		ids.append(str(m["id"]))
	if ids != ["level", "coins", "kill"]:
		return _fail("diarias do save %s" % str(ids))
	# Avanço: kill soma; level guarda o maior; coins soma o valor do evento (180 + 150).
	j.call("advance", "kill", {"types": ["normal"], "boss": false, "count": 120})
	j.call("advance", "runEnd", {"types": ["fire"], "level": 9, "minutes": 4, "coins": 180})
	j.call("advance", "runEnd", {"types": ["fire"], "level": 13, "minutes": 2, "coins": 150})
	var by := {}
	for m in mm["daily"]:
		by[str(m["id"])] = m
	if int(by["kill"]["prog"]) != 120 or int(by["level"]["prog"]) != 13 or int(by["coins"]["prog"]) != 330:
		return _fail("avanco %s" % str(by))
	if int(j.call("pending")) != 2:
		return _fail("pendentes %d" % int(j.call("pending")))
	# Prêmio: level 12 → 2 tickets + 200 moedas; uma vez só; conta missionsDone.
	var cfg: Node = root.get_node("RunConfig")
	cfg.tickets = 0
	data["coins"] = 0
	if not bool(j.call("claim", by["level"], false)) or bool(j.call("claim", by["level"], false)):
		return _fail("pegar premio")
	if int(cfg.tickets) != 2 or int(data["coins"]) < 200 or int(data["stats"]["missionsDone"]) != 1:
		return _fail("premio pago: t %d moedas %d feitas %s" % [cfg.tickets, data["coins"], data["stats"].get("missionsDone")])
	# Troca: uma por dia, sem repetir missão; pega não troca.
	if bool(j.call("reroll", ids.find("level"))):
		return _fail("trocou missao pega")
	if not bool(j.call("reroll", ids.find("kill"))) or bool(j.call("reroll", ids.find("coins"))):
		return _fail("troca uma vez por dia")
	var after: Array = []
	for m in mm["daily"]:
		after.append(str(m["id"]))
	if after.size() != 3 or after.count(after[2]) != 1 or UNSUPPORTED.has(after[2]):
		return _fail("troca repetiu %s" % str(after))
	# Conquistas: dadas uma vez, com prêmio (own1 → 100 moedas; kills1k → 2 tickets).
	data["ach"] = {}
	data["stats"]["totalKills"] = 1500
	var before := int(data["coins"])
	var got := int(j.call("check_achievements"))
	if not bool(j.call("has_ach", "own1")) or not bool(j.call("has_ach", "kills1k")) or bool(j.call("has_ach", "kills10k")):
		return _fail("conquistas")
	if int(data["coins"]) < before + 100 or int(j.call("check_achievements")) != 0 or got < 2:
		return _fail("conquista paga de novo")
	if (j.call("achievements") as Array).size() != 30:
		return _fail("conquistas do port")
	print("JOURNAL_T1_OK")
	quit()
	return true

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
