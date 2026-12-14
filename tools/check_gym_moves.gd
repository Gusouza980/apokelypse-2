extends SceneTree

## Golpes sorteados dos Pokémon dos líderes (plano 2026-12-10-ataques-dos-lideres): o repertório sai só dos tipos do Pokémon
## (Normal só para quem tem Normal), o nível e o sorteio seguem a seed, e TODO perigo de TODO golpe em TODOS os níveis tem aviso
## de pelo menos `tele_min` antes de ferir.
## Uso: godot --headless --path . --script res://tools/check_gym_moves.gd

const PATTERNS := ["fan", "beam", "cone", "burst", "rain", "nova", "pulse", "mines", "vortex", "quake", "spin", "homing", "dash"]
const BODY_SRC := "extends Node2D\nvar speed := 60.0\nvar hp := 100.0\nvar max_hp := 100.0\nvar radius := 16.0\nvar side := 0\nvar hold_t := 0.0\n"
const PLAYER_SRC := "extends Node2D\nvar down := false\nvar hits := 0\nfunc hurt(_a: float, _n: String = \"\", _c: int = 0, _t: int = -1, _tb: int = -1, _tf: float = 0.0) -> void:\n\thits += 1\n"

var _fail := ""
var _started := false
var _done := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _run() -> void:
	root.get_node("Rng").set("fixed_seed", 11)
	Gyms.ensure()
	var all_types := Gyms.move_pool.keys()
	_check(all_types.size() == 18, "faltam tipos em gym_moves.json: %d" % all_types.size())
	for t: String in all_types:
		var arr: Array = Gyms.move_pool[t]
		_check(arr.size() >= 5, "%s tem poucos golpes (%d)" % [t, arr.size()])
		for mv: Gyms.Move in arr:
			_check(mv.type == t and PATTERNS.has(mv.pattern) and mv.k > 0.0 and mv.tele >= Gyms.tele_min, "golpe inválido %s" % mv.id)
			_check(mv.name != "" and mv.name != mv.id, "sem nome em português: %s" % mv.id)
	var checked_normal := 0
	var gyms := 0
	for site: String in ["pewter_gym", "cerulean_gym", "vermilion_gym", "celadon_gym", "fuchsia_gym", "saffron_gym", "cinnabar_gym", "viridian_gym"]:
		var g := Gyms.of(site)
		_check(g != null, "sem luta: %s" % site)
		if g == null:
			continue
		gyms += 1
		for m in g.team:
			_check(not m.types.is_empty(), "%s sem tipos" % m.name)
			var pool := Gyms.pool_of(m)
			_check(pool.size() >= m.slots, "%s: repertório menor que os golpes (%d)" % [m.name, pool.size()])
			for mv in pool:
				_check(m.types.has(mv.type), "%s sorteia golpe de outro tipo: %s" % [m.name, mv.id])
				if mv.type == "normal":
					checked_normal += 1
			_check(m.types.has("normal") == (_pool_has(pool, "normal")), "%s: golpe Normal só para quem tem o tipo Normal" % m.name)
	# Regra do Normal com Pokémon sintéticos (nenhuma equipe de Kanto tem Normal): só quem tem o tipo sorteia golpe Normal.
	var plain := Gyms.Member.new()
	plain.types = ["normal", "flying"] as Array[String]
	var rock := Gyms.Member.new()
	rock.types = ["rock", "ground"] as Array[String]
	_check(_pool_has(Gyms.pool_of(plain), "normal") and _pool_has(Gyms.pool_of(plain), "flying") and not _pool_has(Gyms.pool_of(plain), "rock"), "Normal/Voador sorteia só dos dois tipos")
	_check(not _pool_has(Gyms.pool_of(rock), "normal") and _pool_has(Gyms.pool_of(rock), "rock") and _pool_has(Gyms.pool_of(rock), "ground"), "Pedra/Terra nunca sorteia Normal")
	_check(checked_normal == 0, "equipe de Kanto sem o tipo Normal sorteou golpe Normal")
	# Lançamento de verdade: todos os golpes da lista, em todos os níveis, com aviso e dano.
	var body := Node2D.new()
	var bs := GDScript.new()
	bs.source_code = BODY_SRC
	bs.reload()
	body.set_script(bs)
	root.add_child(body)
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	var player := Node2D.new()
	var ps := GDScript.new()
	ps.source_code = PLAYER_SRC
	ps.reload()
	player.set_script(ps)
	player.add_to_group("player")
	root.add_child(player)
	player.global_position = Vector2(200, 0)
	await process_frame
	var member := Gyms.of("viridian_gym").team[4] # Rhydon; o kit sai só aqui para exercitar o sorteio dos tipos (4 golpes)
	member.kit.clear()
	member.slots = 4
	var brain: Node = (load("res://scripts/gym_mon.gd") as GDScript).new()
	body.add_child(brain)
	brain.call("setup", member, 1.0, 1.0, Color.WHITE, 3)
	await process_frame
	var rep: Array = brain.get("moves")
	_check(rep.size() == 4 and (rep[3] as Gyms.Move).rage_only, "o ás sorteia 4 golpes, o último só em fúria")
	var seen := {}
	for m: Gyms.Move in rep:
		_check(not seen.has(m.id), "golpe repetido no repertório: %s" % m.id)
		seen[m.id] = true
	var hz: LegendHazards = brain.get("hazards")
	var casts := 0
	for t: String in all_types:
		for mv: Gyms.Move in Gyms.move_pool[t]:
			for lvl in range(1, 6):
				hz.clear()
				brain.set("_dash_phase", 0)
				var ok: bool = brain.call("_cast", mv, lvl)
				_check(ok, "%s nível %d não lançou" % [mv.id, lvl])
				casts += 1
				if mv.pattern != "dash":
					_check(hz.count > 0, "%s nível %d sem perigo" % [mv.id, lvl])
					for i in hz.count:
						_check(hz.tele[i] >= Gyms.tele_min - 0.001 and hz.dmg[i] > 0.0, "%s nível %d: aviso %.2f dano %.1f" % [mv.id, lvl, hz.tele[i], hz.dmg[i]])
						_check(hz.t[i] <= 0.0 + 0.0001 or hz.t[i] < 0.0, "%s já nasceu em golpe" % mv.id)
				else:
					_check(int(brain.get("_dash_phase")) == 1 and float(brain.get("_dash_windup")) >= Gyms.tele_min - 0.001, "%s: a investida precisa de aviso" % mv.id)
	hz.clear()
	# Aviso não fere: um burst em cima do jogador só fere depois do aviso.
	brain.set("_dash_phase", 0)
	var burst: Gyms.Move = null
	for mv: Gyms.Move in Gyms.move_pool["water"]:
		if mv.id == "hydro-pump":
			burst = mv
	player.global_position = Vector2(0, 0)
	body.global_position = Vector2(-300, 0)
	brain.call("_cast", burst, 3)
	var tele := float(hz.tele[0])
	var frames := int(tele * 60.0) - 6
	for k in frames:
		await physics_frame
	_check(int(player.get("hits")) == 0, "a Hidro Bomba feriu durante o aviso")
	for k in 60:
		await physics_frame
	_check(int(player.get("hits")) >= 1, "a Hidro Bomba não feriu depois do aviso")
	print("GYM_MOVES lançamentos=%d ginásios=%d repertório=%s" % [casts, gyms, rep.map(func(m: Gyms.Move) -> String: return m.id)])
	print("GYM_MOVES_OK" if _fail == "" else "GYM_MOVES_FALHOU " + _fail)
	_done = true
	quit(0 if _fail == "" else 1)


func _pool_has(pool: Array[Gyms.Move], type: String) -> bool:
	for mv in pool:
		if mv.type == type:
			return true
	return false
