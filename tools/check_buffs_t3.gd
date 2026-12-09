extends SceneTree

## HUD, pausa e visual dos potenciadores (plano 2026-12-03-potenciadores, T3): o dock mostra sempre as 2 vagas
## (vazia = "+", cheia = emblema com acúmulos e tempo), a ficha MoveSheet fala dos canais, a aba Ataques da pausa lista
## os potenciadores, e o jogador acende anel e elipse ao lançar.
## Uso: godot --headless --path . --script res://tools/check_buffs_t3.gd

var _fail := ""
var _scene: Node
var _frame := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 4:
		_part1()
		return false
	if _frame == 6:
		_part2()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("BUFFS_T3_OK")
			quit()
		return true
	return false


func _part1() -> void:
	var hud: Node = _scene.get_node("HUD")
	var player := _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	var dock: Node = hud.call("piece", "Dock")
	player.set("dev_god", true)
	hud.call("_process", 0.016)
	# Sem potenciador: as 2 vagas existem, vazias.
	var empty := _buff_slots(dock)
	_check(empty.size() == 2, "dock sem as 2 vagas de potenciador: %d" % empty.size())
	_check(((dock.get("_group_title")) as PackedStringArray).has("POTENCIADORES"), "sem o grupo Potenciadores")
	for s: Dictionary in empty:
		_check(str(s["kind"]) == "", "vaga vazia com conteúdo")
	# Equipa um e lança: o dock mostra o emblema com os acúmulos.
	_check(bool(bag.call("try_add_buff", "tailwind")), "tailwind")
	player.get("caster").call("tick_buffs", 0.0)
	player.get("caster").call("tick_buffs", 0.9)
	hud.call("_process", 0.016)
	var slots := _buff_slots(dock)
	_check(slots.size() == 2 and str(slots[0]["kind"]) == "buff" and str(slots[0]["id"]) == "tailwind", "vaga 1 sem o tailwind: %s" % str(slots))
	_check(str(slots[1]["kind"]) == "", "vaga 2 deveria estar vazia")
	var stacks: PackedInt32Array = dock.get("_slot_stacks")
	var kinds: PackedStringArray = dock.get("_slot_kind")
	var idx := kinds.find("buff")
	_check(idx >= 0 and stacks[idx] == 2, "acúmulos no dock: %s" % str(stacks))
	# Expira: vira apagado, mas continua na vaga.
	(player.get("buffs") as Buffs).tick(30.0)
	hud.call("_process", 0.016)
	_check(int((dock.get("_slot_stacks") as PackedInt32Array)[idx]) == 0, "acúmulos não zeraram no dock")
	_check(_buff_slots(dock)[0]["id"] == "tailwind", "buff expirado saiu da vaga")
	# Ficha: linhas e efeitos falam dos canais.
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var sheet := load("res://scripts/move_sheet.gd") as GDScript
	var fx: Array[String] = sheet.call("effects", moves["quiver-dance"])
	_check(fx.size() >= 5 and "Ataque especial" in fx[0] and "+8%" in fx[0] and "até +40%" in fx[0], "efeitos: %s" % str(fx))
	var rows: Array[Dictionary] = sheet.call("rows", {}, moves["moonlight"], 1.0, 1.0)
	var labels: Array = rows.map(func(r: Dictionary) -> String: return str(r["label"]))
	_check(labels.has("Acúmulos máx.") and labels.has("Duração") and labels.has("Regeneração por acúmulo"), "linhas: %s" % str(labels))
	var next: Dictionary = sheet.call("next_of", moves["moonlight"].merged({"lvl": 1}))
	var rows2: Array[Dictionary] = sheet.call("rows", moves["moonlight"].merged({"lvl": 1}), next, 1.0, 1.0)
	var stk: Dictionary = rows2.filter(func(r: Dictionary) -> bool: return str(r["label"]) == "Acúmulos máx.")[0]
	_check(str(stk["cur"]) == "4" and str(stk["next"]) == "5" and int(stk["dir"]) == 1, "linha de acúmulos: %s" % str(stk))
	# Tipo e redução por tipo.
	var et: Array[String] = sheet.call("effects", moves["electric-terrain"])
	_check("Dano Elétrico" in et[0], "efeito de tipo: %s" % str(et))
	# Aura do jogador.
	var aura: BuffAura = player.get("aura")
	_check(aura != null, "jogador sem BuffAura")
	player.get("caster").call("tick_buffs", 0.0)
	_check(float(aura.get("_ground_level")) == 0.0, "elipse acesa sem acúmulo")
	player.get("caster").call("tick_buffs", 5.0)
	_check(float(aura.get("_ground_level")) > 0.0, "elipse não acendeu com acúmulo")
	_check((player.get("aura") as BuffAura).is_active(), "aura não acendeu ao lançar")
	# Pausa: a aba Ataques lista os dois grupos.
	_check(bool(bag.call("try_add_buff", "wish")), "wish")
	var run: Node = _scene.get_node("RunDirector")
	run.call("set_paused", true)
	var menu: Node = run.get_node("PauseMenu")
	menu.call("select_tab", "moves")


func _part2() -> void:
	var run: Node = _scene.get_node("RunDirector")
	var menu: Node = run.get_node("PauseMenu")
	var page: Node = menu.get("_page")
	var names: Array = []
	for item: Node in page.call("items"):
		names.append(str(item.name))
	_check(names.has("Golpe_tailwind") and names.has("Golpe_wish") and names.has("Golpe_ember"), "pausa sem os golpes: %s" % str(names))
	_check(str(page.call("items")[0].name) == "Golpe_ember", "Ataques deve vir antes dos potenciadores")


func _buff_slots(dock: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: Array = dock.call("slots")
	var titles: PackedStringArray = dock.get("_group_title")
	var gx: PackedFloat32Array = dock.get("_group_x")
	var gw: PackedFloat32Array = dock.get("_group_w")
	var sx: PackedFloat32Array = dock.get("_slot_x")
	var g := titles.find("POTENCIADORES")
	if g < 0:
		return out
	for i in all.size():
		if sx[i] >= gx[g] - 0.5 and sx[i] <= gx[g] + gw[g]:
			out.append(all[i])
	return out


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
