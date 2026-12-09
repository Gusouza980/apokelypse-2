extends SceneTree

## Companheiro em campo (plano 2026-12-03-companheiros-captura, T2): time de até 2, traits no jogador, potenciadores
## com alcance, fator de dano, os 3 modos de alvo e o companheiro lutando de verdade.
## Uso: godot --headless --path . --script res://tools/check_allies_t2.gd

const BIG := 100000.0

var _fail := ""
var _frame := 0
var _scene: Node
var _team: Node
var _player: Node2D
var _horde: Node
var _victim := -1
var _moves: Dictionary
var _hp0 := 0.0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _trait(fam: String, r: int, kind: String, value: float, type_id := "") -> AllyTrait:
	var t := AllyTrait.new()
	t.fam = fam
	t.rarity = r
	t.kind = kind
	t.value = value
	t.type_id = type_id
	return t


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 4:
		_setup()
		return false
	if _frame == 90:
		_fight()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ALLIES_T2_OK")
			quit()
		return true
	return false


func _kill_all() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")


func _setup() -> void:
	_player = _scene.get_node("Charmander")
	_horde = _scene.get_node("Horda")
	_player.set("dev_god", true)
	_team = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	_check(_team != null, "sem AllyTeam")
	var base_hp := float(_player.get("max_hp"))
	var base_atk := float(_player.get("atk_mul"))
	var base_spd := float(_player.get("spd_mul"))
	var traits: Array[AllyTrait] = [_trait("hp", 4, "flat", 160.0), _trait("atk", 3, "pct", 36.0)]
	var a: Node2D = _team.call("adopt", 25, Ivs.neutral(), 1, traits, -1)
	_check(a != null and (_team.get("allies") as Array).size() == 1, "não adotou o primeiro")
	_check(is_equal_approx(float(_player.get("max_hp")), base_hp + 160.0), "vida do vínculo: %f" % float(_player.get("max_hp")))
	_check(is_equal_approx(float(_player.get("atk_mul")), base_atk * 1.36), "dano do vínculo")
	var b: Node2D = _team.call("adopt", 7, Ivs.neutral(), 0, [_trait("spd", 1, "pct", 5.0)] as Array[AllyTrait], -1)
	_check(b != null and bool(_team.call("is_full")), "segundo não entrou")
	_check(_team.call("adopt", 1, Ivs.neutral(), 0, [] as Array[AllyTrait], -1) == null, "terceiro entrou sem trocar")
	_check(is_equal_approx(float(_player.get("spd_mul")), base_spd * 1.05), "velocidade do segundo vínculo")
	# Trocar: sai o 0 (Pikachu, com a vida e o dano), entra Bulbasaur sem traits.
	var c: Node2D = _team.call("adopt", 1, Ivs.neutral(), 0, [] as Array[AllyTrait], 0)
	_check(c != null and (_team.get("allies") as Array).size() == 2, "troca falhou")
	_check(is_equal_approx(float(_player.get("max_hp")), base_hp), "a vida do vínculo não saiu: %f" % float(_player.get("max_hp")))
	_check(is_equal_approx(float(_player.get("atk_mul")), base_atk), "o dano do vínculo não saiu")
	# Golpes: no máximo 2 + 2, do tipo da espécie ou universais.
	for ally: Node2D in (_team.get("allies") as Array):
		var bag: Node = ally.get("bag")
		_check((bag.get("moves") as Array).size() <= 2 and (bag.get("buffs") as Array).size() <= 2, "golpes demais")
		_check((bag.get("moves") as Array).size() >= 1, "sem ataque")
		for m: Dictionary in (bag.get("moves") as Array):
			_check(str(m.get("kind", "")) != "buff", "buff nos ataques")
		for m: Dictionary in (bag.get("buffs") as Array):
			_check(str(m.get("kind", "")) == "buff", "ataque nos potenciadores")
	# Fator de dano: modo × melhorias × espécie × eficiência (0,5).
	var squirtle: Node2D = (_team.get("allies") as Array)[0]
	var combat := root.get_node("Combat")
	var mode_atk := float(root.get_node("RunConfig").call("atk_mul"))
	var st := Stats.play_stats(Stats.mon_of(int(squirtle.get("dex"))), Ivs.neutral())
	var want := mode_atk * float(st["sa"]) * 0.5
	_check(absf(float(squirtle.call("attack_factor", Stats.SPECIAL, "water")) - want) < 0.001, "attack_factor %f (esperado %f)" % [float(squirtle.call("attack_factor", Stats.SPECIAL, "water")), want])
	_check(is_equal_approx(float(combat.call("attack_mul_of", squirtle, Stats.SPECIAL, "water")), float(squirtle.call("attack_factor", Stats.SPECIAL, "water"))), "Combat não usa o fator do companheiro")
	# Potenciador do companheiro: vale para o jogador dentro da aura (× eficiência), não fora.
	var ally: Node2D = (_team.get("allies") as Array)[1]
	var pbuffs: Buffs = _player.get("buffs")
	var abuffs: Buffs = ally.get("buffs")
	var spd_before := pbuffs.spd_factor
	abuffs.cast(_moves["tailwind"], float(ally.get("buff_potency")))
	pbuffs.tick(0.0)
	_check(is_equal_approx(pbuffs.spd_factor, spd_before + 0.12 * 0.5), "buff do companheiro não chegou: %f" % pbuffs.spd_factor)
	_check(is_equal_approx(abuffs.spd_factor, 1.0 + 0.12 * 0.5), "companheiro não recebeu o próprio buff")
	ally.global_position = _player.global_position + Vector2(500, 0)
	pbuffs.tick(0.0)
	_check(is_equal_approx(pbuffs.spd_factor, spd_before), "buff valeu fora da aura: %f" % pbuffs.spd_factor)
	ally.global_position = _player.global_position + Vector2(150, 0)
	pbuffs.tick(0.0)
	_check(pbuffs.spd_factor > spd_before, "buff não voltou ao entrar na aura")
	# O buff do jogador chega ao companheiro e o melhor por canal vale (não soma).
	pbuffs.cast(_moves["tailwind"])
	abuffs.tick(0.0)
	_check(is_equal_approx(abuffs.spd_factor, 1.0 + 0.12), "buff do jogador no companheiro: %f" % abuffs.spd_factor)
	abuffs.clear()
	pbuffs.clear()
	# Modos de alvo.
	_kill_all()
	_modes()
	# Prepara a luta: um inimigo parado e resistente ao lado do companheiro 0, sem mais ninguém.
	_kill_all()
	_player.set("dev_god", true)
	squirtle.global_position = _player.global_position + Vector2(40, 0)
	var sid := int(_horde.call("species_index", 19))
	_victim = int(_horde.call("spawn", sid, squirtle.global_position + Vector2(120, 0)))
	var i := int(_horde.call("index_of", _victim))
	var hp: PackedFloat64Array = _horde.get("hp")
	hp[i] = BIG
	_horde.set("hp", hp)
	_horde.call("stun_for", i, 600.0)
	_hp0 = BIG
	squirtle.call("set_mode", 0)


func _modes() -> void:
	var a: Node2D = (_team.get("allies") as Array)[0]
	var sid := int(_horde.call("species_index", 19))
	var p := _player.global_position
	a.global_position = p + Vector2(60, 0)
	# Perto do companheiro, longe do jogador (dentro da correia de 380): "near_ally". No jogador e já ferindo: "hitter".
	var near_ally := int(_horde.call("spawn", sid, p + Vector2(250, 0)))
	var hitter := int(_horde.call("spawn", sid, p + Vector2(-200, 0)))
	var hi := int(_horde.call("index_of", hitter))
	var frames: PackedInt32Array = _horde.get("hit_frame")
	frames[hi] = Engine.get_physics_frames()
	_horde.set("hit_frame", frames)
	for ref in [near_ally, hitter]:
		var j := int(_horde.call("index_of", ref))
		_horde.call("stun_for", j, 600.0)
	a.call("set_mode", 0)
	_check(int(a.call("_pick_target")) == near_ally, "Agressivo deveria pegar o mais perto dele")
	a.call("set_mode", 1)
	_check(int(a.call("_pick_target")) == hitter, "Defensor deveria pegar quem feriu o jogador")
	frames[hi] = -1
	_horde.set("hit_frame", frames)
	_check(int(a.call("_pick_target")) == hitter, "Defensor sem ferido deveria pegar o mais perto do jogador")
	a.call("set_mode", 2)
	# Suporte só vê o que está a 60% do raio de procura dele (300 × 0,6 = 180): near_ally está a 190 dele.
	_check(int(a.call("_pick_target")) != near_ally, "Suporte caçou longe")


func _fight() -> void:
	var squirtle: Node2D = (_team.get("allies") as Array)[0]
	var i := int(_horde.call("index_of", _victim))
	_check(i >= 0, "a vítima sumiu")
	if i < 0:
		return
	var lost := _hp0 - float((_horde.get("hp") as PackedFloat64Array)[i])
	_check(lost > 0.0, "o companheiro não causou dano em 90 quadros (modo %s)" % str(squirtle.call("mode_name")))
	# Fica perto do jogador (correia) e não anda para longe.
	_check(squirtle.global_position.distance_to(_player.global_position) < 380.0, "o companheiro saiu da correia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
