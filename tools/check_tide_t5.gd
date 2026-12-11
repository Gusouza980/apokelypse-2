extends SceneTree

## Maré e reforçado (plano horda-variada, T5): a maré nasce de um lado só, com o tamanho e o intervalo do web, até o teto
## de vivos; com o campo a 85% do teto ou mais, quem nasce vem reforçado (vida 1,6x, dano 1,25x). Números de
## data/balance.json "spawn" (origem: js/systems/spawner.js:153 e 253-262).

const FLAG_HOVERS := 1
const FLAG_PACKED := 128

var _scene: Node
var _horde: Node
var _phase: Node
var _player: Node2D
var _cast: RunCast
var _frame := 0
var _fail := ""
var _bal: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _horde == null:
		if _frame < 3:
			return false
		_horde = _scene.get_node("Horda")
		_phase = _scene.get_node("FaseFacil")
		_player = _scene.get_node("Charmander")
		_bal = root.get_node("Balance")
		_scene.get_node("RunDirector").set("state", "stress")
		_player.set("dev_god", true)
		# Quem comanda a fase é este check: a fase não anda sozinha.
		_phase.set_process(false)
		_cast = RunCast.roll(_rng(7), -1, "normal")
		_horde.call("set_cast", _cast)
		# Voadores: o anel não procura chão livre, então o ângulo sorteado vale exato.
		var flags: PackedInt32Array = _horde.get("species_flags")
		for s in flags.size():
			flags[s] |= FLAG_HOVERS
		_horde.set("species_flags", flags)
		var hp: PackedFloat64Array = _horde.get("species_hp")
		for s in hp.size():
			hp[s] = 1.0e6
		_horde.set("species_hp", hp)
		return false
	_check_tide()
	_check_packed()
	if _fail != "":
		push_error(_fail)
		quit(1)
		return true
	print("TIDE_T5_OK")
	quit()
	return true


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _alive() -> int:
	return int(_horde.call("alive_count"))


func _spread() -> float:
	# Abertura angular dos nascidos em torno do jogador, medida pela média circular.
	var pos: PackedVector2Array = _horde.get("pos")
	var n := int(_horde.get("count"))
	var sum := Vector2.ZERO
	for i in n:
		sum += (pos[i] - _player.global_position).normalized()
	var mean := sum.angle()
	var worst := 0.0
	for i in n:
		worst = maxf(worst, absf(angle_difference(mean, (pos[i] - _player.global_position).angle())))
	return worst


func _check_tide() -> void:
	# t = 0: round((14 + 0) x 0,4) = 6 numa só direção (±0,55 rad, mais a pequena distorção do anel achatado).
	_phase.set("_time", 0.0)
	_phase.call("_tide")
	_check(_alive() == 6, "mare aos 0 s: %d inimigos, esperado 6" % _alive())
	_check(_spread() <= float(_bal.get("tide_spread")) + 0.12, "mare espalhada: %.2f rad" % _spread())
	var next: float = _phase.get("_tide_t")
	_check(next >= float(_bal.get("tide_every_lo")) and next <= float(_bal.get("tide_every_hi")), "proxima mare em %.1f s" % next)
	_horde.call("clear")
	# t = 220: round((14 + 10) x 0,4) = 10.
	_phase.set("_time", 220.0)
	_phase.call("_tide")
	_check(_alive() == 10, "mare aos 220 s: %d, esperado 10" % _alive())
	_horde.call("clear")
	# Perto do teto (92 de 96 vivos): só cabem 4.
	for i in 92:
		_horde.call("spawn", 0, _player.global_position + Vector2(2000, float(i)))
	_phase.set("_time", 0.0)
	_phase.call("_tide")
	_check(_alive() == 96, "mare no teto: %d vivos, esperado 96" % _alive())
	_horde.call("clear")


func _check_packed() -> void:
	var cap := int((root.get_node("RunConfig").get("diff") as Difficulty).alive_cap)
	var from := float(_bal.get("packed_from"))
	var limit := int(ceil(float(cap) * from)) # 82 de 96: o primeiro número vivo que ativa
	_phase.set("_time", 0.0)
	for case in [[limit - 1, false], [limit, true]]:
		_horde.call("clear")
		for i in int(case[0]):
			_horde.call("spawn", 0, _player.global_position + Vector2(2000, float(i)))
		_phase.call("_spawn_one", 0.0)
		var i := int(_horde.get("count")) - 1
		var sid := int((_horde.get("species") as PackedInt32Array)[i])
		var flags := int((_horde.get("flags") as PackedInt32Array)[i])
		var is_packed := (flags & FLAG_PACKED) != 0
		_check(is_packed == bool(case[1]), "com %d vivos o reforco deu %s" % [int(case[0]), str(is_packed)])
		var base_hp := float((_horde.get("species_hp") as PackedFloat64Array)[sid]) * _cast.hp_mul(0.0)
		var base_dmg := float((_horde.get("species_dmg") as PackedFloat64Array)[sid]) * _cast.dmg_mul(0.0)
		var hp_got := float((_horde.get("max_hp") as PackedFloat64Array)[i])
		var dmg_got := float((_horde.get("touch") as PackedFloat64Array)[i])
		if bool(case[1]):
			_check(absf(hp_got - float(roundi(base_hp * float(_bal.get("packed_hp"))))) < 1.0, "vida reforcada %.1f, esperado %.1f" % [hp_got, base_hp * 1.6])
			_check(absf(dmg_got - base_dmg * float(_bal.get("packed_dmg"))) < 0.01, "dano reforcado %.2f" % dmg_got)
		else:
			_check(absf(hp_got - base_hp) < 1.0 and absf(dmg_got - base_dmg) < 0.01, "stats do comum")
	_horde.call("clear")
