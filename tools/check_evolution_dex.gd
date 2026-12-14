extends SceneTree

## A evolução do jogador na run entra na Pokédex (vista), continua depois de reabrir o save e vai para a conta na seção
## `seen`, sem mexer em `owned` (o servidor recusaria). Plano 2026-12-14-evolucao-dex-e-login-salvo.
## Uso: godot --headless --path . --script res://tools/check_evolution_dex.gd

class CaptureSync extends "res://scripts/online/progress_sync.gd":
	static var bodies: Array[String] = []
	func _post(body: String) -> void:
		bodies.append(body)
		# Confirma, para a fila andar.
		var reply := JSON.stringify({"status": "saved", "revision": revision + 1}).to_utf8_buffer()
		_received.call_deferred(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), reply)


const PATH := "user://evolution_dex_test.json"

var _scene: Node
var _wait := 0
var _step := 0


func _initialize() -> void:
	_setup.call_deferred()


## Depois do _ready dos autoloads.
func _setup() -> void:
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	DirAccess.remove_absolute(PATH)
	save.path = PATH
	save.enabled = true
	save.load_file()
	root.get_node("OnlineAuth").user_id = "check"
	save._sync_script = CaptureSync
	var state: Dictionary = save.new_save()
	save.apply_online(state, {}, 1)
	cfg.dex = 4
	cfg.mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_wait += 1
	if _scene == null or _wait < 3:
		return false
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	var run: Node = _scene.get_node("RunDirector")
	match _step:
		0:
			if cfg.knows(5):
				return _fail("Charmeleon já conhecido antes de evoluir")
			if not bool(run.call("debug_evolve")):
				return _fail("não evoluiu")
			_step = 1
		1:
			if str(run.state) == "evolve" and _wait < 2000:
				return false
			if not cfg.seen.has(5) or cfg.owns(5):
				return _fail("esperado só visto: seen %s owned %s" % [cfg.seen, cfg.owned])
			_step = 2
			_wait = 0
		2:
			# A fila da conta espera 0,25 s antes de enviar.
			var sent := false
			for body: String in CaptureSync.bodies:
				var changes: Dictionary = JSON.parse_string(body).changes
				if changes.get("owned", {}).has("5"):
					return _fail("mandou a forma nova em owned")
				sent = sent or changes.get("seen", {}).has("5")
			if not sent:
				return _fail("Charmeleon não foi para a conta") if _wait > 600 else false
			# Reabrir o jogo: o que foi gravado volta para o RunConfig.
			var document: Dictionary = save.data().duplicate(true)
			save.disconnect_online()
			save.enabled = true
			save._data = document
			if not save.save_file():
				return _fail("não gravou")
			cfg.seen.clear()
			save.load_file()
			if not cfg.seen.has(5):
				return _fail("sumiu ao reabrir")
			DirAccess.remove_absolute(PATH)
			print("EVOLUTION_DEX_OK")
			quit()
			return true
	return false


func _fail(reason: String) -> bool:
	push_error(reason)
	quit(1)
	return true
