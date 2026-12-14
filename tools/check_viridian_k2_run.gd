extends SceneTree

## Floresta de Viridian, K2 (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_viridian_k2_run.gd
## Confere: a run do local dura o tempo do local (10:00, placar "/10:00"), o chefe dos 9:00 sai aos 8:00 e o de 12:00 não sai; o mapa usa o tema
## (árvores mais densas que no mapa de sempre, peças da mata no mato, chão de mata no shader, neblina e esporos no ar);
## a Colmeia espera o chefe de marco, começa na hora, o rei (elite em nó) chama enxames na horda em lote e ferrões em lote,
## derrubado solta o baú pequeno, e vivo no fim do tempo vai embora sem nada; no fim do tempo vem o Beedrill-rei (final do
## local, placar e quadro de chefe com o nome dele, enxame) e vencê-lo vence a run; o fim de run entrega a MT e as moedas
## da primeira vitória, mostra no resumo e grava no save.

const SITE := "viridian_forest"
const Deco := preload("res://scripts/scenery_deco.gd")

var _scene: Node
var _run: Node
var _hive: Node
var _horde: Node2D
var _step := 0
var _wait := 0
var _fail := ""
var _chests0 := 0
var _king: Node2D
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
			_blocked_start()
			_step = 2
			_wait = 0
		2:
			if _wait < 20:
				return false
			_check(int(_hive.get("started_n")) == 0 and float(_hive.call("next_at")) > 210.0, "Colmeia não devia começar a 30 s do chefe de marco (next %.1f)" % float(_hive.call("next_at")))
			_run.set("time", 149.9)
			_run.set("_mark_cursor", 149.9)
			_hive.set("_next", 150.0)
			_step = 3
			_wait = 0
		3:
			if _wait < 20:
				return false
			_run.set("state", "loading")
			_check(int(_hive.get("started_n")) == 1 and bool(_hive.call("active")), "a Colmeia devia começar aos 150 s")
			_king = _hive.get("king")
			if _king == null:
				return _finish()
			_check(_king.is_in_group("elite") and _king.is_in_group("hive_king") and str(_king.get("mon_name")) == "Beedrill-rei"
				and is_equal_approx(float(_king.get_node("Sprite").get("art_mul")), 1.55), "rei da Colmeia: grupos, nome e tamanho")
			_step = 4
			_wait = 0
		4:
			if _wait < 300:
				return false
			var brain := _king.get_node("Hive")
			_check(int(brain.get("swarmed")) > 0 and int(brain.get("stung")) > 0, "rei sem enxame/ferrões: %s %s" % [brain.get("swarmed"), brain.get("stung")])
			var bees := 0
			var sp: PackedInt32Array = _horde.get("species")
			var swarm_sid: int = (_horde.get("run_cast") as RunCast).swarm_sid
			for i in int(_horde.get("count")):
				if sp[i] == swarm_sid:
					bees += 1
			_check(bees > 0, "nenhuma abelha do enxame na horda em lote")
			_check(int((_horde.get("shots") as Node).get("count")) > 0 or int(brain.get("stung")) > 0, "ferrões em lote")
			_chests0 = get_nodes_in_group("chest").size()
			_king.call("hurt", 1.0e9, "check")
			_step = 5
			_wait = 0
		5:
			if _wait < 4:
				return false
			_check(int(_hive.get("killed_n")) == 1 and not bool(_hive.call("active")), "rei derrubado: %d" % int(_hive.get("killed_n")))
			_check(get_nodes_in_group("chest").size() == _chests0 + 1, "baú pequeno da Colmeia: %d -> %d" % [_chests0, get_nodes_in_group("chest").size()])
			_king = _hive.call("begin", 400.0)
			_check(_king != null, "segunda Colmeia")
			if _king != null:
				_king.get_node("Hive").set("_left", 0.05)
			_chests0 = get_nodes_in_group("chest").size()
			_step = 6
			_wait = 0
		6:
			if _wait < 10:
				return false
			_check(int(_hive.get("fled_n")) == 1 and int(_hive.get("killed_n")) == 1 and get_nodes_in_group("chest").size() == _chests0, "rei que foi embora não dá baú")
			_calm()
			_run.set("time", 719.9)
			_run.set("_mark_cursor", 719.9)
			_run.set("state", "playing")
			_step = 7
			_wait = 0
		7:
			if _wait < 20:
				return false
			_finale_checks()
			if _finale == null:
				return _finish()
			_step = 8
			_wait = 0
		8:
			if _wait < 240:
				return false
			var brain := _finale.get_node("Hive")
			_check(int(brain.get("swarmed")) > 0, "final sem enxame")
			_finale.call("hurt", 1.0e12, "check")
			_step = 9
			_wait = 0
		9:
			if _wait < 3:
				return false
			_check(bool(_run.get("won")) and str(_run.get("state")) == "over", "vencer o Beedrill-rei devia vencer o local")
			_run.call("_show_end")
			_end_checks()
			return _finish()
	return false


func _setup() -> void:
	_run = _scene.get_node("RunDirector")
	_horde = _scene.get_node("Horda") as Node2D
	_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), SiteTheme.current()))
	_run.set("state", "loading")
	var phase := _scene.get_node_or_null("FaseFacil")
	if phase != null:
		phase.queue_free()
	# Só a Colmeia e o final: sem elites e sem fenda no calendário (os tempos da run são postos à mão).
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.get_node("Charmander").set("dev_god", true)
	_hive = _run.get_node_or_null("Hive")
	_check(_hive != null, "RunDirector sem a Colmeia")
	_check(is_equal_approx(float(_run.get("run_s")), 600.0), "duração do local: %s" % _run.get("run_s"))
	_check(is_equal_approx(float(_run.call("next_boss_at", 200.0)), 240.0) and is_equal_approx(float(_run.call("next_boss_at", 600.0)), 600.0),
		"próximo chefe: %s %s" % [_run.call("next_boss_at", 200.0), _run.call("next_boss_at", 600.0)])
	_check(is_equal_approx(float(_run.call("next_boss_at", 400.0)), 480.0), "chefe dos 9:00 sai aos 8:00: %s" % _run.call("next_boss_at", 400.0))
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "/10:00", "placar: %s" % str(clock.get("_limit_text")))


func _map_and_air() -> void:
	var map := _scene.get_node("ClearingMap")
	var mat := (map.get_node("TerrainLayer") as Polygon2D).material as ShaderMaterial
	_check(int(mat.get_shader_parameter("ground_style")) == 1, "chão de mata no shader")
	var atmo := _scene.find_child("Atmosphere", true, false)
	_check(atmo != null and atmo.get_node_or_null("ForestFog") != null and atmo.get_node_or_null("Spores") != null, "neblina e esporos no ar")
	# Mato da mata: as peças novas aparecem numa área grande.
	var deco := map.get_node("Deco")
	var spots: Array[Vector3] = []
	for ty in range(20, 120):
		for tx in range(20, 120):
			deco.call("tile", tx, ty, spots)
	var found := {}
	for s in spots:
		found[int(s.z)] = true
	for cell: int in [Deco.LOG, Deco.BUSH, Deco.GLOW, Deco.WEB]:
		_check(found.has(cell), "peça da mata %d não apareceu" % cell)
	var forest_spots := spots.size()
	# Árvores: mais densas que no mapa de sempre (o mesmo retângulo, regras do tema contra as do web).
	var forest_trees := _trees()
	WorldGen.configure(SiteTheme.of(""))
	var plain_trees := _trees()
	deco.call("use_theme", SiteTheme.of(""))
	var plain_spots: Array[Vector3] = []
	for ty in range(20, 120):
		for tx in range(20, 120):
			deco.call("tile", tx, ty, plain_spots)
	WorldGen.configure(SiteTheme.current())
	deco.call("use_theme", SiteTheme.current())
	_check(forest_trees > plain_trees * 13 / 10, "árvores da mata %d contra %d no mapa de sempre" % [forest_trees, plain_trees])
	_check(forest_spots > plain_spots.size(), "mato da mata %d contra %d" % [forest_spots, plain_spots.size()])


func _trees() -> int:
	var n := 0
	for ty in range(-150, 150):
		for tx in range(-150, 150):
			if WorldGen.is_tree(tx, ty):
				n += 1
	return n


## A Colmeia não começa quando o chefe de marco está a menos de `clear_of_mark` s.
func _blocked_start() -> void:
	_run.set("time", 209.95)
	_run.set("_mark_cursor", 209.95)
	_hive.set("_next", 210.0)
	_run.set("state", "playing")


func _finale_checks() -> void:
	_check(str(_run.get("state")) == "playing", "o final próprio não pausa a run: %s" % _run.get("state"))
	var finale := get_first_node_in_group("finale") as Node2D
	_check(finale != null and str(finale.get("mon_name")) == "Beedrill-rei" and finale.get_node_or_null("Hive") != null
		and finale.is_in_group("boss"), "Beedrill-rei final")
	if finale == null:
		return
	_finale = finale
	_check(get_first_node_in_group("finale") == finale and get_nodes_in_group("finale").size() == 1, "um final só (sem Mewtwo)")
	_check(not bool(_hive.call("active")), "a Colmeia não fica junto com o final")
	_check(_mark_spawned(720) == false, "o marco de 12:00 não devia sair na Floresta")
	var hud: Node = _scene.get_node("HUD")
	var clock: Control = hud.call("piece", "Clock")
	hud.set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "BEEDRILL-REI", "placar no final: %s" % str(clock.get("_limit_text")))
	var bosses: Control = hud.call("piece", "Bosses")
	if bosses != null:
		bosses.call("tick", 0.3)
		_check((bosses.call("shown") as PackedStringArray).has("BEEDRILL-REI"), "quadro de chefe: %s" % [bosses.call("shown")])


## O espólio dos reis subiu o nível: sem cartas na tela e sem gemas no chão, para o relógio andar até o final.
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


func _mark_spawned(at: int) -> bool:
	return (_run.get("_mark_done") as Dictionary).has(at)


func _end_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(bool(site.get("first", false)) and str(site.get("tm", "")) == "bug-buzz" and int(site.get("coins", 0)) == 600, "pagamento do local: %s" % [site])
	var end_ui: Node = _scene.get_node("RunEnd")
	var text := str(end_ui.call("reward_text"))
	_check(text.contains("Local vencido: Floresta de Viridian") and text.contains("MT %s na Mochila" % Regions.tm_name("bug-buzz"))
		and text.contains("+600 moedas do local"), "resumo: %s" % text)
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(KecleonShop.tm_count(data, "bug-buzz") == 1 and bool(data["regions"]["kanto"]["sites"][SITE].get("gift", false)), "save sem a MT/marca")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_viridian_k2_run: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
