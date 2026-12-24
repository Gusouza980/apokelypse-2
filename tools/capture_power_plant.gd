extends SceneTree

## Capturas da Usina (plano 2026-12-22-kanto-mapas-secretos, S1). Precisa de janela.
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_power_plant.gd -- --out=/pasta
## Recorte do mapa (S1v): chegada, apagado, parede, atras, frente, gerador-atras, enchendo, ligado, choque, horda, apagao, bolas, pavio.
## Arena e entrada (S1f): `-- --arena` (passeio pelas regiões, estados dos pilares e o escuro), `-- --intro` (a entrada em
## quadros) e `-- --bench` (tempo de quadro da luta); `--gens=02` liga antes os geradores 0 e 2.
## Golpes (S1g): `-- --moves` (cada golpe do kit em quadros seguidos, sem HUD; `--dark` no Apagão, `--only=circuit,polarity`
## escolhe, `--hud` deixa a HUD). A folha sai de tools/plant_moves_sheet.py.
## Só o recorte: `-- --map`. Mapa inteiro: `-- --tour` (cada gerador apagado e ligado, caminhos, área distante, horda;
## com `--wide`, a câmara recua e o escuro sai, para conferir a composição). Final (S1): intro, circuito, polaridade, descarga, escuro.

const SITE := "power_plant"
var _out := "/tmp"
var _scene: Node
var _run: Node
var _player: Node2D
var _step := 0
var _wait := 0
var _battle: Node
var _map_only := false
var _tour := false
var _wide := false
var _spot := 0
var _fake: Node2D
var _done: Dictionary = {}
var _bench := false
var _arena := false
var _gens := "" ## geradores ligados antes do final ("02" = 0 e 2)
var _intro := false
var _intro_k := 0
const INTRO_AT: Array[float] = [0.45, 1.3, 2.05, 2.62, 3.3, 3.9, 4.5, 4.84, 5.5, 6.9, 7.45, 8.1, 8.9]
## Golpes: nome, golpe do kit, chefe e jogador (do centro da arena), quadros depois do lançamento, preparo.
const MOVES: Array[Array] = [
	["circuito", "circuit", Vector2(-60, -330), Vector2(0, -190), [20, 46, 62, 84, 112, 158], ""],
	["mergulho", "thunder-dive", Vector2(-190, -60), Vector2(-20, 130), [16, 40, 56, 67, 72, 84], ""],
	["cabo-do-mergulho", "thunder-dive", Vector2(-190, 60), Vector2(20, 180), [76, 90, 106, 116, 200, 334], ""],
	["broca", "drill-peck", Vector2(-240, 20), Vector2(60, 60), [12, 40, 56, 72, 90, 108], ""],
	["raio", "thunderbolt", Vector2(-260, -30), Vector2(40, 60), [14, 38, 46, 50, 56, 72], ""],
	["polaridade", "polarity", Vector2(0, -280), Vector2(60, 60), [24, 74, 91, 98, 130, 194], ""],
	["descarga", "discharge", Vector2(-120, -40), Vector2(60, 60), [16, 42, 52, 62, 74, 100], ""],
	["apagao", "blackout", Vector2(60, -110), Vector2(0, 60), [14, 34, 54, 76, 100, 190], ""],
	["trovao", "thunder", Vector2(-160, -60), Vector2(20, 80), [16, 40, 44, 50, 60, 76], ""],
	["descarga-total", "total-discharge", Vector2(40, 20), Vector2(170, 170), [30, 130, 214, 229, 238, 266], ""],
	["descarga-total-abrigo", "total-discharge", Vector2(40, 20), Vector2(330, 330), [30, 130, 214, 229, 238, 266], ""],
	["descarga-total-longe", "total-discharge", Vector2(0, -560), Vector2(0, 40), [30, 130, 214, 229, 238, 266], ""],
	["derrubado", "drill-peck", Vector2(-60, 60), Vector2(330, 330), [40, 60, 66, 72, 84, 130], "charge"],
	["seta", "thunderbolt", Vector2(500, -500), Vector2(-120, 60), [2, 8], ""],
]
var _moves := false
var _dark := false
var _hud := false
var _only := ""
var _mv := 0
var _last := 0
var _ms := PackedFloat32Array()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a == "--map":
			_map_only = true
		if a == "--tour":
			_tour = true
		if a == "--wide":
			_wide = true
		if a == "--bench":
			_bench = true
		if a == "--arena":
			_arena = true
		if a.begins_with("--gens="):
			_gens = a.trim_prefix("--gens=")
		if a == "--moves":
			_moves = true
		if a == "--dark":
			_dark = true
		if a == "--hud":
			_hud = true
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		if a == "--intro":
			_intro = true
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.get_node("Rng").set("fixed_seed", 1)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


func _go() -> void:
	_step += 1
	_wait = 0


func _kit(id: String) -> void:
	var gm: Node = _battle.get("brain")
	(gm.get("hazards") as LegendHazards).clear()
	var kit := Gyms.legend_of(SITE).team[0].kit
	for k in kit.size():
		if kit[k].id == id:
			gm.call("_kit_start", k)


func _process(_d: float) -> bool:
	_wait += 1
	if _run != null and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("threat", 1.2)
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_go()
		1:
			if _wait < 6:
				return false
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_scene.get_node("Horda").call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", 1.2, SiteTheme.current()))
			_run.set("xp_next", 1000000000)
			_run.set("state", "playing")
			for m in [240, 360, 480]:
				(_run.get("_mark_done") as Dictionary)[m] = true
			_run.set("time", 200.0)
			_run.set("_mark_cursor", 200.0)
			for other in ["Elite", "Rift"]:
				if _run.get_node_or_null(other) != null:
					_run.get_node(other).process_mode = Node.PROCESS_MODE_DISABLED
			_player.global_position = Vector2.ZERO
			_go()
		2:
			if _tour:
				return _tour_shots()
			for ch in _gens:
				_run.get_node("Event").call("_light", (_run.get_node("Event").get("generators") as Array)[int(ch)])
			if _bench or _arena or _intro or _moves:
				_run.set("time", 599.5)
				_run.set("_mark_cursor", 599.5)
				_go()
				return false
			_map_shots()
		3:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null:
				return _wait > 300
			if _intro:
				return _intro_shots()
			if _wait == 200:
				if not _bench:
					_shot("intro")
				_battle.call("intro").call("skip")
			if _wait > 200 and str(_battle.get("phase")) == "fight":
				_battle.get("brain").set("_rest", 1.0e9)
				_go()
				if _bench:
					_step = 10
				if _arena:
					_step = 20
				if _moves:
					_step = 30
		20:
			return _arena_shots()
		30:
			return _move_shots()
		10:
			return _bench_tick()
		4:
			var c: Vector2 = (_battle.get("arena") as Node2D).get("center")
			if _wait == 2:
				_player.global_position = c + Vector2(0, -190)
				_kit("circuit")
			if _wait == 34:
				_shot("circuito-aviso")
			if _wait == 74:
				_shot("circuito")
			if _wait == 200:
				_player.global_position = c + Vector2(60, 60)
				_kit("polarity")
			if _wait == 275:
				_shot("polaridade-aviso")
			if _wait == 294:
				_shot("polaridade")
			if _wait == 480:
				_player.global_position = c + Vector2(250, 330)
				_kit("total-discharge")
			if _wait == 640:
				_shot("descarga")
			if _wait == 800:
				_kit("blackout")
			if _wait == 940:
				_kit("circuit")
			if _wait == 975:
				_shot("escuro")
				quit(0)
				return true
	return false


## Golpes (S1g): um por vez, com a arena limpa entre eles.
func _move_shots() -> bool:
	while _mv < MOVES.size() and _only != "" and not str(MOVES[_mv][0]) in _only.split(","):
		_mv += 1
	if _mv >= MOVES.size():
		quit(0)
		return true
	var arena := _battle.get("arena") as Node2D
	var c: Vector2 = arena.get("center")
	var mech: Node = arena.get("mechanic")
	var gm: Node = _battle.get("brain")
	var body := _battle.get("body") as Node2D
	var m := MOVES[_mv]
	var f := _wait - 41
	if _wait == 1:
		(gm.get("hazards") as LegendHazards).clear()
		for key: String in ["cable_warn", "cable_live", "pillar_left"]:
			var row: PackedFloat32Array = mech.get(key)
			row.fill(0.0)
			mech.set(key, row)
		var st: PackedInt32Array = mech.get("pillar_state")
		st.fill(0)
		mech.set("pillar_state", st)
		mech.set("_pol_left", 0)
		mech.set("_blast_t", 0.0)
		mech.set("_end_pillar", -1)
		gm.set("op", 0)
		gm.set("knocked", false)
		gm.set("_cur", -1)
		gm.set("_busy_t", 0.0)
		gm.set("_dash_phase", 0)
		body.visible = true
		body.set("hold_t", 0.0)
		(mech.get("moves") as Node).call("clear")
		mech.set("dark", _dark)
		mech.call("_set_dark", 0.93 if _dark else 0.3)
		var hud := _scene.get_node_or_null("HUD") as CanvasLayer
		if hud != null:
			hud.visible = _hud
		var weapons := _player.get_node_or_null("Combat")
		if weapons != null:
			weapons.process_mode = Node.PROCESS_MODE_DISABLED
		if str(m[5]) == "charge":
			mech.call("charge_pillar", 2, 60.0)
	if f < 0:
		body.global_position = c + (m[2] as Vector2)
		gm.set("_rest", 1.0e9)
	_player.global_position = c + (m[3] as Vector2)
	if str(m[0]) == "trovao": # anda, como quem joga: cada raio cai num ponto
		_player.global_position += Vector2(-150.0 + 4.0 * maxf(f, 0.0), 0.0)
	if f == 0:
		_kit(m[1])
	var at: Array = m[4]
	var k := at.find(f)
	if k >= 0:
		_shot("%s-%d" % [m[0], k])
		if k == at.size() - 1:
			_mv += 1
			_wait = -30 # folga: o que sobrou acaba antes do próximo
	return false


## Medição da luta (S1f): tempo de quadro em cinco casos (repouso, Polaridade, escuro com Curto-Circuito, Descarga Total e a roda de penas com trovões), com o Zapdos preso num ponto e o jogador noutro.
## Rodar com `__GL_SYNC_TO_VBLANK=0 vblank_mode=0 ... --disable-vsync --fixed-fps 60 -- --bench`, em série, duas vezes.
func _bench_tick() -> bool:
	const WARM := 60
	const N := 300
	var c: Vector2 = (_battle.get("arena") as Node2D).get("center")
	var k := (_wait - 1) / (WARM + N)
	var f := (_wait - 1) % (WARM + N)
	var body := _battle.get("body") as Node2D
	if body != null and is_instance_valid(body):
		body.global_position = c + Vector2(0, -288)
	_player.global_position = c + [Vector2(0, 190), Vector2(60, 60), Vector2(250, 330), Vector2(250, 330), Vector2(0, -60)][mini(k, 4)]
	if f == 0:
		if k == 5:
			quit(0)
			return true
		_ms.clear()
		if k == 1:
			_kit("polarity")
		if k == 2:
			_kit("blackout")
	if f == WARM and k == 2:
		_kit("circuit")
	if f == WARM and k == 3:
		_kit("total-discharge")
	if k == 1 and f == WARM + 170:
		_kit("polarity") # de novo: a janela inteira com o piso carregado
	if k == 4 and f >= WARM and (f - WARM) % 100 == 0:
		_kit("discharge")
	var now := Time.get_ticks_usec()
	if f > WARM:
		_ms.append(float(now - _last) / 1000.0)
	_last = now
	if f == WARM + N - 1:
		var sum := 0.0
		for v in _ms:
			sum += v
		var sorted := _ms.duplicate()
		sorted.sort()
		print("PLANT_BENCH %s frames=%d avg=%.2f p95=%.2f nodes=%d draws=%d" % [["repouso", "polaridade", "escuro", "descarga-total", "penas"][k], _ms.size(), sum / _ms.size(),
			sorted[int(sorted.size() * 0.95)], int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	return false


## Entrada (S1f): um quadro em cada instante de INTRO_AT, mais o jogo devolvido e o Zapdos de verdade no poleiro.
func _intro_shots() -> bool:
	var intro: Node = _battle.call("intro")
	if intro == null:
		return false
	var t := float(intro.get("_t"))
	if _intro_k < INTRO_AT.size():
		if t >= INTRO_AT[_intro_k]:
			_shot("entrada-%02d" % _intro_k)
			_intro_k += 1
			_wait = 0
		return false
	if bool(intro.call("playing")):
		_wait = 0
		return false
	if _wait == 12:
		_shot("entrada-%02d" % INTRO_AT.size())
	if _wait == 70:
		_shot("entrada-%02d" % (INTRO_AT.size() + 1))
		quit(0)
		return true
	return false


## Passeio pela arena (S1f): nome e deslocamento do centro; depois os estados dos pilares e o escuro.
const SPOTS: Array[Array] = [
	["ninho", Vector2(0, 40)], ["norte", Vector2(0, -610)], ["sul", Vector2(0, 640)], ["leste", Vector2(640, 0)], ["oeste", Vector2(-640, 0)],
	["baia-se", Vector2(470, 470)], ["baia-so", Vector2(-470, 470)], ["baia-no", Vector2(-470, -470)], ["baia-ne", Vector2(470, -470)],
	["cabos", Vector2(360, -250)],
]


func _arena_shots() -> bool:
	var c: Vector2 = (_battle.get("arena") as Node2D).get("center")
	var mech: Node = (_battle.get("arena") as Node).get("mechanic")
	var body := _battle.get("body") as Node2D
	var k := (_wait - 1) / 30
	var f := (_wait - 1) % 30
	if body != null and is_instance_valid(body):
		body.global_position = c + Vector2(0, -288)
	if k < SPOTS.size():
		_player.global_position = c + (SPOTS[k][1] as Vector2)
		if f == 29:
			_shot("arena-" + str(SPOTS[k][0]))
		return false
	# Estados: o pilar 2 carregado, o 3 queimado, o 1 livre; o jogador entre eles.
	var at: PackedVector2Array = mech.get("pillar_at")
	_player.global_position = c + Vector2(0, 200)
	if _wait == SPOTS.size() * 30 + 1:
		mech.call("charge_pillar", 2, 60.0)
		mech.call("burn_pillar", 3)
	if _wait == SPOTS.size() * 30 + 40:
		_shot("arena-estados")
		_player.global_position = at[2] + Vector2(-40, -70)
	if _wait == SPOTS.size() * 30 + 41:
		_player.global_position = at[2] + Vector2(-40, -70)
	if _wait > SPOTS.size() * 30 + 41 and _wait < SPOTS.size() * 30 + 80:
		_player.global_position = at[2] + Vector2(-30, -60)
	if _wait == SPOTS.size() * 30 + 79:
		_shot("arena-atras")
	if _wait == SPOTS.size() * 30 + 80:
		_kit("blackout")
	if _wait >= SPOTS.size() * 30 + 80:
		_player.global_position = c + Vector2(0, 200)
	if _wait == SPOTS.size() * 30 + 260:
		_shot("arena-escuro")
		_kit("circuit")
	if _wait == SPOTS.size() * 30 + 300:
		_shot("arena-escuro-aviso")
		quit(0)
		return true
	return false


func _gen() -> Node2D:
	return (_run.get_node("Event").get("generators") as Array)[0]


func _place(off: Vector2) -> void:
	_player.global_position = _gen().global_position + off


func _prop(k: int) -> Vector2:
	var p: Vector4i = PlantLayout.SECTORS[k]
	return Vector2(p.y, p.z)


## Paradas do passeio: nome, gerador (-1 = coordenada do mundo) e deslocamento em px. Cada parada de gerador sai apagada e,
## na segunda volta, ligada do mesmo lugar.
const STOPS: Array[Array] = [
	["caldeiras", 1, Vector2(20, 74)], ["comando", 2, Vector2(10, 74)], ["bombas", 3, Vector2(10, 74)], ["maquinas", 0, Vector2(10, 74)],
	["caldeiras-atras", 1, Vector2(96, -204)], ["comando-atras", 2, Vector2(-14, -200)], ["bombas-atras", 3, Vector2(132, -146)],
	["caminho-a", -1, Vector2(-430, 300)], ["caminho-b", -1, Vector2(560, -260)], ["caminho-c", -1, Vector2(-380, -420)],
	["distante-a", -1, Vector2(2464, 352)], ["distante-b", -1, Vector2(-2200, 2250)], ["distante-c", -1, Vector2(352, -2464)],
]
const STOP_WAIT := 40


func _tour_shots() -> bool:
	_run.set("time", 200.0) # nada de marcos no meio do passeio
	_run.set("_mark_cursor", 200.0)
	var gens := _run.get_node("Event").get("generators") as Array
	var horde := _scene.get_node("Horda")
	var last := _spot >= STOPS.size() + 4
	if _wide:
		get_first_node_in_group("clearing_map").get_viewport().get_camera_2d().zoom = Vector2(0.5, 0.5)
		for n in root.find_children("*", "CanvasItem", true, false):
			var m := (n as CanvasItem).material as ShaderMaterial
			if m != null and m.shader != null and m.shader.resource_path.ends_with("cave_dark.gdshader"):
				(n as CanvasItem).visible = false
	if last:
		if _wait == 1:
			_player.global_position = (gens[3] as Node2D).global_position + Vector2(10, 74)
			var cast := horde.get("run_cast") as RunCast
			for k in 420:
				horde.call("spawn", cast.pick(300.0, root.get_node("Rng").get("spawn")), _player.global_position + Vector2.from_angle(k * 2.4) * (130.0 + 24.0 * sqrt(float(k))), 30.0, 1.0, 1.0)
		if _wait == STOP_WAIT:
			_shot("horda-bombas")
			quit(0)
			return true
		return false
	if not _wide:
		horde.call("clear")
	var lit := _spot >= STOPS.size()
	var stop: Array = STOPS[_spot - STOPS.size() if lit else _spot]
	var at: Vector2 = stop[2]
	if int(stop[1]) >= 0:
		at += (gens[stop[1]] as Node2D).global_position
	if _wait == 1 and lit:
		_run.get_node("Event").call("_light", gens[stop[1]])
	_player.global_position = at
	if _wait >= STOP_WAIT:
		_shot(("amplo-" if _wide else "") + str(stop[0]) + ("-ligado" if lit else ""))
		_spot += 1
		_wait = 0
	return false


## Trajeto guiado pelo recorte, com o jogador parado em cada ponto.
func _map_shots() -> void:
	var horde := _scene.get_node("Horda")
	match _wait:
		30:
			_shot("chegada")
			_place(Vector2(150, 90))
		60:
			_shot("apagado")
			_place(Vector2(-330, -6))
		90:
			_shot("parede")
			_place(_prop(0) + Vector2(-6, -40))
		120:
			_shot("atras")
			_place(_prop(0) + Vector2(-6, 34))
		150:
			_shot("frente")
			_place(Vector2(0, -34))
		180:
			_shot("gerador-atras")
			_place(Vector2(14, 48))
		430:
			_shot("enchendo")
		700:
			_place(Vector2(96, 40))
		940:
			_shot("ligado")
		_:
			pass
	if _wait > 900 and _wait < 1060 and (_gen().get("_arcs") as PackedVector2Array).size() > 0 and float(_gen().get("_arc_left")) > 0.02 and float(_gen().get("_arc_left")) < 0.15 and not _done.has("choque"):
		_done["choque"] = true
		_shot("choque")
	if _wait == 1100:
		var cast := horde.get("run_cast") as RunCast
		for k in 420:
			horde.call("spawn", cast.pick(300.0, root.get_node("Rng").get("spawn")), _gen().global_position + Vector2.from_angle(k * 2.4) * (130.0 + 24.0 * sqrt(float(k))), 30.0, 1.0, 1.0)
	if _wait == 1130:
		_shot("horda")
		horde.call("clear")
		_run.set("time", 396.9)
		_run.set("_mark_cursor", 396.9)
	if _wait == 1550:
		_place(Vector2(60, 130))
		for b: Node2D in get_nodes_in_group("plant_ball"):
			if bool(b.get("fake")) and _fake == null:
				_fake = b
	if _wait > 1550 and _fake != null and is_instance_valid(_fake):
		if not _done.has("apagao"):
			# Uma de verdade e uma falsa lado a lado, perto do setor.
			var row := 0
			for b: Node2D in get_nodes_in_group("plant_ball"):
				if row < 5:
					b.global_position = _gen().global_position + Vector2(-30 + row * 46, 196)
					b.set("fake", row % 2 == 1)
					b.set("_t", 1.0)
					row += 1
					if row == 2:
						_fake = b
			_done["apagao"] = true
		if _wait == 1580:
			_shot("apagao")
			_fake.set("_t", 1.95)
		elif _wait == 1586:
			_shot("bolas")
			_fake.set("fuse", 0.6)
		elif _wait == 1596:
			_shot("pavio-a")
		elif _wait == 1601:
			_shot("pavio-b")
	if _wait == 1660:
		if _map_only:
			quit(0)
		_run.set("time", 599.5)
		_run.set("_mark_cursor", 599.5)
		_go()
