extends SceneTree

## Água que deixa lento (plano docs/plans/2026-12-11-mapas-interativos.md), na run avulsa (água de sempre).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_map_fx_water.gd
## Confere: a janela do MapFx bate com a do ClearingMap; a grade marca os tiles de líquido; o jogador de Fogo (Charmander)
## fica lento na água (×0,6) e volta ao normal fora dela; o de Água (Squirtle) e o Voador (Pidgey) não; os selvagens do
## elenco da run (máscara de tipos da horda) andam ×0,55 na água se são de Fogo e ×1 se são de Água ou Voadores
## (WildEnemy.free_step com a máscara); os selvagens NÃO sentem a água (decisão do dono: o chão só afeta o jogador; nos
## selvagens, só as armadilhas), então o de Fogo anda como o de Água.

var _scene: Node
var _run: Node
var _horde ## HordeSystem (sem tipo: o script usa autoloads)
var H: GDScript ## horde_system.gd (carregado em tempo de execução: usa autoloads)
var _player: Node2D
var _step := 0
var _wait := 0
var _fail := 0
var _water := Vector2.INF
var _foe_fire := -1
var _foe_swim := -1
var _fire_at := Vector2.ZERO
var _swim_at := Vector2.ZERO


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", "")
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
			var CM := load("res://scripts/clearing_map.gd")
			_check(CM.WIN_CW == MapFx.WIN_CW and CM.WIN_CH == MapFx.WIN_CH and CM.WIN_TW == MapFx.WIN_TW, "janela do MapFx igual à do ClearingMap")
			_run = _scene.get_node("RunDirector")
			_run.process_mode = Node.PROCESS_MODE_DISABLED
			_horde = _scene.get_node("Horda")
			H = load("res://scripts/horde_system.gd")
			_horde.call("clear")
			_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", 1.0, SiteTheme.current()))
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_check(MapFx.active and not MapFx.foe_any and MapFx.liquid_code == MapFx.code_of("water"), "run avulsa: água que só deixa lento")
			_water = _deep_water()
			_check(_water != Vector2.INF, "achou água na janela")
			if _water == Vector2.INF:
				return _finish()
			var tx := int(floor(_water.x / 32.0))
			var ty := int(floor(_water.y / 32.0))
			_check(WorldGen.terrain(tx, ty) == WorldGen.LIQUID, "a grade marca líquido onde o WorldGen tem líquido")
			_player.global_position = _water
			_step = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			_check(is_equal_approx(float(_player.get("ground_k")), 0.6), "Charmander (Fogo) na água: ×0,6 (deu %s)" % _player.get("ground_k"))
			var base := float(_player.get("speed_base")) * float(_player.get("spd_mul"))
			_check(float(_player.call("speed_now")) < base * 0.61, "speed_now cai na água")
			_player.global_position = Vector2.ZERO # claro inicial: chão
			_step = 3
			_wait = 0
		3:
			if _wait < 20:
				return false
			_check(is_equal_approx(float(_player.get("ground_k")), 1.0), "fora da água volta a ×1 (deu %s)" % _player.get("ground_k"))
			_player.set("species", 7) # Squirtle, Água
			_player.global_position = _water
			_step = 4
			_wait = 0
		4:
			if _wait < 10:
				return false
			_check(is_equal_approx(float(_player.get("ground_k")), 1.0), "Squirtle (Água) não fica lento (deu %s)" % _player.get("ground_k"))
			_player.set("species", 16) # Pidgey, Normal/Voador
			_step = 5
			_wait = 0
		5:
			if _wait < 10:
				return false
			_check(is_equal_approx(float(_player.get("ground_k")), 1.0), "Pidgey (Voador) não fica lento (deu %s)" % _player.get("ground_k"))
			_player.global_position = Vector2.ZERO
			_foes()
			_step = 6
			_wait = 0
		6:
			if _wait < 12:
				return false
			if _foe_fire >= 0 and _foe_swim >= 0:
				var a: int = _horde.index_of(_foe_fire)
				var b: int = _horde.index_of(_foe_swim)
				var da: float = _horde.pos[a].distance_to(_fire_at) / float(_horde.speed[a])
				var db: float = _horde.pos[b].distance_to(_swim_at) / float(_horde.speed[b])
				_check(absf(da - db) <= db * 0.2, "na água o selvagem de Fogo anda como o de Água (o chão não afeta selvagens) (%.3f × %.3f)" % [da, db])
			return _finish()
	return false


func _foes() -> void:
	var fire := MapFx.type_mask(["fire"])
	var water := MapFx.type_mask(["water"])
	var flying := MapFx.type_mask(["flying"])
	var sf := -1
	var sw := -1
	var sy := -1
	for sid in _horde.species_count():
		if (_horde.species_flags[sid] & H.FLAG_HOVERS) != 0 or _horde.species_kind[sid] != H.KIND_CHASE:
			continue
		var tm: int = _horde.species_tmask[sid]
		if sf < 0 and (tm & fire) != 0 and (tm & (water | flying)) == 0:
			sf = sid
		if sw < 0 and (tm & water) != 0:
			sw = sid
		if sy < 0 and (tm & flying) != 0:
			sy = sid
	_check(sf >= 0 and sw >= 0 and sy >= 0, "elenco com Fogo, Água e Voador que andam (achou %d, %d, %d)" % [sf, sw, sy])
	var dt := 1.0 / 60.0
	var Wild := load("res://scripts/wild_enemy.gd")
	for pair: Array in [[sf, 1.0, "Fogo"], [sw, 1.0, "Água"], [sy, 1.0, "Voador"]]: # o chão não afeta selvagens (decisão do dono)
		var sid := int(pair[0])
		if sid < 0:
			continue
		var swims: bool = (_horde.species_flags[sid] & H.FLAG_SWIMS) != 0
		var step: Vector2 = Wild.free_step(_water, Vector2.RIGHT, 60.0, false, dt, swims, _horde.species_tmask[sid])
		_check(is_equal_approx(step.length(), 60.0 * dt * float(pair[1])), "selvagem de %s na água: ×%.2f (deu %.3f)" % [pair[2], float(pair[1]), step.length() / (60.0 * dt)])
	# Na horda de verdade: dois selvagens na mesma água, andando para o jogador.
	if sf >= 0 and sw >= 0:
		_fire_at = _water
		_swim_at = _water
		_foe_fire = _horde.spawn(sf, _water)
		_foe_swim = _horde.spawn(sw, _water)


## Centro de um tile de líquido com os vizinhos até 2 tiles também líquidos (o selvagem fica na água o teste inteiro).
func _deep_water() -> Vector2:
	var best := Vector2.INF
	for ty in range(-30, 30):
		for tx in range(-50, 50):
			var all := true
			for b in range(-2, 3):
				for a in range(-2, 3):
					if WorldGen.terrain(tx + a, ty + b) != WorldGen.LIQUID:
						all = false
			var c := Vector2(tx * 32 + 16, ty * 32 + 16)
			if all and MapFx.code_at(c) == MapFx.liquid_code and c.length() < best.length():
				best = c
	return best


func _finish() -> bool:
	if _fail == 0:
		print("check_map_fx_water: OK")
	quit(1 if _fail > 0 else 0)
	return true
