extends SceneTree

## Entrada do Moltres na fenda (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md).
## Uso: godot --headless --fixed-fps 60 --path . -s res://tools/check_moltres_intro.gd [-- --dex=4,25,95,6 --full=4]
## Para cada parceiro (pequeno, grande, voador): abre a fenda do Moltres pelo atalho do painel DEV e
## confere a cena em todo quadro (árvore pausada, sem chefe, HUD escondida, tempo da arena parado,
## Estádio das Cinzas no lugar da arena genérica). Na cena inteira (--full) confere os marcos do
## roteiro; nos outros, pula (Espaço, só debug). Depois confere a luta (Moltres na metade norte,
## controle e câmera de volta com os limites da partida, música, mosaico fosco, tocha acesa) e a
## limpeza depois da vitória e da derrota por tempo. Não grava o save.

const Cue := preload("res://scripts/moltres_cue.gd")
const Stadium := preload("res://scripts/moltres_stadium.gd")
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


func _bad(msg: String) -> bool:
	push_error("[dex %d] %s" % [_dexes[_idx], msg])
	_fail = true
	quit(1)
	return true


func _mark(key: String, at: float, t: float) -> bool:
	return t >= at and not _seen.has(key)


func _process(_delta: float) -> bool:
	if _fail:
		return true
	_wait += 1
	if _step == 7:
		# o servidor de áudio solta os sons parados na próxima mixagem (tempo real): espera meio segundo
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
		run.call("debug_moltres_rift")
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
		var stadium := _scene.get_node_or_null("RiftArena")
		if stadium == null or stadium.get_script() != Stadium:
			return _bad("sem o Estadio das Cinzas")
		var sprite := player.get_node("Sprite") as PmdSprite
		if sprite.dex != dex:
			return _bad("parceiro com dex %d" % sprite.dex)
		if dex != _full:
			if t > 1.0 and t < Cue.END - 0.2:
				intro.call("skip")
			return false
		var actor: Node = stadium.call("actor")
		var local := player.global_position - ARENA_AT
		# cena inteira: os marcos do roteiro
		if _mark("pluck", 0.4, t):
			_seen["pluck"] = true
			var tip: Vector2 = stadium.call("ember_at")
			if tip.distance_to(Stadium.TORCH_TIP) > 2.0:
				return _bad("o ponto vermelho nao esta na tocha")
		if _mark("lap", 2.6, t):
			_seen["lap"] = true
			var e: Vector2 = stadium.call("ember_at")
			if not bool(stadium.call("ember_on")) or absf(e.length() - Stadium.LANE_R) > 6.0:
				return _bad("a brasa nao corre pela raia (%s)" % str(e))
			if local.distance_to(Stadium.PARTNER_AT) > 2.0:
				return _bad("parceiro fora do peito do mosaico %s" % str(local))
		if _mark("flags", 4.4, t):
			_seen["flags"] = true
			for i in Stadium.POLE_ANGLES.size():
				if float(stadium.call("flag_pass", i)) > Cue.LAP1:
					return _bad("bandeirola %d nao se ergueu na volta" % i)
		if _mark("into", 6.2, t):
			_seen["into"] = true
			if bool(stadium.call("ember_on")):
				return _bad("a brasa nao caiu na pira")
		if _mark("rise", 8.5, t):
			_seen["rise"] = true
			if float(stadium.call("erupt")) < 0.5:
				return _bad("a chama nao virou erupcao (%f)" % float(stadium.call("erupt")))
			var rv := float(actor.get("reveal"))
			if not bool(actor.get("visible_body")) or float(actor.get("sil")) < 0.99 or rv <= 0.05 or rv >= 0.99:
				return _bad("sem a silhueta aparecendo dentro do fogo (reveal %f)" % rv)
		if _mark("suck", 10.15, t):
			_seen["suck"] = true
			if float(stadium.call("erupt")) > 0.4:
				return _bad("o fogo nao foi sugado na antecipacao")
		if _mark("color", Cue.COLOR1 + 0.05, t):
			_seen["color"] = true
			if float(actor.get("sil")) > 0.01:
				return _bad("o Moltres nao ganhou as cores")
		if _mark("perch", 11.9, t):
			_seen["perch"] = true
			if str(actor.get("anim")) != "Charge" or float(stadium.get("_sweep")) < 0.8:
				return _bad("sem asas abertas ou mosaico coberto (%s, %f)" % [str(actor.get("anim")), float(stadium.get("_sweep"))])
		if _mark("pass", Cue.PASS, t):
			_seen["pass"] = true
			var feet: Vector2 = actor.get("feet")
			if feet.distance_to(Stadium.PARTNER_AT) > 140.0:
				return _bad("o rasante nao passou pelo parceiro (%s)" % str(feet))
		if _mark("torch", Cue.TORCH + 0.4, t):
			_seen["torch"] = true
			if not bool(stadium.call("torch_lit")):
				return _bad("a tocha nao reacendeu")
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
		if int(boss.get("dex")) != 146:
			return _bad("lendario %s" % str(boss.get("dex")))
		if boss.global_position.y > ARENA_AT.y - 40.0:
			return _bad("Moltres fora da metade norte %s" % str(boss.global_position))
		if cam.top_level or cam.position != Vector2.ZERO:
			return _bad("camera nao voltou")
		if Rect2i(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top) != _limits:
			return _bad("limites da camera nao voltaram")
		var sprite := player.get_node("Sprite") as PmdSprite
		if absf(sprite.rotation) > 0.0001:
			return _bad("parceiro ficou inclinado")
		var stadium := _scene.get_node_or_null("RiftArena")
		if not bool(stadium.call("music_playing")):
			return _bad("musica nao tocou")
		if not bool(stadium.call("torch_lit")):
			return _bad("tocha apagada na luta")
		if float(stadium.call("mosaic_matte")) < 0.99:
			return _bad("mosaico nao ficou fosco")
		if dex == _full:
			for key in ["pluck", "lap", "flags", "into", "rise", "suck", "color", "perch", "pass", "torch"]:
				if not _seen.has(key):
					return _bad("marco %s nao conferido" % key)
		var left := float(rift.call("arena_left"))
		if left < 140.0 or left > 150.0:
			return _bad("tempo da arena %f" % left)
		_step = 4
		_wait = 0
		return false
	if _step == 4:
		if _wait < 150:
			return false
		# o XP do chefe abriria as cartas de nível (árvore pausada) no meio da limpeza: segura a oferta
		run.set("_offering", true)
		if _idx % 2 == 1:
			# derrota por tempo: a fenda expulsa o jogador e limpa tudo do mesmo jeito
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
		# a fenda solta tudo com queue_free: confere alguns quadros depois de a fase acabar
		if not _seen.has("gone"):
			_seen["gone"] = _wait
		if _wait < int(_seen["gone"]) + 3:
			return false
		if _scene.get_node_or_null("RiftArena") != null:
			return _bad("estadio ficou")
		if rift.get_node_or_null("MoltresIntro") != null:
			return _bad("diretor da cena ficou")
		if get_nodes_in_group("legend").size() != 0:
			return _bad("lendario ficou")
		for node in root.find_children("*", "AudioStreamPlayer", true, false):
			if (node as AudioStreamPlayer).playing and str(node.name).begins_with("Moltres"):
				return _bad("som do Moltres ficou tocando: %s" % node.name)
		if root.find_children("MoltresTorch", "", true, false).size() > 0:
			return _bad("crepitar da tocha ficou")
		if player.global_position.distance_to(_spot) > 60.0:
			return _bad("nao voltou %s" % str(player.global_position))
		if str(run.state) != "playing" or paused:
			return _bad("estado %s pausado %s" % [str(run.state), str(paused)])
		print("MOLTRES_INTRO_OK dex %d%s%s" % [dex, " (cena inteira)" if dex == _full else " (pulada)", " (derrota por tempo)" if _idx % 2 == 1 else " (vitoria)"])
		_scene.queue_free()
		_idx += 1
		if _idx >= _dexes.size():
			print("MOLTRES_INTRO_ALL_OK")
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
