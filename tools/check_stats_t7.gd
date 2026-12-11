extends SceneTree

## Defesas (plano ivs-e-bolas-do-gacha, T7): o fator de defesa (stats.js guard) e o lado forte; a horda guarda
## 2 fatores e o lado por espécie; golpe do jogador com categoria é reduzido ou aumentado pela Defesa ou
## Def. Esp. do alvo (horda e inimigo único), sem categoria passa inteiro; o dano que o parceiro recebe usa a
## defesa dele (com IV) conforme o lado de quem bate (contato e tiro de chefe; o tiro de chefe tem parte real). (Com -s o SaveGame fica
## desligado: nada é gravado.)

var _scene: Node
var _step := 0
var _wait := 0


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _loss(horde: Node, handle: int, was: float) -> float:
	return was - float((horde.get("hp") as PackedFloat64Array)[int(horde.call("index_of", handle))])


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var combat: Node = root.get_node("Combat")
	match _step:
		0:
			# Fator de defesa: 75 não muda; pouca defesa aumenta até 25 %; muita reduz até 22 %.
			if not is_equal_approx(Stats.guard(75.0), 1.0) or not is_equal_approx(Stats.guard(35.0), 1.25) or not is_equal_approx(Stats.guard(300.0), 0.78):
				return _fail("guard: %s %s %s" % [Stats.guard(75.0), Stats.guard(35.0), Stats.guard(300.0)])
			if absf(Stats.guard(100.0) - pow(75.0 / 100.0, 0.35)) > 0.0001 or absf(Stats.guard(60.0) - pow(75.0 / 60.0, 0.35)) > 0.0001:
				return _fail("guard na faixa linear")
			# Lado forte: Mewtwo e Bulbasaur são especiais (sa > pa); empate vale físico.
			if Stats.side_of_dex(150) != Stats.SPECIAL or Stats.side_of_dex(1) != Stats.SPECIAL or Stats.side_of_dex(0) != Stats.PHYSICAL:
				return _fail("lado forte")
			var machamp := Stats.mon_of(68)
			if (Stats.side_of_dex(68) == Stats.SPECIAL) != (float(machamp["sa"]) > float(machamp["pa"])):
				return _fail("lado do Machamp")
			var g := Stats.guards_of_dex(150)
			var mew := Stats.mon_of(150)
			if absf(g[0] - Stats.guard(float(mew["df"]))) > 0.0001 or absf(g[1] - Stats.guard(float(mew["sd"]))) > 0.0001:
				return _fail("guards_of_dex")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 3:
				return false
			var horde := _scene.get_node("Horda")
			var dexes: PackedInt32Array = horde.get("species_dex")
			var guard: PackedFloat32Array = horde.get("species_guard")
			var side: PackedInt32Array = horde.get("species_side")
			if guard.size() != dexes.size() * 2 or side.size() != dexes.size():
				return _fail("tabelas da horda: %d fatores, %d lados, %d espécies" % [guard.size(), side.size(), dexes.size()])
			var pick := -1
			for k in dexes.size():
				var want := Stats.guards_of_dex(dexes[k])
				if absf(guard[k * 2] - want[0]) > 0.0001 or absf(guard[k * 2 + 1] - want[1]) > 0.0001 or side[k] != Stats.side_of_dex(dexes[k]):
					return _fail("espécie %d: tabela diferente de Stats" % dexes[k])
				if pick < 0 and absf(guard[k * 2] - guard[k * 2 + 1]) > 0.05:
					pick = k
			if pick < 0:
				return _fail("nenhuma espécie com defesas diferentes para o teste")
			var at: Vector2 = (_scene.get_node("Charmander") as Node2D).global_position + Vector2(300, 0)
			var h := int(horde.call("spawn", pick, at))
			var i := int(horde.call("index_of", h))
			var hp: PackedFloat64Array = horde.get("hp")
			hp[i] = 100000.0
			horde.set("hp", hp)
			var gp := guard[pick * 2]
			var gs := guard[pick * 2 + 1]
			combat.call("hurt", h, 100.0, "teste", Stats.PHYSICAL)
			if absf(_loss(horde, h, 100000.0) - float(int(100.0 * gp))) > 0.5:
				return _fail("físico: perdeu %s, esperado %d" % [_loss(horde, h, 100000.0), int(100.0 * gp)])
			combat.call("hurt", h, 100.0, "teste", Stats.SPECIAL)
			var after := 100000.0 - float(int(100.0 * gp)) - float(int(100.0 * gs))
			if absf(float((horde.get("hp") as PackedFloat64Array)[i]) - after) > 0.5:
				return _fail("especial: vida %s, esperado %s" % [(horde.get("hp") as PackedFloat64Array)[i], after])
			combat.call("hurt", h, 100.0, "teste")
			if absf(float((horde.get("hp") as PackedFloat64Array)[i]) - (after - 100.0)) > 0.5:
				return _fail("sem categoria devia passar inteiro")
			# O perfil do golpe carrega a categoria: strike usa a dele.
			var prof := int(combat.call("profile", {"id": "teste_fisico", "cat": "physical"}))
			var before := float((horde.get("hp") as PackedFloat64Array)[i])
			combat.call("strike", h, 100.0, "teste", prof)
			if absf(before - float((horde.get("hp") as PackedFloat64Array)[i]) - float(int(100.0 * gp))) > 0.5:
				return _fail("strike com perfil físico")
			# Inimigo único (wild_enemy): guard e lado da espécie; o golpe com categoria é reduzido por ele.
			var wild := Node2D.new()
			wild.set_script(load("res://scripts/wild_enemy.gd"))
			_scene.add_child(wild)
			wild.call("setup", {"dex": 150, "name": "Mewtwo", "hp": 100000.0, "spd": 10, "dmg": 6, "xp": 1,
				"idle": {"w": 32, "h": 32, "n": 1, "r": 8, "d": [8], "ax": 15.5, "ay": 19.5}, "walk": {"w": 32, "h": 32, "n": 1, "r": 8, "d": [8], "ax": 15.5, "ay": 19.5}})
			wild.global_position = at + Vector2(0, 400)
			if int(wild.get("side")) != Stats.SPECIAL or absf((wild.get("guard") as PackedFloat32Array)[1] - Stats.guards_of_dex(150)[1]) > 0.0001:
				return _fail("guard e lado do inimigo único")
			var wild_hp := float(wild.get("hp"))
			_step = 2
			_wait = 0
			set_meta("wild", wild)
			set_meta("wild_hp", wild_hp)
		2:
			if _wait < 3:
				return false
			var wild: Node = get_meta("wild")
			var before := float(get_meta("wild_hp"))
			var node_ref: int = int(combat.call("nearest_ref", (wild as Node2D).global_position, 20.0))
			if node_ref == int(combat.get("NONE")):
				return _fail("o inimigo único não está registrado no Combat")
			combat.call("hurt", node_ref, 100.0, "teste", Stats.SPECIAL)
			var want := before - 100.0 * (wild.get("guard") as PackedFloat32Array)[1]
			if absf(float(wild.get("hp")) - want) > 1.0:
				return _fail("inimigo único: vida %s, esperado ~%s" % [wild.get("hp"), want])
			# O dano que o parceiro recebe: defesa dele (com IV) conforme o lado de quem bate.
			var player := _scene.get_node("Charmander")
			var guard_p: PackedFloat32Array = player.get("guard")
			var st := Stats.play_stats(Stats.mon_of(int(player.get("species"))), root.get_node("RunConfig").call("iv_of", int(player.get("species"))))
			var want_g := Stats.guards(float(st["df"]), float(st["sd"]))
			if absf(guard_p[0] - want_g[0]) > 0.0001 or absf(guard_p[1] - want_g[1]) > 0.0001:
				return _fail("guard do parceiro: %s contra %s" % [str(guard_p), str(want_g)])
			var reduce := float(player.get("dmg_reduce"))
			for cat in [Stats.PHYSICAL, Stats.SPECIAL, Stats.NONE]:
				player.set("hp", 1000.0)
				player.set("_hurt_cd", 0.0)
				player.call("hurt", 40.0, "teste", cat)
				var lost := 1000.0 - float(player.get("hp"))
				var k := 1.0 if cat == Stats.NONE else guard_p[cat]
				if absf(lost - maxf(1.0, 40.0 * (1.0 - reduce) * k)) > 0.001:
					return _fail("dano recebido, categoria %d: perdeu %s" % [cat, lost])
			# Tiro de chefe leva o lado de quem atirou.
			var shot := Node2D.new()
			shot.set_script(load("res://scripts/boss_shot.gd"))
			_scene.add_child(shot)
			player.set("hp", 1000.0)
			player.set("_hurt_cd", 0.0)
			shot.call("launch", (player as Node2D).global_position, Vector2.RIGHT, 40.0, Stats.SPECIAL)
			shot.call("_process", 0.0)
			var tf := float(root.get_node("Balance").get("boss_true_frac")) # parte real do dano de chefe (plano 2026-12-11-chefes-dano-real-e-regen)
			if absf((1000.0 - float(player.get("hp"))) - maxf(1.0, 40.0 * tf + 40.0 * (1.0 - tf) * (1.0 - reduce) * guard_p[1])) > 0.001:
				return _fail("tiro de chefe: perdeu %s" % (1000.0 - float(player.get("hp"))))
			print("STATS_T7_OK")
			quit()
			return true
	return false
