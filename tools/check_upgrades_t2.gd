extends SceneTree

## Bônus das melhorias na run (plano melhorias, T2): cada um com o número do web
## (js/data/upgrades.js e trainer.js perks), cartas de nível por cima, evolução mantendo tudo,
## pagamento com Arranque e Fortuna, e vitória gravando a dificuldade da linha. Só memória.

var _scene: Node
var _step := 0
var _wait := 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var save: Node = root.get_node("SaveGame")
	match _step:
		0:
			var data: Dictionary = save.call("data")
			data["pupg"] = {"4": {"hp": 3, "atk": 5, "spd": 4, "cd": 2, "def": 3, "regen": 2, "xp": 4, "area": 6}}
			data["tupg"] = {"coins": 2, "ticket": 4, "magnet": 3, "tmag": 2, "start": 3}
			root.get_node("RunConfig").dex = 4
			root.get_node("RunConfig").mode = "easy"
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			var p: Node = _scene.get_node("Charmander")
			var want := {"max_hp": 111.0, "hp": 111.0, "atk_mul": 1.20, "spd_mul": 1.12, "cd_mul": 0.94, "dmg_reduce": 0.06,
				"regen": 0.4, "xp_mul": 1.20, "radius_mul": 1.30, "magnet": 78.0 * 1.36, "ticket_magnet": 1.8}
			for key: String in want.keys():
				if not is_equal_approx(float(p.get(key)), float(want[key])):
					return _fail("%s = %s (esperado %s)" % [key, p.get(key), want[key]])
			if not is_equal_approx(float(root.get_node("Upgrades").get("run_ticket_mul")), 2.0):
				return _fail("chance de ticket")
			# Cartas de nível empilham por cima das melhorias.
			var run: Node = _scene.get_node("RunDirector")
			run.call("apply_card", {"kind": "stat", "id": "atk", "replace": false})
			run.call("apply_card", {"kind": "stat", "id": "hp", "replace": false})
			if not is_equal_approx(float(p.atk_mul), 1.20 * 1.10) or not is_equal_approx(float(p.max_hp), 131.0):
				return _fail("cartas por cima: atk %s vida %s" % [p.atk_mul, p.max_hp])
			# Evolução: vida da espécie nova + melhorias + carta de vida; o resto fica.
			run.level = 16
			run.pending_levels = 1
			run.state = "playing"
			if not bool(run.call("_begin_species", false)):
				return _fail("nao evoluiu")
			var cine: Node = run.get("_cine")
			for _i in 40:
				if run.state != "evolve":
					break
				cine._process(1.0)
			paused = false
			# Vida de base da forma nova com o IV e a natureza da linha (player.js evolveTo → util.js playStats).
			var evo_st := Mastery.add_base(Stats.play_stats(Natures.apply(Stats.mon_of(5), Natures.of_dex(4)), root.get_node("RunConfig").call("iv_of", 4)))
			if int(p.species) != 5 or not is_equal_approx(float(p.max_hp), float(evo_st["hp"]) + 24.0 + 20.0) or not is_equal_approx(float(p.atk_mul), 1.20 * 1.10):
				return _fail("evolucao: especie %s vida %s atk %s" % [p.species, p.max_hp, p.atk_mul])
			# Pagamento: (25 + 83 + 80 + 120 de Arranque) × 1,16 de Fortuna = 357,28 → 357.
			var pay: Dictionary = save.call("record_run", 125.0, 10, 333, 1)
			if int(pay["coins"]) != 357:
				return _fail("pagamento com treinador: %s" % pay["coins"])
			# Vitória no Fácil grava a linha (pdiff) e sobe o teto para 70.
			run.state = "playing"
			run.set("_paid", false)
			run.win()
			run._process(1.2)
			if int((save.call("data")["pdiff"] as Dictionary).get("4", -1)) != 0 or int(root.get_node("Upgrades").call("cap_of", 6)) != 70:
				return _fail("vitoria nao gravou pdiff")
			var panel := str(_scene.get_node("RunEnd").call("reward_text"))
			if not panel.contains("Teto de melhorias da linha: 70"):
				return _fail("painel sem teto: %s" % panel)
			print("UPGRADES_T2_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
