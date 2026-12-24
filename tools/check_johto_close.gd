extends SceneTree

## Fechamento de Johto (plano 2026-12-24-johto): bônus de 4 e 8 insígnias, captura dos lendários da região e os 15 locais abertos.
## Uso: godot --headless --path . --script res://tools/check_johto_close.gd

var _bad := 0
var _cap: GDScript ## carregado depois dos autoloads (legend_capture.gd usa Upgrades)


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, what: String) -> void:
	if not cond:
		_bad += 1
		print("check_johto_close: FALHOU ", what)


func _save_with(n: int) -> Dictionary:
	var save := {"regions": {"johto": {"sites": {}, "badges": {}}}}
	var left := n
	for s in Regions.region("johto").sites:
		if s.kind == Regions.KIND_GYM and left > 0:
			(save["regions"]["johto"]["badges"] as Dictionary)[s.badge_type] = {"at": 1, "mode": "easy"}
			left -= 1
	return save


func _run() -> void:
	_cap = load("res://scripts/legend_capture.gd") as GDScript
	var up := root.get_node("Upgrades")
	var stats := load("res://scripts/stats.gd") as GDScript
	Regions.ensure()
	var r := Regions.region("johto")
	_ok(r.sites.size() == 15, "15 locais")
	var last := 0.0
	for s in r.sites:
		_ok(s.threat > last, "ameaça sobe em %s" % s.id)
		last = s.threat
		_ok(not s.wip, "%s aberto" % s.id)
		_ok(Gyms.fight_of(s.id) != null or s.id == "sprout_tower" or s.id == "ruins_of_alph", "%s tem final" % s.id)
	for n in [0, 3, 4, 7, 8]:
		var save := _save_with(n)
		_ok(Regions.badge_count(save, "johto") == n, "conta %d insígnias" % n)
		Regions.begin_run(save)
		_ok(is_equal_approx(Regions.set_hp, 1.12 if n >= 4 else 1.0), "vida com %d" % n)
		_ok(is_equal_approx(Regions.set_dmg, 1.10 if n >= 8 else 1.0), "dano com %d" % n)
	Regions.begin_run({})
	_ok(Regions.set_hp == 1.0 and Regions.set_dmg == 1.0, "volta ao neutro")
	_ok(_cap.call("final_site") == "cerulean_cave" and _cap.call("site_boss", "mt_silver") == 0, "o Red não rola o Mewtwo")
	_ok(_cap.call("site_boss", "bell_tower") == 250 and _cap.call("site_boss", "whirl_islands") == 249, "Ho-Oh e Lugia")
	for dex: int in [243, 244, 245]:
		_ok(Gyms.pick_legend("burned_tower", dex) and _cap.call("site_boss", "burned_tower") == dex, "besta %d" % dex)
	for dex: int in [243, 244, 245, 249, 250]:
		_ok(int(up.call("root_of", dex)) == dex and not (stats.call("mon_of", dex) as Dictionary).is_empty(), "espécie %d" % dex)
	print("check_johto_close: %s" % ("OK" if _bad == 0 else "%d falhas" % _bad))
	quit(mini(_bad, 1))
