extends SceneTree

## Ataques dos lendários, fatia L0/L1 (plano 2026-12-10-ataques-dos-lendarios): ciclo aviso→golpe dos perigos, bloqueadores,
## fichas (6 ataques por lendário, 2/4/6 por fase), aviso mínimo, dano e pausa por fase, cenário (Sopro Polar atrás de poste).

class FakePlayer extends Node2D:
	var taken := 0.0
	var hits := 0
	func hurt(amount: float, _n: String = "", _c: int = 0, _t: int = -1, _tb: int = -1, _tf: float = 0.0) -> void:
		taken += amount
		hits += 1

class FakeBody extends Node2D:
	var hp := 100.0
	var max_hp := 100.0
	var legend_lock := 0.0
	var legend_phase := 1
	var hold_t := 0.0
	var side := 1

var _fail := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail = true
		push_error("FALHOU: " + msg)


func _frames(hz: LegendHazards, secs: float) -> void:
	var n := int(secs * 60.0)
	for _i in n:
		hz._physics_process(1.0 / 60.0)


func _run() -> void:
	await process_frame
	var holder := Node2D.new()
	holder.add_to_group("world")
	root.add_child(holder)
	var pl := FakePlayer.new()
	pl.add_to_group("player")
	holder.add_child(pl)
	var hz := LegendHazards.new()
	holder.add_child(hz)
	hz.set_arena(Vector2.ZERO, 400.0, PackedVector3Array())

	# 1) círculo: nada no aviso, fere uma vez no golpe
	pl.global_position = Vector2(10, 0)
	hz.add_circle(Vector2.ZERO, 40.0, 0.0, 0.8, 0.4, 20.0, Color.WHITE)
	_frames(hz, 0.7)
	_check(pl.hits == 0, "círculo feriu durante o aviso")
	_frames(hz, 0.6)
	_check(pl.hits == 1 and is_equal_approx(pl.taken, 20.0), "círculo não feriu uma vez (%d, %.1f)" % [pl.hits, pl.taken])
	_check(hz.count == 0, "perigo não saiu do pool")

	# 2) fora do raio não fere
	pl.hits = 0
	pl.global_position = Vector2(200, 0)
	hz.add_circle(Vector2.ZERO, 40.0, 0.0, 0.2, 0.3, 20.0, Color.WHITE)
	_frames(hz, 0.7)
	_check(pl.hits == 0, "feriu fora do raio")

	# 3) anel com abertura: abertura é segura, o resto fere
	pl.hits = 0
	pl.global_position = Vector2(100, 0)
	hz.add_ring(Vector2.ZERO, 100.0, 100.0, 20.0, 0.0, 0.3, 0.0, 0.2, 0.4, 15.0, Color.WHITE)
	_frames(hz, 0.8)
	_check(pl.hits == 0, "anel feriu na abertura")
	pl.global_position = Vector2(-100, 0)
	hz.add_ring(Vector2.ZERO, 100.0, 100.0, 20.0, 0.0, 0.3, 0.0, 0.2, 0.4, 15.0, Color.WHITE)
	_frames(hz, 0.8)
	_check(pl.hits == 1, "anel não feriu fora da abertura")

	# 4) cone: dentro fere, atrás não
	pl.hits = 0
	pl.global_position = Vector2(150, 0)
	hz.add_cone(Vector2.ZERO, Vector2.RIGHT, 0.4, 300.0, 0.0, 0.2, 0.3, 10.0, Color.WHITE)
	_frames(hz, 0.7)
	_check(pl.hits == 1, "cone não feriu dentro")
	pl.hits = 0
	pl.global_position = Vector2(-150, 0)
	hz.add_cone(Vector2.ZERO, Vector2.RIGHT, 0.4, 300.0, 0.0, 0.2, 0.3, 10.0, Color.WHITE)
	_frames(hz, 0.7)
	_check(pl.hits == 0, "cone feriu atrás")

	# 5) linha e cenário: o poste no caminho protege quem está atrás e racha com 2 golpes
	var blocks := PackedVector3Array([Vector3(150, 0, 20)])
	hz.set_arena(Vector2.ZERO, 400.0, blocks)
	pl.hits = 0
	pl.global_position = Vector2(300, 0)
	hz.add_line(Vector2.ZERO, Vector2.RIGHT, 700.0, 60.0, 0.0, 0.2, 0.3, 30.0, Color.WHITE, LegendHazards.F_BLOCK)
	_frames(hz, 0.7)
	_check(pl.hits == 0, "o poste não protegeu")
	_check(hz.absorbed == 1, "o poste não absorveu (%d)" % hz.absorbed)
	hz.add_line(Vector2.ZERO, Vector2.RIGHT, 700.0, 60.0, 0.0, 0.2, 0.3, 30.0, Color.WHITE, LegendHazards.F_BLOCK)
	_frames(hz, 0.7)
	_check(hz.blockers[0].z == 0.0, "o poste não quebrou com 2 golpes")
	hz.add_line(Vector2.ZERO, Vector2.RIGHT, 700.0, 60.0, 0.0, 0.2, 0.3, 30.0, Color.WHITE, LegendHazards.F_BLOCK)
	_frames(hz, 0.7)
	_check(pl.hits == 1, "sem o poste a linha não feriu")
	hz.set_arena(Vector2.ZERO, 400.0, PackedVector3Array())

	# 5b) anel com cenário: o cristal entre o centro e o jogador o protege; fora da sombra fere
	hz.set_arena(Vector2.ZERO, 500.0, PackedVector3Array([Vector3(100, 0, 26)]))
	pl.hits = 0
	pl.global_position = Vector2(220, 0)
	hz.add_ring(Vector2.ZERO, 20.0, 260.0, 40.0, 0.0, 0.0, 0.0, 0.2, 1.0, 40.0, Color.WHITE, LegendHazards.F_BLOCK)
	_frames(hz, 1.4)
	_check(pl.hits == 0, "o cristal não protegeu da onda")
	pl.global_position = Vector2(0, 220)
	hz.add_ring(Vector2.ZERO, 20.0, 260.0, 40.0, 0.0, 0.0, 0.0, 0.2, 1.0, 40.0, Color.WHITE, LegendHazards.F_BLOCK)
	_frames(hz, 1.4)
	_check(pl.hits == 1, "a onda não feriu fora da sombra")
	hz.set_arena(Vector2.ZERO, 400.0, PackedVector3Array())

	# 6) fichas: 6 ataques por lendário de fenda, 2/4/6 por fase, aviso mínimo, cenário, nada fere no aviso
	for dex in [144, 145, 146, 151]:
		_check(LegendBrain.has_kit(dex), "sem ficha do dex %d" % dex)
		var body := FakeBody.new()
		holder.add_child(body)
		body.add_to_group("boss")
		var brain := LegendBrain.new()
		body.add_child(brain)
		brain.setup(0.9, 20.0, dex)
		brain._player = pl
		_check(brain.attacks.size() == 6, "dex %d deve ter 6 ataques (%d)" % [dex, brain.attacks.size()])
		for ph in [1, 2, 3]:
			body.legend_phase = ph
			_check(brain.available().size() == 2 * ph, "dex %d fase %d libera %d" % [dex, ph, brain.available().size()])
		body.legend_phase = 1
		var cenario := 0
		for a in brain.attacks:
			_check(float(a["tele"]) >= 0.45, "aviso curto demais em %s" % str(a["id"]))
			if bool(a.get("scenery", false)):
				cenario += 1
		_check(cenario >= 1, "dex %d sem ataque de cenário" % dex)
		for a in brain.attacks:
			hz.clear()
			pl.hits = 0
			pl.global_position = Vector2(60, 120)
			body.global_position = Vector2(0, -150)
			brain.hazards = hz
			brain._center = Vector2.ZERO
			brain._points = PackedVector2Array([Vector2(0, -340), Vector2(340, 0), Vector2(0, 340), Vector2(-340, 0)])
			brain.start(a)
			brain._ev_t = 0.0
			brain._run_events()
			_check(hz.count > 0, "%s não soltou perigos" % str(a["id"]))
			var wait: float = float(a["tele"]) * float(brain.phases[0]["tele_k"])
			_frames(hz, wait * 0.8 - 0.1)
			_check(pl.hits == 0, "%s feriu no aviso" % str(a["id"]))
			_check(body.hold_t > 0.0, "%s não parou o chefe" % str(a["id"]))
			hz.drop_temp_blockers()
	# 6b) Mewtwo (boss da região): 10 ataques, 3/7/10 por fase de vida
	var mb := FakeBody.new()
	holder.add_child(mb)
	mb.add_to_group("boss")
	mb.add_to_group("finale")
	mb.set_meta("x", 1)
	var mbrain := LegendBrain.new()
	mb.add_child(mbrain)
	mbrain.setup(2.2, 14.0, 150)
	_check(mbrain.finale and mbrain.attacks.size() == 10, "Mewtwo deve ter 10 ataques (%d)" % mbrain.attacks.size())
	mb.max_hp = 1000.0
	var want := {1.0: 3, 0.5: 7, 0.2: 10}
	for r in want:
		mb.hp = 1000.0 * float(r)
		_check(mbrain.available().size() == int(want[r]), "Mewtwo com %.0f%% libera %d (esperado %d)" % [float(r) * 100.0, mbrain.available().size(), int(want[r])])
	mbrain._player = pl
	mb.hp = 1000.0
	for a in mbrain.attacks:
		hz.clear()
		pl.hits = 0
		pl.global_position = Vector2(60, 120)
		mb.global_position = Vector2(0, -150)
		mbrain.hazards = hz
		mbrain.start(a)
		mbrain._ev_t = 0.0
		mbrain._run_events()
		_check(hz.count > 0, "Mewtwo %s não soltou perigos" % str(a["id"]))
		_frames(hz, float(a["tele"]) * 0.8 - 0.1)
		_check(pl.hits == 0, "Mewtwo %s feriu no aviso" % str(a["id"]))
		hz.drop_temp_blockers()
	_mewtwo_bot(mbrain, mb, pl, hz)
	# 7) aviso e pausa encurtam por fase
	var ph_brain := LegendBrain.new()
	holder.add_child(ph_brain)
	ph_brain.setup(0.9, 20.0, 144)
	for ph in [1, 2, 3]:
		if ph > 1:
			_check(float(ph_brain.phases[ph - 1]["tele_k"]) < float(ph_brain.phases[ph - 2]["tele_k"]), "aviso não encurta na fase %d" % ph)
			_check(float(ph_brain.phases[ph - 1]["rest"]) < float(ph_brain.phases[ph - 2]["rest"]), "pausa não encurta na fase %d" % ph)
	print("LEGEND_ATTACKS_OK" if not _fail else "LEGEND_ATTACKS_FALHOU")
	quit(1 if _fail else 0)


## Compara o alvo parado com uma esquiva que lê os avisos, a 126 px/s e sem bônus.
func _mewtwo_bot(brain: LegendBrain, body: FakeBody, player: FakePlayer, hz: LegendHazards) -> void:
	var speed := 0.0
	var damage := 0.0
	var warning := INF
	var rest := INF
	var shots := 0
	body.global_position = Vector2.ZERO
	hz.set_arena(Vector2.ZERO, 0.0, PackedVector3Array())
	for i in 3:
		body.hp = [1000.0, 700.0, 350.0][i]
		_check(brain.phase() == i + 1 and brain._pick()["id"]==["shadow_ball", "clones", "pulse"][i], "estreia da fase %d" % (i + 1))
		hz.clear()
		player.global_position = Vector2(210, 0)
		brain.start(brain.attacks[0])
		_check(hz.count > shots and hz.vel[0].length() > speed and hz.dmg[0] > damage, "progressão do leque")
		_check(hz.tele[0] < warning and brain._phase_num("rest", 0.0) < rest, "ritmo por fase")
		speed = hz.vel[0].length()
		damage = hz.dmg[0]
		warning = hz.tele[0]
		rest = brain._phase_num("rest", 0.0)
		shots = hz.count
		print("MEWTWO fase=", i + 1, " bolas=", shots, " velocidade=", speed, " aviso=", warning, " dano=", damage)
		for attack in brain.available():
			hz.clear()
			brain.start(attack)
			brain._run_events()
			player.hits = 0
			_frames(hz, brain._tk - 0.02)
			_check(player.hits == 0, "dano no aviso de %s" % attack["id"])
			hz.drop_temp_blockers()
	for id in ["barrier", "siege", "pulse", "shatter", "confuse", "clones", "mind_wave", "shadow_ball", "psychic", "storm"]:
		for dodge in [false, true]:
			player.hits = 0
			player.global_position = Vector2(260, 0)
			hz.clear()
			for attack in brain.attacks:
				if attack["id"] == id:
					brain._motion = Vector2.ZERO
					brain._previous_target = player.position
					brain.start(attack)
			var side := 1.0
			if id=="pulse" or id=="mind_wave":
				side = signf(hz.gap_a[0])
			elif id=="confuse":
				side = signf(hz.spin[0])
			elif id=="shatter":
				side = -signf(hz.dir[0].angle())
			for frame in 240:
				var t := frame / 60.0
				var goal := 0.0
				match id:
					"shadow_ball":
						# Sai do eixo, volta ao centro no segundo leque, repete.
						goal = 31.0 if (t < 0.91 or (t >= 1.14 and t < 1.37)) else 6.0
					"psychic", "storm":
						goal = 500.0
						brain._motion = (player.position - brain._previous_target) * 60.0
						brain._previous_target = player.position
						brain._ev_t = t
						brain._run_events()
					"barrier", "clones":
						goal = 96.0
					"siege":
						goal = 90.0 if t > brain._tk + 0.25 else 0.0
					"mind_wave":
						goal = 96.0
					"pulse":
						goal = 32.0 if t < 1.32 else -32.0
					"confuse":
						goal = 110.0
					"shatter":
						var beat := int(t / (brain._tk + 0.24))
						goal = 46.0 if beat % 2 == 0 else 6.0
				if dodge and t >= 0.15:
					player.position.y = move_toward(player.position.y, side * goal, 126.0 / 60.0)
				hz._physics_process(1.0 / 60.0)
			_check((player.hits == 0) == dodge, "%s esquiva=%s impactos=%d" % [id, dodge, player.hits])
			hz.drop_temp_blockers()
