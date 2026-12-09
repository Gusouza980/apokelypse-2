extends SceneTree

## Clima, peças ligadas (plano 2026-12-08-clima, W2): pedras do clima, Rocha do Clima, `wx` dos potenciadores, Tempestade de Areia.

var _scene: Node
var _frames := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 1e-3


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	_run()
	print("ERROR: %s" % _fail if _fail != "" else "WEATHER_W2_OK")
	quit(1 if _fail != "" else 0)
	return true


func _run() -> void:
	var W := load("res://scripts/weather.gd")
	var A := load("res://scripts/active_items.gd")
	var H := load("res://scripts/held_items.gd")
	var p := get_first_node_in_group("player")
	var bag := p.get_node("ActiveBag")
	W.call("clear")
	# As 4 pedras forçam 45 s do clima certo.
	for pair: Array in [["rock_sun", "sun"], ["rock_rain", "rain"], ["rock_sand", "sand"], ["rock_snow", "snow"]]:
		var idx: int = A.call("index_of", pair[0])
		_check(idx >= 0, "pedra %s no port" % pair[0])
		var sl: Array = bag.get("slots")
		sl[0] = idx
		W.call("clear")
		_check(bool(bag.call("use", 0)), "usou %s" % pair[0])
		_check(W.get("kind") == pair[1] and absf(float(W.get("dur")) - 45.0) < 0.01, "%s força %s por 45 s (%s %s)" % [pair[0], pair[1], W.get("kind"), W.get("dur")])
	W.call("clear")
	# Rocha do Clima: +20% de dano com clima, imune a areia e neve.
	var held := p.get_node("HeldBag")
	var C := root.get_node("Combat")
	var base: float = C.call("attack_mul", 0, "normal")
	held.call("offer", H.call("index_of", "weatherrock"))
	_check(_near(float(C.call("attack_mul", 0, "normal")) / base, 1.0), "Rocha sem clima não muda o dano")
	W.call("start", "sand", 60.0, true)
	_check(_near(float(C.call("attack_mul", 0, "normal")) / base, 1.2), "Rocha com clima ×1,2 (%s)" % (float(C.call("attack_mul", 0, "normal")) / base))
	_check(bool(p.get("weather_immune")), "imune ao dano de areia e neve")
	p.set("hp", float(p.get("max_hp")))
	get_first_node_in_group("run").get_node("Weather").call("_chip")
	_check(_near(float(p.get("hp")), float(p.get("max_hp"))), "areia não fere com a Rocha")
	W.call("clear")
	# `wx` dos potenciadores: Sol Matinal (Fogo) regenera ×1,25 no sol.
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var buffs: Object = p.get("buffs")
	buffs.call("clear")
	buffs.call("cast", moves["morning-sun"], 1.0)
	var regen0: float = buffs.get("regen_add")
	W.call("start", "sun", 60.0, true)
	buffs.call("tick", 0.01)
	_check(_near(float(buffs.get("regen_add")) / regen0, 1.25), "Sol Matinal ×1,25 no sol (%s / %s)" % [buffs.get("regen_add"), regen0])
	W.call("clear")
	buffs.call("tick", 0.01)
	_check(_near(float(buffs.get("regen_add")), regen0), "volta ao normal sem clima")
	# Tempestade de Areia põe o clima e não soma atributos.
	buffs.call("clear")
	buffs.call("cast", moves["sandstorm-ground"], 1.0)
	_check(W.get("kind") == "sand" and absf(float(W.get("dur")) - 20.0) < 0.01, "Tempestade de Areia põe areia por 20 s")
	_check(int(buffs.call("total_stacks")) == 0, "não vira potenciador")
	buffs.call("cast", moves["sandstorm-ground"], 1.0)
	_check(W.get("kind") == "sand", "lançar de novo alarga o mesmo clima")
