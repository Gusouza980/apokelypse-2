extends SceneTree

## HUD da run (plano 2026-12-03-hud-da-run).
## Uso: godot --headless --path . --script res://tools/check_hud_run.gd
## Abre a clareira com o save em memória e confere que cada peça do registro (SliceHud.PIECES) existe e acompanha
## os números: vida (texto, cor por faixa, dano recente que escoa, alerta de vida baixa), nível (brilho), XP
## (fração e pulso), placar (tempo, derrotados, modo), dock (golpes com nível, melhorias com teto, mira), aviso
## (abre com o tom e fecha), chefe de marco (entra, vida em %, sai ao morrer), chefe final (tempo de luta no
## placar e papel "finale") e o botão DEV no canto, fora das peças, abrindo o painel.

var _scene: Node
var _frame := 0
var _fail := ""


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
		_checks()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("HUD_RUN_OK")
			quit()
		return true
	return false


func _checks() -> void:
	var hud: Node = _scene.get_node("HUD")
	var run: Node = _scene.get_node("RunDirector")
	var player: Node = _scene.get_node("Charmander")
	var cfg: Node = root.get_node("RunConfig")
	player.set("dev_god", true)
	# Peças do registro.
	var registry: Array = (hud.get_script() as GDScript).get_script_constant_map()["PIECES"]
	for spec: Dictionary in registry:
		var piece: Node = hud.call("piece", str(spec["name"]))
		_check(piece is HudPiece, "peça %s ausente" % str(spec["name"]))
	if _fail != "":
		return
	var card: Node = hud.call("piece", "PartnerCard")
	var clock: Node = hud.call("piece", "Clock")
	var dock: Node = hud.call("piece", "Dock")
	var banner: Node = hud.call("piece", "Banner")
	var bosses: Node = hud.call("piece", "Bosses")
	hud.call("_process", 0.016)
	_check(str(card.get("_name")) == "CHARMANDER", "nome %s" % str(card.get("_name")))
	_check(card.get("_portrait") != null, "sem retrato do parceiro")
	_check((card.get("_type_labels") as PackedStringArray) == PackedStringArray(["FOGO"]), "tipos %s" % str(card.get("_type_labels")))

	# Vida: texto, dano recente segurado e escoando, cor por faixa e alerta de vida baixa.
	var mx := float(player.get("max_hp"))
	player.set("hp", mx * 0.5)
	hud.call("_process", 0.016)
	_check(str(card.get("_hp_text")) == "%d/%d" % [ceili(mx * 0.5), roundi(mx)], "vida %s" % str(card.get("_hp_text")))
	_check(float(card.get("_trail")) > float(card.get("_frac")) + 0.4, "sem trecho de dano recente")
	_check(float(card.get("_flash")) > 0.0, "barra não piscou com o dano")
	_check(HudKit.hp_color(float(card.get("_frac"))) == HudKit.HP_MID, "cor da vida na metade")
	var held := float(card.get("_trail"))
	hud.call("_process", 0.2)
	_check(is_equal_approx(float(card.get("_trail")), held), "trecho escoou antes da espera")
	hud.call("_process", 0.3)
	hud.call("_process", 0.3)
	_check(float(card.get("_trail")) < held, "trecho de dano não escoou")
	player.set("hp", mx * 0.2)
	hud.call("_process", 0.016)
	hud.call("_process", 0.016)
	_check(float(card.get("_low_t")) > 0.0, "sem alerta de vida baixa")
	_check(HudKit.hp_color(float(card.get("_frac"))) == HudKit.HP_LOW, "cor da vida baixa")
	player.set("hp", mx)
	hud.call("_process", 0.016)
	_check(is_equal_approx(float(card.get("_trail")), 1.0) and float(card.get("_low_t")) == 0.0, "cura não limpou trecho/alerta")

	# Nível e XP.
	run.set("level", 5)
	run.set("xp", 31.0)
	run.set("xp_next", 62)
	hud.call("_process", 0.016)
	_check(str(card.get("_level_text")) == "5", "nível %s" % str(card.get("_level_text")))
	_check(float(card.get("_shine")) > 0.0, "selo não brilhou ao subir de nível")
	_check(is_equal_approx(float(card.get("_xp_frac")), 0.5), "xp %s" % str(card.get("_xp_frac")))
	run.set("xp", 40.0)
	hud.call("_process", 0.016)
	_check(float(card.get("_pulse")) > 0.0, "xp sem pulso ao ganhar")

	# Placar.
	run.set("time", 125.4)
	run.set("kills", 1234)
	var mode := str(cfg.get("mode"))
	cfg.set("mode", "hard")
	cfg.set("tickets", int(cfg.get("tickets")) + 3)
	hud.call("_process", 0.016)
	_check(str(clock.call("time_text")) == "2:05", "tempo %s" % str(clock.call("time_text")))
	_check(str(clock.get("_kills_text")) == "1.234", "derrotados %s" % str(clock.get("_kills_text")))
	_check(str(clock.get("_mode_text")) == "DIFÍCIL", "modo %s" % str(clock.get("_mode_text")))
	_check(str(clock.get("_tickets_text")) == str(int(cfg.get("tickets"))), "tickets %s" % str(clock.get("_tickets_text")))
	cfg.set("mode", mode)
	cfg.set("tickets", int(cfg.get("tickets")) - 3)

	# Dock: golpes com nível, melhorias com teto, mira.
	var bag: Node = player.get_node("MoveBag")
	bag.call("try_add", "flamethrower")
	bag.call("level_up", "ember")
	run.call("_give_stat", player, "atk")
	hud.call("_process", 0.016)
	var slots: Array[Dictionary] = dock.call("slots")
	var by_id := {}
	for s: Dictionary in slots:
		by_id[str(s["id"])] = s
	_check(by_id.has("ember") and int(by_id["ember"]["lvl"]) == 2, "Brasa no dock %s" % str(slots))
	_check(by_id.has("flamethrower") and int(by_id["flamethrower"]["lvl"]) == 1, "Lança-chamas no dock")
	_check(by_id.has("atk") and str(by_id["atk"]["label"]) == "1/40", "melhoria no dock %s" % str(by_id.get("atk")))
	_check(by_id.has("mouse"), "mira no dock")
	var empty := 0
	for s: Dictionary in slots:
		if str(s["kind"]) == "":
			empty += 1
	# 2 de melhoria (3 vagas, 1 usada) + as 2 de potenciador, sempre à mostra (plano potenciadores, T3).
	_check(empty == 4, "vagas vazias: %d" % empty)
	player.set("aim_mouse", false)
	hud.call("_process", 0.016)
	_check(_slot_ids(dock).has("auto"), "mira automática não apareceu")
	player.set("aim_mouse", true)

	# Companheiros (plano companheiros-captura, T5): um cartão por companheiro, abaixo do cartão do parceiro, dentro da
	# tela; o modo acompanha a troca (R/T e cycle_mode) e o cartão some quando o companheiro sai.
	var allies: Node = hud.call("piece", "Allies")
	hud.call("_process", 0.3)
	_check(int(allies.call("shown")) == 0, "cartão de companheiro sem companheiro")
	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	var pika: Node = team.call("adopt", 25, Ivs.neutral(), 3, [] as Array[AllyTrait], -1)
	hud.call("_process", 0.3)
	_check(int(allies.call("shown")) == 1, "cartão do 1º companheiro")
	_check(str((allies.get("_name") as PackedStringArray)[0]) == "PIKACHU", "nome do companheiro %s" % str(allies.get("_name")))
	_check(str(allies.call("mode_text", 0)) == "AGRESSIVO", "modo inicial %s" % str(allies.call("mode_text", 0)))
	team.call("adopt", 7, Ivs.neutral(), 0, [] as Array[AllyTrait], -1)
	team.call("cycle_mode", 1)
	pika.call("gain_xp", 30.0)
	hud.call("_process", 0.016)
	_check(int(allies.call("shown")) == 2, "cartão do 2º companheiro")
	_check(str(allies.call("mode_text", 1)) == "DEFENSOR", "modo trocado %s" % str(allies.call("mode_text", 1)))
	_check(str((allies.get("_level_text") as PackedStringArray)[0]) == str(int(pika.get("level"))), "nível do companheiro")
	var card_rect := (card as Control).get_global_rect()
	var allies_rect := (allies as Control).get_global_rect()
	_check(not card_rect.intersects(allies_rect), "cartões dos companheiros sobre o do parceiro")
	_check(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(allies_rect), "cartões dos companheiros fora da tela %s" % str(allies_rect))
	team.call("clear")
	hud.call("_process", 0.016)
	_check(int(allies.call("shown")) == 0, "cartões seguiram depois de soltar os companheiros")

	# Aviso: abre com o tom, fecha.
	run.call("announce", "Maré de Pokémon!", 2.0, "tide")
	hud.call("_process", 0.016)
	_check(str(banner.call("shown_title")) == "Maré de Pokémon!", "aviso %s" % str(banner.call("shown_title")))
	_check(str(banner.get("_tone")) == "tide", "tom do aviso")
	run.call("_banner", "")
	hud.call("_process", 0.3)
	_check(str(banner.call("shown_title")) == "" and str(banner.get("_phase")) == "", "aviso não fechou")

	# Chefe de marco: entra, vida em %, sai ao morrer.
	var marks: Array = (run.get_script() as GDScript).get_script_constant_map()["_MARKS"]
	run.call("_spawn_milestone", marks[0])
	hud.call("_process", 0.3)
	_check((bosses.call("shown") as PackedStringArray) == PackedStringArray(["PIKACHU"]), "chefe %s" % str(bosses.call("shown")))
	var boss: Node = get_nodes_in_group("milestone")[0]
	boss.set("hp", float(boss.get("max_hp")) * 0.5)
	hud.call("_process", 0.016)
	var view: Object = (bosses.get("_views") as Array)[0]
	_check(int(view.get("pct")) == 50 and float(view.get("trail")) > float(view.get("frac")), "vida do chefe %s" % str(view.get("pct")))
	boss.set("hp", 0.0)
	hud.call("_process", 0.3)
	_check((bosses.call("shown") as PackedStringArray).is_empty(), "chefe morto segue na HUD")
	boss.queue_free()

	# Chefe final: tempo de luta no placar e papel "finale".
	run.set("_finale_spawned", true)
	run.set("_mark_cursor", 2000.0)
	run.set("time", 930.0)
	run.call("_spawn_mewtwo", false)
	hud.call("_process", 0.3)
	_check(str(clock.call("time_text")) == "0:30" and str(clock.get("_view")) == "finale", "placar do chefe final %s" % str(clock.call("time_text")))
	var finale_view: Object = (bosses.get("_views") as Array).back()
	_check(str(finale_view.get("role")) == "finale" and str(finale_view.get("name")) == "MEWTWO", "placa do Mewtwo")
	_check(float(run.get_node("Rift").call("arena_left")) < 0.0, "fenda diz arena fora dela")

	# Botão DEV: no canto inferior esquerdo, fora das peças, e abre o painel.
	var chip := run.get_node_or_null("DevPanel/DevChip") as Button
	_check(chip != null and chip.visible, "botão DEV ausente")
	if chip:
		var at := chip.get_global_rect()
		var view_rect := Rect2(Vector2.ZERO, Vector2(1280, 720))
		_check(view_rect.encloses(at), "DEV fora da tela %s" % str(at))
		for name: String in ["PartnerCard", "Clock", "Dock", "Allies"]:
			var piece := hud.call("piece", name) as Control
			_check(not piece.get_global_rect().intersects(at), "DEV sobre %s" % name)
		var box := run.get_node("DevPanel").get("_box") as Control
		chip.pressed.emit()
		_check(box.visible, "DEV não abriu o painel")
		_check(view_rect.encloses(box.get_global_rect()), "painel DEV fora da tela %s" % str(box.get_global_rect()))
		chip.pressed.emit()


func _slot_ids(dock: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for s: Dictionary in dock.call("slots"):
		out.append(str(s["id"]))
	return out


func _check(ok: bool, what: String) -> void:
	if not ok and _fail == "":
		_fail = "HUD: " + what
