extends SceneTree

## Capturas do Redemoinho (Água; plano docs/plans/2026-12-02-redemoinho-visual.md). Precisa de janela.
## Uso: godot --path . --fixed-fps 60 -s res://tools/capture_whirlpool.gd -- --out=/pasta [--tag=antes] [--foes=10]
## Lança o Redemoinho do Squirtle sobre um grupo de inimigos parados e salva recortes ampliados do lugar
## (TAG_NN.png) em momentos do golpe: nascimento, meio, fim e a poça que fica.

const CAST_AT := 30
const SHOTS: Array[int] = [34, 42, 60, 90, 130, 170, 186, 194, 210, 260]

var _scene: Node
var _player: Node2D
var _horde: Node
var _area: Node
var _out := "user://"
var _tag := "redemoinho"
var _foes := 10
var _frame := 0
var _spot := Vector2.ZERO
var _spot_last := Vector2.ZERO


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--tag="):
			_tag = arg.substr(6)
		elif arg.begins_with("--foes="):
			_foes = int(arg.substr(7))
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 7
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for name_ in ["FaseFacil"]:
		var node := _scene.get_node_or_null(name_)
		if node:
			node.queue_free()
	_scene.get_node("RunDirector").set("state", "stress")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		_player = _scene.get_node("Charmander") as Node2D
		_player.set("dev_god", true)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_player.set("aim", 0.0)
		_horde = _scene.get_node("Horda")
		_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
		_spot = _player.global_position + Vector2(170, 0)
		var sid := int(_horde.call("species_index", 19))
		for k in _foes:
			var a := TAU * float(k) / float(_foes)
			var h := int(_horde.call("spawn", sid, _spot + Vector2(cos(a), sin(a)) * (28.0 + 22.0 * float(k % 3))))
			var i := int(_horde.call("index_of", h))
			var hp: PackedFloat64Array = _horde.get("hp")
			hp[i] = 100000.0
			_horde.set("hp", hp)
	if _frame == CAST_AT:
		var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
		_area.call("cast", moves["whirlpool"], _player, 8.0, Color("4fb4ff"))
	if SHOTS.has(_frame):
		var img := root.get_texture().get_image()
		var spots: PackedVector2Array = _area.get("at")
		var center: Vector2 = root.get_canvas_transform() * (spots[0] if _frame < 190 else _spot_last)
		if _frame < 190:
			_spot_last = spots[0]
		var rect := Rect2i(Vector2i(center) - Vector2i(150, 110), Vector2i(300, 220)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop := img.get_region(rect)
		crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/%s_%03d.png" % [_out, _tag, _frame])
	if _frame > SHOTS[SHOTS.size() - 1]:
		quit()
		return true
	return false
