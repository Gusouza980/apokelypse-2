extends SceneTree

## Compra, saldo, uso e persistência da Loja Kecleon (plano 2026-12-09-loja-kecleon).
## Uso: godot --headless --path . --script res://tools/check_shop_buy.gd
## Confere: Menta 1500 desconta e vai para a Mochila; sem moedas não compra; MT fora do dia não compra; MT do dia que o
## parceiro aprende (Garra de Dragão, 780 em 09/12/2026) compra; a mesma MT só 1 vez por dia de Brasília (a 2ª é
## bloqueada mesmo com outra linha que aprende; com a data injetada no dia seguinte, compra de novo e o save só guarda o
## dia da última compra); a Menta não tem limite; MT que ninguém seu aprende é bloqueada; ensinar gasta a
## MT e grava na raiz (Charmeleon já sabe por ser da linha); não ensina de novo nem sem MT; a Menta troca a natureza da
## linha (Natures.of_save) e se gasta, igual à atual recusa; o save vai e volta do disco com tudo (bag, tms, ptm, pnat) e
## o save sem as chaves ganha as vazias na migração.

const DAY := "20261209"
const FILE := "user://shop_check_save.json"

var _fails: Array[String] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails.append(msg)
		push_error(msg)


func _process(_delta: float) -> bool:
	KecleonShop.day_override = DAY
	var s := {"coins": 2000, "partner": 4, "created": 0}
	var owned := [4]
	# Menta.
	var r := KecleonShop.buy(s, "mint", owned)
	_check(bool(r["ok"]) and int(s["coins"]) == 500 and KecleonShop.count(s, "mint") == 1, "Menta: %s %s" % [str(r), str(s)])
	r = KecleonShop.buy(s, "mint", owned)
	_check(not bool(r["ok"]) and str(r["error"]) == "Moedas insuficientes." and int(s["coins"]) == 500, "sem moedas: %s" % str(r))
	_check(not bool(KecleonShop.buy(s, "cap", owned)["ok"]), "cápsula não está à venda no port")
	# MT fora do dia.
	s["coins"] = 5000
	r = KecleonShop.buy(s, "tm:flamethrower", owned)
	_check(not bool(r["ok"]) and str(r["error"]).contains("não está à venda"), "fora do dia: %s" % str(r))
	# MT do dia que o Charmander aprende.
	_check(KecleonShop.daily_tms(s).has("dragon-claw") and KecleonShop.tm_price("dragon-claw") == 780, "Garra de Dragão à venda por 780")
	r = KecleonShop.buy(s, "tm:dragon-claw", owned)
	_check(bool(r["ok"]) and int(s["coins"]) == 4220 and KecleonShop.tm_count(s, "dragon-claw") == 1, "MT: %s %s" % [str(r), str(s)])
	# Limite diário (plano, Ajustes pós-aprovação): a mesma MT só 1 vez por dia, mesmo com outra linha que aprende.
	_check(KecleonShop.bought_today(s, "dragon-claw") == 1 and KecleonShop.bought_today_total(s) == 1, "comprada hoje: %s" % str(s.get("tmbuy")))
	r = KecleonShop.buy(s, "tm:dragon-claw", owned)
	_check(not bool(r["ok"]) and str(r["error"]) == "Já comprou esta MT hoje." and int(s["coins"]) == 4220, "2ª no mesmo dia: %s" % str(r))
	owned = [4, 5, 158]
	_check(KecleonShop.learners(s, owned, "dragon-claw").size() == 2, "Charmander e Charmeleon contam como 1 linha")
	r = KecleonShop.buy(s, "tm:dragon-claw", owned)
	_check(not bool(r["ok"]) and str(r["error"]) == "Já comprou esta MT hoje.", "2ª no mesmo dia, com 2 linhas: %s" % str(r))
	# Troca de dia (data injetada): 31/12/2027 também vende a Garra de Dragão; o que foi comprado ontem não conta.
	KecleonShop.day_override = "20271231"
	_check(KecleonShop.daily_tms(s).has("dragon-claw"), "Garra de Dragão à venda em 31/12/2027")
	_check(KecleonShop.bought_today(s, "dragon-claw") == 0 and KecleonShop.bought_today_total(s) == 0, "reset na troca de dia")
	_check(KecleonShop.block_reason(s, "tm:dragon-claw", owned) == "", "no dia seguinte compra: %s" % KecleonShop.block_reason(s, "tm:dragon-claw", owned))
	r = KecleonShop.buy(s, "tm:dragon-claw", owned)
	_check(bool(r["ok"]) and KecleonShop.tm_count(s, "dragon-claw") == 2 and int(s["coins"]) == 3440, "compra no dia seguinte: %s %s" % [str(r), str(s)])
	_check((s["tmbuy"] as Dictionary).keys() == ["20271231"], "só o dia da última compra fica gravado: %s" % str(s["tmbuy"]))
	# Cópia extra com 2 cópias e 2 linhas: o limite é só o do dia (o bloqueio "cópias cobrem as linhas" saiu).
	_check(KecleonShop.block_reason(s, "tm:dragon-claw", owned, "20261209") == "", "no dia 09/12 de novo, sem compra gravada, libera: %s" % KecleonShop.block_reason(s, "tm:dragon-claw", owned, "20261209"))
	_check(KecleonShop.bought_today(s, "dragon-claw", "20271231") == 1, "dia passado como argumento")
	KecleonShop.day_override = DAY
	# A Menta não tem limite diário.
	s["coins"] = int(s["coins"]) + 3000
	_check(bool(KecleonShop.buy(s, "mint", owned)["ok"]) and bool(KecleonShop.buy(s, "mint", owned)["ok"]), "duas Mentas no mesmo dia")
	_check(KecleonShop.count(s, "mint") == 3 and int(s["coins"]) == 3440, "Mentas: %s" % str(s))
	s["bag"] = {"mint": 1}
	# Ninguém aprende: Corte Psíquico (só psíquicos como Abra, Mewtwo...).
	r = KecleonShop.buy(s, "tm:psycho-cut", owned)
	_check(not bool(r["ok"]) and str(r["error"]) == "Nenhum Pokémon seu aprende.", "ninguém aprende: %s" % str(r))
	# Ensinar.
	_check(KecleonShop.teach(s, 4, "dragon-claw"), "ensina ao Charmander")
	_check(KecleonShop.tm_count(s, "dragon-claw") == 1 and KecleonShop.taught(s, 4) == (["dragon-claw"] as Array[String]), "gastou e gravou: %s" % str(s))
	_check(KecleonShop.taught(s, 6) == (["dragon-claw"] as Array[String]), "Charizard (mesma linha) também sabe")
	_check(not KecleonShop.teach(s, 5, "dragon-claw"), "Charmeleon não reaprende")
	_check(not KecleonShop.teach(s, 1, "dragon-claw"), "Bulbasaur não aprende Garra de Dragão")
	_check(KecleonShop.teach(s, 158, "dragon-claw") and KecleonShop.tm_count(s, "dragon-claw") == 0 and not (s["tms"] as Dictionary).has("dragon-claw"), "Totodile gasta a última")
	_check(not KecleonShop.teach(s, 159, "dragon-claw"), "sem MT não ensina")
	_check(not KecleonShop.learnable(s, 4).has("dragon-claw") and KecleonShop.learners(s, owned, "dragon-claw").is_empty(), "já sabida sai das que aprende")
	# Menta.
	var before := Natures.of_save(s, 5)
	_check(before == "hardy", "created 0 = neutra")
	_check(not KecleonShop.use_mint(s, 5, "hardy"), "a mesma natureza recusa")
	_check(KecleonShop.use_mint(s, 5, "adamant"), "usa a Menta no Charmeleon")
	_check(Natures.of_save(s, 4) == "adamant" and Natures.of_save(s, 6) == "adamant" and KecleonShop.count(s, "mint") == 0, "natureza da linha: %s" % str(s))
	_check(not KecleonShop.use_mint(s, 4, "modest"), "sem Menta não troca")
	_check(not KecleonShop.use_mint(s, 4, "nope"), "natureza inválida")
	# Disco: grava e lê de volta.
	var save: Node = root.get_node("SaveGame")
	save.set("path", FILE)
	save.set("enabled", true)
	var data: Dictionary = save.call("data")
	for k: String in ["coins", "bag", "tms", "ptm", "pnat", "tmbuy"]:
		data[k] = s.get(k, {})
	data["bag"] = {"mint": 3, "cap": 2}
	data["tms"] = {"ice-beam": 1}
	_check(bool(save.call("save_file")), "gravou")
	data["ptm"] = {}
	save.call("load_file")
	var back: Dictionary = save.call("data")
	_check(int(back["coins"]) == 3440, "moedas voltaram: %s" % str(back["coins"]))
	_check(KecleonShop.count(back, "mint") == 3 and int((back["bag"] as Dictionary).get("cap", 0)) == 2, "Mochila voltou (cápsula do web preservada): %s" % str(back["bag"]))
	_check(KecleonShop.tm_count(back, "ice-beam") == 1, "MT na Mochila voltou")
	_check(KecleonShop.taught(back, 4) == (["dragon-claw"] as Array[String]) and KecleonShop.taught(back, 158) == (["dragon-claw"] as Array[String]), "ptm voltou: %s" % str(back["ptm"]))
	_check(Natures.of_save(back, 4) == "adamant", "pnat voltou")
	_check(KecleonShop.bought_today(back, "dragon-claw", "20271231") == 1, "tmbuy voltou: %s" % str(back.get("tmbuy")))
	# Save antigo sem as chaves.
	var old: Dictionary = save.call("migrate", {"coins": 10, "owned": {"4": {}}})
	for k: String in ["bag", "tms", "ptm", "pnat", "tmbuy"]:
		_check(old.get(k) is Dictionary, "migração cria %s" % k)
	save.set("enabled", false)
	for f in [FILE, "user://shop_check_save.bak.json", "user://shop_check_save.tmp.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	KecleonShop.day_override = ""
	if _fails.is_empty():
		print("check_shop_buy: OK")
		quit(0)
	else:
		print("check_shop_buy: FALHOU %d" % _fails.size())
		quit(1)
	return true
