extends SceneTree

## Musgo roxo e pântano de Fuchsia (plano docs/plans/2026-12-11-mapas-interativos.md, "Musgo roxo de Fuchsia").
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_map_fx_fuchsia.gd
## Confere, na clareira do Ginásio de Fuchsia: a grade do chão marca o musgo (MOSS) e o pântano; o musgo deixa lento
## (ground_k = slow.k de `moss`, ×0,7) quem não é Planta e NÃO envenena; o Planta (Bulbasaur) passa sem lentidão; o pântano
## envenena e deixa lento (×0,45; o veneno dura depois de sair e fere); o de Veneno e o de Aço não são envenenados pelo
## pântano; selvagens parados no musgo e no pântano NÃO ficam lentos nem ganham veneno (decisão do dono: o chão não afeta os
## selvagens, só as armadilhas).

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
var _moss := Vector2.INF
var _moss_k := 0.0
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
			var moss := MapFx.code_of("moss")
			var swamp := MapFx.code_of("toxic_swamp")
			_check(MapFx.code_of("ooze") < 0, "Fuchsia não tem mais poça de lodo")
			const D := preload("res://scripts/scenery_deco.gd")
			_check(moss > 0 and MapFx.cell_code[D.MOSS] == moss and MapFx.cell_code[D.MOSS_B] == moss, "células MOSS e MOSS_B ligadas ao musgo")
			_check(swamp == MapFx.liquid_code, "o líquido de Fuchsia é o pântano tóxico")
			var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapFx.PATH))
			var mk: Dictionary = raw["kinds"]["moss"]
			_moss_k = float(mk["slow"]["k"])
			_check(not mk.has("poison") and not mk.has("burn"), "o musgo não tem veneno nem queimadura nos dados")
			_check(_moss_k > 0.0 and _moss_k < 1.0 and is_equal_approx(MapFx.slow_k[moss], _moss_k), "lentidão do musgo nos dados (%s)" % _moss_k)
			_check(MapFx.psn_pct[moss] == 0.0 and MapFx.psn_flat[moss] == 0.0 and MapFx.psn_secs[moss] == 0.0, "o musgo não envenena")
			_check(MapFx.look[moss] == MapFx.LOOK_SPORE, "o musgo solta esporos no pé")
			_check(MapFx.text.contains("musgo"), "texto do local fala do musgo: %s" % MapFx.text)
			_moss = MapFx.find_code(moss, Vector2.ZERO)
			_swamp = MapFx.find_code(swamp, Vector2(400, 0))
			_check(_moss != Vector2.INF and _swamp != Vector2.INF, "achou musgo e pântano na janela (%s, %s)" % [_moss, _swamp])
			if _moss == Vector2.INF or _swamp == Vector2.INF:
				return _finish()
			_check(MapFx.code_at(_moss) == moss, "code_at no musgo")
			_player.global_position = _moss
			_player.set("dev_god", false)
			_step = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			_check(int(_mech.get("player_code")) == MapFx.code_of("moss"), "código do chão sob o jogador")
			_check(is_equal_approx(float(_player.get("ground_k")), _moss_k), "Charmander no musgo devia ficar lento ×%s (deu %s)" % [_moss_k, _player.get("ground_k")])
			_check(bool(_mech.get("player_hit")), "o musgo devia contar como efeito no jogador (ícone de lento)")
			_check(float(_player.get("map_psn_t")) == 0.0, "o musgo não pode envenenar")
			_player.set("species", 1) # Bulbasaur, Planta/Veneno: imune ao musgo
			_step = 3
			_wait = 0
		3:
			if _wait < 20:
				return false
			_check(is_equal_approx(float(_player.get("ground_k")), 1.0), "Bulbasaur (Planta) não devia ficar lento no musgo (deu %s)" % _player.get("ground_k"))
			_check(float(_player.get("map_psn_t")) == 0.0, "o musgo não envenena o Bulbasaur")
			# Pântano: envenena e deixa lento quem não é de Água nem Voador.
			_player.set("species", 4)
			_player.global_position = _swamp
			_hp0 = float(_player.get("hp"))
			_step = 4
			_wait = 0
		4:
			if _wait < 3:
				return false
			_check(float(_player.get("map_psn_t")) > 0.0, "o pântano devia envenenar o Charmander")
			_check(is_equal_approx(float(_player.get("ground_k")), 0.45), "o pântano devia deixar lento ×0,45 (deu %s)" % _player.get("ground_k"))
			# Sai do pântano: o veneno dura e fere.
			_player.global_position = _moss + Vector2(0, -400)
			_step = 5
			_wait = 0
		5:
			if _wait < 70:
				return false
			_check(float(_player.get("map_psn_t")) > 0.0, "o veneno devia durar depois de sair do pântano")
			_check(float(_player.get("hp")) < _hp0, "o veneno devia ferir (vida %.1f → %.1f)" % [_hp0, float(_player.get("hp"))])
			_player.set("map_psn_t", 0.0)
			_player.set("species", 23) # Ekans, Veneno
			_player.global_position = _swamp
			_step = 6
			_wait = 0
		6:
			if _wait < 10:
				return false
			_check(float(_player.get("map_psn_t")) == 0.0, "Ekans (Veneno) não devia ser envenenado pelo pântano")
			_player.set("species", 81) # Magnemite, Elétrico/Aço
			_step = 7
			_wait = 0
		7:
			if _wait < 10:
				return false
			_check(float(_player.get("map_psn_t")) == 0.0, "Magnemite (Aço) não devia ser envenenado pelo pântano")
			_player.set("species", 4)
			_player.global_position = _moss + Vector2(0, -400)
			_player.set("map_psn_t", 0.0)
			_spawn_foes()
			_step = 8
			_wait = 0
		8:
			if _wait < 3 * MapFx.foe_check:
				return false
			if _foe_bad >= 0:
				var i: int = _horde.index_of(_foe_bad)
				_check(i >= 0 and _horde.poison[i] == 0 and _horde.slow[i] == 0.0, "selvagem no musgo não pode ficar lento nem ganhar veneno (só as armadilhas afetam os selvagens)")
			if _foe_ok >= 0:
				var j: int = _horde.index_of(_foe_ok)
				_check(j >= 0 and _horde.poison[j] == 0 and _horde.slow[j] == 0.0, "selvagem de Veneno no musgo: nada")
			_check(int(_mech.get("foe_poisoned")) == 0, "nenhum selvagem envenenado pelo chão")
			_check(int(_mech.get("foe_slowed")) == 0, "nenhum selvagem atrasado pelo musgo")
			var w: GDScript = load("res://scripts/wild_enemy.gd")
			_check(float(w.get("liquid_slow")) == 1.0, "o pântano não atrasa os selvagens (liquid_slow %s)" % w.get("liquid_slow"))
			return _finish()
	return false


## Dois selvagens parados (atordoados) no musgo: um sem Veneno/Aço e um de Veneno.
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
		_foe_bad = _horde.spawn(bad, _moss)
		_horde.stun_for(_horde.index_of(_foe_bad), 30.0)
	if ok >= 0:
		_foe_ok = _horde.spawn(ok, _moss)
		_horde.stun_for(_horde.index_of(_foe_ok), 30.0)


func _finish() -> bool:
	if _fail == 0:
		print("check_map_fx_fuchsia: OK")
	quit(1 if _fail > 0 else 0)
	return true
