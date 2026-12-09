extends SceneTree

## Coleção e vagas de traits no save (plano 2026-12-09-traits). Uso: godot --headless --path . --script res://tools/check_trait_save.gd
## Confere: save novo tem `ptraitOwn`/`ptraitSel` vazios; grant guarda na RAIZ da linha (Charmeleon → Charmander), recusa
## repetida e inválida e vai para a 1ª vaga vazia; equipar/desequipar por índice de vaga, sem equipar o que não tem e
## sem a mesma trait em duas vagas; limite de vagas (1 hoje) e com capacidade forçada 3 (equipa 3 diferentes; a 4ª vaga
## não existe; voltar a 1 corta a lista); migração saneia o que veio do disco (ids ruins, linha desconhecida, vaga com
## trait que não tem, repetida, lista maior) e a ida/volta pelo JSON mantém tudo; um save do web (formato
## ptraitOwn/ptraitSel) é lido como está.

var _fail := ""


func _initialize() -> void:
	var save: Node = root.get_node("SaveGame")
	var fresh: Dictionary = save.call("new_save")
	_check(fresh.get("ptraitOwn") is Dictionary and (fresh["ptraitOwn"] as Dictionary).is_empty(), "save novo sem ptraitOwn")
	_check(fresh.get("ptraitSel") is Dictionary and (fresh["ptraitSel"] as Dictionary).is_empty(), "save novo sem ptraitSel")
	var d: Dictionary = save.call("migrate", save.call("new_save"))
	_check(Traits.equipped(d, 4) == [""], "vagas vazias: %s" % [Traits.equipped(d, 4)])
	# Ganhar: na raiz, primeira vaga vazia, sem repetir.
	_check(Traits.grant(d, 5, "atk:2"), "grant atk:2 em Charmeleon")
	_check((d["ptraitOwn"] as Dictionary).has("4") and not (d["ptraitOwn"] as Dictionary).has("5"), "devia guardar na raiz 4: %s" % d["ptraitOwn"])
	_check(Traits.owns(d, 6, "atk:2") and Traits.equipped(d, 4) == ["atk:2"], "auto-equipar na vaga vazia: %s" % [Traits.equipped(d, 4)])
	_check(not Traits.grant(d, 4, "atk:2"), "repetida não devia entrar")
	_check(not Traits.grant(d, 4, "atk:9") and not Traits.grant(d, 4, "legpow:x"), "inválida não devia entrar")
	_check(Traits.grant(d, 4, "typeAtk:fire:4"), "grant typeAtk")
	_check(Traits.equipped(d, 4) == ["atk:2"], "vaga cheia: a nova não troca a equipada")
	_check(Traits.owned(d, 4) == ["typeAtk:fire:4", "atk:2"], "ordem (mais rara primeiro): %s" % [Traits.owned(d, 4)])
	# Equipar e desequipar por índice.
	_check(Traits.equip(d, 4, 0, "typeAtk:fire:4") and Traits.equipped(d, 4) == ["typeAtk:fire:4"], "equipar vaga 0")
	_check(not Traits.equip(d, 4, 1, "atk:2"), "vaga 1 não existe com 1 vaga")
	_check(not Traits.equip(d, 4, 0, "crit:4"), "não devia equipar o que não tem")
	_check(not Traits.equip(d, 7, 0, "atk:2"), "não devia equipar trait de outra linha")
	_check(Traits.unequip(d, 4, 0) and Traits.equipped(d, 4) == [""], "desequipar")
	_check(not Traits.unequip(d, 4, 0), "desequipar vaga vazia devia falhar")
	_check(Traits.equip(d, 4, 0, "atk:2"), "reequipar")
	# Várias vagas (capacidade forçada, como a maestria fará).
	Traits.grant(d, 4, "hp:1")
	Traits.slots_override = 3
	_check(Traits.equipped(d, 4) == ["atk:2", "", ""], "3 vagas: %s" % [Traits.equipped(d, 4)])
	_check(Traits.equip(d, 4, 1, "typeAtk:fire:4") and Traits.equip(d, 4, 2, "hp:1"), "equipar vagas 1 e 2")
	_check(Traits.equipped(d, 4) == ["atk:2", "typeAtk:fire:4", "hp:1"], "3 equipadas: %s" % [Traits.equipped(d, 4)])
	_check(not Traits.equip(d, 4, 3, "atk:2"), "vaga 3 não existe")
	# A mesma trait em outra vaga sai da antiga (db.js setTraitSlot).
	_check(Traits.equip(d, 4, 2, "atk:2") and Traits.equipped(d, 4) == ["", "typeAtk:fire:4", "atk:2"], "mover entre vagas: %s" % [Traits.equipped(d, 4)])
	_check(Traits.slot_of(d, 4, "atk:2") == 2 and Traits.slot_of(d, 4, "hp:1") == -1, "slot_of")
	# Nova trait vai para a primeira vaga vazia.
	_check(Traits.grant(d, 4, "spd:0") and Traits.equipped(d, 4)[0] == "spd:0", "grant na vaga 0 vazia: %s" % [Traits.equipped(d, 4)])
	# Ida e volta pelo JSON (como o arquivo) com 3 vagas.
	var back: Dictionary = save.call("migrate", save.call("_normalize", JSON.parse_string(JSON.stringify(d))))
	_check(Traits.equipped(back, 4) == ["spd:0", "typeAtk:fire:4", "atk:2"], "JSON 3 vagas: %s" % [Traits.equipped(back, 4)])
	_check(Traits.owned(back, 4).size() == 4, "JSON coleção: %s" % [Traits.owned(back, 4)])
	# Voltar a 1 vaga: a lista é cortada no saneamento (como o web) e só a 1ª fica.
	Traits.slots_override = 0
	var one: Dictionary = save.call("migrate", save.call("_normalize", JSON.parse_string(JSON.stringify(back))))
	_check(Traits.equipped(one, 4) == ["spd:0"] and ((one["ptraitSel"] as Dictionary)["4"] as Array).size() == 1, "1 vaga: %s" % [one["ptraitSel"]])
	# Saneamento do que veio do disco.
	var dirty := {"v": 4, "created": 1, "owned": {"4": {"at": 1}}, "partner": 4,
		"ptraitOwn": {"4": {"atk:2": true, "nada:1": true, "cdr:0": true}, "99999": {"atk:1": true}, "abc": {"atk:1": true}, "7": "ruim"},
		"ptraitSel": {"4": ["crit:4", "atk:2", "atk:2"], "1": ["atk:1"], "zz": []}}
	var m: Dictionary = save.call("migrate", dirty)
	_check((m["ptraitOwn"] as Dictionary).keys() == ["4"], "linhas que sobram: %s" % [(m["ptraitOwn"] as Dictionary).keys()])
	_check(((m["ptraitOwn"] as Dictionary)["4"] as Dictionary).keys() == ["atk:2"], "ids que sobram: %s" % [(m["ptraitOwn"] as Dictionary)["4"]])
	_check((m["ptraitSel"] as Dictionary).keys() == ["4"] and Array((m["ptraitSel"] as Dictionary)["4"]) == [null], "vagas saneadas: %s" % [m["ptraitSel"]])
	# Save do web: lido como está.
	var web := {"v": 4, "created": 1, "owned": {"1": {"at": 1}}, "partner": 1, "ptraitOwn": {"1": {"typeDef:fire:1": true, "xp:3": true}}, "ptraitSel": {"1": ["xp:3"]}}
	var w: Dictionary = save.call("migrate", web)
	_check(Traits.equipped(w, 2) == ["xp:3"] and Traits.owned(w, 3) == ["xp:3", "typeDef:fire:1"], "save do web: %s %s" % [Traits.equipped(w, 2), Traits.owned(w, 3)])
	_check(Traits.owned_total(w) == 2, "total %d" % Traits.owned_total(w))
	if _fail == "":
		print("check_trait_save: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
