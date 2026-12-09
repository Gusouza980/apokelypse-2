extends SceneTree

## Colisão do jogador e dos inimigos com o mapa (plano 2026-11-29-visual-cenario, seção 6).
## Uso: godot --path . --headless -s res://tools/check_collision.gd
## O teclado não dá para simular no headless (charmander._axis lê a tecla física), então o teste anda
## o jogador à mão, tick a tick, e chama o mesmo _collide_map() do _physics_process.

const Gen := preload("res://scripts/world_gen.gd")
const STEP := 126.0 / 60.0

var _scene: Node
var _player: Node2D
var _map: Node
var _frame := 0
var _fails := 0


func _initialize() -> void:
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for name_ in ["FaseFacil"]:
		var node := _scene.get_node_or_null(name_)
		if node:
			node.free()
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_player.set_physics_process(false)
	_map = _scene.get_node("ClearingMap")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false
	_wall()
	_tree()
	_hover()
	_enemies()
	print("COLLISION_OK" if _fails == 0 else "COLLISION_FAIL %d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("falhou: " + what)


func _walk(from: Vector2, dir: Vector2, ticks: int) -> Vector2:
	_player.global_position = from
	for i in ticks:
		_player.global_position += dir * STEP
		_player.call("_collide_map")
	return _player.global_position


## Chão com muro logo à direita: andar para a direita para encostado no muro.
func _wall() -> void:
	var spot := _find(func(tx: int, ty: int) -> bool:
		return Gen.terrain(tx, ty) == Gen.FLOOR and Gen.terrain(tx + 1, ty) == Gen.WALL \
			and Gen.terrain(tx, ty - 1) == Gen.FLOOR and Gen.terrain(tx, ty + 1) == Gen.FLOOR and _no_tree_near(tx, ty))
	var start := Vector2(spot.x * 32 + 16, spot.y * 32 + 16)
	var end := _walk(start, Vector2.RIGHT, 90)
	var face := float((spot.x + 1) * 32)
	_expect(end.x <= face - 12.0 + 0.5, "muro: x %.1f passou de %.1f" % [end.x, face - 12.0])
	_expect(end.x >= face - 12.0 - 1.0, "muro: parou longe (%.1f)" % end.x)


## Árvore isolada: o pé trava de baixo e de cima; por trás da copa (acima do pé) passa.
func _tree() -> void:
	var spot := _find(func(tx: int, ty: int) -> bool:
		if not Gen.is_tree(tx, ty):
			return false
		for b in range(-3, 3):
			for a in range(-3, 4):
				if (a != 0 or b != 0) and (Gen.is_tree(tx + a, ty + b) or Gen.terrain(tx + a, ty + b) != Gen.FLOOR):
					return false
		return true)
	var foot: Vector2 = _map.call("tree_foot", spot.x, spot.y)
	var reach := 12.0 + 13.0
	var up := _walk(foot + Vector2(0, 50), Vector2.UP, 90)
	_expect(up.distance_to(foot) >= reach - 0.5, "tronco por baixo: %.1f do pé" % up.distance_to(foot))
	var down := _walk(foot + Vector2(-60, -40), Vector2.RIGHT, 60)
	_expect(down.x > foot.x + 40.0, "atrás da copa deveria passar (x %.1f)" % (down.x - foot.x))
	_expect(down.y < foot.y, "atrás da copa: Y-sort desenha o jogador atrás")
	var side := _walk(foot + Vector2(-60, 0), Vector2.RIGHT, 90)
	_expect(side.distance_to(foot) >= reach - 0.5, "tronco de lado: %.1f do pé" % side.distance_to(foot))


## Quem flutua passa por cima do muro.
func _hover() -> void:
	var spot := _find(func(tx: int, ty: int) -> bool:
		return Gen.terrain(tx, ty) == Gen.FLOOR and Gen.terrain(tx + 1, ty) == Gen.WALL and Gen.terrain(tx + 2, ty) == Gen.WALL)
	_player.set("hovers", true)
	var end := _walk(Vector2(spot.x * 32 + 16, spot.y * 32 + 16), Vector2.RIGHT, 30)
	_player.set("hovers", false)
	_expect(end.x > float((spot.x + 1) * 32) + 8.0, "voador deveria entrar no muro (x %.1f)" % end.x)
	var hovers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hovers.json"))
	_expect((hovers["dex"] as Array).has(41.0), "Zubat (41) deveria flutuar")
	_expect(not (hovers["dex"] as Array).has(4.0), "Charmander (4) não flutua")


## Inimigos: o mesmo critério em can_step.
func _enemies() -> void:
	var wild: Script = load("res://scripts/wild_enemy.gd")
	var wall := _find(func(tx: int, ty: int) -> bool: return Gen.terrain(tx, ty) == Gen.WALL and tx > -60 and ty > -44)
	var inside := Vector2(wall.x * 32 + 16, wall.y * 32 + 16)
	_expect(not bool(wild.call("can_step", inside, false)), "inimigo que anda entrou no muro")
	_expect(bool(wild.call("can_step", inside, true)), "inimigo que voa não passou o muro")
	var tree := _find(func(tx: int, ty: int) -> bool: return Gen.is_tree(tx, ty))
	var foot: Vector2 = _map.call("tree_foot", tree.x, tree.y)
	_expect(not bool(wild.call("can_step", foot, false)), "inimigo que anda entrou no tronco")
	_expect(bool(wild.call("can_step", foot, true)), "inimigo que voa não passou o tronco")
	_expect(bool(_map.call("solid", foot)), "solid() no pé da árvore")
	# O corpo do inimigo (balance.json horde.radius) também encosta no tronco, não só o ponto.
	var body := 13.0 + float(root.get_node("Balance").get("horde_radius"))
	_expect(not bool(wild.call("can_step", foot + Vector2(0, body - 2.0), false)), "corpo do inimigo entrou no tronco")
	# Profundidade: a copa acima do pé está no mapa de profundidade com a linha do pé.
	var mat := ShaderMaterial.new()
	_map.call("use_tree_depth", mat)
	# Mapa infinito (plano 2026-12-08-mapa-infinito): a textura é uma janela toroidal (pixel de arte mod tamanho) e
	# guarda ty mod DEPTH_WRAP + 1; vale a árvore do pé ou outra mais à frente (ty maior, a poucos tiles).
	var depth: Image = _map.get("_depth_img")
	var ap := Vector2i(posmod(int(foot.x / 2.0), depth.get_width()), posmod(int(foot.y / 2.0) - 12, depth.get_height()))
	var row := depth.get_pixel(ap.x, ap.y).r8
	var wrap := int(_map.get("DEPTH_WRAP"))
	_expect(row > 0 and posmod(row - 1 - tree.y, wrap) < 8, "copa fora do mapa de profundidade (%d)" % row)


func _no_tree_near(tx: int, ty: int) -> bool:
	for b in range(-2, 3):
		for a in range(-2, 3):
			if Gen.is_tree(tx + a, ty + b):
				return false
	return true


func _find(test: Callable) -> Vector2i:
	for r in range(1, 48):
		for ty in range(-r, r + 1):
			for tx in range(-r, r + 1):
				if maxi(absi(tx), absi(ty)) != r:
					continue
				if bool(test.call(tx, ty)):
					return Vector2i(tx, ty)
	push_error("nenhum tile serve")
	_fails += 1
	return Vector2i.ZERO
