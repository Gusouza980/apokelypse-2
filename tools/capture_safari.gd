extends SceneTree

## Capturas da Zona Safari (plano 2026-12-22-kanto-mapas-secretos, S2). Precisa de janela.
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_safari.gd -- --out=/pasta [--dex=128]
## `--recorte`: o trecho da S2v em peças para a prancha (tools/safari_sheet.py): lugar sem HUD, horda com HUD, estados do raro,
## manada e profundidade; `--only=lugar,horda,caca,manada,profundidade` escolhe.
## `--mapa`: o mapa inteiro (S2v, segunda parte): `--only=areas,longe,hordas,cercas,isca,jogador`; `--wide` recua a câmera;
## `--spot=X,Y` (px de mundo) tira só esse lugar.
## Momentos: chegada, capim mexendo, raro com isca, aviso da manada, manada na horda e a luta com o raro `--dex`.

const SITE := "safari_zone"
var _out := "user://"
var _dex := 128
var _scene: Node
var _run: Node
var _player: Node2D
var _hunt: Node
var _rare: Node2D
var _step := 0
var _wait := 0
var _recorte := false
var _only := ""
var _mapa := false
var _wide := false
var _spots := PackedVector2Array()
var _bag: RunCast
var _hidden: Array[CanvasLayer] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a == "--recorte":
			_recorte = true
		if a == "--mapa":
			_mapa = true
		if a == "--wide":
			_wide = true
		if a.begins_with("--spot="):
			for q in a.trim_prefix("--spot=").split(";"):
				_spots.append(Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))))
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		if a.begins_with("--dex="):
			_dex = int(a.trim_prefix("--dex="))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


func _at(t: float) -> void:
	for m in [240, 360, 480]:
		(_run.get("_mark_done") as Dictionary)[m] = true
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _go() -> void:
	_step += 1
	_wait = 0


func _process(_delta: float) -> bool:
	_wait += 1
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("threat", Regions.threat_of(SITE))
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_go()
		1:
			if _wait < 5:
				return false
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_bag = RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), SiteTheme.current())
			_scene.get_node("Horda").call("set_cast", _bag)
			_run.set("state", "playing")
			_run.set("xp_next", 1000000000)
			_hunt = _run.get_node("Event")
			_hunt.set("_spawn_t", 1.0e9)
			_at(100.0)
			if _mapa:
				_step = 100
				_map_shots()
				return false
			if _recorte:
				_step = 100
				_shots()
				return false
			_go()
		2:
			if _wait == 90:
				_shot("chegada")
				_player.global_position = _hunt.call("area_center")
			if _wait == 420:
				_rare = _hunt.call("spawn_rare", _player.global_position, 115)
			if _wait == 480:
				_shot("capim")
			if _wait == 560:
				_hunt.call("throw_bait")
			if _wait == 680:
				_shot("isca")
				_hunt.call("begin_herd")
			if _wait == 800:
				_shot("manada-aviso")
			if _wait == 990:
				_shot("manada")
				Gyms.pick_legend(SITE, _dex)
				_at(599.8)
				_go()
		3:
			var battle := _run.get_node_or_null("Gym")
			if battle == null or str(battle.get("phase")) != "fight":
				if _wait == 150:
					_shot("cartao")
				return false
			_go()
		4:
			if _wait in [60, 150, 240, 330]:
				_shot("luta-%d" % _wait)
			return _wait > 330
	return false


# ---------------------------------------------------------------- recorte (S2v)

func _wants(part: String) -> bool:
	return _only == "" or part in _only.split(",")


## Esconde as camadas que estavam à vista e devolve só essas.
func _hud(on: bool) -> void:
	if on:
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()
		return
	for n in _scene.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible:
			_hidden.append(n as CanvasLayer)
			(n as CanvasLayer).visible = false


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Leva o jogador e espera a câmera e o cenário assentarem.
func _goto(at: Vector2, frames := 40) -> void:
	_player.global_position = at
	(_player.get_node("Camera") as Camera2D).reset_smoothing()
	await _frames(frames)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	_shot(name)


## Sem horda nem tiro: só o lugar.
func _still(on: bool) -> void:
	_scene.get_node("Horda").process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	(_scene.get_node("Horda") as CanvasItem).visible = not on
	_run.set("state", "still" if on else "playing")


func _shots() -> void:
	var area: Vector2 = _hunt.call("area_center")
	var cam := _player.get_node("Camera") as Camera2D
	var rest := cam.zoom
	root.get_node("Journal").set("_toast_held", true) # sem aviso de conquista por cima
	_hud(false)
	_still(true)
	if _wants("lugar"):
		for row: Array in [["trecho", Vector2(-20, 24)], ["torre", Vector2(-300, 40)], ["porteira", Vector2(-60, -150)], ["bebedouro", Vector2(600, 90)], ["sul", Vector2(300, 330)], ["barranco", Vector2(280, -330)]]:
			await _goto(area + (row[1] as Vector2))
			await _snap("lugar-" + str(row[0]))
		await _goto(_lake(), 90)
		await _snap("lugar-lago")
	if _wants("profundidade"):
		cam.zoom = Vector2(2, 2)
		_player.process_mode = Node.PROCESS_MODE_DISABLED
		var fence := area + Vector2(36 + 24, 264)
		var tower := area + Vector2(-226, -66)
		var tree := _tree_near(area)
		for row: Array in [["cerca", fence, -40.0, -20.0, 30.0], ["torre", tower + Vector2(-10, 0), -50.0, -28.0, 26.0], ["acacia", tree, -52.0, -26.0, 26.0]]:
			for k in 3:
				await _goto((row[1] as Vector2) + Vector2(0, row[2 + k]), 12)
				await _snap("fundo-%s-%d" % [row[0], k])
		await _goto(area + Vector2(170, -20), 12)
		await _snap("fundo-capim-0")
		await _goto(area + Vector2(170, 44), 12)
		await _snap("fundo-capim-1")
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		cam.zoom = rest
	if _wants("caca"):
		_run.set("state", "playing")
		var spot := area + Vector2(150, 10)
		await _goto(spot + Vector2(-300, 0))
		await _snap("caca-parado")
		_rare = _hunt.call("spawn_rare", spot, 128)
		_rare.global_position = spot
		for f in [24, 42, 78]:
			while (_rare.get("mode_t") as float) > 2.0 - f / 60.0:
				await process_frame
			await _snap("caca-mexendo-%d" % f)
		while int(_rare.get("mode")) == 0:
			await process_frame
		await _frames(30)
		_rare.global_position = area + Vector2(-20, -20)
		await _goto(_rare.global_position + Vector2(-230, 20), 20)
		await _snap("caca-pastando")
		await _goto(_rare.global_position + Vector2(-90, 20), 20)
		await _snap("caca-apressado")
		_hunt.call("throw_bait")
		await _frames(60)
		await _snap("caca-comendo")
		_rare.call("daze", 3.0, 0.0)
		await _frames(30)
		await _snap("caca-atordoado")
		_rare.call("flee")
		await _frames(24)
		await _snap("caca-fugindo")
	if _wants("horda"):
		_still(false)
		_hud(true)
		_at(60.0)
		_run.get_node("Elite").process_mode = Node.PROCESS_MODE_DISABLED
		await _goto(area + Vector2(-20, 24), 420) # a faixa e o aviso de conquista saem
		_crowd(90)
		await _frames(110)
		await _snap("horda")
	if _wants("manada"):
		_still(false)
		_hud(true)
		await _goto(area + Vector2(-20, 24), 60)
		_run.get_node("Elite").process_mode = Node.PROCESS_MODE_DISABLED
		_hunt.call("begin_herd")
		await _frames(70)
		await _snap("manada-aviso")
		await _frames(85)
		await _snap("manada-travada")
		await _frames(90)
		for k in 8:
			await _frames(16)
			await _snap("manada-passa-%d" % k)
	quit(0)


# ---------------------------------------------------------------- mapa inteiro (S2v)

## Lugares da prancha, em px de mundo: as três áreas, os trechos entre elas e marcos distantes.
const PLACES: Array[Array] = [
	["savana", Vector2(1212, 360)], ["lago", Vector2(272, -496)], ["lago-pier", Vector2(120, -640)], ["mata", Vector2(-944, 720)], ["mata-oeste", Vector2(-1230, 760)],
	["entre-savana-lago", Vector2(780, -160)], ["entre-lago-mata", Vector2(-420, 150)], ["chegada", Vector2(0, 0)], ["entre-savana-mata", Vector2(330, 760)],
]


func _map_shots() -> void:
	var cam := _player.get_node("Camera") as Camera2D
	root.get_node("Journal").set("_toast_held", true)
	_run.get_node("Elite").process_mode = Node.PROCESS_MODE_DISABLED
	_hud(false)
	_still(true)
	if _wide:
		cam.zoom = Vector2(0.34, 0.34)
		(root.get_tree().get_first_node_in_group("clearing_map") as Node).process_mode = Node.PROCESS_MODE_INHERIT
	for i in _spots.size():
		await _goto(_spots[i], 60)
		await _snap("spot-%d" % i)
	if _wants("areas"):
		for row: Array in PLACES:
			await _goto(row[1] as Vector2, 60)
			await _snap("mapa-" + str(row[0]))
	if _wants("longe"):
		for row: Array in _landmarks():
			await _goto(row[1] as Vector2, 60)
			await _snap("longe-" + str(row[0]))
	if _wants("isca"):
		_run.set("state", "playing")
		var at: Vector2 = _hunt.call("area_center") + Vector2(-20, -20)
		for dex: int in [128, 115]:
			_rare = _hunt.call("spawn_rare", at, dex)
			_rare.global_position = at
			await _goto(at + Vector2(-170, 20), 130)
			_rare.global_position = at
			_hunt.set("bait_cd", 0.0)
			_hunt.call("throw_bait")
			for k in 3:
				await _frames([50, 130, 100][k])
				await _snap("isca-%d-%d" % [dex, k])
			_hunt.set("rock_cd", 0.0)
			_hunt.call("throw_rock")
			await _frames(30)
			await _snap("isca-%d-pedra" % dex)
			_rare.call("flee")
			await _frames(90)
	if _wants("cercas"):
		var c: Vector2 = _hunt.call("area_center") + Vector2(150, 200)
		_still(true)
		await _goto(c, 60)
		await _snap("cerca-antes")
		_run.set("state", "playing")
		var herd: Node2D = _hunt.call("begin_herd")
		herd.set("from", c + Vector2(-500, -748))
		await _frames(120)
		await _snap("cerca-aviso")
		while not bool(herd.get("running")):
			await process_frame
		await _frames(96)
		for k in 9:
			await _frames(9)
			await _snap("cerca-durante-%d" % k)
		await _frames(150)
		await _snap("cerca-depois")
		await _goto(c + Vector2(-60, 40), 30)
		await _snap("cerca-depois-perto")
	if _wants("hordas"):
		_still(false)
		_hud(true)
		for row: Array in [["lago", Vector2(300, -460), 210.0], ["mata", Vector2(-1080, 760), 410.0]]:
			_at(row[2])
			await _goto(row[1] as Vector2, 420)
			_crowd(110)
			await _frames(100)
			await _snap("horda-" + str(row[0]))
	quit(0)


## Um exemplo de cada marco sorteado (SafariLayout.SETS), procurado em volta das áreas.
func _landmarks() -> Array[Array]:
	var want := {SafariLayout.Piece.BAOBAB: "baoba", SafariLayout.Piece.TENT: "acampamento", SafariLayout.Piece.JEEP: "jipe",
		SafariLayout.Piece.WINDPUMP: "cata-vento", SafariLayout.Piece.KOPJE: "matacoes", SafariLayout.Piece.RIBS: "ossada", SafariLayout.Piece.CATHEDRAL: "cupins", SafariLayout.Piece.TROUGH: "curral"}
	var out: Array[Array] = []
	for ring in range(0, 9):
		for cy in range(-ring, ring + 1):
			for cx in range(-ring, ring + 1):
				if maxi(absi(cx), absi(cy)) != ring:
					continue
				for p in SafariLayout.chunk(cx, cy).pieces:
					if want.has(p.z) and not SafariLayout.fixed().has(p):
						out.append([want[p.z], Vector2(p.x + 40, p.y + 50)])
						print("marco ", want[p.z], " ", p)
						want.erase(p.z)
	return out


## Horda em anel, com a sacola da corrida.
func _crowd(n: int) -> void:
	var horde := _scene.get_node("Horda")
	for i in n:
		var at := _player.global_position + Vector2.from_angle(i * 2.399) * (190.0 + (i * 37) % 420) * Vector2(1.0, 0.62)
		if not _hunt.call("solid", at):
			horde.call("spawn", _bag.pick(120.0, root.get_node("Rng").get("spawn")), at)


## O lago grande mais perto da chegada: beira de água com chão ao sul dele.
func _lake() -> Vector2:
	const Gen := preload("res://scripts/world_gen.gd")
	for ring in range(12, 90, 2):
		for i in ring * 4:
			var p := Vector2.from_angle(TAU * i / (ring * 4.0)) * ring
			var t := Vector2i(p.floor())
			var wet := 0
			for y in range(-5, 1):
				for x in range(-4, 5):
					wet += int(Gen.terrain(t.x + x, t.y + y) == Gen.LIQUID)
			if wet > 32 and Gen.terrain(t.x, t.y + 3) == Gen.FLOOR:
				return Vector2(t.x, t.y + 3) * 32.0 + Vector2(16, 16)
	return Vector2.ZERO


## A acácia inteira mais perto do centro da área.
func _tree_near(from: Vector2) -> Vector2:
	const Gen := preload("res://scripts/world_gen.gd")
	var best := Vector2.ZERO
	for y in range(-12, 13):
		for x in range(-12, 13):
			var t := Vector2i((from / 32.0).floor()) + Vector2i(x, y)
			var foot := Vector2(t.x * 32 + 16, t.y * 32 + 28)
			if Gen.is_tree(t.x, t.y) and SafariLayout.tree_kind(t.x, t.y) == SafariLayout.Piece.ACACIA and foot.distance_squared_to(from) < best.distance_squared_to(from):
				best = foot
	return best
