extends SceneTree

## Efeitos especiais dos potenciadores (plano 2026-12-03-potenciadores, T4): atraso do Desejo, custo de vida por
## nível + Revancha, defesa por tipo do atacante (teto), arrasto de andar, e a Confusão (Meditação, Poder Cósmico).
## Uso: godot --headless --path . --script res://tools/check_buffs_t4.gd

var _fail := ""
var _scene: Node
var _frame := 0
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
	if _frame < 4:
		return false
	_run()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("BUFFS_T4_OK")
		quit()
	return true


func _run() -> void:
	var p := _scene.get_node("Charmander")
	var buffs: Buffs = p.get("buffs")
	# Desejo: a regeneração só entra depois de 3 s; recasts não reiniciam enquanto está ligado.
	buffs.cast(_moves["wish"])
	_check(buffs.regen_add == 0.0, "Desejo regenerou antes do atraso: %f" % buffs.regen_add)
	buffs.tick(2.9)
	_check(buffs.regen_add == 0.0, "Desejo regenerou aos 2,9 s")
	buffs.cast(_moves["wish"])
	buffs.tick(0.2)
	_check(is_equal_approx(buffs.regen_add, 2.0 * 2.4), "Desejo não entrou aos 3,1 s: %f" % buffs.regen_add)
	buffs.tick(30.0)
	buffs.cast(_moves["wish"])
	_check(buffs.regen_add == 0.0, "atraso não recomeçou depois de expirar")
	buffs.clear()
	# Custo de vida: nível × custo × vida atual, mín. 1; Revancha +1.
	var run := _scene.get_node("RunDirector")
	run.set("level", 10)
	p.set("dev_god", false)
	p.set("hp", 100.0)
	p.set("max_hp", 100.0)
	p.set("grit", 0)
	p.call("pay_buff_cost", _moves["belly-drum"])
	_check(is_equal_approx(float(p.get("hp")), 98.0), "Tambor nv10: vida %f (esperado 98)" % float(p.get("hp")))
	_check(int(p.get("grit")) == 1, "Tambor não deu Revancha")
	p.call("pay_buff_cost", _moves["curse"])
	_check(is_equal_approx(float(p.get("hp")), 98.0 * 0.99), "Maldição nv10: vida %f" % float(p.get("hp")))
	p.set("hp", 1.0)
	run.set("level", 500)
	p.call("pay_buff_cost", _moves["belly-drum"])
	_check(float(p.get("hp")) >= 1.0, "custo matou o jogador")
	p.set("hp", 100.0)
	p.set("grit", 0)
	p.call("pay_buff_cost", {"id": "wish"})
	_check(is_equal_approx(float(p.get("hp")), 100.0) and int(p.get("grit")) == 0, "golpe sem custo mexeu na vida")
	# Defesa por tipo: Lama Esportiva corta o Elétrico, não o resto; teto de 70%.
	var names: Array = root.get_node("Journal").get("types")
	var electric := names.find("electric")
	var fire := names.find("fire")
	_check(electric >= 0 and fire >= 0, "Journal sem os tipos")
	p.set("hp", 1000.0)
	p.set("max_hp", 1000.0)
	p.set("dmg_reduce", 0.0)
	p.set("_hurt_cd", 0.0)
	for i in 5:
		buffs.cast(_moves["mud-sport"])
	p.call("hurt", 100.0, "t", -1, electric, -1)
	_check(is_equal_approx(float(p.get("hp")), 1000.0 - 100.0 * (1.0 - 5.0 * 0.06)), "defType elétrico: hp %f" % float(p.get("hp")))
	p.set("hp", 1000.0)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", 100.0, "t", -1, fire, -1)
	_check(is_equal_approx(float(p.get("hp")), 900.0), "defType vazou para o fogo: %f" % float(p.get("hp")))
	p.set("hp", 1000.0)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", 100.0, "t", -1, fire, electric)
	_check(is_equal_approx(float(p.get("hp")), 1000.0 - 100.0 * (1.0 - 0.3)), "segundo tipo não conta: %f" % float(p.get("hp")))
	buffs.clear()
	# Arrasto de andar: Defesa de Ferro (drag 3% por acúmulo) e Lama Esportiva (2%).
	var base := float(p.call("speed_now"))
	for i in 5:
		buffs.cast(_moves["iron-defense"])
	_check(is_equal_approx(float(p.call("speed_now")), base * (1.0 - 0.03 * 5.0)), "arrasto da Defesa de Ferro: %f" % float(p.call("speed_now")))
	buffs.clear()
	# Confusão: Meditação põe Confusão extra, Poder Cósmico estende e reforça a Ressonância.
	_psychic(p, buffs)


func _psychic(p: Node, buffs: Buffs) -> void:
	var combat := root.get_node("Combat")
	var horde := _scene.get_node("Horda")
	p.set("dev_god", true)
	var move := {"id": "t4_psy", "type": "psychic", "cat": "special", "name": "teste"}
	var prof := int(combat.call("profile", move))
	var sid := int(horde.call("species_index", 19))
	var h := int(horde.call("spawn", sid, (p as Node2D).global_position + Vector2(400, 0)))
	var i := int(horde.call("index_of", h))
	var hp: PackedFloat64Array = horde.get("hp")
	hp[i] = 1.0e9
	horde.set("hp", hp)
	horde.call("stun_for", i, 600.0)
	combat.call("strike", h, 10.0, "teste", prof)
	_check(int(combat.call("conf_stacks", h)) == 1, "sem potenciador: 1 acúmulo por golpe")
	var base_left := float((horde.get("conf_left") as PackedFloat64Array)[int(horde.call("index_of", h))])
	for n in 5:
		buffs.cast(_moves["calm-mind"])
	_check(is_equal_approx(buffs.conf_add_rate, 0.2 * 5.0), "conf_add_rate %f" % buffs.conf_add_rate)
	combat.call("player_mul")
	var before := int(combat.call("conf_stacks", h))
	combat.call("strike", h, 10.0, "teste", prof)
	_check(int(combat.call("conf_stacks", h)) == before + 2, "Meditação não somou 1 acúmulo extra: %d → %d" % [before, int(combat.call("conf_stacks", h))])
	buffs.clear()
	for n in 5:
		buffs.cast(_moves["cosmic-power"])
	_check(is_equal_approx(buffs.conf_dur_add, 0.3 * 5.0) and is_equal_approx(buffs.mind_k_add, 0.1 * 5.0), "extras do Poder Cósmico")
	combat.call("player_mul")
	combat.call("strike", h, 10.0, "teste", prof)
	var left := float((horde.get("conf_left") as PackedFloat64Array)[int(horde.call("index_of", h))])
	_check(left > base_left + 1.4, "Confusão não durou mais: %f vs %f" % [left, base_left])


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
