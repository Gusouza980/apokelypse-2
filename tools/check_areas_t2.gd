extends SceneTree

## AreaSystem (plano golpes-agua-planta, T2): golpes de área com as regras do web. Cada caso lança
## direto no sistema com dano 10 e mede a vida dos próprios alvos (vida alta, sem morrer).

const BIG := 100000.0
## [golpe, alvos (relativos ao jogador), dano esperado em cada um] — regras na seção 7 do plano.
const INSTANT: Array = [
	# Hidrocorte (melee, arco 1,5 rad, 74 px): frente perto sim; costas e longe não.
	["aqua-cutter", [Vector2(50, 0), Vector2(-50, 0), Vector2(110, 0)], [10, 0, 0]],
	# Chicote de Vinha: dois cipós de 115 px; perto do eixo sim; 46 px de lado e 140 à frente não.
	["vine-whip", [Vector2(100, 10), Vector2(100, 46), Vector2(140, 0)], [10, 0, 0]],
	# Hidrobomba (beam 250 × 30): 50 e 200 no eixo sim; 200 com 40 de lado e 280 não.
	["hydro-pump", [Vector2(50, 0), Vector2(200, 0), Vector2(200, 40), Vector2(280, 0)], [10, 10, 0, 0]],
	# Tempestade de Folhas (aura 88): qualquer lado a 60 sim; 130 não.
	["leaf-storm", [Vector2(0, 60), Vector2(-60, 0), Vector2(130, 0)], [10, 10, 0]],
	# Gigadreno (aura 76): 50 sim; 100 não.
	["giga-drain", [Vector2(0, -50), Vector2(100, 0)], [10, 0]],
	# Abrir Caminho: avança até o mais perto + 10 px (aqui 70); no caminho 80%; a explosão de 60 no
	# fim dá 100% em quem não foi atropelado (40 de lado do ponto final); longe, nada.
	["trailblaze", [Vector2(60, 0), Vector2(70, 40), Vector2(220, 0)], [8, 10, 0]],
]

var _scene: Node
var _step := 0
var _wait := 0
var _moves: Dictionary = {}
var _horde: Node
var _area: Node
var _player: Node2D
var _targets: Array[int] = []

func _initialize() -> void:
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 1
	root.get_node("RunConfig").owned = [1] as Array[int]
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _move(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["id"] = id
	return m

## Alvos nas posições relativas ao jogador.
func _place(offsets: Array) -> void:
	_kill_targets()
	var sid := int(_horde.call("species_index", 19))
	for off: Vector2 in offsets:
		var h := int(_horde.call("spawn", sid, _player.global_position + off))
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[int(_horde.call("index_of", h))] = BIG
		_horde.set("hp", hp)
		_targets.append(h)

func _lost(k: int) -> float:
	var i := int(_horde.call("index_of", _targets[k]))
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else -1.0

func _pos(k: int) -> Vector2:
	var i := int(_horde.call("index_of", _targets[k]))
	return (_horde.get("pos") as PackedVector2Array)[i]

func _kill_targets() -> void:
	for h in _targets:
		var i := int(_horde.call("index_of", h))
		if i >= 0:
			_horde.call("hurt", i, 1.0e12, "teste")
	_targets.clear()

func _cast(id: String, aim: float) -> void:
	_player.set("aim", aim)
	_area.call("cast", _move(id), _player, 10.0, Color.GREEN)

func _hits(want: Array) -> String:
	var got: Array = []
	for k in want.size():
		got.append(_lost(k))
	for k in want.size():
		if not is_equal_approx(float(got[k]), float(want[k])):
			return "esperado %s, veio %s" % [str(want), str(got)]
	return ""

var _p0 := Vector2.ZERO
var _v0 := 0.0

func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _horde == null and _wait < 3:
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
		_player.set("aim_mouse", false)
		_player.set("dev_god", true)
		# Como a cena de estresse: sem subida de nível (matar os alvos dá XP e pausaria a árvore) e
		# sem a fase fácil soltando inimigos (o Redemoinho nasce no inimigo mais perto).
		_scene.get_node("RunDirector").set("state", "stress")
		var phase := _scene.get_node_or_null("FaseFacil")
		if phase:
			phase.queue_free()
		_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	var err := ""
	# Casos instantâneos: posiciona, espera 2 quadros (a grade da horda só é refeita no tique) e lança.
	if _step < INSTANT.size() * 2:
		var case: Array = INSTANT[_step / 2]
		if _step % 2 == 0:
			_place(case[1])
			_p0 = _player.global_position
			_step += 1
			_wait = 0
			return false
		if _wait < 2:
			return false
		_cast(str(case[0]), 0.0)
		if str(case[0]) == "trailblaze" and _player.global_position.distance_to(_p0) < 50.0:
			return _fail("abrir caminho nao avancou")
		err = _hits(case[2])
		if err != "":
			return _fail("%s %s" % [case[0], err])
		_step += 1
		_wait = 0
		return false
	match _step - INSTANT.size() * 2:
		0:
			# Raio de Bolhas (jet 0,5 s, a cada 0,09 s): um alvo à frente leva vários tiques.
			_place([Vector2(60, 0)])
			_step += 1
			_wait = 0
		1:
			if _wait == 2:
				_cast("bubble-beam", 0.0)
			if _wait < 47:
				return false
			var n := _lost(0) / 10.0
			if n < 5.0 or n > 7.0:
				return _fail("jato tiques %s" % n)
			# Raio Solar: nada antes de 0,85 s; depois o raio e os tiques de 45%.
			_place([Vector2(90, 0)])
			_step += 1
			_wait = 0
		2:
			if _wait == 2:
				_cast("solar-beam", 0.0)
			if _wait == 40 and _lost(0) != 0.0:
				return _fail("raio solar antes da carga")
			if _wait < 102:
				return false
			# 45% de 10 = 4,5, que a horda arredonda para 4 por acerto (o dano é inteiro, como no web).
			# Planta põe 1 de Drenado por acerto (plano estados-de-tipo, T1): os acúmulos contam os
			# acertos, e o dano passa de 4 × acertos pelo que o Drenado tirou.
			var n := float((_horde.get("leech") as PackedInt32Array)[int(_horde.call("index_of", _targets[0]))])
			if n < 3.0 or n > 5.0 or _lost(0) < n * 4.0:
				return _fail("raio solar %s em %s acertos" % [_lost(0), n])
			# Redemoinho (72 px, puxa 150 px/s): puxa o alvo para o centro e fere a cada 0,4 s.
			_place([Vector2(100, 0), Vector2(100, 70)])
			_step += 1
			_wait = 0
		3:
			if _wait == 2:
				_cast("whirlpool", 0.0)
				_v0 = _pos(1).distance_to(_pos(0))
			if _wait < 72:
				return false
			if _pos(1).distance_to(_pos(0)) > _v0 - 30.0:
				return _fail("redemoinho nao puxou")
			if _lost(0) < 20.0:
				return _fail("redemoinho nao feriu de novo: %s" % _lost(0))
			# No máximo 2 redemoinhos: o terceiro tira o mais velho.
			_cast("whirlpool", 0.0)
			_cast("whirlpool", 0.0)
			var vortices := 0
			for i in int(_area.get("count")):
				if int((_area.get("kind") as PackedInt32Array)[i]) == 2:
					vortices += 1
			if vortices != 2:
				return _fail("redemoinhos %d" % vortices)
			print("AREAS_T2_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
