extends SceneTree

## Os pares do Aço (plano 2026-12-07-golpes-aco, T5): cada par muda o resultado só com o outro golpe/buff presente (lastro e marcha lidos por id; Ímã).
## P1 Girobola + Defesa de Ferro, P2 Espinhos + Defesa, P3 Cabeçada + Marcha, P4 marcador + Meteoro, P5 marcador + Bomba, P6 Corpo Pesado + Defesa,
## P7 Soco Bala + Marcha (soco a mais). Os pares sem a outra peça não mudam nada.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_aco_t5.gd

const BIG := 100000.0
const D := 100.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _shots: Node
var _moves: Dictionary
var _area: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _run() -> void:
	await _wait(5)
	_player = _scene.get_node("Charmander")
	_horde = _scene.get_node("Horda")
	_combat = root.get_node("Combat")
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	_player.set("crit_chance", 0.0)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	(_player.get_node("MoveBag").get("buffs") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _p_giro()
	await _p_head()
	await _p_body()
	await _p_punch()
	await _p_magnet()
	await _p_iso()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ACO_T5_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("hp", float(_player.get("max_hp")))
	(_player.get("buffs") as RefCounted).call("clear")


func _unit(id: String, extra := {}) -> Dictionary:
	return _move(id, false, extra)


func _mg(h: int) -> int:
	return int(_combat.call("magnet_stacks", h))


func _evo(id: String, extra := {}) -> Dictionary:
	return _move(id, true, extra)


func _buff(id: String, n: int) -> void:
	for k in n:
		(_player.get("buffs") as RefCounted).call("cast", _moves[id])


## Dano de um lançamento com o lastro/marcha dados, no mesmo alvo parado.
func _go(id: String, lastro: int, marcha: int, at := Vector2(30, 0), wait := 80, extra := {}) -> float:
	_reset()
	var h := _put(at)
	_buff("iron-defense", lastro)
	_buff("shift-gear", marcha)
	_cast(_unit(id, extra))
	await _wait(wait)
	return _lost(h)


## P1 e P2: Girobola ×1,50 com a Defesa de Ferro; a Troca de Marcha desfaz (×0,60) e os dois juntos dão ×0,90.
func _p_giro() -> void:
	var base := await _go("gyro-ball", 0, 0)
	var with_def := await _go("gyro-ball", 5, 0)
	var with_gear := await _go("gyro-ball", 0, 5)
	var both := await _go("gyro-ball", 5, 5)
	_check(absf(with_def / base - 1.5) < 0.1, "P1: Girobola + Defesa ×1,50 (%s)" % (with_def / base))
	_check(absf(with_gear / base - 0.6) < 0.1, "P1: a Marcha a enfraquece ×0,60 (%s)" % (with_gear / base))
	_check(absf(both / base - 0.9) < 0.1, "os dois juntos ×0,90 (%s)" % (both / base))
	_reset()
	_cast(_unit("steel-spikes", {"count": 1}))
	var r0 := float((_area.get("reach") as PackedFloat32Array)[0])
	_reset()
	_buff("iron-defense", 5)
	_cast(_unit("steel-spikes", {"count": 1}))
	var r5 := float((_area.get("reach") as PackedFloat32Array)[0])
	_check(absf(r5 / r0 - 1.3) < 0.01, "P2: Espinhos + Defesa: raio ×1,30 (%s)" % (r5 / r0))
	_reset()
	_buff("shift-gear", 5)
	_cast(_unit("steel-spikes", {"count": 1}))
	_check(absf(float((_area.get("reach") as PackedFloat32Array)[0]) / r0 - 1.0) < 0.01, "a Marcha não muda os Espinhos")


## P3: Cabeçada ×1,40 com a Marcha (e ainda o ataque físico do buff); a Defesa de Ferro a freia (×0,75).
func _p_head() -> void:
	var base := await _go("iron-head", 0, 0, Vector2(60, 0), 10)
	var gear := await _go("iron-head", 0, 5, Vector2(60, 0), 10)
	var def := await _go("iron-head", 5, 0, Vector2(60, 0), 10)
	_check(gear / base > 1.38, "P3: Cabeçada + Marcha ≈ ×1,40 (%s)" % (gear / base))
	_check(absf(def / base - 0.75) < 0.1, "P3: a Defesa a freia ×0,75 (%s)" % (def / base))


## P6: Corpo Pesado ×1,50 e alcance ×1,30 com a Defesa; a Marcha não muda.
func _p_body() -> void:
	var base := await _go("heavy-slam", 0, 0, Vector2(30, 0), 5)
	var def := await _go("heavy-slam", 5, 0, Vector2(30, 0), 5)
	var gear := await _go("heavy-slam", 0, 5, Vector2(30, 0), 5)
	_check(absf(def / base - 1.5) < 0.05, "P6: Corpo Pesado + Defesa ×1,50 (%s)" % (def / base))
	_check(gear / base < 1.1 + 0.4 and gear >= base, "a Marcha só soma o ataque físico do buff (%s)" % (gear / base))


## P7: com a Marcha em 4 ou mais, a rajada do Soco Bala ganha um soco (3 → 4); com menos não.
func _p_punch() -> void:
	var one := await _go("bullet-punch", 0, 0, Vector2(50, 0), 40, {"rapid": 1})
	var plain := await _go("bullet-punch", 0, 0, Vector2(50, 0), 40)
	var gear3 := await _go("bullet-punch", 0, 3, Vector2(50, 0), 40)
	var gear4 := await _go("bullet-punch", 0, 4, Vector2(50, 0), 40)
	_check(absf(plain / one - 3.0) < 0.2, "sem Marcha: 3 socos (%s)" % (plain / one))
	_check(absf(gear3 / plain - 1.0) < 0.05, "com Marcha 3 ainda 3 socos (%s)" % (gear3 / plain))
	_check(absf(gear4 / plain - 4.0 / 3.0) < 0.06, "P7: com Marcha 4 a rajada ganha um soco, 3 → 4 (%s)" % (gear4 / plain))


## P4 e P5: o marcador espalha o Ímã e o Meteoro e a Bomba o usam: o mesmo golpe fere mais num alvo marcado do que num limpo.
func _p_magnet() -> void:
	_reset()
	var clean := _put(Vector2(400, 0))
	var marked := _put(Vector2(450, 0))
	_combat.call("magnet_apply", marked, 4)
	var prof := int(_combat.call("profile", (_moves["meteor-mash"] as Dictionary).duplicate()))
	var a := _lost(clean)
	_combat.call("strike", clean, 100.0, "teste", prof)
	var d_clean := _lost(clean) - a
	var b := _lost(marked)
	_combat.call("strike", marked, 100.0, "teste", prof)
	var d_marked := _lost(marked) - b
	_check(absf(d_marked / d_clean - 1.32) < 0.03, "P4: o Meteoro fere ×1,32 em quem tem 4 Ímãs (%s)" % (d_marked / d_clean))
	# P5: o marcador (Canhão) deixa o Ímã que a Bomba segue.
	_reset()
	var far_clean := _put(Vector2(100, 0))
	var far_marked := _put(Vector2(-200, 0))
	_cast(_unit("flash-cannon"))
	await _wait(3)
	_check(_mg(far_clean) == 1 and _mg(far_marked) == 0, "o Canhão marcou quem estava no raio")
	_shots.call("fire", _unit("magnet-bomb"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(120)
	_check(_lost(far_clean) > 0.0 and _lost(far_marked) == 0.0, "P5: a Bomba vai ao marcado pelo Canhão (marcado %s, outro %s)" % [_lost(far_clean), _lost(far_marked)])


## Sem a outra peça nada muda: o Ímã e a Defesa não mexem na Garra de Metal.
func _p_iso() -> void:
	var base := await _go("metal-claw", 0, 0, Vector2(40, 0), 5)
	var def := await _go("metal-claw", 5, 0, Vector2(40, 0), 5)
	_check(absf(def / base - 1.0) < 0.05, "a Garra não lê o lastro (%s)" % (def / base))


func _set_hp(h: int, frac: float) -> void:
	var hps: PackedFloat64Array = _horde.get("hp")
	hps[_i(h)] = BIG * frac
	_horde.set("hp", hps)


func _hp(h: int) -> float:
	var i := _i(h)
	return float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else 0.0


func _pos(h: int) -> Vector2:
	var i := _i(h)
	return (_horde.get("pos") as PackedVector2Array)[i] if i >= 0 else Vector2.ZERO


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _wait(ticks: int) -> void:
	for k in ticks:
		await physics_frame
		if _player:
			_player.global_position = Vector2.ZERO


func _move(id: String, evo := false, extra := {}) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	if evo:
		(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
	m["cat"] = ""
	m.merge(extra, true)
	return m


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.call("tick", 0.0)


func _put(at: Vector2, still := true) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	if still:
		_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


## Fração da vida cheia (BIG) que sobra.
