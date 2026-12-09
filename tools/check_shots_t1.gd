extends SceneTree

## ShotSystem (plano golpes-agua-planta, T1): projéteis em lote com as regras do web. Cada caso
## dispara direto no sistema e mede a vida dos próprios alvos (os que a run solta sozinha não
## entram na conta). Inimigos com vida alta, para nenhum morrer e sair da conta.

var _scene: Node
var _step := 0
var _wait := 0
var _moves: Dictionary = {}
var _horde: Node
var _sys: Node
var _player: Node2D
var _case := ""
var _targets: Array[int] = []
var _hp0: Array[float] = []
var _nodes0 := 0

func _initialize() -> void:
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	# Seed fixa: sem ela, matar os alvos de um caso pode soltar uma bomba de loot que explode nos
	# alvos do caso seguinte (Shuriken com 77 de dano, visto no plano fator-de-area, T1).
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 7
	root.get_node("RunConfig").owned = [7] as Array[int]
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

## Alvos parados (velocidade 0 pela posição reposta a cada quadro) numa linha a partir de `at`.
func _place(at: Vector2, step: Vector2, n: int) -> void:
	_targets.clear()
	_hp0.clear()
	var sid := int(_horde.call("species_index", 19))
	for k in n:
		var h := int(_horde.call("spawn", sid, at + step * k))
		var i := int(_horde.call("index_of", h))
		# get() devolve cópia do array empacotado: altera e grava de volta.
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = 100000.0
		_horde.set("hp", hp)
		_targets.append(h)
		_hp0.append(100000.0)

func _hold(at: Vector2, step: Vector2) -> void:
	var p: PackedVector2Array = _horde.get("pos")
	for k in _targets.size():
		var i := int(_horde.call("index_of", _targets[k]))
		if i >= 0:
			p[i] = at + step * k
	_horde.set("pos", p)

func _hits() -> Array[int]:
	var out: Array[int] = []
	var hp: PackedFloat64Array = _horde.get("hp")
	for k in _targets.size():
		var i := int(_horde.call("index_of", _targets[k]))
		out.append(0 if i < 0 else (1 if hp[i] < 100000.0 else 0))
	return out

func _lost(k: int) -> float:
	var i := int(_horde.call("index_of", _targets[k]))
	return 100000.0 - float((_horde.get("hp") as PackedFloat64Array)[i])

func _sum(a: Array[int]) -> int:
	var s := 0
	for v in a:
		s += v
	return s

func _fire(id: String, from: Vector2, aim: float, power: float = 10.0) -> void:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["id"] = id
	_sys.call("fire", m, from, aim, power, Color.AQUA, 0)

var _at := Vector2.ZERO
var _dir := Vector2.ZERO

func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	if _horde == null:
		_horde = _scene.get_node("Horda")
		# Estes casos medem só a mecânica do golpe: iguala a defesa da horda a 1 (a defesa por espécie é
		# conferida em check_stats_t7).
		var guards: PackedFloat32Array = _horde.get("species_guard")
		guards.fill(1.0)
		_horde.set("species_guard", guards)
		_player = _scene.get_node("Charmander")
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		# load() e não o nome da classe: shot_system usa o autoload Rng, que um script -s não enxerga ao compilar.
		_sys = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
		_nodes0 = _scene.get_tree().get_first_node_in_group("world").get_child_count()
	if _case != "":
		_hold(_at, _dir)
	match _step:
		0:
			# Jato d'Água: perfura 1 → acerta exatamente 2 alvos em fila.
			_case = "water-gun"
			_at = _player.global_position + Vector2(60, 0)
			_dir = Vector2(30, 0)
			_place(_at, _dir, 5)
			_fire("water-gun", _player.global_position, 0.0)
			_step = 1
			_wait = 0
		1:
			if _wait < 60:
				return false
			if _sum(_hits()) != 2 or _hits()[0] != 1 or _hits()[1] != 1:
				return _fail("water-gun %s" % str(_hits()))
			_kill_targets()
			# Bolha Saltitante: 3 bolhas, cada uma quica até 3 vezes → acerta alvos espalhados.
			_case = "bouncy"
			_at = _player.global_position + Vector2(80, -60)
			_dir = Vector2(0, 40)
			_place(_at, _dir, 4)
			_fire("bouncy-bubble", _player.global_position, (_at + Vector2(0, 60) - _player.global_position).angle())
			_step = 2
			_wait = 0
		2:
			if _wait < 90:
				return false
			if _sum(_hits()) < 4:
				return _fail("bouncy so acertou %s" % str(_hits()))
			_kill_targets()
			# Bola de Energia: sai de lado (90°) e faz a curva até o alvo. (Exatamente de costas a
			# velocidade cai a zero, como no web: lá a mira sempre aponta para um inimigo.)
			_case = "energy"
			_at = _player.global_position + Vector2(140, 0)
			_dir = Vector2.ZERO
			_place(_at, _dir, 1)
			_fire("energy-ball", _player.global_position, PI * 0.5)
			_step = 3
			_wait = 0
		3:
			if _wait < 150:
				return false
			if _hits()[0] != 1:
				var near := 0
				for k in int(_horde.call("alive_count")):
					if (_horde.get("pos") as PackedVector2Array)[k].distance_to(_player.global_position) < 340.0:
						near += 1
				return _fail("energy-ball nao perseguiu (inimigos a 340 px: %d, vivos %d)" % [near, int(_horde.call("alive_count"))])
			_kill_targets()
			# Bomba de Sementes: estoura em 46 px; o alvo direto leva 100%, os vizinhos 75%.
			_case = "seed"
			_at = _player.global_position + Vector2(90, 0)
			_dir = Vector2(0, 30)
			_place(_at, _dir, 2)
			_fire("seed-bomb", _player.global_position, 0.0, 20.0)
			_step = 4
			_wait = 0
		4:
			if _wait < 40:
				return false
			var direct := _lost(0)
			var side := _lost(1)
			if not is_equal_approx(direct, 20.0) or not is_equal_approx(side, 15.0):
				return _fail("seed-bomb direto %s vizinho %s" % [direct, side])
			_kill_targets()
			# Semente Metralhadora: entre 2 e 4 disparos (hitsMin/hitsMax), um a cada 0,08 s.
			_case = "bullet"
			_at = _player.global_position + Vector2(70, 0)
			_dir = Vector2.ZERO
			_place(_at, _dir, 1)
			_fire("bullet-seed", _player.global_position, 0.0, 1.0)
			_step = 5
			_wait = 0
		5:
			if _wait < 50:
				return false
			# Planta põe 1 de Drenado por acerto (estados-de-tipo, T1), e o dano do Drenado entra na
			# vida perdida: conta os acertos pelos acúmulos.
			var n := float((_horde.get("leech") as PackedInt32Array)[int(_horde.call("index_of", _targets[0]))])
			if n < 2.0 or n > 4.0 or _lost(0) < n:
				return _fail("bullet-seed acertou %s vezes" % n)
			_kill_targets()
			# Tornado de Folhas: perfura tudo e acerta o mesmo alvo de novo a cada 0,28 s.
			_case = "tornado"
			_at = _player.global_position + Vector2(40, 0)
			_dir = Vector2.ZERO
			_place(_at, _dir, 1)
			_fire("leaf-tornado", _player.global_position, 0.0, 1.0)
			_step = 6
			_wait = 0
		6:
			if _wait < 50:
				return false
			if _lost(0) < 2.0:
				return _fail("tornado nao repetiu o acerto: %s" % _lost(0))
			_kill_targets()
			# Folha Navalha: 2 folhas abertas, cada uma perfura 2 → numa fila à frente, a folha que
			# a atravessa acerta 3 alvos.
			_case = "razor"
			_at = _player.global_position + Vector2(50, 0)
			_dir = Vector2(25, 0)
			_place(_at, _dir, 5)
			_fire("razor-leaf", _player.global_position, 0.0, 1.0)
			_step = 7
			_wait = 0
		7:
			if _wait < 50:
				return false
			var row := _sum(_hits())
			if row < 3 or row > 4:
				return _fail("folha navalha acertou %d da fila" % row)
			_kill_targets()
			# Shuriken d'Água: entre 2 e 3 disparos (hitsMin/hitsMax), perfuração 1.
			_case = "shuriken"
			_at = _player.global_position + Vector2(70, 0)
			_dir = Vector2.ZERO
			_place(_at, _dir, 1)
			_step = 8
			_wait = 0
		8:
			# Dispara 3 quadros depois de posicionar (a guarda do topo pula os quadros 1 e 2): a grade
			# da horda só é refeita no tique, e o 1º disparo podia atravessar o alvo antes de ele
			# existir na grade (check intermitente, visto no T2 de visual-agua-planta-fogo).
			if _wait == 3:
				_fire("water-shuriken", _player.global_position, 0.0, 1.0)
			if _wait < 53:
				return false
			var n := _lost(0)
			if n < 2.0 or n > 3.0:
				return _fail("shuriken acertou %s vezes" % n)
			_kill_targets()
			# Bolha (nova): 8 tiros em volta.
			_case = ""
			var before := int(_sys.call("alive"))
			_fire("bubble", _player.global_position, 0.0)
			if int(_sys.call("alive")) - before != 8:
				return _fail("nova nao soltou 8")
			# Nenhum tiro é nó: no mesmo quadro, 10 disparos não mudam os filhos do mundo.
			var world := _scene.get_tree().get_first_node_in_group("world")
			var kids := world.get_child_count()
			var shots := int(_sys.call("alive"))
			for k in 10:
				_fire("water-gun", _player.global_position, float(k))
			if world.get_child_count() != kids or int(_sys.call("alive")) != shots + 10:
				return _fail("tiros viraram nos")
			print("SHOTS_T1_OK")
			quit()
			return true
	return false

func _kill_targets() -> void:
	for h in _targets:
		var i := int(_horde.call("index_of", h))
		if i >= 0:
			_horde.call("hurt", i, 1.0e9, "teste")
	_targets.clear()
	_case = ""

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
