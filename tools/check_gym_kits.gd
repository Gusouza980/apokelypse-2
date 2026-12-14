extends SceneTree

## Líderes com kit fixo (plano docs/plans/2026-12-14-lideres-padrao-elite.md): de Brock a Sabrina. Confere os dados (kit,
## aviso mínimo, regra), o dano por nível da ficha, as fases por vida e roda cada golpe de topo numa arena, com a skin
## desenhada do líder (o lugar dele em GymMon.LEADER_STAGE) em todo perigo.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_kits.gd

## Por ginásio com kit: aviso mínimo, fases, golpes de topo (equipe, ás).
const KITS := {"pewter_gym": [0.6, 2, 3, 4], "cerulean_gym": [0.55, 2, 3, 4], "vermilion_gym": [0.55, 2, 3, 4], "celadon_gym": [0.5, 2, 3, 4], "fuchsia_gym": [0.5, 2, 3, 4], "saffron_gym": [0.45, 3, 4, 5], "cinnabar_gym": [0.45, 3, 4, 5]}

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
var _skin_count := {} ## 1ª skin da faixa do líder -> quantas skins a tabela dele tem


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
	for site: String in KITS:
		var spec: Array = KITS[site]
		var g := Gyms.of(site)
		_check(g.rule != null and g.rule.text != "", site + " sem regra")
		for m in g.team:
			_check(m.kit.size() > 0 and m.phases == int(spec[1]) and m.kit_k > 0.0, m.name + " sem kit")
			var top := 0
			for i in m.kit.size():
				var mv := m.kit[i]
				if mv.cast != Gyms.C_COMBO:
					_check(mv.tele >= float(spec[0]) - 0.001, "%s %s: aviso %.2f" % [m.name, mv.id, mv.tele])
				if not mv.sub:
					top += 1
					_queue.append([m, i])
			_check(top == int(spec[3] if m.ace else spec[2]), "%s: %d golpes" % [m.name, top])
	_check(Gyms.of("viridian_gym").team[0].kit.is_empty(), "os outros ginásios seguem no sorteio")
	# Cada líder com kit tem o seu lugar nas tabelas dos golpes desenhados (skins, shader, atlas); os outros, nenhum.
	var stages: Dictionary = _mon.get("LEADER_STAGE")
	var used := {}
	for site: String in KITS:
		var st := int(_mon.call("skin_stage", Gyms.of(site)))
		_check(stages.has(site) and st == int(stages[site]) and st >= Gyms.league.size() and not used.has(st), site + " sem lugar próprio de líder")
		used[st] = true
		_check(st < LegendHazardArt.ELITE_SHADERS.size() and st < LegendHazardArt.ELITE_ATLAS.size() and st < (_mon.get("E4_SKINS") as Array).size()
				and st < (_mon.get("E4_DRAWN") as Array).size(), site + " sem shader, atlas ou tabela de skins")
		for m in Gyms.of(site).team:
			_check(int(_mon.call("leader_stage", m)) == st, m.name + " fora do lugar do líder")
		var top_skin := 0
		for n: int in ((_mon.get("E4_SKINS") as Array)[st] as Dictionary).values():
			top_skin = maxi(top_skin, n + 1)
		_skin_count[LegendHazards.SK_E4_0 + LegendHazards.E4_PER_STAGE * st] = top_skin
	_check(int(_mon.call("leader_stage", Gyms.of("viridian_gym").team[0])) == -1 and int(_mon.call("skin_stage", Gyms.of("viridian_gym"))) == -1,
			"ginásio sem kit segue com o visual por tipo")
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
	_brain.set("_rest", 999.0) # só o golpe pedido: o fim do golpe repõe a pausa do kit, e o sorteio seguinte mudaria o estado medido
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
		# B1v: todo perigo tem a skin desenhada do líder dele (a faixa do lugar em LEADER_STAGE) e a pista da investida e o
		# círculo do canal são só desenho (dano 0)
		var hz: LegendHazards = _brain.get("hazards")
		var lo := LegendHazards.SK_E4_0 + LegendHazards.E4_PER_STAGE * int(_mon.call("leader_stage", m))
		for h in hz.count:
			_check(hz.skin[h] >= lo and hz.skin[h] < lo + LegendHazards.E4_PER_STAGE, "%s %s: perigo sem a skin do líder" % [m.name, mv.id])
			_check(hz.skin[h] - lo < int(_skin_count.get(lo, 0)), "%s %s: skin fora da tabela do líder" % [m.name, mv.id])
			if int(_brain.get("_dash_phase")) != 0 or mv.cast == Gyms.C_CHANNEL:
				_check(hz.dmg[h] == 0.0, "%s %s: a pista ou o canal desenhado não pode ferir" % [m.name, mv.id])
		_check(hz.echo > 0.0 and bool(_brain.get("_drawn")), "%s: sem eco nem poses" % m.name)
		# K1v: o golpe repetido pelo clone de fumaça (GymMon.mimic, arena de Veneno) sai com o mesmo desenho do verdadeiro,
		# nascendo no clone: mesma skin, mesma altura do corpo (`thick`) e, no Lodo, a distância até o clone (`reach`).
		if int(_mon.call("leader_stage", m)) == int(_mon.get("KOGA")) and mv.pattern != "" and mv.pattern != "dash":
			var real := hz.count
			var from := Vector2(-180.0, 90.0)
			_brain.call("mimic", from, mv, 0.5, Color.RED)
			_check(hz.count == real * 2 or mv.leave != Gyms.LEAVE_NONE, "%s: o clone não repetiu (%d de %d)" % [mv.id, hz.count - real, real])
			for h in range(real, hz.count):
				var twin := h - real
				_check(hz.skin[h] == hz.skin[twin] and hz.kind[h] == hz.kind[twin], "%s: o clone usa outro desenho" % mv.id)
				if hz.kind[h] == LegendHazards.LINE or mv.id == "sludge":
					_check(is_equal_approx(hz.thick[h], hz.thick[twin]) and hz.thick[h] > 0.0, "%s: o desenho do clone não nasce no corpo dele" % mv.id)
				if mv.id == "sludge":
					_check(absf(hz.reach[h] - hz.pos[h].distance_to(from + Vector2(0.0, 14.0))) < 0.5, "sludge: o lodo do clone não sai do clone")
		# Sa1v: o golpe repetido pelas imagens do Espelho (GymMon.mimic) sai com o mesmo desenho do verdadeiro, nascendo na
		# imagem: mesma skin, mesma altura de onde sai (`thick`) e, nos círculos, a distância até a imagem (`reach`).
		if int(_mon.call("leader_stage", m)) == int(_mon.get("SABRINA")) and mv.pattern != "" and mv.pattern != "dash":
			var real := hz.count
			var from := Vector2(-180.0, 90.0)
			_brain.call("mimic", from, mv, 0.5, Color.RED)
			_check(hz.count == real * 2, "%s: a imagem não repetiu (%d de %d)" % [mv.id, hz.count - real, real])
			for h in range(real, hz.count):
				var twin := h - real
				_check(hz.skin[h] == hz.skin[twin] and hz.kind[h] == hz.kind[twin], "%s: a imagem usa outro desenho" % mv.id)
				_check(is_equal_approx(hz.thick[h], hz.thick[twin]) and hz.thick[h] > 0.0, "%s: o desenho da imagem não nasce no corpo dela" % mv.id)
				if hz.kind[h] == LegendHazards.CIRCLE:
					_check(absf(hz.reach[h] - hz.pos[h].distance_to(from)) < 0.5, "%s: o golpe da imagem não sai da imagem" % mv.id)
		if int(_mon.call("leader_stage", m)) == int(_mon.get("SABRINA")) and (mv.cast == Gyms.C_BLINK or mv.cast == Gyms.C_MIRROR):
			# o corpo que se desmancha e as molduras do Espelho são só desenho
			var deco := 0
			for h in hz.count:
				if hz.kind[h] == LegendHazards.CIRCLE:
					deco += 1
					_check(hz.dmg[h] == 0.0, "%s: o círculo desenhado não pode ferir" % mv.id)
			_check(deco == (1 if mv.cast == Gyms.C_BLINK else 2), "%s: %d círculos desenhados" % [mv.id, deco])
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
