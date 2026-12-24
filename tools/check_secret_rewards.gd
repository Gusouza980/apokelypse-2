extends SceneTree

## Prêmios dos mapas secretos (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S5).
## Uso: godot --headless --path . --script res://tools/check_secret_rewards.gd
## Confere: a vitória entrega a pena uma vez (também no Fácil) com a data do local; o boato só com as três; o visual vale
## para a linha, não sai no Fácil e chega a quem já tinha o prêmio; a captura da ave respeita a Caverna Cerúlea, é
## garantida na primeira e segue a chance na repetida; o painel e o fim da run citam tudo.

const BIRDS := {"power_plant": 145, "seafoam_islands": 144, "victory_road": 146}
const LOOKS := {"power_plant": "cobre", "safari_zone": "savana", "seafoam_islands": "aurora", "victory_road": "campeao"}
const FEATHERS := {"power_plant": "feather_storm", "seafoam_islands": "feather_frost", "victory_road": "feather_flame"}

var _fail := ""
var _started := false
var _done := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_all()
	return _done


func _all() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_rewards()
	_world()
	await _capture()
	if _fail == "":
		print("check_secret_rewards: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	_done = true


func _rewards() -> void:
	var sv := root.get_node("SaveGame")
	for id: String in LOOKS:
		var save: Dictionary = sv.call("new_save")
		var s := Regions.site(id)
		_check(s.reward_skin == LOOKS[id] and Skins.dex_has(s.reward_skin_dex, s.reward_skin), "%s: visual" % id)
		_check(Regions.reward_text(id).contains("Visual " + Skins.display_name(s.reward_skin)), "%s: painel: %s" % [id, Regions.reward_text(id)])
		_check(not Skins.how_text(s.reward_skin).contains(s.name), "%s: a ficha entrega o segredo" % id)
		var easy := Regions.record_win(save, id, "easy", 1000)
		_check(str(easy["skin"]) == "" and not Skins.owns(save, s.reward_skin_dex, s.reward_skin), "%s: o Fácil não dá o visual" % id)
		_check((easy["keys"] as Array) == ([FEATHERS[id]] if FEATHERS.has(id) else []), "%s: pena no Fácil: %s" % [id, easy["keys"]])
		if FEATHERS.has(id):
			_check(int(save["key_items"][FEATHERS[id]]["at"]) == 1000, "%s: data da pena" % id)
		# Quem já tinha o prêmio do local antes de o visual existir.
		save["regions"]["kanto"]["sites"][id]["gift"] = true
		var normal := Regions.record_win(save, id, "normal", 2000)
		_check(str(normal["skin"]) == s.reward_skin and (normal["keys"] as Array).is_empty() and int(normal["coins"]) == 0, "%s: segunda vitória" % id)
		for d in Skins.line_of(s.reward_skin_dex, s.reward_skin):
			_check(Skins.owns(save, d, s.reward_skin), "%s: linha %d" % [id, d])
		_check(str(Regions.record_win(save, id, "hard", 3000)["skin"]) == "", "%s: visual repetido" % id)
		var back: Dictionary = sv.call("migrate", save.duplicate(true))
		_check(Skins.owns(back, s.reward_skin_dex, s.reward_skin), "%s: o migrate apagou o visual" % id)


func _world() -> void:
	var sv := root.get_node("SaveGame")
	sv.call("use_memory_defaults")
	var save: Dictionary = sv.call("data")
	var hint := ""
	for id: String in FEATHERS:
		_check(KeyItems.world_hint(save) == "", "boato antes das três")
		var out := Regions.record_win(save, id, "normal", 1000)
		hint = KeyItems.world_hint(save)
		_check(bool(out["world_hint"]) == (hint != ""), "%s: aviso do boato" % id)
	_check(hint != "" and not hint.contains("Lugia"), "boato com as três, sem o nome")
	var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
	root.add_child(map)
	map.call("open", "normal")
	map.call("_preview_upcoming", "gen%d" % KeyItems.hint_gen)
	_check(str((map.get("_wb_summary") as Label).text) == hint, "mapa-múndi: %s" % (map.get("_wb_summary") as Label).text)
	map.free()


func _capture() -> void:
	var sv := root.get_node("SaveGame")
	sv.call("use_memory_defaults")
	var cfg := root.get_node("RunConfig")
	cfg.set("site", "power_plant")
	cfg.set("mode", "normal")
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 5:
		await process_frame
	var save: Dictionary = sv.call("data")
	var lc := load("res://scripts/legend_capture.gd") as GDScript
	_check(lc.call("site_boss", "safari_zone") == 0 and lc.call("site_win", self, "safari_zone") == null, "Safari sem ave")
	_check(lc.call("site_win", self, "power_plant") == null, "captura antes da Caverna Cerúlea")
	Regions.record_win(save, "cerulean_cave", "normal", 1000)
	_check(Regions.legend_capture_open(save), "captura liberada")
	for id: String in BIRDS:
		var m: Variant = lc.call("site_win", self, id)
		_check(m != null and int(m.dex) == BIRDS[id] and str(m.from) == "secret", "%s: captura garantida" % id)
	var team: Variant = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	team.call("settle")
	for id: String in BIRDS:
		_check(bool(cfg.call("owns", BIRDS[id])) and str(save["owned"][str(BIRDS[id])]["from"]) == "secret", "%s: na coleção" % id)
	var d: Dictionary = lc.call("data")
	d["base"] = 0.0
	d["cap"] = 0.0
	_check(lc.call("site_win", self, "power_plant") == null, "repetida com chance 0 capturou")
	# Fim da run inteiro, pela vitória.
	team.caught.clear()
	save["regions"]["kanto"]["sites"].erase("power_plant")
	(save["key_items"] as Dictionary).clear()
	var run := scene.get_node("RunDirector")
	run.set("won", true)
	run.call("_show_end")
	var text := str(scene.get_node("RunEnd").call("reward_text"))
	_check(text.contains("Pena da Tempestade") and text.contains("Visual Cobre"), "resumo da vitória: %s" % text)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
