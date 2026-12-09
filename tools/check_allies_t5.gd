extends SceneTree

## Nível, golpes, evolução e modo dos companheiros (plano 2026-12-03-companheiros-captura, T5), a lógica: XP do jogador
## repartido (×3 abaixo do nível dele), curva de XP do jogador, 30% de subir golpe por nível, evolução com a cena do
## jogador e as teclas de modo. A HUD e a aba da pausa são conferidas em captura.
## Uso: godot --headless --path . --script res://tools/check_allies_t5.gd

var _fail := ""
var _frame := 0
var _scene: Node
var _team: Node
var _run: Node
var _player: Node2D


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 4:
		_checks()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ALLIES_T5_OK")
			quit()
		return true
	return false


func _checks() -> void:
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander")
	_player.set("dev_god", true)
	_team = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	var a: Node2D = _team.call("adopt", 1, Ivs.neutral(), 0, [] as Array[AllyTrait], -1)
	var b: Node2D = _team.call("adopt", 7, Ivs.neutral(), 0, [] as Array[AllyTrait], -1)
	_check(int(a.get("level")) == 1 and int(a.get("xp_next")) == int(_run.call("xp_for", 1)), "nível 1 e a curva do jogador")
	# XP repartido: o mesmo no nível do jogador, ×3 abaixo dele.
	b.set("level", 6)
	b.set("xp_next", int(_run.call("xp_for", 6)))
	var xa := float(a.get("xp"))
	var xb := float(b.get("xp"))
	_team.call("share_xp", 10.0, 6) # a (nível 1 < 6) ×3; b (nível 6) ×1
	_check(is_equal_approx(float(a.get("xp")) - xa, 30.0), "abaixo do nível do jogador não ganhou ×3: %f" % (float(a.get("xp")) - xa))
	_check(is_equal_approx(float(b.get("xp")) - xb, 10.0), "no nível do jogador ganhou outro tanto")
	# Subir de nível: vários de uma vez, a sobra fica, e golpes sobem (30% por nível).
	var gained: int = a.call("gain_xp", float(_run.call("xp_for", 1)) + float(_run.call("xp_for", 2)) + 5.0)
	_check(gained == 2 and int(a.get("level")) == 3, "subiu %d níveis (nível %d)" % [gained, int(a.get("level"))])
	_check(float(a.get("xp")) >= 0.0 and float(a.get("xp")) < float(a.get("xp_next")), "xp fora da faixa")
	a.call("gain_xp", 1.0e6)
	var up := 0
	for m: Dictionary in (a.get("bag").get("moves") as Array) + (a.get("bag").get("buffs") as Array):
		_check(int(m["lvl"]) <= int(m.get("max_lvl", 5)), "golpe passou do máximo")
		up += int(m["lvl"]) - 1
	_check(up >= 4, "os golpes não subiram com centenas de níveis: %d" % up)
	# Evolução: Bulbasaur (dex 1) evolui no nível 15 com a cena do jogador, e os atributos mudam.
	var fresh: Node2D = _team.call("adopt", 1, Ivs.neutral(), 0, [] as Array[AllyTrait], 0)
	_check(fresh.call("evolution_ready") == 0, "evoluiu no nível 1")
	var pa_before := float(Stats.play_stats(Stats.mon_of(1), Ivs.neutral())["pa"])
	fresh.set("level", 15)
	_check(int(fresh.call("evolution_ready")) == 2, "não está pronto para evoluir no 15")
	_run.set("state", "playing")
	_check(bool(_run.call("check_ally_evolution")), "a run não abriu a evolução do companheiro")
	_check(str(_run.get("state")) == "evolve" and paused, "estado da evolução")
	_run.call("_on_evo_cine")
	_check(int(fresh.get("dex")) == 2, "não virou Ivysaur")
	var want := float(Stats.play_stats(Stats.mon_of(2), Ivs.neutral())["pa"])
	_check(not is_equal_approx(want, pa_before), "dados de teste sem diferença de ataque")
	_check(is_equal_approx(float(fresh.call("attack_factor", Stats.PHYSICAL, "normal")) / float(fresh.call("attack_factor", Stats.SPECIAL, "normal")) * float(Stats.play_stats(Stats.mon_of(2), Ivs.neutral())["sa"]), want), "atributos novos")
	_check(int(fresh.call("evolution_ready")) == 0, "evolui de novo no mesmo nível")
	_check(str(_run.get("state")) == "playing" and not paused, "a run não voltou da evolução: %s" % str(_run.get("state")))
	# Modo: R e T ciclam o modo de cada companheiro.
	var allies: Array = _team.get("allies")
	var first: Node2D = allies[0]
	var mode0 := int(first.get("mode"))
	_check(int(_team.call("cycle_mode", 0)) == (mode0 + 1) % 3 and int(first.get("mode")) == (mode0 + 1) % 3, "cycle_mode")
	for i in 2:
		_team.call("cycle_mode", 0)
	_check(int(first.get("mode")) == mode0, "o ciclo não fecha em 3")
	_check(int(_team.call("cycle_mode", 5)) == -1, "índice inexistente")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
