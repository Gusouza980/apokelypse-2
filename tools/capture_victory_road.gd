extends SceneTree

## Capturas da Estrada Vitória (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S4).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_victory_road.gd -- --out=/pasta [--only=a,b]
## Golpes do Moltres (S4g): `-- --moves [--only=a,b] [--clean]`, seis quadros por golpe (MOVES); prancha: tools/pyre_moves_sheet.py.
## `--recorte`: o trecho desenhado (S4v), para as pranchas de tools/victory_sheet.py; `--only` escolhe grupos: lugar, porta, salas,
## parede, alto (Fogo e Terra), poeira, pedra, soterrado, soterrado2, horda, horda2, fundo; mapa e selos só quando pedidos. `--at=x,y`: capturas soltas, sem HUD.
## Momentos: chegada, parede (trincada), portas (abertas), duelo, desabamento, luta (fogo, cinza e colunas) e sol.
## Arena e entrada do Moltres (S4f): `-- --intro` (a entrada em quadros), `-- --arena` (passeio, fogo e cinza, colunas, fases,
## Incêndio, Sol, brasa e vitória), `-- --fall` (derrota) e `-- --bench` (tempo de quadro). Pranchas: tools/frost_arena_sheet.py (é genérico).

## Conta online de mentira: com ela o mapa respeita os selos num build de desenvolvimento (Regions.debug_open).
class FakeSync extends Node:
	func enqueue(_event: Dictionary) -> void:
		pass
	func mark_dirty() -> void:
		pass
	func stop() -> void:
		pass


const SITE := "victory_road"
const SHOTS: Array[String] = ["chegada", "parede", "portas", "duelo", "desabamento", "luta", "sol"]

var _out := "user://victory"
var _only: PackedStringArray = []
var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _i := -1
var _wait := 0
var _ready_scene := false
var _recorte := false
var _spots: Array[Vector2] = []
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
var _step := 0
var _moves := false
var _clean := false
var _mv := 0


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
		_clean = _clean or a == "--clean"
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split(",")
			_spots.append(Vector2(float(v[0]), float(v[1])))
			_recorte = true
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")


func _process(_delta: float) -> bool:
	_wait += 1
	if _only.has("selos"):
		if _wait == 1:
			_seals()
		return false
	if _run != null and str(_run.get("state")) in ["levelup", "item"]:
		_calm()
	if not _ready_scene:
		_boot()
		if _ready_scene and _recorte:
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


func _boot() -> void:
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
		return
	if _wait < 5:
		return
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_ev = _run.get_node("Event")
	_time(90.0)
	_ready_scene = true


func _hold(shot: String) -> int:
	return {"chegada": 240, "duelo": 260, "desabamento": 330, "luta": 170, "sol": 130}.get(shot, 100)


func _stage(shot: String) -> void:
	match shot:
		"parede":
			_put_once(Vector2(0.5, -25.0))
		"portas":
			if _wait == 0:
				_time(199.8)
			_put_once(Vector2(-14.0, -24.0))
		"duelo":
			if _wait == 0 and int((_ev.get("gate_open") as PackedByteArray)[0]) == 0:
				_ev.call("_open_gate", 0)
			_put_once(VictoryLayout.room_px(0) / 32.0 + Vector2(0, 3))
		"desabamento":
			if _wait == 0:
				if int(_ev.get("duel")) >= 0:
					for b in get_nodes_in_group("gym_member"):
						b.free()
					_ev.call("_win_door", (_ev.get("doors") as Array)[0])
				_ev.call("_climb", 0)
				_put(Vector2(-10.0, -70.0))
				_ev.set("_hall_t", 60.0)
				_time(380.0)
		"luta", "sol":
			var gym := _run.get_node_or_null("Gym")
			if gym == null:
				_wait = 0
				if float(_run.get("time")) < 599.0:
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
			if shot == "luta":
				if _wait == 2:
					mech.call("cast_move", kit[4], body, 0.1, 0.0, 0)
				if _wait in [4, 130]:
					mech.call("cast_move", kit[0], body, 0.6 if _wait == 130 else 0.1, 0.0, 0)
			elif _wait == 2:
				mech.call("cast_move", kit[9], body, 3.8, 0.0, 0)


## Medição (S4f): tempo de quadro da entrada inteira e de quatro casos da luta (repouso, fogo e cinza em metade das células,
## Incêndio em aviso, Sol Descendente com colunas, vento e chuva de brasas), com o Moltres preso num ponto e o jogador noutro.
## Rodar com `__GL_SYNC_TO_VBLANK=0 vblank_mode=0 ... --disable-vsync --fixed-fps 60 -- --bench`, em série, duas vezes.
func _bench_tick() -> bool:
	const WARM := 60
	const N := 300
	var gym := _run.get_node_or_null("Gym")
	var now := Time.get_ticks_usec()
	var ms := float(now - _last) / 1000.0
	_last = now
	if gym == null:
		if float(_run.get("time")) < 599.0:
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
		if k == 6:
			quit(0)
			return true
		_ms.clear()
		if k >= 2:
			_wipe(mech)
		if k == 3 or k == 4:
			mech.call("cast_move", kit[4], body, 0.1, 0.0, 0)
	if k == 1 and (f == 0 or f == 180):
		# Metade das células, em xadrez: fogo por 2,6 s e depois cinza; a outra metade na segunda leva.
		var side := int(mech.get("side"))
		for j in side * side:
			if (j % side + j / side + (0 if f == 0 else 1)) % 2 == 0:
				mech.call("ignite", j, 0.3)
	if k == 2 and (f == 20 or f == WARM + 200):
		mech.call("cast_move", kit[7], body, 3.2, 0.0, 0)
	if k == 3 and (f == WARM or f == WARM + 240):
		mech.call("cast_move", kit[9], body, 3.8, 0.0, 0)
	if k == 4 and f >= WARM and (f - WARM) % 200 == 0:
		gym.get("brain").call("_kit_start", 5) # vento, com as colunas de pé
	if k == 5 and f >= WARM and (f - WARM) % 150 == 0:
		gym.get("brain").call("_kit_start", 8) # chuva de brasas
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _bf > 3 and (absi(nodes - _nodes) > 40 or ms > 50.0):
		print("VICTORY_BENCH_EVENT caso=%d quadro=%d ms=%.1f nos=%d (antes %d)" % [k, f, ms, nodes, _nodes])
	_nodes = nodes
	if f > WARM:
		_ms.append(ms)
	if f == WARM + N - 1:
		_report(["repouso", "fogo", "incendio", "sol", "vento", "chuva"][k])
	return false


## Apaga fogo, cinza e aviso (só para a medição e as capturas).
func _wipe(mech: Node) -> void:
	for key in ["warn", "fire", "ash"]:
		var a: PackedFloat32Array = mech.get(key)
		a.fill(0.0)
		mech.set(key, a)


func _report(tag: String) -> void:
	var sum := 0.0
	var kept := PackedFloat32Array()
	for v in _ms:
		if v <= 50.0:
			sum += v
			kept.append(v)
	kept.sort()
	print("VICTORY_BENCH %s frames=%d avg=%.2f p95=%.2f engasgos=%d nodes=%d draws=%d" % [tag, kept.size(), sum / kept.size(), kept[int(kept.size() * 0.95)],
		_ms.size() - kept.size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	_ms.clear()


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


const INTRO_AT: Array[float] = [0.25, 0.9, 1.5, 1.95, 2.2, 2.6, 2.95, 3.4, 3.95, 4.4, 4.85, 5.5, 6.4, 6.8, 7.05, 7.5, 8.1, 8.5, 8.8, 9.1, 9.6, 10.0, 10.4]
## Passeio: nome, deslocamento do jogador a partir do centro. Depois os estados.
const SPOTS: Array[Array] = [["centro", Vector2(0, 150)], ["norte", Vector2(0, -560)], ["leste", Vector2(560, 40)], ["oeste", Vector2(-590, -20)],
	["sul", Vector2(0, 640)], ["nordeste", Vector2(420, -430)], ["sudoeste", Vector2(-430, 420)]]


## Entrada em quadros (INTRO_AT) e passeio pela arena (S4f).
func _final_shots() -> bool:
	if bool(_run.get("won")):
		_won += 1
		if _won in [8, 20, 40, 60, 150]:
			_shot("vitoria-%d" % _won)
		if _won == 150:
			quit(0)
			return true
		return false
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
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


## Golpes: nome, id no kit, deslocamento do Moltres e do jogador, tiques depois do início em que fotografa, preparo
## (`fire`: metade do chão em fogo e parte em cinza; `cols`: colunas de pé; `ash`: um pouco de cinza; `near`: jogador na sombra
## da coluna mais perto; `reborn`: já renascido; `walk`: jogador andando).
const MOVES: Array[Array] = [
	["trilha", "wildfire", Vector2(-150, 40), Vector2(130, 60), [14, 36, 49, 57, 74, 100], ""],
	["rasante", "low-pass", Vector2(-260, -40), Vector2(110, 40), [14, 40, 56, 76, 98, 118], ""],
	["apagadas", "low-pass", Vector2(-250, -20), Vector2(110, 20), [112, 132, 156, 184, 204, 222], ""],
	["ar", "air-slash", Vector2(-170, 40), Vector2(110, 50), [10, 30, 46, 52, 62, 84], ""],
	["mergulho", "meteor-dive", Vector2(-190, -60), Vector2(0, 110), [18, 40, 52, 62, 70, 88], ""],
	["colunas", "columns", Vector2(-20, 40), Vector2(60, 130), [16, 44, 58, 66, 88, 150], ""],
	["vento", "heat-gale", Vector2(210, 30), Vector2(-40, 60), [10, 36, 54, 80, 120, 172], "cols"],
	["onda", "heat-wave", Vector2(-60, 50), Vector2(120, 70), [12, 36, 50, 64, 82, 104], ""],
	["incendio", "inferno", Vector2(-70, 60), Vector2(90, 110), [30, 90, 150, 186, 196, 208], "ash"],
	["chuva", "fire-rain", Vector2(-170, -110), Vector2(-60, 60), [20, 36, 44, 48, 66, 100], "walk"],
	["sol", "sunfall", Vector2(-170, 90), Vector2(70, 150), [24, 90, 160, 222, 232, 250], "cols"],
	["sol-sombra", "sunfall", Vector2(-90, 60), Vector2(330, 250), [90, 222, 232, 262, 320, 384], "near"],
	["recuo", "sunfall", Vector2(-120, 60), Vector2(150, 90), [222, 234, 262, 300, 350, 378], ""],
	["renascido", "wildfire", Vector2(-140, 60), Vector2(120, 80), [-10, 20, 44, 62, 90, 130], "reborn"],
	["renascido-incendio", "inferno", Vector2(-70, 60), Vector2(90, 110), [40, 100, 160, 188, 196, 230], "reborn"],
	["junto", "air-slash", Vector2(-220, -60), Vector2(70, 60), [20, 40, 50, 58, 70, 90], "fire"],
	["junto-onda", "heat-wave", Vector2(-60, 60), Vector2(110, 80), [20, 40, 52, 66, 80, 100], "fire"],
]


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
	var kit := Gyms.legend_of(SITE).team[0].kit
	var m := MOVES[_mv]
	var mode := str(m[5])
	var f := _wait - (200 if _step == 0 else 120) # o primeiro espera a faixa "desperta" sair
	if _wait == 1:
		(brain.get("hazards") as LegendHazards).clear()
		_wipe(mech)
		for k in 4:
			mech.call("_drop", k)
		for key in ["gale_t", "gale_warn", "inferno_t", "sun_t"]:
			mech.set(key, 0.0)
		mech.set("reborn", mode == "reborn")
		(mech.get("moves") as Node).call("clear")
		brain.set("op", 0)
		brain.set("_cur", -1)
		brain.set("_busy_t", 0.0)
		brain.set("_dash_phase", 0)
		body.visible = true
		body.set("hold_t", 0.0)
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
	if mode == "walk":
		_player.global_position += Vector2(2.4 * maxf(f, 0.0), 0.0)
	if mode == "near":
		var i := int(mech.call("_column_near", c + (m[3] as Vector2)))
		if i >= 0:
			var box: Rect2 = (mech.get("col_box") as Array)[i]
			_player.global_position = box.get_center() + (box.get_center() - c).normalized() * 120.0
	if f == -110 and mode in ["cols", "near"]:
		mech.call("cast_move", kit[4], body, 0.1, 0.0, 0)
	if f == -5 and mode == "ash":
		var ash: PackedFloat32Array = mech.get("ash")
		for d: Vector2 in [Vector2(-150, 200), Vector2(-86, 200), Vector2(-150, 136), Vector2(290, -40)]:
			ash[int(mech.call("cell_of", c + d))] = 12.0
		mech.set("ash", ash)
	if f == -20 and mode == "fire":
		var side := int(mech.get("side"))
		for j in side * side:
			if (j % side / 2 + j / side / 2) % 2 == 0:
				mech.call("ignite", j, 0.2)
		var ash: PackedFloat32Array = mech.get("ash")
		for j in side * side:
			if (j % side + j / side * 3) % 7 == 1:
				ash[j] = 12.0
		mech.set("ash", ash)
	if f == 0:
		(brain.get("hazards") as LegendHazards).clear()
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


func _arena_tick(gym: Node) -> bool:
	var mech: Node = (gym.get("arena") as Node).get("mechanic")
	var c: Vector2 = (gym.get("arena") as Node2D).get("center")
	var body := gym.get("body") as Node2D
	var brain: Node = gym.get("brain")
	var kit := Gyms.legend_of(SITE).team[0].kit
	if body == null or not is_instance_valid(body):
		return false
	if brain != null and is_instance_valid(brain):
		brain.set("_rest", 1.0e9)
	if _step < SPOTS.size() and not _fall:
		_player.global_position = c + (SPOTS[_step][1] as Vector2)
		body.global_position = c + (SPOTS[_step][1] as Vector2) * 0.55 + Vector2(110, -90)
		if _wait >= (190 if _step == 0 else 50): # a primeira espera a faixa "desperta" sair
			_shot("arena-" + str(SPOTS[_step][0]))
			_step += 1
			_wait = 0
		return false
	var k := _step - SPOTS.size()
	if _fall: # derrota com fogo e colunas em cena
		body.global_position = c + Vector2(-80, -150)
		if _wait == 1:
			body.set("hp", float(body.get("max_hp")) * 0.3)
			mech.call("cast_move", kit[4], body, 0.1, 0.0, 0)
			mech.call("cast_move", kit[0], body, 0.1, 0.0, 0)
		if _wait == 120:
			_player.set("dev_god", false)
			_player.call("hurt", 1.0e9, "captura")
		if _wait in [150, 240]:
			_shot("derrota-%d" % _wait)
		if _wait == 240:
			quit(0)
			return true
		return false
	if k < 8:
		body.global_position = c + Vector2(-80, -150)
		_player.global_position = c + Vector2(40, 130)
	match k:
		0: # aviso, fogo e cinza
			if _wait == 1:
				mech.call("cast_move", kit[0], body, 0.7, 0.0, 0)
			_snap_at({34: "fogo-aviso", 52: "fogo-aviso-2", 80: "fogo-pegando", 140: "fogo", 290: "cinza"})
			if _wait == 291:
				_step_on()
		1: # a cinza segura o fogo seguinte
			_player.global_position = c + Vector2(40, 170)
			if _wait == 1:
				body.global_position = c + Vector2(-220, -40)
				mech.call("cast_move", kit[0], body, 0.5, 0.0, 0)
			_snap_at({110: "cinza-segura"})
			if _wait == 111:
				_step_on()
		2: # cinza sumindo
			if _wait == 1:
				var ash: PackedFloat32Array = mech.get("ash")
				for j in ash.size():
					if ash[j] > 0.0:
						ash[j] = 1.2 + float(j % 3)
				mech.set("ash", ash)
			_snap_at({16: "cinza-sumindo"})
			if _wait == 190:
				_wipe(mech)
				_step_on()
		3: # colunas: aviso, subida, de pé, descida
			if _wait == 1:
				mech.call("cast_move", kit[4], body, 1.0, 0.0, 0)
			_snap_at({30: "coluna-aviso", 56: "coluna-aviso-2", 64: "coluna-sobe", 70: "coluna-sobe-2", 230: "colunas"})
			if _wait == 232:
				mech.call("_drop", int(mech.call("_column_near", _player.global_position)))
			_snap_at({236: "coluna-desce", 262: "coluna-crosta", 330: "coluna-crosta-fria"})
			if _wait == 331:
				_step_on()
		4: # fase 2: a arena começa a se consumir
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * 0.6)
			_snap_at({150: "fase-2"})
			if _wait == 151:
				_step_on()
		5: # Incêndio: com um pouco de cinza já no chão
			if _wait == 1:
				for d: Vector2 in [Vector2(40, 130), Vector2(104, 130), Vector2(40, 194), Vector2(-216, 66), Vector2(-216, 2)]:
					var ash: PackedFloat32Array = mech.get("ash")
					ash[int(mech.call("cell_of", c + d))] = 12.0
					mech.set("ash", ash)
				mech.call("cast_move", kit[7], body, 3.2, 0.0, 0)
			_snap_at({40: "incendio-aviso", 120: "incendio-aviso-2", 186: "incendio-aviso-3", 197: "incendio-onda", 203: "incendio-onda-2", 215: "incendio-brasa", 300: "incendio-depois"})
			if _wait == 301:
				_step_on()
		6: # fase 3
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * 0.3)
			_snap_at({150: "fase-3"})
			if _wait == 151:
				_step_on()
		7: # Sol Descendente: o jogador na sombra de uma coluna
			var i := int(mech.call("_column_near", c + Vector2(240, 272)))
			if i >= 0:
				var box: Rect2 = (mech.get("col_box") as Array)[i]
				_player.global_position = box.get_center() + (box.get_center() - c).normalized() * 120.0
			if _wait == 1:
				mech.call("cast_move", kit[4], body, 0.1, 0.0, 0)
			if _wait == 60:
				mech.call("cast_move", kit[9], body, 3.8, 0.0, 0)
			_snap_at({90: "sol-aviso", 200: "sol-aviso-2", 284: "sol-aviso-3", 292: "sol-impacto", 298: "sol-impacto-2", 360: "sol-depois"})
			if _wait == 361:
				_step_on()
		8: # brasa do renascimento
			body.global_position = c + Vector2(-150, 70)
			_player.global_position = c + Vector2(80, 30)
			if _wait == 1:
				body.set("taken_k", 1.0)
				body.set("hp", 1.0)
				body.call("hurt", 1000.0, "captura")
			if _wait in [120, 200, 280]:
				body.call("hurt", float(body.get("max_hp")) * 0.05, "captura")
			_snap_at({40: "brasa", 122: "brasa-batida", 210: "brasa-menor", 340: "brasa-quase", 366: "renasce", 374: "renasce-2", 384: "renasce-3", 440: "renasceu"})
			if _wait == 441:
				_step_on()
		9: # vitória
			body.set("taken_k", 1.0)
			body.call("hurt", 1.0e9, "captura")
	return false


func _snap_at(shots: Dictionary) -> void:
	if shots.has(_wait):
		_shot("arena-" + str(shots[_wait]))


func _step_on() -> void:
	_step += 1
	_wait = 0


func _calm() -> void:
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	_run.set("pending_levels", 0)
	if str(_run.get("state")) == "levelup":
		_run.call("finish_card")
	for n in _scene.get_children():
		if n.has_method("is_open") and n.has_method("cancel") and bool(n.call("is_open")):
			n.set("_opened_ms", 0)
			n.call("cancel")
	paused = false


func _put_once(tile: Vector2) -> void:
	if _wait == 0:
		_put(tile)


func _put(tile: Vector2) -> void:
	_player.global_position = tile * 32.0
	call_group("clearing_map", "warp_to", tile * 32.0)


func _time(t: float) -> void:
	_run.set("time", t)
	_run.set("_mark_cursor", t)


# ---------------------------------------------------------------- recorte (S4v)

func _shots() -> void:
	root.get_node("Journal").set("_toast_held", true)
	_hud(false)
	_still(true)
	for i in _spots.size():
		await _goto(_spots[i], 50)
		await _snap("spot-%d" % i)
	if _only.has("mapa"):
		# Os três salões em pedaços, para montar a planta (tools/victory_sheet.py). Só entra quando pedido.
		_player.visible = false
		(_player.get("bag") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		for g in 2:
			_ev.call("_open_gate", g)
			for r in 2:
				VictoryLayout.north[g * 2 + r] = 1
		await _frames(80)
		var plan := Camera2D.new()
		_scene.add_child(plan)
		plan.make_current()
		for h in 3:
			for j in 4:
				for i in 3:
					plan.position = Vector2(i * 900 - 900, float(VictoryLayout.HALLS[h].position.y) * 32.0 - 60.0 + j * 640.0)
					await _goto(plan.position, 24)
					await _snap("mapa-%d-%d-%d" % [h, j, i])
		plan.queue_free()
		_player.visible = true
	if _wants("lugar"):
		for row: Array in [["chegada", Vector2(0, 40)], ["bifurcacao", Vector2(0, -440)], ["frente", Vector2(0, -800)], ["leste", Vector2(640, -760)],
				["oeste", Vector2(-640, -760)], ["segundo", Vector2(0, -2080)], ["segundo-oeste", Vector2(-640, -1960)], ["segundo-leste", Vector2(640, -1960)]]:
			await _goto(row[1] as Vector2, 50)
			await _snap("lugar-" + str(row[0]))
	if _wants("parede"):
		await _goto(Vector2(0, -900), 80)
		await _snap("parede-0")
		_run.set("state", "playing")
		var crack: VictoryDoor = _ev.get("_crack")
		for k: float in [0.05, 0.3, 0.5, 0.7, 0.9]:
			_ev.set("_lean", 1.5 * k)
			for f in 14: # empurrando: a parede treme e solta pó
				crack.set_lean(k + float(f) * 0.002)
				await _frames(1)
			await _snap("parede-%d" % (1 + int(k * 5.0)))
		_player.global_position = VictoryLayout.door_px(VictoryLayout.SECRET, false) + Vector2(0, 40)
		_ev.set("_lean", 1.49)
		_press(KEY_W, true)
		while not bool(_ev.get("secret")):
			await process_frame
		_press(KEY_W, false)
		for k in 4:
			await _snap("parede-abre-%d" % k)
			await _frames(7)
		await _goto(Vector2(0, -900), 60)
		await _snap("parede-6")
		await _goto(Vector2(30, -1250), 40)
		for k in 3:
			await _snap("eco-%d" % k)
			await _frames(16)
		_still(true)
	if _wants("porta"):
		await _goto(Vector2(-624, -860), 60)
		await _snap("porta-pedra-fechada")
		await _goto(Vector2(656, -860), 60)
		await _snap("porta-lutador-fechada")
		if int((_ev.get("gate_open") as PackedByteArray)[0]) == 0:
			_ev.call("_open_gate", 0)
		for k in 5:
			await _snap("porta-lutador-%d" % k)
			await _frames(11)
		await _frames(40)
		await _snap("porta-lutador-aberta")
		await _goto(Vector2(-624, -860), 60)
		await _snap("porta-pedra-aberta")
	if _wants("salas"):
		if int((_ev.get("gate_open") as PackedByteArray)[0]) == 0:
			_ev.call("_open_gate", 0)
		await _frames(70)
		for r in 2:
			await _goto(VictoryLayout.room_px(r) + Vector2(0, 40), 60)
			await _snap("sala-%d" % r)
		_run.set("state", "playing")
		_player.global_position = VictoryLayout.room_px(1) + Vector2(0, 90)
		_ev.call("_enter", 1)
		await _frames(170)
		_hud(true)
		await _snap("duelo")
		_hud(false)
		for b in get_nodes_in_group("gym_member"):
			b.free()
		_ev.call("_win_door", (_ev.get("doors") as Array)[1])
		_still(true)
		await _goto(VictoryLayout.room_px(1) + Vector2(0, -20), 1)
		for k in 4:
			await _snap("saida-%d" % k)
			await _frames(18)
	if _wants("alto"):
		# Segundo portão: portas e salas do Fogo e da Terra.
		_still(true)
		for row: Array in [["fogo", 2], ["terra", 3]]:
			var foot := VictoryLayout.door_px(int(row[1]), false)
			await _goto(foot + Vector2(16, 100), 60)
			await _snap("porta-%s-fechada" % row[0])
		if int((_ev.get("gate_open") as PackedByteArray)[1]) == 0:
			_ev.call("_open_gate", 1)
		for k in 5:
			await _snap("porta-terra-%d" % k)
			await _frames(11)
		await _frames(40)
		await _snap("porta-terra-aberta")
		((_ev.get("doors") as Array)[2].get("node") as VictoryDoor).set_open(false)
		await _goto(VictoryLayout.door_px(2, false) + Vector2(16, 100), 60)
		((_ev.get("doors") as Array)[2].get("node") as VictoryDoor).set_open(true)
		for k in 5:
			await _snap("porta-fogo-%d" % k)
			await _frames(11)
		await _frames(40)
		await _snap("porta-fogo-aberta")
		for r: int in [2, 3]:
			_still(true)
			_hud(false)
			await _goto(VictoryLayout.room_px(r) + Vector2(0, 40), 60)
			await _snap("sala-%d" % r)
			_run.set("state", "playing")
			_player.global_position = VictoryLayout.room_px(r) + Vector2(0, 90)
			_ev.call("_enter", r)
			await _frames(170)
			_hud(true)
			await _snap("duelo-%d" % r)
			for b in get_nodes_in_group("gym_member"):
				b.free()
			_ev.call("_win_door", (_ev.get("doors") as Array)[r])
		_hud(false)
		_still(true)
	if _wants("pedra"):
		_run.set("state", "playing")
		_still(true)
		await _goto(Vector2(-60, -1960), 50)
		var rocks: VictoryRocks = _ev.get("_rocks")
		(_ev as Node).process_mode = Node.PROCESS_MODE_DISABLED
		rocks.add_circle(Vector2(20, -1990), 58, 0, 0.9, 0.18, 1.0, Color.WHITE)
		rocks.add_circle(Vector2(-190, -1920), 58, 0.2, 0.9, 0.18, 1.0, Color.WHITE)
		for k in 12:
			await _snap("pedra-%02d" % k)
			await _frames(7)
		await _frames(230)
		await _snap("pedra-12")
		(_ev as Node).process_mode = Node.PROCESS_MODE_INHERIT
	if _wants("poeira"):
		_run.set("state", "playing")
		_ev.call("_set_hall", 1)
		(_ev.get("fallen") as PackedByteArray)[0] = 1
		_ev.set("fallen", PackedByteArray([1, 0, 0]))
		_time(390.0)
		_ev.set("_hall_t", 60.0)
		await _goto(Vector2(-60, -2030), 60)
		_hud(true)
		await _snap("poeira-aviso")
		while is_inf(float(_ev.get("dust_y"))):
			await process_frame
		_hud(false)
		_ev.set("dust_y", -1700.0)
		for k in 4:
			await _frames(24)
			await _snap("poeira-%d" % k)
			print("DUST ", k, " dust_y=", _ev.get("dust_y"), " cam=", (_player.get_node("Camera") as Camera2D).get_screen_center_position())
		_player.global_position = Vector2(-60, float(_ev.get("dust_y")) + 60.0)
		await _frames(6)
		await _snap("poeira-dentro")
		_ev.set("dust_y", INF)
		_ev.set("dust_hall", -1)
		(_ev.get("_dust") as VictoryDust).settle()
		_still(true)
		_ev.call("_bury", -62)
		await _goto(Vector2(-60, -2030), 90)
		await _snap("entulho")
	if _wants("soterrado"):
		_ev.set("dust_y", INF)
		_ev.set("dust_hall", -1)
		(_ev.get("_dust") as VictoryDust).settle()
		VictoryLayout.south[0] = 1
		VictoryLayout.north[0] = 1
		await _goto(Vector2(-560, -1740), 40)
		_run.set("state", "playing")
		_ev.call("_climb", 0)
		_still(true)
		await _goto(Vector2(-480, -1800), 90)
		await _snap("soterrado")
	if _wants("soterrado2"):
		VictoryLayout.south[2] = 1
		VictoryLayout.north[2] = 1
		await _goto(Vector2(-560, -4492), 40)
		_run.set("state", "playing")
		_ev.call("_climb", 1)
		_still(true)
		await _goto(Vector2(-480, -4560), 90)
		await _snap("soterrado2")
	if _wants("horda2"):
		_still(false)
		_hud(true)
		_time(300.0)
		_ev.process_mode = Node.PROCESS_MODE_DISABLED # sem portão nem desabamento no meio
		for row: Array in [["fenda", Vector2(0, -2700)], ["volta", Vector2(960, -2760)], ["obsidiana", Vector2(-900, -3230)], ["lago", Vector2(250, -5180)], ["pouso", Vector2(60, -5560)], ["norte", Vector2(-60, -5950)]]:
			if str(row[0]) == "lago":
				_time(520.0)
			_scene.get_node("Horda").call("clear")
			await _goto(row[1] as Vector2, 60)
			_crowd(90)
			print("HORDE ", row[0], " ", _scene.get_node("Horda").get("count"))
			await _frames(80)
			await _snap("horda-" + str(row[0]))
		_ev.process_mode = Node.PROCESS_MODE_INHERIT
		_still(true)
	if _wants("horda"):
		_still(false)
		_hud(true)
		_time(120.0)
		for row: Array in [["chegada", Vector2(0, 40)], ["portas", Vector2(560, -790)], ["bifurcacao", Vector2(-120, -520)]]:
			await _goto(row[1] as Vector2, 30)
			_crowd(90)
			await _frames(80)
			await _snap("horda-" + str(row[0]))
		_still(true)
	if _wants("fundo"):
		_hud(false)
		var cam := _player.get_node("Camera") as Camera2D
		var rest := cam.zoom
		cam.zoom = Vector2(2, 2)
		if int((_ev.get("gate_open") as PackedByteArray)[0]) == 0:
			_ev.call("_open_gate", 0)
		_still(true)
		await _frames(70)
		_player.process_mode = Node.PROCESS_MODE_DISABLED
		for row: Array in [["estatua", Vector2(-152, -204), -44.0], ["estandarte", Vector2(-140, 176), -40.0], ["escora", Vector2(-288, -580), -40.0],
				["ardosia", Vector2(560, -210), -46.0], ["marco", Vector2(118, -30), -34.0], ["verga", Vector2(656, -960), -122.0], ["braseiro", Vector2(122, -430), -30.0], ["barraca", Vector2(-720, 268), -40.0],
				["carroca", Vector2(1150, -2700), -36.0], ["coluna", Vector2(-150, -2806), -46.0], ["obsidiana", Vector2(720, -4960), -46.0], ["derretida", Vector2(-280, -4840), -46.0],
				["poleiro", Vector2(-440, -6060), -46.0]]:
			for k in 3:
				await _goto((row[1] as Vector2) + Vector2(4, [row[2], -24.0, 30.0][k]), 12)
				await _snap("fundo-%s-%d" % [row[0], k])
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		cam.zoom = rest
	quit()


## Os três selos no painel do local e o pino dele na pintura de Kanto: `--only=selos`, sem cena de run.
func _seals() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	await _frames(3)
	var save_node := root.get_node("SaveGame")
	save_node.call("use_memory_defaults")
	save_node.set("sync", FakeSync.new())
	(root.get_node("Journal").get("_toast_layer") as CanvasLayer).visible = false
	var save: Dictionary = save_node.call("data")
	for id: String in ["viridian_forest", "pewter_gym", "mt_moon", "cerulean_gym", "vermilion_gym", "celadon_gym", "viridian_gym"]:
		Regions.record_win(save, id, "normal", 1)
	for k in 3:
		save["key_items"] = [{}, {"seal_hive": {"at": 1}}, {"seal_hive": {"at": 1}, "seal_moon": {"at": 1}, "seal_ghost": {"at": 1}}][k]
		var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
		root.add_child(map)
		map.call("open_region", "kanto")
		await _frames(200)
		await _snap("kanto-%d" % k)
		map.call("select_site", SITE)
		await _frames(20)
		await _snap("kanto-painel-%d" % k)
		map.queue_free()
		await _frames(3)
	for id: String in ["seal_hive", "seal_moon", "seal_ghost", "plant_card", "tide_chart", "gold_teeth"]:
		var icon := UiIcons.key_icon(id).get_image()
		var card := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		card.fill(Color("3a2c28"))
		card.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), Vector2i(2, 2))
		card.resize(160, 160, Image.INTERPOLATE_NEAREST)
		card.save_png("%s/selo-%s.png" % [_out, id])
	quit()


func _wants(group: String) -> bool:
	return _spots.is_empty() and (_only.is_empty() or _only.has(group))


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _goto(at: Vector2, wait: int) -> void:
	_put(at / 32.0)
	_player.set("velocity", Vector2.ZERO)
	(_player.get_node("Camera") as Camera2D).reset_smoothing()
	await _frames(wait)


## Sem horda nem tiro: só o lugar.
func _still(on: bool) -> void:
	_scene.get_node("Horda").process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	(_scene.get_node("Horda") as CanvasItem).visible = not on
	_run.set("state", "still" if on else "playing")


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
