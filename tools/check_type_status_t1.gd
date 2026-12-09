extends SceneTree

## Estados de tipo de Água, Elétrico e Planta (plano estados-de-tipo, T1), com os números de
## js/data/type-status.js (data/balance.json "status"). Alvos da horda com vida alta e vida máxima 1;
## os acertos usam o perfil de golpes de teste de cada tipo.

const BIG := 100000.0
const FLAG_GRASS := 32
const FLAG_ELECTRIC := 64

var _scene: Node
var _horde: Node
var _player: Node2D
var _combat: Node
var _case := 0
var _wait := -1
var _t: Array[int] = []
var _keep: Array = []
var _boss: Node2D
var _pw := -1
var _pe := -1
var _pg := -1

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _place(offsets: Array, hold: bool) -> void:
	for h in _t:
		var j := int(_horde.call("index_of", h))
		if j >= 0:
			_horde.call("hurt", j, 1.0e12, "teste")
	_t.clear()
	var sid := int(_horde.call("species_index", 19))
	for off: Vector2 in offsets:
		var h := int(_horde.call("spawn", sid, _player.global_position + off))
		var i := int(_horde.call("index_of", h))
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = BIG
		_horde.set("hp", hp)
		var mh: PackedFloat64Array = _horde.get("max_hp")
		mh[i] = 1.0
		_horde.set("max_hp", mh)
		if hold:
			_horde.call("stun_for", i, 60.0)
		_t.append(h)

func _i(k: int) -> int:
	return int(_horde.call("index_of", _t[k]))

func _lost(k: int) -> float:
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[_i(k)])

func _arr(name: String, k: int) -> Variant:
	return _horde.get(name)[_i(k)]

func _set_flag(k: int, f: int) -> void:
	var fl: PackedInt32Array = _horde.get("flags")
	fl[_i(k)] |= f
	_horde.set("flags", fl)

func _hit(k: int, prof: int, n: int, dmg: float = 0.0) -> void:
	for q in n:
		_combat.call("strike", _t[k], dmg, "teste", prof)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _physics_process(_delta: float) -> bool:
	if _horde == null:
		_wait += 1
		if _wait < 3:
			return false
		_horde = _scene.get_node("Horda")
		_player = _scene.get_node("Charmander")
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_player.set("dev_god", true)
		_scene.get_node("RunDirector").set("state", "stress")
		for name_ in ["FaseFacil"]:
			var node := _scene.get_node_or_null(name_)
			if node:
				node.queue_free()
		_combat = root.get_node("Combat")
		_pw = int(_combat.call("profile", {"id": "t_water", "type": "water", "kind": "projectile"}))
		_pe = int(_combat.call("profile", {"id": "t_elec", "type": "electric", "kind": "projectile"}))
		_pg = int(_combat.call("profile", {"id": "t_grass", "type": "grass", "kind": "projectile"}))
		_wait = -1
		return false
	_wait += 1
	match _case:
		0:
			# Encharcado: teto 6, 4 s; Planta leva metade, mas com 1 por acerto continua 1 (ceil).
			if _wait == 0:
				_place([Vector2(-80, 0), Vector2(-80, 40)], true)
			if _wait == 3:
				_set_flag(1, FLAG_GRASS)
				_hit(0, _pw, 7)
				_hit(1, _pw, 1)
				_keep = [int(_arr("soak", 0)), float(_arr("soak_left", 0)), int(_arr("soak", 1))]
			if _wait < 3 + 246:
				return false
			if int(_keep[0]) != 6 or absf(float(_keep[1]) - 4.0) > 0.001 or int(_keep[2]) != 1 or int(_arr("soak", 0)) != 0:
				return _fail("encharcado: %s, depois de 4,1 s %s" % [str(_keep), _arr("soak", 0)])
			_next()
		1:
			# Dano Elétrico em Encharcado 6: 100 × 1,48 = 148; e põe 1 de Paralisia. Elétrico é imune.
			if _wait == 0:
				_place([Vector2(-80, 0), Vector2(-80, 40)], true)
			if _wait == 3:
				_hit(0, _pw, 6)
				_hit(0, _pe, 1, 100.0)
				_set_flag(1, FLAG_ELECTRIC)
				_hit(1, _pe, 3)
				_keep = [_lost(0), int(_arr("para", 0)), int(_arr("para", 1))]
			if _wait < 4:
				return false
			if float(_keep[0]) != 148.0 or int(_keep[1]) != 1 or int(_keep[2]) != 0:
				return _fail("elétrico molhado: dano %s, paralisia %s, imune %s" % _keep)
			_next()
		2:
			# Paralisia: teto 8, 3,5 s; ao chegar a 8, trava 0,28 s.
			if _wait == 0:
				_place([Vector2(-80, 0)], false)
			if _wait == 3:
				_hit(0, _pe, 9)
				_keep = [int(_arr("para", 0)), float(_arr("stun", 0)), float(_arr("para_left", 0))]
			if _wait < 4:
				return false
			if int(_keep[0]) != 8 or absf(float(_keep[1]) - 0.28) > 0.001 or absf(float(_keep[2]) - 3.5) > 0.001:
				return _fail("paralisia: %s" % str(_keep))
			_next()
		3:
			# Lentidão da Paralisia: 5 acúmulos = 0,2 → anda 80% do livre.
			if _wait == 0:
				_place([Vector2(-300, 0), Vector2(300, 0)], false)
			if _wait == 3:
				_hit(0, _pe, 5)
				_keep = [_arr("pos", 0), _arr("pos", 1)]
			if _wait < 3 + 40:
				return false
			var d0 := (_arr("pos", 0) as Vector2).distance_to(_keep[0] as Vector2)
			var d1 := (_arr("pos", 1) as Vector2).distance_to(_keep[1] as Vector2)
			if d1 <= 1.0 or absf(d0 / d1 - 0.8) > 0.03:
				return _fail("lentidão: paralisado andou %s, livre %s (esperado 80%%)" % [d0, d1])
			_next()
		4:
			# Drenado 3, nível 1: 0,9 × 3 × 1,06 = 2,862 por tique, em 0; 0,55; 1,1 s → 8,586 → 8.
			# Cura o jogador com `leech_heal` do dano (0,2 após o plano 2026-12-06-balanceamento-veneno-planta; era 0,5, metade).
			if _wait == 0:
				_place([Vector2(-80, 0)], true)
				_player.set("hp", 20.0)
			if _wait == 3:
				_hit(0, _pg, 3)
				_keep = [float(_player.get("hp")), int((_scene.get_tree().get_first_node_in_group("run")).get("level"))]
			if _wait < 3 + 70:
				return false
			var lvl := float(_keep[1])
			var per := 0.9 * 3.0 * (1.0 + 0.06 * lvl)
			var healed := float(_player.get("hp")) - float(_keep[0])
			var heal_share: float = float(root.get_node("Balance").get("leech_heal")) # cura = fração do dano (data/balance.json)
			if _lost(0) != floorf(per * 3.0) or absf(healed - per * 3.0 * heal_share) > 0.01:
				return _fail("drenado: dano %s (esperado %s), cura %s (esperado %s)" % [_lost(0), floorf(per * 3.0), healed, per * 3.0 * heal_share])
			_next()
		5:
			# Encharcado 6: o relógio do toque corre a 52%: 1 s − 0,5 × 0,52 = 0,74; seco: 0,5.
			if _wait == 0:
				_place([Vector2(-80, 0), Vector2(-80, 40)], true)
			if _wait == 3:
				_hit(0, _pw, 6)
				var cd: PackedFloat64Array = _horde.get("touch_cd")
				cd[_i(0)] = 1.0
				cd[_i(1)] = 1.0
				_horde.set("touch_cd", cd)
			if _wait < 3 + 30:
				return false
			var c0 := float(_arr("touch_cd", 0))
			var c1 := float(_arr("touch_cd", 1))
			if absf(c0 - 0.74) > 0.01 or absf(c1 - 0.5) > 0.01:
				return _fail("ritmo de ataque: molhado %s (0,74), seco %s (0,5)" % [c0, c1])
			_next()
		6:
			# Nó de chefe: trava da Paralisia × 0,35 (0,098 s); Encharcado × no dano Elétrico.
			if _wait == 0:
				_place([], false)
				_boss = Node2D.new()
				_boss.set_script(load("res://scripts/wild_enemy.gd"))
				_boss.add_to_group("boss")
				_scene.get_tree().get_first_node_in_group("world").add_child(_boss)
				_boss.global_position = _player.global_position + Vector2(0, -300)
				var cast: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
				var info: Dictionary = {}
				for item: Dictionary in cast:
					if int(item.get("dex", 19)) == 19:
						info = item.duplicate(true)
				info["name"] = "Chefe"
				info["hp"] = 100000
				info["spd"] = 0
				info["dmg"] = 0
				_boss.call("setup", info)
			if _wait == 2:
				_boss.call("para_add", 8)
				_boss.call("soak_add", 3)
				_keep = [float(_boss.get("stun_t")), float(_boss.call("soak_mul"))]
			if _wait < 3:
				return false
			if absf(float(_keep[0]) - 0.098) > 0.001 or absf(float(_keep[1]) - 1.24) > 0.001:
				return _fail("chefe: trava %s (0,098), ×elétrico %s (1,24)" % _keep)
			_boss.queue_free()
			print("TYPE_STATUS_T1_OK")
			quit()
			return true
	return false

func _next() -> void:
	_case += 1
	_wait = -1
