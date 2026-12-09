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

func _gems() -> int:
	var n := 0
	_count(_scene, n)
	return _gem_n

var _gem_n := 0

func _count(n: Node, _skip: int) -> void:
	if n.get_script() == load("res://scripts/xp_gem.gd"):
		_gem_n += 1
	for child in n.get_children():
		_count(child, 0)

func _check() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/run_director.gd")
	if src.find("23625") < 0:
		push_error("vida do mewtwo saiu do arquivo")
		quit(1)
		return
	if root.get_tree().get_nodes_in_group("finale").size() != 0:
		push_error("mewtwo no segundo zero")
		quit(1)
		return
	var run: Node = _scene.get_node("RunDirector")
	run._spawn_mewtwo()
	var bosses := root.get_tree().get_nodes_in_group("finale")
	if bosses.size() != 1:
		push_error("quantidade %s" % bosses.size())
		quit(1)
		return
	var boss: Node = bosses[0]
	if int(boss.hp) != 23625:
		push_error("hp %s" % str(boss.hp))
		quit(1)
		return
	var phase: Node = _scene.get_node("FaseFacil")
	phase._acc = 4.0
	var common := int(phase._common_alive())
	phase._process(1.0)
	if int(phase._common_alive()) != common:
		push_error("horda nasceu com o mewtwo")
		quit(1)
		return
	_gem_n = 0
	_count(_scene, 0)
	var gems_before := _gem_n
	boss.hurt(999999.0, "teste")
	_gem_n = 0
	_count(_scene, 0)
	if _gem_n != gems_before:
		push_error("mewtwo soltou xp")
		quit(1)
		return
	if run.state != "over" or not bool(run.won):
		push_error("nao venceu")
		quit(1)
		return
	print("T12_OK")
	quit()
