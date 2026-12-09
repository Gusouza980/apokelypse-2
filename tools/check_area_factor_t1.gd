extends SceneTree

## Fator de área (plano fator-de-area, T1): com `radius_mul` do jogador, os golpes com a marca de área
## do web crescem, e os com `no_area` não; Braços Longos só no `melee`; jato com comprimento sempre e
## largura só com área; tiro maior nos projéteis com área. Alvos da horda com vida alta.

const BIG := 100000.0

var _scene: Node
var _horde: Node
var _area: Node
var _sys: Node
var _combat: Node
var _player: Node2D
var _moves: Dictionary = {}
var _targets: Array[int] = []
var _cases: Array = []
var _step := 0
var _wait := 0
var _p0 := Vector2.ZERO
var _hr := 0.0

func _initialize() -> void:
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 4
	root.get_node("RunConfig").owned = [4] as Array[int]
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _move(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["id"] = id
	return m

func _mul(area: float, reach: float) -> void:
	_player.set("radius_mul", area)
	_player.set("melee_reach_mul", reach)

func _place(off: Vector2) -> void:
	for h in _targets:
		var j := int(_horde.call("index_of", h))
		if j >= 0:
			_horde.call("hurt", j, 1.0e12, "teste")
	_targets.clear()
	var sid := int(_horde.call("species_index", 19))
	var h := int(_horde.call("spawn", sid, _player.global_position + off))
	var i := int(_horde.call("index_of", h))
	var hp: PackedFloat64Array = _horde.get("hp")
	hp[i] = BIG
	_horde.set("hp", hp)
	_horde.call("stun_for", i, 60.0)
	_targets.append(h)

func _lost() -> float:
	var i := int(_horde.call("index_of", _targets[0]))
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else -1.0

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

## [golpe, radius_mul, melee_reach_mul, alvo (à direita do jogador), acerta?]. As distâncias ficam
## entre o alcance base e o alcance com o fator (o raio do inimigo da horda entra na conta).
func _build() -> void:
	var r := _hr
	_cases = [
		# Mordida (melee 58, com área): a 58 × 1,2 só acerta com área 1,4 ou Braços Longos 1,3.
		["bite", 1.0, 1.0, 58.0 * 1.2 + r, false],
		["bite", 1.4, 1.0, 58.0 * 1.2 + r, true],
		["bite", 1.0, 1.3, 58.0 * 1.2 + r, true],
		# Hidrobomba (beam 250 × 30, com área): Braços Longos não vale fora do melee.
		["hydro-pump", 1.0, 1.5, 250.0 * 1.15 + r, false],
		["hydro-pump", 1.4, 1.0, 250.0 * 1.15 + r, true],
		# Tempestade de Folhas (aura 88, com área) cresce; Descarga (aura 70, sem área) não.
		["leaf-storm", 1.4, 1.0, 88.0 * 1.2 + r, true],
		["discharge", 1.4, 1.0, 70.0 * 1.15 + r, false],
		# Ás dos Ares (dash 120, largura 40, com área): a ponta alcança 120 + 20 + raio; 15 além só com
		# área. Ataque Rápido (dash 110 × 34, sem área): 12 além não acerta nem com área.
		["aerial-ace", 1.0, 1.0, 120.0 + 20.0 + r + 15.0, false],
		["aerial-ace", 1.4, 1.0, 120.0 + 20.0 + r + 15.0, true],
		["quick-attack", 1.4, 1.0, 110.0 + 17.0 + r + 12.0, false],
	]

func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _horde == null:
		if _wait < 3:
			return false
		_horde = _scene.get_node("Horda")
		_player = _scene.get_node("Charmander")
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_player.set("aim_mouse", false)
		_player.set("dev_god", true)
		_scene.get_node("RunDirector").set("state", "stress")
		var phase := _scene.get_node_or_null("FaseFacil")
		if phase:
			phase.queue_free()
		_combat = root.get_node("Combat")
		_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
		_sys = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
		_hr = float(root.get_node("Balance").get("horde_radius"))
		_p0 = _player.global_position
		_build()
		if _unit():
			return true
		_wait = 0
		return false
	if _step < _cases.size() * 2:
		var c: Array = _cases[_step / 2]
		if _step % 2 == 0:
			_player.global_position = _p0
			_mul(float(c[1]), float(c[2]))
			_place(Vector2(float(c[3]), 0.0))
			_step += 1
			_wait = 0
			return false
		if _wait == 2:
			_player.set("aim", 0.0)
			_area.call("cast", _move(str(c[0])), _player, 10.0, Color.WHITE)
		if _wait < 12:
			return false
		var hit := _lost() > 0.0
		if hit != bool(c[4]):
			return _fail("%s área %s braços %s alvo a %.1f: acertou %s, esperado %s" % [c[0], c[1], c[2], c[3], hit, c[4]])
		_step += 1
		_wait = 0
		return false
	if _jets_and_shots():
		return true
	_mul(1.0, 1.0)
	print("AREA_FACTOR_T1_OK")
	quit()
	return true

## Contas diretas do cálculo único e do upgrade.
func _unit() -> bool:
	_mul(1.4, 1.3)
	var want := {"bite": 1.4 * 1.3, "psybeam": 1.4, "discharge": 1.0, "thunderbolt": 1.0, "ember": 1.0,
		"thunder-wave": 1.4, "fire-punch": 1.4 * 1.3, "trailblaze": 1.4, "quick-attack": 1.0}
	for id: String in want:
		var got := float(_combat.call("reach_of", _player, _move(id)))
		if absf(got - float(want[id])) > 0.0001:
			return _fail("reach_of %s = %s, esperado %s" % [id, got, want[id]])
	if absf(float(_combat.call("area_of", _player, _move("bite"))) - 1.4) > 0.0001:
		return _fail("area_of de bite deve ignorar Braços Longos")
	var up := root.get_node("Upgrades")
	if not (up.call("ids", "poke") as Array).has("mreach"):
		return _fail("Braços Longos fora da lista do acampamento")
	_mul(1.0, 1.0)
	return false

## Jato: comprimento × fator sempre, largura só com área. Tiro: tamanho × fator só com área.
func _jets_and_shots() -> bool:
	_mul(1.4, 1.0)
	for spec: Array in [["drill-run", 110.0 * 1.4, 22.0], ["bubble-beam", 118.0 * 1.4, 24.0 * 1.4]]:
		_area.call("cast", _move(str(spec[0])), _player, 10.0, Color.WHITE)
		var reach: PackedFloat32Array = _area.get("reach")
		var width: PackedFloat32Array = _area.get("width")
		var found := false
		for i in int(_area.get("count")):
			if absf(reach[i] - float(spec[1])) < 0.01 and absf(width[i] - float(spec[2])) < 0.01:
				found = true
		if not found:
			return _fail("jato %s sem comprimento %s e largura %s" % spec)
	# A Brasa (no_area) não cresce com a área: acerta a 10 px fixos, como o ember_shot de antes (plano
	# 2026-12-09-fogo-no-sistema-comum, ShotSystem.EMBER_HIT_R).
	for spec: Array in [["seed-bomb", 7.0 * 1.4], ["ember", 10.0]]:
		var m := _move(str(spec[0]))
		var base := float(m.get("size", 6.0))
		var want := float(spec[1]) if float(spec[1]) > 0.0 else base
		var before := int(_sys.get("count"))
		_sys.call("fire", m, _player.global_position, 0.0, 10.0, Color.WHITE, 0)
		var n := int(_sys.get("count"))
		if n <= before:
			return _fail("tiro %s não saiu" % spec[0])
		var got := float((_sys.get("radius") as PackedFloat32Array)[n - 1])
		if absf(got - want) > 0.01:
			return _fail("tiro %s: tamanho %s, esperado %s" % [spec[0], got, want])
	return false
