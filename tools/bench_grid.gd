extends SceneTree

## Custo da SpatialGrid (plano horda-em-lote, T4). Horda em disco de 760 px ao redor da origem,
## como na cena de estresse. Mede rebuild e consultas de raio 24 (projétil) e 40 (contato).
## Uso: godot --headless --path . -s tools/bench_grid.gd

const REPS := 200


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var grid := SpatialGrid.new(Rect2(-HordeSystem.GRID_SIZE * 0.5, HordeSystem.GRID_SIZE), 2048)
	var out := PackedInt32Array()
	out.resize(256)
	for n: int in [300, 1000, 2000]:
		var pos := PackedVector2Array()
		pos.resize(n)
		for i in n:
			pos[i] = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 760.0
		var t0 := Time.get_ticks_usec()
		for r in REPS:
			grid.rebuild(pos, n)
		var rebuild_us := float(Time.get_ticks_usec() - t0) / REPS
		# Uma consulta por projétil (2000) e uma de contato por inimigo (n), em pontos da horda.
		var hits := 0
		t0 = Time.get_ticks_usec()
		for r in 20:
			for q in 2000:
				hits += grid.query_circle(pos[q % n], 24.0, out)
		var shot_us := float(Time.get_ticks_usec() - t0) / 20.0
		t0 = Time.get_ticks_usec()
		for r in 20:
			for q in n:
				hits += grid.query_circle(pos[q], 40.0, out)
		var touch_us := float(Time.get_ticks_usec() - t0) / 20.0
		print("GRID n=%d rebuild=%.0fus 2000x r24=%.0fus %dx r40=%.0fus (hits=%d)" % [n, rebuild_us, shot_us, n, touch_us, hits])
	quit()
