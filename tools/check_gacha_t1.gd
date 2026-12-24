extends SceneTree

## Regra do gacha (planos gacha-maquina T1 e ivs-e-bolas-do-gacha T2): banner = formas iniciais com
## sprite e sem lendário, do tamanho do web nas 9 gerações; o Pokémon não tem raridade (cada item tem
## bola de 0 a 3 e IV); bola pelos pesos 50/30/18/2; novo ganha IV sorteado e guarda; repetido
## devolve moedas pela bola (brilhante: triplo), traz o IV novo e o atual (ref) e NÃO troca o IV
## do jogador; mesma seed, mesma tiragem; custos e ticket ×10. (Com -s o SaveGame fica desligado.)

var _wait := 0

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var roll := load("res://scripts/gacha_roll.gd") as GDScript
	var cfg: Node = root.get_node("RunConfig")
	var save: Node = root.get_node("SaveGame")
	var bal: Node = root.get_node("Balance")
	var rng: RandomNumberGenerator = root.get_node("Rng").gacha
	# Banner: o tamanho do bannerList do web em cada geração, sem lendário, mais o Jellicent (5ª) e a Toedscool (9ª), que o web não tem.
	var web_sizes := [63, 48, 63, 38, 64, 31, 43, 36, 48]
	var dex: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	var by_dex := {}
	for mon: Dictionary in dex:
		by_dex[int(mon["dex"])] = mon
	for g in 9:
		var list: Array[int] = roll.call("banner", g + 1)
		if list.size() != web_sizes[g]:
			return _fail("banner %d tem %d, esperado %d" % [g + 1, list.size(), web_sizes[g]])
		for d in list:
			if bool((by_dex[d] as Dictionary).get("leg", false)):
				return _fail("lendário %d no banner %d" % [d, g + 1])
	var kanto: Array[int] = roll.call("banner", 1)
	if kanto.has(144) or kanto.has(25):
		return _fail("lendário ou não inicial no banner")
	if Array(bal.get("gacha_refund")) != [12, 23, 45, 90]:
		return _fail("reembolso do balance.json: %s" % str(bal.get("gacha_refund")))
	# Todos já possuídos, IV atual conhecido: cada tiragem é repetida, paga pela bola e não troca o IV.
	cfg.owned = kanto.duplicate()
	var mine := PackedInt32Array([10, 11, 12, 13, 14, 15])
	for d in kanto:
		cfg.ivs[d] = mine
	cfg.tickets = 40
	cfg.tickets_ten = 0
	rng.seed = 777
	var coins0: int = save.call("coins")
	var got: Array = roll.call("pull", 10, 1)
	var paid := 0
	var refunds := [12, 23, 45, 90]
	for row: Dictionary in got:
		var ball := int(row["ball"])
		if row.has("rarity") or ball < 0 or ball > 3 or bool(row["fresh"]):
			return _fail("item errado: %s" % str(row))
		if (row["iv"] as PackedInt32Array).size() != 6 or Array(row["ref"]) != Array(mine):
			return _fail("iv ou ref errado: %s" % str(row))
		var want: int = refunds[ball] * (3 if bool(row["shiny"]) else 1)
		if int(row["refund"]) != want:
			return _fail("reembolso %d, esperado %d: %s" % [int(row["refund"]), want, str(row)])
		paid += want
		if Array(cfg.call("iv_of", int(row["dex"]))) != Array(mine):
			return _fail("a tiragem trocou o IV do jogador")
	if got.size() != 10 or int(save.call("coins")) != coins0 + paid or int(cfg.tickets) != 30:
		return _fail("moedas %d (esperado %d), tickets %d" % [int(save.call("coins")), coins0 + paid, int(cfg.tickets)])
	# Mesma seed, mesma tiragem (espécie, brilhante, bola e IV).
	rng.seed = 777
	var again: Array = roll.call("pull", 10, 1)
	for i in 10:
		var a: Dictionary = again[i]
		var b: Dictionary = got[i]
		if int(a["dex"]) != int(b["dex"]) or bool(a["shiny"]) != bool(b["shiny"]) or int(a["ball"]) != int(b["ball"]) or Array(a["iv"]) != Array(b["iv"]):
			return _fail("seed não repetiu a tiragem")
	# Novo: IV sorteado e guardado, sem reembolso. Bolas 50/30/18/2 e brilhante ~1 em 100 em 3000.
	cfg.owned = [] as Array[int]
	cfg.ivs.clear()
	cfg.tickets = 3000
	rng.seed = 99
	var shiny := 0
	var balls := [0, 0, 0, 0]
	for _k in 300:
		for row: Dictionary in roll.call("pull", 10, 1):
			if bool(row["shiny"]):
				shiny += 1
			balls[int(row["ball"])] += 1
			if bool(row["fresh"]):
				if int(row["refund"]) != 0 or not (row["ref"] as PackedInt32Array).is_empty():
					return _fail("novo com reembolso ou ref: %s" % str(row))
				if Array(cfg.call("iv_of", int(row["dex"]))) != Array(row["iv"]):
					return _fail("o IV do novo não foi guardado")
	if shiny < 15 or shiny > 50:
		return _fail("brilhantes %d / 3000" % shiny)
	var want_balls := [1500, 900, 540, 60]
	for i in 4:
		if absi(int(balls[i]) - int(want_balls[i])) > maxi(35, want_balls[i] / 4):
			return _fail("bola %d saiu %d vezes em 3000, esperado ~%d" % [i, balls[i], want_balls[i]])
	if cfg.owned.size() != 63:
		return _fail("3000 tiragens deviam cobrir o banner: %d" % cfg.owned.size())
	# ×10 sem 10 tickets usa o ticket ×10; sem nada, não tira.
	cfg.tickets = 3
	cfg.tickets_ten = 1
	if (roll.call("pull", 10, 1) as Array).size() != 10 or int(cfg.tickets_ten) != 0 or int(cfg.tickets) != 3:
		return _fail("ticket ×10")
	if not (roll.call("pull", 10, 1) as Array).is_empty() or int(cfg.tickets) != 3:
		return _fail("tirou sem ticket")
	print("GACHA_T1_OK shiny %d/3000 bolas %s" % [shiny, str(balls)])
	quit()
	return true
