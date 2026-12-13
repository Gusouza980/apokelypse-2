extends SceneTree

## Duelo real da Liga com kit fixo (plano docs/plans/2026-12-12-elite-quatro-ataques.md, E1): a run da Liga no
## slice_clearing, o relógio da câmara levado até o duelo, o cartão de apresentação e, para cada Pokémon do integrante,
## um quadro alguns segundos depois de ele entrar (arena real, HUD com o nome do golpe sob a barra do chefe). O jogador é
## imortal e fica parado. Precisa de janela.
## Uso: godot --fixed-fps 60 --path . -s res://tools/capture_elite_duel.gd [-- --out=docs/elite-four-moves/x.png]
## --stage=<n>: a câmara n; as anteriores são vencidas na hora (horda pulada, Pokémon derrubados).
## Também salva <integrante>-duelo-1x.png: dois quadros em tamanho real (sem reduzir), para conferir os golpes em pixel
## art e o chip do nome do golpe sob a barra.

const SITE := "elite_four"
const CELL := Vector2i(640, 360)
const WAIT := [2.6, 3.4, 2.2] ## s depois de cada Pokémon entrar em que os quadros saem (três por Pokémon)

var _stage := 0
var _out := ""
var _scene: Node
var _run: Node
var _player: Node2D
var _started := false
var _done := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stage="):
			_stage = int(a.substr(8))
		elif a.begins_with("--out="):
			_out = a.substr(6)
	root.get_node("SaveGame").set("enabled", false)
	root.get_node("Rng").set("fixed_seed", 3)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_go()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame
		_skip_levelup()


## A queda do Pokémon dá XP: a tela de nível para o jogo; escolhe a primeira carta (como o bot).
func _skip_levelup() -> void:
	if _run != null and str(_run.get("state")) == "levelup":
		var ui := _scene.get_node_or_null("LevelUI")
		if ui != null:
			ui.call("_choose", 0)
	# Oferta de item ou objeto no meio do duelo (a queda dá prêmio): recusa, como check_gym_k5b_run.
	var pick: Node = _scene.find_child("ActivePickUI", true, false) if _scene != null else null
	if pick != null and bool(pick.call("is_open")):
		pick.set("_opened_ms", 0)
		pick.call("cancel")


func _secs(s: float) -> void:
	await _frames(maxi(1, int(round(s * 60.0))))


var _full: Array[Image] = [] ## quadros em tamanho real (os dois primeiros do duelo)


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if _full.size() < 3:
		_full.append(img.duplicate())
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
	return img


func _go() -> void:
	# A tela cheia salva nas Configurações do jogador muda o tamanho dos quadros: janela fixa.
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(10)
	var save := root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	Regions.grant_badges_for_test(data, "kanto", 8)
	Regions.record_win(data, "cerulean_cave", "normal", 100)
	var cfg := root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(SITE))
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(10)
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander")
	_player.set("dev_god", true)
	var g := Gyms.league[_stage]
	# Câmaras anteriores (E2v): pula a horda, derruba cada Pokémon do duelo e espera a câmara seguinte começar.
	while int(_run.get("league_stage")) < _stage:
		if not await _clear_chamber():
			push_error("não passou da câmara %d" % int(_run.get("league_stage")))
			return _end()
	_run.set("league_elapsed", g.horde_s - 0.2)
	var battle: Node = null
	for k in 120:
		await process_frame
		battle = _run.get_node_or_null("Gym")
		if battle != null:
			break
	if battle == null:
		push_error("sem duelo")
		return _end()
	var shots: Array[Image] = []
	await _secs(1.5)
	shots.append(await _grab()) # cartão
	battle.call("intro").call("skip")
	await _secs(1.0)
	for index in g.team.size():
		if index > 0:
			var prev: Node2D = battle.get("body")
			if prev != null and is_instance_valid(prev):
				prev.set("hp", 1.0)
				prev.call("hurt", 12.0, "captura")
			for k in 300:
				await process_frame
				_skip_levelup()
				battle.call("debug_next")
				if battle.get("body") != prev and battle.get("body") != null:
					break
		await _frames(3)
		var body: Node2D = battle.get("body")
		if body == null:
			continue
		for w: float in WAIT:
			await _secs(w)
			if is_instance_valid(body):
				body.set("hp", maxf(float(body.get("hp")), float(body.get("max_hp")) * 0.6)) # o Pokémon não cai com os tiros
			shots.append(await _grab())
			var brain := body.get_node_or_null("Gym")
			print("E4DUEL %s %s golpe=%s" % [g.leader, str(body.get("dex")), str(brain.get("move_label")) if brain != null else "-"])
	var cols := 4
	var rows := ceili(float(shots.size()) / float(cols))
	var sheet := Image.create_empty(CELL.x * cols, CELL.y * rows, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, CELL), Vector2i((i % cols) * CELL.x, (i / cols) * CELL.y))
	var path := _out if _out != "" else "res://docs/elite-four-moves/%s-duelo.png" % g.leader.to_lower()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	sheet.save_png(path)
	print("E4DUEL salvo %s" % path)
	if _full.size() >= 3: # o 1º é o cartão
		var a := _full[1]
		var b := _full[2]
		var both := Image.create_empty(a.get_width() + b.get_width(), maxi(a.get_height(), b.get_height()), false, Image.FORMAT_RGBA8)
		both.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
		both.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(a.get_width(), 0))
		var p1 := path.get_basename() + "-1x.png"
		both.save_png(p1)
		print("E4DUEL salvo %s" % p1)
	_end()


## Vence a câmara atual: horda pulada, duelo aberto e os Pokémon derrubados um a um. Devolve se a próxima começou.
func _clear_chamber() -> bool:
	var was := int(_run.get("league_stage"))
	_run.set("league_elapsed", Gyms.league[was].horde_s - 0.2)
	var battle: Node = null
	for k in 240:
		await _frames(1)
		battle = _run.get_node_or_null("Gym")
		if battle != null:
			break
	if battle == null:
		return false
	await _secs(1.0)
	battle.call("intro").call("skip")
	for k in 3000:
		await _frames(1)
		if int(_run.get("league_stage")) > was:
			await _secs(1.0)
			return true
		if not is_instance_valid(battle):
			continue
		battle.call("debug_next")
		var body: Node2D = battle.get("body")
		if body != null and is_instance_valid(body) and float(body.get("hp")) > 0.0 and k % 20 == 0:
			body.set("hp", 1.0)
			body.call("hurt", 12.0, "captura")
	return false


func _end() -> void:
	_done = true
	quit()
