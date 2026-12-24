extends SceneTree

## Capturas e medição do recinto e dos golpes dos cinco raros da Zona Safari (plano 2026-12-22-kanto-mapas-secretos, S2v).
## Precisa de janela. Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_safari_boss.gd
##   -- --out=/pasta --dex=128 [--moves [--only=investida,pisao] | --arena | --card | --bench | --tweaks]
## `--moves`: cada golpe do kit em quadros seguidos, sem HUD (a prancha sai de tools/safari_boss_sheet.py); `--arena`: o recinto,
## a borda, a rocha nos três estados e a profundidade; `--card`: a apresentação; `--tweaks`: contorno do jogador e mata.
## `--bench`: ms por quadro em repouso e em cada golpe, em série, duas vezes, com
## `__GL_SYNC_TO_VBLANK=0 vblank_mode=0 ... --disable-vsync --fixed-fps 60`.

const SITE := "safari_zone"
## Nome, golpe do kit, chefe e jogador (do centro da arena), quadros depois do lançamento.
const MOVES := {
	128: [
		["investida", "tauros-charge", Vector2(-250, 0), Vector2(60, 40), [10, 38, 50, 66, 84, 104]],
		["pisao", "tauros-stomp", Vector2(-40, -20), Vector2(150, 70), [12, 40, 50, 56, 68, 84]],
		["terremoto", "tauros-quake", Vector2(-170, -60), Vector2(40, 50), [14, 44, 58, 80, 120, 162]],
		["estouro", "tauros-stampede", Vector2(-160, -60), Vector2(30, 40), [16, 40, 48, 84, 124, 176]],
	],
	115: [
		["soco-cometa", "kanga-punches", Vector2(-190, -50), Vector2(30, 40), [14, 32, 38, 58, 82, 130]],
		["investida-dupla", "kanga-charge", Vector2(-250, 0), Vector2(60, 40), [10, 38, 50, 66, 84, 104]],
		["pancada", "kanga-slam", Vector2(-200, -40), Vector2(40, 40), [12, 36, 48, 54, 62, 82]],
		["furia-materna", "kanga-fury", Vector2(-190, -50), Vector2(30, 40), [16, 44, 52, 74, 110, 158]],
	],
	113: [
		["bomba-ovo", "chansey-eggs", Vector2(-190, -60), Vector2(30, 40), [14, 40, 50, 58, 72, 92]],
		["investida", "chansey-bash", Vector2(-250, 0), Vector2(60, 40), [10, 38, 50, 66, 84, 104]],
		["ovo-macio", "chansey-heal", Vector2(-60, -10), Vector2(150, 60), [14, 44, 90, 146, 160, 172]],
		["ovos-rolantes", "chansey-roll", Vector2(-80, -20), Vector2(150, 70), [16, 40, 56, 84, 120, 170]],
	],
	123: [
		["corte-duplo", "scyther-slash", Vector2(-220, -40), Vector2(20, 30), [10, 34, 40, 44, 54, 70]],
		["ataque-rapido", "scyther-dash", Vector2(-260, 0), Vector2(60, 40), [10, 32, 44, 58, 78, 100]],
		["corte-de-ar", "scyther-wing", Vector2(-240, -30), Vector2(90, 40), [12, 34, 48, 62, 84, 108]],
		["danca", "scyther-dance", Vector2(-60, -10), Vector2(170, 90), [16, 44, 58, 96, 150, 208]],
	],
	127: [
		["guilhotina", "pinsir-vise", Vector2(-130, -20), Vector2(40, 30), [12, 34, 42, 46, 56, 76]],
		["investida", "pinsir-charge", Vector2(-250, 0), Vector2(60, 40), [10, 38, 50, 66, 84, 104]],
		["aperto", "pinsir-bind", Vector2(-40, 0), Vector2(150, 60), [16, 46, 60, 100, 160, 204]],
		["arremesso", "pinsir-throw", Vector2(-190, -50), Vector2(30, 40), [14, 40, 48, 72, 112, 160]],
	],
}
var _out := "/tmp"
var _dex := 128
var _mode := "moves"
var _only := ""
var _scene: Node
var _run: Node
var _player: Node2D
var _battle: Node
var _ms := PackedFloat32Array()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--dex="):
			_dex = int(a.trim_prefix("--dex="))
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		elif a in ["--moves", "--arena", "--card", "--bench", "--tweaks"]:
			_mode = a.trim_prefix("--")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")
	_go.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


func _wants(part: String) -> bool:
	return _only == "" or part in _only.split(",")


func _hud(on: bool) -> void:
	for n in _scene.find_children("*", "CanvasLayer", true, false):
		if n.name in [&"HUD", &"Hud"]:
			(n as CanvasLayer).visible = on


func _go() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(SITE))
	cfg.set("dex", 4)
	root.get_node("SaveGame").call("use_memory_defaults")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(6)
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	root.get_node("Journal").set("_toast_held", true)
	var bag := RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), SiteTheme.current())
	_scene.get_node("Horda").call("set_cast", bag)
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	_run.get_node("Event").set("_spawn_t", 1.0e9)
	_run.get_node("Elite").process_mode = Node.PROCESS_MODE_DISABLED
	for m in [240, 360, 480]:
		(_run.get("_mark_done") as Dictionary)[m] = true
	if _mode == "tweaks":
		await _tweaks(bag)
		quit(0)
		return
	Gyms.pick_legend(SITE, _dex)
	_run.set("time", 599.5)
	_run.set("_mark_cursor", 599.5)
	while _run.get_node_or_null("Gym") == null:
		await process_frame
	_battle = _run.get_node("Gym")
	if _mode == "card":
		while _battle.call("intro") == null:
			await process_frame
		for k in 6:
			await _frames([12, 20, 40, 50, 50, 40][k])
			await _snap("cartao-%d-%d" % [_dex, k])
		quit(0)
		return
	await _frames(200)
	_battle.call("intro").call("skip")
	while str(_battle.get("phase")) != "fight":
		await process_frame
	_battle.get("brain").set("_rest", 1.0e9)
	if _player.get_node_or_null("Combat") != null:
		_player.get_node("Combat").process_mode = Node.PROCESS_MODE_DISABLED
	if _mode != "bench":
		(_player.get_node("MoveCaster").get("generic_cd") as Dictionary)["ember"] = 1.0e9 # o jogador não atira nas fotos
	if _mode == "moves":
		await _moves()
	elif _mode == "arena":
		await _arena_shots()
	else:
		await _bench()
	quit(0)


func _kit(id: String) -> void:
	var gm: Node = _battle.get("brain")
	(gm.get("hazards") as LegendHazards).clear()
	var kit := Gyms.legend_of(SITE).team[0].kit
	for k in kit.size():
		if kit[k].id == id:
			gm.call("_kit_start", k)


func _calm() -> void:
	var gm: Node = _battle.get("brain")
	(gm.get("hazards") as LegendHazards).clear()
	gm.set("op", 0)
	gm.set("knocked", false)
	gm.set("_cur", -1)
	gm.set("_busy_t", 0.0)
	gm.set("_dash_phase", 0)
	gm.set("_rest", 1.0e9)
	var body := _battle.get("body") as Node2D
	body.visible = true
	body.set("hold_t", 0.0)


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


func _moves() -> void:
	_hud(false)
	var c := _center()
	var body := _battle.get("body") as Node2D
	for m: Array in MOVES[_dex]:
		if not _wants(str(m[0])):
			continue
		_calm()
		for i in 50:
			body.global_position = c + (m[2] as Vector2)
			_player.global_position = c + (m[3] as Vector2)
			(_battle.get("brain") as Node).set("_rest", 1.0e9)
			await process_frame
		_kit(str(m[1]))
		var at: Array = m[4]
		for f in int(at[-1]) + 1:
			_player.global_position = c + (m[3] as Vector2)
			await process_frame
			if at.has(f):
				await _snap("%d-%s-%d" % [_dex, m[0], at.find(f)])
		await _frames(30)


## Recinto: passeio, rocha nos três estados e profundidade.
func _arena_shots() -> void:
	_hud(false)
	var c := _center()
	var body := _battle.get("body") as Node2D
	var mech: Node = (_battle.get("arena") as Node).get("mechanic")
	var cam := _player.get_node("Camera") as Camera2D
	var rest := cam.zoom
	var at: PackedVector2Array = mech.get("rock_at")
	for row: Array in [["inteira", Vector2(0, 0), 0.47], ["centro", Vector2(0, 40), 1.0], ["norte", Vector2(0, -470), 1.0], ["sul", Vector2(0, 560), 1.0], ["leste", Vector2(560, 60), 1.0], ["oeste", Vector2(-560, 60), 1.0], ["nordeste", Vector2(400, -400), 1.0]]:
		cam.zoom = rest * float(row[2])
		for i in 40:
			_calm()
			body.global_position = c + Vector2(0, -192)
			_player.global_position = c + (row[1] as Vector2)
			await process_frame
		await _snap("recinto-" + str(row[0]))
	# Rochas 0 a 3: livre, batida agora e descansando (os três estados ao mesmo tempo).
	cam.zoom = rest * 1.6
	var rock := at[1]
	for row: Array in [["livre", 0.0, 20], ["batida", 16.0, 6], ["po", 16.0, 26], ["descansa", 9.0, 30], ["volta", 1.2, 30]]:
		for i in 40:
			_calm()
			body.global_position = c + Vector2(0, -192)
			_player.global_position = rock + Vector2(-90, 50)
			(mech.get("rock_rest") as PackedFloat32Array)
			var r: PackedFloat32Array = mech.get("rock_rest")
			r[1] = 0.0
			mech.set("rock_rest", r)
			await process_frame
		var r2: PackedFloat32Array = mech.get("rock_rest")
		r2[1] = float(row[1])
		mech.set("rock_rest", r2)
		await _frames(int(row[2]))
		await _snap("rocha-" + str(row[0]))
	for k in 3:
		for i in 40:
			_calm()
			_player.global_position = rock + [Vector2(-10, -46), Vector2(-60, 0), Vector2(-10, 60)][k]
			await process_frame
		await _snap("fundo-%d" % k)
	cam.zoom = rest


## Repouso e os quatro golpes: 60 quadros aquecendo e 300 medidos em cada caso, repetindo o golpe.
func _bench() -> void:
	const WARM := 60
	const N := 300
	var c := _center()
	var body := _battle.get("body") as Node2D
	var cases: Array[String] = ["repouso"]
	for m: Array in MOVES[_dex]:
		cases.append(str(m[1]))
	var total := 0.0
	for id in cases:
		_ms.clear()
		var last := 0
		_calm()
		for f in WARM + N:
			body.global_position = c + Vector2(-190, -40)
			_player.global_position = c + Vector2(30, 40)
			if id != "repouso" and f % 90 == 0:
				_calm()
				_kit(id)
			await process_frame
			var now := Time.get_ticks_usec()
			if f > WARM:
				_ms.append(float(now - last) / 1000.0)
			last = now
		var sum := 0.0
		for v in _ms:
			sum += v
		_ms.sort()
		total += sum / _ms.size()
		print("SAFARI_BENCH %d %s avg=%.2f p95=%.2f nodes=%d draws=%d" % [_dex, id, sum / _ms.size(), _ms[int(_ms.size() * 0.95)],
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	print("SAFARI_BENCH %d MEDIA avg=%.2f" % [_dex, total / cases.size()])


## Contorno do jogador (atrás da árvore, livre, na horda) e a horda na Mata alta.
func _tweaks(bag: RunCast) -> void:
	_hud(false)
	var area: Vector2 = _run.get_node("Event").call("area_center")
	var horde := _scene.get_node("Horda")
	var cam := _player.get_node("Camera") as Camera2D
	_run.set("time", 60.0)
	_run.set("_mark_cursor", 60.0)
	_run.set("state", "still")
	(_player.get_node("MoveCaster").get("generic_cd") as Dictionary)["ember"] = 1.0e9
	if _only == "grande":
		_player.call("evolve_species", 6, 1.2)
		var book: Dictionary = _run.call("_sheet_book", 6)
		_player.get_node("Sprite").call("use_line", 6, book)
	_player.global_position = area + Vector2(-20, 60)
	await _frames(60)
	await _snap("jogador-arvore")
	_player.global_position = area + Vector2(130, 10)
	await _frames(60)
	await _snap("jogador-livre")
	for i in 26:
		var at := _player.global_position + Vector2.from_angle(i * 2.399) * (22.0 + (i * 37) % 120) * Vector2(1.0, 0.7)
		horde.call("spawn", bag.pick(120.0, root.get_node("Rng").get("spawn")), at)
	await _frames(20)
	await _snap("jogador-coberto")
	await _frames(200)
	await _snap("jogador-coberto-2")
	_player.global_position = Vector2(-1080, 760)
	cam.reset_smoothing()
	await _frames(240)
	for i in 110:
		var at := _player.global_position + Vector2.from_angle(i * 2.399) * (190.0 + (i * 37) % 420) * Vector2(1.0, 0.62)
		if not _run.get_node("Event").call("solid", at):
			horde.call("spawn", bag.pick(120.0, root.get_node("Rng").get("spawn")), at)
	await _frames(100)
	await _snap("mata")
