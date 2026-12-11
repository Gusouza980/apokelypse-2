extends SceneTree

## Poças de lodo e pântano de Fuchsia (plano docs/plans/2026-12-11-mapas-interativos.md).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_map_fx_fuchsia.gd
## Confere, na clareira do Ginásio de Fuchsia: a grade do chão marca as poças de lodo (OOZE) e o pântano; o jogador que não é
## de Veneno fica Envenenado na poça (o estado dura depois de sair e fere a cada tique), o de Veneno e o de Aço não; o
## pântano envenena e deixa lento (×0,45); selvagens parados na poça NÃO ganham veneno (decisão do dono: o chão não afeta
## os selvagens, só as armadilhas).

const SITE := "fuchsia_gym"

var _scene: Node
var _run: Node
var _horde ## HordeSystem (sem tipo: o script usa autoloads)
var H: GDScript ## horde_system.gd (carregado em tempo de execução: usa autoloads)
var _player: Node2D
var _mech: Node
var _step := 0
var _wait := 0
var _fail := 0
var _ooze := Vector2.INF
var _swamp := Vector2.INF
var _hp0 := 0.0
var _foe_bad := -1
var _foe_ok := -1


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", 1.0)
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
			_run = _scene.get_node("RunDirector")
			_run.process_mode = Node.PROCESS_MODE_DISABLED # sem nascer horda, elite, fenda nem subir de nível
			_horde = _scene.get_node("Horda")
			H = load("res://scripts/horde_system.gd")
			_horde.call("clear")
			_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", 1.0, SiteTheme.current()))
			_player = _scene.get_node("Charmander") as Node2D
			_mech = _scene.get_node("ClearingMap").get_node_or_null("MapMechanics")
			_check(_mech != null, "o mapa de Fuchsia devia ter o MapMechanics")
			_check(MapFx.active and not MapFx.foe_any and MapFx.site == SITE, "MapFx configurado para Fuchsia (selvagens não sentem o chão)")
			var ooze := MapFx.code_of("ooze")
			var swamp := MapFx.code_of("toxic_swamp")
			_check(ooze > 0 and MapFx.cell_code[preload("res://scripts/scenery_deco.gd").OOZE] == ooze, "célula OOZE ligada ao lodo")
			_check(swamp == MapFx.liquid_code, "o líquido de Fuchsia é o pântano tóxico")
			_ooze = MapFx.find_code(ooze, Vector2.ZERO)
			_swamp = MapFx.find_code(swamp, Vector2(400, 0))
			_check(_ooze != Vector2.INF and _swamp != Vector2.INF, "achou poça e pântano na janela (%s, %s)" % [_ooze, _swamp])
			if _ooze == Vector2.INF or _swamp == Vector2.INF:
				return _finish()
			_check(MapFx.code_at(_ooze) == ooze, "code_at na poça")
			_check(MapFx.code_at(_ooze + Vector2(0, 64)) != ooze, "dois tiles abaixo da poça já é chão comum")
			_player.global_position = _ooze
			_player.set("dev_god", false)
			_hp0 = float(_player.get("hp"))
			_step = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			_check(float(_player.get("map_psn_t")) > 0.0, "Charmander (Fogo) na poça devia ficar Envenenado")
			_check(int(_mech.get("player_code")) == MapFx.code_of("ooze"), "código do chão sob o jogador")
			# Sai da poça: o veneno dura e fere.
			_player.global_position = _ooze + Vector2(0, -160)
			_step = 3
			_wait = 0
		3:
			if _wait < 70:
				return false
			_check(float(_player.get("map_psn_t")) > 0.0, "o veneno devia durar depois de sair da poça")
			_check(float(_player.get("hp")) < _hp0, "o veneno devia ferir (vida %.1f → %.1f)" % [_hp0, float(_player.get("hp"))])
			_player.set("map_psn_t", 0.0)
			_player.set("species", 23) # Ekans, Veneno
			_player.global_position = _ooze
			_step = 4
			_wait = 0
		4:
			if _wait < 10:
				return false
			_check(float(_player.get("map_psn_t")) == 0.0, "Ekans (Veneno) não devia ser envenenado pela poça")
			_player.set("species", 81) # Magnemite, Elétrico/Aço
			_step = 5
			_wait = 0
		5:
			if _wait < 10:
				return false
			_check(float(_player.get("map_psn_t")) == 0.0, "Magnemite (Aço) não devia ser envenenado pela poça")
			# Pântano: envenena e deixa lento quem não é de Água nem Voador.
			_player.set("species", 4)
			_player.global_position = _swamp
			_step = 6
			_wait = 0
		6:
			if _wait < 3:
				return false
			_check(float(_player.get("map_psn_t")) > 0.0, "o pântano devia envenenar o Charmander")
			_check(is_equal_approx(float(_player.get("ground_k")), 0.45), "o pântano devia deixar lento ×0,45 (deu %s)" % _player.get("ground_k"))
			_player.global_position = _ooze + Vector2(0, -400)
			_player.set("map_psn_t", 0.0)
			_spawn_foes()
			_step = 7
			_wait = 0
		7:
			if _wait < 3 * MapFx.foe_check:
				return false
			if _foe_bad >= 0:
				var i: int = _horde.index_of(_foe_bad)
				_check(i >= 0 and _horde.poison[i] == 0, "selvagem na poça não pode ganhar veneno (só as armadilhas afetam os selvagens)")
			if _foe_ok >= 0:
				var j: int = _horde.index_of(_foe_ok)
				_check(j >= 0 and _horde.poison[j] == 0, "selvagem de Veneno na poça não devia ter veneno")
			_check(int(_mech.get("foe_poisoned")) == 0, "nenhum selvagem envenenado pelo chão")
			return _finish()
	return false


## Um selvagem de cada (sem Veneno/Aço e com Veneno), parados (atordoados) em cima da poça.
func _spawn_foes() -> void:
	var psn := MapFx.type_mask(["poison"])
	var steel := MapFx.type_mask(["steel"])
	var bad := -1
	var ok := -1
	for sid in _horde.species_count():
		if (_horde.species_flags[sid] & H.FLAG_AIRBORNE) != 0:
			continue
		var tm: int = _horde.species_tmask[sid]
		if bad < 0 and (tm & (psn | steel)) == 0:
			bad = sid
		if ok < 0 and (tm & psn) != 0:
			ok = sid
	_check(bad >= 0 and ok >= 0, "elenco com espécie de Veneno e sem Veneno (achou %d, %d)" % [bad, ok])
	if bad >= 0:
		_foe_bad = _horde.spawn(bad, _ooze)
		_horde.stun_for(_horde.index_of(_foe_bad), 30.0)
	if ok >= 0:
		_foe_ok = _horde.spawn(ok, _ooze)
		_horde.stun_for(_horde.index_of(_foe_ok), 30.0)


func _finish() -> bool:
	if _fail == 0:
		print("check_map_fx_fuchsia: OK")
	quit(1 if _fail > 0 else 0)
	return true
