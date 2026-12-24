extends SceneTree

## Capturas das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3).
## `--recorte`: o trecho desenhado (S3v), para as pranchas de tools/seafoam_sheet.py; `--only` escolhe grupos: lugar, pedra,
## gelo, galeria, fundo, horda, realce, agua.
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_seafoam.gd -- --out=/pasta [--only=a,b]
## Momentos: chegada, pedra, canal (seco e represado), gelo (rachado, na beira do buraco), galeria, luta (rajada com muralhas)
## e zero (nevasca com o Zero Absoluto em aviso).
## Arena e entrada (S3f): `-- --intro` (a entrada em quadros), `-- --arena` (passeio, muralhas, gelo, fases, nevasca e vitória), `-- --fall` (derrota na nevasca) e
## `-- --bench` (tempo de quadro); `--dams=02` represa antes os canais 0 e 2 (norte, leste, oeste). Pranchas:
## tools/frost_arena_sheet.py.
## Golpes (S3g): `-- --moves` (cada golpe em seis quadros: aviso, golpe, eco; `--dark` na nevasca, `--only=rajada,zero`
## escolhe, `--clean` tira a HUD). Folhas: tools/frost_moves_sheet.py.

const SITE := "seafoam_islands"
const SHOTS: Array[String] = ["chegada", "pedra", "canal", "gelo", "galeria", "luta", "zero"]

var _out := "user://seafoam"
var _only: PackedStringArray = []
var _scene: Node
var _run: Node
var _player: Node2D
var _i := -1
var _wait := 0
var _ready_scene := false
var _recorte := false
var _spots: Array[Vector2] = [] ## --at=x,y: capturas soltas, sem HUD
var _hidden: Array[CanvasLayer] = []
var _bench := false
var _ms := PackedFloat32Array()
var _last := 0
var _bf := 0
var _nodes := 0
var _intro_n := 0
var _intro := false
var _intro_k := 0
var _arena := false
var _fall := false
var _won := 0
var _dams := ""
var _step := 0
var _moves := false
var _dark := false
var _clean := false
var _mv := 0
## Golpes: nome, golpe do kit, chefe e jogador (do centro da arena), quadros depois do lançamento, preparo.
const MOVES: Array[Array] = [
	["rajada", "frost-gale", Vector2(-200, -60), Vector2(60, 40), [14, 40, 56, 60, 70, 96], ""],
	["rajada-muralha", "frost-gale", Vector2(-110, 60), Vector2(330, 80), [14, 40, 56, 60, 70, 96], "wall"],
	["lancas", "ice-spears", Vector2(-230, -60), Vector2(60, 50), [10, 36, 49, 54, 66, 88], ""],
	["investida", "glide", Vector2(-230, 0), Vector2(60, 30), [10, 40, 56, 76, 96, 118], ""],
	["mergulho", "snow-dive", Vector2(-190, -60), Vector2(0, 110), [16, 44, 60, 68, 76, 92], ""],
	["muralha", "glacier", Vector2(-40, -190), Vector2(0, 140), [8, 28, 50, 68, 78, 130], ""],
	["onda", "freeze-dry", Vector2(-60, -30), Vector2(110, 60), [10, 38, 52, 62, 74, 88], ""],
	["nevasca", "whiteout", Vector2(-120, -100), Vector2(40, 60), [14, 34, 56, 78, 100, 150], ""],
	["nevasca-sai", "", Vector2(-120, -100), Vector2(40, 60), [2, 12, 24, 36, 50, 70], "out"],
	["granizo", "hail", Vector2(-170, -110), Vector2(-60, 60), [22, 42, 48, 60, 78, 100], "walk"],
	["zero", "absolute-zero", Vector2(-90, -60), Vector2(150, 170), [20, 90, 160, 222, 232, 262], "shut"],
	["zero-abrigo", "absolute-zero", Vector2(-90, 60), Vector2(330, 250), [20, 90, 160, 222, 232, 262], ""],
	["zero-longe", "absolute-zero", Vector2(-90, -60), Vector2(20, 40), [20, 90, 160, 222, 232, 262], "far"],
	["caido", "glide", Vector2(-20, 60), Vector2(280, 60), [40, 58, 66, 74, 96, 180], "wall"],
]
const INTRO_AT: Array[float] = [0.3, 1.3, 2.0, 2.45, 3.0, 3.3, 3.75, 4.2, 4.75, 5.15, 5.42, 6.2, 7.25, 7.62, 8.2, 8.56, 8.82, 9.6, 10.25]


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		_recorte = _recorte or a == "--recorte"
		_bench = _bench or a == "--bench"
		_intro = _intro or a == "--intro"
		_arena = _arena or a == "--arena" or a == "--fall"
		_fall = _fall or a == "--fall"
		_moves = _moves or a == "--moves"
		_dark = _dark or a == "--dark"
		_clean = _clean or a == "--clean"
		if a.begins_with("--dams="):
			_dams = a.trim_prefix("--dams=")
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split(",")
			_spots.append(Vector2(float(v[0]), float(v[1])))
			_recorte = true
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")


func _process(_delta: float) -> bool:
	_wait += 1
	if _run != null and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if not _ready_scene:
		if not _boot() and _ready_scene and _recorte:
			_shots()
		return false
	if _recorte:
		return false
	if _bench:
		return _bench_tick()
	if _intro or _arena or _moves:
		return _final_shots()
	if _i < 0 or _wait >= _hold(SHOTS[_i]):
		if _i >= 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [_out, SHOTS[_i]])
			print("SHOT ", SHOTS[_i])
		_i += 1
		while _i < SHOTS.size() and not _only.is_empty() and not _only.has(SHOTS[_i]):
			_i += 1
		if _i >= SHOTS.size():
			quit()
			return true
		_wait = 0
	_stage(SHOTS[_i])
	return false


func _boot() -> bool:
	if _scene == null:
		var cfg: Node = root.get_node("RunConfig")
		cfg.set("site", SITE)
		cfg.set("mode", "normal")
		cfg.set("threat", Regions.threat_of(SITE))
		cfg.set("dex", 4)
		root.get_node("SaveGame").call("use_memory_defaults")
		DirAccess.make_dir_recursive_absolute(_out)
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		_wait = 0
		return false
	if _wait < 5:
		return false
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	for m in [240, 360, 480]:
		(_run.get("_mark_done") as Dictionary)[m] = true
	_time(90.0)
	_ready_scene = true
	return false


func _hold(shot: String) -> int:
	return {"chegada": 240, "luta": 60, "zero": 150}.get(shot, 90)


func _stage(shot: String) -> void:
	var tide := _run.get_node("Event")
	var gym := _run.get_node_or_null("Gym")
	match shot:
		"pedra":
			_player.global_position = SeafoamLayout.ROCK_FROM[1] + Vector2(44, 0)
		"canal":
			if _wait == 0:
				tide.call("_dam", (tide.get("rocks") as Array)[1])
			_player.global_position = Vector2(20.5, -5.0) * 32.0
		"gelo":
			_player.global_position = Vector2(-0.5, -23.5) * 32.0
			if _wait == 0:
				_time(588.0) # o gelo aguenta
				for t: Vector2i in [Vector2i(2, -24), Vector2i(3, -24), Vector2i(3, -23)]:
					(tide.get("cracks") as Dictionary)[t] = 2
		"galeria":
			if _wait == 0:
				_time(120.0)
				tide.call("fall")
			elif _wait == 60:
				_player.global_position = SeafoamLayout.gallery_px(Vector2i(2, 5))
		"luta", "zero":
			if gym == null:
				_wait = 0
				if bool(tide.get("below")):
					tide.call("climb")
				elif float(_run.get("time")) < 599.0:
					_time(599.5)
				return
			if str(gym.get("phase")) != "fight":
				_wait = 0
				return
			var mech: Node = (gym.get("arena") as Node).get("mechanic")
			var c: Vector2 = (gym.get("arena") as Node2D).get("center")
			var body := gym.get("body") as Node2D
			var kit := Gyms.legend_of(SITE).team[0].kit
			gym.get("brain").set("_rest", 1.0e9)
			body.global_position = c + Vector2(-60, -120)
			_player.global_position = c + Vector2(120, 170)
			if _wait == 2:
				mech.call("cast_move", kit[4 if shot == "luta" else 6], body, 0.1, 0.0, 0)
			if _wait == 12:
				mech.call("cast_move", kit[0 if shot == "luta" else 8], body, 3.8 if shot == "zero" else 0.9, 0.0, 0)


## Medição (S3f): tempo de quadro da entrada inteira e de quatro casos da luta (repouso, muralhas com rajada, nevasca,
## nevasca com Zero Absoluto), com o Articuno preso num ponto e o jogador noutro.
## Rodar com `__GL_SYNC_TO_VBLANK=0 vblank_mode=0 ... --disable-vsync --fixed-fps 60 -- --bench`, em série, duas vezes.
func _bench_tick() -> bool:
	const WARM := 60
	const N := 300
	var gym := _run.get_node_or_null("Gym")
	var now := Time.get_ticks_usec()
	var ms := float(now - _last) / 1000.0
	_last = now
	if gym == null:
		var tide := _run.get_node("Event")
		if float(_run.get("time")) < 599.0:
			for k in 3:
				if k != 1:
					tide.call("_dam", (tide.get("rocks") as Array)[k])
			_time(599.5)
		return false
	if str(gym.get("phase")) == "intro":
		_intro_n += 1
		if _intro_n > 20:
			_ms.append(ms)
		return false
	if str(gym.get("phase")) != "fight":
		if not _ms.is_empty():
			_report("entrada")
		return false
	var mech: Node = (gym.get("arena") as Node).get("mechanic")
	var c: Vector2 = (gym.get("arena") as Node2D).get("center")
	var body := gym.get("body") as Node2D
	var kit := Gyms.legend_of(SITE).team[0].kit
	gym.get("brain").set("_rest", 1.0e9)
	body.global_position = c + Vector2(-60, -120)
	_player.global_position = c + Vector2(120, 170)
	var k := _bf / (WARM + N)
	var f := _bf % (WARM + N)
	_bf += 1
	if f == 0:
		if k == 5:
			quit(0)
			return true
		_ms.clear()
		if k == 1:
			mech.call("cast_move", kit[4], body, 0.1, 0.0, 0)
		if k == 2:
			mech.call("cast_move", kit[6], body, 0.1, 0.0, 0)
	if k == 1 and (f == WARM or f == WARM + 150):
		mech.call("cast_move", kit[0], body, 0.9, 0.0, 0)
	if k == 3 and f == WARM:
		mech.call("cast_move", kit[8], body, 3.8, 0.0, 0)
	if k == 4 and f >= WARM and (f - WARM) % 150 == 0:
		gym.get("brain").call("_kit_start", 7) # granizo, dentro da nevasca
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _bf > 3 and (absi(nodes - _nodes) > 40 or ms > 50.0):
		print("SEAFOAM_BENCH_EVENT caso=%d quadro=%d ms=%.1f nos=%d (antes %d)" % [k, f, ms, nodes, _nodes])
	_nodes = nodes
	if f > WARM:
		_ms.append(ms)
	if f == WARM + N - 1:
		_report(["repouso", "rajada", "nevasca", "zero", "granizo"][k])
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


## Entrada em quadros (INTRO_AT) e passeio pela arena (S3f).
func _final_shots() -> bool:
	if bool(_run.get("won")):
		_won += 1
		if _won == 150:
			_shot("vitoria")
			quit(0)
			return true
		return false
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
			for k in 3:
				SeafoamLayout.dams[k] = 1 if _dams.contains(str(k)) else 0
			_time(599.5)
		_wait = 0
		return false
	var intro: Node = gym.call("intro")
	if _intro:
		if intro == null:
			return false
		if _intro_k < INTRO_AT.size():
			if float(intro.get("_t")) >= INTRO_AT[_intro_k]:
				_shot("entrada-%02d" % _intro_k)
				_intro_k += 1
				_wait = 0
			return false
		if bool(intro.call("playing")):
			_wait = 0
			return false
		if _wait == 12:
			_shot("entrada-%02d" % INTRO_AT.size())
		if _wait == 80:
			_shot("entrada-%02d" % (INTRO_AT.size() + 1))
			quit(0)
			return true
		return false
	if str(gym.get("phase")) == "intro":
		if _wait == 60:
			intro.call("skip")
		return false
	if str(gym.get("phase")) != "fight":
		_wait = 0
		return false
	return _move_tick(gym) if _moves else _arena_tick(gym)


## Passeio: nome, deslocamento do jogador a partir do centro. Depois os estados.
const SPOTS: Array[Array] = [["centro", Vector2(0, 150)], ["norte", Vector2(0, -560)], ["leste", Vector2(560, 40)], ["oeste", Vector2(-590, -20)],
	["sul", Vector2(0, 640)], ["pocas", Vector2(-170, 300)], ["nordeste", Vector2(420, -430)], ["noroeste", Vector2(-440, -420)]]


func _arena_tick(gym: Node) -> bool:
	var mech: Node = (gym.get("arena") as Node).get("mechanic")
	var c: Vector2 = (gym.get("arena") as Node2D).get("center")
	var body := gym.get("body") as Node2D
	var brain: Node = gym.get("brain")
	var kit := Gyms.legend_of(SITE).team[0].kit
	if body == null or not is_instance_valid(body):
		return false
	brain.set("_rest", 1.0e9)
	var ann := gym.get("_announce_label") as CanvasItem if "_announce_label" in gym else null
	if ann != null:
		ann.visible = false
	if _step < SPOTS.size() and not _fall:
		_player.global_position = c + (SPOTS[_step][1] as Vector2)
		body.global_position = c + (SPOTS[_step][1] as Vector2) * 0.55 + Vector2(110, -90)
		if _wait >= (190 if _step == 0 else 50): # a primeira espera a faixa "desperta" sair
			_shot("arena-" + str(SPOTS[_step][0]))
			_step += 1
			_wait = 0
		return false
	var k := _step - SPOTS.size()
	if _fall: # derrota no meio da nevasca
		if _wait == 1:
			mech.call("cast_move", kit[6], body, 0.1, 0.0, 0)
		if _wait == 60:
			_player.set("dev_god", false)
			_player.call("hurt", 1.0e9, "captura")
		if _wait == 200:
			_shot("derrota")
			quit(0)
			return true
		return false
	var left: PackedFloat32Array = mech.get("wall_left")
	body.global_position = c + Vector2(-80, -150)
	_player.global_position = c + Vector2(40, 130)
	match k:
		0: # muralhas inteiras
			if _wait == 1:
				mech.call("cast_move", kit[4], body, 0.1, 0.0, 0)
			if _wait == 2:
				var warn: PackedFloat32Array = mech.get("wall_warn")
				for i in warn.size():
					warn[i] = 0.1
				mech.set("wall_warn", warn)
			if _wait == 50:
				_shot("muralha-inteira")
				_next()
		1: # rachada (fim do prazo) e uma quebrada
			if _wait == 1:
				left[0] = 3.5
				mech.set("wall_left", left)
				mech.call("_drop", 1, true)
			if _wait == 40:
				_shot("muralha-rachada-quebrada")
				_next()
		2: # rajada: gelo novo e poça fechada
			_player.global_position = c + Vector2(40, 330)
			if _wait == 1:
				mech.set("_body", body)
				mech.call("cast_move", kit[0], body, 0.5, 0.0, 0)
			if _wait == 28:
				_shot("rajada-aviso")
			if _wait == 70:
				_shot("rajada-gelo")
				_next()
		3: # derretendo
			_player.global_position = c + Vector2(40, 330)
			if _wait == 1:
				var ice: PackedFloat32Array = mech.get("ice")
				for j in ice.size():
					if ice[j] > 0.0 and ice[j] < 1.0e8:
						ice[j] = 1.6
				mech.set("ice", ice)
			if _wait == 20:
				_shot("gelo-derretendo")
				_next()
		4: # fase 2: geada
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * 0.6)
			if _wait == 150:
				_shot("fase-2")
				_next()
		5: # fase 3: nevasca
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * 0.3)
				mech.call("cast_move", kit[6], body, 0.1, 0.0, 0)
			_player.global_position = c + Vector2(40.0 + minf(float(_wait), 150.0) * 1.2, 130.0 + minf(float(_wait), 150.0) * 0.8)
			if _wait == 200:
				_shot("fase-3-nevasca")
				_next()
		6: # Zero Absoluto em aviso, com uma poça fechada
			_player.global_position = c + Vector2(220, 250)
			if _wait == 1:
				mech.call("freeze_pool", 4, 26.0)
				mech.call("cast_move", kit[8], body, 3.8, 0.0, 0)
			if _wait == 90:
				_shot("zero-aviso")
			if _wait == 260:
				_shot("zero-depois")
				_next()
		7: # vitória: a nevasca passa e a arena fica
			body.call("hurt", 1.0e9, "captura")
	return false


## Golpes (S3g): um por vez, com a arena limpa entre eles; o corpo e o jogador presos até o lançamento.
func _move_tick(gym: Node) -> bool:
	while _mv < MOVES.size() and not _only.is_empty() and not _only.has(str(MOVES[_mv][0])):
		_mv += 1
	if _mv >= MOVES.size():
		quit(0)
		return true
	var mech: Node = (gym.get("arena") as Node).get("mechanic")
	var c: Vector2 = (gym.get("arena") as Node2D).get("center")
	var body := gym.get("body") as Node2D
	var brain: Node = gym.get("brain")
	var m := MOVES[_mv]
	var f := _wait - (200 if _step == 0 else 60) # o primeiro espera a faixa "desperta" sair
	if _wait == 1:
		(brain.get("hazards") as LegendHazards).clear()
		for k in 4:
			mech.call("_drop", k, false)
		for k in 5:
			mech.call("freeze_pool", k, 0.0)
		var ice: PackedFloat32Array = mech.get("ice")
		for j in ice.size():
			if ice[j] < 1.0e8:
				ice[j] = 0.0
		mech.set("ice", ice)
		mech.set("_zero_t", 0.0)
		mech.set("_gale_t", 0.0)
		(mech.get("moves") as Node).call("clear")
		(mech.get("art") as Node).call("reset_walls")
		brain.set("op", 0)
		brain.set("knocked", false)
		brain.set("_cur", -1)
		brain.set("_busy_t", 0.0)
		brain.set("_dash_phase", 0)
		body.visible = true
		body.set("hold_t", 0.0)
		var out := str(m[5]) == "out"
		if bool(mech.get("white")) != (_dark or out):
			mech.call("_whiteout", _dark or out)
		var weapons := _player.get_node_or_null("Combat")
		if weapons != null:
			weapons.process_mode = Node.PROCESS_MODE_DISABLED
		var hud := _scene.get_node_or_null("HUD") as CanvasLayer
		if hud != null:
			hud.visible = not _clean
	if f < 0:
		body.global_position = c + (m[2] as Vector2)
		brain.set("_rest", 1.0e9)
	_player.global_position = c + (m[3] as Vector2)
	if str(m[5]) == "walk": # anda, como quem joga: cada pedra cai num ponto
		_player.global_position += Vector2(2.4 * maxf(f, 0.0), 0.0)
	if f == -30 and str(m[5]) == "wall":
		var warn: PackedFloat32Array = mech.get("wall_warn")
		warn[1] = 0.05
		mech.set("wall_warn", warn)
	if f == -5 and (str(m[5]) == "shut" or str(m[5]) == "far"):
		mech.call("freeze_pool", 2, 26.0)
		if str(m[5]) == "far":
			for k: int in [0, 3, 4]:
				mech.call("freeze_pool", k, 26.0)
	if f == 0:
		if str(m[5]) == "out":
			mech.call("_whiteout", false)
		else:
			(brain.get("hazards") as LegendHazards).clear()
			var kit := Gyms.legend_of(SITE).team[0].kit
			for k in kit.size():
				if kit[k].id == str(m[1]):
					brain.call("_kit_start", k)
	var at: Array = m[4]
	var k := at.find(f)
	if k >= 0:
		_shot("%s-%d" % [m[0], k])
		if k == at.size() - 1:
			_mv += 1
			_step = 1
			_wait = -30 # folga: o que sobrou acaba antes do próximo
	return false


func _next() -> void:
	_step += 1
	_wait = 0


## Média e p95 sem os engasgos (> 50 ms), que são contados à parte: o primeiro tiro de fogo que acerta algo monta o FireFx
## (76 MultiMesh e os shaders, ~0,9 s) no meio de um caso qualquer, e numa run de verdade isso acontece muito antes do chefe.
func _report(tag: String) -> void:
	var sum := 0.0
	var kept := PackedFloat32Array()
	for v in _ms:
		if v <= 50.0:
			sum += v
			kept.append(v)
	kept.sort()
	print("SEAFOAM_BENCH %s frames=%d avg=%.2f p95=%.2f engasgos=%d nodes=%d draws=%d" % [tag, kept.size(), sum / kept.size(), kept[int(kept.size() * 0.95)],
		_ms.size() - kept.size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	_ms.clear()


func _time(t: float) -> void:
	_run.set("time", t)
	_run.set("_mark_cursor", t)


# ---------------------------------------------------------------- recorte (S3v)

func _wants(part: String) -> bool:
	return _spots.is_empty() and (_only.is_empty() or _only.has(part))


func _hud(on: bool) -> void:
	if on:
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()
		return
	for n in _scene.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible and not n is ScreenFade:
			_hidden.append(n as CanvasLayer)
			(n as CanvasLayer).visible = false


## Sem horda nem tiro: só o lugar.
func _still(on: bool) -> void:
	_scene.get_node("Horda").process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	(_scene.get_node("Horda") as CanvasItem).visible = not on
	_run.set("state", "still" if on else "playing")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _goto(at: Vector2, frames := 40) -> void:
	_player.global_position = at
	_player.set("velocity", Vector2.ZERO)
	(_player.get_node("Camera") as Camera2D).reset_smoothing()
	for i in frames: # no gelo ele escorregaria para longe do ponto
		_player.global_position = at
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


## Anda de verdade, com a tecla, por `n` quadros.
func _press(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _crowd(n: int) -> void:
	var horde := _scene.get_node("Horda")
	var bag := RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), SiteTheme.current())
	horde.call("set_cast", bag)
	for k in n:
		var a := float(k) * 2.399963
		var at := _player.global_position + Vector2.from_angle(a) * (70.0 + 20.0 * sqrt(float(k)) * 1.7)
		if WorldGen.terrain(floori(at.x / 32.0), floori(at.y / 32.0)) == WorldGen.FLOOR:
			horde.call("spawn", bag.pick(120.0, root.get_node("Rng").get("spawn")), at, 30.0)


func _shots() -> void:
	var tide := _run.get_node("Event")
	var cam := _player.get_node("Camera") as Camera2D
	var rest := cam.zoom
	var rocks: Array = tide.get("rocks")
	root.get_node("Journal").set("_toast_held", true)
	_hud(false)
	_still(true)
	for i in _spots.size():
		await _goto(_spots[i], 60)
		await _snap("spot-%d" % i)
	if _wants("lugar"):
		for row: Array in [["chegada", Vector2(0, 60)], ["naufragio", Vector2(-60, 330)], ["orgao", Vector2(230, -230)], ["leste", Vector2(620, -120)],
				["norte", Vector2(-300, -620)], ["lago", Vector2(200, -740)], ["pedra-leste", Vector2(1000, -60)], ["pedra-oeste", Vector2(-900, -300)],
				["barcos", Vector2(784, 3260)], ["barcos-2", Vector2(1808, -480)], ["coral", Vector2(-3024, -500)], ["coral-2", Vector2(-432, -1880)],
				["basalto", Vector2(-3088, -2900)], ["praia", Vector2(1680, -1640)], ["praia-2", Vector2(1712, 4340)], ["gelo", Vector2(-528, 3060)]]:
			await _goto(row[1] as Vector2, 50)
			await _snap("lugar-" + str(row[0]))
	if _wants("agua"):
		await _goto(Vector2(300, -330), 40)
		for k in 4:
			await _snap("agua-leste-%d" % k)
			await _frames(8)
		await _goto(Vector2(650, 60), 40)
		for k in 4:
			await _snap("agua-sul-%d" % k)
			await _frames(8)
	if _wants("gelo"):
		tide.set("below", false)
		await _goto(Vector2(160, -800), 40)
		var base := Vector2i(3, -26)
		await _snap("gelo-inteiro")
		for t: Vector2i in [base, base + Vector2i(1, 0), base + Vector2i(3, 0), base + Vector2i(3, 1), base + Vector2i(0, 2)]:
			tide.call("_crack", t)
		await _frames(30)
		await _snap("gelo-1")
		for t: Vector2i in [base + Vector2i(1, 0), base + Vector2i(3, 0), base + Vector2i(3, 1), base + Vector2i(4, 1)]:
			tide.call("_crack", t)
		await _frames(30)
		await _snap("gelo-2")
		for t: Vector2i in [base + Vector2i(3, 0), base + Vector2i(3, 1)]:
			tide.call("_crack", t)
		for k in 3:
			await _frames(6)
			await _snap("gelo-abre-%d" % k)
		await _frames(40)
		await _snap("gelo-3")
	if _wants("pedra"):
		_run.set("state", "playing")
		var rock := rocks[1] as SeafoamRock
		await _goto(rock.global_position + Vector2(120, 30), 50)
		await _snap("pedra-0")
		await _goto(rock.global_position + Vector2(44, 0), 6)
		_press(KEY_A, true)
		while rock.gone < 70.0:
			await process_frame
		await _snap("pedra-1")
		while rock.gone < 125.0:
			await process_frame
		await _snap("pedra-2")
		while not rock.done:
			await process_frame
		_press(KEY_A, false)
		for k in 6:
			await _snap("pedra-cai-%d" % k)
			await _frames(9)
		await _frames(90)
		await _snap("pedra-3")
		await _goto(Vector2(700, 60), 50)
		await _snap("pedra-seco")
		var north := rocks[0] as SeafoamRock
		await _goto(north.global_position + Vector2(20, -46), 50)
		await _snap("pedra-norte")
		north.gone = 190.0
		await _frames(60)
		await _goto(Vector2(-200, -330), 90)
		await _snap("pedra-norte-3")
		_still(true)
	if _wants("horda"):
		_still(false)
		_hud(true)
		_time(120.0)
		await _goto(Vector2(40, 60), 60)
		_crowd(90)
		await _frames(90)
		await _snap("horda-chegada")
		await _goto(Vector2(170, -790), 20)
		for t: Vector2i in [Vector2i(3, -25), Vector2i(7, -26), Vector2i(4, -23), Vector2i(8, -24)]:
			tide.call("_crack", t)
			tide.call("_crack", t)
		for t: Vector2i in [Vector2i(5, -27), Vector2i(2, -23), Vector2i(6, -23)]:
			tide.call("_crack", t)
		(tide as Node).process_mode = Node.PROCESS_MODE_DISABLED
		_crowd(80)
		await _frames(50)
		await _snap("horda-gelo")
		(tide as Node).process_mode = Node.PROCESS_MODE_INHERIT
		await _goto(Vector2(560, -120), 20)
		_crowd(80)
		await _frames(70)
		await _snap("horda-leste")
		_hud(false)
		_still(true)
	if _wants("realce"): # a mesma cena, coberta de propósito, com o contorno de antes (o da Safari) e com o das Ilhas
		_still(false)
		_time(120.0)
		await _goto(Vector2(560, -250), 40)
		_crowd(40)
		await _frames(20)
		var horde := _scene.get_node("Horda")
		_player.process_mode = Node.PROCESS_MODE_DISABLED
		var spots: PackedVector2Array = horde.get("pos")
		for k in mini(int(horde.get("count")), 7):
			spots[k] = _player.global_position + Vector2(float(k % 4) * 22.0 - 33.0, 10.0 + float(k / 4) * 12.0)
		horde.set("pos", spots)
		await _frames(2)
		horde.process_mode = Node.PROCESS_MODE_DISABLED
		var halo := _player.find_child("BodyHalo", true, false) as Sprite2D
		halo.process_mode = Node.PROCESS_MODE_ALWAYS
		await _frames(30)
		await _snap("realce-depois")
		var mat := halo.material as ShaderMaterial
		mat.set_shader_parameter("line", null)
		mat.set_shader_parameter("ghost", null)
		await _frames(2)
		await _snap("realce-antes")
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		_still(true)
	if _wants("fundo"):
		cam.zoom = Vector2(2, 2)
		_player.process_mode = Node.PROCESS_MODE_DISABLED
		for row: Array in [["colunas", Vector2(300, -196), -52.0], ["proa", Vector2(-250, 296), -50.0], ["mastro", Vector2(150, 262), -44.0], ["gelo", Vector2(590, 160), -44.0],
				["coral", Vector2(-520, -96), -36.0], ["pedra", SeafoamLayout.ROCK_FROM[2], -34.0]]:
			for k in 3:
				await _goto((row[1] as Vector2) + Vector2(4, [row[2], -24.0, 30.0][k]), 12)
				await _snap("fundo-%s-%d" % [row[0], k])
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		cam.zoom = rest
	if _wants("galeria"):
		_run.set("state", "playing")
		_time(150.0)
		tide.call("fall")
		await _frames(110)
		_still(true)
		await _snap("galeria-queda")
		await _goto(SeafoamLayout.gallery_px(Vector2i(-4, 5)), 50)
		for k in 3:
			await _snap("galeria-corrente-%d" % k)
			await _frames(6)
		var exit := SeafoamLayout.gallery_px(SeafoamLayout.EXIT)
		await _goto(exit + Vector2(-150, -10), 50)
		await _snap("galeria-subida-0")
		_player.global_position = exit + Vector2(0, 10)
		_run.set("state", "playing")
		var shown := 0
		for f in 100:
			await process_frame
			var k := float((tide.get("_lift") as SeafoamLift).progress)
			if shown < 3 and k >= [0.25, 0.6, 0.93][shown]:
				shown += 1
				await _snap("galeria-subida-%d" % shown)
		await _frames(60)
		await _snap("galeria-volta")
	quit(0)
