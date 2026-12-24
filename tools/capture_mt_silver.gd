extends SceneTree

## Capturas do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_mt_silver.gd -- --out=/pasta [--only=a,b]
## Subida: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. `--intro`: a entrada. `--moves` (MOVES): o aviso, o
## golpe e a saída de cada um. As pranchas de docs/johto saem de tools/silver_sheet.py.

const SITE := "mt_silver"
## Nome, trecho, lugar do jogador (px, a partir do meio do trecho), quadros até a foto, preparo (palavras soltas: horde, loop, slid,
## drop, gust, lane, slide, open, camp).
const SHOTS: Array[Array] = [
	["mata", 0, Vector2(0, 40), 90, ""],
	["mata-horda", 0, Vector2(-420, 90), 150, "horde"],
	["mata-neve", 0, Vector2(330, -120), 80, "pine drop horde"],
	["mata-rastro", 0, Vector2(0, 40), 196, "loop horde"],
	["mata-placa", 0, Vector2(0, 40), 226, "slid horde"],
	["gruta", 1, Vector2(0, 40), 90, ""],
	["gruta-horda", 1, Vector2(420, 60), 150, "horde"],
	["gruta-queda", 1, Vector2(-300, 40), 92, "drop horde"],
	["gruta-placa", 1, Vector2(0, 40), 222, "slid horde"],
	["encosta", 2, Vector2(0, 40), 90, ""],
	["encosta-horda", 2, Vector2(-500, 0), 150, "horde"],
	["encosta-rajada", 2, Vector2(200, 60), 90, "gust horde"],
	["encosta-aviso", 2, Vector2(200, 60), 100, "lane horde"],
	["encosta-avalanche", 2, Vector2(200, 60), 100, "slide horde"],
	["passagem", 0, Vector2(0, -700), 90, "open"],
	["acampamento", 0, Vector2(0, 0), 60, "camp"],
	["acampamento-2", 1, Vector2(0, 0), 60, "camp"],
	["cume", 3, Vector2(0, 340), 90, ""],
	["cume-borda", 3, Vector2(-620, 60), 90, ""],
	["atras-pinheiro", 0, Vector2.INF, 40, "behind0"],
	["atras-coluna", 1, Vector2.INF, 40, "behind11"],
	["atras-laje", 2, Vector2.INF, 40, "behind19"],
]
## Golpes: nome, integrante, id no kit, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["corpo", 0, "body-slam", Vector2(-190, 60), Vector2(60, 130), [40, 64, 100]],
	["engolir", 0, "gulp", Vector2(-170, 110), Vector2(50, 150), [36, 100, 160]],
	["descanso", 0, "rest", Vector2(-160, 60), Vector2(90, 150), [90, 150, 230]],
	["cancao", 1, "lapras-song", Vector2(-200, 60), Vector2(90, 150), [44, 100, 160]],
	["surfar", 1, "surf", Vector2(-200, 60), Vector2(90, 150), [60, 150, 175]],
	["agulhas", 1, "ice-spires", Vector2(-240, 60), Vector2(60, 130), [44, 70, 100]],
	["cipo", 2, "vine-whip", Vector2(-190, 60), Vector2(90, 150), [36, 64, 106]],
	["sementes", 2, "leech-seed", Vector2(-190, 60), Vector2(90, 150), [36, 60, 150]],
	["sol", 2, "solar-beam", Vector2(-240, 60), Vector2(90, 150), [80, 130, 175]],
	["canhoes", 3, "twin-jets", Vector2(-240, 60), Vector2(90, 130), [44, 80, 160]],
	["casco", 3, "shell-spin", Vector2(-240, 60), Vector2(90, 130), [50, 90, 140]],
	["geiseres", 3, "geysers", Vector2(-240, 60), Vector2(90, 130), [44, 64, 124]],
	["mergulho", 4, "sky-dive", Vector2(-220, 60), Vector2(70, 130), [60, 96, 112]],
	["varredura", 4, "flame-sweep", Vector2(-240, 40), Vector2(60, 130), [40, 80, 120]],
	["roda", 4, "fire-ring", Vector2(-260, 20), Vector2(60, 130), [50, 80, 130]],
	["laco", 5, "thunder-loop", Vector2(-220, 60), Vector2(60, 130), [40, 98, 128]],
	["pegadas", 5, "thunder-steps", Vector2(-220, 60), Vector2(100, 130), [40, 70, 110]],
	["volt", 5, "volt-tackle", Vector2(-260, 60), Vector2(60, 130), [44, 80, 120]],
	["cauda", 5, "iron-tail", Vector2(-220, 60), Vector2(60, 130), [44, 62, 92]],
	["placa", 5, "volt-tackle", Vector2(-60, 90), Vector2(60, 130), [40]],
	["aterrado", 5, "thunder-steps", Vector2(-220, 60), Vector2(60, 130), [68]],
	["tempestade", 5, "summit-storm", Vector2(-120, 60), Vector2(60, 230), [150, 260, 330]],
]

var _out := "user://silver"
var _only: PackedStringArray = []
var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _horde: Node
var _i := 0
var _wait := 0
var _ready_scene := false
var _spots: Array[Array] = []
var _bare := false
var _moves := false
var _intro := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_spots = SHOTS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
		_intro = _intro or a == "--intro"
		_moves = _moves or a == "--moves" or _intro
		if a.begins_with("--at="):
			_spots.clear()
			_bare = true
			for s in a.trim_prefix("--at=").split(";"):
				var v := s.split(",")
				_spots.append(["at_%s_%s" % [v[0], v[1]], -1, Vector2(float(v[0]), float(v[1])), 70, ""])


func _physics_process(_d: float) -> bool:
	_wait += 1
	if _run != null and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	for ui in root.find_children("*", "", true, false) if _wait % 10 == 0 else []:
		if ui.has_method("bind_held") and ui.has_method("cancel") and bool(ui.call("is_open")):
			ui.call("cancel") # quem cai deixa objeto: fica com os que tem
	if not _ready_scene:
		_boot()
		return false
	return _final_tick() if _moves else _climb_tick()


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
	if _wait < 6:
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
	_horde = get_first_node_in_group("horde")
	# Sem a tela de carga, quem sorteia o elenco é a ferramenta.
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	_horde.call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_time(70.0)
	_ready_scene = true
	_wait = 0
	if _bare:
		(_scene.get_node("HUD") as CanvasLayer).visible = false


func _time(t: float) -> void:
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _put(at: Vector2) -> void:
	_player.global_position = at
	get_first_node_in_group("clearing_map").call("warp_to", at)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


func _climb_tick() -> bool:
	while _i < _spots.size() and not _only.is_empty() and not _only.has(str(_spots[_i][0])):
		_i += 1
	if _i >= _spots.size():
		quit(0)
		return true
	var s := _spots[_i]
	var mode := str(s[4])
	var last := int(s[3])
	var at: Vector2 = s[2]
	var st := int(s[1])
	if st < 0:
		st = maxi(0, SilverLayout.stage_at(at))
	elif mode.contains("pine"):
		at = Vector2(1.0e6, 0.0)
		for q in SilverArt.pines():
			if q.length_squared() < at.length_squared():
				at = q
		at += Vector2(160, 70)
	elif mode.begins_with("behind"): # logo ao norte de uma peça, com a silhueta à vista
		for q in SilverArt.all():
			if q.z == int(mode.trim_prefix("behind")) and SilverLayout.stage_at(Vector2(q.x, q.y)) == st and absf(q.x) < 900.0:
				at = Vector2(q.x + 6, q.y - 40)
	else:
		at += Vector2(SilverLayout.STAGES[st].get_center()) * 32.0
		if mode.contains("camp"):
			at = SilverLayout.camp_px(st) + Vector2(0, 60)
	if _wait == 1:
		_prepare(mode, at, st)
	if mode.contains("loop") or mode.contains("slid "): # corre um círculo quase fechado
		var a := PI * 0.5 + (float(_wait) - 60.0) / 140.0 * TAU
		if _wait > 60:
			_player.global_position = at + Vector2.from_angle(minf(a, PI * 0.5 + TAU)) * Vector2(170, 130)
		else:
			_player.global_position = at + Vector2(0, 130)
	elif _wait < last:
		_player.global_position = at
	if mode.contains("drop") and _wait == last - 45:
		_ev.set("_drop_cd", 0.0)
	if mode.contains("gust") and _wait == last - 40:
		_ev.set("_gust_cd", 0.0)
	if mode.contains("lane") and _wait == last - 60 or mode.contains("slide") and _wait == 2:
		_ev.set("stage_t", 90.0)
		_ev.call("begin_avalanche", at + Vector2(40, 0))
		if mode.contains("slide"):
			_ev.set("lane_warn", 0.9)
	if not mode.contains("horde"):
		for i in int(_horde.get("count")):
			(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(3000, 0)
	if _wait >= last:
		_shot(str(s[0]))
		_wait = 0
		_i += 1
		_horde.call("clear")
	return false


func _prepare(mode: String, at: Vector2, st: int) -> void:
	SilverLayout.buried = SilverLayout.NEVER
	_ev.set("camp", 0)
	_ev.call("_clear_danger")
	(_ev.get("field") as Object).call("wipe")
	(_ev.get("field") as Object).set("slab_t", -9.0)
	(_ev.get("field") as Object).set("closed_n", 0 if mode.contains("loop") else 9)
	_ev.remove_from_group("gym_fight")
	_ev.set("_drop_cd", 1.0e9)
	_ev.set("_gust_cd", 1.0e9)
	_ev.set("_aval_cd", 1.0e9)
	_ev.set("_done", true)
	_ev.call("_set_stage", st)
	_put(at)
	if mode.contains("open"):
		_time(263.0)
	else:
		_time(70.0)
	if mode.contains("camp"):
		_ev.set("camp", 1)
	if mode.contains("horde"):
		for k in 130:
			var a := Vector2.from_angle(k * 2.4) * (90.0 + k * 4.0)
			if SilverLayout.inside(at + a) and not Obstacles.blocks(at + a, 16.0):
				_horde.call("spawn", k % 24, at + a)


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 899.0:
			_ev.call("_set_stage", 3) # já no cume, como na partida
			_put(Vector2(0, -7000))
			_time(899.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		if _intro:
			var ui := gym.call("intro") as Node
			if _wait in [40, 90, 150, 185, 230, 262, 330, 400, 432]:
				_shot("entrada-%d" % _wait)
			if _wait > 440 and ui == null:
				quit(0)
		elif _wait == 60:
			(gym.call("intro") as Node).call("skip")
		return false
	if _intro:
		quit(0)
		return true
	var body := gym.get("body") as Node2D if is_instance_valid(gym.get("body")) else null
	if str(gym.get("phase")) != "fight" or body == null:
		_wait = 0
		return false
	var c: Vector2 = (gym.get("arena") as Node2D).get("center")
	var mech: Node = (gym.get("arena") as Node).get("mechanic")
	var brain: Node = gym.get("brain")
	var weapons := _player.get_node_or_null("Combat")
	if weapons != null:
		weapons.process_mode = Node.PROCESS_MODE_DISABLED
	while _i < MOVES.size() and not _only.is_empty() and not _only.has(str(MOVES[_i][0])):
		_i += 1
	if _i >= MOVES.size():
		quit(0)
		return true
	var m := MOVES[_i]
	if int(gym.get("index")) < int(m[1]): # o próximo da equipe
		body.set("hp", 1.0)
		body.call("hurt", 1.0e9, "captura")
		_wait = 0
		return false
	for n in get_nodes_in_group("pickup"): # o que cai do Pokémon vencido abre o cartão de troca por cima da foto
		if n.has_method("clear"):
			n.call("clear")
		else:
			n.queue_free()
	var f := _wait - 110
	if f < 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		(mech.get("field") as Object).set("closed_n", 9)
	# Anda devagar em arco, para haver pegadas.
	var home := c + (m[4] as Vector2)
	_player.global_position = home + Vector2(sin(f * 0.021) * 90.0, cos(f * 0.021) * 46.0 - 46.0)
	_player.set("velocity", Vector2.ZERO)
	if f == -20 and _i == 0:
		_shot("arena")
	if f == 0:
		var kit := Gyms.legend_of(SITE).team[int(m[1])].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
	var at: Array = m[5]
	var n := at.find(f)
	if str(m[0]) in ["placa", "aterrado"] and f == at[0] - (24 if str(m[0]) == "placa" else 40):
		var fld: Object = mech.get("field")
		if str(m[0]) == "placa":
			var ring := PackedVector2Array()
			for k in 24:
				ring.append(body.global_position + Vector2.from_angle(TAU * k / 24.0) * Vector2(120, 96))
			fld.set("slab", ring)
			fld.set("slab_t", 0.12)
			mech.set("firm", 0.0)
		else:
			(fld.get("snow") as Object).call("open_disc", _player.global_position + Vector2(-40, 0), 100.0, 9.0)
	if n >= 0:
		_shot("golpe-%s-%d" % [m[0], n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
			brain.call("halt")
			mech.call("clear_attack")
	return false
