extends SceneTree

## Monte Lua, K6 (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_site_k6_moon.gd
## Confere: 12:00 e o placar; o chão da caverna no shader, as peças que brilham e a escuridão (quad com o jogador e as
## luzes das peças à vista; tiros inimigos acima dela); a Dança da Lua espera o chefe de marco, começa na hora com os 5
## Clefairy no círculo de luar (luz da escuridão), quem encosta neles fere, os intrusos entram pela roda, terminar com a roda
## inteira dá a bênção (+30% em Fada e +10% nos outros no Combat, que acaba no tempo) e perder Clefairy demais acaba sem nada;
## o final é o Clefable (com o corpo dele, chamando Clefairy da horda em lote e atirando em leque), vencer vence o local e
## o fim de run entrega a MT de Fada e as moedas.

const SITE := "mt_moon"

var _scene: Node
var _run: Node
var _ev: Node
var _horde: Node
var _step := 0
var _wait := 0
var _fail := ""
var _finale: Node2D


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
			_map_and_air()
			_run.set("time", 209.95)
			_run.set("_mark_cursor", 209.95)
			_ev.set("_next", 210.0)
			_run.set("state", "playing")
			_step = 2
			_wait = 0
		2:
			if _wait < 20:
				return false
			_check(int(_ev.get("started_n")) == 0, "a Dança não devia começar a 30 s do chefe de marco")
			var atmo := _scene.find_child("Atmosphere", true, false)
			_check(int(atmo.get("dark_lights")) >= 1, "escuridão sem luzes")
			_run.set("time", 139.9)
			_run.set("_mark_cursor", 139.9)
			_ev.set("_next", 140.0)
			_step = 3
			_wait = 0
		3:
			if _wait < 20:
				return false
			_check(int(_ev.get("started_n")) == 1 and bool(_ev.call("active")), "a Dança devia começar aos 140 s")
			var circle := get_first_node_in_group("moon_dance") as Node2D
			_check(circle != null and circle.is_in_group("site_light") and (_ev.get("dancer_hp") as PackedFloat32Array).size() == 5 and int(_ev.call("dancers_left")) == 5,
				"círculo de luar com 5 Clefairy")
			var holders := 0
			if circle != null:
				for c in circle.get_children():
					if c.name.begins_with("Clefairy"):
						holders += 1
			_check(holders == 5, "Clefairy desenhados: %d" % holders)
			# Inimigos em cima de um Clefairy (ficam ali: o jogador está longe e eles andam devagar no primeiro meio segundo).
			var cast: RunCast = _horde.get("run_cast")
			var rng: RandomNumberGenerator = root.get_node("Rng").get("elite")
			for k in 4:
				_horde.call("spawn", cast.pick(140.0, rng), _ev.call("dancer_pos", 0), 1.0, 1.0, 0.01)
			_step = 4
			_wait = 0
		4:
			if _wait < 70:
				return false
			var hp: PackedFloat32Array = _ev.get("dancer_hp")
			_check(float(_ev.get("hurt_total")) > 0.0 and hp[0] < 60.0, "quem encosta no Clefairy devia ferir: %.1f %s" % [float(_ev.get("hurt_total")), hp])
			_horde.call("clear")
			_ev.set("dancer_hp", PackedFloat32Array([60.0, 60.0, 60.0, 60.0, 60.0]))
			_step = 5
			_wait = 0
		5:
			if _wait < 120:
				return false
			_check(int(_ev.get("intruded")) > 0, "intrusos não entraram")
			# Fim com a roda inteira: a bênção.
			_horde.call("clear")
			var full := PackedFloat32Array([60.0, 60.0, 60.0, 60.0, 60.0])
			_ev.set("dancer_hp", full)
			SiteBoon.reset()
			var fairy0 := float(_combat().call("attack_mul", Stats.SPECIAL, "fairy"))
			var fire0 := float(_combat().call("attack_mul", Stats.SPECIAL, "fire"))
			_ev.set("left", 0.02)
			_step = 6
			_wait = 0
			set_meta("m0", [fairy0, fire0])
		6:
			if _wait < 4:
				return false
			var m0: Array = get_meta("m0")
			_check(int(_ev.get("blessed_n")) == 1 and not bool(_ev.call("active")) and SiteBoon.on() and SiteBoon.left > 29.0, "bênção da lua: %d %s %s %f %d" % [int(_ev.get("blessed_n")), _ev.call("active"), SiteBoon.on(), SiteBoon.left, int(_ev.get("failed_n"))])
			var kf := float(_combat().call("attack_mul", Stats.SPECIAL, "fairy")) / float(m0[0])
			var kx := float(_combat().call("attack_mul", Stats.SPECIAL, "fire")) / float(m0[1])
			_check(is_equal_approx(kf, 1.3) and is_equal_approx(kx, 1.1), "bênção no Combat: %f %f" % [kf, kx])
			SiteBoon.left = 0.05
			_step = 7
			_wait = 0
		7:
			if _wait < 10:
				return false
			_check(not SiteBoon.on(), "a bênção devia acabar no tempo")
			# Outra dança, e a roda perde Clefairy demais: acaba sem nada.
			_check(_ev.call("begin", 400.0) != null, "segunda Dança")
			_ev.set("dancer_hp", PackedFloat32Array([0.0, 0.0, 0.0, 60.0, 60.0]))
			_step = 8
			_wait = 0
		8:
			if _wait < 6:
				return false
			_check(int(_ev.get("failed_n")) == 1 and int(_ev.get("blessed_n")) == 1 and not bool(_ev.call("active")) and not SiteBoon.on(),
				"dança perdida: %d %d" % [int(_ev.get("failed_n")), int(_ev.get("blessed_n"))])
			_calm()
			_run.set("time", 719.9)
			_run.set("_mark_cursor", 719.9)
			_step = 9
			_wait = 0
		9:
			if _wait < 20:
				return false
			_finale_checks()
			if _finale == null:
				return _finish()
			_step = 10
			_wait = 0
		10:
			if _wait < 240:
				return false
			var brain := _finale.get_node("Hive")
			_check(int(brain.get("swarmed")) > 0 and int(brain.get("stung")) > 0, "final sem séquito/tiros: %s %s" % [brain.get("swarmed"), brain.get("stung")])
			var minions := 0
			var cast: RunCast = _horde.get("run_cast")
			var sp: PackedInt32Array = _horde.get("species")
			for i in int(_horde.get("count")):
				if sp[i] == cast.swarm_sid:
					minions += 1
			_check(minions > 0 and int(cast.defs[cast.swarm_sid]["dex"]) == 35, "Clefairy do séquito na horda em lote")
			_finale.call("hurt", 1.0e12, "check")
			_step = 11
			_wait = 0
		11:
			if _wait < 3:
				return false
			_check(bool(_run.get("won")) and str(_run.get("state")) == "over", "vencer o Clefable devia vencer o local")
			_run.call("_show_end")
			_end_checks()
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
	_scene.get_node("Charmander").set("dev_god", true)
	_ev = _run.get_node_or_null("Event")
	_check(_ev != null and _ev.has_method("dancer_pos"), "RunDirector sem a Dança da Lua")
	_check(_run.get_node_or_null("Thief") == null and _run.get_node_or_null("Ambush") == null, "Monte Lua sem ladrão nem emboscada")
	_check(is_equal_approx(float(_run.get("run_s")), 720.0), "duração do local: %s" % _run.get("run_s"))
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "/12:00", "placar: %s" % str(clock.get("_limit_text")))


func _map_and_air() -> void:
	var map := _scene.get_node("ClearingMap")
	var mat := (map.get_node("TerrainLayer") as Polygon2D).material as ShaderMaterial
	_check(int(mat.get_shader_parameter("ground_style")) == 10, "chão da caverna no shader")
	var atmo := _scene.find_child("Atmosphere", true, false)
	var dark := atmo.get_node_or_null("CaveDark") as Polygon2D
	_check(dark != null and atmo.get_node_or_null("TowerMist") == null and atmo.get_node_or_null("HideoutAlarm") == null and atmo.get_node_or_null("ForestFog") == null,
		"escuridão da caverna (e só ela) no ar")
	_check(dark != null and dark.get_index() < atmo.get_node("Spores").get_index(), "o pó que brilha por cima do escuro")
	_check(int((_horde.get("shots") as Node2D).z_index) > (atmo as Node2D).z_index, "tiros inimigos acima da escuridão")
	var deco := map.get_node("Deco")
	_check((deco.get("lights") as PackedVector4Array).size() > 0, "luzes das peças na janela")


func _finale_checks() -> void:
	var finale := get_first_node_in_group("finale") as Node2D
	_check(finale != null and str(finale.get("mon_name")) == "Clefable da Lua" and int(finale.get("dex")) == 36 and finale.get_node_or_null("Hive") != null
		and finale.is_in_group("boss"), "Clefable final")
	if finale == null:
		return
	_finale = finale
	_check(get_nodes_in_group("finale").size() == 1, "um final só")
	_check(not bool(_ev.call("active")), "a Dança não fica junto com o final")
	var hud: Node = _scene.get_node("HUD")
	var clock: Control = hud.call("piece", "Clock")
	hud.set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "CLEFABLE", "placar no final: %s" % str(clock.get("_limit_text")))


func _calm() -> void:
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	_run.set("pending_levels", 0)
	var ui := _scene.get_node_or_null("LevelUI")
	if ui != null and ui.has_method("close_cards"):
		ui.call("close_cards")
	if str(_run.get("state")) == "levelup":
		_run.call("finish_card")
	paused = false


func _end_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(bool(site.get("first", false)) and str(site.get("tm", "")) == "dazzling-gleam" and int(site.get("coins", 0)) == 1000, "pagamento do local: %s" % [site])
	var text := str(_scene.get_node("RunEnd").call("reward_text"))
	_check(text.contains("Local vencido: Monte Lua") and text.contains("MT %s na Mochila" % Regions.tm_name("dazzling-gleam")) and text.contains("+1000 moedas do local"),
		"resumo: %s" % text)
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(KecleonShop.tm_count(data, "dazzling-gleam") == 1 and bool(data["regions"]["kanto"]["sites"][SITE].get("gift", false)), "save sem a MT/marca")


func _combat() -> Node:
	return root.get_node("Combat")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_site_k6_moon: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
