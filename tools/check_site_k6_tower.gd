extends SceneTree

## Torre Pokémon, K6 (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_site_k6_tower.gd
## Confere: 12:00; o chão do cemitério, a névoa e os fogos-fátuos no ar; os Fantasmas da horda marcados no desenho em lote
## (só as espécies Fantasma, o centro e os raios no shader); o Marowak fantasma (fora do Combat) flutua até o jogador, atira
## ossos e lamentos em lote, conta os toques e com 3 não se acalma (sem nada); sobreviver ao tempo cura e dá a bênção de +15%
## em tudo (no Combat); o final é o Gengar com Gastly; vencer dá a MT Fantasma e as moedas.

const SITE := "pokemon_tower"

var _scene: Node
var _run: Node
var _ev: Node
var _horde: Node
var _player: Node2D
var _step := 0
var _wait := 0
var _fail := ""
var _finale: Node2D
var _m0 := 0.0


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
			_phantoms_spawn()
			_step = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			_phantoms_read()
			_horde.call("clear")
			_run.set("time", 150.0)
			_run.set("_mark_cursor", 150.0)
			_run.set("state", "playing")
			var ghost: Node2D = _ev.call("begin", 150.0)
			_check(ghost != null and ghost.is_in_group("marowak_ghost") and int(ghost.get("strikes_left")) == 3, "Marowak fantasma")
			_check(ghost != null and root.get_node("Combat").call("ref_of", ghost) < 0, "o Marowak fica fora do Combat")
			_step = 3
			_wait = 0
		3:
			if int(_ev.get("rage_n")) == 0 and _wait < 1500:
				return false
			_check(int(_ev.get("touches")) == 3 and int(_ev.get("rage_n")) == 1 and int(_ev.get("peace_n")) == 0 and not SiteBoon.on(),
				"3 toques e ela não se acalma: toques %d, raiva %d" % [int(_ev.get("touches")), int(_ev.get("rage_n"))])
			_check(int(_ev.get("bones")) > 0, "ossos em lote: %d" % int(_ev.get("bones")))
			# Segunda: sem limite de toques (o check quer o fim do tempo), metade da vida.
			_ev.set("_strikes", 99)
			_check(_ev.call("begin", 400.0) != null, "segundo Marowak")
			_player.set("hp", float(_player.get("max_hp")) * 0.5)
			SiteBoon.reset()
			_m0 = float(root.get_node("Combat").call("attack_mul", Stats.SPECIAL, "fire"))
			_step = 4
			_wait = 0
		4:
			if _wait < 460:
				return false
			_check(int(_ev.get("wails")) > 0 and int(_ev.get("blinks")) > 0, "lamentos e saltos: %d %d" % [int(_ev.get("wails")), int(_ev.get("blinks"))])
			_ev.set("left", 0.02)
			_step = 5
			_wait = 0
		5:
			if _wait < 4:
				return false
			_check(int(_ev.get("peace_n")) == 1 and SiteBoon.on() and is_equal_approx(SiteBoon.mul("ghost"), 1.15), "paz do Marowak")
			var k := float(root.get_node("Combat").call("attack_mul", Stats.SPECIAL, "fire")) / _m0
			_check(is_equal_approx(k, 1.15), "bênção no Combat: %f" % k)
			_check(float(_player.get("hp")) >= float(_player.get("max_hp")) * 0.84, "a paz cura: %f de %f" % [float(_player.get("hp")), float(_player.get("max_hp"))])
			_check(get_first_node_in_group("marowak_ghost") == null, "o vulto devia sumir")
			_horde.call("clear")
			_calm()
			_run.set("time", 719.9)
			_run.set("_mark_cursor", 719.9)
			_step = 6
			_wait = 0
		6:
			if _wait < 20:
				return false
			var finale := get_first_node_in_group("finale") as Node2D
			_check(finale != null and str(finale.get("mon_name")) == "Gengar da Torre" and int(finale.get("dex")) == 94, "Gengar final")
			if finale == null:
				return _finish()
			_finale = finale
			var hud: Node = _scene.get_node("HUD")
			var clock: Control = hud.call("piece", "Clock")
			hud.set("finale_up", true)
			clock.call("tick", 0.0)
			_check(str(clock.get("_limit_text")) == "GENGAR", "placar no final: %s" % str(clock.get("_limit_text")))
			_step = 7
			_wait = 0
		7:
			if _wait < 240:
				return false
			var cast: RunCast = _horde.get("run_cast")
			_check(int(_finale.get_node("Hive").get("swarmed")) > 0 and int(cast.defs[cast.swarm_sid]["dex"]) == 92, "Gastly do séquito")
			_finale.call("hurt", 1.0e12, "check")
			_step = 8
			_wait = 0
		8:
			if _wait < 3:
				return false
			_check(bool(_run.get("won")), "vencer o Gengar devia vencer o local")
			_run.call("_show_end")
			var site: Dictionary = (_run.get("_payout") as Dictionary).get("site", {})
			_check(str(site.get("tm", "")) == "shadow-ball" and int(site.get("coins", 0)) == 1150, "pagamento: %s" % [site])
			var data: Dictionary = root.get_node("SaveGame").call("data")
			_check(KecleonShop.tm_count(data, "shadow-ball") == 1, "MT Fantasma no save")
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
	_run.set("xp_next", 1000000000)
	_ev = _run.get_node_or_null("Event")
	_check(_ev != null and _ev.has_method("_bones"), "RunDirector sem o Marowak fantasma")
	if _ev != null:
		_ev.set("_next", 1.0e9)
	_check(_run.get_node_or_null("Thief") == null and _run.get_node_or_null("Ambush") == null, "Torre sem ladrão nem emboscada")
	_check(is_equal_approx(float(_run.get("run_s")), 720.0), "duração: %s" % _run.get("run_s"))
	var map := _scene.get_node("ClearingMap")
	var mat := (map.get_node("TerrainLayer") as Polygon2D).material as ShaderMaterial
	_check(int(mat.get_shader_parameter("ground_style")) == 12, "chão da Torre no shader")
	var atmo := _scene.find_child("Atmosphere", true, false)
	_check(atmo.get_node_or_null("TowerMist") != null and atmo.get_node_or_null("Wisps") != null and atmo.get_node_or_null("CaveDark") == null
		and atmo.get_node_or_null("ForestFog") == null, "névoa e fogos-fátuos no ar")


## Um Fantasma e um não-Fantasma longe do jogador, para o desenho em lote marcar.
func _phantoms_spawn() -> void:
	var cast: RunCast = _horde.get("run_cast")
	var ghost_sid := -1
	var plain_sid := -1
	for sid in cast.defs.size():
		var types: Array = cast.defs[sid].get("types", [])
		if types.has("ghost") and ghost_sid < 0:
			ghost_sid = sid
		elif not types.has("ghost") and plain_sid < 0 and cast.species_bag[sid] != RunCast.BAG_NEVER:
			plain_sid = sid
	_check(ghost_sid >= 0 and plain_sid >= 0, "elenco sem Fantasma ou sem outro tipo")
	_horde.call("spawn", ghost_sid, _player.global_position + Vector2(400, 0), 1.0, 1.0, 0.01)
	_horde.call("spawn", plain_sid, _player.global_position + Vector2(-400, 0), 1.0, 1.0, 0.01)
	set_meta("sids", [ghost_sid, plain_sid])


func _phantoms_read() -> void:
	var render := _horde.get_node_or_null("Render")
	if render == null:
		for c in _horde.get_children():
			if c.has_method("rebuild_atlas"):
				render = c
	_check(render != null, "sem o HordeRender")
	if render == null:
		return
	var flags: PackedByteArray = render.get("_phantom_sp")
	var sids: Array = get_meta("sids")
	_check(flags.size() > 0 and flags[int(sids[0])] == 1 and flags[int(sids[1])] == 0, "espécies Fantasma marcadas")
	var mat := ((render.get_node("Sprites") as MultiMeshInstance2D).material as ShaderMaterial)
	var ph: Vector4 = mat.get_shader_parameter("phantom")
	var theme := SiteTheme.current()
	_check(is_equal_approx(ph.z, theme.phantom_near) and is_equal_approx(ph.w, theme.phantom_far) and Vector2(ph.x, ph.y).distance_to(_player.global_position) < 2.0,
		"revelação no shader: %s" % ph)
	var buf: PackedFloat32Array = render.get("_buf")
	var marked := 0
	for i in 2:
		var signs := roundi((1.0 - buf[i * 16 + 11]) * 8.0)
		if signs % 2 == 1:
			marked += 1
	_check(marked == 1, "um Fantasma marcado no buffer: %d" % marked)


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


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_site_k6_tower: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
