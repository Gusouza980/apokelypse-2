extends SceneTree

## Evolução Charmander → Charmeleon → Charizard. A troca de espécie só acontece no fim da
## cinemática (evolve_cine.gd); o teste avança a cinemática à mão com _finish_cine.

var _scene: Node
var _frames: int = 0

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/slice_clearing.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_check()
	return true

func _finish_cine(run: Node) -> bool:
	var cine: Node = run.get("_cine")
	for _i in 40:
		if run.state != "evolve":
			return true
		cine._process(1.0)
	return run.state != "evolve"

func _check() -> void:
	var run: Node = _scene.get_node("RunDirector")
	var player: Node = _scene.get_node("Charmander")
	var cine: Node = run.get("_cine")
	if int(player.species) != 4 or int(player.get_node("Sprite").dex) != 4:
		push_error("nao comecou charmander")
		quit(1)
		return
	run.level = 16
	run.pending_levels = 1
	run.state = "playing"
	if not bool(run._begin_species(false)):
		push_error("nao evoluiu")
		quit(1)
		return
	if run.state != "evolve" or not paused or int(player.species) != 4:
		push_error("cine nao segurou a troca: estado %s especie %s" % [run.state, str(player.species)])
		quit(1)
		return
	if str(cine.get("_from_name")) != "Charmander" or str(cine.get("_to_name")) != "Charmeleon":
		push_error("cine nomes %s -> %s" % [str(cine.get("_from_name")), str(cine.get("_to_name"))])
		quit(1)
		return
	var before: float = run.time
	run._process(1.0)
	if not is_equal_approx(run.time, before):
		push_error("relogio andou na evolucao")
		quit(1)
		return
	if not _finish_cine(run):
		push_error("cine nao terminou")
		quit(1)
		return
	if int(player.species) != 5 or not is_equal_approx(float(player.max_hp), float(Mastery.add_base(Stats.play_stats(Natures.apply(Stats.mon_of(5), Natures.of_dex(4)), root.get_node("RunConfig").call("iv_of", 4)))["hp"])):  # IV e natureza da linha (player.js evolveTo)
		push_error("charmeleon %s %s" % [str(player.species), str(player.max_hp)])
		quit(1)
		return
	if not bool(player.mono_fire):
		push_error("perdeu stab cedo")
		quit(1)
		return
	# evo.json (igual ao js/data/evo.js do web): Charmeleon evolui no 40, não mais no 36.
	run.state = "playing"
	paused = false
	run.level = 39
	if bool(run._begin_species(false)):
		push_error("charmeleon evoluiu antes do 40")
		quit(1)
		return
	run.level = 40
	run.pending_levels = 1
	if not bool(run._begin_species(false)) or not _finish_cine(run):
		push_error("nao virou charizard")
		quit(1)
		return
	if int(player.species) != 6 or bool(player.mono_fire):
		push_error("charizard %s stab %s" % [str(player.species), str(player.mono_fire)])
		quit(1)
		return
	if not is_equal_approx(float(player.speed_base), float(Mastery.add_base(Stats.play_stats(Natures.apply(Stats.mon_of(6), Natures.of_dex(4)), root.get_node("RunConfig").call("iv_of", 4)))["spd"]) * 1.20):
		push_error("velocidade %s" % str(player.speed_base))
		quit(1)
		return
	run.state = "playing"
	paused = false
	if bool(run._begin_species(false)):
		push_error("evoluiu de novo")
		quit(1)
		return
	print("T15_OK")
	quit()
