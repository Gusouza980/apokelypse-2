extends SceneTree

## Capturas do cenário da clareira (docs/plans/2026-11-29-visual-cenario.md). Precisa de janela.
## Uso:
##   godot --path . --fixed-fps 60 -s res://tools/capture_scenery.gd -- --out=/pasta [--foes=30] [--tag=antes]
## Põe o Charmander parado em alguns pontos do mapa e salva um quadro inteiro de cada (TAG_NN.png).
## Sem a fase fácil; com --foes=N, N inimigos da horda em volta do jogador.

## Pontos em tiles (centro do tile): claro inicial, lago ao norte com muro, bosque a leste com água.
const SPOTS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-6, -20), Vector2i(33, -12), Vector2i(36, -10)]
const SETTLE := 50

var _scene: Node
var _player: Node2D
var _out := "user://"
var _tag := "cena"
var _foes := 0
var _frame := 0
var _spot := 0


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
	seed(1)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for name_ in ["FaseFacil"]:
		var node := _scene.get_node_or_null(name_)
		if node:
			node.queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)


func _process(_delta: float) -> bool:
	_frame += 1
	var local := _frame % SETTLE
	if local == 1:
		_place(SPOTS[_spot])
	elif local == 0:
		var image := root.get_texture().get_image()
		image.save_png("%s/%s_%02d.png" % [_out, _tag, _spot])
		_spot += 1
	return _spot >= SPOTS.size()


func _place(tile: Vector2i) -> void:
	var at := Vector2(tile.x * 32 + 16, tile.y * 32 + 16)
	_player.global_position = at
	var bag := _player.get_node_or_null("MoveBag")
	if bag:
		(bag.get("moves") as Array).clear()
	if _foes <= 0:
		return
	var horde := _scene.get_node_or_null("Horda")
	var map := _scene.get_node("ClearingMap")
	if horde == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + _spot
	var placed := 0
	for i in _foes * 6:
		if placed >= _foes:
			break
		var p := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(120.0, 460.0)
		if bool(map.call("solid", p)):
			continue
		horde.call("spawn", rng.randi() % 6, p)
		placed += 1
