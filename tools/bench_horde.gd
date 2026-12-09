extends SceneTree

## Custo do HordeSystem.tick (plano horda-em-lote, T5). Clareira real, jogador parado, horda num
## anel de 60–760 px. Mede o tick inteiro e partes isoladas (flow field sem o cache de linha livre, e passo livre).
## Uso: godot --headless --path . -s tools/bench_horde.gd

var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_run()
	return true


func _run() -> void:
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for gone in ["FaseFacil"]:
		scene.get_node(gone).free()
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	player.set_process(false)
	player.set_physics_process(false)
	var field: Node = get_first_node_in_group("path")
	var map: Node = scene.get_node("ClearingMap")
	var horde: Node2D = scene.get_node("Horda")
	horde.set_physics_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var wild: GDScript = load("res://scripts/wild_enemy.gd")
	for n: int in [300, 1000]:
		while int(horde.get("count")) < n:
			var at := player.global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 760.0)
			if not bool(map.call("solid", at)):
				horde.call("spawn", rng.randi_range(0, 4), at)
		field.call("_process", 1.0)
		var dt := 1.0 / 60.0
		var t0 := Time.get_ticks_usec()
		for k in 120:
			horde.call("tick", dt)
		var tick_us := float(Time.get_ticks_usec() - t0) / 120.0
		var pos: PackedVector2Array = horde.get("pos")
		var target := player.global_position
		t0 = Time.get_ticks_usec()
		for k in 20:
			for i in n:
				var tile: int = field.call("path_tile", pos[i])
				if tile >= 0 and not bool(field.call("clear_line", pos[i], target, 12.0)):
					field.call("next_dir", pos[i], tile, 12.0)
		var steer_us := float(Time.get_ticks_usec() - t0) / 20.0
		t0 = Time.get_ticks_usec()
		for k in 20:
			for i in n:
				wild.free_step(pos[i], (target - pos[i]).normalized(), 50.0, false, dt)
		var step_us := float(Time.get_ticks_usec() - t0) / 20.0
		print("HORDE n=%d tick=%.2fms steer_sem_cache=%.2fms free_step=%.2fms" % [n, tick_us / 1000.0, steer_us / 1000.0, step_us / 1000.0])
	quit()
