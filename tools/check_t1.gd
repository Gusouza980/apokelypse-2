extends SceneTree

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
func _check() -> void:
	var scene: Node = _scene
	var run: Node = scene.get_node("RunDirector")
	var player: Node = scene.get_node("Charmander")
	var phase: Node = scene.get_node("FaseFacil")
	if not run.is_in_group("run"):
		push_error("sem grupo run")
		quit(1)
		return
	if run.process_mode != Node.PROCESS_MODE_ALWAYS:
		push_error("director nao e ALWAYS")
		quit(1)
		return
	if player.process_mode == Node.PROCESS_MODE_ALWAYS:
		push_error("charmander marcado ALWAYS")
		quit(1)
		return
	var before: float = run.time
	run._process(0.4)
	if not is_equal_approx(run.time, before + 0.4):
		push_error("tempo nao subiu")
		quit(1)
		return
	run.set_paused(true)
	if run.state != "paused" or not paused:
		push_error("nao pausou")
		quit(1)
		return
	if player.can_process() or phase.can_process():
		push_error("jogo seguiu processando na pausa")
		quit(1)
		return
	var frozen: float = run.time
	run._process(0.4)
	if not is_equal_approx(run.time, frozen):
		push_error("tempo subiu na pausa")
		quit(1)
		return
	run.set_paused(false)
	if run.state != "playing" or paused:
		push_error("nao despausou")
		quit(1)
		return
	if not player.can_process():
		push_error("charmander nao voltou a processar")
		quit(1)
		return
	run.state = "levelup"
	run.set_paused(true)
	if run.state != "levelup" or paused:
		push_error("pausa entrou em levelup")
		quit(1)
		return
	run.state = "playing"
	var src := FileAccess.get_file_as_string("res://scripts/run_director.gd")
	if src.find("OS.is_debug_build()") < 0 or src.find("KEY_F8") < 0 or src.find("KEY_F9") < 0:
		push_error("atalho de debug sem guarda")
		quit(1)
		return
	print("T1_OK")
	quit()
