extends SceneTree

## Elites, afixos (plano 2026-12-08-elites, E2): Espelho, Escudo de Raios, Reflexo, Salto, Invocador, Trampeiro, Sifão e Furioso
## com os números do web.

var _scene: Node
var _frames := 0
var _fail := ""
var _P: Node2D
var _rn: Node
var _ids: Array[String] = []


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(a: float, b: float, eps := 1e-3) -> bool:
	return absf(a - b) < eps


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	_body()
	print("ERROR: %s" % _fail if _fail != "" else "ELITE_E2_OK")
	quit(1 if _fail != "" else 0)
	return true


func _elite(affixes: Array[String], at_player := true, max_hp := 1000.0) -> Node2D:
	var E := load("res://scripts/elite.gd")
	var def: Dictionary = (load("res://scripts/shiny_wild.gd") as GDScript).call("def_of", null, 19, -1)
	def = def.duplicate(true)
	def["hp"] = max_hp / 5.0
	def["dmg"] = 10
	def["spd"] = 50
	var at := _P.global_position + Vector2(120, 0) if at_player else Vector2(100000, 100000)
	var e: Node2D = E.call("spawn", self, def, at, 1.0, 1.0, 1.0, affixes)
	e.set("stun_t", 0.0)
	return e


func _hit(e: Node2D, amount: float, nome: String, crit := false) -> float:
	var before := float(e.get("hp"))
	root.get_node("Combat").set("crit_now", crit)
	root.get_node("Combat").call("hurt", int(root.get_node("Combat").call("ref_of", e)), amount, nome)
	root.get_node("Combat").set("crit_now", false)
	return before - float(e.get("hp"))


func _tick(e: Node2D, secs: float, step := 0.1) -> void:
	var fx: Node = e.get_node("Affix")
	var t := 0.0
	while t < secs:
		fx.call("_physics_process", step)
		t += step


func _body() -> void:
	_P = get_first_node_in_group("player")
	_rn = get_first_node_in_group("run")
	var E := load("res://scripts/elite.gd")
	var J := root.get_node("Journal")
	var types: Array = J.get("types")
	_P.set("max_hp", 100000.0)
	_P.set("hp", 100000.0)
	# nomes dos golpes (moves.json)
	_check(int(E.call("move_type", "Brasa")) == types.find("fire") and int(E.call("move_class", "Brasa")) == 2, "Brasa: fogo, projétil")
	_check(int(E.call("move_class", "Bolha")) == 1 and int(E.call("move_class", "Investida")) == 0, "Bolha é área, Investida é corpo a corpo")

	# ESPELHO: o tipo que mais machucou nos últimos 15 s leva ×0,5, recalculado a cada 8 s.
	var e := _elite(["mirror"], false)
	var fx: Node = e.get_node("Affix")
	_check(int(E.get("watch")) == 1, "Espelho liga o histórico")
	for i in 5:
		root.get_node("Combat").call("hurt", int(root.get_node("Combat").call("ref_of", e)), 10.0, "Brasa")
	root.get_node("Combat").call("hurt", int(root.get_node("Combat").call("ref_of", e)), 10.0, "Bolha")
	fx.set("mirror_t", 0.0)
	fx.call("_physics_process", 0.1)
	_check(int(fx.get("mirror_type")) == types.find("fire"), "Espelho escolhe Fogo (tipo mais usado)")
	_check(_near(_hit(e, 100.0, "Brasa"), 50.0, 0.6), "Fogo cortado pela metade")
	_check(_near(_hit(e, 100.0, "Bolha"), 100.0, 0.6), "Água normal")
	e.free()
	_check(int(E.get("watch")) == 0, "o histórico desliga quando o elite sai")

	# ESCUDO DE RAIOS: 30% da vida; projétil sangra 20%; área e crítico quebram.
	e = _elite(["rayshield"], false)
	fx = e.get_node("Affix")
	_check(_near(float(fx.get("shield")), 300.0), "escudo 30%% de 1000: %s" % fx.get("shield"))
	_check(_near(_hit(e, 100.0, "Brasa"), 20.0, 0.6) and _near(float(fx.get("shield")), 300.0), "projétil só sangra 20% e não gasta o escudo")
	_check(_near(_hit(e, 100.0, "Onda de Calor"), 0.0, 0.6) and _near(float(fx.get("shield")), 200.0), "área gasta o escudo")
	_check(_near(_hit(e, 50.0, "Brasa", true), 0.0, 0.6) and _near(float(fx.get("shield")), 150.0), "crítico gasta o escudo")
	_hit(e, 200.0, "Onda de Calor")
	_check(_near(_hit(e, 100.0, "Brasa"), 100.0, 0.6), "sem escudo, dano cheio")
	e.free()

	# REFLEXO: projétil devolve 30% (teto 4% da vida do jogador), recarga 0,5 s; área não ativa.
	e = _elite(["reflect"], false)
	fx = e.get_node("Affix")
	_P.set("hp", 100000.0)
	_P.set("_hurt_cd", 0.0)
	_P.set("shield_t", 0.0)
	_hit(e, 100.0, "Brasa")
	var lost := 100000.0 - float(_P.get("hp"))
	_check(lost >= 29.0 and lost <= 31.0, "Reflexo devolveu 30%%: %s" % lost)
	var hp1 := float(_P.get("hp"))
	_P.set("_hurt_cd", 0.0)
	_hit(e, 100.0, "Brasa")
	_check(_near(float(_P.get("hp")), hp1), "recarga de 0,5 s")
	fx.set("refl_cd", 0.0)
	_P.set("_hurt_cd", 0.0)
	_hit(e, 100.0, "Onda de Calor")
	_check(_near(float(_P.get("hp")), hp1), "área não ativa o Reflexo")
	fx.set("refl_cd", 0.0)
	_P.set("_hurt_cd", 0.0)
	_hit(e, 1.0e6, "Brasa")
	_check(100000.0 - float(_P.get("hp")) - lost <= 4001.0, "teto de 4% da vida do jogador")
	_P.set("hp", 100000.0)
	e.free()

	# SALTO: aviso de 0,8 s com zona de dano e depois teleporta para perto do jogador.
	e = _elite(["blink"])
	fx = e.get_node("Affix")
	var horde := get_first_node_in_group("horde")
	var zones0: int = horde.hazards.count
	_tick(e, 4.0)
	_check(horde.hazards.count == zones0 and float(fx.get("blink_left")) < 0.0, "ainda não saltou aos 4 s")
	_tick(e, 0.4)
	_check(horde.hazards.count == zones0 + 1 and float(fx.get("blink_left")) > 0.0, "marcou o ponto do Salto")
	var spot: Vector2 = fx.get("blink_at")
	var d := spot.distance_to(_P.global_position)
	_check(d >= 69.0 and d <= 135.0, "ponto a 70–130 px do jogador: %s" % d)
	_tick(e, 0.9)
	_check(e.global_position.distance_to(spot) < 0.01, "teleportou para o ponto")
	e.free()

	# INVOCADOR: 3 capangas a cada 6 s, até 6 vivos.
	e = _elite(["summoner"])
	fx = e.get_node("Affix")
	var alive0: int = horde.alive_count()
	_tick(e, 3.2)
	_check((fx.get("minions") as PackedInt32Array).size() == 3 and horde.alive_count() == alive0 + 3, "3 capangas aos 3 s")
	_tick(e, 6.0)
	_check((fx.get("minions") as PackedInt32Array).size() == 6, "6 capangas")
	_tick(e, 6.0)
	_check((fx.get("minions") as PackedInt32Array).size() == 6 and horde.alive_count() == alive0 + 6, "teto de 6 vivos")
	e.free()

	# TRAMPEIRO: poças perto do jogador, lentidão ao pisar, 4 no máximo, 9 s de vida.
	e = _elite(["trapper"])
	fx = e.get_node("Affix")
	_tick(e, 2.2)
	_check((fx.get("pool_pos") as PackedVector2Array).size() == 1, "1ª poça aos 2 s")
	var pp: Vector2 = (fx.get("pool_pos") as PackedVector2Array)[0]
	_check(pp.distance_to(_P.global_position) <= 61.0, "poça a até 60 px do jogador")
	_tick(e, 13.0)
	_check((fx.get("pool_pos") as PackedVector2Array).size() <= 4, "no máximo 4 poças")
	_P.set("slow_t", 0.0)
	var pools: PackedVector2Array = fx.get("pool_pos")
	_P.global_position = pools[pools.size() - 1]
	var ages: PackedFloat32Array = fx.get("pool_age")
	ages[ages.size() - 1] = 1.0
	fx.set("pool_age", ages)
	fx.call("_physics_process", 0.05)
	_check(float(_P.get("slow_t")) > 0.0, "pisar na poça atrasa")
	e.free()
	_P.global_position = Vector2.ZERO

	# SIFÃO: depois de 12 s rouba 4% do XP do nível e 4 moedas a cada 3 s; devolve ao cair.
	e = _elite(["siphon"])
	fx = e.get_node("Affix")
	_rn.set("xp", 30.0)
	_rn.set("xp_next", 100)
	_rn.set("pickup_coins", 10)
	_tick(e, 11.5)
	_check(_near(float(_rn.get("xp")), 30.0), "não rouba antes dos 12 s")
	_tick(e, 0.8)
	_check(_near(float(_rn.get("xp")), 26.0) and int(_rn.get("pickup_coins")) == 6, "roubou 4 XP e 4 moedas: %s / %s" % [_rn.get("xp"), _rn.get("pickup_coins")])
	_tick(e, 3.0)
	_check(int(fx.get("stolen_xp")) == 8 and int(fx.get("stolen_coins")) == 8, "somou o roubado")
	var gems0 := get_nodes_in_group("pickup").size()
	e.call("hurt", 1.0e9, "t")
	_check(get_nodes_in_group("pickup").size() > gems0 + 12, "devolveu o roubado ao cair")

	# FURIOSO: +7% de velocidade e dano por 10% de vida perdida.
	e = _elite(["furious"], false)
	var spd0 := float(e.get("speed"))
	var tou0 := float(e.get("touch"))
	e.set("hp", 500.0)
	_tick(e, 0.2)
	_check(_near(float(e.get("speed")), spd0 * pow(1.07, 5.0), 0.01) and _near(float(e.get("touch")), tou0 * pow(1.07, 5.0), 0.01), "Furioso com 50%% de vida: ×1,07^5")
	e.set("hp", 10.0)
	_tick(e, 0.2)
	_check(int(e.get_node("Affix").get("rage")) == 9 and _near(float(e.get("speed")), spd0 * pow(1.07, 9.0), 0.01), "teto de 9 degraus")
	e.free()
