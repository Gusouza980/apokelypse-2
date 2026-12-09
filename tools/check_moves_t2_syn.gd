extends SceneTree

## Melhorias especiais de nível (plano 2026-12-04-ataques-erros-e-evolucao, T2): etiquetas dos 188 golpes iguais às do
## web (tools/fixtures/web_move_tags.json), todo golpe que pede uma melhoria tem essa melhoria, ela só sai com golpe
## compatível, e cada uma faz o efeito.
## Uso: godot --headless --path . --script res://tools/check_moves_t2_syn.gd

var _fail := ""
var _frame := 0
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _offer: GDScript
var _moves: Dictionary


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame < 5:
		return false
	_run()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("MOVES_T2_OK")
		quit()
	return true


func _move(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["lvl"] = 1
	return m


func _take(id: String, times := 1) -> void:
	for i in times:
		var stacks: Dictionary = _player.get("stat_stacks")
		var order: Array = _player.get("stat_order")
		stacks[id] = int(stacks.get(id, 0)) + 1
		if not order.has(id):
			order.append(id)
	_player.call("rebuild_stats")
	_combat.call("player_mul")


func _reset() -> void:
	(_player.get("stat_stacks") as Dictionary).clear()
	(_player.get("stat_order") as Array).clear()
	_player.call("rebuild_stats")
	_player.set("frenzy_n", 0)
	_player.set("frenzy_t", 0.0)


func _kill_all() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")


func _spawn(at: Vector2, hp := 1.0e6) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := int(_horde.call("index_of", h))
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = hp
	maxes[i] = hp
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	_horde.call("stun_for", i, 600.0)
	return h


func _run() -> void:
	_player = _scene.get_node("Charmander")
	_horde = _scene.get_node("Horda")
	_combat = root.get_node("Combat")
	_offer = load("res://scripts/level_offer.gd") as GDScript
	_player.set("dev_god", true)
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	# Etiquetas iguais às do web.
	var web: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://tools/fixtures/web_move_tags.json")) as Dictionary)["tags"]
	for id: String in _moves:
		if not web.has(id):
			continue # golpe que só existe no port (plano golpes-lutador): as etiquetas saem da forma, como as dos outros
		var want: Array = web[id]
		var got: Array = _offer.call("tags_of", _moves[id])
		var a := want.duplicate()
		var b := got.duplicate()
		a.sort()
		b.sort()
		_check(a == b, "etiquetas de %s: port %s, web %s" % [id, str(got), str(want)])
	# Todo golpe que pede uma melhoria a tem na lista.
	var have := {}
	for spec: Dictionary in (_offer.get_script_constant_map()["STATS"] as Array):
		have[str(spec["id"])] = spec
	for id: String in _moves:
		var need := str((_moves[id] as Dictionary).get("evo_needs", ""))
		_check(need == "" or have.has(need), "%s pede %s, que não existe" % [id, need])
	# Ofertas: só com golpe compatível.
	var bag: Node = _player.get_node("MoveBag")
	(bag.get("moves") as Array).clear()
	bag.call("try_add", "water-gun")
	var seen := _offered(bag, 400)
	for no in ["syn_mine", "syn_dash", "syn_turret", "syn_multi", "syn_vortex", "syn_meteor", "syn_toxin", "syn_blaze", "syn_mind", "syn_frenzy", "syn_grit", "syn_aura"]:
		_check(not seen.has(no), "ofereceu %s só com Jato d'Água" % no)
	_check(seen.has("pspd") and seen.has("syn_cover"), "Impulso ou Cobertura nunca saíram")
	(bag.get("moves") as Array).clear()
	bag.call("try_add", "toxic-spikes")
	bag.call("try_add", "trick-room")
	seen = _offered(bag, 600)
	for yes in ["syn_mine", "syn_toxin", "syn_vortex", "syn_mind"]:
		_check(seen.has(yes), "nunca ofereceu %s com golpe compatível" % yes)
	_check(not seen.has("syn_dash") and not seen.has("syn_meteor"), "ofereceu melhoria sem golpe")
	_effects()


func _offered(bag: Node, times: int) -> Dictionary:
	var seen := {}
	for i in times:
		for card: Dictionary in (_offer.call("build", bag, {}, []) as Array):
			if str(card["kind"]) == "stat":
				seen[str(card["id"])] = true
	return seen


func _effects() -> void:
	var caster: Node = _player.get("caster")
	# Campo minado: raio ×1,3 e dano ×1,2; teto de 2.
	_reset()
	var spikes := _move("toxic-spikes")
	var base := float(_combat.call("reach_of", _player, spikes))
	_take("syn_mine")
	_check(is_equal_approx(float(_combat.call("reach_of", _player, spikes)) / base, 1.3), "minas maiores")
	_check(is_equal_approx(float(_player.call("kind_dmg_mul", spikes)), 1.2), "minas mais fortes")
	_take("syn_mine", 1)
	_check(is_equal_approx(float(_player.get("mine_size")), 1.3 * 1.3), "teto do Campo minado")
	# Embestida.
	_reset()
	var dash := _move("quick-attack")
	_take("syn_dash")
	_check(is_equal_approx(float(_player.call("kind_cd_mul", dash)), 0.85) and is_equal_approx(float(_player.call("kind_dmg_mul", dash)), 1.2), "Embestida")
	_check(is_equal_approx(float(_player.call("kind_cd_mul", spikes)), 1.0), "Embestida vazou")
	# Aura ampla.
	_reset()
	var aura := _move("powder-snow")
	base = float(_combat.call("reach_of", _player, aura))
	_take("syn_aura")
	_check(is_equal_approx(float(_combat.call("reach_of", _player, aura)) / base, 1.25), "Aura ampla")
	# Cobertura: +12% fora do tipo principal (Charmander: Fogo).
	_reset()
	var water := float(_combat.call("attack_mul", 1, "water"))
	var fire := float(_combat.call("attack_mul", 1, "fire"))
	_take("syn_cover")
	_check(is_equal_approx(float(_combat.call("attack_mul", 1, "water")) / water, 1.12), "Cobertura")
	_check(is_equal_approx(float(_combat.call("attack_mul", 1, "fire")), fire), "Cobertura no tipo principal")
	# Impulso e Rajada extra: cópia do golpe no lançamento.
	_reset()
	var pins := _move("bullet-seed")
	_take("pspd")
	_take("syn_multi")
	var out: Dictionary = caster.call("_adjusted", pins)
	_check(is_equal_approx(float(out["speed"]), float(pins["speed"]) * 1.15), "Impulso")
	_check(int(out["hitsMin"]) == int(pins["hitsMin"]) + 1 and int(out["hitsMax"]) == int(pins["hitsMax"]) + 1, "Rajada extra")
	_check(int(pins["hitsMin"]) == int(_moves["bullet-seed"]["hitsMin"]), "Rajada mexeu no golpe")
	# Aguante.
	_reset()
	_take("syn_grit")
	_check(int(_player.call("grit_cap")) == 7 and is_equal_approx(float(_player.call("grit_time")), 6.0), "Aguante")
	# Chuva extra: Granizo cai um a mais e mais rápido.
	_reset()
	_kill_all()
	var area := _area()
	var hail := _move("hail")
	area.call("cast", hail, _player, 5.0, Color.WHITE)
	var n0 := _count_kind(area)
	var life0 := _first_life(area)
	_clear_area(area)
	_take("syn_meteor")
	area.call("cast", hail, _player, 5.0, Color.WHITE)
	_check(_count_kind(area) == n0 + 1, "Chuva extra: %d vs %d" % [_count_kind(area), n0])
	_check(is_equal_approx(_first_life(area), life0 * 0.8), "queda mais rápida")
	_clear_area(area)
	# Redemoinho extra: um a mais, puxa +20%.
	_reset()
	_kill_all()
	_spawn(_player.global_position + Vector2(60, 0))
	_spawn(_player.global_position + Vector2(-90, 0))
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	var tomb := _move("sand-field")
	tomb.erase("zone")
	area.call("cast", tomb, _player, 5.0, Color.WHITE)
	var v0 := _count_kind(area)
	var pull0 := float((area.get("pull") as PackedFloat32Array)[0])
	_clear_area(area)
	_take("syn_vortex")
	area.call("cast", tomb, _player, 5.0, Color.WHITE)
	_check(_count_kind(area) == v0 + 1, "Redemoinho extra: %d vs %d" % [_count_kind(area), v0])
	_check(is_equal_approx(float((area.get("pull") as PackedFloat32Array)[0]), pull0 * 1.2), "puxa mais")
	_clear_area(area)
	# Virulência: +1 acúmulo.
	_reset()
	_kill_all()
	var h := _spawn(_player.global_position + Vector2(60, 0))
	_take("syn_toxin")
	_combat.call("ignite", h, 1)
	_check(int(_combat.call("burn_stacks", h)) == 2, "Virulência na queimadura: %d" % int(_combat.call("burn_stacks", h)))
	_combat.call("poison", h, 1)
	_check(int(_combat.call("poison_stacks", h)) == 2, "Virulência no veneno")
	# Incêndio: morrer queimado passa metade aos 2 mais perto.
	_reset()
	_kill_all()
	_take("syn_blaze")
	var dying := _spawn(_player.global_position + Vector2(100, 0), 10.0)
	var near1 := _spawn(_player.global_position + Vector2(130, 0))
	var near2 := _spawn(_player.global_position + Vector2(160, 0))
	var far := _spawn(_player.global_position + Vector2(240, 0))
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	_combat.call("ignite", dying, 8)
	_combat.call("hurt", dying, 1.0e6, "teste", -1)
	_check(int(_combat.call("burn_stacks", near1)) == 4 and int(_combat.call("burn_stacks", near2)) == 4, "Incêndio: %d %d" % [int(_combat.call("burn_stacks", near1)), int(_combat.call("burn_stacks", near2))])
	_check(int(_combat.call("burn_stacks", far)) == 0, "Incêndio passou longe demais")
	# Mente aberta: Confusão dura mais.
	_reset()
	_kill_all()
	var c := _spawn(_player.global_position + Vector2(60, 0))
	var prof := int(_combat.call("profile", {"id": "t2_psy", "type": "psychic", "name": "t"}))
	_combat.call("strike", c, 1.0, "t", prof)
	var left0 := float((_horde.get("conf_left") as PackedFloat64Array)[int(_horde.call("index_of", c))])
	_take("syn_mind", 2)
	_combat.call("strike", c, 1.0, "t", prof)
	var left1 := float((_horde.get("conf_left") as PackedFloat64Array)[int(_horde.call("index_of", c))])
	_check(is_equal_approx(left1 - left0, 2.0), "Mente aberta: %f" % (left1 - left0))
	# Frenesi: acertar quem está quase morto sobe acúmulo; mais dano de Dragão e velocidade.
	_reset()
	_kill_all()
	_take("syn_frenzy")
	var low := _spawn(_player.global_position + Vector2(60, 0), 1000.0)
	var hps: PackedFloat64Array = _horde.get("hp")
	hps[int(_horde.call("index_of", low))] = 200.0
	_horde.set("hp", hps)
	var dprof := int(_combat.call("profile", {"id": "t2_dragon", "type": "dragon", "name": "t", "kind": "melee"}))
	var speed := float(_player.call("speed_now"))
	_combat.call("strike", low, 10.0, "t", dprof)
	_check(int(_player.get("frenzy_n")) == 1, "Frenesi não subiu")
	_check(is_equal_approx(float(_player.call("speed_now")), speed * 1.03), "velocidade do Frenesi")
	var before := float((_horde.get("hp") as PackedFloat64Array)[int(_horde.call("index_of", low))])
	_combat.call("strike", low, 100.0, "t", dprof)
	var lost := before - float((_horde.get("hp") as PackedFloat64Array)[int(_horde.call("index_of", low))])
	# 100 × 1,06 (Frenesi) × regra do Dragão com o alvo a 184/1000 (depois do 1º golpe): 1 + 0,75 × 0,816 = 1,612 → 170.
	_check(is_equal_approx(lost, 170.0), "dano do Frenesi: %f" % lost)
	# Torreta extra.
	_reset()
	_take("syn_turret")
	_check(int(_player.get("turret_add")) == 1, "Torreta extra")


func _area() -> Node:
	var world := get_first_node_in_group("world")
	for c in world.get_children():
		if c.name == "AreaSystem":
			return c
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _count_kind(area: Node) -> int:
	return int(area.get("count"))


func _first_life(area: Node) -> float:
	return float((area.get("life") as PackedFloat32Array)[0])


func _clear_area(area: Node) -> void:
	area.set("count", 0)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
