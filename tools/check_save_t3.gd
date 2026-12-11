extends SceneTree

## Pagamento do fim da run (plano persistencia, T3): fórmulas de js/game.js applyPayout,
## chefe contado pelo grupo "boss", ticket de quem passa de 60 s, recorde, painel e um
## pagamento só por run.

const FILE := "user://save_check3.json"
const SIDES: Array[String] = ["user://save_check3.json", "user://save_check3.tmp.json", "user://save_check3.bak.json", "user://save_check3.bad.json"]

var _scene: Node
var _step := 0
var _wait := 0

func _initialize() -> void:
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	var run: Node = _scene.get_node("RunDirector")
	match _step:
		0:
			_clean()
			save.set("path", FILE)
			save.set("enabled", true)
			save.call("load_file")
			# Conquistas que esta run alcança já ganhas: o teste mede só o pagamento da run
			# (Diário, plano diario-missoes T2, paga own1 e boss1 sozinho no fim).
			(save.call("data") as Dictionary)["ach"] = {"own1": 1, "boss1": 1}
			cfg.tickets = 0
			# Normal: × 1 nas moedas e 1 ticket por sobreviver (data/difficulty.json; o Fácil paga menos, plano dificuldades).
			cfg.mode = "normal"
			# Um chefe de marco de verdade, derrotado: conta 1 chefe e 1 abate.
			run.call("_spawn_milestone", (run.get("_MARKS") as Array)[0])
			var boss: Node = get_first_node_in_group_safe("milestone")
			if boss == null:
				return _fail("chefe nao nasceu")
			boss.call("hurt", 999999.0, "teste")
			if int(run.bosses) != 1:
				return _fail("chefe nao contou: %d" % int(run.bosses))
			run.time = 125.4
			run.level = 12
			run.kills = 333
			run.player_fell()
			_step = 1
			_wait = 0
		1:
			run._process(1.4)
			# floor(125 / 5) + floor(333 * 0.25) + 1 * 80 = 25 + 83 + 80 = 188
			var data: Dictionary = save.call("data")
			var stats: Dictionary = data["stats"]
			if int(data["coins"]) != 500 + 188 or int(stats["coinsEarned"]) != 188:
				return _fail("moedas %s" % str(data["coins"]))
			if int(stats["runs"]) != 1 or int(stats["totalKills"]) != 333 or int(stats["bestTime"]) != 125 or int(stats["bestLevel"]) != 12:
				return _fail("estatisticas %s" % str(stats))
			if int(cfg.tickets) != 1:
				return _fail("ticket de 60 s: %d" % int(cfg.tickets))
			var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
			if not (disk is Dictionary) or int(disk["coins"]) != 688 or int(disk["tickets"]["t1"]) != 1:
				return _fail("disco nao recebeu o pagamento")
			var panel := str(_scene.get_node("RunEnd").call("reward_text"))
			if not panel.contains("+188 moedas") or not panel.contains("recorde") or not panel.contains("+1 ticket"):
				return _fail("painel: %s" % panel)
			# Mostrar o painel de novo não paga de novo.
			run.call("_show_end")
			if int(save.call("stat", "runs")) != 1:
				return _fail("pagou duas vezes")
			# Run curta e pior: sem recorde nem ticket; melhor tempo e nível ficam.
			var short: Dictionary = save.call("record_run", 42.0, 3, 10, 0)
			if bool(short["record"]) or int(short["ticket"]) != 0 or int(short["coins"]) != 8 + 2:
				return _fail("run curta %s" % str(short))
			if int(save.call("stat", "bestTime")) != 125 or int(save.call("stat", "bestLevel")) != 12:
				return _fail("recorde baixou")
			_clean()
			save.set("enabled", false)
			print("SAVE_T3_OK")
			quit()
			return true
	return false

func get_first_node_in_group_safe(group: String) -> Node:
	var list := get_nodes_in_group(group)
	return list[0] if not list.is_empty() else null

func _clean() -> void:
	for f in SIDES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

func _fail(msg: String) -> bool:
	push_error(msg)
	_clean()
	quit(1)
	return true
