extends SceneTree

## Entrada do Articuno na fenda ("O Gelo que Respira", docs/plans/2026-12-11-articuno-pixel-art.md).
## Uso: godot --headless --path . -s res://tools/check_articuno_intro.gd [-- --dex=4,25,95,6 --full=4,95]
## Para cada parceiro (pequeno, grande, voador): abre a fenda do Articuno pelo atalho do painel DEV e
## confere a cena em todo quadro (árvore pausada, sem chefe, HUD escondida, tempo da arena parado, Câmara
## Funda no lugar da arena genérica, câmera no zoom da partida e em posição inteira, Articuno e parceiro em
## escala 1). Na cena inteira (--full) confere os marcos do roteiro (gotas, anel do gelo que canta,
## corrente, geada, colunas, batidas, silêncio do HUSH, rachaduras, clarão, lascas, congelado → cor →
## asas, volta rasante); nos outros, pula (Espaço, só debug). Depois confere a luta (Articuno na metade
## norte onde a cena o deixou, controle e câmera de volta com os limites da partida, parceiro sem a luz da
## cena, música, ar da gruta, neve só no oval/feixe, corrente parada, geada fosca, 4 colunas com geada) e
## a limpeza depois da vitória e da derrota por tempo. Não grava o save.

const Cue := preload("res://scripts/articuno_cue.gd")
const Grotto := preload("res://scripts/articuno_grotto.gd")
const Intro := preload("res://scripts/articuno_intro.gd")
const Actor := preload("res://scripts/articuno_actor.gd")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const ARENA_AT := Vector2(1280, 640)
const MARKS: Array[String] = ["drips", "sing", "flowing", "north", "still", "beat1", "beat2", "frost", "hush", "crack1", "crack2", "crack3",
	"burst", "frozen", "color", "wings", "rest", "pass"]

var _dexes: Array[int] = [4, 25, 95, 6]
var _full: Array[int] = [4, 95]
var _idx := 0
var _scene: Node
var _wait := 0
var _step := 0
var _spot := Vector2.ZERO
var _limits := Rect2i()
var _seen: Dictionary = {}
var _fail := false
var _quit_at := 0
var _flow_still := -1.0
var _light0 := 0.0
var _sprite_scale := Vector2.ONE ## escala do sprite do parceiro na partida (a cena não pode esticá-lo)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dex="):
			_dexes.clear()
			for part in arg.substr(6).split(","):
				_dexes.append(int(part))
		elif arg.begins_with("--full="):
			_full.clear()
			for part in arg.substr(7).split(","):
				_full.append(int(part))
	root.get_node("SaveGame").set("enabled", false)
	_check_flash()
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
	_flow_still = -1.0


func _bad(msg: String) -> bool:
	push_error("[dex %d] %s" % [_dexes[_idx], msg])
	_fail = true
	quit(1)
	return true


func _mark(key: String, at: float, t: float) -> bool:
	return t >= at and not _seen.has(key)


## O clarão do estouro: exatamente 2 quadros de tela cheia, depois degraus que só descem.
func _check_flash() -> void:
	var full := 0
	var last := 2.0
	for k in 12:
		var v := float(Intro.flash_at(Cue.BURST + (float(k) + 0.5) * Cue.FRAME))
		if v >= 0.999:
			full += 1
		if v > last:
			_bad("o clarao voltou a subir no quadro %d" % k)
		last = v
	if full != 2:
		_bad("clarao cheio em %d quadros (queria 2)" % full)
	if float(Intro.flash_at(Cue.BURST - 0.5 * Cue.FRAME)) > 0.0:
		_bad("clarao antes do estouro")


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
	var full := _full.has(dex)
	var hud := _scene.get_node("HUD") as CanvasLayer
	var cam := player.get_node("Camera") as Camera2D
	if _step == 0:
		_limits = Rect2i(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top)
		_sprite_scale = (player.get_node("Sprite") as Node2D).scale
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
		var grotto := _scene.get_node_or_null("RiftArena")
		if grotto == null or grotto.get_script() != Grotto:
			return _bad("sem a Camara Funda das Ilhas Espuma")
		var sprite := player.get_node("Sprite") as PmdSprite
		if sprite.dex != dex:
			return _bad("parceiro com dex %d" % sprite.dex)
		var actor: Node2D = grotto.call("actor")
		if cam.zoom != CameraFollow.zoom_for(root.get_visible_rect().size):
			return _bad("camera fora do zoom da partida %s" % str(cam.zoom))
		if cam.global_position != cam.global_position.round():
			return _bad("camera em posicao quebrada %s" % str(cam.global_position))
		if actor.scale != Vector2.ONE or (actor.get_node("Body") as Node2D).scale != Vector2.ONE or sprite.scale != _sprite_scale:
			return _bad("Articuno ou parceiro fora da escala 1")
		if not full:
			if t > 1.0 and t < Cue.END - 0.2:
				intro.call("skip")
			return false
		var local := player.global_position - ARENA_AT
		# o silêncio: nenhum som entre o HUSH e o primeiro estalo da cachoeira
		if t > Cue.HUSH + 0.02 and t < Cue.CRACK[0] - 0.02:
			_seen["hush"] = true
			if bool(intro.call("sounding")):
				return _bad("som tocando no silencio do HUSH (t=%.2f)" % t)
			if float(grotto.call("light")) >= _light0:
				return _bad("a cena nao escureceu no HUSH")
		# cena inteira: os marcos do roteiro
		if _mark("drips", 1.0, t):
			_seen["drips"] = true
			_light0 = float(grotto.call("light"))
			if int(grotto.call("drips_in_air", Cue.DRIPS[0] + 0.2)) < 1:
				return _bad("sem gota caindo no comeco")
			var k := Cue.DRIP_FREEZE
			while k < Cue.END:
				if int(grotto.call("drips_in_air", k)) != 0:
					return _bad("gota pingando depois de congelar (t=%.2f)" % k)
				k += 0.05
			if int(actor.get("mode")) != Actor.MODE_SHADOW or not bool(actor.get("visible_body")):
				return _bad("sem a sombra do Articuno dentro do gelo")
			if int(grotto.call("falls_frame")) != 0:
				return _bad("cachoeira ja rachada no comeco")
		if _mark("sing", Cue.SING + 0.3, t):
			_seen["sing"] = true
			if float(grotto.call("ring_radius")) <= 0.0:
				return _bad("sem o anel do gelo que canta")
			if (grotto.call("ring_center") as Vector2).distance_to(local) > 2.0 or local.distance_to(Grotto.PARTNER_AT) > 2.0:
				return _bad("o anel nao sai dos pes do parceiro (%s, parceiro %s)" % [str(grotto.call("ring_center")), str(local)])
		if _mark("flowing", 6.0, t):
			_seen["flowing"] = true
			if float(grotto.call("current_speed", t)) <= 0.0 or float(grotto.call("current_speed", Cue.CURRENT_STOP.x - 0.1)) <= 0.0:
				return _bad("a corrente nao corre antes de parar")
		if _mark("north", 5.6, t):
			_seen["north"] = true
			if int(grotto.call("pillar_state", 0)) != Grotto.P_FROST or int(grotto.call("pillar_state", 1)) != Grotto.P_FROST:
				return _bad("a geada nao chegou as colunas do norte")
			if int(grotto.call("pillar_state", 2)) != Grotto.P_CLEAN or int(grotto.call("pillar_state", 3)) != Grotto.P_CLEAN:
				return _bad("a geada chegou cedo demais as colunas do sul")
		if _mark("still", Cue.CURRENT_STOP.y + 0.1, t):
			_seen["still"] = true
			_flow_still = float(grotto.get("_flow"))
			if float(grotto.call("current_speed", t)) != 0.0:
				return _bad("a corrente nao parou")
		if _mark("beat1", Cue.HEART[0] + 0.2, t):
			_seen["beat1"] = true
			if int(grotto.call("heart_glow")) != 1:
				return _bad("primeira batida nao acendeu o contorno (%d)" % int(grotto.call("heart_glow")))
		if _mark("beat2", Cue.HEART[1] + 0.2, t):
			_seen["beat2"] = true
			if int(grotto.call("heart_glow")) != 2:
				return _bad("segunda batida nao acendeu o contorno (%d)" % int(grotto.call("heart_glow")))
		if _mark("frost", Cue.FROST_T.y + 0.05, t):
			_seen["frost"] = true
			if float(grotto.get("_flow")) != _flow_still:
				return _bad("a corrente voltou a andar")
			for i in 4:
				if int(grotto.call("pillar_state", i)) != Grotto.P_FROST:
					return _bad("coluna %d sem geada" % i)
			# a geada cobre o lago e o anel: amostras em toda a arena, todas dentro da janela e sem voltar
			for a in 16:
				for r in [60.0, 150.0, 220.0, 300.0, 340.0]:
					var at := Vector2.from_angle(float(a) * TAU / 16.0) * float(r)
					var ft := float(grotto.call("frost_time", at))
					if ft < Cue.FROST_T.x or ft > Cue.FROST_T.y or not bool(grotto.call("frost_reached", at, t)):
						return _bad("geada nao cobriu %s (%.2f)" % [str(at), ft])
					if bool(grotto.call("frost_reached", at, ft - 0.05)) or not bool(grotto.call("frost_reached", at, ft + 5.0)):
						return _bad("geada voltou em %s" % str(at))
		for i in 3:
			if _mark("crack%d" % (i + 1), Cue.CRACK[i] + 0.05, t):
				_seen["crack%d" % (i + 1)] = true
				if int(grotto.call("falls_frame")) != i + 1:
					return _bad("rachadura %d: quadro %d da cachoeira" % [i + 1, int(grotto.call("falls_frame"))])
		if _mark("burst", Cue.BURST + 0.03, t):
			_seen["burst"] = true
			if int(grotto.call("falls_frame")) != 4:
				return _bad("a cachoeira nao abriu")
		if _mark("frozen", 10.45, t):
			_seen["frozen"] = true
			if int(actor.get("mode")) != Actor.MODE_FROZEN or not bool(actor.get("visible_body")):
				return _bad("Articuno nao esta congelado em 10,45 (modo %d)" % int(actor.get("mode")))
		if _mark("color", Cue.THAW.y, t):
			_seen["color"] = true
			if int(actor.get("mode")) != Actor.MODE_COLOR:
				return _bad("a cor nao voltou inteira em 11,15 (modo %d)" % int(actor.get("mode")))
		if _mark("wings", Cue.WINGS + 0.04, t):
			_seen["wings"] = true
			if str(actor.get("anim")) != "Charge":
				return _bad("sem asas abertas (%s)" % str(actor.get("anim")))
		if _mark("rest", Cue.SHARD_REST, t):
			_seen["rest"] = true
			if int(grotto.call("shards_in_arena", t)) != Grotto.N_BURST:
				return _bad("lascas dentro da arena: %d" % int(grotto.call("shards_in_arena", t)))
			if bool(grotto.call("shards_moving", t)):
				return _bad("lascas ainda se mexendo em SHARD_REST")
			if int(grotto.call("shards_in_arena", Cue.SHARD_LAND.x - 0.02)) != 0 or not bool(grotto.call("shards_moving", Cue.SHARD_LAND.y + 0.05)):
				return _bad("as lascas nao voaram e deslizaram")
		if _mark("pass", Cue.PASS, t):
			_seen["pass"] = true
			var feet: Vector2 = actor.get("feet")
			if feet.distance_to(Grotto.PARTNER_AT) > 40.0:
				return _bad("a volta nao passou sobre o parceiro (%s)" % str(feet))
			var end: Vector3 = grotto.call("lap_at", Cue.END)
			if Vector2(end.x, end.y).distance_to(Grotto.ARTICUNO_END) > 0.5:
				return _bad("a volta nao termina em ARTICUNO_END (%s)" % str(end))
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
		if _wait <= 4 and boss.global_position.distance_to(ARENA_AT + Grotto.ARTICUNO_END) > 40.0:
			return _bad("Articuno nao nasceu onde a cena o deixou %s" % str(boss.global_position))
		if cam.top_level or cam.position != Vector2.ZERO:
			return _bad("camera nao voltou")
		if Rect2i(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top) != _limits:
			return _bad("limites da camera nao voltaram")
		var sprite := player.get_node("Sprite") as PmdSprite
		if absf(sprite.rotation) > 0.0001:
			return _bad("parceiro ficou inclinado")
		var grotto := _scene.get_node_or_null("RiftArena")
		if not bool(grotto.call("music_playing")):
			return _bad("musica nao tocou")
		if not bool(grotto.call("room_playing")):
			return _bad("o ar da gruta nao tocou na luta")
		if float(grotto.call("snow_density")) != Grotto.SNOW_FIGHT or float(grotto.call("snow_spread")) != 0.0:
			return _bad("neve da luta fora do oval/feixe (%f, %f)" % [float(grotto.call("snow_density")), float(grotto.call("snow_spread"))])
		if float(grotto.call("current_speed", float(grotto.get("t")))) != 0.0:
			return _bad("corrente andando na luta")
		if not bool(grotto.call("frost_settled")):
			return _bad("geada nao assentou")
		if _scene.get_node_or_null("ArticunoPillars") == null:
			return _bad("sem as colunas no mundo")
		for i in 4:
			if int(grotto.call("pillar_state", i)) != Grotto.P_FROST:
				return _bad("coluna %d fora do estado com geada na luta" % i)
		if bool((grotto.call("actor") as Node).get("visible_body")):
			return _bad("o Articuno da cena ficou visivel na luta")
		if sprite.self_modulate != Color.WHITE:
			return _bad("parceiro ficou com a luz da cena")
		if full:
			for key in MARKS:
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
			return _bad("gruta ficou")
		if _scene.get_node_or_null("ArticunoPillars") != null:
			return _bad("colunas ficaram")
		if rift.get_node_or_null("ArticunoIntro") != null:
			return _bad("diretor da cena ficou")
		if get_nodes_in_group("legend").size() != 0:
			return _bad("lendario ficou")
		for node in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer2D", true, false):
			if bool(node.get("playing")) and str(node.name).begins_with("Articuno"):
				return _bad("som do Articuno ficou tocando: %s" % node.name)
		if player.global_position.distance_to(_spot) > 60.0:
			return _bad("nao voltou %s" % str(player.global_position))
		if str(run.state) != "playing" or paused:
			return _bad("estado %s pausado %s" % [str(run.state), str(paused)])
		print("ARTICUNO_INTRO_OK dex %d%s%s" % [dex, " (cena inteira)" if full else " (pulada)", " (derrota por tempo)" if _idx % 2 == 1 else " (vitoria)"])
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
