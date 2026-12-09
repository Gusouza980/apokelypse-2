extends SceneTree

## Captura de lendários, telas (plano 2026-12-09-captura-de-lendarios): em 1280×720, nos três tamanhos de HUD (Grande,
## Normal, Pequena), nada sai da tela: a escolha da Master Ball (placa, cartas, textos), a cena da Pokébola do lendário
## (placa de cima com a chance, placa do resultado e botão; sucesso, repetido e fuga, com o nome mais longo) e os cartões
## do lendário no fim da run (novo e repetido, sem estourar a largura da coluna). Confere também os textos e selos.
## Uso: godot --headless --path . --script res://tools/check_legend_capture_ui.gd

const VIEW := Rect2(0, 0, 1280, 720)
const NAMES: Array[String] = ["Articuno", "Moltres", "Zapdos", "Mew", "Mewtwo"]

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _inside(r: Rect2, what: String) -> void:
	_check(VIEW.encloses(r), "%s fora da tela: %s" % [what, str(r)])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node("SaveGame").call("use_memory_defaults")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(4)
	var settings: Node = root.get_node("GameSettings")
	var was := str(settings.call("get_hud_size"))
	for size_id: String in ["large", "normal", "small"]:
		settings.call("set_hud_size", size_id)
		await _frames(2)
		_check(get_root().get_visible_rect().size == VIEW.size, "vista lógica %s" % str(get_root().get_visible_rect().size))
		await _prompt(size_id)
		for nm in NAMES:
			await _cine(nm, true, true, false, size_id)
			await _cine(nm, false, false, false, size_id)
		await _cine("Articuno", true, false, true, size_id)
		await _run_end(size_id)
		if _fail != "":
			break
	settings.call("set_hud_size", was)
	_scene.free()
	if _fail != "":
		quit(1)
	else:
		print("LEGEND_CAPTURE_UI_OK")
		quit()
	_done = true


func _prompt(tag: String) -> void:
	var p: CanvasLayer = (load("res://scripts/legend_ball_prompt.gd") as GDScript).new()
	root.add_child(p)
	for owned: bool in [false, true]:
		p.call("open", "Articuno", owned, 0.4)
		await _frames(3)
		var panel: Rect2 = p.call("panel_rect")
		_inside(panel, "[%s] placa da escolha" % tag)
		for r: Rect2 in (p.call("card_rects") as Array):
			_check(panel.encloses(r), "[%s] carta fora da placa: %s" % [tag, str(r)])
		var tw := HudKit.text_width(UiStyle.bold, str(p.call("title_text")), 20)
		_check(tw < panel.size.x - 24.0, "[%s] título da escolha largo demais" % tag)
		var sw := HudKit.text_width(UiStyle.regular, str(p.call("sub_text")), 10)
		_check(sw < panel.size.x - 24.0, "[%s] subtítulo da escolha largo demais (%.0f)" % [tag, sw])
		var card: Rect2 = (p.call("card_rects") as Array)[1]
		var dw := HudKit.text_width(UiStyle.regular, "Tirada normal (40%). A Master Ball fica na bolsa.", 10)
		_check(dw <= (card.size.x - 24.0) * 2.0 * 0.92, "[%s] descrição da carta não cabe em 2 linhas" % tag)
	p.free()


func _cine(nm: String, success: bool, master: bool, owned: bool, tag: String) -> void:
	var dex := {"Articuno": 144, "Zapdos": 145, "Moltres": 146, "Mewtwo": 150, "Mew": 151}[nm] as int
	var c: CanvasLayer = (load("res://scripts/capture_cine.gd") as GDScript).new()
	root.add_child(c)
	c.call("play", {"kind": "legend", "dex": dex, "name": nm, "success": success, "shakes": 3 if success else 2, "bond": -1,
		"legendary": true, "speed": 1.0, "types": [], "ball": "master" if master else "poke", "chance": 0.4, "owned": owned})
	# Placa de cima (no começo) e a do resultado (no fim).
	await _frames(2)
	var top_w := 260.0
	_check(HudKit.text_width(UiStyle.bold, nm, 16) < top_w - 24.0, "[%s] nome largo na placa de cima" % tag)
	_check(str(c.get("_chance_text")) == ("MASTER BALL" if master else "CHANCE 40%"), "[%s] chance na placa: %s" % [tag, str(c.get("_chance_text"))])
	_inside(Rect2(roundf((1280.0 - top_w) * 0.5), 80.0, top_w, 82.0), "[%s] placa de cima" % tag)
	c.set("_t", float(c.get("_tr")) + float(c.get("_t_panel")) + 1.0)
	await _frames(3)
	var btn: Rect2 = c.get("_btn_rect")
	_inside(btn, "[%s] botão do resultado (%s)" % [tag, nm])
	var w := minf(560.0, 1280.0 - 32.0)
	var msg := str(c.get("_msg_text"))
	_check(HudKit.text_width(UiStyle.bold, msg, 16) < w - 24.0, "[%s] mensagem larga: %s" % [tag, msg])
	if success:
		_check(msg == "Você capturou %s!" % nm, "[%s] texto do sucesso: %s" % [tag, msg])
		_check(str(c.get("_bond_text")) == "Lendário da fenda", "[%s] selo do lendário" % tag)
		var lt := str(c.get("_legend_text"))
		_check(lt == ("Repetido: escolha o IV no fim da run" if owned else "Novo na sua coleção!"), "[%s] linha do lendário: %s" % [tag, lt])
		_check(HudKit.text_width(UiStyle.bold, lt, 12) < w - 24.0, "[%s] linha do lendário larga" % tag)
		_check(bool(c.get("_legendary")), "[%s] sucesso sem raios lendários" % tag)
	else:
		_check(msg == "Você venceu, mas %s escapou…" % nm, "[%s] texto da fuga: %s" % [tag, msg])
	var h := 132.0 + (28.0 if success else 0.0) + (20.0 if str(c.get("_legend_text")) != "" else 0.0)
	_inside(Rect2(roundf((1280.0 - w) * 0.5), roundf(720.0 * 0.62), w, h), "[%s] placa do resultado (%s)" % [tag, nm])
	c.free()


func _run_end(tag: String) -> void:
	var end: Node = _scene.get_node("RunEnd")
	var entries: Array = []
	entries.append({"dex": 144, "captured_dex": 144, "final_dex": 144, "name": "Articuno", "bond": -1, "traits": [],
		"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": false, "decision": "new",
		"legend": true, "from": "rift"})
	entries.append({"dex": 150, "captured_dex": 150, "final_dex": 150, "name": "Mewtwo", "bond": -1, "traits": [],
		"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": false, "decision": "new",
		"legend": true, "from": "hard"})
	entries.append({"dex": 146, "captured_dex": 146, "final_dex": 146, "name": "Moltres", "bond": -1, "traits": [],
		"iv": PackedInt32Array([30, 30, 30, 30, 30, 30]), "owned_iv": PackedInt32Array([5, 5, 5, 5, 5, 5]), "new": false,
		"in_team": false, "decision": "", "legend": true, "from": "rift"})
	end.call("show_result", true, "15:00", 12, 300, {"coins": 5, "total_coins": 5, "allies": entries})
	await _frames(4)
	var cards: Array = end.call("ally_cards")
	_check(cards.size() == 3, "[%s] cartões no fim: %d" % [tag, cards.size()])
	if cards.size() == 3:
		_check(str(cards[0]).begins_with("Articuno|NOVO NA COLEÇÃO|LENDÁRIO"), "[%s] cartão do lendário: %s" % [tag, str(cards[0])])
		_check(str(cards[2]).begins_with("Moltres|REPETIDO|LENDÁRIO"), "[%s] cartão do repetido: %s" % [tag, str(cards[2])])
	var head := end.get("_allies_head") as Label
	_check(head != null and head.text == "Capturados na run · 3", "[%s] título da seção: %s" % [tag, head.text if head else "?"])
	var built: Array = end.get("_cards")
	for k in built.size():
		var card := built[k] as Control
		var limit := 320.0 if k < 2 else 640.0
		var need := card.get_combined_minimum_size().x
		_check(need <= limit + 1.0, "[%s] cartão %d mais largo que a coluna (%.0f)" % [tag, k, need])
		var r := card.get_global_rect()
		_check(r.position.x >= 0.0 and r.end.x <= 1280.0, "[%s] cartão %d fora da tela: %s" % [tag, k, str(r)])
