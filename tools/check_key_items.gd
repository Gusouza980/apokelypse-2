extends SceneTree

## Itens-chave dos mapas secretos (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S0).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_key_items.gd
## Confere: dados ligados a locais que existem; "???" → boato → revelado; pista direta depois de N runs; requisitos no
## can_find; save antigo e item desconhecido; contagens sem o secreto; painel do mapa sem entregar o nome; e, na run do
## Esconderijo Rocket, o recruta tropeça, o Cartão fica no chão, vale na hora, não repete e aparece no fim da run.

const SITE := "rocket_hideout"
const CARD := "plant_card"
const PLANT := "power_plant"

var _scene: Node
var _run: Node
var _ev: Node
var _step := 0
var _wait := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("dex", 4)


func _win(save: Dictionary, id: String) -> Dictionary:
	return Regions.record_win(save, id, "normal", 1000)


func _data() -> void:
	KeyItems.ensure()
	_check(not KeyItems.items.is_empty(), "sem itens")
	for it in KeyItems.items:
		if it.on_win:
			_check(Regions.site(it.source) != null and it.opens == "" and it.rumor_after.is_empty(), "%s: item de vitória" % it.id)
			_check(not KeyItems.can_find({"key_items": {}}, it.id, it.source, 900.0), "%s: não se acha no chão" % it.id)
			continue
		_check(Regions.site(it.source) != null and Regions.site(it.opens) != null, "%s: locais" % it.id)
		_check(Regions.site(it.opens).req_keys.has(it.id), "%s: o destino exige o item" % it.id)
		_check(it.rumor != "" and it.rumor_clear != "" and not it.rumor_after.is_empty(), "%s: boato" % it.id)
	for s in Regions.region("kanto").sites:
		for id in s.req_keys:
			_check(KeyItems.of(id) != null, "%s exige item desconhecido: %s" % [s.id, id])
	var sv := root.get_node("SaveGame")
	var save: Dictionary = sv.call("new_save")
	_check(Regions.knowledge(save, PLANT) == Regions.HIDDEN and Regions.rumors(save, PLANT).is_empty(), "save novo: desconhecido")
	_check(Regions.sites_total(save, "kanto") == 14, "o secreto não conta: %d" % Regions.sites_total(save, "kanto"))
	_check(not Regions.site("vermilion_gym").unlocks.has(PLANT), "Vermilion não entrega a Usina em 'Libera'")
	_check(not Regions.lock_reason(save, PLANT).contains("Cartão") and not Regions.is_open(save, PLANT), "motivo não entrega o item")
	for id in ["viridian_forest", "pewter_gym", "cerulean_gym"]:
		_check(not bool(_win(save, id)["rumor"]), "%s não dá boato" % id)
	_check(bool(_win(save, "vermilion_gym")["rumor"]) and not bool(_win(save, "vermilion_gym")["rumor"]), "o boato é avisado uma vez")
	var it := KeyItems.of(CARD)
	_check(Regions.knowledge(save, PLANT) == Regions.RUMOR and Regions.rumors(save, PLANT) == [it.rumor], "boato enigmático")
	KeyItems.note_run(save, SITE, it.min_s - 1.0)
	KeyItems.note_run(save, "mt_moon", 500.0)
	_check(KeyItems.clue_runs(save, it) == 0, "run curta ou em outro local não conta")
	for k in KeyItems.clear_after_runs:
		_check(Regions.rumors(save, PLANT) == [it.rumor], "ainda enigmático na run %d" % k)
		KeyItems.note_run(save, SITE, 400.0)
	_check(Regions.rumors(save, PLANT) == [it.rumor_clear], "pista direta")
	_check(not KeyItems.can_find(save, CARD, "mt_moon", 400.0) and not KeyItems.can_find(save, CARD, SITE, it.min_s - 1.0)
		and KeyItems.can_find(save, CARD, SITE, it.min_s), "can_find")
	_check(KeyItems.grant(save, CARD, 5) and not KeyItems.grant(save, CARD, 9) and int(save["key_items"][CARD]["at"]) == 5, "grant uma vez")
	# Uma fase em obras fica revelada, mas não abre nem conta (as próximas fatias usam isto).
	var plant := Regions.site(PLANT)
	_check(not plant.wip, "a Usina saiu das obras na S1")
	plant.wip = true
	_check(Regions.knowledge(save, PLANT) == Regions.REVEALED and Regions.lock_reason(save, PLANT).begins_with("Em obras"), "revelada, em obras")
	_check(Regions.sites_total(save, "kanto") == 14, "em obras ainda não conta")
	plant.wip = false
	_check(Regions.is_open(save, PLANT) and Regions.sites_total(save, "kanto") == 15, "aberta com o item: %s" % Regions.lock_reason(save, PLANT))
	(save["key_items"] as Dictionary).clear()
	_check(not Regions.is_open(save, PLANT), "fechada sem o item")
	var old: Dictionary = sv.call("new_save")
	old.erase("key_items")
	old = sv.call("migrate", old)
	_check(old["key_items"] is Dictionary and (old["key_items"] as Dictionary).is_empty(), "save antigo ganha a seção vazia")
	var odd: Dictionary = sv.call("migrate", {"v": 4, "owned": {"4": {"at": 1}}, "partner": 4, "key_items": {"futuro": {"at": 3.0}, "lixo": 7}})
	_check((odd["key_items"] as Dictionary).keys() == ["futuro"], "desconhecido fica, lixo sai: %s" % [odd["key_items"]])


## Painel do mapa: sem pista, com boato e revelado.
func _map() -> void:
	var save: Dictionary = root.get_node("SaveGame").call("data")
	var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
	root.add_child(map)
	map.call("open_region", "kanto")
	map.call("select_site", PLANT)
	var plaque := map.find_child("Nome_" + PLANT, true, false) as Label
	_check(plaque.text == "???" and str((map.get("_p_name") as Label).text) == "???" and not map.call("start"), "mapa: desconhecido")
	_check(not (map.find_child("Nome_vermilion_gym", true, false).get_node("Selo") as Label).visible, "mapa: o ??? não aponta o que exige")
	_win(save, "vermilion_gym")
	map.call("select_site", PLANT)
	_check(str((map.get("_p_theme") as Label).text) == KeyItems.of(CARD).rumor and str(map.call("state_text")) == "Boato", "mapa: boato")
	KeyItems.grant(save, CARD, 5)
	map.call("open_region", "kanto")
	map.call("select_site", PLANT)
	_check(plaque.text == "Usina" and str((map.get("_p_name") as Label).text) == "Usina" and not str(map.call("state_text")).contains("Em obras")
		and str((map.get("_p_info") as Label).text).contains("10 min + Zapdos"), "mapa: revelada: %s" % map.call("state_text"))
	_check((save["stats"] as Dictionary).has("reveal_" + PLANT), "a névoa abre uma vez só")
	(save["key_items"] as Dictionary).clear()
	map.free()


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			root.get_node("SaveGame").call("use_memory_defaults")
			_data()
			_map()
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_next()
		1:
			if _wait < 4:
				return false
			_run = _scene.get_node("RunDirector")
			_run.set("state", "playing")
			_run.set("time", 200.0)
			_run.set("_mark_cursor", 200.0)
			_run.set("xp_next", 1000000000)
			(_scene.get_node("Charmander") as Node2D).set("dev_god", true)
			_ev = _run.get_node("Event")
			_ev.set("_next", 1.0e9)
			_check(_ev.call("begin", 200.0) != null, "Assalto")
			_next()
		2:
			if int(_ev.get("robbed_n")) == 0 and _wait < 900:
				return false
			var body := get_first_node_in_group("thief") as Node2D
			_check(int(_ev.get("robbed_n")) == 1 and body != null, "o Meowth roubou")
			if body == null:
				return _finish()
			body.global_position = (_scene.get_node("Charmander") as Node2D).global_position + Vector2(420, 0)
			body.call("hurt", 1.0e9, "check")
			_next()
		3:
			if get_nodes_in_group("key_item").is_empty() and _wait < 200:
				return false
			var cards := get_nodes_in_group("key_item")
			_check(cards.size() == 1 and str(cards[0].get("key_id")) == CARD, "um Cartão no chão")
			if cards.is_empty():
				return _finish()
			_check(KeyItems.drop(self, CARD, Vector2.ZERO) == cards[0], "não cai um segundo")
			(_scene.get_node("Charmander") as Node2D).global_position = (cards[0] as Node2D).global_position
			_next()
		4:
			if _wait < 20:
				return false
			var save: Dictionary = root.get_node("SaveGame").call("data")
			_check(KeyItems.has(save, CARD) and (_run.get("found_keys") as Array).has(CARD), "o Cartão entrou no save na hora")
			_check(KeyItems.drop(self, CARD, Vector2.ZERO) == null, "quem já tem não acha de novo")
			_run.set("won", false)
			_run.call("_show_end")
			_check(str(_scene.get_node("RunEnd").call("reward_text")).contains("Item-chave encontrado: Cartão da Usina"), "resumo da derrota")
			return _finish()
	return false


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_key_items: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true
