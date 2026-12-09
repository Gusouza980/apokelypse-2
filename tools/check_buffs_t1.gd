extends SceneTree

## Motor dos potenciadores (plano 2026-12-03-potenciadores, T1): acúmulos e validade, melhor fonte por canal (sem
## soma), canais diferentes convivem, bônus por tipo no dano, e a integração no jogador (velocidade, redução, regen,
## lançamento por recarga, vagas).
## Uso: godot --headless --path . --script res://tools/check_buffs_t1.gd

var _fail := ""
var _scene: Node
var _frame := 0
var _moves: Dictionary


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	_unit()


func _unit() -> void:
	var b := Buffs.new()
	_check(not b.active() and is_equal_approx(b.atk_factor, 1.0), "estado inicial sujo")
	var def: Dictionary = _moves["defend-order"]
	for i in 7:
		b.cast(def)
	_check(b.stacks_of(&"defend-order") == 5, "acúmulos passam do máximo: %d" % b.stacks_of(&"defend-order"))
	_check(is_equal_approx(b.def_reduce, 5.0 * 0.09), "defesa 5 acúmulos: %f" % b.def_reduce)
	b.tick(6.9)
	_check(b.stacks_of(&"defend-order") == 5, "expirou antes dos 7 s")
	b.tick(0.2)
	_check(b.stacks_of(&"defend-order") == 0 and b.def_reduce == 0.0, "não expirou aos 7 s")
	# Melhor fonte por canal: duas de defesa não somam.
	b.cast(def)
	b.cast(def)
	b.cast(_moves["acid-armor"])
	var best := maxf(2.0 * 0.09, 1.0 * 0.10)
	_check(is_equal_approx(b.def_reduce, best), "defesa somou fontes: %f (esperado %f)" % [b.def_reduce, best])
	# Canais diferentes convivem; multi-stat.
	b.clear()
	b.cast(_moves["tailwind"])
	b.cast(_moves["quiver-dance"])
	_check(b.spd_factor > 1.0 + 0.12 - 0.001 and is_equal_approx(b.spd_factor, 1.0 + maxf(0.12, 0.07)), "spd melhor fonte: %f" % b.spd_factor)
	_check(is_equal_approx(b.cat_factor[1], 1.08) and is_equal_approx(b.def_reduce, 0.04), "multi-stat da Dança das Asas")
	# Bônus por tipo.
	b.clear()
	b.cast(_moves["electric-terrain"])
	_check(is_equal_approx(float(b.type_boost.get("electric", 0.0)), 0.09), "typeBoost 1 acúmulo")
	# Regeneração.
	b.clear()
	b.cast(_moves["moonlight"])
	b.cast(_moves["moonlight"])
	_check(is_equal_approx(b.regen_add, 3.4), "regen 2 acúmulos: %f" % b.regen_add)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame < 4:
		return false
	var p := _scene.get_node("Charmander")
	var bag: Node = p.get_node("MoveBag")
	var buffs: Buffs = p.get("buffs")
	var combat := root.get_node("Combat")
	p.set("dev_god", false)
	# Vagas: no máximo 2, sem repetir.
	_check(bool(bag.call("try_add_buff", "tailwind")), "não equipou o 1º")
	_check(not bool(bag.call("try_add_buff", "tailwind")), "equipou repetido")
	_check(bool(bag.call("try_add_buff", "defend-order")), "não equipou o 2º")
	_check(not bool(bag.call("try_add_buff", "moonlight")), "passou de 2 vagas")
	_check(not bool(bag.call("try_add_buff", "tackle")), "equipou golpe que não é buff")
	# Lança no primeiro quadro e depois por recarga.
	var base_spd := float(p.get("speed_base")) * float(p.get("spd_mul"))
	p.get("caster").call("tick_buffs", 0.0)
	_check(buffs.stacks_of(&"tailwind") == 1 and buffs.stacks_of(&"defend-order") == 1, "primeiro lançamento não foi imediato")
	p.get("caster").call("tick_buffs", 0.1)
	_check(buffs.stacks_of(&"tailwind") == 1, "lançou antes da recarga")
	p.get("caster").call("tick_buffs", 0.8)
	_check(buffs.stacks_of(&"tailwind") == 2, "não lançou na recarga")
	_check(is_equal_approx(float(p.call("speed_now")), base_spd * (1.0 + 2.0 * 0.12)), "velocidade: %f" % float(p.call("speed_now")))
	var red := minf(0.8, float(p.get("dmg_reduce")) + buffs.def_reduce)
	_check(is_equal_approx(float(p.call("reduction_now")), red), "redução: %f" % float(p.call("reduction_now")))
	# Dano: o tipo elétrico ganha com Campo Elétrico, o fogo não.
	var before_e: float = combat.call("attack_mul", 1, "electric")
	var before_f: float = combat.call("attack_mul", 1, "fire")
	buffs.cast(_moves["electric-terrain"])
	combat.call("player_mul")
	var after_e: float = combat.call("attack_mul", 1, "electric")
	var after_f: float = combat.call("attack_mul", 1, "fire")
	_check(absf(after_e / before_e - 1.09) < 0.001, "typeBoost elétrico: %f" % (after_e / before_e))
	_check(absf(after_f - before_f) < 0.0001, "typeBoost vazou para o fogo")
	# Regeneração entra no total.
	buffs.cast(_moves["moonlight"])
	_check(is_equal_approx(float(p.call("regen_total")), float(p.get("regen")) + 1.7), "regen_total")
	# Expira com o tempo.
	buffs.tick(20.0)
	_check(not buffs.active(), "seguiu ativo após 20 s")
	_check(is_equal_approx(float(p.call("speed_now")), base_spd), "velocidade não voltou")
	if _fail != "":
		push_error(_fail)
		quit(1)
		return true
	print("BUFFS_T1_OK")
	quit()
	return true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
