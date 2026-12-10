extends SceneTree

## Morte na fenda: o jogador é expulso e volta vivo (30%), mesmo que apanhe de novo durante a saída.
## Casos: derrubado na luta e atingido durante a expulsão; vitória com golpe tardio; vitória e queda no
## mesmo instante; tempo esgotado com o jogador vivo (a vida não muda).

const LEGEND := 145 # o Zapdos também ganhou arena e entrada (plano 2026-12-11-correcoes-2, item 4): a cena é pulada
const CASES: Array[String] = ["queda", "vitoria", "empate", "tempo"]

var _scene: Node
var _case := 0
var _step := 0
var _wait := 0


func _initialize() -> void:
	root.get_node("RunConfig").mode = "easy"
	root.get_node("SaveGame").set("enabled", false)
	_load()


func _load() -> void:
	paused = false
	if _scene:
		_scene.free()
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_step = 0
	_wait = 0


func _fail(msg: String) -> bool:
	push_error("%s: %s" % [CASES[_case], msg])
	quit(1)
	return true


## Vitória: a Pokébola do lendário (plano 2026-12-09-captura-de-lendarios) abre antes da volta; acelera a cena e
## confirma o resultado quando ela aceitar.
func _confirm_capture(rift: Node) -> void:
	var cap: Node = rift.call("capture")
	var cine: Node = cap.call("cine") if cap != null else null
	if cine == null:
		return
	cine.set("_speed", 40.0)
	if bool(cine.call("can_confirm")):
		var ev := InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.pressed = true
		root.push_input(ev)


func _hit(player: Node) -> void:
	player.set("_hurt_cd", 0.0)
	player.call("hurt", 999999.0, "teste")


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 3000:
		return _fail("tempo do teste esgotado no passo %d" % _step)
	if _wait < 3:
		return false
	var run: Node = _scene.get_node("RunDirector")
	var rift: Node = run.get_node("Rift")
	var player: Node = _scene.get_node("Charmander")
	var kind := CASES[_case]
	if _step == 0:
		rift.call("debug_force", LEGEND)
		_step = 1
		return false
	if _step == 1:
		if str(rift.get("_phase")) != "fight":
			# os quatro lendários da fenda têm cena de entrada: pula (o teste é da morte na luta)
			var intro: Node = rift.call("intro")
			if intro != null and float(intro.call("clock")) > 0.2 and float(intro.call("clock")) < 14.0:
				intro.call("skip")
			return false
		if kind == "queda":
			_hit(player)
		elif kind == "tempo":
			player.set("hp", float(player.get("max_hp")) * 0.8)
			player.set("_hurt_cd", 999.0)
			rift.set("_arena_t", 999.0)
		else:
			if kind == "empate":
				_hit(player)
			for body in get_nodes_in_group("legend"):
				body.set("hp", 0.0)
		_step = 2
		return false
	if _step == 2:
		var phase := str(rift.get("_phase"))
		if phase == "lost" or phase == "won":
			# golpe tardio, com o lendário ou um tiro ainda na arena
			if kind == "queda" or kind == "vitoria":
				_hit(player)
			_step = 3
		return false
	if bool(rift.call("busy")):
		_confirm_capture(rift)
		return false
	var hp := float(player.get("hp"))
	var top := float(player.get("max_hp"))
	if bool(player.get("down")) or hp <= 0.0:
		return _fail("voltou derrubado (hp %.1f)" % hp)
	if str(run.get("state")) != "playing":
		return _fail("estado %s" % str(run.get("state")))
	if kind == "queda" and absf(hp - top * 0.3) > top * 0.05:
		return _fail("hp %.1f, esperado 30%%" % hp)
	if kind == "tempo" and hp < top * 0.75:
		return _fail("perdeu vida no tempo esgotado: %.1f" % hp)
	if bool(player.get("rift_safe")):
		return _fail("proteção ficou ligada")
	# fora da fenda, morrer volta a encerrar a run
	_hit(player)
	if str(run.get("state")) != "over":
		return _fail("morte no mapa não encerrou: %s" % str(run.get("state")))
	print("RIFT_DEATH_OK ", kind)
	_case += 1
	if _case >= CASES.size():
		print("RIFT_DEATH_ALL_OK")
		quit()
		return true
	_load()
	return false
