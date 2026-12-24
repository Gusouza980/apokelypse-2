extends SceneTree

## Bruno com kit fixo, fatia E2 (plano docs/plans/2026-12-12-elite-quatro-ataques.md §3.5, §4.2, §5.2 e §7 E2), com os
## Pokémon de produção (data/elite_four.json). Confere: regra Ritmo (cada combo tem 2 a 4 tempos, os pontos acendem no
## instante em que o passo começa a ferir, o último é o finalizador e sempre vem Exposto); Queda do Chute Alto (errou =
## Exposto de 1,8 s e 3% da vida; acertou = 0,6 s, sem perda; também no fim da Rasteira); Constrição em volta do corpo com
## a abertura girando 0,9 rad/s; agarrão da Submissão (puxa 120 px); Cavar (visível na entrada, depois some, sem dano
## recebido e fora das consultas do Combat, rachadura que persegue a 170 px/s, volta na saída); Tumba de Rochas (vão do
## lado oposto ao Onix, pedras dentro da cela); Terremoto (3 anéis, aberturas alternadas); Sequência Mach (3 investidas,
## socos r 48/48/70 na ponta, corrida sem dano); Socos Elementais (fogo, gelo, trovão); Contra-Ataque (guarda × 0,5 e
## pulso avisado desde o início); Cauda de Ferro (empurra); Pedras Furtivas (recolocadas na fase nova, trocam as antigas);
## Arremesso Sísmico (vórtice no corpo); Fortalecer (+15% até 3, interrompível); Mil Punhos (marcas no tempo certo dentro
## do combo); Chute Elástico (tesoura ±0,35 rad); Chute Giratório em dois cones (meia-lua na frente e calcanhar de volta
## atrás, §17), eco dos perigos (0,45 s de desenho sem dano, só no Bruno) e direção dos círculos; kits e ids (§5.2, sem repetição), aviso ≥ 0,3 s sem ferir, fases e
## fúria, pior caso ≤ 48 perigos e mesma seed = mesma sequência.
## Uso: tools/run_checks.sh elite_four_bruno (passo fixo)
## O GymMon é carregado em tempo de execução (usa autoloads): `g` fica sem tipo; GymMon.OP_*: 0 parado, 1 salto/cavar,
## 3 guarda, 4 canal, 5 Exposto.

const DT := 1.0 / 60.0
const KITS := {
	0: ["rock-tomb", "dig", "iron-tail", "earthquake"],
	1: ["mach-combo", "elemental-punch", "counter", "dynamic-punch"],
	2: ["hi-jump-kick", "rolling-kick", "stretch-kick", "low-kick"],
	3: ["stealth-rock", "bind", "rock-slide", "fault-line"],
	4: ["cross-chop", "four-arms", "seismic-toss", "bulk-up", "thousand-fists"],
}

class FakePlayer extends Node2D:
	var hits := 0
	var taken := 0.0
	var slow_t := 0.0
	var conf_t := 0.0
	var down := false
	func hurt(amount: float, _n: String = "", _c: int = 0, _t: int = -1, _tb: int = -1, _tf: float = 0.0) -> void:
		hits += 1
		taken += amount
	func confuse(secs: float) -> void:
		conf_t = maxf(conf_t, secs)

class FakeBody extends Node2D:
	var hp := 10000.0
	var max_hp := 10000.0
	var hold_t := 0.0
	var taken_k := 1.0
	var speed := 60.0
	var radius := 24.0
	var side := 1

var _fail := false
var _holder: Node2D
var _pl: FakePlayer
var _bruno: Gyms.Gym


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail = true
		push_error("FALHOU: " + msg)


## Cérebro novo do Pokémon `j` do Bruno, parado (`_rest` alto), com o jogador falso e a arena centrada na origem.
func _brain(j: int) -> Node:
	var body := FakeBody.new()
	_holder.add_child(body)
	body.position = Vector2(0, -150)
	var m: Gyms.Member = _bruno.team[j]
	body.max_hp = m.hp
	body.hp = m.hp
	var g: Node = (load("res://scripts/gym_mon.gd") as GDScript).new()
	body.add_child(g)
	g.setup(m, 1.4, 1.0, Color.WHITE, -1)
	g._player = _pl
	g._prev_p = _pl.global_position
	g._ctx.center = Vector2.ZERO
	g._ctx.arena_r = 388.0
	g._rest = 1.0e9
	return g


func _ix(g: Node, id: String) -> int:
	for i in g.moves.size():
		if g.moves[i].id == id:
			return i
	return -1


## Quadros do aviso de `mv` (até o 1º passo que pode ferir), lidos dos dados: nesse intervalo nada pode acertar.
func _warn_frames(g: Node, mv: Gyms.Move) -> int:
	var lvl := Gyms.lvl_dmg.size()
	var s: float = g._tele_of(mv, lvl)
	if mv.cast == Gyms.C_COMBO:
		s = INF
		for k in mv.steps_use.size():
			s = minf(s, mv.steps_at[k] + g._tele_of(g.moves[mv.steps_use[k]], lvl))
	elif mv.cast == Gyms.C_STRIKES:
		s *= 0.85 # HazardCasts.OP_STRIKE
	return floori(s * 60.0) - 1


func _tick(g: Node, n: int) -> void:
	for _i in n:
		g._physics_process(DT)
		g.hazards._physics_process(DT)
		var b := g.body as FakeBody
		b.hold_t = maxf(0.0, b.hold_t - DT)
		_pl.slow_t = maxf(0.0, _pl.slow_t - DT)
		_pl.conf_t = maxf(0.0, _pl.conf_t - DT)


func _idle(g: Node) -> void:
	g.hazards.clear()
	g._ctx.tl.clear()
	g.op = 0
	g._busy_t = 0.0
	g._cur = -1
	g._dash_phase = 0
	(g.body as FakeBody).taken_k = 1.0
	(g.body as FakeBody).hold_t = 0.0
	g.body.visible = true
	g.body.position = Vector2(0, -150)


func _free(g: Node) -> void:
	g.hazards.clear()
	g.body.queue_free()


func _reset_player(at := Vector2(40, 60)) -> void:
	_pl.position = at
	_pl.hits = 0
	_pl.taken = 0.0
	_pl.slow_t = 0.0
	_pl.conf_t = 0.0


## Perde barras até a fase `ph` (1 a 3): vida logo abaixo do limite da barra.
func _to_phase(g: Node, ph: int) -> void:
	var b := g.body as FakeBody
	b.hp = b.max_hp * (1.0 - float(ph - 1) / 3.0) - 1.0
	g._update_bars()


## Perigos que ainda avisam ou ferem (sem os que só ecoam: o desenho que fica depois do golpe, §17).
func _live(g: Node) -> int:
	var n := 0
	for h in g.hazards.count:
		if g.hazards.t[h] < g.hazards.tele[h] + g.hazards.act[h]:
			n += 1
	return n


## Algum perigo com dano acabou de começar a ferir (até 3 quadros)?
func _fresh_strike(g: Node) -> bool:
	var hz: LegendHazards = g.hazards
	for h in hz.count:
		if hz.dmg[h] > 0.0 and hz.active(h) and hz.t[h] - hz.tele[h] < 3.0 * DT:
			return true
	return false


func _run() -> void:
	await process_frame
	var cfg := root.get_node("RunConfig")
	cfg.set("mode", "normal")
	root.get_node("Rng").set("fixed_seed", 7)
	root.get_node("Rng").call("begin_run") # o autoload já sorteou a semente antes deste ponto
	Gyms.ensure()
	_bruno = Gyms.league[1]
	_holder = Node2D.new()
	root.add_child(_holder)
	_pl = FakePlayer.new()
	_pl.add_to_group("player")
	_holder.add_child(_pl)
	_reset_player()

	# 1) Dados: regra Ritmo, kits do §5.2, sem sorteio, sem repetição, aviso mínimo, canal sem Exposto, combos de 2 a 4
	# tempos sempre com Exposto.
	var rule := _bruno.rule
	_check(rule != null and rule.id == "rhythm" and rule.name == "Ritmo" and rule.beat_pips and rule.text != "", "regra Ritmo")
	_check(Gyms.kit_repeats(_bruno).is_empty(), "ids repetidos no Bruno: %s" % str(Gyms.kit_repeats(_bruno)))
	for j in _bruno.team.size():
		var m: Gyms.Member = _bruno.team[j]
		_check(m.rule == rule and m.slots == 0 and is_equal_approx(m.dmg, 8.0) and is_equal_approx(m.every, 2.3), "%s: regra, dmg 8, every 2,3 e sem slots" % m.name)
		var top := PackedStringArray()
		var p1 := 0
		var later := 0
		var rage := 0
		for mv in m.kit:
			_check(maxf(Gyms.league_tele_min, mv.tele) >= 0.3 and (mv.cast == Gyms.C_COMBO or mv.tele >= 0.3), "%s/%s aviso curto" % [m.name, mv.id])
			_check(mv.cast != Gyms.C_CHANNEL or mv.recover == 0.0, "%s/%s canal com Exposto" % [m.name, mv.id])
			if mv.sub:
				continue
			top.append(mv.id)
			if mv.cast == Gyms.C_COMBO:
				_check(mv.steps_use.size() >= 2 and mv.steps_use.size() <= 4 and mv.recover > 0.0, "%s/%s: combo de 2 a 4 tempos com Exposto" % [m.name, mv.id])
			if mv.rage:
				rage += 1
			elif mv.phase == 1 and not mv.opener:
				p1 += 1
			elif mv.phase > 1:
				later += 1
		_check(top == PackedStringArray(KITS[j]), "%s: kit %s" % [m.name, str(top)])
		_check(p1 >= 3 and later >= 1, "%s: %d golpes na fase 1 e %d depois" % [m.name, p1, later])
		_check(rage == (1 if m.ace else 0), "%s: golpe de fúria só no ás" % m.name)
	for li in range(2, Gyms.league.size()): # Agatha tem kit desde o E3 e Lance desde o E4: nenhum sorteio na Liga
		for m in Gyms.league[li].team:
			_check(not m.kit.is_empty() and m.slots == 0, "%s/%s sem kit ou com sorteio" % [Gyms.league[li].leader, m.name])

	# 2) Ritmo: em cada combo, os pontos acendem quando o passo começa a ferir (±1 quadro), o último é o finalizador e
	# depois vem o Exposto (× 1,25).
	for j in _bruno.team.size():
		var g: Node = _brain(j)
		_to_phase(g, 3)
		for i in g.moves.size():
			var mv: Gyms.Move = g.moves[i]
			if mv.sub or mv.cast != Gyms.C_COMBO:
				continue
			_idle(g)
			g.angry = mv.rage
			_reset_player(Vector2(60, 90))
			_check(g._kit_start(i), "%s não saiu" % mv.id)
			_check(g.beat_n == mv.steps_use.size() and g.beat_big == g.beat_n - 1 and g.beat_lit == 0, "%s: %d tempos, finalizador %d" % [mv.id, g.beat_n, g.beat_big])
			var lvl := Gyms.lvl_dmg.size()
			for s in g.beat_n:
				var sub: Gyms.Move = g.moves[mv.steps_use[s]]
				var want: float = mv.steps_at[s] + g._tele_of(sub, lvl) + (sub.act if sub.cast == Gyms.C_DASH and sub.r > 0.0 else 0.0)
				_check(is_equal_approx(g.beat_at[s], want), "%s: tempo %d em %.2f s (quer %.2f)" % [mv.id, s, g.beat_at[s], want])
			var lit_f := PackedInt32Array()
			var fresh := PackedInt32Array()
			var exposed_f := -1
			var lit_at_exposed := -1
			var limit := int((g._busy_t + 0.5) / DT)
			for f in range(1, limit):
				var before: int = g.beat_lit
				_pl.position = Vector2(60, 90) # parado: todo passo encontra o jogador onde ele está
				_tick(g, 1)
				# O perigo do passo começa a ferir no quadro do ponto ou no seguinte (o tempo dele é float32).
				if fresh.size() > 0 and fresh[fresh.size() - 1] == 0 and f == lit_f[lit_f.size() - 1] + 1 and _fresh_strike(g):
					fresh[fresh.size() - 1] = 1
				if g.beat_lit > before:
					lit_f.append(f)
					fresh.append(1 if _fresh_strike(g) else 0)
				if g.op == 5 and exposed_f < 0:
					exposed_f = f
					lit_at_exposed = g.beat_lit
					g._rest = 1.0e9 # nada de golpe novo depois do Exposto
					_check(is_equal_approx((g.body as FakeBody).taken_k, Gyms.exposed_k), "%s: Exposto × 1,25" % mv.id)
			_check(lit_f.size() == g.beat_n or (lit_at_exposed == g.beat_n), "%s: %d de %d pontos acesos" % [mv.id, lit_f.size(), g.beat_n])
			for s in mini(lit_f.size(), g.beat_n):
				var want_f := int(ceil((g.beat_at[s] - 0.0001) / DT))
				_check(absi(lit_f[s] - want_f) <= 1, "%s: ponto %d acendeu no quadro %d (quer %d)" % [mv.id, s, lit_f[s], want_f])
				_check(fresh[s] == 1, "%s: ponto %d acendeu sem golpe começando a ferir" % [mv.id, s])
			_check(exposed_f > 0 and lit_at_exposed == g.beat_n, "%s: o finalizador deixa Exposto (quadro %d, %d acesos)" % [mv.id, exposed_f, lit_at_exposed])
			print("BRUNO ritmo %s: tempos %s, acesos nos quadros %s, Exposto no %d" % [mv.id, str(Array(g.beat_at.slice(0, g.beat_n))), str(lit_f), exposed_f])
			for f in 200:
				if g.op != 5:
					break
				_tick(g, 1)
			_check(g.op == 0 and g.beat_n == 0, "%s: os pontos somem no fim do Exposto" % mv.id)
		g.angry = false
		_free(g)

	# 3) Hitmonlee: Chute Alto que erra = Queda (Exposto 1,8 s, 3% da vida); que acerta = 0,6 s sem perda. Na Rasteira, o
	# Chute Alto do fim também cai quando erra.
	var g: Node = _brain(2)
	var body := g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 0))
	var hp0 := body.hp
	g._kit_start(_ix(g, "hi-jump-kick"))
	_tick(g, 26) # a sombra travou (0,25 s antes do pouso)
	_pl.position = Vector2(320, 200)
	var rec_f := 0
	var was_fallen := false
	for f in 200:
		_tick(g, 1)
		if g.op == 5:
			rec_f += 1
			was_fallen = was_fallen or g.fallen
	_check(g.falls == 1 and was_fallen and absi(rec_f - 108) <= 2, "Chute Alto errou: Queda de 1,8 s (%d quadros, quedas %d)" % [rec_f, g.falls])
	_check(is_equal_approx(body.hp, hp0 - body.max_hp * 0.03), "Queda: 3%% da vida (%.0f → %.0f)" % [hp0, body.hp])
	_check(not g.fallen, "levanta depois da Queda")
	_idle(g)
	_reset_player(Vector2(60, 0))
	hp0 = body.hp
	g._kit_start(_ix(g, "hi-jump-kick"))
	rec_f = 0
	for f in 150: # antes de o cérebro lançar o golpe seguinte (aviso + Exposto + descanso)
		_tick(g, 1)
		if g.op == 5:
			rec_f += 1
	_check(_pl.hits == 1 and g.falls == 1 and absi(rec_f - 36) <= 2 and body.hp == hp0, "Chute Alto acertou: Exposto 0,6 s, sem perda (%d acertos, %d quadros)" % [_pl.hits, rec_f])
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(40, 0))
	g._kit_start(_ix(g, "low-kick"))
	_tick(g, 70) # o Chute Alto saiu aos 0,7 s e a sombra travou aos 1,1 s
	_pl.position = Vector2(-320, 200)
	rec_f = 0
	for f in 260:
		_pl.position = Vector2(-320, 200)
		_tick(g, 1)
		if g.op == 5:
			rec_f += 1
	_check(g.falls == 2 and absi(rec_f - 108) <= 2, "Rasteira: o Chute Alto que erra também cai (%d quadros, quedas %d)" % [rec_f, g.falls])
	# Chute Elástico: tesoura (±0,35 rad do jogador, depois o centro), a mira segue com o desvio até travar.
	_idle(g)
	_reset_player(Vector2(0, 150))
	g._kit_start(_ix(g, "stretch-kick"))
	_tick(g, 20)
	var axis: float = (_pl.position - (body.position - Vector2(0, 14))).angle()
	var off_l: float = angle_difference(axis, g.hazards.dir[0].angle())
	_check(absf(absf(off_l) - 0.35) < 0.03, "Chute Elástico: o primeiro chute a 0,35 rad do jogador (%.2f)" % off_l)
	_tick(g, 10) # 0,5 s: o segundo já saiu
	var has_other := false
	for h in g.hazards.count:
		var o := angle_difference(axis, g.hazards.dir[h].angle())
		has_other = has_other or (g.hazards.kind[h] == LegendHazards.LINE and absf(absf(o) - 0.35) < 0.03 and signf(o) == -signf(off_l))
	_tick(g, 30) # 1,0 s: só o do centro
	var has_center := false
	for h in g.hazards.count:
		has_center = has_center or (g.hazards.kind[h] == LegendHazards.LINE and absf(angle_difference(axis, g.hazards.dir[h].angle())) < 0.03)
	_check(has_center and has_other, "Chute Elástico: o segundo do outro lado e o terceiro no centro")
	_free(g)

	# 4) Onix 2: Constrição em volta do corpo, de 260 a 90, com a abertura girando 0,9 rad/s; Pedras Furtivas recolocadas.
	g = _brain(3)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 50))
	g._kit_start(_ix(g, "bind"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.RING and g.hazards.pos[0] == body.position and is_equal_approx(g.hazards.ring0[0], 260.0) and is_equal_approx(g.hazards.reach[0], 90.0), "Constrição: anel 260 → 90 em volta do corpo")
	_tick(g, 60)
	var ga: float = g.hazards.gap_a[0]
	_tick(g, 30)
	_check(absf(angle_difference(ga, g.hazards.gap_a[0]) - 0.45) < 0.02, "Constrição: a abertura gira 0,9 rad/s (%.3f em 0,5 s)" % angle_difference(ga, g.hazards.gap_a[0]))
	_idle(g)
	for f in 30:
		var k: int = g._pick_kit()
		_check(k >= 0, "sem golpe na fase 1")
		g._last = k
	var sr := _ix(g, "stealth-rock")
	_reset_player(Vector2(0, 60))
	g._kit_start(sr)
	_check(g.hazards.count == 5 and (g.hazards.flags[0] & LegendHazards.F_ZONE) != 0 and is_equal_approx(g.hazards.act[0], 9.0), "Pedras Furtivas: 5 minas de 9 s")
	_tick(g, 60)
	_to_phase(g, 2)
	_check(g._pick_kit() == sr, "Pedras Furtivas abrem a fase 2")
	g._kit_start(sr)
	_tick(g, 2)
	_check(_live(g) == 5, "Pedras Furtivas novas trocam as antigas (%d)" % _live(g)) # as antigas só ecoam (§17)
	_to_phase(g, 3)
	_check(g._pick_kit() == sr, "Pedras Furtivas abrem a fase 3")
	var again := 0
	for f in 40:
		var k: int = g._pick_kit()
		again += 1 if k == sr else 0
		g._last = k
	_check(again < 40, "Pedras Furtivas não ficam presas na abertura")
	# Fenda Sísmica: 4 fendas do corpo, uma a cada 0,3 s, e o Cavar aos 1,6 s.
	_idle(g)
	_reset_player(Vector2(0, 120))
	g._kit_start(_ix(g, "fault-line"))
	_check(g.hazards.count == 4 and g.hazards.kind[0] == LegendHazards.LINE and g.hazards.pos[0] == body.position, "Fenda Sísmica: 4 fendas do corpo")
	_tick(g, 97)
	_check(g.op == 1 and g.moves[_ix(g, "fault-line-dig")].cast == Gyms.C_BURROW, "Fenda Sísmica: Cavar aos 1,6 s")
	_free(g)

	# 5) Machamp: agarrão da Submissão (puxa 120 px para ele); Arremesso Sísmico (vórtice no corpo); Fortalecer; Mil Punhos.
	g = _brain(4)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "four-arms"))
	var grabbed := false
	for f in 130:
		var before := _pl.position
		_tick(g, 1)
		if _pl.position.distance_to(before) > 100.0:
			grabbed = true
			_check(is_equal_approx(_pl.position.distance_to(before), 120.0) and _pl.position.distance_to(body.position) < before.distance_to(body.position), "agarrão puxa 120 px para o Machamp")
	_check(grabbed and _pl.hits == 4, "Quatro Braços: 4 acertos e o agarrão no fim (%d)" % _pl.hits)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "seismic-toss"))
	_check(g.hazards.count == 1 and g.hazards.pos[0] == body.position and (g.hazards.flags[0] & LegendHazards.F_PULL) != 0 and is_equal_approx(g.hazards.rad[0], 170.0), "Arremesso Sísmico: vórtice r 170 no corpo")
	var d0 := _pl.position.distance_to(body.position)
	_tick(g, 70)
	_check(_pl.position.distance_to(body.position) < d0 - 10.0, "o vórtice puxa para o corpo (%.0f → %.0f)" % [d0, _pl.position.distance_to(body.position)])
	_idle(g)
	_to_phase(g, 2)
	var bu := _ix(g, "bulk-up")
	for n in 4:
		_idle(g)
		g._kit_start(bu)
		_check(g.op == 4, "Fortalecer é canal")
		_tick(g, 100)
	_check(g.buff_stacks == 3 and is_equal_approx(g._buff_dmg, 1.45), "Fortalecer: +15%% até 3 (%d, %.2f)" % [g.buff_stacks, g._buff_dmg])
	_idle(g)
	var hp1 := body.hp
	g._kit_start(bu)
	_tick(g, 20)
	for n in 5:
		body.hp -= body.max_hp * 0.0101
		_tick(g, 4)
	_check(g.channels_broken == 1 and g.op == 0, "Fortalecer interrompido com 5% de dano")
	body.hp = hp1
	_idle(g)
	g.angry = true
	_reset_player(Vector2(100, 60))
	g._kit_start(_ix(g, "thousand-fists"))
	var mark_f := PackedInt32Array()
	var marks := 0
	for f in range(1, 200):
		_tick(g, 1)
		var now := 0
		for h in g.hazards.count:
			if g.hazards.kind[h] == LegendHazards.CIRCLE and is_equal_approx(g.hazards.rad[h], 70.0):
				now += 1
		if now > marks:
			mark_f.append(f)
		marks = now
	_check(mark_f.size() == 3 and absi(mark_f[0] - 54) <= 1 and absi(mark_f[1] - 90) <= 1 and absi(mark_f[2] - 126) <= 1, "Mil Punhos: marcas aos 0,9 / 1,5 / 2,1 s (%s)" % str(mark_f))
	g.angry = false
	_free(g)

	# 6) Onix: Cavar (entrada visível, some sem ser alvo, rachadura a 170 px/s, volta na saída e fica Exposto); Tumba de
	# Rochas; Cauda de Ferro; Terremoto.
	g = _brain(0)
	body = g.body as FakeBody
	var combat := root.get_node("Combat")
	combat.call("register", body)
	_idle(g)
	_reset_player(Vector2(0, 120))
	g._kit_start(_ix(g, "dig"))
	_tick(g, 20)
	_check(body.visible and body.taken_k == 1.0 and int(combat.call("first_in_circle", body.position, 8.0)) != -1, "Cavar: visível na entrada (0,5 s)")
	_tick(g, 20)
	_check(not body.visible and body.taken_k == 0.0 and int(combat.call("first_in_circle", body.position, 8.0)) == -1, "Cavar: some, sem dano recebido e fora da mira dos tiros")
	_tick(g, 40) # 80 quadros: 1,33 s de perseguição, a 170 px/s
	var chased: float = g.hazards.pos[0].distance_to(Vector2(0, -150))
	_check(chased > 200.0 and chased < 232.0 and g.dig_n >= 3, "Cavar: a rachadura persegue a 170 px/s (%.0f px, %d pontos)" % [chased, g.dig_n])
	_tick(g, 30) # sai aos 1,75 s (105 quadros)
	_check(body.visible and body.taken_k == 1.0 and body.position.distance_to(g.hazards.pos[0]) < 1.0 and int(combat.call("first_in_circle", body.position, 8.0)) != -1, "Cavar: volta na saída")
	_tick(g, 20)
	_check(_pl.hits == 1 and g.op == 5, "Cavar: a saída acerta e ele fica Exposto")
	combat.call("unregister", body)
	_idle(g)
	_reset_player(Vector2(60, 40))
	g._kit_start(_ix(g, "rock-tomb"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.RING and g.hazards.pos[0] == _pl.position and is_equal_approx(g.hazards.ring0[0], 120.0), "Tumba de Rochas: cela r 120 no jogador")
	var away: float = (_pl.position - body.position).angle()
	_check(absf(angle_difference(g.hazards.gap_a[0], away)) < 0.01, "Tumba de Rochas: vão do lado oposto ao Onix")
	var cage_at: Vector2 = g.hazards.pos[0]
	_pl.position = Vector2(200, 200)
	_tick(g, 40)
	var rocks := 0
	for h in g.hazards.count:
		if g.hazards.kind[h] == LegendHazards.CIRCLE:
			rocks += 1
			_check(g.hazards.pos[h].distance_to(cage_at) <= 80.01, "pedra fora da cela (%.0f)" % g.hazards.pos[h].distance_to(cage_at))
	_check(rocks == 4, "Tumba de Rochas: 4 pedras (%d)" % rocks)
	_idle(g)
	_reset_player(Vector2(0, -60))
	g._kit_start(_ix(g, "iron-tail"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.CONE and (g.hazards.flags[0] & LegendHazards.F_PULL) != 0 and g.hazards.thick[0] == -140.0, "Cauda de Ferro: cone que empurra")
	var c0 := _pl.position.distance_to(body.position)
	_tick(g, 60)
	_check(_pl.position.distance_to(body.position) > c0 + 1.0, "Cauda de Ferro empurrou")
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "earthquake"))
	var first_gap: float = angle_difference((_pl.position - g.hazards.pos[0]).angle(), g.hazards.gap_a[0])
	var gaps := PackedFloat32Array([first_gap])
	_tick(g, 80)
	for h in g.hazards.count:
		if h > 0:
			gaps.append(angle_difference((_pl.position - g.hazards.pos[h]).angle(), g.hazards.gap_a[h]))
	_check(g.hazards.count == 3 and absf(absf(gaps[0]) - 0.45) < 0.01, "Terremoto: 3 anéis com a abertura a 0,45 rad (%s)" % str(gaps))
	if gaps.size() == 3:
		var alt := signf(gaps[0]) != signf(gaps[1]) and signf(gaps[0]) == signf(gaps[2])
		var alt2 := signf(gaps[0]) != signf(gaps[2]) and signf(gaps[0]) == signf(gaps[1])
		_check(alt or alt2, "Terremoto: aberturas alternadas (%s)" % str(gaps))
	_free(g)

	# 7) Hitmonchan: Sequência Mach (3 investidas, socos r 48/48/70 na ponta, a corrida não fere); Socos Elementais;
	# Contra-Ataque.
	g = _brain(1)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 150))
	var dz: int = g.dashes
	g._kit_start(_ix(g, "mach-combo"))
	var punch_r := {}
	for f in 160:
		_tick(g, 1)
		if g._dash_phase != 0:
			_check(g._dash_dmg == 0.0, "Sequência Mach: a corrida não fere")
		for h in g.hazards.count:
			if g.hazards.tag[h] != 0 and g.hazards.kind[h] == LegendHazards.CIRCLE:
				punch_r[g.hazards.tag[h]] = g.hazards.rad[h]
	var radii: Array = punch_r.values()
	_check(g.dashes == dz + 3 and radii.size() == 3 and radii.count(48.0) == 2 and radii.count(70.0) == 1, "Sequência Mach: 3 investidas com socos %s" % str(radii))
	_check(_pl.hits >= 1, "Sequência Mach: os socos acertam (%d)" % _pl.hits)
	_idle(g)
	_reset_player(Vector2(0, 100))
	var el := _ix(g, "elemental-punch")
	g._kit_start(el)
	var fire_pool := false
	for h in g.hazards.count:
		fire_pool = fire_pool or ((g.hazards.flags[h] & LegendHazards.F_ZONE) != 0 and g.hazards.dmg[h] > 0.0 and is_equal_approx(g.hazards.rad[h], 40.0) and is_equal_approx(g.hazards.act[h], 2.5))
	_check(g.hazards.count == 2 and fire_pool, "Socos Elementais: fogo deixa poça (r 40, 2,5 s)")
	_idle(g)
	g._kit_start(el)
	_check(g.hazards.count == 1 and g.hazards.onhit[0] == LegendHazards.ON_SLOW and is_equal_approx(g.hazards.onhit_s[0], 1.2), "Socos Elementais: gelo deixa lento 1,2 s")
	_idle(g)
	g._kit_start(el)
	_check(g.hazards.count == 3, "Socos Elementais: trovão solta mais 2 círculos")
	_idle(g)
	_to_phase(g, 2)
	_reset_player(Vector2(0, -60))
	g._kit_start(_ix(g, "counter"))
	_check(g.op == 3 and is_equal_approx(body.taken_k, 0.5) and g.hazards.count == 1 and is_equal_approx(g.hazards.rad[0], 140.0) and is_equal_approx(g.hazards.tele[0], 0.75), "Contra-Ataque: guarda × 0,5 e o pulso r 140 avisado desde o início")
	var hit_f := -1
	for f in range(1, 90):
		_tick(g, 1)
		if hit_f < 0 and _pl.hits > 0:
			hit_f = f
	_check(absi(hit_f - 45) <= 1 and g.op == 0 and body.taken_k == 1.0, "Contra-Ataque: golpe aos 0,75 s, no fim da guarda (%d)" % hit_f)
	_free(g)

	# 7b) Fatia §17 (cada golpe com um desenho): Chute Giratório em dois cones (meia-lua na frente, calcanhar de volta
	# atrás), eco dos perigos (fica como desenho, não fere) e a direção dos círculos (de quem golpeia para o alvo).
	g = _brain(2)
	body = g.body as FakeBody
	_reset_player(Vector2(100, -150)) # na frente (à direita do corpo)
	g._kit_start(_ix(g, "rolling-kick"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.CONE and is_equal_approx(g.hazards.rad[0], 1.35) and is_equal_approx(g.hazards.reach[0], 170.0) and g.hazards.dir[0].x > 0.9, "Chute Giratório: meia-lua de 1,35 rad e 170 px na frente")
	var front_f := -1
	var back_seen := false
	for f in range(1, 80):
		_tick(g, 1)
		if front_f < 0 and _pl.hits > 0:
			front_f = f
		for h in g.hazards.count:
			if g.hazards.kind[h] == LegendHazards.CONE and g.hazards.dir[h].x < -0.9:
				back_seen = true
	_check(absi(front_f - 30) <= 1 and _pl.hits == 1 and back_seen, "Chute Giratório: a frente acerta aos 0,5 s e o calcanhar mira para trás (quadro %d, %d acertos)" % [front_f, _pl.hits])
	_idle(g)
	_reset_player(Vector2(-100, -150)) # o primeiro chute mira aqui (à esquerda) e trava aos 0,35 s
	g._kit_start(_ix(g, "rolling-kick"))
	_tick(g, 24)
	_pl.position = Vector2(100, -150) # com a mira travada, passa para as costas: só o calcanhar de volta pega
	var back_f := -1
	for f in range(25, 90):
		_tick(g, 1)
		if back_f < 0 and _pl.hits > 0:
			back_f = f
	_check(absi(back_f - 51) <= 1 and _pl.hits == 1, "Chute Giratório: o calcanhar de volta acerta atrás aos 0,85 s (quadro %d, %d acertos)" % [back_f, _pl.hits])
	_idle(g)
	_reset_player(Vector2(300, -150)) # fora do alcance
	g._kit_start(_ix(g, "rolling-kick"))
	_tick(g, 90)
	_check(_pl.hits == 0 and g.exposed(), "Chute Giratório: fora de 170 px não fere e termina Exposto")
	_free(g)
	g = _brain(1)
	body = g.body as FakeBody
	_check(is_equal_approx(g.hazards.echo, 0.45), "Bruno: perigos com eco de 0,45 s")
	_to_phase(g, 3)
	_reset_player(Vector2(200, -150))
	g._kit_start(_ix(g, "dynamic-punch"))
	_check(g.hazards.count == 1 and g.hazards.dir[0].distance_to(Vector2.RIGHT) < 0.01 and is_equal_approx(g.hazards.reach[0], 200.0), "círculo aponta do corpo para o alvo e sabe a distância")
	_pl.position = Vector2(-300, 300) # sai do golpe
	_tick(g, 55) # aviso 0,65 + golpe 0,25 = 54 quadros
	_check(g.hazards.count == 1 and _live(g) == 0 and _pl.hits == 0, "depois do golpe o perigo fica só como eco (%d, vivos %d)" % [g.hazards.count, _live(g)])
	_pl.position = Vector2(200, -150) # entra no eco: não fere
	_tick(g, 20)
	_check(_pl.hits == 0 and g.hazards.count == 1, "o eco não fere")
	_tick(g, 10)
	_check(g.hazards.count == 0, "o eco some depois de 0,45 s (%d)" % g.hazards.count)
	_free(g)
	var lor: Node = (load("res://scripts/gym_mon.gd") as GDScript).new()
	var lb := FakeBody.new()
	_holder.add_child(lb)
	lb.add_child(lor)
	lor.setup(Gyms.league[0].team[0], 1.4, 1.0, Color.WHITE, -1)
	_check(lor.hazards.echo == 0.0 and not lor._drawn, "Lorelei: sem eco (os perigos somem no fim do golpe, como antes)")
	lor.hazards.clear()
	lb.queue_free()

	# 8) Aviso ≥ 0,3 s e nada fere no aviso (cada golpe de topo, na fase 3, o ás em fúria).
	for j in _bruno.team.size():
		g = _brain(j)
		_to_phase(g, 3)
		for i in g.moves.size():
			var mv: Gyms.Move = g.moves[i]
			if mv.sub or mv.cast == Gyms.C_CHANNEL:
				continue
			_idle(g)
			g.angry = mv.rage
			_reset_player(Vector2(30, 20))
			_check(g._kit_start(i), "%s não saiu" % mv.id)
			for f in _warn_frames(g, mv):
				_tick(g, 1)
				_check(_pl.hits == 0, "%s feriu no aviso (quadro %d)" % [mv.id, f])
		g.angry = false
		_free(g)

	# 9) Fases e fúria pela vida, pior caso ≤ 48 perigos e mesma seed = mesma sequência (luta natural de 45 s por fase).
	var worst := 0
	var worst_who := ""
	for j in _bruno.team.size():
		var runs: Array[PackedStringArray] = []
		for run in 2:
			(root.get_node("Rng").get("elite") as RandomNumberGenerator).seed = 9200 + j
			_reset_player()
			g = _brain(j)
			body = g.body as FakeBody
			g._rest = 0.5
			var seq := PackedStringArray()
			for ph in 3:
				_to_phase(g, ph + 1)
				var keep := body.hp
				if ph == 2 and g.member.ace:
					keep = body.max_hp * 0.3
				var seen: PackedInt32Array = g.fired.duplicate()
				for f in 45 * 60:
					var p := Vector2(110.0 * cos(float(f) * 0.013), 90.0 * sin(float(f) * 0.017))
					_pl.position = p
					_pl.hits = 0
					body.hp = keep # a Queda do Chute Alto não muda a fase do teste
					var before: int = g._cur
					_tick(g, 1)
					if g._cur >= 0 and g._cur != before:
						seq.append(g.moves[g._cur].id)
					if g.hazards.count > worst:
						worst = g.hazards.count
						worst_who = "%s (%s)" % [g.member.name, g.moves[g._last].id if g._last >= 0 else "-"]
				for i in g.moves.size():
					var mv: Gyms.Move = g.moves[i]
					if g.fired[i] > seen[i]:
						_check(mv.phase <= ph + 1 and (not mv.rage or g.angry), "%s saiu antes da hora (fase %d)" % [mv.id, ph + 1])
				if ph == 2:
					for i in g.moves.size():
						var mv: Gyms.Move = g.moves[i]
						_check(mv.sub or g.fired[i] > 0, "%s/%s nunca saiu em 135 s" % [g.member.name, mv.id])
			runs.append(seq)
			if run == 1:
				_check(seq == runs[0], "%s: mesma seed deu outra sequência" % g.member.name)
			_free(g)
		print("BRUNO %s: %d golpes em 135 s: %s" % [_bruno.team[j].name, runs[0].size(), " ".join(runs[0].slice(0, 12))])
	_check(worst <= 48, "pior caso %d perigos (%s)" % [worst, worst_who])
	print("BRUNO pior caso=", worst, " ", worst_who)

	await process_frame
	print("check_elite_four_bruno: OK" if not _fail else "check_elite_four_bruno: FALHOU")
	quit(1 if _fail else 0)
