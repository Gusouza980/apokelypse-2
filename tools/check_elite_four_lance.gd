extends SceneTree

## Lance com kit fixo, fatia E4 (plano docs/plans/2026-12-12-elite-quatro-ataques.md §3.5, §4.4, §5.4, §7 E4 e §20), com
## os Pokémon de produção (data/elite_four.json). Confere: regra Céu (cada Pokémon tem um Hiper-raio próprio, sempre com
## Recarga: Exposto de 1,8 a 2,2 s com `recharging()`); Fúria do Dragão (18 × dificuldade, 100% real, sem barras; 1 orbe
## no Gyarados e 2 no Dragonair); Dança do Dragão (canal que se interrompe com 5% da vida; sem interrupção, pausa × 0,88 e
## velocidade × 1,1 por acúmulo, até 3); Velocidade Extrema (some e cruza a arena 4 vezes, cada travessia uma corda de
## borda a borda pela posição do jogador; reaparece no fim da última); Hiper-raio reto, em varredura, duplo, aéreo (da
## borda) e triplo; Mordida (a mandíbula fecha 36 px antes do jogador; a corrida não fere); Furacão (vórtice que segue o
## jogador a 40 px/s); Tornado (2 e 3 zonas); Onda de Trovão (lentidão); Pancada de Cauda (meia-lua que empurra); Cauda
## Aquática (salto e anel do pouso); Ultraje (3 e 4 investidas cada vez mais rápidas e o cambaleio `dazed()`); Mergulho
## (some e cai na sombra); Poder Ancestral; Ataque de Asa (faixa larga das asas); Trovão (5 raios); Meteoro do Dragão
## (10, 14 na fase 3); kits e ids (§5.4, Dragonair 2 com kit distinto, P6), aviso ≥ 0,3 s sem ferir, fases e fúria, pior
## caso ≤ 48 perigos e mesma seed = mesma sequência.
## Uso: tools/run_checks.sh elite_four_lance (passo fixo)
## O GymMon é carregado em tempo de execução (usa autoloads): `g` fica sem tipo; GymMon.OP_*: 0 parado, 1 salto/mergulho,
## 2 sumido (blink, Velocidade Extrema), 3 guarda, 4 canal, 5 Exposto.

const DT := 1.0 / 60.0
const KITS := {
	0: ["hyper-beam", "dragon-rage", "twister", "bite", "hurricane"],
	1: ["thunder-wave", "tail-slam", "dragon-rage", "hyper-beam-sweep"],
	2: ["dragon-dance", "aqua-tail", "twister", "hyper-beam-twin", "outrage"],
	3: ["sky-dive", "ancient-power", "rock-slide", "wing-attack", "sky-beam"],
	4: ["outrage", "hyper-beam-triple", "thunder", "draco-meteor", "dragon-dance", "extreme-speed"],
}
## Hiper-raio de cada Pokémon (a assinatura do Lance, uma forma por Pokémon).
const BEAMS := ["hyper-beam", "hyper-beam-sweep", "hyper-beam-twin", "sky-beam", "hyper-beam-triple"]
const ARENA_R := 388.0

class FakePlayer extends Node2D:
	var hits := 0
	var taken := 0.0
	var last_dmg := 0.0
	var last_tf := 0.0
	var slow_t := 0.0
	var conf_t := 0.0
	var down := false
	func hurt(amount: float, _n: String = "", _c: int = 0, _t: int = -1, _tb: int = -1, tf: float = 0.0) -> void:
		hits += 1
		taken += amount
		last_dmg = amount
		last_tf = tf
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
var _lance: Gyms.Gym
var _freeze := true ## nos testes de golpe isolado, nenhum golpe novo começa depois do que está em curso


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail = true
		push_error("FALHOU: " + msg)


## Cérebro novo do Pokémon `j` do Lance, parado (`_rest` alto), com o jogador falso e a arena centrada na origem.
func _brain(j: int) -> Node:
	var body := FakeBody.new()
	_holder.add_child(body)
	body.position = Vector2(0, -150)
	var m: Gyms.Member = _lance.team[j]
	body.max_hp = m.hp
	body.hp = m.hp
	var g: Node = (load("res://scripts/gym_mon.gd") as GDScript).new()
	body.add_child(g)
	g.setup(m, 1.4, 1.0, Color.WHITE, -1)
	g._player = _pl
	g._prev_p = _pl.global_position
	g._ctx.center = Vector2.ZERO
	g._ctx.arena_r = ARENA_R
	g._rest = 1.0e9
	return g


func _ix(g: Node, id: String) -> int:
	for i in g.moves.size():
		if g.moves[i].id == id and not g.moves[i].sub:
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
		if _freeze and g._cur < 0:
			g._rest = 1.0e9
		var b := g.body as FakeBody
		b.hold_t = maxf(0.0, b.hold_t - DT)
		_pl.slow_t = maxf(0.0, _pl.slow_t - DT)
		_pl.conf_t = maxf(0.0, _pl.conf_t - DT)


## Até o golpe em curso acabar (e o Exposto, se houver). Devolve os quadros de Exposto vistos.
func _finish(g: Node, cap := 600) -> int:
	var rec := 0
	for f in cap:
		_tick(g, 1)
		if g.op == 5:
			rec += 1
		if g._cur < 0 and g.op == 0 and g._dash_phase == 0:
			break
	return rec


func _idle(g: Node) -> void:
	g.hazards.clear()
	g._ctx.tl.clear()
	g.op = 0
	g._busy_t = 0.0
	g._cur = -1
	g._dash_phase = 0
	g._rest = 1.0e9
	g._ctx.motion = Vector2.ZERO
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


func _count(g: Node, kind: int) -> int:
	var n := 0
	for h in g.hazards.count:
		n += 1 if g.hazards.kind[h] == kind else 0
	return n


## Distância do ponto `p` à reta da linha `h` (e se `p` cai dentro do comprimento dela).
func _off_line(hz: LegendHazards, h: int, p: Vector2) -> float:
	var to := p - hz.pos[h]
	var along := to.dot(hz.dir[h])
	if along < 0.0 or along > hz.reach[h]:
		return INF
	return absf(to.cross(hz.dir[h]))


## Lança o Hiper-raio `id` do Pokémon `j` com o jogador parado na mira e confere a Recarga: o golpe acerta, depois vem o
## Exposto de `recover` s com `recharging()`, dano recebido × 1,25 e o corpo parado.
func _recharge_test(j: int, id: String, ph: int) -> void:
	var g: Node = _brain(j)
	var body := g.body as FakeBody
	_to_phase(g, ph)
	_idle(g)
	_reset_player(Vector2(0, 80))
	var i := _ix(g, id)
	var mv: Gyms.Move = g.moves[i]
	_check(g._kit_start(i), "%s não saiu" % id)
	var rec := 0
	var held := true
	var at := Vector2.INF
	var flags := true
	for f in 600:
		_tick(g, 1)
		if g.op == 5:
			if rec == 0:
				at = body.position
			rec += 1
			flags = flags and g.recharging() and not g.dazed() and is_equal_approx(body.taken_k, Gyms.exposed_k)
			held = held and body.position == at
		if g._cur < 0 and g.op == 0 and rec > 0:
			break
	_check(_pl.hits >= 1, "%s: o Hiper-raio acerta quem fica na mira (%d)" % [id, _pl.hits])
	_check(mv.recharge and absi(rec - roundi(mv.recover * 60.0)) <= 2, "%s: Recarga de %.1f s (%d quadros)" % [id, mv.recover, rec])
	_check(flags and held, "%s: na Recarga, recharging(), dano recebido × 1,25 e parado" % id)
	_free(g)


func _run() -> void:
	await process_frame
	var cfg := root.get_node("RunConfig")
	cfg.set("mode", "normal")
	root.get_node("Rng").set("fixed_seed", 7)
	root.get_node("Rng").call("begin_run") # o autoload já sorteou a semente antes deste ponto
	Gyms.ensure()
	_lance = Gyms.league[3]
	_holder = Node2D.new()
	root.add_child(_holder)
	_pl = FakePlayer.new()
	_pl.add_to_group("player")
	_holder.add_child(_pl)
	_reset_player()
	var fixed_k := float(cfg.call("boss_dmg_mul"))

	# 1) Dados: regra Céu, kits do §5.4, sem sorteio, sem repetição fora da lista, aviso mínimo, um Hiper-raio com Recarga
	# por Pokémon, Fúria do Dragão com o fixo da regra, Dragonair 2 com kit distinto do Dragonair (P6).
	var rule := _lance.rule
	_check(rule != null and rule.id == "sky" and rule.name == "Céu" and rule.text != "" and is_equal_approx(rule.fixed_dragon_rage, 18.0), "regra Céu")
	_check(Gyms.kit_repeats(_lance).is_empty(), "ids repetidos no Lance: %s" % str(Gyms.kit_repeats(_lance)))
	var tops: Array[PackedStringArray] = []
	for j in _lance.team.size():
		var m: Gyms.Member = _lance.team[j]
		_check(m.rule == rule and m.slots == 0 and is_equal_approx(m.dmg, 10.0) and is_equal_approx(m.every, 2.1), "%s: regra, dmg 10, every 2,1 e sem slots" % m.name)
		var top := PackedStringArray()
		var p1 := 0
		var later := 0
		var rage := 0
		var beams := 0
		for mv in m.kit:
			_check(mv.tele >= 0.3 or mv.cast == Gyms.C_COMBO, "%s/%s aviso curto (%.2f)" % [m.name, mv.id, mv.tele])
			_check(mv.cast != Gyms.C_CHANNEL or mv.recover == 0.0, "%s/%s canal com Exposto" % [m.name, mv.id])
			if mv.id == "dragon-rage":
				_check(is_equal_approx(mv.fixed, rule.fixed_dragon_rage), "%s: Fúria do Dragão com o fixo da regra" % m.name)
			if mv.cast == Gyms.C_STRIKES:
				_check(mv.tele * 0.85 >= 0.3, "%s/%s: aviso dos raios ≥ 0,3" % [m.name, mv.id])
			if mv.sub:
				continue
			top.append(mv.id)
			if mv.recharge:
				beams += 1
				_check(mv.recover >= 1.8 and mv.recover <= 2.2, "%s/%s: Recarga de 1,8 a 2,2 s (%.1f)" % [m.name, mv.id, mv.recover])
			if mv.rage:
				rage += 1
			elif mv.phase == 1:
				p1 += 1
			else:
				later += 1
		tops.append(top)
		_check(top == PackedStringArray(KITS[j]), "%s: kit %s" % [m.name, str(top)])
		_check(p1 >= 3 and later >= 1, "%s: %d golpes na fase 1 e %d depois" % [m.name, p1, later])
		_check(rage == (1 if m.ace else 0), "%s: golpe de fúria só no ás" % m.name)
		_check(beams == 1 and top.has(BEAMS[j]), "%s: um Hiper-raio próprio com Recarga (%s)" % [m.name, BEAMS[j]])
	for id in tops[1]:
		_check(not tops[2].has(id), "Dragonair 2 repete %s do Dragonair (P6)" % id)

	# 2) Recarga depois de todo Hiper-raio (as cinco formas).
	_recharge_test(0, "hyper-beam", 1)
	_recharge_test(1, "hyper-beam-sweep", 3)
	_recharge_test(2, "hyper-beam-twin", 3)
	_recharge_test(3, "sky-beam", 3)
	_recharge_test(4, "hyper-beam-triple", 1)

	# 3) Gyarados: Hiper-raio reto, Fúria do Dragão (fixo), Tornado, Mordida, Furacão.
	var g: Node = _brain(0)
	var body := g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 80))
	g._kit_start(_ix(g, "hyper-beam"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.LINE and is_equal_approx(g.hazards.reach[0], 760.0) and is_equal_approx(g.hazards.rad[0], 64.0) and (g.hazards.flags[0] & LegendHazards.F_AIM) != 0 and is_equal_approx(g.hazards.ring0[0], 0.3), "Hiper-raio: feixe 760 × 64 que mira até 0,3 s antes")
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "dragon-rage"))
	_check(_count(g, LegendHazards.BOLT) == 1, "Fúria do Dragão: 1 orbe no Gyarados")
	_finish(g)
	_tick(g, 200)
	_check(_pl.hits == 1 and is_equal_approx(_pl.last_dmg, 18.0 * fixed_k) and is_equal_approx(_pl.last_tf, 1.0), "Fúria do Dragão: 18 × dificuldade, 100%% real (%d, %.2f)" % [_pl.hits, _pl.last_dmg])
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "dragon-rage"))
	_tick(g, 300)
	_check(_pl.hits == 1 and is_equal_approx(_pl.last_dmg, 18.0 * fixed_k), "Fúria do Dragão: o fixo ignora as barras (%.2f)" % _pl.last_dmg)
	_idle(g)
	g._kit_start(_ix(g, "twister"))
	var zones := 0
	for h in g.hazards.count:
		zones += 1 if (g.hazards.flags[h] & (LegendHazards.F_ZONE | LegendHazards.F_PULL)) == (LegendHazards.F_ZONE | LegendHazards.F_PULL) and is_equal_approx(g.hazards.rad[h], 44.0) else 0
	_check(zones == 2, "Tornado: 2 zonas que puxam no Gyarados (%d)" % zones)
	# Mordida: a mandíbula (cone curto) fecha 36 px antes do jogador; a corrida em si não fere.
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "bite"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.CONE and is_equal_approx(g.hazards.rad[0], 0.7) and is_equal_approx(g.hazards.reach[0], 120.0), "Mordida: mandíbula half 0,7 e 120 px")
	_tick(g, 2)
	_check(g.hazards.count == 1 and absf(g.hazards.pos[0].distance_to(_pl.position) - g.BITE_GAP) < 2.0 and g.hazards.dir[0].dot(Vector2.DOWN) > 0.99, "Mordida: a boca fecha 36 px antes do jogador (%.1f)" % g.hazards.pos[0].distance_to(_pl.position))
	var rec := _finish(g)
	_check(_pl.hits == 1 and absi(rec - 30) <= 2, "Mordida: um acerto (a corrida não fere) e Exposto 0,5 s (%d, %d)" % [_pl.hits, rec])
	_check(body.position.distance_to(_pl.position) < 60.0, "Mordida: o corpo chega à boca (%.0f)" % body.position.distance_to(_pl.position))
	# Furacão: vórtice no jogador que, depois do aviso, o segue a 40 px/s.
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "hurricane"))
	_check(g.hazards.count == 1 and (g.hazards.flags[0] & LegendHazards.F_HOME) != 0 and (g.hazards.flags[0] & LegendHazards.F_PULL) != 0 and is_equal_approx(g.hazards.rad[0], 90.0), "Furacão: vórtice r 90 que puxa e persegue")
	_pl.position = Vector2(200, 100)
	_tick(g, 30) # ainda no aviso (0,55 s)
	var vx: float = g.hazards.pos[0].x
	_tick(g, 63) # 1 s depois do aviso
	_check(absf(vx) < 1.0 and absf(g.hazards.pos[0].x - 40.0) < 2.0 and absf(g.hazards.pos[0].y - 100.0) < 1.0, "Furacão: parado no aviso e depois segue o jogador a 40 px/s (%.1f → %.1f)" % [vx, g.hazards.pos[0].x])
	_free(g)

	# 4) Dragonair: Fúria do Dragão dupla, Onda de Trovão (lentidão), Pancada de Cauda (meia-lua que empurra).
	g = _brain(1)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "dragon-rage"))
	_check(_count(g, LegendHazards.BOLT) == 2, "Fúria do Dragão: 2 orbes no Dragonair")
	_tick(g, 300)
	_check(_pl.hits >= 1 and is_equal_approx(_pl.last_dmg, 18.0 * fixed_k) and is_equal_approx(_pl.last_tf, 1.0), "Fúria do Dragão dupla: 18 × dificuldade por orbe (%d)" % _pl.hits)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "thunder-wave"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.RING and is_equal_approx(g.hazards.ring0[0], 24.0) and is_equal_approx(g.hazards.reach[0], 320.0), "Onda de Trovão: anel 24 → 320")
	g.hazards.gap_a[0] = (body.position - _pl.position).angle() # a abertura longe do jogador
	var slow := 0.0
	for f in 90:
		_tick(g, 1)
		slow = maxf(slow, _pl.slow_t)
	_check(_pl.hits == 1 and absf(slow - 1.6) < 0.05, "Onda de Trovão: deixa lento 1,6 s (%.2f)" % slow)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "tail-slam"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.CONE and is_equal_approx(g.hazards.rad[0], 1.2) and is_equal_approx(g.hazards.reach[0], 200.0), "Pancada de Cauda: meia-lua half 1,2 e 200 px")
	_tick(g, 60)
	_check(_pl.hits == 1 and _pl.position.y > 20.0, "Pancada de Cauda: acerta e empurra para longe (%.0f)" % _pl.position.y)
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 80))
	g._kit_start(_ix(g, "hyper-beam-sweep"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.LINE and is_equal_approx(absf(g.hazards.spin[0]), 0.9) and is_equal_approx(g.hazards.rad[0], 54.0), "Hiper-raio em Varredura: feixe 54 que varre 0,9 rad/s")
	_free(g)

	# 5) Dragonair 2: Dança do Dragão (interrompível, até 3), Cauda Aquática, Tornado triplo, Hiper-raio Duplo, Ultraje.
	g = _brain(2)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 60))
	var dd := _ix(g, "dragon-dance")
	g._kit_start(dd)
	_check(g.op == 4, "Dança do Dragão: canal")
	_tick(g, 30)
	body.hp -= body.max_hp * 0.05
	_tick(g, 2)
	_check(g.channels_broken == 1 and g.op == 0 and g.buff_stacks == 0, "Dança do Dragão: 5% da vida interrompe")
	_finish(g)
	for k in 4:
		_idle(g)
		g._kit_start(dd)
		_finish(g)
	_check(g.channels_done == 4 and g.buff_stacks == 3 and is_equal_approx(g._buff_cd, pow(0.88, 3.0)) and absf(body.speed - 60.0 * pow(1.1, 3.0)) < 0.01, "Dança do Dragão: sem interrupção acumula até 3 (pausa ×0,88, velocidade ×1,1) (%d, %.3f, %.1f)" % [g.buff_stacks, g._buff_cd, body.speed])
	var r0: float = g._rest_of(g.moves[_ix(g, "twister")])
	_check(is_equal_approx(r0, g.moves[_ix(g, "twister")].rest * pow(0.88, 3.0) / minf(g.bar_factor, Gyms.bar_cd_cap)), "Dança do Dragão: a pausa encurta (%.3f)" % r0)
	g.angry = true
	g._enrage()
	_check(absf(body.speed - 60.0 * pow(1.1, 3.0) * Gyms.rage_spd_k) < 0.01, "Dança do Dragão: a fúria mantém o ganho de velocidade (%.1f)" % body.speed)
	_free(g)
	g = _brain(2)
	body = g.body as FakeBody
	_idle(g)
	g._kit_start(_ix(g, "twister"))
	_check(_count(g, LegendHazards.CIRCLE) == 3, "Tornado triplo no Dragonair 2")
	_idle(g)
	_reset_player(Vector2(0, 60))
	var sub0: int = g.substeps
	g._kit_start(_ix(g, "aqua-tail"))
	_check(g.op == 1 and _count(g, LegendHazards.CIRCLE) == 1 and is_equal_approx(g.hazards.rad[0], 70.0), "Cauda Aquática: salto com sombra r 70")
	var ring_at := Vector2.INF
	for f in 70:
		_tick(g, 1)
		for h in g.hazards.count:
			if g.hazards.kind[h] == LegendHazards.RING and ring_at == Vector2.INF:
				ring_at = g.hazards.pos[h]
				_check(is_equal_approx(g.hazards.ring0[h], 24.0) and is_equal_approx(g.hazards.reach[h], 140.0), "Cauda Aquática: anel 24 → 140")
	_check(ring_at != Vector2.INF and ring_at.distance_to(body.position) < 20.0 and body.position.distance_to(_pl.position) < 20.0, "Cauda Aquática: pousa no jogador e o anel sai do pouso (%s)" % str(ring_at))
	rec = _finish(g)
	_check(g.substeps == sub0 + 2 and _pl.hits >= 1 and absi(rec - 36) <= 2, "Cauda Aquática: 2 passos, acerta, Exposto 0,6 s (%d)" % rec)
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 80))
	g._kit_start(_ix(g, "hyper-beam-twin"))
	_check(_count(g, LegendHazards.LINE) == 1, "Hiper-raio Duplo: o 1º feixe")
	_tick(g, 43)
	_check(_count(g, LegendHazards.LINE) == 2, "Hiper-raio Duplo: o 2º feixe aos 0,7 s")
	_idle(g)
	_reset_player(Vector2(0, 100))
	var speeds := PackedFloat32Array()
	var dz: int = g.dashes
	g._kit_start(_ix(g, "outrage"))
	var was := 0
	var dazed := 0
	for f in 400:
		if g._dash_phase == 1 and was != 1:
			speeds.append(g._dash_speed)
		was = g._dash_phase
		_tick(g, 1)
		if g.op == 5:
			dazed += 1 if g.dazed() and not g.recharging() else 0
		if g._cur < 0 and g.op == 0 and g._dash_phase == 0:
			break
	_check(g.dashes == dz + 3 and speeds == PackedFloat32Array([520.0, 620.0, 720.0]), "Ultraje: 3 investidas a 520, 620 e 720 px/s (%s)" % str(speeds))
	_check(absi(dazed - 96) <= 2, "Ultraje: cambaleia (dazed) 1,6 s no fim (%d)" % dazed)
	_free(g)

	# 6) Aerodactyl: Mergulho, Poder Ancestral, Deslize de Pedras, Ataque de Asa (faixa das asas), Hiper-raio Aéreo.
	g = _brain(3)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 60))
	g._kit_start(_ix(g, "sky-dive"))
	_check(g.op == 1 and not body.visible and body.taken_k == 0.0 and g.hazards.count == 1 and is_equal_approx(g.hazards.rad[0], 72.0), "Mergulho: some sem receber dano, sombra r 72")
	_pl.position = Vector2(80, 60)
	_tick(g, 20)
	_check(g.hazards.pos[0] == _pl.position, "Mergulho: a sombra segue o jogador")
	rec = _finish(g)
	_check(body.visible and body.position.distance_to(_pl.position) < 1.0 and _pl.hits == 1 and absi(rec - 42) <= 2, "Mergulho: cai na sombra, acerta e Exposto 0,7 s (%d, %d)" % [_pl.hits, rec])
	_idle(g)
	g._kit_start(_ix(g, "ancient-power"))
	var rocks := 0
	for h in g.hazards.count:
		if g.hazards.kind[h] == LegendHazards.BOLT and is_equal_approx(g.hazards.spin[h], 0.8) and absf(g.hazards.pos[h].distance_to(body.position) - 60.0) < 1.0:
			rocks += 1
	_check(rocks == 6, "Poder Ancestral: 6 pedras em órbita r 60 com giro 0,8 (%d)" % rocks)
	_idle(g)
	g._kit_start(_ix(g, "rock-slide"))
	var slide := Gyms.gym_move("rock/rock-slide")
	_check(_count(g, LegendHazards.CIRCLE) == slide.n + Gyms.lvl_n_add[Gyms.lvl_n_add.size() - 1], "Deslize de Pedras herdado no nível 5 (%d)" % _count(g, LegendHazards.CIRCLE))
	# Ataque de Asa: a corrida é uma faixa da largura das asas (96 px): fere a 40 px do eixo, não a 70.
	for side in [40.0, 70.0]:
		_idle(g)
		_reset_player(Vector2(0, 100))
		g._kit_start(_ix(g, "wing-attack"))
		_check(is_equal_approx(g._dash_w, 48.0), "Ataque de Asa: meia largura 48")
		while g._dash_phase == 1:
			_tick(g, 1)
		_pl.position = Vector2(side, 100)
		_finish(g)
		_check(_pl.hits == (1 if side < 60.0 else 0), "Ataque de Asa: a %.0f px do eixo, %d acertos" % [side, _pl.hits])
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 60))
	g._kit_start(_ix(g, "sky-beam"))
	_check(not body.visible and absf(g.blink_to.length() - (ARENA_R - body.radius)) < 1.0 and g.blink_to.y < 0.0, "Hiper-raio Aéreo: some e vai para a borda do lado dele (%s)" % str(g.blink_to))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.LINE and g.hazards.pos[0] == g.blink_to and is_equal_approx(g.hazards.rad[0], 60.0) and is_equal_approx(g.hazards.reach[0], 2.0 * ARENA_R) and (g.hazards.flags[0] & LegendHazards.F_AIM) != 0, "Hiper-raio Aéreo: feixe de borda a borda, width 60, que mira")
	_tick(g, 16)
	_check(body.visible and body.position == g.blink_to, "Hiper-raio Aéreo: reaparece na borda")
	_tick(g, 60)
	_check(_pl.hits == 1 and _off_line(g.hazards, 0, _pl.position) < 1.0, "Hiper-raio Aéreo: o feixe passa pelo jogador e acerta")
	_free(g)

	# 7) Dragonite: Hiper-raio Triplo, Trovão, Meteoro do Dragão (10, 14 na fase 3), Ultraje de 4, Velocidade Extrema.
	g = _brain(4)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 80))
	g._kit_start(_ix(g, "hyper-beam-triple"))
	_check(_count(g, LegendHazards.LINE) == 3 and is_equal_approx(g.hazards.rad[0], 54.0) and absf(angle_difference(g.hazards.dir[0].angle(), g.hazards.dir[1].angle())) > 0.34, "Hiper-raio Triplo: 3 feixes em leque")
	_tick(g, 80)
	_check(_pl.hits == 1, "Hiper-raio Triplo: o do meio acerta quem fica")
	_idle(g)
	_reset_player(Vector2(0, 60))
	var sp0: int = g.hazards.spawned
	g._kit_start(_ix(g, "thunder"))
	_finish(g)
	_check(g.hazards.spawned - sp0 == 5 and _pl.hits == 5, "Trovão: 5 raios em sequência, parado leva os 5 (%d, %d)" % [g.hazards.spawned - sp0, _pl.hits])
	_to_phase(g, 2)
	_idle(g)
	g._kit_start(_ix(g, "draco-meteor"))
	_check(_count(g, LegendHazards.CIRCLE) == 10 and is_equal_approx(g.hazards.rad[0], 54.0), "Meteoro do Dragão: 10 meteoros r 54 na fase 2")
	_to_phase(g, 3)
	_idle(g)
	g._kit_start(_ix(g, "draco-meteor"))
	_check(_count(g, LegendHazards.CIRCLE) == 14, "Meteoro do Dragão: 14 na fase 3 (%d)" % _count(g, LegendHazards.CIRCLE))
	_idle(g)
	_reset_player(Vector2(0, 100))
	speeds.clear()
	dz = g.dashes
	g._kit_start(_ix(g, "outrage"))
	was = 0
	var wave := false
	for f in 500:
		if g._dash_phase == 1 and was != 1:
			speeds.append(g._dash_speed)
		was = g._dash_phase
		for h in g.hazards.count:
			wave = wave or (g.hazards.kind[h] == LegendHazards.CIRCLE and is_equal_approx(g.hazards.rad[h], 60.0))
		_tick(g, 1)
		if g._cur < 0 and g.op == 0 and g._dash_phase == 0:
			break
	_check(g.dashes == dz + 4 and speeds == PackedFloat32Array([520.0, 620.0, 720.0, 800.0]) and wave, "Ultraje do Dragonite: 4 investidas e a onda r 60 (%s)" % str(speeds))
	# Velocidade Extrema: some, 4 travessias de borda a borda pela posição dele, reaparece no fim da última, Exposto 2,2 s.
	_idle(g)
	g.angry = true
	_reset_player(Vector2(30, 20))
	g._kit_start(_ix(g, "extreme-speed"))
	_check(g.op == 2 and not body.visible and body.taken_k == 0.0 and g.rush_lines == 1, "Velocidade Extrema: some e a 1ª travessia sai")
	var lines := 0
	var through := true
	var edges := true
	var hidden := 0
	var ex := 0
	for f in 400:
		_tick(g, 1)
		for h in g.hazards.count:
			if g.hazards.kind[h] != LegendHazards.LINE or g.hazards.t[h] > DT * 1.5:
				continue # só a travessia que acabou de nascer
			lines += 1
			through = through and _off_line(g.hazards, h, _pl.position) < 1.0
			var tip: Vector2 = g.hazards.pos[h] + g.hazards.dir[h] * g.hazards.reach[h]
			edges = edges and absf(g.hazards.pos[h].length() - ARENA_R) < 1.0 and absf(tip.length() - ARENA_R) < 1.0 and is_equal_approx(g.hazards.rad[h], 56.0)
		hidden += 1 if not body.visible else 0
		ex += 1 if g.op == 5 else 0
		if g._cur < 0 and g.op == 0:
			break
	_check(lines == 4 and g.rush_lines == 4 and through and edges, "Velocidade Extrema: 4 travessias de borda a borda pelo jogador (%d)" % lines)
	_check(_pl.hits == 4, "Velocidade Extrema: parado, leva as 4 (%d)" % _pl.hits)
	_check(absi(hidden - roundi((0.4 + 0.55 * 3.0 + 0.24) * 60.0)) <= 2 and body.visible and body.position == g.blink_to, "Velocidade Extrema: sumido nas travessias e reaparece no fim da última (%d quadros)" % hidden)
	_check(absi(ex - 132) <= 2, "Velocidade Extrema: Exposto 2,2 s (%d)" % ex)
	g.angry = false
	_free(g)

	# 8) Aviso ≥ 0,3 s e nada fere no aviso (cada golpe de topo, na fase 3, o ás em fúria).
	for j in _lance.team.size():
		g = _brain(j)
		_to_phase(g, 3)
		for i in g.moves.size():
			var mv: Gyms.Move = g.moves[i]
			if mv.sub:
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
	_freeze = false
	var worst := 0
	var worst_who := ""
	for j in _lance.team.size():
		var runs: Array[PackedStringArray] = []
		for run in 2:
			(root.get_node("Rng").get("elite") as RandomNumberGenerator).seed = 9400 + j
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
				var seen_f: PackedInt32Array = g.fired.duplicate()
				for f in 45 * 60:
					var p := Vector2(110.0 * cos(float(f) * 0.013), 90.0 * sin(float(f) * 0.017))
					_pl.position = p
					_pl.hits = 0
					body.hp = keep
					var before: int = g._cur
					_tick(g, 1)
					if g._cur >= 0 and g._cur != before:
						seq.append(g.moves[g._cur].id)
					if g.hazards.count > worst:
						worst = g.hazards.count
						worst_who = "%s (%s)" % [g.member.name, g.moves[g._last].id if g._last >= 0 else "-"]
				for i in g.moves.size():
					var mv: Gyms.Move = g.moves[i]
					if g.fired[i] > seen_f[i]:
						_check(mv.phase <= ph + 1 and (not mv.rage or g.angry), "%s saiu antes da hora (fase %d)" % [mv.id, ph + 1])
				if ph == 2:
					for i in g.moves.size():
						var mv: Gyms.Move = g.moves[i]
						_check(mv.sub or g.fired[i] > 0, "%s/%s nunca saiu em 135 s" % [g.member.name, mv.id])
			runs.append(seq)
			if run == 1:
				_check(seq == runs[0], "%s: mesma seed deu outra sequência" % g.member.name)
			_free(g)
		print("LANCE %s: %d golpes em 135 s: %s" % [_lance.team[j].name, runs[0].size(), " ".join(runs[0].slice(0, 12))])
	_check(worst <= 48, "pior caso %d perigos (%s)" % [worst, worst_who])
	print("LANCE pior caso=", worst, " ", worst_who)

	await process_frame
	print("check_elite_four_lance: OK" if not _fail else "check_elite_four_lance: FALHOU")
	quit(1 if _fail else 0)
