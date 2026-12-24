extends Node

## Tela inicial "Acampamento" (plano docs/plans/2026-11-29-acampamento-inicio.md).
## Orquestra o cenário (camp_scene.gd), o menu de abas (camp_menu.gd) e as telas de
## Coleção (Pokédex, Gacha). "Partir" abre o mapa-múndi (region_map_ui.gd; plano kanto, K1), onde o jogador
## escolhe o local e a dificuldade; a run começa em `confirm_mode`.

const CampScene := preload("res://scripts/camp_scene.gd")
const CampMenu := preload("res://scripts/camp_menu.gd")
const ProfileService := preload("res://scripts/online/profile_service.gd")

## Largura em que a Pokédex e o Gacha foram desenhados (antes ao lado da barra lateral).
const SCREEN_W := 1056.0
## Escurecer antes de entrar na run ("Partir").
const DEPART_FADE := 0.35
const SCREEN_FADE := 0.15

var _camp: CampScene
var _menu: CampMenu
var _web_dialog: FileDialog
var _screens: Control
var _dex: Control
var _gacha: Control
var _upgrades: Control
var _mastery: Control
var _shop: Control
var _traits: Control
var _tcg_album: Control
## Perfil e vitrine (plano 2026-12-13-online-profile): um serviço só, para a tela Social e o álbum.
var _profile: Node
var _social: Control
## Amigos e presença (autoload OnlineSocial, plano 2026-12-13-online-friends).
var _friends: Node
## Chat privado (autoload OnlineChat, plano 2026-12-13-online-chat): as não lidas entram no selo do botão Social.
var _chat: Node
## As não lidas já foram pedidas depois que a lista de amigos chegou (sem amigo, ninguém escreve).
var _chat_asked := false
## Trocas de cartas (autoload OnlineTrades, plano 2026-12-13-online-trades): as propostas recebidas entram no selo.
var _trades: Node
var _trades_asked := false
## Quem abriu o álbum ("social" = a tela Social, que volta a abrir ao fechar).
var _tcg_from := ""
var _map: Control
## Quem abriu a tela de Traits ("dex" = a ficha da Pokédex, que volta a abrir ao fechar).
var _traits_from := ""
var _picker: Control
var _picked: String = "easy"
## Local do mapa regional escolhido para a próxima run ("" = run avulsa).
var _site := ""
var _meta: Dictionary = {}
var _dex_rows: Dictionary = {}
var _curtain: ColorRect
var _open_screen := ""
var _badges: Control
var _updater: Node
var _update_modal: Control
var _leaving := false


func _ready() -> void:
	_load_data()
	_camp = CampScene.new()
	_camp.name = "Acampamento"
	add_child(_camp)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	ui.layer = 1
	add_child(ui)
	_menu = CampMenu.new()
	_menu.name = "Menu"
	ui.add_child(_menu)
	_menu.tab_changed.connect(_on_tab)
	_menu.depart_requested.connect(open_map)
	_menu.badges_requested.connect(open_badges)
	_menu.dex_requested.connect(open_dex)
	_menu.looks_requested.connect(open_looks)
	_menu.gacha_requested.connect(open_gacha)
	_menu.traits_requested.connect(open_traits)
	_menu.tcg_requested.connect(open_tcg)
	_menu.social_requested.connect(open_social)
	_menu.upgrades_requested.connect(open_upgrades)
	_menu.mastery_requested.connect(open_mastery)
	_menu.shop_requested.connect(open_shop)
	_menu.quit_requested.connect(_quit)
	_menu.web_import_requested.connect(open_web_import)
	_menu.claim_requested.connect(claim_mission)
	_menu.reroll_requested.connect(reroll_mission)
	_camp.prop_clicked.connect(_on_prop)
	var top := CanvasLayer.new()
	top.name = "Telas"
	top.layer = 2
	add_child(top)
	_screens = Control.new()
	_screens.name = "Fundo"
	_screens.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screens.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_child(_screens)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screens.add_child(dim)
	var host := UiStyle.stage()
	host.name = "Moldura"
	host.offset_left = -SCREEN_W * 0.5
	host.offset_right = SCREEN_W * 0.5
	host.mouse_filter = Control.MOUSE_FILTER_STOP
	_screens.add_child(host)
	_picker = (load("res://scripts/pokemon_picker.gd") as Script).new()
	_picker.back_requested.connect(back_to_title)
	_picker.visible = false
	host.add_child(_picker)
	_dex = (load("res://scripts/pokedex_ui.gd") as Script).new()
	# A troca de parceiro aparece ao fechar a Pokédex (back_to_title), para o pulinho ser visto.
	_dex.closed.connect(back_to_title)
	host.add_child(_dex)
	_gacha = (load("res://scripts/gacha_ui.gd") as Script).new()
	_gacha.closed.connect(back_to_title)
	host.add_child(_gacha)
	_upgrades = (load("res://scripts/upgrades_ui.gd") as Script).new()
	_upgrades.closed.connect(back_to_title)
	host.add_child(_upgrades)
	_mastery = (load("res://scripts/mastery_ui.gd") as Script).new()
	_mastery.closed.connect(back_to_title)
	host.add_child(_mastery)
	# Loja Kecleon e Mochila (plano 2026-12-09-loja-kecleon): moram no Mercado.
	_shop = (load("res://scripts/kecleon_shop_ui.gd") as Script).new()
	_shop.closed.connect(back_to_title)
	host.add_child(_shop)
	# Traits (plano 2026-12-09-traits): pela Coleção ou pela ficha da Pokédex ([R]).
	_traits = (load("res://scripts/trait_ui.gd") as Script).new()
	_traits.closed.connect(_close_traits)
	host.add_child(_traits)
	_dex.connect("traits_requested", func(dex: int) -> void: open_traits(dex, "dex"))
	# Álbum TCG (plano 2026-12-09-album-tcg): mora na Coleção.
	_profile = ProfileService.new()
	_profile.name = "PerfilOnline"
	add_child(_profile)
	_profile.connect("updated", _refresh_social)
	_tcg_album = (load("res://scripts/tcg_album_ui.gd") as Script).new()
	_tcg_album.closed.connect(_close_tcg)
	_tcg_album.call("set_profile_service", _profile)
	host.add_child(_tcg_album)
	# Social (plano 2026-12-13-online-profile): mora na Coleção, ao lado do Álbum.
	_social = (load("res://scripts/online/social_ui.gd") as Script).new()
	_social.name = "Social"
	_social.call("set_service", _profile)
	_social.call("set_books", _meta)
	_social.connect("closed", back_to_title)
	_social.connect("album_requested", open_tcg.bind("social"))
	host.add_child(_social)
	# Amigos (plano 2026-12-13-online-friends): o autoload OnlineSocial; o selo do botão Social mostra os pedidos.
	set_friends_service(get_node_or_null("/root/OnlineSocial"))
	set_chat_service(get_node_or_null("/root/OnlineChat"))
	set_trade_service(get_node_or_null("/root/OnlineTrades"))
	# Mapa-múndi e mapa regional: tela de 1280 px (fora da moldura de 1056), por cima do escurecimento.
	_map = (load("res://scripts/region_map_ui.gd") as Script).new()
	_map.name = "Mapa"
	_map.connect("closed", back_to_title)
	_map.connect("start_requested", _on_site_start)
	_screens.add_child(_map)
	# Estojo de insígnias (plano kanto, K4): tela de 1280 px como o mapa, aberta pelo botão "Insígnias" da aba Jogar.
	_badges = (load("res://scripts/badge_case_ui.gd") as Script).new()
	_badges.name = "Insignias"
	_badges.connect("closed", back_to_title)
	_screens.add_child(_badges)
	_curtain = ColorRect.new()
	_curtain.name = "Cortina"
	_curtain.color = Color(0, 0, 0, 0)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_curtain)
	# Auto-updater (plano 2026-12-10-auto-updater): checa GitHub Releases fora do editor e exibe modal acima das telas.
	var upd_layer := CanvasLayer.new()
	upd_layer.name = "Atualizacao"
	upd_layer.layer = 3
	add_child(upd_layer)
	_update_modal = (load("res://scripts/update_modal_ui.gd") as Script).new()
	_update_modal.name = "ModalAtualizacao"
	upd_layer.add_child(_update_modal)
	_updater = (load("res://scripts/auto_updater.gd") as Script).new()
	_updater.name = "AutoUpdater"
	add_child(_updater)
	_updater.connect("update_available", _on_update_available)
	_updater.connect("progress_changed", func(dl: int, tot: int, spd: float, stg: String) -> void:
		_update_modal.call("set_progress", dl, tot, spd, stg))
	_updater.connect("update_failed", func(msg: String, url: String) -> void:
		_update_modal.call("show_error", msg, url))
	_updater.connect("update_ready_to_restart", func(_exe: String) -> void:
		_update_modal.call("show_restarting"))
	_update_modal.connect("update_confirmed", func(info: Dictionary) -> void:
		_updater.call("start_download", info))
	_update_modal.connect("update_cancelled", func() -> void:
		_updater.call("cancel_download"))
	_show_screen("")
	_refresh_partner()
	_updater.call("start_check")


func _on_update_available(info: Dictionary) -> void:
	if _leaving or _update_modal == null:
		return
	_update_modal.call("show_available", info)


func _unhandled_input(event: InputEvent) -> void:
	if _update_modal != null and _update_modal.visible and event.is_action_pressed("ui_cancel"):
		if bool(_update_modal.call("handle_cancel")):
			get_viewport().set_input_as_handled()
			return
	if _screens.visible and event.is_action_pressed("ui_cancel"):
		if _open_screen == "traits":
			_close_traits()
		elif _open_screen == "map":
			_map.call("back")
		elif _open_screen == "tcg":
			_tcg_album.call("back")
		elif _open_screen == "social":
			_social.call("back")
		else:
			back_to_title()
		get_viewport().set_input_as_handled()


## Abre a aba `tab` (play, collection, progress, market, journal, settings).
func select_tab(tab: String) -> void:
	_show_screen("")
	_menu.select(tab)


func current_tab() -> String:
	return _menu.tab


func open_modes() -> void:
	select_tab("play")


## Pokédex e Gacha moram na Coleção: abrir marca a aba, e fechar volta para ela.
func open_dex() -> void:
	_menu.select("collection")
	_show_screen("dex")


## Aparência do parceiro (plano skins-e-shinies-do-web, F3): a Pokédex já na aba Visual, com o parceiro escolhido.
func open_looks() -> void:
	open_dex()
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg:
		_dex.call("_select", int(cfg.dex))
	_dex.call("open_looks")


## A Tenda de Pesquisa mora no Progresso: abrir marca a aba, e fechar volta para ela.
func open_upgrades() -> void:
	_menu.select("progress")
	_show_screen("upgrades")


## A Maestria também mora no Progresso.
func open_mastery() -> void:
	_menu.select("progress")
	_show_screen("mastery")


## A Loja Kecleon (e a Mochila, `tab` "bag") mora no Mercado.
func open_shop(tab := "shop") -> void:
	_menu.select("market")
	_show_screen("shop")
	_shop.call("open", tab)
	_shop.call("focus_default")


## Traits: `dex` 0 = a linha do parceiro; `from` "dex" volta para a Pokédex ao fechar.
func open_traits(dex := 0, from := "") -> void:
	_menu.select("collection")
	_traits_from = from
	_show_screen("traits")
	_traits.call("open", dex)
	_traits.call("focus_default")


func _close_traits() -> void:
	if _traits_from == "dex":
		_traits_from = ""
		_show_screen("dex")
		_dex.call("refresh")
		return
	back_to_title()


## Mapa-múndi (o "Partir" da aba Jogar): começa no mundo, com a última dificuldade escolhida.
func open_map() -> void:
	_menu.select("play")
	_show_screen("map")
	_map.call("open", _picked)
	_map.call("focus_default")


## Estojo de insígnias (mora na aba Jogar, junto do resumo de Kanto).
func open_badges() -> void:
	_menu.select("play")
	_show_screen("badges")
	_badges.call("open")
	_badges.call("focus_default")


func open_gacha() -> void:
	_menu.select("collection")
	_show_screen("gacha")


## `from` "social": fechar o álbum volta para a tela Social.
func open_tcg(from := "") -> void:
	_tcg_from = from
	_menu.select("collection")
	_refresh_profile()
	_show_screen("tcg")


func _close_tcg() -> void:
	if _tcg_from == "social":
		_tcg_from = ""
		open_social()
		return
	back_to_title()


func open_social() -> void:
	_menu.select("collection")
	_refresh_profile()
	_show_screen("social")


## Pede o perfil ao servidor; sem sessão não pede nada (o álbum segue como offline).
func _refresh_profile() -> void:
	if bool(_profile.call("is_online")):
		_profile.call("refresh")


## Troca o serviço de amigos (o autoload; os checks entregam um falso) e pede a lista ao abrir o acampamento (sem
## sessão, `refresh` não envia nada).
func set_friends_service(service: Node) -> void:
	if _friends != null and _friends.is_connected("updated", _refresh_friends_badge):
		_friends.disconnect("updated", _refresh_friends_badge)
	_friends = service
	_social.call("set_friends_service", service)
	if _friends != null:
		_friends.connect("updated", _refresh_friends_badge)
		_friends.call("refresh")
	_refresh_friends_badge()


## Troca o serviço do chat (o autoload; os checks entregam um falso).
func set_chat_service(service: Node) -> void:
	if _chat != null and _chat.is_connected("updated", _refresh_friends_badge):
		_chat.disconnect("updated", _refresh_friends_badge)
	_chat = service
	_chat_asked = false
	_social.call("set_chat_service", service)
	if _chat != null:
		_chat.connect("updated", _refresh_friends_badge)
	_refresh_friends_badge()


## Troca o serviço de trocas (o autoload; os checks entregam um falso). O álbum mostra os cadeados e o histórico.
func set_trade_service(service: Node) -> void:
	if _trades != null and _trades.is_connected("updated", _refresh_friends_badge):
		_trades.disconnect("updated", _refresh_friends_badge)
	_trades = service
	_trades_asked = false
	_social.call("set_trade_service", service)
	_tcg_album.call("set_trade_service", service)
	if _trades != null:
		_trades.connect("updated", _refresh_friends_badge)
	_refresh_friends_badge()


## Selo do botão Social: pedidos de amizade esperando resposta, mensagens não lidas (silenciados não contam) e
## propostas de troca recebidas. Na primeira vez que a lista de amigos chega, pede as não lidas e as trocas (depois,
## os serviços consultam sozinhos).
func _refresh_friends_badge() -> void:
	var n := 0
	if _friends != null and bool(_friends.call("is_loaded")):
		n = int(_friends.call("pending_count"))
		var has_friends := not (_friends.call("friends") as Array).is_empty()
		if _chat != null and not _chat_asked and has_friends:
			_chat_asked = true
			_chat.call("refresh_unread")
		if _trades != null and not _trades_asked and has_friends:
			_trades_asked = true
			_trades.call("refresh")
	var unread := int(_chat.call("total_unread")) if _chat != null else 0
	var offers := int(_trades.call("incoming_count")) if _trades != null and bool(_trades.get("loaded")) else 0
	_menu.set_social_pending(n, unread, offers)


## Legenda do botão Social: o apelido quando já existe.
func _refresh_social() -> void:
	var text := ""
	if bool(_profile.call("has_nickname")):
		text = str(_profile.get("profile").get("nickname", ""))
	_menu.set_social_summary(text)


## Fecha Pokédex/Gacha e volta para o acampamento, com o foco no que abriu a tela.
func back_to_title() -> void:
	var was := _open_screen
	_show_screen("")
	_refresh_partner()
	_refresh_friends_badge()
	_menu.refocus({"dex": "Pokedex", "gacha": "Gacha", "upgrades": "Tenda", "mastery": "Maestria", "shop": "Loja", "traits": "Traits", "tcg": "AlbumTCG", "social": "Social", "map": "Partir", "badges": "Insignias"}.get(was, ""))


## "Partir": escurece a tela e entra na run. A entrada fica travada durante o fade.
func depart() -> void:
	if _leaving:
		return
	_leaving = true
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var fade := create_tween()
	fade.tween_property(_curtain, "color:a", 1.0, DEPART_FADE)
	fade.tween_callback(confirm_mode)


func confirm_mode() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg:
		cfg.mode = _picked
		cfg.site = _site
		cfg.threat = Regions.threat_of(_site)
	RunLoader.start(get_tree())


## "Iniciar" no painel do local: guarda o local e a dificuldade e parte.
func _on_site_start(site_id: String, mode: String) -> void:
	_site = site_id
	_picked = mode
	depart()


func _quit() -> void:
	get_node("/root/SaveGame").request_quit()


## Importar a partida do web (plano 2026-12-13-importar-partida-web): seletor de arquivo, fusão, aviso e reinício da tela.
func open_web_import() -> void:
	if _web_dialog == null:
		_web_dialog = FileDialog.new()
		_web_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_web_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_web_dialog.filters = PackedStringArray(["*.json ; Partida do web"])
		_web_dialog.title = "Importar partida do web"
		_web_dialog.file_selected.connect(_on_web_import_file)
		add_child(_web_dialog)
	_web_dialog.popup_centered_ratio(0.7)


func _on_web_import_file(path: String) -> void:
	var dlg := AcceptDialog.new()
	var save := get_node_or_null("/root/SaveGame")
	if save == null:
		dlg.dialog_text = "Não foi possível acessar o save."
	else:
		var r := WebImport.apply(save, FileAccess.get_file_as_string(path))
		if r["ok"]:
			dlg.dialog_text = "Partida importada: %d Pokémon novos e %d brilhantes. A tela será reiniciada." % [r["owned_added"], r["shiny_added"]]
			dlg.confirmed.connect(func() -> void: get_tree().reload_current_scene())
			dlg.canceled.connect(func() -> void: get_tree().reload_current_scene())
		else:
			dlg.dialog_text = str(r["error"])
	add_child(dlg)
	dlg.popup_centered()


func _on_tab(tab: String) -> void:
	if tab != "settings":
		_camp.focus(tab)


func _on_prop(tab: String, action: String) -> void:
	if action == "dex":
		open_dex()
	elif action == "gacha":
		open_gacha()
	elif action == "upgrades":
		open_upgrades()
	elif action == "shop":
		open_shop()
	elif tab != _menu.tab:
		_menu.select(tab)


func _show_screen(which: String) -> void:
	var opening := which != "" and not _screens.visible
	_open_screen = which
	_screens.visible = which != ""
	if opening:
		_screens.modulate.a = 0.0
		create_tween().tween_property(_screens, "modulate:a", 1.0, SCREEN_FADE)
	_menu.visible = which == ""
	_dex.visible = which == "dex"
	_gacha.visible = which == "gacha"
	_upgrades.visible = which == "upgrades"
	_mastery.visible = which == "mastery"
	_shop.visible = which == "shop"
	_traits.visible = which == "traits"
	_tcg_album.visible = which == "tcg"
	_social.visible = which == "social"
	_map.visible = which == "map"
	_badges.visible = which == "badges"
	_picker.visible = false
	if which == "gacha" and _gacha.has_method("refresh"):
		_gacha.call("refresh")
	if which == "tcg":
		_tcg_album.call("open")
		_tcg_album.call("focus_default")
	elif which == "social":
		_social.call("open")
		_social.call("focus_default")
	# Teclado/controle: a tela aberta já chega com foco.
	if which == "upgrades":
		_upgrades.call("open")
		_upgrades.call("focus_default")
	if which == "mastery":
		_mastery.call("open")
		_mastery.call("focus_default")
	if which == "dex":
		_dex.call("focus_default")
	elif which == "gacha":
		_gacha.call("focus_default")


func _refresh_partner() -> void:
	var dex := 4
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg:
		dex = int(cfg.dex)
		_menu.set_tickets(int(cfg.tickets), int(cfg.tickets_ten))
		_menu.set_collection((cfg.owned as Array).size(), _dex_rows.size(), int(cfg.tickets), int(cfg.tickets_ten))
	var save_t := get_node_or_null("/root/SaveGame")
	if save_t:
		var sdata: Dictionary = save_t.call("data")
		_menu.set_traits_count(Traits.owned_total(sdata))
		_menu.set_tcg_count(TcgCollection.owned_total(sdata), TcgCollection.total_cards())
	var save := get_node_or_null("/root/SaveGame")
	if save:
		_menu.set_coins(int(save.call("coins")))
		_menu.set_records(int(save.call("stat", "runs")), int(save.call("stat", "bestTime")), int(save.call("stat", "bestLevel")), int(save.call("stat", "totalKills")))
	var mon: Dictionary = _dex_rows.get(dex, {"name": "Charmander", "types": ["fire"]})
	_menu.show_partner(mon)
	if save:
		var looks: Array = save.call("appearances", dex)
		var have := 0
		for lk: Dictionary in looks:
			if bool(lk["own"]):
				have += 1
		_menu.set_partner_looks(have, looks.size())
	_refresh_upgrades(dex, mon)
	_menu.set_mastery_summary(Mastery.total_levels(), Mastery.TYPES.size() * Mastery.max_level, Mastery.medal_count())
	_refresh_market()
	_refresh_journal()
	_refresh_region()
	var book: Variant = _meta.get(str(dex), {})
	if book is Dictionary and (book as Dictionary).has("Idle"):
		_camp.set_partner(dex, book)


## Resumo da região atual (Regions.current_region) na aba Jogar: locais vencidos, insígnias e o próximo local aberto na ordem sugerida.
func _refresh_region() -> void:
	Regions.ensure()
	var save := get_node_or_null("/root/SaveGame")
	if save == null or Regions.regions.is_empty():
		return
	var data: Dictionary = save.call("data")
	var r := Regions.region(Regions.current_region(data))
	var next := ""
	for s in r.sites:
		if Regions.is_open(data, s.id) and not Regions.site_won(data, s.id):
			next = s.name
			break
	var won := Regions.sites_won(data, r.id)
	_menu.set_region_summary("%s · %d / %d locais vencidos%s" % [r.name, won, Regions.sites_total(data, r.id),
		("\nSugerido: " + next) if next != "" else ""], won, Regions.sites_total(data, r.id))
	# Botão do estojo (K4): a contagem e o marco de conjunto mais alto ativo, ou quantas faltam para o próximo.
	var have := Regions.badge_count(data, r.id)
	var top := ""
	var coming: Regions.BadgeSet = null
	for b in r.sets:
		if have >= b.need:
			top = b.name
		elif coming == null:
			coming = b
	var sub := "%d / %d conquistadas" % [have, r.gyms()]
	if top != "":
		sub += " · %s ativo" % top
	elif coming != null:
		sub += " · %s com %d" % [coming.name, coming.need]
	_menu.set_badges_summary(sub)


## Pega o prêmio de uma missão (plano diario-missoes, T3). Sem prêmio pronto, avisa.
func claim_mission(is_weekly: bool, index: int) -> bool:
	var j := get_node_or_null("/root/Journal")
	if j == null:
		return false
	var list: Array = j.call("weekly") if is_weekly else j.call("daily")
	if index < 0 or index >= list.size():
		return false
	var m: Dictionary = list[index]
	var ok := bool(j.call("claim", m, is_weekly))
	# Repinta antes de escrever o aviso: set_missions escreve o aviso padrão da troca.
	_refresh_partner()
	if ok:
		_menu.journal_note("Prêmio pego: " + str(j.call("reward_text", j.call("reward_of", m))) + ".")
	elif bool(m["claimed"]):
		_menu.journal_note("Este prêmio já foi pego.")
	else:
		_menu.journal_note("Ainda falta: " + str(j.call("text_of", m)) + ".")
	return ok


## Troca uma diária (uma vez por dia).
func reroll_mission(index: int) -> bool:
	var j := get_node_or_null("/root/Journal")
	if j == null:
		return false
	var ok := bool(j.call("reroll", index))
	_refresh_partner()
	if not ok:
		_menu.journal_note("A troca de hoje já foi usada.")
	return ok


func _refresh_journal() -> void:
	var j := get_node_or_null("/root/Journal")
	if j == null:
		return
	# Como o menu do web (menu.js open → checkAch): coleção e tiradas mudam fora da run.
	j.call("check_achievements")
	var rows: Array = []
	for pair: Array in [["daily", false], ["weekly", true]]:
		var list: Array = j.call(str(pair[0]))
		for i in list.size():
			var m: Dictionary = list[i]
			rows.append({"slot": "%s/%d" % [pair[0], i], "title": j.call("text_of", m), "prog": int(m["prog"]),
				"goal": int(m["goal"]), "reward": j.call("reward_text", j.call("reward_of", m)), "done": bool(j.call("is_done", m)),
				"claimed": bool(m["claimed"]), "can_reroll": not bool(pair[1]) and not bool(m["claimed"])})
	var mm: Dictionary = j.call("ensure")
	_menu.set_missions(rows, bool(mm.get("rerolled", false)))
	var names := {}
	for c in j.get("cats"):
		names[str(c[0])] = str(c[1])
	var achs: Array = []
	for a: Dictionary in j.call("achievements"):
		achs.append({"id": a["id"], "cat": a["cat"], "cat_name": names.get(str(a["cat"]), ""), "tier": int(a["tier"]),
			"name": a["name"], "desc": a["desc"], "value": int(j.call("ach_value", a)), "goal": int(j.call("ach_goal", a)),
			"reward": j.call("reward_text", a["reward"]), "done": bool(j.call("has_ach", str(a["id"])))})
	_menu.set_achievements(achs)
	var pending := int(j.call("pending"))
	_menu.set_journal_pending(pending)
	_camp.set_journal_pending(pending)


## O resumo do Progresso (parceiro, pontos e moedas); a compra mora na Tenda de Pesquisa.
func _refresh_upgrades(dex: int, mon: Dictionary) -> void:
	var up := get_node_or_null("/root/Upgrades")
	if up == null:
		return
	_menu.set_upgrades_summary(str(mon.get("name", "")), Vector2i(int(up.call("spent", dex)), int(up.call("cap_of", dex))))


## Subtítulos do Mercado: as MTs de hoje que o parceiro aprende e o que há na Mochila.
func _refresh_market() -> void:
	var save := get_node_or_null("/root/SaveGame")
	if save == null:
		return
	var data: Dictionary = save.call("data")
	var partner := int(save.call("partner_dex"))
	var fits := 0
	for id in KecleonShop.daily_tms(data):
		if KecleonShop.can_learn(data, partner, id):
			fits += 1
	var tms := 0
	for id in KecleonShop.bag_tms(data):
		tms += KecleonShop.tm_count(data, id)
	_menu.set_market_summary("%d MTs hoje · %d para o parceiro" % [KecleonShop.daily, fits],
		"%d MT%s · %d Menta%s" % [tms, "" if tms == 1 else "s", KecleonShop.count(data, "mint"), "" if KecleonShop.count(data, "mint") == 1 else "s"])


func _load_data() -> void:
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if meta is Dictionary:
		_meta = meta
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	if rows is Array:
		for entry in rows:
			if entry is Dictionary:
				_dex_rows[int((entry as Dictionary).get("dex", 0))] = entry
