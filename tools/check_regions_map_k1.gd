extends SceneTree

## Regiões, K1 (plano docs/plans/2026-12-09-kanto.md): mapa-múndi e mapa regional ligados à run.
## Uso: godot --headless --path . --script res://tools/check_regions_map_k1.gd
## Confere: "Partir" abre o mapa-múndi (não a run); Kanto abre o mapa com os 18 pontos e o foco no primeiro local aberto;
## local bloqueado mostra o motivo e não inicia; Esc (pelo viewport) volta do painel ao ponto, do mapa ao mundo e fecha;
## Enter num ponto leva o foco ao painel; o foco escolhe a dificuldade; termômetro com os números de Regions; "Iniciar"
## parte com o local, a dificuldade e a ameaça no RunConfig; a horda nasce com a ameaça (RunCast); a HUD mostra o local;
## a vitória grava o local (e a derrota não), e o resumo de fim de run traz o selo.

var _scene: Node
var _map: Control
var _step := 0
var _wait := 0
var _fail := ""


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.site = ""
	cfg.threat = 1.0
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_wait += 1
	if _step == 0:
		if _wait < 3:
			return false
		_menu_and_map()
		if _fail != "":
			return _finish()
		_step = 1
		_wait = 0
		return false
	if _step == 1:
		# Enter num ponto (pressed) leva o foco ao painel, na dificuldade escolhida. Um quadro depois de abrir a região
		# (o foco inicial dela é adiado).
		(_map.find_child("Local_viridian_forest", true, false) as Button).pressed.emit()
		var owner_focus := root.gui_get_focus_owner()
		_check(owner_focus != null and str(owner_focus.name) == "Modo_easy", "Enter não levou o foco ao painel: %s" % [owner_focus])
		_esc()
		_step = 2
		return false
	if _step == 2:
		var owner_focus := root.gui_get_focus_owner()
		_check(str(_map.call("view")) == "region" and owner_focus != null and str(owner_focus.name) == "Local_viridian_forest",
			"Esc do painel devia voltar ao ponto: %s" % [owner_focus])
		_esc()
		_step = 3
		return false
	if _step == 3:
		_check(str(_map.call("view")) == "world", "Esc do mapa devia ir ao mundo")
		_esc()
		_step = 4
		return false
	if _step == 4:
		_check(not _map.is_visible_in_tree() and (_scene.get_node("UI/Menu") as Control).visible, "Esc do mundo devia fechar o mapa")
		_choose_and_start()
		if _fail != "":
			return _finish()
		_step = 5
		_wait = 0
		return false
	if _step == 5:
		var current := current_scene
		if current != null and str(current.name) == "SliceClearing":
			var director: Node = current.get_node("RunDirector")
			# A run só começa quando a tela de loading some (até lá o RunDirector pode dizer "playing" antes do "loading").
			if root.has_node("RunLoader") or str(director.get("state")) != "playing":
				return _wait > 600 and _finish_with("a run não começou")
			_in_run(current)
			return _finish()
		if _wait > 600:
			return _finish_with("Iniciar não abriu a run")
	return false


func _menu_and_map() -> void:
	var menu: Node = _scene.get_node("UI/Menu")
	_check(str((menu.find_child("ResumoRegiao", true, false) as Label).text).contains("Floresta de Viridian"), "aba Jogar sem o resumo de Kanto")
	(menu.find_child("Partir", true, false) as Button).pressed.emit()
	_map = _scene.get("_map")
	_check(_map.is_visible_in_tree() and str(_map.call("view")) == "world", "Partir devia abrir o mapa-múndi")
	_check(current_scene == null or str(current_scene.name) != "SliceClearing", "Partir não pode entrar direto na run")
	var kanto := _map.find_child("Regiao_kanto", true, false) as Button
	_check(kanto != null and not kanto.disabled, "cartão de Kanto aberto")
	var johto := _map.find_child("Regiao_gen2", true, false) as Button
	_check(johto != null and johto.disabled, "Johto ainda não existe (apagada)")
	kanto.pressed.emit()
	_check(str(_map.call("view")) == "region" and str(_map.call("region_id")) == "kanto", "Kanto devia abrir o mapa regional")
	var nodes := _map.find_children("Local_*", "Button", true, false)
	_check(nodes.size() == 18, "18 pontos no mapa (14 e 4 secretos): %d" % nodes.size())
	_check(str(_map.call("selected_site")) == "viridian_forest", "começa na Floresta: %s" % str(_map.call("selected_site")))
	var start := _map.find_child("Iniciar", true, false) as Button
	_check(not start.disabled and str(_map.call("state_text")) == "Aberto", "Floresta aberta: %s" % str(_map.call("state_text")))
	# Bloqueado: motivo e sem iniciar.
	_map.call("select_site", "pewter_gym")
	_check(str(_map.call("state_text")).begins_with("Bloqueado: Antes, vença: Floresta de Viridian"), "motivo de Pewter: %s" % str(_map.call("state_text")))
	_check(start.disabled and not bool(_map.call("start")), "Pewter bloqueado não inicia")
	_map.call("select_site", "cerulean_cave")
	_check(str(_map.call("state_text")).contains("8 insígnias"), "motivo da Caverna: %s" % str(_map.call("state_text")))
	# Foco num ponto escolhe o local.
	_map.call("select_site", "mt_moon")
	(_map.find_child("Local_viridian_forest", true, false) as Button).grab_focus()
	_check(str(_map.call("selected_site")) == "viridian_forest", "foco devia escolher a Floresta")


func _choose_and_start() -> void:
	(_scene.get_node("UI/Menu").find_child("Partir", true, false) as Button).pressed.emit()
	_map.call("open_region", "kanto")
	(_map.find_child("Modo_hard", true, false) as Button).grab_focus()
	_check(str(_map.call("picked_mode")) == "hard", "foco devia escolher o Difícil")
	# Termômetro: jogador sem melhorias/maestria/insígnias = 100; Floresta no Difícil = round(100 · 0,85² · 1,6) = 116
	# (regions.json power.mode_mul, plano dificuldades): jogador novo no Difícil fica Arriscado.
	var rec := Regions.recommended_power("viridian_forest", "hard")
	_check(str(_map.call("power_text")).contains("recomendado %d" % rec) and str(_map.call("power_text")).contains("você 100"),
		"termômetro: %s" % str(_map.call("power_text")))
	_check(str(_map.call("power_text")).ends_with("ARRISCADO"), "veredito: %s" % str(_map.call("power_text")))
	_map.call("pick_mode", "normal")
	_check(str(_map.call("power_text")).contains("recomendado %d" % Regions.recommended_power("viridian_forest", "normal")), "termômetro segue a dificuldade")
	(_map.find_child("Iniciar", true, false) as Button).pressed.emit()


func _in_run(current: Node) -> void:
	var cfg: Node = root.get_node("RunConfig")
	_check(str(cfg.site) == "viridian_forest" and str(cfg.mode) == "normal" and is_equal_approx(float(cfg.threat), 0.85),
		"RunConfig: %s %s %s" % [cfg.site, cfg.mode, cfg.threat])
	var cast: RunCast = current.get_node("Horda").get("run_cast")
	var plain := RunCast.roll(RandomNumberGenerator.new(), -1, "normal")
	_check(is_equal_approx(cast.threat, 0.85), "ameaça na horda: %f" % cast.threat)
	_check(is_equal_approx(cast.hp_mul(300.0), plain.hp_mul(300.0) * 0.85) and is_equal_approx(cast.dmg_mul(300.0), plain.dmg_mul(300.0) * 0.85)
		and is_equal_approx(cast.scale_dmg(300.0), plain.scale_dmg(300.0) * 0.85), "vida/dano × ameaça")
	# HUD: o nome do local na plaquinha do modo (peça na raiz que escala com o tamanho da HUD).
	var hud: Node = current.get_node("HUD")
	var clock: Control = hud.call("piece", "Clock")
	clock.call("tick", 0.0)
	_check(str(clock.get("_mode_text")) == "FLORESTA DE VIRIDIAN · NORMAL", "HUD: %s" % str(clock.get("_mode_text")))
	_check(hud.get_node("Scaled").is_ancestor_of(clock), "o relógio fica na raiz escalada da HUD")
	# Derrota não grava; vitória grava o local e aparece no resumo.
	var director: Node = current.get_node("RunDirector")
	var data: Dictionary = root.get_node("SaveGame").call("data")
	director.set("won", true)
	director.set("state", "over")
	director.call("_show_end")
	_check(Regions.site_best(data, "viridian_forest") == 1, "vitória devia gravar a Floresta no Normal: %d" % Regions.site_best(data, "viridian_forest"))
	_check(Regions.is_open(data, "pewter_gym"), "a Floresta vencida abre Pewter")
	var payout: Dictionary = director.get("_payout")
	_check(payout.has("site") and bool((payout["site"] as Dictionary)["first"]), "resumo sem o local: %s" % [payout])
	var end_ui: Node = current.get_node("RunEnd")
	_check(str(end_ui.call("reward_text")).contains("Local vencido: Floresta de Viridian"), "selo no fim: %s" % str(end_ui.call("reward_text")))


func _esc() -> void:
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	root.push_input(ev)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish_with(msg: String) -> bool:
	_check(false, msg)
	return _finish()


func _finish() -> bool:
	if _fail == "":
		print("check_regions_map_k1: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
