extends SceneTree

## Barras de elite lado a lado (plano 2026-12-08-elites, "Melhoria: barras lado a lado"). Monta a clareira com a HUD cheia
## no alto (cartão do parceiro, selo de poder, radar, relógio, itens ativos, objetos, clima) e, nos três tamanhos de HUD
## (Grande, Normal, Pequena), confere os casos 1, 2, 3 e muitos elites, 2 elites + chefe de marco e 2 elites + chefe + o nome
## grande de um grito:
## - as placas de elite ficam numa linha (1 a 3 elites: uma linha só, mesma altura), centradas, dentro da tela e da faixa do
##   meio, sem se sobrepor nem encostar no relógio, nos chefes, no cartão do parceiro, no radar, no clima nem nos itens;
## - com muitos elites, no máximo MAX_ROWS linhas e a placa "+N" conta os que ficaram de fora;
## - o nome grande do grito fica abaixo de todas as placas (chefe e elites), dentro da tela.
## Com `-- --out=docs/arquivo.png [--frames=/pasta]` (precisa de janela) também grava a folha de capturas dos casos (faixa de
## cima da tela, 1280 × 720) e, com --frames, cada quadro inteiro. `--verbose` imprime os retângulos.

const SIZES: Array[String] = ["large", "normal", "small"]
const CASES: Array[Dictionary] = [
	{"tag": "1 elite", "n": 1, "boss": false, "title": false},
	{"tag": "2 elites", "n": 2, "boss": false, "title": false},
	{"tag": "3 elites", "n": 3, "boss": false, "title": false},
	{"tag": "2 elites + chefe + grito", "n": 2, "boss": true, "title": true},
	{"tag": "16 elites", "n": 16, "boss": false, "title": false},
]
const TEST_FILE := "user://check_elite_hud_row.cfg"
const CELL := Vector2i(960, 300) ## faixa de cima (1280 × 400 da vista) reduzida
const CROP := Rect2i(0, 0, 1280, 400)

var _fail := ""
var _out := ""
var _frames_dir := ""
var _scene: Node
var _hud: Node
var _piece: Node
var _run: Node
var _player: Node2D
var _shots: Array[Image] = []
var _elites: Array[Node2D] = []
var _boss: Node
var _checked := 0
var _done := false
var _started := false
var _k: Dictionary ## constantes de hud_elites.gd (lidas em tempo de execução: o script usa autoloads)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	root.get_node("Rng").set("fixed_seed", 1)
	var store: Node = root.get_node("GameSettings")
	store.set("path", TEST_FILE)
	store.call("load_file")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_main()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _main() -> void:
	await _frames(2)
	root.get_node("SaveGame").call("use_memory_defaults")
	var up: Node = root.get_node("Upgrades")
	up.set("run_held_slots", 3)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(10)
	up.set("run_held_slots", 3)
	up.set("run_map_range", 2200.0)
	_run = get_first_node_in_group("run")
	_hud = _scene.get_node("HUD")
	_piece = _hud.call("piece", "Elites")
	_k = (_piece.get_script() as GDScript).get_script_constant_map()
	_player = get_first_node_in_group("player") as Node2D
	_player.set("dev_god", true)
	var fase := _scene.get_node_or_null("FaseFacil")
	if fase != null:
		fase.process_mode = Node.PROCESS_MODE_DISABLED
	var horde := get_first_node_in_group("horde")
	if horde != null:
		horde.call("clear")
		horde.set_physics_process(false)
	var er := get_first_node_in_group("elite_run")
	if er != null:
		er.set("_next", 1.0e9)
	_run.set("xp_next", 1.0e9)
	# HUD cheia no alto: itens ativos, objetos e clima (radar já ligado acima).
	var I: GDScript = load("res://scripts/active_items.gd")
	var HI: GDScript = load("res://scripts/held_items.gd")
	for id: String in ["potion", "shield"]:
		_player.get_node("ActiveBag").call("grant", int(I.call("index_of", id)))
	for id: String in ["focussash", "airballoon", "sturdyfeather"]:
		_player.get_node("HeldBag").call("offer", int(HI.call("index_of", id)))
	var wr := get_first_node_in_group("weather_run")
	if wr != null:
		wr.call("begin", "rain", 600.0)
	var store: Node = root.get_node("GameSettings")
	if _out != "":
		root.size = Vector2i(1280, 720)
		await _frames(420) # o cartão de chegada do clima some antes das capturas
	for c: Dictionary in CASES:
		await _setup_case(c)
		if _fail != "":
			break
		for s: String in SIZES:
			store.call("set_hud_size", s)
			await _settle(c)
			_verify(c, s)
			if _fail != "":
				break
			if _out != "":
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				_shots.append(img.get_region(CROP))
				if _frames_dir != "":
					img.save_png("%s/elite_row_%d_%s.png" % [_frames_dir, _shots.size(), s])
		if _fail != "":
			break
	store.call("set_hud_size", "large")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	if _fail == "" and _out != "":
		_sheet()
	print("ERROR: %s" % _fail if _fail != "" else "ELITE_HUD_ROW_OK %d quadros conferidos" % _checked)
	_done = true
	quit(1 if _fail != "" else 0)


## Tira os elites e o chefe do caso anterior e monta o novo (elites longe e parados).
func _setup_case(c: Dictionary) -> void:
	for e in _elites:
		if is_instance_valid(e):
			e.queue_free()
	_elites.clear()
	if is_instance_valid(_boss) and not bool(c["boss"]):
		_boss.queue_free()
		_boss = null
	_piece.set("title_left", 0.0)
	await _frames(2)
	var E := load("res://scripts/elite.gd")
	var def: Dictionary = (load("res://scripts/shiny_wild.gd") as GDScript).call("def_of", null, 19, -1)
	var sets: Array = [["siphon", "mirror"], ["furious"], ["rayshield", "summoner"], ["blink", "trapper"]]
	for i in int(c["n"]):
		var ids: Array[String] = []
		for id: String in sets[i % sets.size()]:
			ids.append(id)
		var e: Node2D = E.call("spawn", self, def, _player.global_position + Vector2(-1400.0, -500.0 + 30.0 * i), 1.0, 1.0, 1.0, ids)
		_check(e != null, "elite %d não nasceu" % i)
		if e == null:
			return
		e.set("stun_t", 1.0e4)
		e.set("hold_t", 1.0e4)
		e.set("max_hp", 1.0e6)
		e.set("hp", 1.0e6 * (0.9 - 0.1 * float(i % 5)))
		_elites.append(e)
	if bool(c["boss"]) and not is_instance_valid(_boss):
		var marks: Array = (_run.get_script() as GDScript).get_script_constant_map()["_MARKS"]
		_run.call("_spawn_milestone", marks[0])
		_boss = get_first_node_in_group("boss")
		_check(_boss != null, "chefe de marco não nasceu")
		if _boss != null:
			_boss.set("stun_t", 1.0e4)


## Espera as releituras (POLL 0,25 s) e as entradas deslizantes. Com título, o nome grande fica na fase de sumir (a placa do
## elite que gritou já entrou), o caso mais cheio do alto.
func _settle(c: Dictionary) -> void:
	if bool(c["title"]) and _piece.get("title_name") == "":
		_piece.call("_on_scream", _elites[_elites.size() - 1])
	for k in 40:
		if bool(c["title"]):
			_piece.set("title_left", 0.4 if k > 20 else 3.0)
		await process_frame


func _verify(c: Dictionary, s: String) -> void:
	_checked += 1
	var tag := "%s, %s" % [c["tag"], s]
	var view: Vector2 = _hud.call("view_size")
	var n := int(c["n"])
	var shown := (_piece.call("shown") as PackedStringArray).size()
	_check(shown == n, "%s: %d placas de %d elites" % [tag, shown, n])
	var rects: Array[Rect2] = _piece.call("plate_rects")
	var over := int(_piece.call("overflow"))
	var cols := clampi(int(floorf((view.x - float(_k["SIDE"]) * 2.0 + float(_k["GAP"])) / (float(_k["W_MIN"]) + float(_k["GAP"])))), 1, int(_k["MAX_COLS"]))
	var cap := cols * int(_k["MAX_ROWS"])
	if n <= cap:
		_check(rects.size() == n and over == 0, "%s: %d retângulos, +%d (esperado %d, +0)" % [tag, rects.size(), over, n])
	else:
		_check(rects.size() == cap and over == n - (cap - 1), "%s: %d retângulos, +%d (esperado %d, +%d)" % [tag, rects.size(), over, cap, n - cap + 1])
	# Lado a lado: até 3 elites numa linha só (a mesma altura).
	var rows := {}
	for r in rects:
		rows[r.position.y] = true
	if n <= 3:
		_check(rows.size() == 1, "%s: %d linhas (esperado 1, lado a lado)" % [tag, rows.size()])
	_check(rows.size() <= int(_k["MAX_ROWS"]), "%s: %d linhas" % [tag, rows.size()])
	if n == 1:
		_check(rects[0].size.x >= 240.0, "%s: placa única estreita (%s)" % [tag, rects[0].size.x])
	# Dentro da tela e da faixa do meio; centradas.
	var screen := Rect2(Vector2.ZERO, view)
	var y0 := rects[0].position.y
	var row_l := 1.0e9
	var row_r := -1.0e9
	for r in rects:
		_check(screen.encloses(r), "%s: placa fora da tela %s (vista %s)" % [tag, r, view])
		_check(r.position.x >= float(_k["SIDE"]) - 0.5 and r.end.x <= view.x - float(_k["SIDE"]) + 0.5, "%s: placa fora da faixa do meio %s" % [tag, r])
		if r.position.y == y0:
			row_l = minf(row_l, r.position.x)
			row_r = maxf(row_r, r.end.x)
	_check(absf((row_l + row_r) * 0.5 - view.x * 0.5) <= 1.0, "%s: linha não centrada (%s..%s em %s)" % [tag, row_l, row_r, view.x])
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			_check(not rects[i].intersects(rects[j]), "%s: placas %d e %d se sobrepõem" % [tag, i, j])
	# Nada encosta nas outras peças do alto.
	var others := _other_rects()
	if OS.get_cmdline_user_args().has("--verbose"):
		print("%s | vista %s | placas %s +%d | título %s | outras %s" % [tag, view, rects, over, _piece.call("title_rect"), others])
	for name: String in others:
		var o: Rect2 = others[name]
		for r in rects:
			_check(not r.intersects(o), "%s: placa %s bate em %s %s" % [tag, r, name, o])
	# Nome grande do grito: abaixo de tudo, dentro da tela.
	if bool(c["title"]):
		var t: Rect2 = _piece.call("title_rect")
		_check(t.size.y > 0.0, "%s: sem nome grande" % tag)
		_check(screen.encloses(t), "%s: nome grande fora da tela %s" % [tag, t])
		for r in rects:
			_check(not t.intersects(r), "%s: nome grande %s bate na placa %s" % [tag, t, r])
		for name: String in others:
			_check(not t.intersects(others[name]), "%s: nome grande %s bate em %s %s" % [tag, t, name, others[name]])
		_check(t.position.y < view.y * 0.5 - 30.0, "%s: nome grande desceu até o jogador (%s, vista %s)" % [tag, t.position.y, view.y])


## Retângulos das outras peças do alto (unidades da raiz "Scaled"). O relógio ganha a aba do modo embaixo.
func _other_rects() -> Dictionary:
	var out := {}
	for name: String in ["PartnerCard", "Power", "Radar", "Allies", "Clock", "Bosses", "Actives", "Held", "Weather"]:
		var p := _hud.call("piece", name) as Control
		if p == null or not p.visible or p.size.x <= 0.0 or p.size.y <= 0.0:
			continue
		if name == "Bosses" and (p.call("shown") as PackedStringArray).is_empty():
			continue
		var r := p.get_rect()
		if name == "Clock":
			r.size.y += 22.0
		if r.size.x >= _hud.call("view_size").x - 1.0:
			continue # peça de tela cheia (desenha em _draw): não dá retângulo
		out[name] = r
	_check(out.has("Clock") and out.has("PartnerCard") and out.has("Radar") and out.has("Weather"), "peças do alto ausentes: %s" % [out.keys()])
	return out


func _sheet() -> void:
	var cols := SIZES.size()
	var rows := CASES.size()
	var sheet := Image.create(CELL.x * cols + 4 * (cols + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in _shots.size():
		var img := _shots[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % cols) * (CELL.x + 4), 4 + (i / cols) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("ELITE_HUD_ROW_CAPTURE %d quadros em %s" % [_shots.size(), path])
