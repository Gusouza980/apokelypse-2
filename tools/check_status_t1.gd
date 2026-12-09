extends SceneTree

## Estados de tipo (plano golpes-psiquico-veneno, T1): veneno e confusão com os números do web
## (data/balance.json "status"). Alvos da horda com vida 1000; nível do jogador 1.

const HP := 1000.0

var _scene: Node
var _horde: Node
var _player: Node2D
var _combat: Node
var _bal: Node
var _case := 0
var _wait := -1
var _t: Array[int] = []
var _keep: Array = []
var _boss: Node2D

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
		hp[i] = HP
		_horde.set("hp", hp)
		var mh: PackedFloat64Array = _horde.get("max_hp")
		mh[i] = HP
		_horde.set("max_hp", mh)
		if hold:
			_horde.call("stun_for", i, 60.0)
		_t.append(h)

func _i(k: int) -> int:
	return int(_horde.call("index_of", _t[k]))

func _lost(k: int) -> float:
	var i := _i(k)
	return HP - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else -1.0

func _arr(name: String, k: int) -> Variant:
	return _horde.get(name)[_i(k)]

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
		var phase := _scene.get_node_or_null("FaseFacil")
		if phase:
			phase.queue_free()
		_combat = root.get_node("Combat")
		_bal = root.get_node("Balance")
		_wait = -1
		return false
	_wait += 1
	match _case:
		0:
			# Veneno 3: primeiro tique na hora e depois a cada 0,6 s.
			# vida máx. × poison_hp_pct × 3 + poison_stack_flat × 3 × (1 + 1 × poison_level_scale) por tique (1000 × 0,003 × 3 + 0,6 × 3 × 1,04
			# = 10,872 após o plano 2026-12-06-balanceamento-veneno-planta; era 14,496 com 0,004 e 0,8); o resto fica guardado:
			# 3 tiques (0; 0,6; 1,2 s) = floor(3 × tique) (hoje 32; antes 43).
			if _wait == 0:
				_place([Vector2(-80, 0)], true)
			if _wait == 3:
				_combat.call("poison", _t[0], 3)
			if _wait < 3 + 78:
				return false
			var tick3: float = HP * float(_bal.get("poison_hp_pct")) * 3.0 + float(_bal.get("poison_stack_flat")) * 3.0 * (1.0 + float(_bal.get("poison_level_scale")))
			if absf(_lost(0) - floorf(tick3 * 3.0)) > 1.0:
				return _fail("veneno 3 por 1,3 s: esperado %s, veio %s" % [floorf(tick3 * 3.0), _lost(0)])
			_next()
		1:
			# Teto 8 e duração de 4 s sem renovar.
			if _wait == 0:
				_place([Vector2(-80, 0)], true)
			if _wait == 3:
				_combat.call("poison", _t[0], 10)
				_keep = [int(_arr("poison", 0))]
			if _wait < 3 + 250:
				return false
			if int(_keep[0]) != 8 or int(_arr("poison", 0)) != 0:
				return _fail("veneno: teto %s, depois de 4,2 s %s" % [_keep[0], _arr("poison", 0)])
			_next()
		2:
			# Gravemente envenenado 3 e Corroído: (vida máx. × poison_hp_pct × 2 + poison_stack_flat × 2 × 1,04) × min(2,5; 1,3 × 1,5) no 1º tique
			# (hoje (6 + 1,248) × 1,95 = 14,13; antes (8 + 1,664) × 1,95 = 18,84).
			if _wait == 0:
				_place([Vector2(-80, 0)], true)
			if _wait == 3:
				_combat.call("corrode", _t[0], 4.0)
				_combat.call("poison", _t[0], 2)
				_combat.call("bad_poison", _t[0], 3)
			if _wait < 3 + 10:
				return false
			var tick2: float = HP * float(_bal.get("poison_hp_pct")) * 2.0 + float(_bal.get("poison_stack_flat")) * 2.0 * (1.0 + float(_bal.get("poison_level_scale")))
			var want2: float = floorf(tick2 * minf(float(_bal.get("poison_state_cap")), 1.3 * float(_bal.get("corrode_mul"))))
			if absf(_lost(0) - want2) > 0.5:
				return _fail("veneno com Gravemente envenenado e Corroído: esperado %s, veio %s" % [want2, _lost(0)])
			_next()
		3:
			# Confusão: 5 acúmulos (abaixo do teto, para não entrar em Desvarío), dura 3,5 s;
			# Psíquico é imune.
			if _wait == 0:
				_place([Vector2(-80, 0), Vector2(-80, 40)], true)
			if _wait == 3:
				_combat.call("confuse", _t[0], 5, 10.0)
				var fl: PackedInt32Array = _horde.get("flags")
				fl[_i(1)] |= 16
				_horde.set("flags", fl)
				_combat.call("confuse", _t[1], 3, 10.0)
				_keep = [int(_arr("conf", 0)), int(_arr("conf", 1))]
			if _wait < 3 + 216:
				return false
			if int(_keep[0]) != 5 or int(_keep[1]) != 0 or int(_arr("conf", 0)) != 0:
				return _fail("confusão: %s (imune %s), depois de 3,6 s %s" % [_keep[0], _keep[1], _arr("conf", 0)])
			_next()
		4:
			# Ressonância e Colheita: com 3 de confusão, Psíquico k 1 = ×1,12; k 2 = ×1,24; Colheita 2
			# gasta 2 = ×1,24 sobre o ×1,12. E o golpe põe +1 de confusão depois.
			if _wait == 0:
				_place([Vector2(-80, 0), Vector2(-80, 40), Vector2(-80, -40)], true)
			if _wait == 3:
				for k in 3:
					_combat.call("confuse", _t[k], 3, 1.0)
				var p1 := int(_combat.call("profile", {"id": "t_res1", "type": "psychic"}))
				var p2 := int(_combat.call("profile", {"id": "t_res2", "type": "psychic", "mindK": 2}))
				var p3 := int(_combat.call("profile", {"id": "t_reap", "type": "psychic", "reap": 2}))
				_combat.call("strike", _t[0], 100.0, "teste", p1)
				_combat.call("strike", _t[1], 100.0, "teste", p2)
				_combat.call("strike", _t[2], 100.0, "teste", p3)
				_keep = [_lost(0), _lost(1), _lost(2), int(_arr("conf", 0)), int(_arr("conf", 2))]
			if _wait < 5:
				return false
			if _keep[0] != 112.0 or _keep[1] != 124.0 or _keep[2] != 138.0 or int(_keep[3]) != 4 or int(_keep[4]) != 2:
				return _fail("ressonância/colheita: %s" % str(_keep))
			_next()
		5:
			# Desvarío: chega a 6 com um golpe de 40 → 2 s, estalo de 20 nos vizinhos a até 44 px.
			# No máximo 4 ao mesmo tempo.
			if _wait == 0:
				_place([Vector2(-120, 0), Vector2(-120, 30), Vector2(-120, 140), Vector2(-160, 140), Vector2(-200, 140), Vector2(-240, 140)], true)
			if _wait == 3:
				_combat.call("confuse", _t[0], 6, 40.0)
				for k in range(2, 6):
					_combat.call("confuse", _t[k], 6, 40.0)
				_keep = [float(_arr("desv_left", 0)), float(_arr("desv_dmg", 0)), int(_combat.call("desv_count"))]
			if _wait < 3 + 6:
				return false
			var nb := _lost(1)
			if absf(float(_keep[0]) - 2.0) > 0.01 or float(_keep[1]) != 20.0 or int(_keep[2]) != 4:
				return _fail("desvario: tempo %s, dano %s, ativos %s" % _keep)
			if nb != 20.0 or int(_arr("conf", 1)) != 1:
				return _fail("estalo no vizinho: %s, confusão %s" % [nb, _arr("conf", 1)])
			if float(_arr("desv_left", 5)) > 0.0:
				return _fail("o 5º entrou em Desvarío além do limite de 4")
			_next()
		6:
			# Andar torto: com 5 de confusão, o desvio é ±0,65 rad; o inimigo sai da linha reta.
			if _wait == 0:
				_combat.call("desv_reset")
				_place([Vector2(-260, 0), Vector2(260, 0)], false)
			if _wait == 3:
				_combat.call("confuse", _t[0], 5, 1.0)
			if _wait < 3 + 30:
				return false
			var conf_y := absf((_arr("pos", 0) as Vector2).y - _player.global_position.y)
			var free_y := absf((_arr("pos", 1) as Vector2).y - _player.global_position.y)
			if conf_y < free_y + 3.0:
				return _fail("andar torto: confuso desviou %s, livre %s" % [conf_y, free_y])
			_next()
		7:
			# Nó de chefe: Desvarío vira um estalo de máx(4, golpe) nele mesmo, sem andar a esmo; o
			# veneno tem teto de 0,25% da vida por tique.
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
					if int(item.get("dex", 0)) == 19:
						info = item.duplicate(true)
				info["name"] = "Chefe"
				info["hp"] = 100000
				info["spd"] = 0
				info["dmg"] = 0
				_boss.call("setup", info)
			if _wait == 2:
				_boss.call("conf_add", 6, 30.0)
				_keep = [float(_boss.get("hp")), float(_boss.get("_desv_left")), float(_boss.get("_desv_cd"))]
				_boss.call("poison_add", 8)
			if _wait < 2 + 3:
				return false
			var poisoned := float(_keep[0]) - float(_boss.get("hp"))
			if float(_keep[0]) != 100000.0 - 30.0 or float(_keep[1]) != 0.0 or absf(float(_keep[2]) - 6.0) > 0.01:
				return _fail("desvario em chefe: %s" % str(_keep))
			if poisoned > 250.0 + 0.5:
				return _fail("veneno em chefe passou do teto: %s" % poisoned)
			_boss.queue_free()
			print("STATUS_T1_OK")
			quit()
			return true
	return false

func _next() -> void:
	_case += 1
	_wait = -1
