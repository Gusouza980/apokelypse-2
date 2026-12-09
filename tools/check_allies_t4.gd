extends SceneTree

## Comparação e troca (plano 2026-12-03-companheiros-captura, T4), a lógica: o que a captura rende já traz os golpes
## (para comparar antes de entrar), a ficha é a mesma para quem está no time e para a captura, a prévia de bônus, e as
## três escolhas (ficar, trocar, soltar) com a run parada na tela e o registro para o fim da run.
## A tela em si é conferida em captura. Uso: godot --headless --path . --script res://tools/check_allies_t4.gd

var _fail := ""
var _frame := 0
var _scene: Node
var _cap: Node
var _team: Node
var _run: Node
var _player: Node2D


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
		_run_checks()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ALLIES_T4_OK")
			quit()
		return true
	return false


func _trait(fam: String, r: int, kind: String, value: float) -> AllyTrait:
	var t := AllyTrait.new()
	t.fam = fam
	t.rarity = r
	t.kind = kind
	t.value = value
	return t


func _screen() -> Node:
	return _cap.get("_compare")


func _run_checks() -> void:
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander")
	_player.set("dev_god", true)
	_team = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	_cap = (load("res://scripts/ally_capture.gd") as GDScript).call("of", self)
	# A captura já traz os golpes (conhecidos antes de entrar) e o time recebe exatamente esses.
	var meta: AllyMeta = _team.call("roll_meta", 25)
	_check(meta.attacks.size() >= 1 and meta.attacks.size() <= 2 and meta.buffs.size() <= 2, "loadout da captura: %s / %s" % [str(meta.attacks), str(meta.buffs)])
	var sheet_new: Dictionary = AllySheet.of(meta)
	_check(bool(sheet_new["new"]) and sheet_new["attacks"].size() == meta.attacks.size(), "ficha da captura")
	for key in ["dex", "name", "types", "level", "bond", "bond_name", "stats", "iv", "iv_pct", "attacks", "buffs", "traits"]:
		_check(sheet_new.has(key), "ficha sem %s" % key)
	for k in AllySheet.STAT_KEYS:
		_check(float(sheet_new["stats"][k]) > 0.0, "atributo %s zerado" % k)
	# Tela: com vaga livre, "ficar" entra, registra e a run volta.
	_cap.call("present", meta)
	_check(str(_run.get("state")) == "capture" and paused, "a run não parou na tela")
	_check(bool(_cap.call("busy")) and _screen() != null, "sem a tela de comparação")
	_screen().call("choose_keep")
	var allies: Array = _team.get("allies")
	_check(allies.size() == 1 and int((allies[0] as Node2D).get("dex")) == 25, "ficar não pôs no time")
	var ids: Array[String] = []
	for m: Dictionary in ((allies[0] as Node2D).get("bag").get("moves") as Array):
		ids.append(str(m["id"]))
	_check(ids == meta.attacks, "os golpes do companheiro não são os da prévia: %s vs %s" % [str(ids), str(meta.attacks)])
	var sheet_in: Dictionary = AllySheet.of(allies[0])
	_check(not bool(sheet_in["new"]) and sheet_in["stats"] == sheet_new["stats"], "ficha do time difere da prévia")
	_check(str(_run.get("state")) == "playing" and not paused, "a run não voltou depois de ficar")
	_check(meta.kept and (_team.get("caught") as Array).size() == 1, "registro da captura mantida")
	# Prévia de bônus: trocar o 0 pelo novo com vida e dano.
	var strong := AllyMeta.new()
	strong.dex = 7
	strong.iv = Ivs.neutral()
	strong.bond = 1
	strong.traits = [_trait("hp", 4, "flat", 160.0), _trait("atk", 3, "pct", 36.0)] as Array[AllyTrait]
	var load_out: Dictionary = AllyRoll.roll_loadout(root.get_node("Rng").get("ally"), ["water"], 2, 2)
	strong.attacks = load_out["attacks"]
	strong.buffs = load_out["buffs"]
	var before: AllyBonus = _team.call("preview_bonus", AllyMeta.new(), -1)
	var after: AllyBonus = _team.call("preview_bonus", strong, -1)
	_check(is_equal_approx(after.hp - before.hp, 160.0) and is_equal_approx(after.atk / before.atk, 1.36), "prévia de bônus")
	# Segundo no time; o terceiro pede troca.
	_cap.call("present", strong)
	_screen().call("choose_keep")
	_check((_team.get("allies") as Array).size() == 2, "segundo não entrou")
	var third: AllyMeta = _team.call("roll_meta", 1)
	_cap.call("present", third)
	_screen().call("choose_release")
	_check((_team.get("allies") as Array).size() == 2 and not third.kept, "soltar mexeu no time")
	_check(str(_run.get("state")) == "playing", "a run não voltou depois de soltar")
	var fourth: AllyMeta = _team.call("roll_meta", 63)
	_cap.call("present", fourth)
	_screen().call("choose_replace", 0)
	var now: Array = _team.get("allies")
	_check(now.size() == 2 and fourth.kept, "trocar não pôs o novo")
	var dexes: Array[int] = []
	for a in now:
		dexes.append(int((a as Node2D).get("dex")))
	_check(dexes.has(63) and dexes.has(7) and not dexes.has(25), "trocou o errado: %s" % str(dexes))
	_check((_team.get("caught") as Array).size() == 4, "registro das 4 capturas")
	# Sem vaga, "ficar" não faz nada (a tela só oferece trocar ou soltar).
	var fifth: AllyMeta = _team.call("roll_meta", 94)
	_team.call("resolve", fifth, "keep", -1)
	_check(not fifth.kept and (_team.get("allies") as Array).size() == 2, "ficar sem vaga entrou")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
