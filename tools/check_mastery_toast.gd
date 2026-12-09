extends SceneTree

## Aviso de medalha de maestria na run (plano 2026-12-09-maestria, "Ajustes pós-aprovação", B).
## Uso: godot --headless --path . --script res://tools/check_mastery_toast.gd
## Confere, com Bulbasaur (Planta/Veneno) e 1495 abates guardados na linha:
## - os limiares da run (Mastery.run_goals) batem com o que o end_run dá de verdade para os mesmos abates;
## - abaixo do limiar, nada; ao passar, "Medalha de Planta!" + "Maestria Nv. 1 · garantida ao fim da run", sem pausar
##   a árvore e sem mexer no save (a medalha só sai no fim da run); dois limiares de uma vez entram em fila, e o
##   secundário diz "secundário";
## - a placa fica dentro da tela e abaixo do clima/objetos/bolsa (canto de cima à direita) nos 3 tamanhos de HUD.

const TEST_FILE := "user://check_mastery_toast.cfg"
const SCALES: Array[float] = [1.0, 0.8, 0.64]

var _scene: Node
var _frame := 0
var _hud: Node
var _run: Node
var _piece: Control
var _stage := 0
var _wait := 0
var _seen: Array[String] = []
var _t0 := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var store: Node = root.get_node("GameSettings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	store.set("path", TEST_FILE)
	store.call("load_file")
	root.get_node("RunConfig").dex = 1


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.size = Vector2i(1280, 720)
		var sg: Node = root.get_node("SaveGame")
		sg.call("use_memory_defaults")
		var save: Dictionary = sg.call("data")
		save["pmastery"] = {"1": {"kills": 1495, "done": 0, "doneSec": 0, "pm": [], "sm": []}}
		save["pmasteryXp"] = {}
		save["pmasteryOver"] = {}
		root.get_node("RunConfig").dex = 1
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame < 6:
		return false
	if _hud == null:
		var horde := get_first_node_in_group("horde")
		if horde:
			horde.set_physics_process(false)
			horde.set_process(false)
		(_scene.get_node("Charmander") as Node).set("dev_god", true)
		_hud = _scene.get_node("HUD")
		_run = _scene.get_node("RunDirector")
		_piece = _hud.call("piece", "Medal") as Control
		if _piece == null:
			return _fail("peça Medal não está no registro do SliceHud")
		_run.set("kills", 0)
		return false
	return _step()


func _step() -> bool:
	_wait += 1
	match _stage:
		0:
			var goals: Array = _piece.call("goals")
			# Planta 1500 (falta 5), Planta 3000 e Veneno 3000 (faltam 1505; o principal primeiro), Planta 6000, Veneno 6000, 12000.
			var want := [[5, false, 1], [1505, false, 2], [1505, true, 1], [4505, false, 3], [4505, true, 2], [10505, true, 3]]
			if goals.size() != want.size():
				return _fail("limiares: %s" % str(goals))
			for i in want.size():
				var g: Dictionary = goals[i]
				if int(g["gain"]) != int(want[i][0]) or bool(g["sec"]) != bool(want[i][1]) or int(g["lv"]) != int(want[i][2]):
					return _fail("limiar %d: %s (esperado %s)" % [i, str(g), str(want[i])])
			# O mesmo que o end_run dá: com 1505 abates da run, 2 medalhas de Planta e 1 de Veneno (numa cópia do save).
			var copy: Dictionary = (root.get_node("SaveGame").call("data") as Dictionary).duplicate(true)
			var res := Mastery.end_run_in(copy, 1, 1505)
			var pm := (((copy["pmastery"] as Dictionary)["1"] as Dictionary)["pm"] as Array).size()
			var sm := (((copy["pmastery"] as Dictionary)["1"] as Dictionary)["sm"] as Array).size()
			if pm != 2 or sm != 1 or (res["medals"] as Array).size() != 3:
				return _fail("end_run com 1505: %d / %d medalhas (2 / 1)" % [pm, sm])
			_run.set("kills", 4)
			_stage = 1
			_wait = 0
		1:
			if _wait < 5:
				return false
			if str(_piece.call("shown_title")) != "" or _piece.visible:
				return _fail("aviso antes do limiar: %s" % _piece.call("shown_title"))
			_run.set("kills", 5)
			_stage = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			var t := str(_piece.call("shown_title"))
			var s := str(_piece.call("shown_sub"))
			if t != "Medalha de Planta!" or s != "Maestria Nv. 1 · garantida ao fim da run":
				return _fail("aviso: '%s' / '%s'" % [t, s])
			if paused:
				return _fail("o aviso pausou a árvore")
			if Mastery.medals(1) != Vector2i.ZERO:
				return _fail("a medalha saiu antes do fim da run: %s" % str(Mastery.medals(1)))
			var err := _layout()
			if err != "":
				return _fail(err)
			_run.set("kills", 1505)
			_stage = 3
			_wait = 0
		3:
			var t := str(_piece.call("shown_title"))
			if t != "" and (_seen.is_empty() or _seen.back() != t or int(_piece.get("shown")) > _seen.size()):
				if int(_piece.get("shown")) > _seen.size():
					_seen.append(t)
			var done := int(_piece.get("shown")) >= 3 and not _piece.visible
			if _wait == 1:
				_t0 = Time.get_ticks_msec()
			if not done and Time.get_ticks_msec() - _t0 < 30000:
				return false
			if _seen != ["Medalha de Planta!", "Medalha de Planta!", "Medalha de Veneno · secundário"]:
				return _fail("avisos em fila: %s (Planta, Planta, Veneno secundário)" % str(_seen))
			print("MASTERY_TOAST_OK")
			quit()
			return true
	return false


## A placa cabe na tela e fica abaixo das peças do canto de cima à direita, nos 3 tamanhos.
func _layout() -> String:
	var store: Node = root.get_node("GameSettings")
	var view := Rect2(Vector2.ZERO, Vector2(root.size))
	for i in SCALES.size():
		store.call("set_hud_size", ["large", "normal", "small"][i])
		var r := _piece.get_rect()
		var k := float(_hud.call("hud_scale"))
		if not is_equal_approx(k, SCALES[i]):
			return "escala %s (%s)" % [k, SCALES[i]]
		var sr := Rect2(r.position * k, r.size * k)
		if not view.encloses(sr):
			return "fora da tela no tamanho %s: %s" % [k, str(sr)]
		for name: String in ["Actives", "Held", "Weather", "PartnerCard", "Clock", "Bosses", "Power", "Allies", "Mega"]:
			var other := _hud.call("piece", name) as Control
			if other == null or not other.visible:
				continue
			var o := other.get_rect()
			if o.size.x >= _hud.call("view_size").x * 0.9:
				continue # peça de tela cheia (desenha só uma parte)
			if o.intersects(r):
				return "sobrepõe %s no tamanho %s: %s × %s" % [name, k, str(r), str(o)]
		# Abaixo do clima (150 + 44), mesmo quando o clima não está na tela.
		if r.position.y < 194.0:
			return "acima do clima: %s" % str(r)
	store.call("set_hud_size", "large")
	return ""
