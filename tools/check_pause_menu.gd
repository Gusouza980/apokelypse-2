extends SceneTree

## Menu de pausa da run (plano 2026-12-03-melhorias-visuais-da-run, item 4).
## Uso: godot --headless --path . --script res://tools/check_pause_menu.gd
## Abre a clareira com o save em memória e confere: Esc pausa e abre o menu; cada aba do registro (PauseTabs.LIST)
## monta sem erro; Q/E trocam de aba e pulam as "em breve"; as setas percorrem os golpes; Enter alterna um ajuste
## (com o arquivo de ajustes trocado por um de teste); Esc e Continuar retomam o jogo; a confirmação de sair abre e
## fecha com Esc; o menu não abre em levelup, evolve, over, mewtwo, loading nem com a árvore já pausada (viagem da
## fenda); e "Voltar" na confirmação abandona a run como derrota: estado "over", run paga (moedas no pagamento) e
## resumo na tela, de onde o jogador volta ao acampamento.

const TEST_SETTINGS := "user://check_pause_settings.cfg"

var _scene: Node
var _run: Node
var _menu: Node
var _frame := 0
var _fail := ""
var _real_settings := ""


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
		_run = _scene.get_node("RunDirector")
		_menu = _run.get_node_or_null("PauseMenu")
		_check(_menu != null, "sem PauseMenu no RunDirector")
		if _menu:
			_check(_menu.process_mode == Node.PROCESS_MODE_ALWAYS, "menu não é PROCESS_MODE_ALWAYS")
			_main_checks()
		if _fail != "":
			return _finish()
		return false
	if _frame == 5:
		# Sair para o acampamento pela confirmação.
		_run.call("set_paused", true)
		_menu.call("ask_leave")
		_key(KEY_RIGHT)
		_check(_menu.get("_confirm_sel") == 1, "seta não foi para Voltar")
		_key(KEY_ENTER)
		_check(str(_run.get("state")) == "over", "Voltar não abandonou a run (estado %s)" % str(_run.get("state")))
		_check(not bool(_run.get("won")), "abandonar contou como vitória")
		return false
	if _frame == 9:
		# Pagou como derrota e mostrou o resumo (o RunEnd é a tela do fim da run).
		_check(bool(_run.get("_paid")), "abandonar não pagou a run")
		_check((_run.get("_payout") as Dictionary).has("coins"), "pagamento sem moedas")
		_check((_scene.get_node("RunEnd") as CanvasLayer).visible, "o resumo da run não apareceu")
		_check(paused, "a árvore tem de seguir pausada atrás do resumo")
		return _finish()
	return false


func _main_checks() -> void:
	var player := _scene.get_node("Charmander")
	player.set("dev_god", true)
	player.get_node("MoveBag").call("try_add", "flamethrower")
	_check(str(_run.get("state")) == "playing" and not paused, "começo fora de playing")
	_check(not bool(_menu.call("is_open")), "menu aberto no começo")
	# Esc pausa e abre.
	_key(KEY_ESCAPE)
	_check(str(_run.get("state")) == "paused", "Esc não pausou (estado %s)" % str(_run.get("state")))
	_check(paused, "árvore não pausou")
	_check(bool(_menu.call("is_open")), "Esc não abriu o menu")
	_check(not player.can_process(), "jogador segue processando com o menu aberto")
	# Cada aba do registro monta; as "em breve" não abrem.
	var ids: Array[String] = []
	# load() em tempo de execução: PauseTabs puxa páginas que usam autoloads (Combat), que um script -s não
	# enxerga ao compilar.
	var registry: Array = (load("res://scripts/pause_tabs.gd") as GDScript).get("LIST")
	for spec: Dictionary in registry:
		var id := str(spec["id"])
		if bool(spec.get("soon", false)):
			var before := str(_menu.get("tab"))
			_menu.call("select_tab", id)
			_check(str(_menu.get("tab")) == before, "aba em breve %s abriu" % id)
			continue
		ids.append(id)
		_menu.call("select_tab", id)
		var page: Control = _menu.get("_page")
		_check(str(_menu.get("tab")) == id, "aba %s não abriu" % id)
		_check(page != null and page.get_child_count() > 0, "aba %s sem conteúdo" % id)
	_check(ids.size() >= 3, "menos de 3 abas: %s" % str(ids))
	# Q/E (e A/D) andam pelas abas, com volta.
	_menu.call("select_tab", ids[0])
	_key(KEY_E)
	_check(str(_menu.get("tab")) == ids[1], "E não foi para %s" % ids[1])
	_key(KEY_Q)
	_check(str(_menu.get("tab")) == ids[0], "Q não voltou para %s" % ids[0])
	_key(KEY_A)
	_check(str(_menu.get("tab")) == ids[ids.size() - 1], "A não deu a volta")
	_key(KEY_D)
	# Ataques: um item por golpe, as setas trocam a ficha.
	_menu.call("select_tab", "moves")
	var moves: Array = player.get_node("MoveBag").get("moves")
	var page_items: Array = (_menu.get("_page") as Node).call("items")
	_check(page_items.size() == moves.size(), "Ataques: %d itens para %d golpes" % [page_items.size(), moves.size()])
	_check(_menu.call("selected") == page_items[0], "Ataques: foco não começou no primeiro golpe")
	_key(KEY_DOWN)
	_check(_menu.call("selected") == page_items[1], "seta para baixo não andou")
	_key(KEY_S)
	_check(_menu.call("selected") == _menu.get("_resume"), "depois dos golpes vem Continuar")
	# Companheiros (plano companheiros-captura, T5): sem ninguém, a mensagem; com dois, linha + 3 modos por companheiro,
	# as setas trocam a ficha e Enter num modo troca o modo de verdade.
	_menu.call("select_tab", "partners")
	_check(((_menu.get("_page") as Node).call("items") as Array).is_empty(), "Companheiros sem time com itens")
	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	var first: Node = team.call("adopt", 25, Ivs.neutral(), 2, [] as Array[AllyTrait], -1)
	var second: Node = team.call("adopt", 7, Ivs.neutral(), 0, [] as Array[AllyTrait], -1)
	_menu.call("select_tab", "partners")
	var partner_page: Node = _menu.get("_page")
	var partner_items: Array = partner_page.call("items")
	_check(partner_items.size() == 8, "Companheiros: %d itens para 2 companheiros" % partner_items.size())
	_check(int(partner_page.call("shown_index")) == 0, "Companheiros: a ficha não começou no 1º")
	if partner_items.size() == 8:
		_menu.call("_select", 2) # Defensor do 1º
		_key(KEY_ENTER)
		_check(int(first.get("mode")) == 1, "Enter no Defensor não trocou o modo (%d)" % int(first.get("mode")))
		_key(KEY_DOWN)
		_key(KEY_ENTER)
		_check(int(first.get("mode")) == 2, "Enter no Suporte não trocou o modo")
		_key(KEY_DOWN)
		_check(_menu.call("selected") == partner_items[4] and int(partner_page.call("shown_index")) == 1, "seta não levou à ficha do 2º")
		(partner_items[5] as Button).pressed.emit()
		_check(int(second.get("mode")) == 0, "clique no Agressivo do 2º")
	team.call("clear")
	# Configurações: Enter alterna o ajuste (arquivo de teste).
	var settings := root.get_node("GameSettings")
	_real_settings = str(settings.get("path"))
	settings.set("path", TEST_SETTINGS)
	_menu.call("select_tab", "settings")
	var rows: Array = (_menu.get("_page") as Node).call("items")
	var key_index := -1
	for i in rows.size():
		if (rows[i] as Node).name == "Ajuste_damage_numbers":
			key_index = i
	_check(key_index >= 0, "sem a linha de números de dano")
	# A coluna da direita (HUD, som e controles) rola e segue o foco (plano 2026-12-10-correcoes-pos-release, item 3).
	var scroll := (_menu.get("_page") as Node).get("scroll") as ScrollContainer
	_check(scroll != null and scroll.follow_focus, "Configurações sem rolagem que segue o foco")
	if scroll != null:
		_check(scroll.is_ancestor_of((_menu.get("_page") as Node).find_child("Ajuste_sfx_volume", true, false)), "volumes fora da rolagem")
		_check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "rolagem horizontal ligada")
	if key_index >= 0:
		var was := bool(settings.call("get_value", "damage_numbers"))
		_menu.call("_select", key_index)
		_key(KEY_ENTER)
		_check(bool(settings.call("get_value", "damage_numbers")) == not was, "Enter não alternou o ajuste")
		_key(KEY_ENTER)
		_check(bool(settings.call("get_value", "damage_numbers")) == was, "Enter não voltou o ajuste")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	settings.set("path", _real_settings)
	settings.call("load_file")
	# Atalhos de depuração não vazam com o menu aberto.
	var level := int(_run.get("level"))
	_key(KEY_F9)
	_check(str(_run.get("state")) == "paused" and int(_run.get("level")) == level, "F9 vazou pelo menu")
	# Esc retoma.
	_key(KEY_ESCAPE)
	_resumed("Esc")
	# Continuar retoma.
	_run.call("set_paused", true)
	_check(bool(_menu.call("is_open")), "set_paused(true) não abriu o menu")
	(_menu.get("_resume") as Button).pressed.emit()
	_resumed("Continuar")
	# Enter no Continuar retoma.
	_run.call("set_paused", true)
	_menu.call("select_tab", "status")
	_check(_menu.call("selected") == _menu.get("_resume"), "Status: foco não está em Continuar")
	_key(KEY_ENTER)
	_resumed("Enter em Continuar")
	# Confirmação de sair: abre e Esc fecha sem retomar.
	_run.call("set_paused", true)
	(_menu.get("_leave") as Button).pressed.emit()
	_check((_menu.get("_confirm") as Control).visible, "Voltar ao acampamento não pediu confirmação")
	_key(KEY_ESCAPE)
	_check(not (_menu.get("_confirm") as Control).visible, "Esc não fechou a confirmação")
	_check(str(_run.get("state")) == "paused" and paused, "Esc na confirmação soltou o jogo")
	_key(KEY_P)
	_resumed("P")
	# Não abre sobre as cartas de nível.
	_run.set("pending_levels", 1)
	_run.call("request_level_up")
	_check(str(_run.get("state")) == "levelup", "não entrou em levelup")
	_key(KEY_ESCAPE)
	_run.call("set_paused", true)
	_check(not bool(_menu.call("is_open")), "menu abriu sobre as cartas de nível")
	_check(str(_run.get("state")) == "levelup", "a pausa trocou o estado das cartas")
	(_scene.get_node("LevelUI")).call("close_cards", true)
	_run.call("finish_card")
	_check(str(_run.get("state")) == "playing" and not paused, "não voltou das cartas")
	# Nem nos outros estados de tela, nem com a árvore já pausada (viagem da fenda).
	for st: String in ["evolve", "over", "mewtwo", "loading", "capture"]:
		_run.set("state", st)
		_run.call("set_paused", true)
		_check(not bool(_menu.call("is_open")) and str(_run.get("state")) == st, "menu abriu em %s" % st)
	_run.set("state", "playing")
	paused = true
	_run.call("set_paused", true)
	_check(not bool(_menu.call("is_open")) and str(_run.get("state")) == "playing", "menu abriu com a árvore pausada")
	paused = false


func _resumed(how: String) -> void:
	_check(str(_run.get("state")) == "playing", "%s: estado %s" % [how, str(_run.get("state"))])
	_check(not paused, "%s: árvore seguiu pausada" % how)
	_check(not bool(_menu.call("is_open")), "%s: menu seguiu aberto" % how)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail != "":
		push_error(_fail)
		quit(1)
		return true
	print("PAUSE_MENU_OK")
	quit()
	return true
