extends SceneTree

## Golpes Elétricos e Normais (plano golpes-eletrico-normal, T1): mecânicas com os números do web.
## Cada caso posiciona alvos da horda com vida alta, lança direto no sistema (dano 10) e confere a
## vida perdida (a horda trunca o dano para inteiro). Ordem: [caso, quadros até conferir].

const BIG := 100000.0
const CASES: Array = [
	["chain", 3], ["wave", 3], ["stun_still", 40], ["stun_ends", 70], ["caps", 1],
	["tackle", 3], ["grit", 3], ["falloff", 60], ["hyper", 60], ["spin", 40], ["priority", 3],
]

var _scene: Node
var _case := 0
var _wait := -1
var _moves: Dictionary = {}
var _horde: Node
var _area: Node
var _shots: Node
var _player: Node2D
var _targets: Array[int] = []
var _p0 := Vector2.ZERO
var _hp0 := 0.0
var _keep: Array = []

func _initialize() -> void:
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 25
	root.get_node("RunConfig").owned = [25] as Array[int]
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _move(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["id"] = id
	return m

func _place(offsets: Array, stun_all: bool = false) -> void:
	_kill_targets()
	var sid := int(_horde.call("species_index", 19))
	for off: Vector2 in offsets:
		var h := int(_horde.call("spawn", sid, _player.global_position + off))
		var i := int(_horde.call("index_of", h))
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = BIG
		_horde.set("hp", hp)
		if stun_all:
			_horde.call("stun_for", i, 30.0)
		_targets.append(h)

func _idx(k: int) -> int:
	return int(_horde.call("index_of", _targets[k]))

func _lost(k: int) -> float:
	var i := _idx(k)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else -1.0

func _pos(k: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_idx(k)]

func _stun(k: int) -> float:
	return float((_horde.get("stun") as PackedFloat64Array)[_idx(k)])

func _kill_targets() -> void:
	for h in _targets:
		var i := int(_horde.call("index_of", h))
		if i >= 0:
			_horde.call("hurt", i, 1.0e12, "teste")
	_targets.clear()

func _cast(id: String, aim: float, dmg: float = 10.0) -> void:
	_player.set("aim", aim)
	_area.call("cast", _move(id), _player, dmg, Color.YELLOW)

func _hits(want: Array) -> String:
	var got: Array = []
	for k in want.size():
		got.append(_lost(k))
	for k in want.size():
		if not is_equal_approx(float(got[k]), float(want[k])):
			return "esperado %s, veio %s" % [str(want), str(got)]
	return ""

func _bag_only(ids: Array) -> void:
	var bag: Node = _player.get_node("MoveBag")
	(bag.get("moves") as Array).clear()
	var cds: Dictionary = _player.get("caster").get("generic_cd")
	cds.clear()
	for id: String in ids:
		bag.call("try_add", id)
		cds[id] = 999.0 # o laço do jogador não lança sozinho durante o teste

func _physics_process(_delta: float) -> bool:
	if _horde == null:
		_wait += 1
		if _wait < 3:
			return false
		_horde = _scene.get_node("Horda")
		# Estes casos medem só a mecânica do golpe: iguala a defesa da horda a 1 (a defesa por espécie é
		# conferida em check_stats_t7).
		var guards: PackedFloat32Array = _horde.get("species_guard")
		guards.fill(1.0)
		_horde.set("species_guard", guards)
		_player = _scene.get_node("Charmander")
		_bag_only([])
		_player.set("aim_mouse", false)
		_player.set("dev_god", true)
		# Como a cena de estresse: sem subida de nível e sem a fase fácil soltando inimigos.
		_scene.get_node("RunDirector").set("state", "stress")
		var phase := _scene.get_node_or_null("FaseFacil")
		if phase:
			phase.queue_free()
		_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
		_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
		_wait = -1
	if _case >= CASES.size():
		print("MOVES_EN_T1_OK")
		quit()
		return true
	var name_: String = CASES[_case][0]
	var frames: int = CASES[_case][1]
	_wait += 1
	if _wait == 0:
		call("_setup_" + name_)
		return false
	# A grade da horda só é refeita no tique: lança no 2º quadro depois de posicionar.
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

# ---------------------------------------------------------------- Relâmpago
# chain (4 saltos, 140 px): 1º o mais perto; cada salto ×0,85 → 10, 8,5, 7,2, 6,1 (inteiros 10/8/7/6);
# o 5º alvo fica de fora (count 4). Alvos a 120 px um do outro.
func _setup_chain() -> void:
	# Para oeste: a leste há um alvo de treino (nó) que o raio também pegaria.
	_place([Vector2(-60, 0), Vector2(-180, 0), Vector2(-300, 0), Vector2(-420, 0), Vector2(-540, 0)], true)
func _fire_chain() -> void:
	_cast("thunderbolt", 0.0)
func _check_chain() -> String:
	return _hits([10, 8, 7, 6, 0])

# ---------------------------------------------------------------- Onda de Trovão
# Leque 0,72 rad, alcance 102 (62% nas pontas) + corpo 14: frente a 90 sim; 0,3 rad a 60 sim e a 100
# não (alcance ali ≈ 73 + 14); de lado não. Quem é atingido fica paralisado 1 s.
func _setup_wave() -> void:
	_place([Vector2(90, 0), Vector2.from_angle(0.3) * 60.0, Vector2.from_angle(0.3) * 100.0, Vector2(0, 90)])
func _fire_wave() -> void:
	_cast("thunder-wave", 0.0)
func _check_wave() -> String:
	var err := _hits([10, 10, 0, 0])
	if err != "":
		return err
	if _stun(0) < 0.9 or _stun(1) < 0.9 or _stun(2) > 0.0 or _stun(3) > 0.0:
		return "paralisia %s %s %s %s" % [_stun(0), _stun(1), _stun(2), _stun(3)]
	return ""

# ---------------------------------------------------------------- paralisado não anda nem fere
func _setup_stun_still() -> void:
	_player.set("dev_god", false)
	_player.set("hp", 1000.0)
	_player.set("max_hp", 1000.0)
	_place([Vector2(18, 0), Vector2(0, 120)])
	var combat: Node = root.get_node("Combat")
	combat.call("stun", _targets[0], 1.0)
	_hp0 = 1000.0
	_p0 = Vector2.ZERO
func _fire_stun_still() -> void:
	_p0 = _pos(0)
	_keep = [_pos(1)]
func _check_stun_still() -> String:
	if _pos(0).distance_to(_p0) > 0.01:
		return "paralisado andou %s" % _pos(0).distance_to(_p0)
	if float(_player.get("hp")) != _hp0:
		return "paralisado feriu"
	if _pos(1).distance_to(_keep[0]) < 10.0:
		return "o livre nao andou"
	return ""

# Passada a paralisia (1 s), o mesmo inimigo volta a ferir.
func _setup_stun_ends() -> void:
	_player.set("_hurt_cd", 0.0)
func _check_stun_ends() -> String:
	var ok := float(_player.get("hp")) < _hp0
	_player.set("dev_god", true)
	_player.set("hp", 1000.0)
	return "" if ok else "nao voltou a ferir"

# ---------------------------------------------------------------- limites dos nós (enemy.js applyStun)
func _setup_caps() -> void:
	_kill_targets()
	var script: GDScript = load("res://scripts/wild_enemy.gd")
	var finale: Node2D = script.new()
	finale.add_to_group("finale")
	var legend: Node2D = script.new()
	legend.add_to_group("legend")
	legend.set("legend_phase", 2)
	var plain: Node2D = script.new()
	finale.call("stun", 1.0)
	legend.call("stun", 1.0)
	plain.call("stun", 1.0)
	plain.call("stun", 0.4) # o maior vence
	_keep = [float(finale.get("stun_t")), float(legend.get("stun_t")), float(plain.get("stun_t"))]
	finale.free()
	legend.free()
	plain.free()
func _check_caps() -> String:
	if not is_equal_approx(float(_keep[0]), 0.15) or not is_equal_approx(float(_keep[1]), 0.2) or not is_equal_approx(float(_keep[2]), 1.0):
		return "limites %s" % str(_keep)
	return ""

# ---------------------------------------------------------------- Investida
# combo 3: 10, 10 e o Derribo ×1,8 = 18 (total 38). O alvo a 1,2 rad só cabe no arco ×1,2 do Derribo
# (meio arco 1,065 → 1,278).
func _setup_tackle() -> void:
	_place([Vector2(40, 0), Vector2.from_angle(1.2) * 40.0], true)
func _fire_tackle() -> void:
	_cast("tackle", 0.0)
	_cast("tackle", 0.0)
	_cast("tackle", 0.0)
func _check_tackle() -> String:
	return _hits([38, 18])

# ---------------------------------------------------------------- Revancha (Pancada)
# Com a Pancada na bolsa, cada golpe levado dá +1 (máximo 5); o dano é ×(1 + 0,08 × Revancha); tudo
# some 4 s depois do último ganho.
func _setup_grit() -> void:
	_place([Vector2(30, 0)], true)
	_bag_only([])
	_player.set("dev_god", false)
	_player.set("hp", 1000.0)
	for _i in 2:
		_player.set("_hurt_cd", 0.0)
		_player.call("hurt", 1.0, "teste")
	_keep = [int(_player.get("grit"))] # sem golpe de Revancha: não acumula
	_bag_only(["body-slam"])
	for _i in 7:
		_player.set("_hurt_cd", 0.0)
		_player.call("hurt", 1.0, "teste")
	_keep.append(int(_player.get("grit")))
	_keep.append(float(_player.get("grit_t")))
	_player.set("_hurt_cd", 0.0)
	_player.set("dev_god", true)
func _fire_grit() -> void:
	_player.set("aim", 0.0)
	_player.get("caster").call("spawn_generic", _player.get_node("MoveBag").call("get_move", "body-slam"))
func _check_grit() -> String:
	if int(_keep[0]) != 0 or int(_keep[1]) != 5 or not is_equal_approx(float(_keep[2]), 4.0):
		return "acumulo %s" % str(_keep)
	var pm := float(root.get_node("Combat").call("player_mul"))
	var want := float(maxi(1, int(34.0 * 1.4 * pm)))
	var got := _lost(0)
	if not is_equal_approx(got, want):
		return "dano com Revancha 5: esperado %s, veio %s" % [want, got]
	_player.set("grit_t", 0.001)
	return ""

# ---------------------------------------------------------------- Hipervoz
# nova, falloff 0,5 no alcance 260 × 0,9 = 234: perto quase inteiro (9–10); a 200 px ~6.
func _setup_falloff() -> void:
	if int(_player.get("grit")) != 0:
		push_error("revancha nao sumiu")
	_place([Vector2(30, 0), Vector2(0, 200)], true)
func _fire_falloff() -> void:
	_shots.call("fire", _move("hyper-voice"), _player.global_position, 0.0, 10.0, Color.WHITE, 0)
func _check_falloff() -> String:
	var near := _lost(0)
	var far := _lost(1)
	if near < 9.0 or near > 10.0 or far < 5.0 or far > 7.0:
		return "perto %s longe %s" % [near, far]
	return ""

# ---------------------------------------------------------------- Hiper-raio
# Mira a leste, mas a fileira com mais inimigos está ao sul: o raio sai para lá depois da carga
# (0,75 s) e afasta cada um ~18,5 px para o lado. O de leste não leva nada.
func _setup_hyper() -> void:
	_place([Vector2(0, 80), Vector2(0, 160), Vector2(0, 240), Vector2(100, 0)], true)
func _fire_hyper() -> void:
	_keep = [_pos(0), _pos(1), _pos(2)]
	_cast("hyper-beam", 0.0)
func _check_hyper() -> String:
	var err := _hits([10, 10, 10, 0])
	if err != "":
		return err
	for k in 3:
		var dx := absf(_pos(k).x - (_keep[k] as Vector2).x)
		if absf(dx - 18.45) > 1.0:
			return "empurrao lateral %s" % dx
	return ""

# ---------------------------------------------------------------- Giro Rápido
# spin: 3 giros de raio 62 a cada 0,13 s → 30 em quem está a 40; nada a 100. E corre +15% por 1,5 s.
func _setup_spin() -> void:
	_place([Vector2(40, 0), Vector2(100, 0)], true)
func _fire_spin() -> void:
	_cast("rapid-spin", 0.0)
	_keep = [float(_player.get("spin_t")), float(_player.get("spin_boost"))]
func _check_spin() -> String:
	if not is_equal_approx(float(_keep[0]), 1.5) or not is_equal_approx(float(_keep[1]), 0.15):
		return "corrida %s" % str(_keep)
	return _hits([30, 0])

# ---------------------------------------------------------------- Ataque Rápido (prioridade)
# Ao levar golpe com a recarga 40% passada, sai na hora contra o mais perto (até 320 px).
func _setup_priority() -> void:
	_place([Vector2(0, 90)], true)
	_bag_only(["quick-attack"])
	var cds: Dictionary = _player.get("caster").get("generic_cd")
	cds["quick-attack"] = 0.75 * float(_player.get("cd_mul")) * 0.7 # só 30% recarregado: não sai
	_p0 = _player.global_position
func _fire_priority() -> void:
	_player.set("dev_god", false)
	_player.set("_hurt_cd", 0.0)
	_player.call("hurt", 1.0, "teste")
	_keep = [_player.global_position.distance_to(_p0)]
	var cds: Dictionary = _player.get("caster").get("generic_cd")
	cds["quick-attack"] = 0.75 * float(_player.get("cd_mul")) * 0.5 # 50% recarregado: sai
	_player.set("_hurt_cd", 0.0)
	_player.call("hurt", 1.0, "teste")
	_keep.append(_player.global_position.distance_to(_p0))
	_player.set("dev_god", true)
func _check_priority() -> String:
	if float(_keep[0]) > 1.0:
		return "saiu antes da hora"
	if float(_keep[1]) < 60.0 or _lost(0) <= 0.0:
		return "nao saiu: andou %s, dano %s" % [_keep[1], _lost(0)]
	return ""
