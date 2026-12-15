extends SceneTree

## HUD e telas das reações com companheiros (plano 2026-12-14-reacoes-implementacao, critério 6): a Barra de Sintonia
## some sem companheiro, aparece com um, persegue o valor sem redesenhar parada, fica cheia e dispara o golpe combinado
## no clique, não cobre outras peças (1280 × 720 e 800 × 450, HUD Grande e Pequena) e avisa a reação nova só uma vez;
## a tela de comparação lista o que se ganha e perde por ação (tipos dos golpes de ataque) e cabe com 4 traits; a aba
## Companheiros da pausa lista as reações do time. O visual é conferido em tools/capture_reactions_hud.gd.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_reactions_hud.gd

const TEST_FILE := "user://check_reactions_hud.cfg"
## Peças que a barra não pode cobrir.
const OTHERS: Array[String] = ["Dock", "Allies", "Actives", "Radar", "Buffs", "Held", "Mega", "PartnerCard", "Weather", "Medal", "Clock"]

var _fails := 0
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var store: Node = root.get_node("GameSettings")
	store.set("path", TEST_FILE)
	store.call("load_file")


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	await _frames(5)
	var player: Node2D = get_first_node_in_group("player")
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
	var run := get_first_node_in_group("run")
	run.set("time", 120.0)
	var hud: Node = _scene.get_node("HUD")
	var bar: Control = hud.call("piece", "Sintonia")
	var combat: Node = root.get_node("Combat")
	_check(bar != null, "peça Sintonia registrada")
	await _frames(3)
	_check(not bar.visible, "sem companheiro a barra fica escondida")

	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	team.call("adopt", 7, Ivs.neutral(), 1)
	await _frames(3)
	var sys: Object = combat.get("reactions")
	_check(sys != null and bar.visible, "com companheiro a barra aparece")

	# Enche suave e para de redesenhar quando chega.
	sys.set("meter", 50.0)
	await _frames(2)
	var mid := float(bar.call("shown_fraction"))
	_check(mid > 0.0 and mid < 0.5, "enche aos poucos (%.3f)" % mid)
	await _frames(90)
	_check(absf(float(bar.call("shown_fraction")) - 0.5) < 0.01, "chega ao valor (%.3f)" % float(bar.call("shown_fraction")))
	var before := int(bar.get("redraws"))
	await _frames(30)
	_check(int(bar.get("redraws")) == before, "parada, não redesenha (%d vezes em 30 quadros)" % (int(bar.get("redraws")) - before))

	# Aviso de reação nova: só uma vez por reação.
	var fired: PackedInt32Array = sys.get("fired")
	fired[3] += 1
	sys.set("fired", fired)
	await _frames(2)
	_check(str(bar.call("toast_text")) == "ESTILHAÇO", "aviso da reação nova: '%s'" % str(bar.call("toast_text")))
	await _frames(int(4.0 * 60.0))
	_check(str(bar.call("toast_text")) == "", "o aviso some")
	fired = sys.get("fired")
	fired[3] += 5
	sys.set("fired", fired)
	await _frames(2)
	_check(str(bar.call("toast_text")) == "", "repetida não avisa de novo")

	# Cheia: estado chamativo, clicável; o clique solta o golpe combinado.
	sys.set("meter", float(sys.get("meter_max")))
	await _frames(3)
	_check(bool(bar.call("is_full")) and bar.mouse_filter == Control.MOUSE_FILTER_STOP, "cheia e clicável")
	_check(absf(float(bar.call("shown_fraction")) - 1.0) < 0.001, "cheia desenha a barra inteira")
	await _frames(30) # o brilho de ganho passa
	before = int(bar.get("redraws"))
	await _frames(30)
	var pulse := int(bar.get("redraws")) - before
	_check(pulse > 0 and pulse <= 8, "cheia pulsa em degraus (%d redesenhos em 0,5 s)" % pulse)

	# Sem sobrepor: 1280 × 720 e 800 × 450, HUD Grande e Pequena.
	var store: Node = root.get_node("GameSettings")
	team.call("adopt", 1, Ivs.neutral(), 1)
	await _frames(3)
	for w: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		root.size = w
		for s: String in ["large", "small"]:
			store.call("set_hud_size", s)
			await _frames(6)
			_overlaps(hud, bar, "%dx%d %s" % [w.x, w.y, s])
	store.call("set_hud_size", "large")
	root.size = Vector2i(1280, 720)
	await _frames(4)

	var fired_signal := [false]
	sys.connect("combo_fired", func() -> void: fired_signal[0] = true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (bar.call("plate_rect") as Rect2).get_center()
	_check(bool(bar.call("_has_point", click.position)), "a placa cheia recebe o clique")
	bar.call("_gui_input", click)
	_check(fired_signal[0] and float(sys.get("meter")) == 0.0, "o clique soltou o golpe combinado")
	await _frames(3)
	_check(not bool(bar.call("is_full")) and bar.mouse_filter == Control.MOUSE_FILTER_IGNORE, "vazia não pega cliques")

	await _compare(team)
	await _pause(run)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	if _fails == 0:
		print("REACTIONS_HUD_OK")
	_done = true
	quit(1 if _fails > 0 else 0)


## Retângulo de uma peça na tela (a raiz das peças é escalada); o dock conta as plaquinhas de cima.
func _screen_rect(c: Control) -> Rect2:
	var r := c.get_global_transform() * Rect2(Vector2.ZERO, c.size)
	if c.name == "Dock":
		var k := c.get_global_transform().get_scale().y
		r = r.grow_individual(0, 12.0 * k * (c.size.y / 76.0), 0, 0)
	return r


func _overlaps(hud: Node, bar: Control, label: String) -> void:
	var mine := _screen_rect(bar)
	var view := root.get_visible_rect()
	_check(view.encloses(mine), "%s: barra dentro da tela %s" % [label, mine])
	for n: String in OTHERS:
		var other: Control = hud.call("piece", n)
		if other == null or not other.visible or other.size.x <= 0.0 or other.size.y <= 0.0:
			continue
		var r := _screen_rect(other)
		_check(not mine.intersects(r), "%s: barra cobre %s (%s x %s)" % [label, n, mine, r])


func _compare(team: Node) -> void:
	var meta := AllyMeta.new()
	meta.dex = 25
	meta.iv = Ivs.neutral()
	meta.bond = 3
	meta.attacks.assign(["thundershock", "tackle"] if _has_moves(["thundershock", "tackle"]) else _two_moves("electric"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	meta.traits = AllyRoll.roll_traits(rng, 4, ["electric"], ["fire"])
	var allies: Array = team.get("allies")
	var cmp: Node = (load("res://scripts/ally_compare.gd") as GDScript).new()
	root.add_child(cmp)
	cmp.call("open", meta, allies)
	await _frames(10)
	# Esperado à mão, pelos tipos dos golpes de ataque (não os da espécie).
	var sheet_script: GDScript = load("res://scripts/ally_sheet.gd")
	var R: GDScript = load("res://scripts/reactions.gd")
	var me: Array = sheet_script.call("player_attack_types", self)
	var t1: Array = sheet_script.call("attack_types", allies[0].get("bag").get("moves"))
	var t2: Array = sheet_script.call("attack_types", allies[1].get("bag").get("moves"))
	var tn: Array = sheet_script.call("attack_types", (sheet_script.call("of", meta) as Dictionary)["attacks"])
	var now := _ids(R.call("team_reactions", [me, t1, t2]))
	var after := _ids(R.call("team_reactions", [me, tn, t2]))
	var diff: Array = cmp.call("reaction_diff", 0) # trocar o companheiro 1
	var gain := 0
	var lose := 0
	for line: Dictionary in diff:
		var id := str(line["id"])
		var want := 0 if (now.has(id) and after.has(id)) else (1 if after.has(id) else -1)
		_check(int(line["state"]) == want, "comparação: %s deveria ser %d, é %d" % [id, want, int(line["state"])])
		gain += 1 if want == 1 else 0
		lose += 1 if want == -1 else 0
	_check(diff.size() == _union(now, after), "comparação lista todas (%d de %d)" % [diff.size(), _union(now, after)])
	print("comparação: agora %s, trocando o 1: %s (+%d, -%d)" % [now, after, gain, lose])
	var release: Array = cmp.call("reaction_diff", 2)
	for line: Dictionary in release:
		_check(int(line["state"]) == 0, "soltar não muda reações")
	# Cabe: as colunas (4 traits no novo) e o resumo dentro do quadro.
	for w: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		root.size = w
		await _frames(4)
		var summary := cmp.find_child("Resumo", true, false) as Control
		print("%s resumo %s" % [w, summary.size if summary else Vector2.ZERO])
		for card: Control in (cmp.get("_slots") as Array):
			var paper := card.get_child(card.get_child_count() - 1) as Control
			var need := (paper.get_child(0) as Control).get_combined_minimum_size().y
			_check(need <= paper.size.y + 0.5, "%dx%d: coluna %s não cabe (%.0f > %.0f)" % [w.x, w.y, card.get_parent().name, need, paper.size.y])
	root.size = Vector2i(1280, 720)
	cmp.queue_free()
	await _frames(2)


func _pause(run: Node) -> void:
	var menu: Node = run.get_node("PauseMenu")
	run.call("set_paused", true)
	menu.call("select_tab", "partners")
	await _frames(4)
	var page := menu.get("_page") as Node
	var found := _find_label(page, "REAÇÕES DO TIME")
	_check(found, "aba Companheiros lista as reações do time")
	run.call("set_paused", false)
	await _frames(2)


func _find_label(n: Node, text: String) -> bool:
	if n is Label and (n as Label).text.contains(text):
		return true
	for c in n.get_children():
		if _find_label(c, text):
			return true
	return false


func _ids(list: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	for r: Dictionary in list:
		out.append(str(r["id"]))
	return out


func _union(a: PackedStringArray, b: PackedStringArray) -> int:
	var all := {}
	for x in a:
		all[x] = true
	for x in b:
		all[x] = true
	return all.size()


func _has_moves(ids: Array) -> bool:
	var book: Dictionary = (load("res://scripts/level_offer.gd") as GDScript).call("_moves_book")
	for id in ids:
		if not book.has(id):
			return false
	return true


func _two_moves(type_id: String) -> Array:
	var book: Dictionary = (load("res://scripts/level_offer.gd") as GDScript).call("_moves_book")
	var out := []
	for id in book.keys():
		var m: Dictionary = book[id]
		if str(m.get("type", "")) == type_id and str(m.get("kind", "")) != "buff":
			out.append(id)
			if out.size() == 2:
				break
	return out
