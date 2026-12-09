extends SceneTree

## Tiros e cenário (plano colisao-e-origem-dos-golpes, T1): tiros do sistema em lote somem no tronco
## e no muro (js/world/world.js projectileBlock) e passam sobre líquido. Três tipos de tiro; o
## jogador é posto a 80 px do obstáculo, mirando nele, sem inimigos no caminho.

const Gen := preload("res://scripts/world_gen.gd")
const SHOTS: Array[String] = ["water-gun", "thunder-shock", "poison-sting"]
const GAP := 80.0

var _scene: Node
var _player: Node2D
var _map: Node
var _sys: Node
var _moves: Dictionary = {}
## [nome, ponto do obstáculo, deve parar?]
var _cases: Array = []
var _case := 0
var _shot := 0
var _wait := -1
var _far := -INF
var _boot := 0

func _initialize() -> void:
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 7
	root.get_node("RunConfig").owned = [7] as Array[int]
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

## Caminho de `a` até `b` (horizontal) sem nada que bloqueie.
func _clear(a: Vector2, b: Vector2) -> bool:
	var x := a.x
	while x < b.x:
		if int(_map.call("shot_block", Vector2(x, a.y))) != 0:
			return false
		x += 4.0
	return true

## Um tronco, um muro e um líquido com 80 px livres à esquerda (e, no líquido, à direita também).
func _find() -> bool:
	var tree := Vector2.INF
	var wall := Vector2.INF
	var liquid := Vector2.INF
	# Dentro da janela inicial do mapa (128 × 80 tiles em volta da origem; a grade de tiro só cobre a janela).
	for ty in range(-36, 36):
		for tx in range(-60, 60):
			if tree == Vector2.INF and Gen.is_tree(tx, ty):
				var foot: Vector2 = _map.call("tree_foot", tx, ty)
				var edge := foot - Vector2(13.0, 0.0)
				if _clear(edge - Vector2(GAP + 20.0, 0.0), edge - Vector2(2.0, 0.0)):
					tree = foot
			var mid := Vector2((tx + 0.5) * Gen.TILE, (ty + 0.5) * Gen.TILE)
			var left := mid - Vector2(Gen.TILE * 0.5, 0.0)
			if wall == Vector2.INF and Gen.terrain(tx, ty) == Gen.WALL and _clear(left - Vector2(GAP + 20.0, 0.0), left - Vector2(2.0, 0.0)):
				wall = left
			if liquid == Vector2.INF and Gen.terrain(tx, ty) == Gen.LIQUID and _clear(mid - Vector2(GAP + 20.0, 0.0), mid + Vector2(GAP, 0.0)):
				liquid = mid
	if tree == Vector2.INF or wall == Vector2.INF or liquid == Vector2.INF:
		return _fail("não achou tronco %s, muro %s ou líquido %s livres" % [tree, wall, liquid])
	_cases = [["tronco", tree - Vector2(13.0, 0.0), true], ["muro", wall, true], ["líquido", liquid, false]]
	return false

func _physics_process(_delta: float) -> bool:
	if _sys == null:
		_boot += 1
		if _boot < 3:
			return false
		_player = _scene.get_node("Charmander")
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		_scene.get_node("RunDirector").set("state", "stress")
		for name_ in ["FaseFacil"]:
			var node := _scene.get_node_or_null(name_)
			if node:
				node.queue_free()
		_map = _scene.get_tree().get_first_node_in_group("clearing_map")
		_sys = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
		return _find()
	_wait += 1
	var c: Array = _cases[_case]
	var at_: Vector2 = c[1]
	if _wait == 0:
		# Jogador a 80 px, mirando no obstáculo; espera a câmera chegar (tiro fora da tela some).
		_player.global_position = at_ - Vector2(GAP, 0.0)
		_player.set("velocity", Vector2.ZERO)
		return false
	if _wait < 40:
		_player.global_position = at_ - Vector2(GAP, 0.0)
		return false
	if _wait == 40:
		var m: Dictionary = (_moves[SHOTS[_shot]] as Dictionary).duplicate(true)
		m["id"] = SHOTS[_shot]
		_far = -INF
		_sys.call("fire", m, _player.global_position, 0.0, 10.0, Color.WHITE, 0)
		return false
	var n := int(_sys.get("count"))
	var pos: PackedVector2Array = _sys.get("pos")
	for i in n:
		_far = maxf(_far, pos[i].x)
	if n > 0 and _wait < 40 + 30:
		return false
	var stop: bool = c[2]
	var past := _far - at_.x
	# Parar: nenhum tiro passou mais que um passo (480 px/s → 8 px) do ponto de choque.
	# Passar: o tiro cruzou o líquido (e não sumiu antes dele).
	if stop and (past > 12.0 or n > 0):
		return _fail("%s em %s: passou %.1f px além (tiros vivos %d)" % [SHOTS[_shot], c[0], past, n])
	if not stop and past < 30.0:
		return _fail("%s em %s: parou %.1f px depois do centro" % [SHOTS[_shot], c[0], past])
	_shot += 1
	_wait = -1
	if _shot >= SHOTS.size():
		_shot = 0
		_case += 1
		if _case >= _cases.size():
			print("SHOT_BLOCK_T1_OK")
			quit()
			return true
	return false
