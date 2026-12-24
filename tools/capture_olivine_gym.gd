extends SceneTree

## Capturas do Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_olivine_gym.gd -- --out=/pasta [--only=a,b]
## Salão: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves` (MOVES), com o aviso, o golpe e a
## saída de cada um. As pranchas de docs/johto saem de tools/olivine_sheet.py.

const SITE := "olivine_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo (palavras soltas: horde, steel, chain, sick, dark, ship, cure, push).
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 120), 150, ""],
	["aviso", Vector2(150, 130), 60, "warn"],
	["previa", Vector2(-350, -448), 40, "chain"],
	["empurra", Vector2(494, -20), 12, "push"],
	["corrente", Vector2(200, -330), 150, "chain horde"],
	["horda", Vector2(330, 90), 150, "horde chain"],
	["aco", Vector2(210, 240), 70, "steel"],
	["guarda", Vector2(210, 240), 126, "steel open"],
	["barco", Vector2(0, -780), 220, "ship"],
	["guiado", Vector2(0, -780), 250, "ship chain"],
	["apagao", Vector2(620, -150), 130, "horde chain sick"],
	["remedio", Vector2(60, 330), 120, "horde chain cure"],
	["bandeiras", Vector2(0, -740), 60, ""],
	["oficina", Vector2(-470, -720), 60, ""],
	["maquinas", Vector2(470, -720), 60, ""],
	["quarto", Vector2(-1080, -700), 60, ""],
	["cartas", Vector2(1080, -700), 60, ""],
	["rouparia", Vector2(-1130, 40), 60, ""],
	["ninho", Vector2(1130, 40), 60, ""],
	["barcos", Vector2(-1080, 700), 60, ""],
	["escada", Vector2(-60, 760), 60, ""],
	["caldeira", Vector2(1080, 700), 60, ""],
	["espelho-atras", Vector2(448, -40), 40, ""],
	["espelho-frente", Vector2(448, 44), 40, ""],
	["lanterna-atras", Vector2(-30, -58), 40, ""],
]
## Golpes: nome, integrante, id no kit, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["polido", 0, "", Vector2(170, 170), Vector2(20, 60), [40]],
	["ima", 0, "magnet-bomb", Vector2(-190, -170), Vector2(60, 180), [40, 62, 100]],
	["triangulo", 0, "tri-arc", Vector2(-200, -160), Vector2(60, 180), [44, 80, 120]],
	["bola", 0, "electro-ball", Vector2(-190, -40), Vector2(150, 190), [30, 76, 120]],
	["rasante", 1, "steel-wing", Vector2(-240, 170), Vector2(140, 200), [32, 66, 104]],
	["chuva", 1, "feather-rain", Vector2(-190, -150), Vector2(30, 200), [36, 60, 78]],
	["penas", 1, "feather-return", Vector2(-210, 150), Vector2(130, 170), [34, 70, 126]],
	["espinhos", 2, "spikes", Vector2(-190, 140), Vector2(90, 190), [40, 78, 110]],
	["giro", 2, "rapid-spin", Vector2(-230, 150), Vector2(140, 200), [30, 62, 100]],
	["casca", 2, "shell-plates", Vector2(-30, 200), Vector2(120, 130), [44, 82, 122]],
	["cauda", 3, "iron-tail", Vector2(-200, 160), Vector2(130, 200), [36, 54, 90]],
	["escavar", 3, "dig", Vector2(-200, 160), Vector2(110, 180), [60, 104, 132]],
	["abraco", 3, "iron-bind", Vector2(-240, -160), Vector2(30, 190), [40, 100, 150]],
	["enrolar", 3, "coil-lens", Vector2(-160, 160), Vector2(240, 60), [50, 150, 330]],
	["derrete", 3, "coil-lens", Vector2(-160, 160), Vector2(-230, 60), [112, 170, 230]],
	["calor", 3, "", Vector2(272, 90), Vector2(130, 20), [60, 130, 230]],
]

var _out := "user://olivine"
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


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_spots = SHOTS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
		_moves = _moves or a == "--moves"
		if a.begins_with("--at="):
			_spots.clear()
			_bare = true
			for s in a.trim_prefix("--at=").split(";"):
				var v := s.split(",")
				_spots.append(["at_%s_%s" % [v[0], v[1]], Vector2(float(v[0]), float(v[1])), 60, ""])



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
	return _final_tick() if _moves else _hall_tick()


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
	_ev.set("_next_ship", 1.0e9)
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


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _keys_up() -> void:
	for k: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_key(k, false)


func _hall_tick() -> bool:
	while _i < _spots.size() and not _only.is_empty() and not _only.has(str(_spots[_i][0])):
		_i += 1
	if _i >= _spots.size():
		quit(0)
		return true
	var s := _spots[_i]
	var mode := str(s[3])
	var at: Vector2 = s[1]
	var last := int(s[2])
	if _wait == 1:
		_put(at)
		_prepare(mode, at)
	if mode == "push":
		if _wait == 3:
			_key(KEY_A, true)
	elif _wait < last:
		_player.global_position = at
	for i in int(_horde.get("count")) if _bare or mode in ["", "warn", "push", "ship"] else 0:
		(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(3000, 0)
	if mode == "steel open" and _wait == 80: # o facho já passou: guarda aberta
		_ev.get("lamp").set("bearing", 2)
		_ev.call("retrace")
	if _wait >= last:
		_shot(str(s[0]))
		_keys_up()
		_wait = 0
		_i += 1
		_horde.call("clear")
	return false


func _prepare(mode: String, at: Vector2) -> void:
	var lamp: Object = _ev.get("lamp")
	lamp.set("hold", false)
	lamp.call("rest")
	lamp.set("bearing", 1)
	_ev.set("dark", 0.0)
	_ev.set("bright", 0.0)
	_ev.set("ship", 0)
	_ev.set("port", -1)
	_ev.set("_next_ship", 1.0e9)
	var light: Object = _ev.get("light")
	(light.get("dir") as PackedInt32Array).clear()
	light.set("dir", PackedInt32Array(OlivineLayout.FACING))
	if mode.contains("chain"): # nordeste -> norte -> noroeste -> oeste
		lamp.set("bearing", 7)
		var d: PackedInt32Array = light.get("dir")
		d[7] = 4
		d[6] = 6 if mode.contains("ship") else 4
		d[5] = 2
		light.set("dir", d)
	if mode == "warn":
		lamp.set("dwell", 2.0)
	if mode.contains("steel"):
		var sid := int(_horde.call("species_index", 81))
		for k in 16:
			var p := Vector2(150, 150) + Vector2(k * 11 - 40, k * 11 - 40) + Vector2.from_angle(k * 2.4) * 16.0
			if not Obstacles.blocks(p, 14.0):
				_horde.call("spawn", maxi(sid, 0), p)
	if mode.contains("horde"):
		for k in 110:
			var a := Vector2.from_angle(k * 2.4) * (110.0 + k * 4.2)
			if OlivineLayout.inside(at + a) and not Obstacles.blocks(at + a, 16.0):
				_horde.call("spawn", k % 24, at + a) # os dois primeiros tramos
	_ev.call("retrace")
	if mode.contains("ship"):
		_ev.set("_ships", 0)
		_ev.set("medicine", false)
		_ev.call("call_ship", 0)
		_ev.set("ship_k", 0.0)
		(_ev.get("_c")["ship"] as Dictionary)["hold_s"] = 6.0 if mode.contains("chain") else 1.5
	if mode.contains("sick"):
		_ev.set("turned", true)
		_ev.call("blackout")
	if mode.contains("cure"):
		_ev.set("turned", true)
		_ev.call("cure")


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 479.0:
			_time(479.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		if _wait == 90:
			_shot("cartao")
			(gym.call("intro") as Node).call("skip")
		return false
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
	var f := _wait - 160
	var light: Object = mech.get("light")
	if f < 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		mech.set("heat", 0.0)
		mech.set("heat_rest", 0.0 if str(m[2]) == "" else 99.0)
		if f == -1:
			light.set("dir", PackedInt32Array([6, 0, 2, 4]))
			mech.get("lamp").set("bearing", 1)
			mech.get("lamp").call("rest")
			mech.call("retrace")
	_player.global_position = c + (m[4] as Vector2)
	_player.set("velocity", Vector2.ZERO)
	if f == -30 and _i == 0:
		_shot("arena")
	if str(m[2]) == "":
		body.global_position = c + (m[3] as Vector2)
	elif f == 0:
		var kit := Gyms.legend_of(SITE).team[int(m[1])].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
	if str(m[0]) == "derrete" and f in [90, 110, 130]:
		var i: int = {90: 0, 110: 1, 130: 2}[f]
		var d: PackedInt32Array = light.get("dir")
		d[i] = int(mech.call("to_core", i))
		light.set("dir", d)
		mech.call("retrace")
	var at: Array = m[5]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s-%d" % [m[0], n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
			brain.call("halt")
			mech.call("clear_attack")
			(mech.get("thorn") as PackedVector2Array).clear()
			mech.set("thorn", PackedVector2Array())
			mech.set("thorn_t", PackedFloat32Array())
	return false
