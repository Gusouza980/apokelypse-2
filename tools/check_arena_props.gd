extends SceneTree

## Zona sem peças das arenas (PropStream.hold/release; plano docs/plans/2026-12-11-chefes-dano-real-e-regen.md, extra do dono):
## com a zona ligada, baús, altares, fontes e armadilhas dentro dela somem e não nascem (nem se o jogador anda e o pedaço é
## recarregado); as de fora ficam; ao soltar, voltam todas.
## Uso: godot --headless --path . --script res://tools/check_arena_props.gd

var _scene: Node
var _step := 0
var _wait := 0
var _fail := 0
var _box := Rect2()
var _inside := 0
var _outside := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", "")
	cfg.set("mode", "normal")
	cfg.set("threat", 1.0)
	cfg.set("dex", 4)


func _count() -> Vector2i:
	var inside := 0
	var outside := 0
	for group: StringName in [&"special", &"chest"]:
		for node in root.get_tree().get_nodes_in_group(group):
			var n := node as Node2D
			if n == null or n.is_queued_for_deletion():
				continue
			if _box.has_point(n.global_position):
				inside += 1
			else:
				outside += 1
	return Vector2i(inside, outside)


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			_scene.get_node("RunDirector").process_mode = Node.PROCESS_MODE_DISABLED
			(load("res://scripts/chest_field.gd") as GDScript).call("spawn", _scene)
			(load("res://scripts/special_field.gd") as GDScript).call("spawn", _scene)
			var stream: Node = _scene.get_node("PropStream")
			root.get_node("Upgrades").set("run_map_range", 1800.0)
			stream.call("refresh_now")
			# Caixa de 1400 px com o maior número de peças dentro, entre algumas candidatas em volta da origem.
			var best := 0
			var pieces: Array[Vector2] = []
			for group: StringName in [&"special", &"chest"]:
				for node in root.get_tree().get_nodes_in_group(group):
					pieces.append((node as Node2D).global_position)
			for p in pieces:
				var box := Rect2(p - Vector2(700, 700), Vector2(1400, 1400))
				var n := 0
				for q in pieces:
					if box.has_point(q):
						n += 1
				if n > best:
					best = n
					_box = box
			_check(best >= 2, "o mapa tem peças suficientes para o teste (%d na melhor caixa)" % best)
			var c := _count()
			_inside = c.x
			_outside = c.y
			stream.call("hold", _box.get_center(), 700.0)
			c = _count()
			_check(c.x == 0, "zona ligada: nenhuma peça dentro (%d)" % c.x)
			_check(c.y == _outside, "zona ligada: as de fora ficam (%d, eram %d)" % [c.y, _outside])
			# Recarga dos pedaços (o jogador anda): continua sem peças dentro.
			stream.call("refresh_now")
			c = _count()
			_check(c.x == 0, "depois de recarregar os pedaços continua sem peças (%d)" % c.x)
			stream.call("release")
			c = _count()
			_check(c.x == _inside and c.y == _outside, "ao soltar voltam todas (%s, eram %d dentro e %d fora)" % [c, _inside, _outside])
			if _fail == 0:
				print("check_arena_props: OK")
			quit(1 if _fail > 0 else 0)
			return true
	return false
