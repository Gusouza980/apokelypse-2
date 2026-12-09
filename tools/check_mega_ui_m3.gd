extends SceneTree

## Megaevolução, cinemática e HUD (plano 2026-12-08-megaevolucao, M3). Duas runs com Charizard e a Charizardita X:
## A) o anel da HUD aparece; o clique dispara; a árvore pausa no estado "mega"; a cena vai até o fim; become_mega uma
##    vez; clarões ≤ 80% e ≤ 3 por segundo; câmera, sprite e HUD voltam; árvore despausada; anel some; aura ligada.
## B) a tecla da ação (F) dispara; um toque antes de 0,4 s não pula; dois toques pulam; a forma troca uma vez e o jogo volta.
## Precisa de --fixed-fps 60 (tools/run_checks.sh, FIXED).

var _scene: Node
var _frames := 0
var _fail := ""
var _phase := "boot"
var _evolved := 0
var _zoom0 := Vector2.ONE
var _wait := 0
var _skip_frames := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _process(_delta: float) -> bool:
	if _fail != "":
		return _end()
	_frames += 1
	if _frames > 4000:
		_check(false, "tempo esgotado na fase %s" % _phase)
		return _end()
	match _phase:
		"boot":
			root.get_node("SaveGame").call("use_memory_defaults")
			var M := load("res://scripts/mega_evo.gd")
			M.call("ensure")
			M.call("add", 6, "c", 2)
			M.call("equip", 4, 6, "c")
			root.get_node("SaveGame").call("data")["pbond"]["4"] = 15000.0
			_new_scene()
			_phase = "arm_a"
		"arm_a":
			if _arm():
				_phase = "ring_a"
				_wait = 0
		"ring_a":
			_wait += 1
			var ring := _ring()
			_check(ring != null, "sem peça Mega na HUD")
			if ring != null and bool(ring.call("shown")):
				# clique no anel
				var mr := _mr()
				_check(bool(mr.call("is_ready")), "pronto")
				var cam := root.get_viewport().get_camera_2d()
				_zoom0 = cam.zoom
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = Vector2(46, 56)
				ring.call("_gui_input", click)
				var cine := _cine()
				_check(cine != null and bool(cine.call("running")), "a cena não começou pelo clique")
				_check(paused, "árvore não pausou")
				_check(str(_run().get("state")) == "mega", "estado %s" % _run().get("state"))
				_check(not (_player().get("body_sprite") as CanvasItem).visible, "sprite do jogo escondido")
				_phase = "play_a"
			elif _wait > 60:
				_check(false, "anel não apareceu")
		"play_a":
			var cine := _cine()
			var t := float(cine.call("clock"))
			if t > 3.0 and t < 3.1:
				_check(paused and _player().get("species") == 6 and not bool(_mr().get("is_mega")), "antes do clarão ainda normal e pausado")
				var cam := root.get_viewport().get_camera_2d()
				_check(cam.zoom.x > _zoom0.x * 1.2, "zoom da câmera %s" % cam.zoom)
				_check(not (_ring() as CanvasItem).is_visible_in_tree(), "HUD escondida na cena")
			if bool(cine.call("running")):
				_check(_evolved <= 1, "become_mega mais de uma vez")
				return false
			_after_cine("A", cine)
			_check(float(cine.get("t")) >= 10.0, "a cena A terminou cedo (%.2f)" % float(cine.get("t")))
			var flashes: PackedFloat32Array = cine.get("flash_times")
			_check(float(cine.get("flash_peak")) <= 0.8 + 1e-4 and float(cine.get("flash_peak")) > 0.5, "pico do clarão %.2f" % float(cine.get("flash_peak")))
			for i in flashes.size():
				var n := 0
				for j in flashes.size():
					if flashes[j] >= flashes[i] and flashes[j] - flashes[i] < 1.0:
						n += 1
				_check(n <= 3, "mais de 3 clarões em 1 s")
			_check(root.get_viewport().get_camera_2d().zoom.is_equal_approx(_zoom0), "zoom não voltou")
			_check(_player().get_node_or_null("MegaAura") != null and (_player().get_node("MegaAura") as CanvasItem).visible, "aura")
			# B: run nova, dispara pela tecla e pula com dois toques
			_scene.queue_free()
			_scene = null
			_phase = "reload_b"
		"reload_b":
			_new_scene()
			_evolved = 0
			_phase = "arm_b"
		"arm_b":
			if _arm():
				_phase = "key_b"
				_wait = 0
		"key_b":
			_wait += 1
			if _wait < 20:
				return false
			_check(bool(_mr().call("is_ready")), "B pronto")
			_key(KEY_F)
			_check(_cine() != null and bool(_cine().call("running")), "a tecla F não disparou")
			_phase = "early_b"
			_wait = 0
		"early_b":
			_wait += 1
			if _wait == 6:
				_key(KEY_SPACE) ## antes de 0,4 s: ignorado
				_key(KEY_SPACE)
				_check(bool(_cine().call("running")), "pulou antes de 0,4 s")
			if _wait == 60:
				_key(KEY_SPACE)
				_check(bool(_cine().call("running")) and paused, "um toque só não pula")
			if _wait == 70:
				_key(KEY_SPACE)
				_phase = "skipped_b"
		"skipped_b":
			var cine := _cine()
			_check(not bool(cine.call("running")), "dois toques não pularam")
			_check(float(cine.get("t")) < 2.0, "pulou tarde")
			_after_cine("B", cine)
			return _end()
	return false


func _end() -> bool:
	print("ERROR: %s" % _fail if _fail != "" else "MEGA_UI_M3_OK")
	quit(1 if _fail != "" else 0)
	return true


func _new_scene() -> void:
	var cfg := root.get_node("RunConfig")
	cfg.dex = 6
	cfg.mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


## Arma a mega (pulseira, 100 abates); true quando a MegaRun existe.
func _arm() -> bool:
	var p := _player()
	if p == null or p.get_node_or_null("MegaRun") == null or _frames < 4:
		return false
	(p as Node2D).set("dev_god", true)
	p.get("perks").set("mega_bracelet", true)
	_mr().set("kills", 100)
	if not _mr().is_connected("megaevolved", _on_evolved):
		_mr().connect("megaevolved", _on_evolved)
	return true


func _on_evolved() -> void:
	_evolved += 1


func _after_cine(tag: String, cine: Node) -> void:
	_check(int(cine.get("swaps")) == 1 and _evolved == 1, "%s: become_mega %d/%d vezes" % [tag, int(cine.get("swaps")), _evolved])
	_check(bool(_mr().get("is_mega")), "%s: não ficou mega" % tag)
	_check(not paused, "%s: árvore continuou pausada" % tag)
	_check(str(_run().get("state")) == "playing", "%s: estado %s" % [tag, _run().get("state")])
	var spr := _player().get("body_sprite") as PmdSprite
	_check(spr.visible and spr.mega, "%s: sprite mega visível" % tag)
	_check(not bool(_ring().call("shown")) and not (_ring() as CanvasItem).visible, "%s: anel não sumiu" % tag)
	_check((_scene.get_node("HUD") as CanvasLayer).visible, "%s: HUD não voltou" % tag)
	_check(not bool(_mr().call("trigger")), "%s: disparou de novo" % tag)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)


func _player() -> Node:
	return get_first_node_in_group("player")


func _mr() -> Node:
	return _player().get_node("MegaRun")


func _run() -> Node:
	return get_first_node_in_group("run")


func _cine() -> Node:
	return get_first_node_in_group("mega_cine")


func _ring() -> Control:
	var hud := _scene.get_node_or_null("HUD")
	return hud.call("piece", "Mega") as Control if hud else null
