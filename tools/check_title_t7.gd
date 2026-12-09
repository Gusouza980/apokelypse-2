extends SceneTree

var _cases: Array[Dictionary] = [
	{"dex": 4, "dest": 5, "hp": 96.0, "stay": false},
	{"dex": 1, "dest": 2, "hp": 97.0, "stay": false},
	{"dex": 150, "dest": 150, "hp": 118.0, "stay": true},
]
var _index: int = 0
var _scene: Node
var _wait: int = 0

func _initialize() -> void:
	_open()

func _open() -> void:
	if _scene:
		_scene.queue_free()
		_scene = null
	var row: Dictionary = _cases[_index]
	root.get_node("RunConfig").dex = int(row["dex"])
	root.get_node("RunConfig").mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_wait = 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var row: Dictionary = _cases[_index]
	var player: Node = _scene.get_node("Charmander")
	var run: Node = _scene.get_node("RunDirector")
	run.level = 15
	var evolved: bool = run._begin_species(false)
	if evolved:
		# A troca de espécie só acontece no fim da cinemática (evolve_cine.gd).
		var cine: Node = run.get("_cine")
		if int(player.species) != int(row["dex"]) or str(cine.get("_to_name")) == "":
			push_error("cine nao segurou a troca %s" % str(row["dex"]))
			quit(1)
			return true
		for _i in 40:
			if run.state != "evolve":
				break
			cine._process(1.0)
	if bool(row["stay"]):
		if evolved or int(player.species) != int(row["dex"]):
			push_error("evoluiu sem linha %s" % str(row["dex"]))
			quit(1)
			return true
	else:
		if not evolved or int(player.species) != int(row["dest"]) or not is_equal_approx(float(player.max_hp), _evo_hp(int(row["dest"]), int(row["dex"]))):
			push_error("linha %s -> %s hp %s" % [str(row["dex"]), str(player.species), str(player.max_hp)])
			quit(1)
			return true
		if run.state == "evolve":
			push_error("cine nao terminou")
			quit(1)
			return true
	_index += 1
	if _index >= _cases.size():
		print("T7_OK")
		quit()
		return true
	_open()
	return false


## Vida da forma nova com o IV e a natureza da linha (player.js evolveTo → util.js playStats); a coluna "hp" é a crua.
func _evo_hp(dest: int, line: int) -> float:
	return float(Mastery.add_base(Stats.play_stats(Natures.apply(Stats.mon_of(dest), Natures.of_dex(line)), root.get_node("RunConfig").call("iv_of", line)))["hp"])
