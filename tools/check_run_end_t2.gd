extends SceneTree

## Dano por golpe (plano hud-fim-de-run, T2): DamageMeter soma o dano real (sem o excesso que mata)
## da horda e dos nós, por nome; a tela de fim mostra do maior para o menor com nível e %; uma run
## nova zera a contagem. Squirtle (Jato d'Água na bolsa).

var _scene: Node
var _frames := 0

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 7
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _target(hp: float) -> int:
	var horde := _scene.get_node("Horda")
	var player := _scene.get_node("Charmander") as Node2D
	var h := int(horde.call("spawn", int(horde.call("species_index", 19)), player.global_position + Vector2(200, 0)))
	var i := int(horde.call("index_of", h))
	var arr: PackedFloat64Array = horde.get("hp")
	arr[i] = hp
	horde.set("hp", arr)
	horde.call("stun_for", i, 60.0)
	return h

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var meter: GDScript = load("res://scripts/damage_meter.gd")
	if _frames == 3:
		_scene.get_node("RunDirector").set("state", "stress")
		var combat := root.get_node("Combat")
		if float(meter.call("total")) != 0.0:
			return _fail("a run começou com dano contado: %s" % meter.call("total"))
		# Horda: 30 + 200 num alvo de 100 → conta 100 (o excesso não entra).
		var a := _target(100.0)
		combat.call("hurt", a, 30.0, "Jato d'Água")
		combat.call("hurt", a, 200.0, "Jato d'Água")
		# DoT por nome próprio.
		var b := _target(500.0)
		combat.call("hurt", b, 20.0, "Queimadura")
		# Nó (chefe): 15 a mais no Jato.
		var boss := Node2D.new()
		boss.set_script(load("res://scripts/wild_enemy.gd"))
		_scene.get_tree().get_first_node_in_group("world").add_child(boss)
		var cast: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
		var info: Dictionary = (cast[0] as Dictionary).duplicate(true)
		info["hp"] = 1000
		info["spd"] = 0
		info["dmg"] = 0
		boss.call("setup", info)
		boss.call("hurt", 15.0, "Jato d'Água")
		if float(meter.call("of", "Jato d'Água")) != 115.0 or float(meter.call("of", "Queimadura")) != 20.0:
			return _fail("contagem: Jato %s (115), Queimadura %s (20)" % [meter.call("of", "Jato d'Água"), meter.call("of", "Queimadura")])
		# Tela: maior primeiro, com nível do golpe da bolsa e a porcentagem.
		var end := _scene.get_node("RunEnd")
		end.call("show_result", false, "1:00", 3, 1, {})
		var rows: Array = end.call("damage_rows")
		if rows.size() < 2 or str(rows[0]) != "Jato d'Água  Nv 1|115 · 85%" or str(rows[1]) != "Queimadura|20 · 15%":
			return _fail("linhas: %s" % str(rows))
		# Run nova: o RunDirector zera a contagem.
		var again := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(again)
		if float(meter.call("total")) != 0.0:
			return _fail("run nova não zerou: %s" % meter.call("total"))
		print("RUN_END_T2_OK")
		quit()
		return true
	return false
