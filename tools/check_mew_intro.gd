extends SceneTree

## Entrada do Mew na fenda (docs/plans/2026-12-04-mew-jogo-da-imitacao.md).
## Uso: godot --headless --fixed-fps 60 --path . -s res://tools/check_mew_intro.gd [-- --dex=4,25,92 --full=4]
## Para cada parceiro: abre a fenda do Mew pelo atalho do painel DEV, confere a cena (árvore pausada,
## sem chefe, HUD escondida, tempo da arena parado, cópia com a folha e o material do parceiro,
## jardim no lugar da arena genérica), deixa a cena correr inteira (--full) ou pula, confere a luta
## (Mew no norte, controle de volta, música) e a limpeza depois da vitória. Não grava o save.

const Cue := preload("res://scripts/mew_cue.gd")
const Garden := preload("res://scripts/mew_garden.gd")
const ARENA_AT := Vector2(1280, 640)

var _dexes: Array[int] = [4, 25, 92]
var _full := 4
var _idx := 0
var _scene: Node
var _wait := 0
var _step := 0
var _spot := Vector2.ZERO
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


func _process(_delta: float) -> bool:
	if _fail:
		return true
	_wait += 1
	if _step == 7:
		# o servidor de áudio solta a música parada na próxima mixagem, que roda em tempo real (e o
		# --fixed-fps faz os quadros voarem): espera meio segundo de relógio antes de sair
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
	if OS.get_environment("MEW_DEBUG") != "" and _wait % 60 == 0:
		print("dbg step %d wait %d phase %s state %s" % [_step, _wait, str(rift.call("phase")), str(run.state)])
	if _step == 0:
		run.call("debug_mew_rift")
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
		if OS.get_environment("MEW_DEBUG") != "" and _wait % 60 == 0:
			print("dbg t %f" % t)
		if not paused:
			return _bad("arvore solta durante a cena")
		if get_nodes_in_group("legend").size() != 0:
			return _bad("chefe durante a cena")
		if hud.visible:
			return _bad("HUD visivel na cena")
		if float(rift.call("arena_left")) != -1.0:
			return _bad("tempo da arena correndo na cena")
		var garden := _scene.get_node_or_null("RiftArena")
		if garden == null or garden.get_script() != Garden:
			return _bad("sem o Jardim das Pegadas")
		var actor: Node = garden.call("actor")
		var sprite := player.get_node("Sprite") as PmdSprite
		if not _seen.has("copy"):
			_seen["copy"] = true
			var mine := load("res://assets/pokemon/%d/Idle.png" % dex) if dex != 4 else load("res://assets/pokemon/4/Idle.png")
			var copy_tex: Texture2D = actor.call("copy_texture", "Idle")
			if copy_tex == null or copy_tex.resource_path != (mine as Texture2D).resource_path:
				return _bad("copia com outra folha %s" % (copy_tex.resource_path if copy_tex else "nula"))
			if (actor.get_node("Copy") as CanvasItem).material != sprite.material:
				return _bad("copia sem o material do parceiro")
			if sprite.dex != dex:
				return _bad("parceiro com dex %d" % sprite.dex)
		if dex != _full:
			if t > 1.0 and t < Cue.END - 0.2:
				# Pelo caminho do jogador (Enter), não por skip(): a tecla tem de chegar à cena, não à pausa.
				var key := InputEventKey.new()
				key.keycode = KEY_ENTER
				key.physical_keycode = KEY_ENTER
				key.pressed = true
				root.push_input(key)
				if float(intro.get("_skip_to")) < 0.0:
					return _bad("Enter nao pulou a entrada")
			return false
		# cena inteira: confere alguns marcos do roteiro
		if t > 2.0 and t < 2.1 and int(actor.get("mode")) != 1:
			return _bad("sem a copia atras do cristal")
		if t > 5.0 and t < 5.1 and player.global_position.distance_to(ARENA_AT + Vector2(0, 100)) > 2.0:
			return _bad("parceiro fora do lugar %s" % str(player.global_position))
		if t > 8.8 and t < 8.9:
			var lifted := float((garden.get("_bz") as PackedFloat32Array)[0])
			if lifted < 100.0:
				return _bad("o maior bloco nao subiu (%f)" % lifted)
			_seen["lifted"] = true
		if t > 10.8 and t < 10.9 and int(actor.get("mode")) != 2:
			return _bad("o Mew nao apareceu")
		if t > 12.6 and t < 12.7:
			var down := float((garden.get("_bz") as PackedFloat32Array)[0])
			if down > 0.01:
				return _bad("blocos nao encaixaram")
			_seen["landed"] = true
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
		if int(boss.get("dex")) != 151:
			return _bad("lendario %s" % str(boss.get("dex")))
		if boss.global_position.y > ARENA_AT.y - 40.0:
			return _bad("Mew fora da metade norte %s" % str(boss.global_position))
		var cam := player.get_node("Camera") as Camera2D
		if cam.top_level or cam.position != Vector2.ZERO:
			return _bad("camera nao voltou")
		var sprite := player.get_node("Sprite") as PmdSprite
		if absf(sprite.rotation) > 0.0001:
			return _bad("parceiro ficou inclinado")
		var garden := _scene.get_node_or_null("RiftArena")
		if not bool(garden.call("music_playing")):
			return _bad("musica nao tocou")
		if dex == _full and not (_seen.has("lifted") and _seen.has("landed")):
			return _bad("marcos da cena nao conferidos")
		var left := float(rift.call("arena_left"))
		if left < 140.0 or left > 150.0:
			return _bad("tempo da arena %f" % left)
		_step = 4
		_wait = 0
		return false
	if _step == 4:
		# espera a última folha e o nome sumirem, vence a luta
		if _wait < 120:
			return false
		# o XP do chefe abriria as cartas de nível (árvore pausada) depois da captura do lendário: segura a oferta
		_scene.get_node("RunDirector").set("_offering", true)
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
		if _scene.get_node_or_null("RiftArena") != null or _scene.get_node_or_null("MewProps") != null:
			if _wait < 3:
				return false
			return _bad("jardim ficou")
		if rift.get_node_or_null("MewIntro") != null:
			return _bad("diretor da cena ficou")
		if get_nodes_in_group("legend").size() != 0:
			return _bad("lendario ficou")
		for node in root.find_children("*", "AudioStreamPlayer", true, false):
			if (node as AudioStreamPlayer).playing and str(node.name).begins_with("Mew"):
				return _bad("som do Mew ficou tocando: %s" % node.name)
		if player.global_position.distance_to(_spot) > 60.0:
			return _bad("nao voltou %s" % str(player.global_position))
		if str(run.state) != "playing" or paused:
			return _bad("estado %s pausado %s" % [str(run.state), str(paused)])
		print("MEW_INTRO_OK dex %d%s%s" % [dex, " (cena inteira)" if dex == _full else "", " (derrota por tempo)" if _idx % 2 == 1 else " (vitoria)"])
		_scene.queue_free()
		_idx += 1
		if _idx >= _dexes.size():
			print("MEW_INTRO_ALL_OK")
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
