extends SceneTree

## Esconderijo Rocket, K6 (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_site_k6_rocket.gd
## Confere: 12:00; o chão do esconderijo e as luzes de alerta no ar (pulso de alarme com o recruta no mapa); o Meowth ladrão
## (foge, derrubado solta as moedas do web, escapa sem nada); a emboscada (recruta com arte própria, bando da horda em lote dos
## tipos do local, solto bola a bola, bando derrubado larga a bolsa e o recruta foge; no tempo, foge sem nada); o Assalto (o
## Meowth corre até o jogador sem ferir, rouba 35% das moedas pegas ou o mínimo, devolve o dobro se cair, foge com elas se
## escapar); o final é o Weezing do Executivo com Koffing; vencer dá as moedas e o ticket ×10 (no save e no RunConfig).

const SITE := "rocket_hideout"

var _scene: Node
var _run: Node
var _ev: Node
var _thief: Node
var _amb: Node
var _horde: Node
var _player: Node2D
var _step := 0
var _wait := 0
var _fail := ""
var _finale: Node2D
var _t10 := 0
var _coins_before := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(SITE))
	cfg.set("dex", 4)


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			_setup()
			_run.set("time", 130.0)
			_run.set("_mark_cursor", 130.0)
			_run.set("state", "playing")
			_check(_thief.call("begin", 130.0) != null, "Meowth ladrão")
			var body := get_first_node_in_group("thief") as Node2D
			_check(body != null and float(body.get("flee_t")) > 0.0 and bool(body.get("harmless")) and body.get_node_or_null("Thief") != null, "o ladrão foge e não fere")
			_step = 2
			_wait = 0
		2:
			if _wait < 30:
				return false
			var body := get_first_node_in_group("thief") as Node2D
			_check(body != null, "o ladrão sumiu antes do tempo")
			if body != null:
				_check(body.global_position.distance_to(_player.global_position) > 150.0, "o ladrão devia fugir do jogador")
				_coins_before = _coin_sum()
				body.call("hurt", 1.0e9, "check")
			_step = 3
			_wait = 0
		3:
			if _wait < 4:
				return false
			_check(int(_thief.get("caught_n")) == 1 and _coin_sum() - _coins_before == 100, "ladrão derrubado: %d moedas no chão" % (_coin_sum() - _coins_before))
			_check(_thief.call("begin", 400.0) != null, "segundo ladrão")
			var brain := (get_first_node_in_group("thief") as Node2D).get_node("Thief")
			brain.set("_left", 0.05)
			_coins_before = _coin_sum()
			_step = 4
			_wait = 0
		4:
			if _wait < 10:
				return false
			_check(int(_thief.get("escaped_n")) == 1 and _coin_sum() == _coins_before and get_first_node_in_group("thief") == null, "ladrão que escapou não dá nada")
			_clear_coins()
			# Emboscada.
			var grunt: Node2D = _amb.call("begin", 320.0)
			_check(grunt != null and grunt.is_in_group("rocket_grunt") and grunt.is_in_group("rocket_alert"), "recruta da emboscada")
			if grunt != null:
				var sprite := grunt.get_node("Sprite") as Sprite2D
				_check(sprite.texture != null and sprite.texture.resource_path.contains("rocket_grunt_"), "arte do recruta: %s" % (sprite.texture.resource_path if sprite.texture else "nada"))
			_step = 5
			_wait = 0
		5:
			if _wait < 150:
				return false
			var n := int(_amb.call("pack_size", 320.0))
			_check(n == 5 and int(_amb.get("released")) == n and (_amb.get("pack") as PackedInt32Array).size() == n, "bando solto: %d de %d" % [int(_amb.get("released")), n])
			var grunt := get_first_node_in_group("rocket_grunt") as Node2D
			_check(grunt != null and int(grunt.get("thrown")) == n, "bolas jogadas")
			var cast: RunCast = _horde.get("run_cast")
			var sp: PackedInt32Array = _horde.get("species")
			var typed := 0
			for i in int(_horde.get("count")):
				for ty: Variant in cast.defs[sp[i]].get("types", []):
					if str(ty) in ["normal", "poison", "dark"]:
						typed += 1
						break
			# O bando (e as crias de um invocador dele) são dos tipos do local.
			_check(typed == int(_horde.get("count")) and typed >= n, "bando dos tipos do local: %d de %d" % [typed, int(_horde.get("count"))])
			var atmo := _scene.find_child("Atmosphere", true, false)
			var alarm := atmo.get_node("HideoutAlarm") as Polygon2D
			_check(is_equal_approx(float((alarm.material as ShaderMaterial).get_shader_parameter("alarm_k")), 1.0), "alarme com o recruta no mapa")
			_coins_before = _coin_sum()
			_horde.call("clear")
			_step = 6
			_wait = 0
		6:
			if _wait < 6:
				return false
			_check(int(_amb.get("won_n")) == 1 and _coin_sum() - _coins_before == 40, "bando derrubado: bolsa %d" % (_coin_sum() - _coins_before))
			var grunt := get_first_node_in_group("rocket_grunt") as Node2D
			_check(grunt == null or bool(grunt.get("leaving")), "o recruta devia fugir")
			_check(_amb.call("begin", 500.0) != null, "segunda emboscada")
			_step = 7
			_wait = 0
		7:
			if _wait < 150:
				return false
			_amb.set("_left", 0.02)
			_step = 8
			_wait = 0
		8:
			if _wait < 4:
				return false
			_check(int(_amb.get("lost_n")) == 1 and int(_amb.get("won_n")) == 1, "emboscada perdida no tempo")
			_horde.call("clear")
			_clear_coins()
			# Assalto: rouba 35% das moedas pegas (200 -> 70).
			_run.set("pickup_coins", 200)
			_check(_ev.call("begin", 600.0) != null, "Assalto")
			_step = 9
			_wait = 0
		9:
			if int(_ev.get("robbed_n")) == 0 and _wait < 600:
				return false
			_check(int(_ev.get("robbed_n")) == 1 and int(_ev.get("last_stolen")) == 70 and int(_run.get("pickup_coins")) == 130, "roubo: %d, sobra %d" % [int(_ev.get("last_stolen")), int(_run.get("pickup_coins"))])
			var body := get_first_node_in_group("thief") as Node2D
			_check(body != null and float(body.get("flee_t")) > 0.0, "o Meowth devia fugir com as moedas")
			_check(body != null and bool(body.get("harmless")), "o Meowth não fere")
			_coins_before = _coin_sum()
			if body != null:
				body.global_position = _player.global_position + Vector2(420, 0) # longe do ímã do jogador
				body.call("hurt", 1.0e9, "check")
			_step = 10
			_wait = 0
		10:
			if _wait < 4:
				return false
			_check(int(_ev.get("recovered_n")) == 1 and _coin_sum() - _coins_before == 140, "devolve o dobro: %d" % (_coin_sum() - _coins_before))
			_clear_coins()
			# Assalto com poucas moedas: rouba o mínimo (vira dívida) e escapa.
			_run.set("pickup_coins", 10)
			_check(_ev.call("begin", 800.0) != null, "segundo Assalto")
			_step = 11
			_wait = 0
		11:
			if int(_ev.get("robbed_n")) < 2 and _wait < 600:
				return false
			_check(int(_ev.get("last_stolen")) == 25 and int(_run.get("pickup_coins")) == -15, "roubo mínimo: %d, sobra %d" % [int(_ev.get("last_stolen")), int(_run.get("pickup_coins"))])
			var body := get_first_node_in_group("thief") as Node2D
			if body != null:
				body.get_node("Thief").set("_left", 0.05)
			_step = 12
			_wait = 0
		12:
			if _wait < 10:
				return false
			_check(int(_ev.get("lost_n")) == 1 and _coin_sum() == 0, "Meowth fugiu com as moedas")
			_run.set("pickup_coins", 0)
			_calm()
			_t10 = int(root.get_node("RunConfig").get("tickets_ten"))
			_run.set("time", 719.9)
			_run.set("_mark_cursor", 719.9)
			_step = 13
			_wait = 0
		13:
			if _wait < 20:
				return false
			var finale := get_first_node_in_group("finale") as Node2D
			_check(finale != null and str(finale.get("mon_name")) == "Weezing do Executivo" and int(finale.get("dex")) == 110, "Weezing final")
			if finale == null:
				return _finish()
			_finale = finale
			var hud: Node = _scene.get_node("HUD")
			var clock: Control = hud.call("piece", "Clock")
			hud.set("finale_up", true)
			clock.call("tick", 0.0)
			_check(str(clock.get("_limit_text")) == "EXECUTIVO ROCKET", "placar no final: %s" % str(clock.get("_limit_text")))
			_step = 14
			_wait = 0
		14:
			if _wait < 240:
				return false
			var brain := _finale.get_node("Hive")
			var cast: RunCast = _horde.get("run_cast")
			_check(int(brain.get("swarmed")) > 0 and int(cast.defs[cast.swarm_sid]["dex"]) == 109, "Koffing do séquito")
			_finale.call("hurt", 1.0e12, "check")
			_step = 15
			_wait = 0
		15:
			if _wait < 3:
				return false
			_check(bool(_run.get("won")), "vencer o Weezing devia vencer o local")
			_run.call("_show_end")
			var site: Dictionary = (_run.get("_payout") as Dictionary).get("site", {})
			_check(int(site.get("coins", 0)) == 1100 and int(site.get("ticket10", 0)) == 1 and str(site.get("tm", "")) == "", "pagamento: %s" % [site])
			var text := str(_scene.get_node("RunEnd").call("reward_text"))
			_check(text.contains("Local vencido: Esconderijo Rocket") and text.contains("+1100 moedas do local") and text.contains("+1 ticket ×10 do local"), "resumo: %s" % text)
			var data: Dictionary = root.get_node("SaveGame").call("data")
			_check(int(root.get_node("RunConfig").get("tickets_ten")) == _t10 + 1 and int(data["tickets"]["t10"]) == _t10 + 1, "ticket ×10 no save: %d" % int(data["tickets"]["t10"]))
			return _finish()
	return false


func _setup() -> void:
	_run = _scene.get_node("RunDirector")
	_horde = _scene.get_node("Horda")
	_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), SiteTheme.current()))
	_run.set("state", "loading")
	var phase := _scene.get_node_or_null("FaseFacil")
	if phase != null:
		phase.queue_free()
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_run.set("xp_next", 1000000000) # sem subir de nível no meio (a carta pararia o relógio)
	_ev = _run.get_node_or_null("Event")
	_thief = _run.get_node_or_null("Thief")
	_amb = _run.get_node_or_null("Ambush")
	_check(_ev != null and _ev.has_method("_on_stole") and _thief != null and _amb != null, "Assalto, ladrão e emboscada no RunDirector")
	# O calendário fica parado: os começos são chamados à mão (begin); o passo ativo segue.
	for n: Node in [_ev, _thief, _amb]:
		n.set("_next", 1.0e9)
	_check(is_equal_approx(float(_run.get("run_s")), 720.0), "duração: %s" % _run.get("run_s"))
	var map := _scene.get_node("ClearingMap")
	var mat := (map.get_node("TerrainLayer") as Polygon2D).material as ShaderMaterial
	_check(int(mat.get_shader_parameter("ground_style")) == 11, "chão do esconderijo no shader")
	var atmo := _scene.find_child("Atmosphere", true, false)
	_check(atmo.get_node_or_null("HideoutAlarm") != null and atmo.get_node_or_null("CaveDark") == null and atmo.get_node_or_null("TowerMist") == null, "luzes de alerta no ar")


func _coin_sum() -> int:
	var n := 0
	for p in get_nodes_in_group("pickup"):
		if str(p.get("kind")) == "coin" and not p.is_queued_for_deletion():
			n += int(p.get("value"))
	return n


func _clear_coins() -> void:
	for p in get_nodes_in_group("pickup"):
		p.queue_free()


func _calm() -> void:
	_clear_coins()
	_run.set("pending_levels", 0)
	var ui := _scene.get_node_or_null("LevelUI")
	if ui != null and ui.has_method("close_cards"):
		ui.call("close_cards")
	if str(_run.get("state")) == "levelup":
		_run.call("finish_card")
	paused = false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_site_k6_rocket: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
