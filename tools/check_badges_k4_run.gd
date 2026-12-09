extends SceneTree

## Insígnias, K4 (plano docs/plans/2026-12-09-kanto.md), parte da run: os bônus de conjunto aplicados no começo da run.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_badges_k4_run.gd
## Quatro runs seguidas no mesmo processo (as insígnias vêm de Regions.grant_badges_for_test, sem vencer ginásio):
## 1. 4 insígnias: a queda vira Segundo Fôlego (50% da vida, run segue, aviso na faixa, nó da onda), a onda atordoa e
##    empurra para fora quem estava perto (e não quem estava longe), a pausa (Status) mostra "usado nesta run"; passada a
##    carência, a segunda queda acaba a run (uma vez por run). Sem vaga extra.
## 2. 3 insígnias, no Ginásio de Celadon: sem Segundo Fôlego (a queda acaba a run), sem vaga extra, Status só com o bônus de
##    tipo; vitória no local dá a 4ª insígnia e o fim de run mostra "Segundo Fôlego desbloqueado".
## 3. 7 insígnias: sem vaga extra (o Segundo Fôlego segue pronto).
## 4. 8 insígnias: +1 vaga de ataque (no MoveBag também), dentro do teto `slots.dmg_cap`; Status lista os dois bônus.

const SCENARIOS: Array[int] = [4, 3, 7, 8]
const NEAR := 60.0
const FAR := 420.0

var _scene: Node
var _run: Node
var _player: Node2D
var _horde: Node2D
var _step := 0
var _wait := 0
var _fail := ""
var _scenario := 0
var _base_dmg := 0
var _near: Array[int] = []
var _far: Array[int] = []
var _far_d0: Array[float] = []


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _badges() -> int:
	return SCENARIOS[_scenario]


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			if _wait < 2:
				return false
			var save: Node = root.get_node("SaveGame")
			save.call("use_memory_defaults")
			Regions.grant_badges_for_test(save.call("data"), "kanto", _badges())
			_check(Regions.badge_count(save.call("data"), "kanto") == _badges(), "contagem no save: %d" % Regions.badge_count(save.call("data"), "kanto"))
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("dex", 4)
			cfg.set("mode", "normal")
			var site := "celadon_gym" if _badges() == 3 else ""
			cfg.set("site", site)
			cfg.set("threat", Regions.threat_of(site))
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			_setup()
			if _fail != "":
				return _finish()
			_step = 2 if _badges() == 4 else 10
			_wait = 0
		2:
			# Cenário 1: inimigos perto e longe (entram na grade no tique seguinte) e, dois tiques depois, a queda.
			if _wait == 1:
				_place_foes()
			if _wait < 4:
				return false
			_fall()
			_check(not bool(_player.get("down")) and str(_run.get("state")) == "playing", "Segundo Fôlego devia manter a run: %s" % _run.get("state"))
			_check(is_equal_approx(float(_player.get("hp")), float(_player.get("max_hp")) * 0.5), "vida ao levantar: %s de %s" % [_player.get("hp"), _player.get("max_hp")])
			_check(Regions.second_wind_used, "Segundo Fôlego não marcado como gasto")
			var hud: Node = _scene.get_node("HUD")
			_check(str(hud.get("banner_text")).begins_with("Segundo Fôlego!"), "aviso: %s" % str(hud.get("banner_text")))
			var wave := _run.get_node_or_null("SecondWind")
			_check(wave != null, "a onda não começou")
			if wave != null:
				_check(int(wave.get("stunned")) >= _near.size(), "atordoados: %d" % int(wave.get("stunned")))
			_step = 3
			_wait = 0
		3:
			if _wait < 40:
				return false
			_check(_run.get_node_or_null("SecondWind") == null, "o nó da onda devia sumir no fim")
			var p := _player.global_position
			var h: Node = _horde
			for k in _near.size():
				var i := int(h.call("index_of", _near[k]))
				var d := (h.get("pos") as PackedVector2Array)[i].distance_to(p) if i >= 0 else 0.0
				_check(i >= 0 and d > NEAR + 70.0, "inimigo perto não foi afastado: %.1f px" % d)
			for k in _far.size():
				var i := int(h.call("index_of", _far[k]))
				var d := (h.get("pos") as PackedVector2Array)[i].distance_to(p) if i >= 0 else 0.0
				_check(i >= 0 and d <= _far_d0[k] + 1.0, "inimigo longe foi empurrado: %.1f > %.1f" % [d, _far_d0[k]])
			_check(_status_line("Conjuntos").contains("Segundo Fôlego usado"), "Status: %s" % _status_line("Conjuntos"))
			_check(_status_line("Insignias").contains("+8% em ") and _status_line("Insignias").contains("Pedra"), "Status sem o bônus de tipo: %s" % _status_line("Insignias"))
			_step = 4
			_wait = 0
		4:
			# Depois da carência, a segunda queda acaba a run.
			if _wait < 130:
				return false
			_fall()
			_check(str(_run.get("state")) == "over" and not bool(_run.get("won")), "a 2ª queda devia acabar a run: %s" % _run.get("state"))
			_check(_run.get_node_or_null("SecondWind") == null, "Segundo Fôlego usado duas vezes")
			return _next()
		10:
			_others()
			return _next()
	return false


func _setup() -> void:
	_run = _scene.get_node("RunDirector")
	_horde = _scene.get_node("Horda") as Node2D
	_player = _scene.get_node("Charmander") as Node2D
	for other in ["Elite", "Rift", "Weather"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_horde.call("clear")
	_horde.set("process_mode", Node.PROCESS_MODE_INHERIT)
	_run.set("state", "playing")
	var sl: Dictionary = root.get_node("Balance").get("slots")
	var perks: Object = _player.get("perks")
	var bonus: Object = _player.get("bonus")
	_base_dmg = mini(int(sl["dmg_cap"]), int(sl["dmg_base"]) + (int(perks.get("slots_dmg")) if perks else 0) + int(bonus.get("slot_dmg")) + Traits.slot_dmg)
	var want := mini(int(sl["dmg_cap"]), _base_dmg + (1 if _badges() >= 8 else 0))
	_check(int(_player.get("max_dmg")) == want, "%d insígnias: vagas de ataque %d (esperado %d)" % [_badges(), int(_player.get("max_dmg")), want])
	_check(int((_player.get("bag") as Object).get("max_dmg")) == want, "vagas no MoveBag: %d" % int((_player.get("bag") as Object).get("max_dmg")))
	_check((Regions.second_wind != null) == (_badges() >= 4), "Segundo Fôlego com %d insígnias: %s" % [_badges(), Regions.second_wind != null])
	_check(Regions.slot_dmg == (1 if _badges() >= 8 else 0), "Campeão com %d insígnias: %d" % [_badges(), Regions.slot_dmg])
	_check(not Regions.second_wind_used, "Segundo Fôlego começou gasto")


func _place_foes() -> void:
	var p := _player.global_position
	var sid := 0
	for k in 8:
		_near.append(int(_horde.call("spawn", sid, p + Vector2.from_angle(float(k) * TAU / 8.0) * NEAR)))
	for k in 3:
		var at := p + Vector2.from_angle(0.4 + float(k) * 2.1) * FAR
		_far.append(int(_horde.call("spawn", sid, at)))
		_far_d0.append(at.distance_to(p))



func _fall() -> void:
	_player.set("dev_god", false)
	_player.set("_hurt_cd", 0.0)
	_player.set("shield_t", 0.0)
	_player.call("hurt", 1.0e7)


## Cenários 2 a 4.
func _others() -> void:
	var b := _badges()
	if b == 8:
		_check(_status_line("Conjuntos").contains("Campeão +1 vaga"), "Status sem o Campeão: %s" % _status_line("Conjuntos"))
		_check(_status_line("Conjuntos").contains("Segundo Fôlego pronto"), "Status sem o Segundo Fôlego pronto: %s" % _status_line("Conjuntos"))
		# Teto: com vagas de sobra pelas melhorias, o Campeão não passa do dmg_cap.
		var perks: Object = _player.get("perks")
		perks.set("slots_dmg", 10)
		_player.call("_rebuild_slots")
		_check(int(_player.get("max_dmg")) == int((root.get_node("Balance").get("slots") as Dictionary)["dmg_cap"]), "Campeão passou do teto: %d" % int(_player.get("max_dmg")))
		return
	_check(not _status_line("Conjuntos").contains("Campeão"), "Status com o Campeão sem as 8 insígnias")
	if b == 7:
		_check(_status_line("Conjuntos").contains("Segundo Fôlego pronto"), "7 insígnias: Status sem o Segundo Fôlego pronto")
		return
	_check(_status_line("Conjuntos") == "", "3 insígnias: Status com bônus de conjunto")
	_check(_status_line("Insignias").contains("Elétrico"), "Status sem o bônus de tipo: %s" % _status_line("Insignias"))
	_fall()
	_check(str(_run.get("state")) == "over" and _run.get_node_or_null("SecondWind") == null, "com 3 insígnias a queda devia acabar a run")
	# Vitória no Ginásio de Celadon (simulada como no check do K1): a 4ª insígnia libera o Segundo Fôlego.
	paused = false
	_run.set("won", true)
	_run.set("_end_shown", true)
	_run.call("_show_end")
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(Regions.badge_count(data, "kanto") == 4, "a vitória devia dar a 4ª insígnia")
	var site: Dictionary = (_run.get("_payout") as Dictionary).get("site", {})
	_check(site.get("sets_new", []) == ["Segundo Fôlego"], "marco novo no resumo: %s" % [site.get("sets_new")])
	var reward := str(_scene.get_node("RunEnd").call("reward_text"))
	_check(reward.contains("Segundo Fôlego desbloqueado"), "fim de run sem o marco: %s" % reward)


## Texto da linha `node_name` na aba Status da pausa ("" se não existe). Abre e fecha a pausa.
func _status_line(node_name: String) -> String:
	var menu: Node = _run.get_node("PauseMenu")
	var was := str(_run.get("state"))
	_run.call("set_paused", true)
	menu.call("select_tab", "status")
	var page: Node = menu.get("_page")
	var l := page.find_child(node_name, true, false) as Label if page else null
	var text := l.text if l else ""
	_run.call("set_paused", false)
	_check(str(_run.get("state")) == was, "a pausa mudou o estado: %s" % _run.get("state"))
	return text


func _next() -> bool:
	if _fail != "" or _scenario + 1 >= SCENARIOS.size():
		return _finish()
	_scenario += 1
	paused = false
	_scene.queue_free()
	_near.clear()
	_far.clear()
	_far_d0.clear()
	_step = 0
	_wait = 0
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[%d insígnias] %s" % [_badges(), msg]


func _finish() -> bool:
	if _fail == "":
		print("check_badges_k4_run: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
