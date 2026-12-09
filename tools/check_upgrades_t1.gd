extends SceneTree

## Melhorias, dados e compra (plano melhorias, T1): custo pela fórmula do web, linha evolutiva
## dividindo as melhorias, teto de pontos por dificuldade vencida, bloqueios e gravação.

const FILE := "user://save_check_up.json"
const SIDES: Array[String] = ["user://save_check_up.json", "user://save_check_up.tmp.json", "user://save_check_up.bak.json", "user://save_check_up.bad.json"]

var _wait := 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var up: Node = root.get_node("Upgrades")
	var save: Node = root.get_node("SaveGame")
	# Custos conferidos à mão com round(base · grow^lvl / 10) · 10 (js/data/upgrades.js cost).
	var want := [["poke", "hp", 0, 70], ["poke", "hp", 1, 100], ["poke", "hp", 9, 1450], ["poke", "area", 7, 1480],
		["trainer", "coins", 0, 1600], ["trainer", "coins", 1, 2960], ["trainer", "start", 4, 17570]]
	for w in want:
		var got := int(up.call("cost", w[0], w[1], w[2]))
		if got != int(w[3]):
			return _fail("custo %s %s nv %d = %d (esperado %d)" % [w[0], w[1], w[2], got, w[3]])
	# 9 com Braços Longos (mreach), que entrou no plano fator-de-area; 10 com o Golpe Crítico (golpes-voador, T1);
	# 13 com Enxame, Elo e Multigolpe (golpes-inseto, T2); 17 com Repertório e os Espaços de ataque, potencializador e melhoria (vagas-e-repertorio); 11 do treinador com a Sorte brilhante (shinies, S6); 15 com as cartas de nível (cards4, double, reroll, ban); 16 com a Sorte de raridade (luck, raridade-das-cartas); 19 com Instinto múltiplo, Mão experiente no gacha e Olho de águia (melhorias-treinador); 22 do Pokémon com Toxinas, Contágio, Rajada e os Golpes iniciais (melhorias-tenda-pokemon); 21 do treinador com Caça-tesouros e Mapa do tesouro (baus-e-mapa-do-tesouro); 22 com a Bolsa grande e o Faro de tesouro (itens, A4); 23 com os Bolsos de objeto (itens, B5); 25 com a Megapulseira e a Sorte de megapedra (megaevolucao, M4); 26 com o Caçador de fendas (captura-de-lendarios).
	if (up.call("ids", "poke") as Array).size() != 22 or (up.call("ids", "trainer") as Array).size() != 26:
		return _fail("ids do port")
	if int(up.call("root_of", 6)) != 4 or int(up.call("root_of", 25)) != 172 or int(up.call("root_of", 150)) != 150:
		return _fail("raiz da linha")
	_clean()
	save.set("path", FILE)
	save.set("enabled", true)
	save.call("load_file")
	# Compra no Charmeleon vale para a linha do Charmander.
	if not bool(up.call("buy", "poke", "hp", 5)) or int(up.call("level", "poke", "hp", 4)) != 1 or int(save.call("coins")) != 430:
		return _fail("compra hp: nivel %d moedas %d" % [up.call("level", "poke", "hp", 4), save.call("coins")])
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not (disk is Dictionary) or int(disk["pupg"]["4"]["hp"]) != 1 or int(disk["coins"]) != 430:
		return _fail("compra nao gravou")
	# Sem moedas: não compra e diz por quê.
	(save.call("data") as Dictionary)["coins"] = 50
	if str(up.call("block_reason", "poke", "atk", 4)) != "coins" or bool(up.call("buy", "poke", "atk", 4)):
		return _fail("comprou sem moedas")
	# Máximo do item.
	(save.call("data") as Dictionary)["coins"] = 999999
	(save.call("data")["pupg"]["4"] as Dictionary)["hp"] = 10
	if str(up.call("block_reason", "poke", "hp", 4)) != "max":
		return _fail("passou do maximo")
	# Teto de pontos: 60 sem vitória; Fácil sobe para 70, Difícil para 100.
	var bag: Dictionary = save.call("data")["pupg"]["4"]
	bag["atk"] = 10
	bag["spd"] = 8
	bag["cd"] = 8
	bag["def"] = 8
	bag["regen"] = 5
	bag["xp"] = 8
	bag["area"] = 3
	if int(up.call("spent", 4)) != 60 or str(up.call("block_reason", "poke", "area", 4)) != "cap":
		return _fail("teto 60: gasto %d motivo %s" % [up.call("spent", 4), up.call("block_reason", "poke", "area", 4)])
	if not bool(up.call("record_win", 6, "easy")) or int(up.call("cap_of", 4)) != 70:
		return _fail("vitoria facil nao subiu o teto")
	if bool(up.call("record_win", 5, "easy")):
		return _fail("vitoria repetida subiu de novo")
	up.call("record_win", 4, "hard")
	up.call("record_win", 4, "normal")
	if int(up.call("cap_of", 4)) != 100 or int(up.call("beaten_of", 6)) != 2:
		return _fail("dificil nao ficou")
	if not bool(up.call("buy", "poke", "area", 4)):
		return _fail("com teto maior nao comprou")
	# Treinador: vale para todos; nível fora do save é 0.
	(save.call("data") as Dictionary)["coins"] = 5000
	if not bool(up.call("buy", "trainer", "coins")) or int(up.call("level", "trainer", "coins")) != 1 or int(save.call("coins")) != 3400:
		return _fail("treinador")
	# Save editado à mão acima do máximo é recortado.
	(save.call("data")["tupg"] as Dictionary)["start"] = 99
	if int(up.call("level", "trainer", "start")) != 5:
		return _fail("nivel nao recortado")
	_clean()
	save.set("enabled", false)
	print("UPGRADES_T1_OK")
	quit()
	return true

func _clean() -> void:
	for f in SIDES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

func _fail(msg: String) -> bool:
	push_error(msg)
	_clean()
	quit(1)
	return true
