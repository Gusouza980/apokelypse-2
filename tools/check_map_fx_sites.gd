extends SceneTree

## Mecânicas extras do chão por local (plano docs/plans/2026-12-11-mapas-interativos.md), uma clareira por local no mesmo
## processo. Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_map_fx_sites.gd
## Para cada local: acha o trecho na grade do MapFx, põe o jogador nele com uma espécie que sente e outra imune e confere
## a velocidade (ground_k), a vida (dano ou cura) e a correnteza; e, quando o efeito vale para a horda, um selvagem que
## sente parado no trecho ganha o estado (lentidão, Confusão, Ancorado ou perde vida) e um imune não.

## [local, tipo do chão, [[dex, ground_k esperado (-1 = não confere), vida: -1 cai / 0 igual / 1 sobe, empurra]],
##  campo da horda ("" = sem teste), tipos imunes da horda]
const CASES: Array = [
	["viridian_forest", "web", [[4, 0.5, 0, false], [10, 1.0, 0, false]], "slow", ["bug"]],
	["pewter_gym", "boulder", [[4, 0.7, 0, false], [74, 1.0, 0, false]], "slow", ["rock", "ground", "steel", "flying"]],
	["cerulean_gym", "pool", [[4, 0.6, 0, false], [7, 1.25, 0, false], [16, 1.0, 0, false]], "", []],
	["cerulean_gym", "puddle", [[4, 0.6, 0, false], [7, 1.0, 0, false]], "slow", ["water", "flying"]],
	["vermilion_gym", "spark", [[4, 1.0, -1, false], [25, 1.0, 0, false]], "hp", ["electric", "ground"]],
	["celadon_gym", "azalea", [[4, 1.0, 1, false]], "", []],
	["saffron_gym", "mirror", [[4, 0.6, 0, false], [7, 1.0, 0, false]], "conf", ["psychic", "dark"]],
	["cinnabar_gym", "lava", [[7, 1.0, -1, false], [4, 1.0, 0, false]], "hp", ["fire"]],
	["viridian_gym", "spoil", [[4, 0.65, 0, false], [50, 1.0, 0, false]], "rooted", ["ground", "flying"]],
	["pokemon_tower", "mist", [[4, 0.6, 0, false], [92, 1.0, 0, false]], "", []],
	["cerulean_cave", "river", [[4, 0.6, 0, true], [7, 1.0, 0, true]], "", []],
	["rocket_hideout", "grate", [[4, 1.0, 0, false]], "", []],
	["mt_moon", "water", [[4, 0.6, 0, false], [16, 1.0, 0, false]], "", []],
]
const STAY := 40 ## tiques em cada espécie

var H: GDScript
var _scene: Node
var _run: Node
var _horde
var _player: Node2D
var _case := 0
var _step := 0
var _wait := 0
var _who := 0
var _fail := 0
var _spot := Vector2.INF
var _hp0 := 0.0
var _foe := -1
var _foe_imm := -1
var _foe_hp := 0.0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL [%s/%s]: %s" % [CASES[_case][0], CASES[_case][1], msg])


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			if _case == 0:
				root.get_node("SaveGame").call("use_memory_defaults")
			var site: String = CASES[_case][0]
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", site)
			cfg.set("mode", "normal")
			cfg.set("threat", 1.0)
			cfg.set("dex", 4)
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			H = load("res://scripts/horde_system.gd")
			_run = _scene.get_node("RunDirector")
			_run.process_mode = Node.PROCESS_MODE_DISABLED
			_horde = _scene.get_node("Horda")
			_horde.call("clear")
			_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", 1.0, SiteTheme.current()))
			_player = _scene.get_node("Charmander") as Node2D
			var code := MapFx.code_of(CASES[_case][1])
			_check(MapFx.site == CASES[_case][0] and code > 0, "o local usa o tipo de chão")
			_spot = _find(code)
			_check(_spot != Vector2.INF, "achou o trecho na janela")
			if _spot == Vector2.INF:
				_step = 9
				return false
			_who = 0
			_start_who()
			_step = 2
			_wait = 0
		2:
			if _wait < STAY:
				return false
			var spec: Array = CASES[_case][2][_who]
			var k := float(_player.get("ground_k"))
			if float(spec[1]) >= 0.0:
				_check(is_equal_approx(k, float(spec[1])), "dex %d: ground_k %.2f, esperado %.2f" % [spec[0], k, float(spec[1])])
			var hp := float(_player.get("hp"))
			match int(spec[2]):
				-1:
					_check(hp < _hp0 - 0.5, "dex %d: a vida devia cair (%.1f → %.1f)" % [spec[0], _hp0, hp])
				0:
					_check(absf(hp - _hp0) < 0.01, "dex %d: a vida não devia mudar (%.1f → %.1f)" % [spec[0], _hp0, hp])
				1:
					_check(hp > _hp0 + 0.5, "dex %d: a vida devia subir (%.1f → %.1f)" % [spec[0], _hp0, hp])
			var moved := _player.global_position.x - _spot.x
			if bool(spec[3]):
				_check(moved > 8.0, "dex %d: a correnteza devia levar para leste (%.1f px)" % [spec[0], moved])
			_who += 1
			if _who < (CASES[_case][2] as Array).size():
				_start_who()
				_wait = 0
				return false
			_player.global_position = _spot + Vector2(0, -900)
			_player.set("species", 4)
			_spawn_foes()
			_step = 3
			_wait = 0
		3:
			if _wait < 3 * MapFx.foe_check:
				return false
			var field: String = CASES[_case][3]
			if field != "":
				# Decisão do dono: o chão do mapa não afeta selvagens (só as armadilhas); nenhum pode ganhar o estado.
				_check(_foe >= 0, "elenco com selvagem sem imunidade de tipo")
				if _foe >= 0:
					_check(_state(_foe) == 0.0, "o chão não pode dar %s a selvagem" % field)
				if _foe_imm >= 0:
					_check(_state(_foe_imm) == 0.0, "selvagem imune não devia ter %s" % field)
			_step = 9
			_wait = 0
		9:
			_scene.queue_free()
			_step = 10
			_wait = 0
		10:
			if _wait < 3:
				return false
			_case += 1
			if _case >= CASES.size():
				if _fail == 0:
					print("check_map_fx_sites: OK")
				quit(1 if _fail > 0 else 0)
				return true
			_step = 0
	return false


func _start_who() -> void:
	var spec: Array = CASES[_case][2][_who]
	_player.set("species", int(spec[0]))
	_player.set("map_psn_t", 0.0)
	_player.set("ground_k", 1.0)
	_player.set("ground_t", 0.0)
	_player.set("dev_god", false)
	_player.set("hovers", false)
	_player.set("hp", float(_player.get("max_hp")) * 0.5)
	_hp0 = float(_player.get("hp"))
	_player.global_position = _spot


## Valor do estado do campo do caso no selvagem `h` (vida perdida para "hp").
func _state(h: int) -> float:
	var i: int = _horde.index_of(h)
	if i < 0:
		return 0.0
	match str(CASES[_case][3]):
		"slow":
			return float(_horde.slow[i])
		"conf":
			return float(_horde.conf[i])
		"rooted":
			return float(_horde.rooted[i])
		"hp":
			return float(_horde.max_hp[i]) - float(_horde.hp[i])
	return 0.0


func _spawn_foes() -> void:
	_foe = -1
	_foe_imm = -1
	if str(CASES[_case][3]) == "":
		return
	var imm := MapFx.type_mask(CASES[_case][4])
	var bad := -1
	var ok := -1
	for sid in int(_horde.species_count()):
		if (int(_horde.species_flags[sid]) & H.FLAG_AIRBORNE) != 0:
			continue
		var tm: int = _horde.species_tmask[sid]
		if bad < 0 and (tm & imm) == 0:
			bad = sid
		if ok < 0 and (tm & imm) != 0:
			ok = sid
	if bad >= 0:
		_foe = _horde.spawn(bad, _spot)
		_horde.stun_for(_horde.index_of(_foe), 30.0)
	if ok >= 0:
		_foe_imm = _horde.spawn(ok, _spot)
		_horde.stun_for(_horde.index_of(_foe_imm), 30.0)


## Ponto do trecho: líquido com os vizinhos até 2 tiles também líquidos (a correnteza não tira o jogador dele); peça, o
## centro de célula marcada mais perto do início.
func _find(code: int) -> Vector2:
	if code != MapFx.liquid_code:
		return MapFx.find_code(code, Vector2.ZERO)
	var best := Vector2.INF
	for ty in range(-30, 30):
		for tx in range(-50, 50):
			var all := true
			for b in range(-2, 3):
				for a in range(-2, 3):
					if WorldGen.terrain(tx + a, ty + b) != WorldGen.LIQUID:
						all = false
			var c := Vector2(tx * 32 + 16, ty * 32 + 16)
			if all and MapFx.code_at(c) == code and c.length() < best.length():
				best = c
	return best
