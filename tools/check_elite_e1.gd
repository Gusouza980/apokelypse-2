extends SceneTree

## Elites, lógica (plano 2026-12-08-elites, E1): calendário com seed, 1 ou 2 vivos, 1 ou 2 afixos sem choque, vida/dano/XP,
## sem elite em luta de chefe, espólio ao cair, bônus de objeto contra elite.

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
	print("ERROR: %s" % _fail if _fail != "" else "ELITE_E1_OK")
	quit(1 if _fail != "" else 0)
	return true


func _free_elites(er: Node) -> void:
	for n: Node in er.call("alive"):
		n.free()


## Chegadas contam desde o presságio (E3): o elite surge `omen_secs` s depois, mas o calendário decide no início dele.
func _count(er: Node) -> int:
	return int(er.call("alive").size()) + int(er.call("pending"))


## Deixa os presságios em curso terminarem (o elite surge), sem o calendário soltar outro.
func _settle(er: Node) -> void:
	for k in 40:
		if int(er.call("pending")) == 0:
			return
		er.call("_physics_process", 0.05)


## Roda o calendário de 0 a 900 s (passo 1 s), apagando cada elite ao nascer; devolve os segundos em que a chegada começou.
func _sim(er: Node, run: Node) -> Array[float]:
	root.get_node("Rng").call("begin_run", 1)
	er.call("reset")
	var out: Array[float] = []
	var t := 0.0
	while t < 900.0:
		t += 1.0
		run.set("time", t)
		var before := _count(er)
		er.call("_physics_process", 1.0)
		er.set("_scan", 0.0)
		if _count(er) > before:
			out.append(t)
		_free_elites(er)
	return out


func _run() -> void:
	var run := get_first_node_in_group("run")
	var er := run.get_node("Elite")
	_check(er != null and er.is_in_group("elite_run"), "nó Elite no RunDirector")
	var E := load("res://scripts/elite.gd")

	# Calendário: primeiro entre 180 e 200 s, depois 80 a 100 s entre elites; igual com a mesma seed.
	var a := _sim(er, run)
	var b := _sim(er, run)
	_check(a == b and a.size() >= 5, "calendário determinístico (%s)" % str(a))
	_check(a[0] >= 180.0 and a[0] <= 201.0, "primeiro elite em %s" % a[0])
	for i in range(1, a.size()):
		var gap := a[i] - a[i - 1]
		_check(gap >= 79.0 and gap <= 101.0, "intervalo %s" % gap)

	# Quantos vivos: 1 até o min 12, 2 depois.
	run.set("time", 600.0)
	er.set("_next", 0.0)
	er.set("_scan", 0.0)
	er.call("_physics_process", 0.1)
	er.set("_next", 0.0)
	er.set("_scan", 0.0)
	er.call("_physics_process", 0.1)
	_settle(er)
	_check(er.call("alive").size() == 1, "1 vivo antes dos 12 min: %d" % er.call("alive").size())
	_free_elites(er)
	run.set("time", 800.0)
	for k in 3:
		er.set("_next", 0.0)
		er.set("_scan", 0.0)
		er.call("_physics_process", 0.1)
	_settle(er)
	_check(er.call("alive").size() == 2, "2 vivos depois dos 12 min: %d" % er.call("alive").size())
	_free_elites(er)

	# Sem elite em luta de chefe.
	var hold := Node.new()
	hold.add_to_group("rift_hold")
	root.add_child(hold)
	run.set("time", 800.0)
	er.set("_next", 0.0)
	er.set("_scan", 0.0)
	er.call("_physics_process", 0.1)
	_settle(er)
	_check(_count(er) == 0 and bool(er.call("boss_fight")), "luta de chefe segura o elite")
	hold.free()

	# Afixos: 1 antes dos 10 min, 2 depois, nunca Reflexo + Escudo de Raios, sem repetir.
	_check(int(E.call("affix_count", 599.0)) == 1 and int(E.call("affix_count", 600.0)) == 2, "1 afixo e 2 a partir dos 10 min")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := {}
	for i in 500:
		var ids: Array = E.call("pick_affixes", 2, rng)
		_check(ids.size() == 2 and ids[0] != ids[1], "2 afixos distintos")
		_check(not (ids.has("reflect") and ids.has("rayshield")), "Reflexo e Escudo não se juntam: %s" % str(ids))
		for id: Variant in ids:
			seen[id] = true
	_check(seen.size() == 8, "os 8 afixos saem: %d" % seen.size())

	# Vida ×5, dano ×1,4, XP ×6 e grupo elite.
	var def: Dictionary = (load("res://scripts/shiny_wild.gd") as GDScript).call("def_of", null, 19, -1)
	def = def.duplicate(true)
	def["hp"] = 10
	def["dmg"] = 6
	def["spd"] = 50
	def["xp"] = 4
	var ids_f: Array[String] = ["blink"]
	var e: Node2D = E.call("spawn", self, def, Vector2(100000, 100000), 2.0, 1.5, 1.0, ids_f)
	_check(e != null and e.is_in_group("elite"), "nasceu elite")
	_check(_near(float(e.get("max_hp")), 100.0), "vida 10 × 2 × 5: %s" % e.get("max_hp"))
	_check(_near(float(e.get("touch")), 12.6), "dano 6 × 1,5 × 1,4: %s" % e.get("touch"))
	_check(int(e.get("xp_value")) == 24, "XP 4 × 6: %s" % e.get("xp_value"))
	_check((e.get("affixes") as Array) == ["blink"], "afixos guardados")

	# Bônus de objeto contra elite (Presa Navalha).
	var bag: Object = get_first_node_in_group(load("res://scripts/held_bag.gd").GROUP)
	_check(bag != null, "jogador tem bolsa de objetos")
	if bag != null:
		bag.set("elite", 1.25)
		_check(_near(float(bag.call("elite_mul", int(root.get_node("Combat").call("ref_of", e)))), 1.25), "objeto +25% contra elite")
		bag.set("elite", 1.0)

	# Espólio: 12 pilhas de moedas e 1 ticket.
	var before := _count_pickups()
	e.call("hurt", 1.0e9, "t")
	var after := _count_pickups()
	_check(after["coin"] - before["coin"] == 12, "12 pilhas de moedas: %d" % (after["coin"] - before["coin"]))
	_check(after["ticket"] - before["ticket"] >= 1, "ticket garantido")
	_check(_near_all_coins(5), "moeda vale 5")


func _count_pickups() -> Dictionary:
	var out := {"coin": 0, "ticket": 0}
	for n in get_nodes_in_group("pickup"):
		var k := str(n.get("kind"))
		if out.has(k):
			out[k] += 1
	return out


func _near_all_coins(v: int) -> bool:
	for n in get_nodes_in_group("pickup"):
		if str(n.get("kind")) == "coin" and int(n.get("value")) != v and int(n.get("value")) != 1:
			return false
	return true
