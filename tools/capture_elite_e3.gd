extends SceneTree

## Capturas da entrada épica e do visual dos elites (plano 2026-12-08-elites, E3) numa folha de contato: presságio (começo e
## fim), o elite surgindo, cada onda do grito, o elite parado no fim do grito, elites perseguindo com os afixos à mostra
## (Escudo de Raios + Espelho, Trampeiro + Salto, Furioso no clarão do degrau, Invocador + Sifão, Reflexo), a seta de borda e o
## nome grande da HUD ampliado. Monta a cena de estresse (horda em lote, jogador atirando); o EliteRun deixa o presságio
## correr no estado "stress". Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_elite_e3.gd -- --count=80 --horde=1 --cast=1 --fire=0 --floaters=0
##         [--out=docs/elites-capturas.png] [--frames=/pasta]

const WARMUP := 3.0
const CELL := Vector2i(640, 360)
const COLS := 3
const TITLE_CROP := Rect2(0.2, 0.05, 0.6, 0.32)

var _out := "res://docs/elites-capturas.png"
var _frames_dir := ""
var _stress: Node
var _clock := 0.0
var _shots: Array[Image] = []
var _labels: Array[String] = []
var _plan: Array[Dictionary] = []
var _next := 0
var _er: Node
var _player: Node2D
var _title_img: Image
var _elites: Array[Node2D] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	var t := WARMUP
	_plan.append({"at": t, "do": "herald"})
	_plan.append({"at": t + 0.35, "do": "shot", "tag": "pressagio_inicio"})
	_plan.append({"at": t + 1.0, "do": "shot", "tag": "pressagio_fim"})
	_plan.append({"at": t + 1.24, "do": "shot", "tag": "surge_clarao"})
	_plan.append({"at": t + 1.42, "do": "shot", "tag": "onda_1"})
	_plan.append({"at": t + 1.42, "do": "title"})
	_plan.append({"at": t + 1.84, "do": "shot", "tag": "onda_2"})
	_plan.append({"at": t + 2.26, "do": "shot", "tag": "onda_3"})
	_plan.append({"at": t + 2.9, "do": "shot", "tag": "fim_do_grito"})
	t += 4.0
	_plan.append({"at": t, "do": "affixes"})
	_plan.append({"at": t + 3.05, "do": "pools"})
	_plan.append({"at": t + 3.2, "do": "shot", "tag": "escudo_espelho_poca"})
	_plan.append({"at": t + 3.3, "do": "blink"})
	_plan.append({"at": t + 3.6, "do": "shot", "tag": "salto_e_pocas"})
	_plan.append({"at": t + 3.7, "do": "rage"})
	_plan.append({"at": t + 3.82, "do": "shot", "tag": "furioso_degrau"})
	_plan.append({"at": t + 4.4, "do": "far"})
	_plan.append({"at": t + 4.6, "do": "shot", "tag": "seta_de_borda"})
	_plan.append({"at": t + 4.7, "do": "end"})


func _process(delta: float) -> bool:
	if _stress == null:
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		root.add_child(_stress)
		return false
	_clock += delta
	while _next < _plan.size() and _clock >= float(_plan[_next]["at"]):
		var step: Dictionary = _plan[_next]
		_next += 1
		match str(step["do"]):
			"herald":
				_herald()
			"title":
				_title_shot()
			"affixes":
				_affixes()
			"pools":
				_pools()
			"blink":
				_blink()
			"rage":
				_rage()
			"far":
				_far()
			"shot":
				_shot(str(step["tag"]))
			"end":
				_sheet()
				return true
	_keep_alive()
	return false


func _herald() -> void:
	_er = get_first_node_in_group("elite_run")
	_player = get_first_node_in_group("player") as Node2D
	_er.connect("arrived", func(e: Node2D) -> void: _tough(e))
	var ids: Array[String] = ["furious", "trapper"]
	_er.call("herald", 300.0, ids)
	# Para a folha, o ponto vai para chão aberto à direita do jogador (o sorteio às vezes cai junto de uma árvore).
	var W := load("res://scripts/wild_enemy.gd")
	var pend: Array = _er.get("_pending")
	for off: Vector2 in [Vector2(300, 90), Vector2(-300, 90), Vector2(300, -60), Vector2(-300, -60), Vector2(0, 280)]:
		var p := _player.global_position + off
		if bool(W.call("can_step", p, false)):
			(pend[0] as Dictionary)["at"] = p
			var omen: Node2D = (pend[0] as Dictionary)["omen"]
			omen.global_position = p
			break


## Vida sem fim para os golpes do jogador não derrubarem o elite no meio das capturas (a barra mostra a fração).
func _tough(e: Node2D) -> void:
	e.set("max_hp", 1.0e6)
	e.set("hp", 8.0e5)
	_elites.append(e)


func _keep_alive() -> void:
	for e in _elites:
		if is_instance_valid(e) and float(e.get("hp")) < 2.0e5:
			e.set("hp", 6.0e5)


func _ids(a: Array) -> Array[String]:
	var out: Array[String] = []
	out.assign(a)
	return out


func _summon_at(ids: Array[String], off: Vector2) -> Node2D:
	var e: Node2D = _er.call("summon", 300.0, ids)
	if e == null:
		return null
	e.global_position = _player.global_position + off
	_tough(e)
	return e


## Três elites com afixos diferentes perto do jogador; os do grito anterior seguem vivos.
func _affixes() -> void:
	for e in _elites:
		if is_instance_valid(e):
			e.queue_free()
	_elites.clear()
	var a := _summon_at(_ids(["rayshield", "mirror"]), Vector2(-230, -90))
	var b := _summon_at(_ids(["trapper", "blink"]), Vector2(220, -60))
	var c := _summon_at(_ids(["furious", "summoner"]), Vector2(40, 190))
	if a != null:
		var fx: Node = a.get_node("Affix")
		fx.set("shield", float(fx.get("shield_max")) * 0.6)
		fx.set("mirror_t", 1.0e9)
		fx.set("mirror_type", (root.get_node("Journal").get("types") as Array).find("fire"))
	for e: Node2D in [a, b, c]:
		if e != null:
			var cry: Node = e.get_node_or_null("Entrance")
			if cry != null:
				cry.free() # sem grito aqui: o grito já foi capturado
			# Os dois primeiros ficam no lugar (afixos à mostra); o terceiro persegue.
			e.set("hold_t", 0.0 if e == c else 1000.0)


func _pools() -> void:
	for e in _elites:
		var fx: Node = e.get_node("Affix")
		if (fx.get("ids") as Array).has("trapper"):
			var pp := PackedVector2Array([_player.global_position + Vector2(-60, 40), _player.global_position + Vector2(90, 70), _player.global_position + Vector2(10, -80)])
			var ages := PackedFloat32Array([0.2, 3.0, 8.4])
			fx.set("pool_pos", pp)
			fx.set("pool_age", ages)


func _blink() -> void:
	for e in _elites:
		var fx: Node = e.get_node("Affix")
		if (fx.get("ids") as Array).has("blink"):
			fx.set("blink_at", _player.global_position + Vector2(-20, 130))
			fx.set("blink_left", 0.4)


func _rage() -> void:
	for e in _elites:
		var fx: Node = e.get_node("Affix")
		if (fx.get("ids") as Array).has("furious"):
			e.set("hp", float(e.get("max_hp")) * 0.55)


func _far() -> void:
	var e := _summon_at(_ids(["siphon"]), Vector2(900, -200))
	if e != null:
		var cry: Node = e.get_node_or_null("Entrance")
		if cry != null:
			cry.free()
		e.set("hold_t", 1000.0)


func _title_shot() -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var sz := Vector2(img.get_size())
	_title_img = img.get_region(Rect2i(Vector2i(TITLE_CROP.position * sz), Vector2i(TITLE_CROP.size * sz)))


func _shot(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if _frames_dir != "":
		img.save_png("%s/elite_%s.png" % [_frames_dir, tag])
	_shots.append(img)
	_labels.append(tag)


func _sheet() -> void:
	var cells: Array[Image] = _shots.duplicate()
	var rows := ceili(float(cells.size() + 1) / float(COLS))
	var sheet := Image.create(CELL.x * COLS + 4 * (COLS + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in cells.size():
		var img := cells[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	if _title_img != null:
		var hs := _title_img.get_size()
		var k := minf(float(CELL.x) / float(hs.x), float(CELL.y) / float(hs.y))
		_title_img.resize(int(hs.x * k), int(hs.y * k), Image.INTERPOLATE_NEAREST)
		var i := cells.size()
		sheet.blit_rect(_title_img, Rect2i(Vector2i.ZERO, _title_img.get_size()), Vector2i(4 + (i % COLS) * (CELL.x + 4), 4 + (i / COLS) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("ELITE_E3_CAPTURE %d quadros em %s (%s)" % [cells.size(), path, ", ".join(_labels)])
