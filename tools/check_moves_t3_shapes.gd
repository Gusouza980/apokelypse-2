extends SceneTree

## Formas que saíam como um projétil comum (plano 2026-12-04-ataques-erros-e-evolucao, T3): leque, golpe em arco (e a
## Surpresa), golpes alternados, raio giratório e tremor (com a Magnitude).
## Uso: godot --headless --path . --script res://tools/check_moves_t3_shapes.gd

const BIG := 100000.0

var _fail := ""
var _tick := 0
var _case := 0
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _caster: Node
var _moves: Dictionary
var _foes: Array[int] = []
var _hp := {}


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	return _case < 0


func _physics_process(_delta: float) -> bool:
	if _scene == null:
		return false
	_tick += 1
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_caster = _player.get("caster")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_cone()
		_gust()
		_sting_start()
	elif _tick == 40:
		_sting_check()
		_sweep_start()
	elif _tick == 70:
		_sweep_mid()
	elif _tick == 180:
		_sweep_end()
		_quake_start()
	elif _tick == 260:
		_quake_check()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("MOVES_T3_OK")
			quit()
		_case = -1
		return true
	if _tick > 5:
		_player.set("aim", 0.0)
		_player.global_position = Vector2.ZERO
	return false


func _move(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["lvl"] = 1
	# Aqui só as formas: sem a Infestação, que repartiria o dano com quem está fora delas (check_infest_t1).
	m.erase("infest")
	return m


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_foes.clear()
	_hp.clear()


func _put(at: Vector2, frac := 1.0) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := int(_horde.call("index_of", h))
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	maxes[i] = BIG
	hps[i] = BIG * frac
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	_horde.call("stun_for", i, 600.0)
	_foes.append(h)
	_hp[h] = BIG * frac
	return h


func _grid() -> void:
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))


func _lost(h: int) -> float:
	var i := int(_horde.call("index_of", h))
	return float(_hp[h]) - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else float(_hp[h])


func _area() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _shots() -> Node:
	return (load("res://scripts/shot_system.gd") as GDScript).call("of", self)


## Leque: `count` disparos espalhados no arco, vidas e velocidades variadas.
func _cone() -> void:
	_clear()
	for id: String in ["dragon-breath", "air-cutter"]:
		var shots := _shots()
		shots.set("count", 0)
		_player.set("aim", 0.0)
		_caster.call("spawn_generic", _move(id))
		var want := int(_moves[id]["count"])
		_check(int(shots.get("count")) == want, "%s: %d tiros (esperado %d)" % [id, int(shots.get("count")), want])
		var vel: PackedVector2Array = shots.get("vel")
		var lo := INF
		var hi := -INF
		for k in int(shots.get("count")):
			lo = minf(lo, vel[k].angle())
			hi = maxf(hi, vel[k].angle())
		var arc := float(_moves[id]["arc"])
		_check(absf((hi - lo) - arc) < 0.12, "%s: leque %f (arco %f)" % [id, hi - lo, arc])
		shots.set("count", 0)


## Golpe em arco: pega quem está à frente; a Surpresa dá ×2,5 e atordoa quem está de vida cheia.
func _gust() -> void:
	_clear()
	var front := _put(Vector2(70, 0))
	var back := _put(Vector2(-70, 0))
	_grid()
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _move("silver-wind"))
	_check(_lost(front) > 0.0 and _lost(back) == 0.0, "Vento Prateado: frente %f, costas %f" % [_lost(front), _lost(back)])
	_clear()
	var full := _put(Vector2(50, 0))
	var hurt := _put(Vector2(50, 18), 0.5)
	_grid()
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _move("fake-out"))
	var a := _lost(full)
	var b := _lost(hurt)
	_check(b > 0.0 and absf(a / b - 2.5) < 0.05, "Surpresa ×2,5: %f / %f" % [a, b])
	var stun: PackedFloat64Array = _horde.get("stun")
	_check(stun[int(_horde.call("index_of", full))] > 0.0, "Surpresa não atordoou")


## Golpes alternados: dois golpes, um de cada lado.
var _left := -1
var _right := -1
var _middle := -1


func _sting_start() -> void:
	_clear()
	_left = _put(Vector2(40, -40))
	_right = _put(Vector2(40, 40))
	_middle = _put(Vector2(-60, 0))
	_grid()
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _move("twinneedle"))


func _sting_check() -> void:
	_check(_lost(_left) > 0.0 and _lost(_right) > 0.0, "Agulha Dupla: %f / %f" % [_lost(_left), _lost(_right)])
	_check(is_equal_approx(_lost(_left), _lost(_right)) and _lost(_middle) == 0.0, "um golpe por lado, nada atrás")


## Raio giratório: acerta em repetição, trava no próximo quando o alvo cai, só um por vez e acaba.
var _beam_a := -1
var _beam_b := -1


func _sweep_start() -> void:
	_clear()
	_beam_a = _put(Vector2(120, 0))
	_beam_b = _put(Vector2(0, 200))
	_grid()
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _move("signal-beam"))
	_check(bool(_area().call("has_sweep", _move("signal-beam"))), "sem raio ligado")


func _sweep_mid() -> void:
	var first := _lost(_beam_a)
	_check(first >= float(_moves["signal-beam"]["dmg"]) * 2.0, "o raio não acertou em repetição: %f" % first)
	# A recarga espera o raio acabar.
	(_player.get_node("MoveBag").get("moves") as Array).append(_move("signal-beam"))
	_caster.call("tick_generic", 5.0)
	var n := 0
	var area := _area()
	for i in int(area.get("count")):
		if int((area.get("kind") as PackedInt32Array)[i]) == 15:
			n += 1
	_check(n == 1, "%d raios ao mesmo tempo" % n)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	var i := int(_horde.call("index_of", _beam_a))
	_horde.call("hurt", i, 1.0e12, "teste")
	_grid()


func _sweep_end() -> void:
	_check(_lost(_beam_b) > 0.0, "o raio não girou para o próximo")
	_check(not bool(_area().call("has_sweep", _move("signal-beam"))), "o raio não acabou")


## Tremor: ondas em linha; quem está fora da linha escapa. Magnitude sorteia 4 a 10.
var _near := -1
var _far := -1
var _side := -1


func _quake_start() -> void:
	_clear()
	_near = _put(Vector2(40, 0))
	_far = _put(Vector2(120, 0))
	_side = _put(Vector2(60, 130))
	_grid()
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _move("magnitude"))
	var mag := int(_area().get("last_magnitude"))
	_check(mag >= 4 and mag <= 10, "magnitude %d" % mag)


func _quake_check() -> void:
	_check(_lost(_near) > 0.0 and _lost(_far) > 0.0, "tremor: %f / %f" % [_lost(_near), _lost(_far)])
	_check(_lost(_side) == 0.0, "tremor pegou fora da linha")
	# Distribuição da magnitude (média ≈ 6,3).
	_clear()
	var total := 0.0
	var area := _area()
	for k in 600:
		area.set("count", 0)
		_player.set("aim", 0.0)
		area.call("cast", _move("magnitude"), _player, 1.0, Color.WHITE)
		total += float(area.get("last_magnitude"))
	area.set("count", 0)
	_check(absf(total / 600.0 - 6.37) < 0.3, "magnitude média %f" % (total / 600.0))


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
