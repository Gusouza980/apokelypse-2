extends SceneTree

## Kinds novos (plano golpes-psiquico-veneno, T2): boomerang (ShotSystem), shove, pulse, meteor,
## mine, trail e orbit (AreaSystem), com as regras de js/systems/combat.js. Alvos da horda parados
## (paralisados) e com vida alta; dano 10 por acerto; golpes de teste sem estado (tipo "normal").

const BIG := 100000.0
const CASES: Array = [
	["boomerang", 80], ["shove", 3], ["pulse", 50], ["meteor_early", 30], ["meteor_late", 12],
	["mine", 30], ["mine_expire", 45], ["trail", 70], ["orbit", 150], ["orbit_gone", 80],
]

var _scene: Node
var _case := 0
var _wait := -1
var _horde: Node
var _area: Node
var _shots: Node
var _player: Node2D
var _t: Array[int] = []
var _keep: Array = []

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _place(offsets: Array) -> void:
	for h in _t:
		var j := int(_horde.call("index_of", h))
		if j >= 0:
			_horde.call("hurt", j, 1.0e12, "teste")
	_t.clear()
	var sid := int(_horde.call("species_index", 19))
	for off: Vector2 in offsets:
		var h := int(_horde.call("spawn", sid, _player.global_position + off))
		var i := int(_horde.call("index_of", h))
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = BIG
		_horde.set("hp", hp)
		_horde.call("stun_for", i, 60.0)
		_t.append(h)

func _lost(k: int) -> float:
	var i := int(_horde.call("index_of", _t[k]))
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else -1.0

func _pos(k: int) -> Vector2:
	var i := int(_horde.call("index_of", _t[k]))
	return (_horde.get("pos") as PackedVector2Array)[i]

func _move(over: Dictionary) -> Dictionary:
	var m := {"type": "normal", "name": "teste", "cd": 0.5}
	for k in over:
		m[k] = over[k]
	return m

func _cast(over: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", _move(over), _player, 10.0, Color.WHITE)

func _alive_kind(k: int) -> int:
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for j in int(_area.get("count")):
		if kinds[j] == k:
			n += 1
	return n

func _physics_process(_delta: float) -> bool:
	if _horde == null:
		_wait += 1
		if _wait < 3:
			return false
		_horde = _scene.get_node("Horda")
		_player = _scene.get_node("Charmander")
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_player.set("aim_mouse", false)
		_player.set("dev_god", true)
		_scene.get_node("RunDirector").set("state", "stress")
		# Sem a fase fácil e sem o alvo de treino (o meteoro também o sorteia como alvo).
		for name_ in ["FaseFacil"]:
			var node := _scene.get_node_or_null(name_)
			if node:
				node.queue_free()
		_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
		_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
		_wait = -1
	if _case >= CASES.size():
		print("KINDS_T2_OK")
		quit()
		return true
	var name_: String = CASES[_case][0]
	var frames: int = CASES[_case][1]
	_wait += 1
	if _wait == 0:
		call("_setup_" + name_)
		return false
	if _wait == 2 and has_method("_fire_" + name_):
		call("_fire_" + name_)
	if _wait < frames:
		return false
	var err: String = call("_check_" + name_)
	if err != "":
		push_error("%s: %s" % [name_, err])
		quit(1)
		return true
	_case += 1
	_wait = -1
	return false

# Bumerangue: raio 200 a 360 px/s → vira em 0,56 s e volta; acerta os dois alvos na ida e na volta.
func _setup_boomerang() -> void:
	_place([Vector2(60, 0), Vector2(140, 0)])
func _fire_boomerang() -> void:
	var m := _move({"id": "t_boom", "kind": "boomerang", "speed": 360.0, "radius": 200.0, "size": 7.0, "count": 1, "life": 1.0})
	_shots.call("fire", m, _player.global_position, 0.0, 10.0, Color.WHITE, 0)
func _check_boomerang() -> String:
	if _lost(0) != 20.0 or _lost(1) != 20.0:
		return "esperado 20 e 20 (ida e volta), veio %s e %s" % [_lost(0), _lost(1)]
	if int(_shots.call("alive")) != 0:
		return "o bumerangue não sumiu ao voltar"
	return ""

# Empurrão: raio 92, knock 240 → 240 ÷ 6,5 ≈ 36,9 px para fora; quem está a 150 não leva nada.
func _setup_shove() -> void:
	_place([Vector2(50, 0), Vector2(150, 0)])
func _fire_shove() -> void:
	_keep = [_pos(0)]
	_cast({"id": "t_shove", "kind": "shove", "radius": 92.0, "knock": 240.0})
func _check_shove() -> String:
	var moved := (_pos(0) - (_keep[0] as Vector2)).x
	if _lost(0) != 10.0 or _lost(1) != 0.0 or absf(moved - 36.9) > 0.5:
		return "dano %s / %s, empurrão %s" % [_lost(0), _lost(1), moved]
	return ""

# Pulso: raio 110, 0,62 s; cada um a até 110 leva um acerto só; a 140 não.
func _setup_pulse() -> void:
	_place([Vector2(50, 0), Vector2(0, 90), Vector2(140, 0)])
func _fire_pulse() -> void:
	_cast({"id": "t_pulse", "kind": "pulse", "radius": 110.0})
func _check_pulse() -> String:
	if _lost(0) != 10.0 or _lost(1) != 10.0 or _lost(2) != 0.0:
		return "esperado 10, 10, 0; veio %s, %s, %s" % [_lost(0), _lost(1), _lost(2)]
	return ""

# Meteoro: cai 0,5 s depois, raio 50, sobre o inimigo (sorteio com seed).
func _setup_meteor_early() -> void:
	_place([Vector2(120, 0)])
func _fire_meteor_early() -> void:
	_cast({"id": "t_meteor", "kind": "meteor", "radius": 50.0, "fall": 0.5, "count": 1})
func _check_meteor_early() -> String:
	return "caiu antes de 0,5 s: %s" % _lost(0) if _lost(0) != 0.0 else ""
func _setup_meteor_late() -> void:
	pass
func _check_meteor_late() -> String:
	return "" if _lost(0) == 10.0 else "depois de 0,5 s esperado 10, veio %s" % _lost(0)

# Mina: no jogador, arma em 0,35 s e dispara com alguém a até 14 px (raio 20).
func _setup_mine() -> void:
	_place([Vector2(6, 0)])
func _fire_mine() -> void:
	_cast({"id": "t_mine", "kind": "mine", "radius": 20.0, "count": 1, "dur": 7.0})
func _check_mine() -> String:
	return "" if _lost(0) == 10.0 else "mina armada e pisada: esperado 10, veio %s" % _lost(0)

# Mina que acaba sem ser pisada: o gatilho é 14 px + corpo (14) = 28, como o queryCircle do web; o
# alvo a 30 px fica fora do gatilho e dentro do estouro (20 + 14). Estoura com 50%.
func _setup_mine_expire() -> void:
	_place([Vector2(30, 0)])
func _fire_mine_expire() -> void:
	_cast({"id": "t_mine2", "kind": "mine", "radius": 20.0, "count": 1, "dur": 0.6})
func _check_mine_expire() -> String:
	return "" if _lost(0) == 5.0 else "mina que acabou: esperado 5, veio %s" % _lost(0)

# Poça: fere na hora e a cada 0,5 s (3 tiques em 1,1 s = 30); lançar de novo no mesmo lugar logo
# depois não põe outra poça.
func _setup_trail() -> void:
	_place([Vector2(10, 0)])
func _fire_trail() -> void:
	_cast({"id": "t_trail", "kind": "trail", "radius": 30.0, "dur": 3.0})
	_cast({"id": "t_trail", "kind": "trail", "radius": 30.0, "dur": 3.0})
	_keep = [_alive_kind(7)]
func _check_trail() -> String:
	if int(_keep[0]) != 1:
		return "poças no mesmo lugar: %s" % _keep[0]
	if _lost(0) != 30.0 and _lost(0) != 40.0:
		return "poça em ~1,1 s: esperado 30 (ou 40 se o 4º tique caiu no quadro), veio %s" % _lost(0)
	return ""

# Órbita: 2 orbes a 60 px girando a 3 rad/s; acertam o alvo no anel de novo depois de 0,5 s.
func _setup_orbit() -> void:
	for h in _t:
		var j := int(_horde.call("index_of", h))
		if j >= 0:
			_horde.call("hurt", j, 1.0e12, "teste")
	_t.clear()
	for j in int(_area.get("count")):
		pass
	_place([Vector2(60, 0)])
func _fire_orbit() -> void:
	_cast({"id": "t_orbit", "kind": "orbit", "radius": 60.0, "size": 8.0, "speed": 3.0, "count": 2, "cd": 0.5})
func _check_orbit() -> String:
	# Lançado uma vez: dura máx(0,5 × 2; 0,6) = 1 s. Em 1 s, os 2 orbes passam pelo alvo pelo menos
	# uma vez (meia volta em 1,05 s) e o mesmo orbe não repete antes de 0,5 s.
	var hits := _lost(0) / 10.0
	if hits < 1.0 or hits > 3.0 or fmod(_lost(0), 10.0) != 0.0:
		return "órbita: %s de dano" % _lost(0)
	return ""
func _setup_orbit_gone() -> void:
	pass
func _check_orbit_gone() -> String:
	return "" if _alive_kind(8) == 0 else "a órbita não sumiu sem ser lançada de novo"
