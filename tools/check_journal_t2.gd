extends SceneTree

## Diário na run (plano diario-missoes, T2): abates da horda contados sem ir às missões a cada
## abate (flush de 1 s), tipo do inimigo, chefe na hora, evolução de golpe pela carta, fim de
## run (max de minutos) e o aviso na tela. Só memória.

var _scene: Node
var _step := 0
var _wait := 0
var _j: Node
var _game_t := 0.0

func _process(delta: float) -> bool:
	_wait += 1
	_game_t += delta
	if _wait < 2:
		return false
	match _step:
		0:
			_j = root.get_node("Journal")
			var data: Dictionary = root.get_node("SaveGame").call("data")
			data["ach"] = {"own1": 1}
			var mm: Dictionary = _j.call("ensure")
			mm["daily"] = [
				{"id": "kill", "goal": 300, "param": null, "prog": 0, "claimed": false, "told": false},
				{"id": "killType", "goal": 30, "param": "normal", "prog": 0, "claimed": false, "told": false},
				{"id": "boss", "goal": 1, "param": null, "prog": 0, "claimed": false, "told": false},
			]
			mm["weekly"] = [
				{"id": "wsurvive", "goal": 12, "param": null, "prog": 0, "claimed": false, "told": false},
				{"id": "wevolve", "goal": 3, "param": null, "prog": 0, "claimed": false, "told": false},
				{"id": "wrift", "goal": 1, "param": null, "prog": 0, "claimed": false, "told": false},
			]
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			# 40 Rattata (tipo normal) da horda, mortos no mesmo quadro: nada vai às missões ainda.
			var horde: Node = _scene.get_node("Horda")
			var player := _scene.get_node("Charmander") as Node2D
			var sid := int(horde.call("species_index", 19))
			for k in 40:
				var h := int(horde.call("spawn", sid, player.global_position + Vector2(400 + k * 3, 300)))
				horde.call("hurt", horde.call("index_of", h), 999.0, "teste")
			var mm: Dictionary = _j.call("ensure")
			if int(mm["daily"][0]["prog"]) != 0 or int(_j.get("_kill_total")) != 40:
				return _fail("abate foi direto para a missao")
			if int((_j.get("_kill_by_type") as PackedInt32Array)[0]) != 40:
				return _fail("tipo normal nao contou")
			_game_t = 0.0
			_step = 2
			_wait = 0
		2:
			# Depois de 1 s de jogo (soma dos delta), o flush leva tudo; antes, nada.
			var mm: Dictionary = _j.call("ensure")
			if _game_t < 1.2:
				if _game_t < 0.9 and int(mm["daily"][0]["prog"]) != 0:
					return _fail("flush antes de 1 s (%.2f s)" % _game_t)
				return false
			if int(mm["daily"][0]["prog"]) != 40 or int(mm["daily"][1]["prog"]) != 40 or not bool(mm["daily"][1]["told"]):
				return _fail("flush: kill %s tipo %s" % [mm["daily"][0]["prog"], mm["daily"][1]["prog"]])
			# Chefe de marco: missão de chefe completa na hora e aviso na tela.
			var run: Node = _scene.get_node("RunDirector")
			run.call("_spawn_milestone", (run.get("_MARKS") as Array)[0])
			var boss: Node = get_nodes_in_group("milestone")[0]
			boss.call("hurt", 999999.0, "teste")
			if int(mm["daily"][2]["prog"]) != 1 or int(root.get_node("SaveGame").call("stat", "bossesTotal")) != 1:
				return _fail("chefe nao foi na hora")
			if not bool(_j.call("has_ach", "boss1")):
				return _fail("conquista de chefe")
			if not str(_j.call("toast_text")).begins_with("Missão concluída"):
				return _fail("aviso: %s" % _j.call("toast_text"))
			# Evolução de golpe pela carta da run.
			var bag: Node = _scene.get_node("Charmander").get_node("MoveBag")
			for _i in 4:
				bag.call("level_up", "ember")
			if not bool(run.call("apply_card", {"kind": "evo", "id": "ember", "replace": false})):
				return _fail("carta evo")
			if int(mm["weekly"][1]["prog"]) != 1 or int(root.get_node("SaveGame").call("stat", "evolutions")) != 1:
				return _fail("evolucao de golpe nao contou")
			# Fim de run: 13 min, max na semanal de sobrevivência.
			run.time = 13.0 * 60.0 + 5.0
			run.player_fell()
			run._process(1.4)
			if int(mm["weekly"][0]["prog"]) != 13 or not bool(mm["weekly"][0]["told"]):
				return _fail("fim de run: %s" % mm["weekly"][0]["prog"])
			# Fenda vencida pelo próprio rift_system._win: missão wrift, riftWins e a conquista rift1.
			# (Depois do fim de run: com a fenda em "won", player_fell espera a fenda terminar.)
			run.get_node("Rift").call("_win")
			if int(mm["weekly"][2]["prog"]) != 1 or int(root.get_node("SaveGame").call("stat", "riftWins")) != 1 or not bool(_j.call("has_ach", "rift1")):
				return _fail("fenda vencida nao contou")
			if int(_j.call("pending")) != 4:
				return _fail("pendentes %d" % int(_j.call("pending")))
			print("JOURNAL_T2_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
