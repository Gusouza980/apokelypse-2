extends SceneTree

## Os 9 golpes de Inseto e as 5 evoluções (plano 2026-12-05-golpes-inseto, T3; web: js/data/moves/bug.js e
## combat.js melee, megahornMelee, mines, aura, gust, sting, sweep, dash, fireProjectiles).
## Uso: godot --headless --path . --script res://tools/check_infest_t3.gd

const BIG := 100000.0
const PUSH := 6.5023 ## knock / KNOCK_DECAY = deslocamento do web

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _hp := {}
var _t: Array[int] = []
var _n := 0
var _steps: Array = [] ## [tique relativo, Callable]
var _queue: Array = []
var _start := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	return _done


func _physics_process(_delta: float) -> bool:
	if _scene == null or _done:
		return false
	_tick += 1
	if _tick < 5:
		return false
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_data()
		_queue = [
			[[1, _bite], [3, _bite_evo]],
			[[1, _horn_in], [3, _horn_out], [5, _horn_tip], [7, _horn_max]],
			[[1, _buzz], [3, _wind]],
			[[1, _web], [30, _web_hit], [460, _web_gone]],
			[[1, _web_evo]],
			[[1, _needles], [60, _needles_done]],
			[[1, _twin], [2, _twin_first], [20, _twin_second]],
			[[1, _beam], [110, _beam_done]],
			[[1, _beam_turn], [60, _beam_turned]],
			[[1, _beam_evo]],
			[[1, _uturn], [3, _uturn_evo]],
			[[1, _linked]],
		]
	_player.set("aim", 0.0)
	if _steps.is_empty():
		if _queue.is_empty() or _fail != "":
			if _fail != "":
				push_error(_fail)
				quit(1)
			else:
				print("INFEST_T3_OK")
				quit()
			_done = true
			return true
		_clear()
		_start = _tick
		_steps = (_queue.pop_front() as Array).duplicate()
	while not _steps.is_empty() and _tick - _start >= int(_steps[0][0]):
		(_steps.pop_front()[1] as Callable).call()
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(a: float, b: float, tol := 1.0) -> bool:
	return absf(a - b) <= tol


## Cópia do golpe sem categoria (a Defesa da espécie não mexe nos números) e, por padrão, sem Infestação.
func _move(id: String, evolved := false, infest := false) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	if evolved:
		(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
	m["cat"] = ""
	if not infest:
		m.erase("infest")
	return m


func _cast(m: Dictionary) -> void:
	# Direto nos sistemas, com o dano dos dados (o MoveCaster multiplica pelo ataque do Pokémon).
	_player.set("aim", 0.0)
	if str(m["kind"]) == "projectile":
		_shots().call("fire", m, _player.global_position, 0.0, float(m["dmg"]), Color.WHITE, 0)
	else:
		_sys().call("cast", m, _player, float(m["dmg"]), Color.WHITE)


func _data() -> void:
	var count := 0
	for id: String in _moves:
		var m: Dictionary = _moves[id]
		if str(m.get("type", "")) == "bug" and str(m.get("kind", "")) != "buff":
			count += 1
			_check(int(m.get("infest", 0)) == 3, "%s sem infest 3" % id)
	_check(count == 9, "9 golpes de Inseto: %d" % count)
	var horn: Dictionary = _moves["megahorn"]
	_check(str(horn["ups"][3]["text"]) == "+50% de dano", "texto do 4º nível do Megachifre: %s" % str(horn["ups"][3]))
	# A ficha de nível não anuncia o ângulo: a chifrada não usa o arco.
	var before: Dictionary = horn.duplicate(true)
	before["lvl"] = 4
	var after: Dictionary = (load("res://scripts/move_bag.gd") as GDScript).call("leveled", before)
	var rows := str((load("res://scripts/move_sheet.gd") as GDScript).call("rows", before, after, 1.0, 1.0))
	_check(not rows.contains("Ângulo") and rows.contains("Dano"), "ficha do último nível: %s" % rows)


func _bite() -> void:
	var a := _put(Vector2.from_angle(0.9) * 60.0)
	var b := _put(Vector2.from_angle(1.25) * 60.0)
	var c := _put(Vector2(80, 0))
	var d := _put(Vector2(0, -90))
	var from := _at(c)
	_cast(_move("bug-bite"))
	_check(_near(_lost(a), 13.0) and _lost(b) == 0.0 and _near(_lost(c), 13.0) and _lost(d) == 0.0, "Picada: arco 2 e raio 68: %s %s %s %s" % [_lost(a), _lost(b), _lost(c), _lost(d)])
	_check(_near(_at(c).x - from.x, 40.0 / PUSH, 0.1), "Picada empurra %.2f: %.2f" % [40.0 / PUSH, _at(c).x - from.x])


func _bite_evo() -> void:
	_clear()
	var behind := _put(Vector2(-60, 0))
	var far := _put(Vector2(98, 0))
	_cast(_move("bug-bite", true))
	_check(_near(_lost(behind), 24.7) and _near(_lost(far), 24.7), "Picada evoluída (×1,9, +30%%, 360°): %s %s" % [_lost(behind), _lost(far)])


## Chifre com raio 80: boca a 22 do corpo, faixa de 147, meia largura de 32 a 19,8 (alvos de raio 14).
func _horn_in() -> void:
	var tip := _put(Vector2(179, 0))
	var side := _put(Vector2(22, 44))
	var back := _put(Vector2(15, 0))
	var mid := _put(Vector2(95, -38))
	var from := _at(tip)
	_cast(_move("megahorn"))
	_check(_near(_lost(tip), 29.0) and _near(_lost(side), 29.0) and _near(_lost(back), 29.0) and _near(_lost(mid), 29.0),
		"Megachifre não pegou dentro da faixa: %s %s %s %s" % [_lost(tip), _lost(side), _lost(back), _lost(mid)])
	_check(_near(_at(tip).x - from.x, 80.0 / PUSH, 0.1), "Megachifre empurra %.2f: %.2f" % [80.0 / PUSH, _at(tip).x - from.x])


func _horn_out() -> void:
	_clear()
	var past := _put(Vector2(186, 0))
	var wide := _put(Vector2(22, 49))
	var behind := _put(Vector2(9, 0))
	var diag := _put(Vector2(60, 56))
	_cast(_move("megahorn"))
	_check(_lost(past) + _lost(wide) + _lost(behind) + _lost(diag) == 0.0, "Megachifre pegou fora da faixa: %s %s %s %s" % [_lost(past), _lost(wide), _lost(behind), _lost(diag)])


func _horn_tip() -> void:
	_clear()
	var inside := _put(Vector2(169, 32))
	var outside := _put(Vector2(169, -37))
	_cast(_move("megahorn"))
	_check(_lost(inside) > 0.0 and _lost(outside) == 0.0, "a faixa não afina até a ponta: %s %s" % [_lost(inside), _lost(outside)])


## Último nível: raio 100 (faixa de 183,75), só mais dano; nada atrás.
func _horn_max() -> void:
	_clear()
	var m := _move("megahorn")
	var bag: GDScript = load("res://scripts/move_bag.gd")
	m["lvl"] = 1
	for k in 4:
		m = bag.call("leveled", m)
	var far := _put(Vector2(215, 0))
	var behind := _put(Vector2(-60, 0))
	_cast(m)
	_check(_near(_lost(far), 29.0 * 1.4 * 1.5) and _lost(behind) == 0.0, "Megachifre no último nível: %s %s" % [_lost(far), _lost(behind)])


func _buzz() -> void:
	var a := _put(Vector2(-78, 0))
	var b := _put(Vector2(83, 0))
	_cast(_move("bug-buzz"))
	_check(_near(_lost(a), 8.0) and _lost(b) == 0.0, "Zumbido, raio 66: %s %s" % [_lost(a), _lost(b)])
	_clear()
	a = _put(Vector2(0, 100))
	_cast(_move("bug-buzz", true))
	_check(_near(_lost(a), 14.4), "Zumbido evoluído (×1,8, +35%%): %s" % _lost(a))


func _wind() -> void:
	var a := _put(Vector2.from_angle(1.1) * 120.0)
	var b := _put(Vector2.from_angle(1.35) * 60.0)
	var c := _put(Vector2(132, 0))
	var d := _put(Vector2(0, -140))
	_cast(_move("silver-wind"))
	_check(_near(_lost(a), 14.0) and _lost(b) == 0.0 and _near(_lost(c), 14.0) and _lost(d) == 0.0, "Vento Prateado: %s %s %s %s" % [_lost(a), _lost(b), _lost(c), _lost(d)])


func _web() -> void:
	_cast(_move("string-shot"))
	_n = int(_sys().get("count"))
	_check(_n == 2, "Teia: 2 minas: %d" % _n)
	# Em cima de uma das teias: ela arma em 0,35 s e dispara com quem está a 14 px do centro.
	_t = [_put((_sys().get("at") as PackedVector2Array)[0])]


func _web_hit() -> void:
	var lost := _lost(_t[0])
	_check(_near(lost, 14.0) or _near(lost, 28.0), "Teia, dano 14 por mina: %s" % lost)
	var slow: PackedFloat64Array = _horde.get("slow")
	_check(is_equal_approx(slow[_i(_t[0])], 0.6), "Teia freia 0,6: %s" % slow[_i(_t[0])])
	# Para o fim do prazo: minas novas, ninguém perto.
	_clear()
	_cast(_move("string-shot"))


func _web_gone() -> void:
	_check(int(_sys().get("count")) == 0, "Teia some depois de 7 s: %d" % int(_sys().get("count")))


func _web_evo() -> void:
	var m := _move("string-shot", true)
	_check(int(m["count"]) == 4 and _near(float(m["dmg"]), 25.2, 0.01) and _near(float(m["radius"]), 70.0, 0.01), "Teia evoluída: %s %s %s" % [m["count"], m["dmg"], m["radius"]])
	_cast(m)
	_check(int(_sys().get("count")) == 4, "Teia evoluída: 4 minas: %d" % int(_sys().get("count")))


func _needles() -> void:
	_t = [_put(Vector2(110, 0))]
	_cast(_move("pin-missile"))
	var queued: PackedFloat32Array = _shots().get("_pin_t")
	_n = int(_shots().get("count")) + queued.size()
	_check(_n >= 2 and _n <= 5, "Míssil: 2 a 5 agulhas: %d" % _n)
	for k in queued.size():
		_check(_near(queued[k], 0.08 * float(k + 1), 0.001), "agulhas a cada 0,08 s: %s" % str(queued))


func _needles_done() -> void:
	_check(_near(_lost(_t[0]), 5.0 * float(_n)), "cada agulha dá 5: %s de %d" % [_lost(_t[0]), _n])


func _twin() -> void:
	_t = [_put(Vector2(40, -45)), _put(Vector2(40, 45)), _put(Vector2(110, 0))]
	_cast(_move("twinneedle"))


func _twin_first() -> void:
	_check(_near(_lost(_t[0]), 9.0) and _lost(_t[1]) == 0.0, "primeira picada, à esquerda: %s %s" % [_lost(_t[0]), _lost(_t[1])])


func _twin_second() -> void:
	_check(_near(_lost(_t[0]), 9.0) and _near(_lost(_t[1]), 9.0) and _lost(_t[2]) == 0.0, "segunda picada, à direita: %s %s %s" % [_lost(_t[0]), _lost(_t[1]), _lost(_t[2])])


func _beam() -> void:
	_t = [_put(Vector2(150, 0)), _put(Vector2(312, 0)), _put(Vector2(330, 0)), _put(Vector2(150, 28))]
	_cast(_move("signal-beam"))


func _beam_done() -> void:
	var hits := _lost(_t[0]) / 10.0
	_check(hits >= 11.0 and hits <= 13.0, "Feixe: 1,4 s a cada 0,12 s: %.1f acertos" % hits)
	_check(_lost(_t[1]) > 0.0 and _lost(_t[2]) == 0.0 and _lost(_t[3]) == 0.0, "Feixe: alcance 300 e largura 18: %s %s %s" % [_lost(_t[1]), _lost(_t[2]), _lost(_t[3])])


## O alvo cai com o feixe aceso: ele gira para o próximo.
func _beam_turn() -> void:
	_t = [_put(Vector2(120, 0)), _put(Vector2.from_angle(1.5) * 160.0)]
	_cast(_move("signal-beam"))
	_horde.call("hurt", _i(_t[0]), 1.0e12, "teste")


func _beam_turned() -> void:
	_check(_lost(_t[1]) > 0.0, "o feixe não girou para o próximo")


func _beam_evo() -> void:
	var m := _move("signal-beam", true)
	_check(_near(float(m["dmg"]), 18.0, 0.01) and _near(float(m["width"]), 26.1, 0.01) and _near(float(m["dur"]), 1.75, 0.01), "Feixe evoluído: %s %s %s" % [m["dmg"], m["width"], m["dur"]])
	var a := _put(Vector2(150, 26))
	_cast(m)
	_check(_near(_lost(a), 18.0), "Feixe evoluído acerta mais largo: %s" % _lost(a))


func _uturn() -> void:
	var a := _put(Vector2(60, 28))
	var b := _put(Vector2(60, -36))
	_player.set("_hurt_cd", 0.0)
	_cast(_move("u-turn"))
	_check(_near(_lost(a), 17.0) and _lost(b) == 0.0, "Ida e Volta, largura 34: %s %s" % [_lost(a), _lost(b)])
	_check(_near(_player.global_position.x, 120.0, 0.5), "Ida e Volta avança 120: %s" % _player.global_position)
	_check(float(_player.get("_hurt_cd")) >= 0.29, "Ida e Volta: 0,3 s sem dano")


func _uturn_evo() -> void:
	_clear()
	var m := _move("u-turn", true)
	_check(_near(float(m["cd"]), 0.56, 0.01), "Ida e Volta evoluída, recarga: %s" % m["cd"])
	var a := _put(Vector2(100, 0))
	_cast(m)
	_check(_near(_lost(a), 32.3) and _near(_player.global_position.x, 144.0, 0.5), "Ida e Volta evoluída (×1,9; 150 em passos de 8, como no web): %s %s" % [_lost(a), _player.global_position.x])


## Os golpes que acertam na hora ligam o atingido a quem está ao lado, fora da forma.
func _linked() -> void:
	for id: String in ["bug-bite", "megahorn", "bug-buzz", "silver-wind", "u-turn"]:
		_clear()
		var hit := _put(Vector2(50, 0))
		var beside := _put(Vector2(-40, 110))
		_cast(_move(id, false, true))
		var dmg := float(_moves[id]["dmg"])
		_check(_near(_lost(hit), dmg) and _near(_lost(beside), dmg * 0.6), "%s não infestou: %s e %s" % [id, _lost(hit), _lost(beside)])


func _sys() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _shots() -> Node:
	return (load("res://scripts/shot_system.gd") as GDScript).call("of", self)


func _clear() -> void:
	_player.global_position = Vector2.ZERO
	_player.set("crit_chance", 0.0)
	_sys().set("count", 0)
	_sys().set("_pend_n", 0)
	_shots().set("count", 0)
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_horde.get("shots").call("clear")
	_combat.get("infest").call("reset")
	_hp.clear()


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	_horde.call("stun_for", i, 600.0)
	_hp[h] = BIG
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _at(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return float(_hp[h]) - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else float(_hp[h])
