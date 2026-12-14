extends SceneTree

## Líderes com kit fixo (plano docs/plans/2026-12-14-lideres-padrao-elite.md), fatia 1: Brock. Confere os dados (kit,
## aviso mínimo, regra), o dano por nível da ficha, as fases por vida e roda cada golpe de topo numa arena.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_kits.gd

const TELE_FLOOR := {"pewter_gym": 0.6}

var _fail := 0
var _host: Node2D
var _player: Node2D
var _queue: Array = []
var _at := -1
var _frames := 0
var _mon: GDScript ## gym_mon.gd carregado em tempo de execução (usa autoloads)
var _brain: Node
var _body: Node2D
var _casts := 0


class Target extends Node2D:
	var slow_t := 0.0
	var down := false
	var dead := false
	var hurts := 0

	func hurt(_a, _b = null, _c = null, _d = null, _e = null, _f = null) -> void:
		hurts += 1

	func confuse(_s: float) -> void:
		pass


class Body extends Node2D:
	var hp := 1000.0
	var max_hp := 1000.0
	var speed := 70.0
	var hold_t := 0.0
	var taken_k := 1.0
	var radius := 14.0
	var side := 1.0

	func play_attack(_a, _b = null, _c = null) -> void:
		pass


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail += 1
		push_error("FALHOU: " + what)


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_start.call_deferred()


func _start() -> void:
	_mon = load("res://scripts/gym_mon.gd")
	Gyms.ensure()
	Engine.physics_ticks_per_second = 240 # 4× mais rápido, com o mesmo passo de 1/60 s
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	for site: String in TELE_FLOOR:
		var g := Gyms.of(site)
		_check(g.rule != null and g.rule.text != "", site + " sem regra")
		for m in g.team:
			_check(m.kit.size() > 0 and m.phases == 2 and m.kit_k > 0.0, m.name + " sem kit")
			var top := 0
			for i in m.kit.size():
				var mv := m.kit[i]
				if mv.cast != Gyms.C_COMBO:
					_check(mv.tele >= float(TELE_FLOOR[site]) - 0.001, "%s %s: aviso %.2f" % [m.name, mv.id, mv.tele])
				if not mv.sub:
					top += 1
					_queue.append([m, i])
			_check(top == (4 if m.ace else 3), "%s: %d golpes" % [m.name, top])
	_check(Gyms.of("cerulean_gym").team[0].kit.is_empty(), "os outros ginásios seguem no sorteio")
	_check(int(_mon.call("leader_stage", Gyms.of("cerulean_gym").team[0])) == -1 and int(_mon.call("skin_stage", Gyms.of("cerulean_gym"))) == -1
			and int(_mon.call("skin_stage", Gyms.of("pewter_gym"))) == int(_mon.get("BROCK")), "só o Brock tem golpes desenhados")
	_check(int(_mon.call("skin_stage", Gyms.league[1])) == 1, "a Liga segue com o shader do integrante")
	_host = Node2D.new()
	root.add_child(_host)
	_player = Target.new()
	_player.add_to_group("player")
	_host.add_child(_player)
	_next()


func _next() -> void:
	if _body != null:
		_body.free()
	_at += 1
	if _at >= _queue.size():
		print("check_gym_kits: %s (%d golpes lançados)" % ["OK" if _fail == 0 else "FALHOU", _casts])
		quit(_fail)
		return
	var m: Gyms.Member = _queue[_at][0]
	_body = Body.new()
	_host.add_child(_body)
	_player.position = Vector2(150, 0)
	_brain = _mon.new()
	_body.add_child(_brain)
	_brain.setup(m, 1.0, 1.0, Color.WHITE, 0)
	_brain.set("_player", _player)
	_brain.set("_rest", 999.0) # só o golpe pedido
	_frames = 0


func _physics_process(_delta: float) -> bool:
	if _brain == null or _at < 0 or _at >= _queue.size():
		return false
	_frames += 1
	var m: Gyms.Member = _queue[_at][0]
	var mv := m.kit[int(_queue[_at][1])]
	if _frames == 2:
		(_player as Target).hurts = 0 # o perigo do golpe anterior já saiu de cena
		_check(_brain.call("_kit_start", int(_queue[_at][1])), "%s %s não lançou" % [m.name, mv.id])
		_casts += 1
	elif _frames == 4:
		_check(int(_brain.get("hazards").get("count")) > 0 or int(_brain.get("_dash_phase")) != 0 or int(_brain.get("op")) != 0 or mv.cast == Gyms.C_COMBO,
			"%s %s sem efeito" % [m.name, mv.id])
		_check((_player as Target).hurts == 0, "%s %s feriu no aviso" % [m.name, mv.id])
		# B1v: todo perigo do Brock tem a skin desenhada dele (faixa do líder) e a pista da investida é só desenho (dano 0)
		var hz: LegendHazards = _brain.get("hazards")
		var lo := LegendHazards.SK_E4_0 + LegendHazards.E4_PER_STAGE * int(_mon.get("BROCK"))
		for h in hz.count:
			_check(hz.skin[h] >= lo and hz.skin[h] < lo + LegendHazards.E4_PER_STAGE, "%s %s: perigo sem a skin do líder" % [m.name, mv.id])
			if int(_brain.get("_dash_phase")) != 0 or mv.cast == Gyms.C_CHANNEL:
				_check(hz.dmg[h] == 0.0, "%s %s: a pista ou o canal desenhado não pode ferir" % [m.name, mv.id])
		_check(hz.echo > 0.0 and bool(_brain.get("_drawn")), "%s: sem eco nem poses" % m.name)
	elif _frames == 420:
		if mv.cast == Gyms.C_CHANNEL:
			_check(int(_brain.get("channels_done")) == 1, "%s: canal não completou" % mv.id)
		if mv.recover > 0.0:
			_check(not bool(_brain.call("exposed")) and (_body as Body).taken_k == 1.0, "%s: Exposto não terminou" % mv.id)
		if _at == 0:
			(_body as Body).hp = 400.0
			_brain.call("_update_phase")
			_check(int(_brain.get("phase")) == 2, "fase 2 abaixo da metade")
		(_player as Target).hurts = 0
		_next()
	return false
