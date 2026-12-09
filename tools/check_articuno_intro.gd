extends SceneTree

## Entrada do Articuno na fenda (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md).
## Uso: godot --headless --fixed-fps 60 --path . -s res://tools/check_articuno_intro.gd [-- --dex=4,25,95,6 --full=4]
## Para cada parceiro (pequeno, médio, grande, voador): abre a fenda do Articuno pelo atalho do painel
## DEV e confere a cena em todo quadro (árvore pausada, sem chefe, HUD escondida, tempo da arena
## parado, Passo das Fitas no lugar da arena genérica; e, enquanto a fita azul existe e o Articuno
## aparece, a ponta presa da fita é a ponta da cauda do sprite: nunca duas caudas). Na cena inteira
## (--full) confere os marcos do roteiro; nos outros, pula (Espaço, só debug). Depois confere a luta
## (Articuno na metade norte, controle e câmera de volta com os limites da partida, música, gelo, neve
## densa só além do precipício, a fita do sul frouxa) e a limpeza depois da vitória e da derrota por
## tempo. Não grava o save.

const Cue := preload("res://scripts/articuno_cue.gd")
const Pass := preload("res://scripts/articuno_pass.gd")
const ARENA_AT := Vector2(1280, 640)

var _dexes: Array[int] = [4, 25, 95, 6]
var _full := 4
var _idx := 0
var _scene: Node
var _wait := 0
var _step := 0
var _spot := Vector2.ZERO
var _limits := Rect2i()
var _seen: Dictionary = {}
var _fail := false
var _quit_at := 0
var _post_checks := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dex="):
			_dexes.clear()
			for part in arg.substr(6).split(","):
				_dexes.append(int(part))
		elif arg.begins_with("--full="):
			_full = int(arg.substr(7))
	root.get_node("SaveGame").set("enabled", false)
	_start()


func _start() -> void:
	var cfg := root.get_node("RunConfig")
	cfg.dex = _dexes[_idx]
	cfg.mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_wait = 0
	_step = 0
	_seen.clear()
	_post_checks = 0


func _bad(msg: String) -> bool:
	push_error("[dex %d] %s" % [_dexes[_idx], msg])
	_fail = true
	quit(1)
	return true


func _mark(key: String, at: float, t: float) -> bool:
	if t >= at and not _seen.has(key):
		_seen[key] = true
		return true
	return false


func _process(_delta: float) -> bool:
	if _fail:
		return true
	_wait += 1
	if _step == 7:
		if _wait == 1:
			_quit_at = Time.get_ticks_msec() + 600
		if Time.get_ticks_msec() > _quit_at:
			quit()
			return true
		return false
	if _step == 6:
		if _wait > 2:
			_start()
		return false
	if _wait < 3:
		return false
	var run: Node = _scene.get_node("RunDirector")
	var rift: Node = run.get_node("Rift")
	var player: Node2D = _scene.get_node("Charmander")
	var dex := _dexes[_idx]
	var hud := _scene.get_node("HUD") as CanvasLayer
	var cam := player.get_node("Camera") as Camera2D
	if _step == 0:
		_limits = Rect2i(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top)
		run.call("debug_articuno_rift")
		_spot = player.global_position
		_step = 1
		return false
	if _step == 1:
		var phase := str(rift.call("phase"))
		if phase == "swallow" or phase == "":
			if _wait > 400:
				return _bad("nao entrou na fenda (%s)" % phase)
			return false
		if phase != "intro":
			return _bad("fase %s em vez de intro" % phase)
		_step = 2
		return false
	if _step == 2:
		var intro: Node = rift.call("intro")
		if intro == null:
			if str(rift.call("phase")) == "fight":
				_step = 3
				_wait = 0
				return false
			return _bad("intro sumiu na fase %s" % str(rift.call("phase")))
		var t := float(intro.call("clock"))
		if not paused:
			return _bad("arvore solta durante a cena")
		if get_nodes_in_group("legend").size() != 0:
			return _bad("chefe durante a cena")
		if hud.visible:
			return _bad("HUD visivel na cena")
		if float(rift.call("arena_left")) != -1.0:
			return _bad("tempo da arena correndo na cena")
		var pass_ := _scene.get_node_or_null("RiftArena")
		if pass_ == null or pass_.get_script() != Pass:
			return _bad("sem o Passo das Fitas")
		var sprite := player.get_node("Sprite") as PmdSprite
		if sprite.dex != dex:
			return _bad("parceiro com dex %d" % sprite.dex)
		if dex != _full:
			if t > 1.0 and t < Cue.END - 0.2:
				intro.call("skip")
			return false
		var actor: Node = pass_.call("actor")
		var crystals: Node = pass_.call("crystals")
		var local := player.global_position - ARENA_AT
		# a fita azul (e qualquer cauda desenhada) não existe mais: o chamariz são os cristais
		if pass_.get_node_or_null("Ribbon") != null or FileAccess.file_exists("res://scripts/articuno_ribbon.gd"):
			return _bad("a fita azul ainda existe")
		# em todo quadro: as estacas em pé, ordenadas por Y com o parceiro, e o parceiro nunca dentro do pé
		var posts: Node2D = pass_.call("posts")
		if posts == null or posts.get_parent() != player.get_parent() or not posts.y_sort_enabled or posts.z_index != player.z_index:
			return _bad("estacas fora da ordenacao por Y do mundo")
		for i in Pass.STAKES.size():
			if local.distance_to(Pass.STAKES[i]) < Pass.POST_R + 12.0 - 0.5:
				return _bad("o parceiro atravessou a estaca %d (t %.2f)" % [i, t])
		_post_checks += 1
		if _mark("slack", 1.2, t):
			if float(pass_.call("flag_stretch", Pass.ENTRY_STAKE)) > 0.4:
				return _bad("a fita da entrada nao esta frouxa")
			for i in Pass.STAKES.size():
				if i != Pass.ENTRY_STAKE and float(pass_.call("flag_stretch", i)) > 0.01:
					return _bad("fita %d esticada antes do vento" % i)
		if _mark("snap", 3.3, t):
			for i in Pass.STAKES.size():
				if float(pass_.call("flag_stretch", i)) < 0.9:
					return _bad("fita %d nao esticou (%f)" % [i, float(pass_.call("flag_stretch", i))])
		if _mark("peaks", 3.7, t):
			var hid: Vector2 = pass_.call("peaks_hidden")
			if hid.x < 0.95 or hid.y < 0.95:
				return _bad("os picos nao sumiram %s" % str(hid))
		if _mark("storm", 5.6, t):
			if float(pass_.call("storm_density")) < 0.6:
				return _bad("sem nevasca")
			if local.distance_to(Pass.PARTNER_STOP) > 2.0:
				return _bad("parceiro nao parou na trilha %s" % str(local))
			if float(pass_.call("flag_alpha", Pass.NEXT_STAKE)) > 0.01:
				return _bad("a proxima fita nao sumiu")
		if _mark("blue", 6.4, t):
			var c: Vector2 = crystals.call("centroid")
			if int(crystals.call("visible_count")) < 6 or c.distance_to(local + Vector2(0, -30)) > 140.0:
				return _bad("os cristais nao passaram perto do parceiro (%s)" % str(c))
		if _mark("shelter", 8.6, t):
			if local.distance_to(Pass.SHELTER_AT) > 2.0:
				return _bad("parceiro fora do abrigo %s" % str(local))
			if float(pass_.call("shelter_amount")) < 0.5:
				return _bad("sem o abrigo do paredao")
		if _mark("rise", 9.75, t):
			if float(crystals.call("highest")) > -300.0:
				return _bad("o rastro nao subiu para a metade norte (%f)" % float(crystals.call("highest")))
		if _mark("order", 10.6, t):
			var ct := float(actor.get("c_tail"))
			var cb := float(actor.get("c_body"))
			var cc := float(actor.get("c_crest"))
			if not bool(actor.get("visible_body")) or ct < 0.5 or ct <= cb or cb < cc:
				return _bad("a cor nao chegou na ordem cauda, peito, crista (%f %f %f)" % [ct, cb, cc])
		if _mark("merged", 11.6, t):
			if int(crystals.call("visible_count")) != 0:
				return _bad("os cristais nao se apagaram em volta do Articuno")
			if float(actor.get("c_tail")) < 0.99:
				return _bad("cauda sem cor depois da fusao")
		if _mark("wings", 12.0, t):
			if str(actor.get("anim")) != "Charge":
				return _bad("asas nao abriram (%s)" % str(actor.get("anim")))
			var hid: Vector2 = pass_.call("peaks_hidden")
			if hid.x > 0.1 or hid.y > 0.1 or float(pass_.call("storm_density")) > 0.3:
				return _bad("o mirante nao ficou visivel (%s, %f)" % [str(hid), float(pass_.call("storm_density"))])
		if _mark("ice", 12.7, t):
			if float(pass_.call("ice_amount")) < 0.99 or float(pass_.call("sweep_radius")) < 500.0:
				return _bad("sem a placa de gelo revelada")
		if _mark("land", 13.6, t):
			if float(actor.get("lift")) > 1.0 or int(actor.get("row")) != 0:
				return _bad("nao pousou de frente (lift %f linha %d)" % [float(actor.get("lift")), int(actor.get("row"))])
		if _mark("look", 14.5, t):
			if int(actor.get("row")) != 7:
				return _bad("nao virou a cabeca para o parceiro")
		return false
	if _step == 3:
		if paused:
			return _bad("arvore pausada na luta")
		if not hud.visible:
			return _bad("HUD escondida na luta")
		var bosses := get_nodes_in_group("legend")
		if bosses.size() != 1:
			return _bad("lendarios %d" % bosses.size())
		var boss := bosses[0] as Node2D
		if int(boss.get("dex")) != 144:
			return _bad("lendario %s" % str(boss.get("dex")))
		if boss.global_position.y > ARENA_AT.y - 40.0:
			return _bad("Articuno fora da metade norte %s" % str(boss.global_position))
		if boss.global_position.distance_to(ARENA_AT + Pass.BATTLE_FEET) > 60.0:
			return _bad("Articuno nao nasceu onde pousou %s" % str(boss.global_position))
		if cam.top_level or cam.position != Vector2.ZERO:
			return _bad("camera nao voltou")
		if Rect2i(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top) != _limits:
			return _bad("limites da camera nao voltaram")
		var sprite := player.get_node("Sprite") as PmdSprite
		if absf(sprite.rotation) > 0.0001:
			return _bad("parceiro ficou inclinado")
		var pass_ := _scene.get_node_or_null("RiftArena")
		if not bool(pass_.call("music_playing")):
			return _bad("musica nao tocou")
		if float(pass_.call("ice_amount")) < 0.99:
			return _bad("sem gelo na luta")
		if float(pass_.call("east_only")) < 0.3:
			return _bad("a neve densa nao ficou alem do precipicio")
		if dex == _full:
			for key in ["slack", "snap", "peaks", "storm", "blue", "shelter", "rise", "order", "merged", "wings", "ice", "land", "look"]:
				if not _seen.has(key):
					return _bad("marco %s nao conferido" % key)
			if _post_checks < 600:
				return _bad("estacas conferidas em poucos quadros (%d)" % _post_checks)
		var left := float(rift.call("arena_left"))
		if left < 140.0 or left > 150.0:
			return _bad("tempo da arena %f" % left)
		_step = 4
		_wait = 0
		return false
	if _step == 4:
		# a base da estaca é sólida na luta: o parceiro posto dentro do pé é empurrado para fora
		var base := ARENA_AT + Pass.STAKES[2]
		if _wait == 140:
			player.global_position = base + Vector2(1, 0)
		if _wait == 143 and player.global_position.distance_to(base) < Pass.POST_R + 12.0 - 0.5:
			return _bad("o parceiro atravessa a estaca na luta (%f)" % player.global_position.distance_to(base))
		if _wait < 150:
			return false
		var pass_ := _scene.get_node_or_null("RiftArena")
		if float(pass_.call("flag_stretch", Pass.ENTRY_STAKE)) > 0.5:
			return _bad("a fita do sul nao voltou a ficar frouxa")
		if float(pass_.call("east_only")) < 0.99:
			return _bad("neve densa fora do precipicio na luta")
		# o XP do chefe abriria as cartas de nível (árvore pausada) no meio da limpeza: segura a oferta
		run.set("_offering", true)
		if _idx % 2 == 1:
			rift.set("_arena_t", 151.0)
			_step = 5
			_wait = 0
			return false
		var body := get_nodes_in_group("legend")[0]
		body.set("legend_phase", 3)
		body.set("legend_lock", 0.0)
		body.set("hp", 8.0)
		body.hurt(999999.0, "teste")
		_step = 5
		_wait = 0
		return false
	if _step == 5:
		# Vitória: a Pokébola do lendário (plano 2026-12-09-captura-de-lendarios) vem antes da volta.
		if _confirm_capture(rift):
			_wait = 0
			return false
		if str(rift.call("phase")) != "" and _wait < 600:
			return false
		if not _seen.has("gone"):
			_seen["gone"] = _wait
		if _wait < int(_seen["gone"]) + 3:
			return false
		if _scene.get_node_or_null("RiftArena") != null:
			return _bad("arena ficou")
		if rift.get_node_or_null("ArticunoIntro") != null:
			return _bad("diretor da cena ficou")
		if get_nodes_in_group("legend").size() != 0:
			return _bad("lendario ficou")
		for node in root.find_children("*", "AudioStreamPlayer", true, false):
			if (node as AudioStreamPlayer).playing and str(node.name).begins_with("Articuno"):
				return _bad("som do Articuno ficou tocando: %s" % node.name)
		if root.find_children("ArticunoTac", "", true, false).size() > 0:
			return _bad("a fita do sul ficou")
		if player.global_position.distance_to(_spot) > 60.0:
			return _bad("nao voltou %s" % str(player.global_position))
		if str(run.state) != "playing" or paused:
			return _bad("estado %s pausado %s" % [str(run.state), str(paused)])
		print("ARTICUNO_INTRO_OK dex %d%s%s" % [dex, " (cena inteira, %d quadros de estacas conferidos)" % _post_checks if dex == _full else " (pulada)", " (derrota por tempo)" if _idx % 2 == 1 else " (vitoria)"])
		_scene.queue_free()
		_idx += 1
		if _idx >= _dexes.size():
			print("ARTICUNO_INTRO_ALL_OK")
			_step = 7
			_wait = 0
			return false
		_step = 6
		_wait = 0
		return false
	return false


## Captura em andamento: acelera a cena e confirma o resultado quando ela aceitar. Devolve se havia captura.
func _confirm_capture(rift: Node) -> bool:
	var cap: Node = rift.call("capture")
	if cap == null:
		return false
	var cine: Node = cap.call("cine")
	if cine != null:
		cine.set("_speed", 40.0)
		if bool(cine.call("can_confirm")):
			var ev := InputEventKey.new()
			ev.keycode = KEY_ENTER
			ev.pressed = true
			root.push_input(ev)
	return true
