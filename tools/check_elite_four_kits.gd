extends SceneTree

## Kits fixos da Liga, fatia E0 (plano docs/plans/2026-12-12-elite-quatro-ataques.md §7): a infraestrutura com um kit de
## TESTE montado aqui (data/elite_four.json ainda não tem kits). Confere: carregamento tipado (cast, steps, use_gym), ids
## repetidos por integrante, aviso mínimo e nada fere no aviso, fases e fúria, mesma seed = mesma sequência, combo no
## tempo (±1 quadro), Exposto parado e com taken_k, canal interrompido e completo, dano fixo 100% real sem barras nem ameaça,
## efeitos de acerto (lentidão, confusão, Frio, Bocejo, agarrão), casts novos e extraídos, operações de corpo, teto de
## cadência das barras, adiamento dos golpes grandes no evento da câmara, taken_k depois do teto de 1% e pior caso ≤ 48.
## Uso: tools/run_checks.sh elite_four_kits (passo fixo)
## O GymMon e a GymArena são carregados em tempo de execução (usam autoloads, que não existem ao compilar este script):
## por isso `g` fica sem tipo e as operações aparecem pelo número (GymMon.OP_*: 0 parado, 1 salto, 3 guarda, 5 Exposto).

const DT := 1.0 / 60.0

class FakePlayer extends Node2D:
	var hits := 0
	var taken := 0.0
	var last_true := -1.0
	var slow_t := 0.0
	var conf_t := 0.0
	var down := false
	func hurt(amount: float, _n: String = "", _c: int = 0, _t: int = -1, _tb: int = -1, tf: float = 0.0) -> void:
		hits += 1
		taken += amount
		last_true = tf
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

class BusyEvent extends Node:
	var on := false
	func busy() -> bool:
		return on

const KIT := [
	{"id": "jab", "name": "Jab", "cast": "burst", "phase": 1, "tele": 0.5, "k": 1.0, "r": 40, "n": 1, "recover": 0.8, "onhit": "slow", "onhit_s": 1.5},
	{"id": "chill", "name": "Frio", "cast": "rot_cone", "phase": 1, "tele": 0.6, "k": 0.8, "onhit": "frost"},
	{"id": "hail", "name": "Granizo", "use_gym": "ice/hail", "phase": 1, "leave": "ice_patch", "leave_r": 30, "leave_life": 2.5},
	{"id": "combo3", "name": "Três", "cast": "combo", "phase": 1, "tele": 0.45, "recover": 1.0,
		"steps": [{"at": 0.0, "use": "tap"}, {"at": 0.4, "use": "tap"}, {"at": 0.8, "use": "tap-big"}]},
	{"id": "tap", "name": "Tapa", "cast": "burst", "sub": true, "tele": 0.45, "k": 0.6, "r": 46, "n": 1},
	{"id": "tap-big", "name": "Tapão", "cast": "burst", "sub": true, "tele": 0.45, "k": 1.0, "r": 60, "n": 1},
	{"id": "wall", "name": "Onda", "cast": "wave_wall", "phase": 2, "tele": 1.0, "k": 1.0, "width": 70, "speed": 240, "gap": 90},
	{"id": "sweep", "name": "Varredura", "cast": "beam_sweep", "phase": 2, "tele": 0.8, "k": 0.9, "spin": 1.0, "lock": 0.3, "act": 0.9},
	{"id": "cage", "name": "Cela", "cast": "cage", "phase": 2, "tele": 0.8, "k": 1.0, "r": 120, "thick": 34, "gap": 0.5, "act": 2.6},
	{"id": "coil", "name": "Constrição", "cast": "coil", "phase": 3, "tele": 0.9, "k": 0.6, "r0": 260, "r1": 90, "thick": 40, "gap": 0.45, "gap_spin": 0.9, "act": 2.4},
	{"id": "cross", "name": "Cruzado", "cast": "cross", "phase": 3, "tele": 0.7, "k": 1.4, "len": 320, "width": 40},
	{"id": "elem", "name": "Elementais", "cast": "elemental", "phase": 3, "tele": 0.7, "k": 1.0, "r": 62, "leave_r": 34},
	{"id": "orbit", "name": "Ancestral", "cast": "orbit_launch", "phase": 3, "tele": 0.9, "k": 0.8, "n": 6, "orbit": 60, "speed": 220, "spin": 0.8},
	{"id": "swarm", "name": "Revoada", "cast": "edge_converge", "phase": 3, "tele": 0.6, "k": 0.6, "n": 6, "stagger": 0.12, "speed": 300, "r": 12},
	{"id": "shade", "name": "Sombra Noturna", "cast": "burst", "phase": 1, "tele": 0.7, "fixed": 12, "r": 50, "n": 1},
	{"id": "rest", "name": "Ócio", "cast": "channel", "phase": 2, "tele": 2.5, "channel": {"secs": 2.5, "break_pct": 0.05, "done": "heal", "value": 0.08}},
	{"id": "leap", "name": "Pancada", "cast": "leap", "phase": 1, "tele": 0.9, "lock": 0.35, "k": 1.5, "r": 72, "recover": 1.0},
	{"id": "dive", "name": "Mergulho", "cast": "dive", "phase": 2, "tele": 1.0, "lock": 0.4, "k": 1.8, "r": 72},
	{"id": "dig", "name": "Cavar", "cast": "burrow", "phase": 2, "tele": 2.5, "lock": 0.6, "k": 1.6, "r": 84, "speed": 170},
	{"id": "punch", "name": "Soco Sombrio", "cast": "blink_behind", "phase": 2, "tele": 0.55, "k": 1.2, "r": 58},
	{"id": "guard", "name": "Recolher", "cast": "guard", "phase": 2, "tele": 1.5, "guard_k": 0.4, "steps": [{"at": 1.5, "use": "tap"}]},
	{"id": "mirror", "name": "Espelho", "cast": "mirror", "phase": 2, "tele": 0.6},
	{"id": "kiss", "name": "Beijo", "cast": "homing", "phase": 2, "tele": 0.55, "k": 0.6, "n": 1, "speed": 150, "life": 2.5, "r": 12, "onhit": "confuse", "onhit_s": 1.6},
	{"id": "yawn", "name": "Bocejo", "cast": "homing", "phase": 2, "tele": 0.5, "k": 0.3, "n": 1, "speed": 80, "life": 6.0, "r": 16, "onhit": "drowsy", "onhit_s": 1.8},
	{"id": "grab", "name": "Submissão", "cast": "burst", "phase": 3, "tele": 0.5, "k": 1.3, "r": 70, "n": 1, "onhit": "grab", "onhit_s": 120},
	{"id": "blizzard", "name": "Nevasca", "cast": "rot_cone", "phase": 1, "tele": 0.9, "k": 0.8, "half": 0.44, "len": 430, "spin": 1.9, "act": 2.0},
	{"id": "shards", "name": "Espinhos", "cast": "radial_waves", "phase": 1, "tele": 0.6, "k": 0.55, "n": 10, "waves": 2, "speed": 150, "r": 7, "spin": 0.31, "life": 3.2},
	{"id": "twister", "name": "Tornado", "cast": "drift_zones", "phase": 1, "tele": 1.0, "k": 0.6, "n": 2, "r": 44, "speed": 46, "pull": 70, "life": 5.0},
	{"id": "thunder", "name": "Trovão", "cast": "strikes", "phase": 1, "tele": 0.85, "k": 0.9, "n": 5, "r": 52, "beat": 0.5},
	{"id": "ball", "name": "Bola Sombria", "cast": "volley", "phase": 1, "tele": 0.75, "k": 0.9, "n": 5, "waves": 2, "speed": 330, "r": 14},
	{"id": "future", "name": "Previsão", "cast": "marks", "phase": 1, "tele": 1.4, "k": 1.2, "n": 3, "r": 56, "beat": 0.5},
	{"id": "parade", "name": "Desfile", "cast": "edge_lines", "phase": 1, "tele": 0.7, "k": 1.0, "n": 5, "r": 220, "width": 34, "beat": 0.45},
	{"id": "fault", "name": "Fenda", "cast": "fissures", "phase": 1, "tele": 0.8, "k": 1.0, "n": 4, "len": 380, "width": 44, "beat": 0.3},
	{"id": "zero", "name": "Zero Absoluto", "cast": "sectors_close", "rage": true, "tele": 1.3, "k": 1.3, "rest": 1.5},
]

var _fail := false
var _holder: Node2D
var _pl: FakePlayer


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail = true
		push_error("FALHOU: " + msg)


func _member(kit_rows: Array) -> Gyms.Member:
	var m := Gyms.Member.new()
	m.dex = 131
	m.name = "Teste"
	m.hp = 10000.0
	m.every = 2.4
	m.dmg = 7.0
	m.bars = 3
	m.bar_bonus = 0.08
	m.ace = true
	m.types.append("ice")
	m.kit = Gyms.kit_from(kit_rows, m.types, "teste")
	m.rule = Gyms.rule_from({"id": "frost", "text": "O gelo acumula.", "frost_max": 3, "frost_decay_s": 4.0, "frost_slow_s": 1.4})
	return m


## Corpo e cérebro novos, com o kit de teste, ainda sem golpe automático (`_rest` alto).
func _brain(dmg_k := 1.4, bars_before := 0) -> Node:
	var body := FakeBody.new()
	_holder.add_child(body)
	body.position = Vector2(0, -150)
	var g: Node = (load("res://scripts/gym_mon.gd") as GDScript).new()
	body.add_child(g)
	var m := _member(KIT)
	m.bars_before = bars_before
	g.setup(m, dmg_k, 1.0, Color.WHITE, -1)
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


func _tick(g: Node, n: int) -> void:
	for _i in n:
		g._physics_process(DT)
		g.hazards._physics_process(DT)
		var b := g.body as FakeBody
		b.hold_t = maxf(0.0, b.hold_t - DT)
		_pl.slow_t = maxf(0.0, _pl.slow_t - DT)


func _free(g: Node) -> void:
	g.hazards.clear()
	g.body.queue_free()


func _reset_player(at := Vector2(40, 60)) -> void:
	_pl.position = at
	_pl.hits = 0
	_pl.taken = 0.0
	_pl.slow_t = 0.0
	_pl.conf_t = 0.0
	_pl.last_true = -1.0


func _run() -> void:
	await process_frame
	var cfg := root.get_node("RunConfig")
	cfg.set("mode", "normal")
	root.get_node("Rng").set("fixed_seed", 5)
	root.get_node("Rng").call("begin_run") # o autoload já sorteou a semente antes deste ponto
	Gyms.ensure()
	_holder = Node2D.new()
	_holder.add_to_group("world")
	root.add_child(_holder)
	_pl = FakePlayer.new()
	_pl.add_to_group("player")
	_holder.add_child(_pl)
	_reset_player()

	# 1) Carregamento: todo golpe resolve; combo por índice; use_gym herdado no nível 5 e sobrescrito.
	var m := _member(KIT)
	_check(m.kit.size() == KIT.size(), "kit com %d golpes (esperado %d)" % [m.kit.size(), KIT.size()])
	var phase1 := 0
	for mv in m.kit:
		_check(mv.cast >= 0 and mv.kit, "%s sem cast" % mv.id)
		_check(maxf(Gyms.league_tele_min, mv.tele) >= 0.3 and Gyms.league_tele_min >= 0.3, "%s aviso curto" % mv.id)
		if mv.phase == 1 and not mv.sub and not mv.rage:
			phase1 += 1
	_check(phase1 >= 3, "pelo menos 3 golpes na fase 1")
	var combo := m.kit[3]
	_check(combo.cast == Gyms.C_COMBO and combo.steps_use == PackedInt32Array([4, 4, 5]) and combo.steps_at.size() == 3, "passos do combo por índice")
	var hail := m.kit[2]
	var base := Gyms.gym_move("ice/hail")
	_check(base != null and hail.cast == Gyms.C_RAIN and hail.pattern == "rain" and hail.n == base.n + Gyms.lvl_n_add[4] and is_equal_approx(hail.tele, base.tele * Gyms.lvl_tele[4]) and hail.leave == Gyms.LEAVE_ICE, "use_gym herdado no nível 5")
	_check(m.kit[0].onhit == LegendHazards.ON_SLOW and m.kit[1].onhit == LegendHazards.ON_FROST and m.kit[14].fixed == 12.0, "onhit e dano fixo tipados")
	_check(m.kit[15].channel_done == Gyms.DONE_HEAL and is_equal_approx(m.kit[15].channel_break, 0.05), "canal tipado")
	_check(m.kit[KIT.size() - 1].rage and m.kit[KIT.size() - 1].big, "fúria é golpe grande")

	# 2) Ids repetidos dentro de um integrante (só os da lista intencional) e a Liga de produção.
	var gy := Gyms.Gym.new()
	var a := _member([{"id": "x1", "cast": "burst"}, {"id": "dragon-rage", "cast": "homing"}])
	var b := _member([{"id": "x1", "cast": "beam"}, {"id": "dragon-rage", "cast": "homing"}])
	gy.team = [a, b] as Array[Gyms.Member]
	_check(Gyms.kit_repeats(gy) == PackedStringArray(["x1"]), "repetição fora da lista: %s" % str(Gyms.kit_repeats(gy)))
	for lg in Gyms.league:
		_check(Gyms.kit_repeats(lg).is_empty(), "Liga %s com id repetido" % lg.leader)
		for mm in lg.team:
			_check(mm.kit.is_empty() or mm.slots == 0, "kit e sorteio juntos em %s" % mm.name)
	_check(is_equal_approx(Gyms.exposed_k, 1.25) and is_equal_approx(Gyms.bar_cd_cap, 1.35) and is_equal_approx(Gyms.league_tele_min, 0.3), "raiz da Liga")

	# 3) Nada fere no aviso e o pior caso fica ≤ 48 perigos (cada golpe de topo, 4 s).
	var worst := 0
	var worst_id := ""
	var g: Node = _brain()
	for i in g.moves.size():
		var mv: Gyms.Move = g.moves[i]
		if mv.sub:
			continue
		g.hazards.clear()
		g._ctx.tl.clear()
		g.op = 0
		g._busy_t = 0.0
		g._dash_phase = 0
		(g.body as FakeBody).taken_k = 1.0
		g.body.visible = true
		g.body.position = Vector2(0, -150)
		_reset_player()
		_check(g._kit_start(i), "%s não saiu" % mv.id)
		_check(g.move_label == mv.name and is_equal_approx(g.move_label_t, 1.2), "%s sem rótulo" % mv.id)
		var peak: int = g.hazards.count
		for f in 240:
			if f < 26:
				_check(_pl.hits == 0, "%s feriu no aviso (quadro %d)" % [mv.id, f])
			_tick(g, 1)
			peak = maxi(peak, g.hazards.count)
		if peak > worst:
			worst = peak
			worst_id = mv.id
	_check(worst <= 48, "pior caso %d perigos (%s)" % [worst, worst_id])
	print("ELITE_KITS pior caso=", worst, " (", worst_id, ")")
	_free(g)

	# 4) Fases pelas barras, fúria libera o golpe `rage`, cadência com teto bar_cd_cap.
	g = _brain(1.0, 12)
	var body := g.body as FakeBody
	for f in 200:
		var k: int = g._pick_kit()
		_check(k >= 0 and g.moves[k].phase == 1 and not g.moves[k].rage and not g.moves[k].sub, "fase 1 sorteou %s" % (g.moves[k].id if k >= 0 else "-"))
		g._last = k
	body.hp = body.max_hp * 0.6
	g._update_bars()
	_check(g.phase == 2, "fase 2 com uma barra perdida (%d)" % g.phase)
	var seen2 := false
	for f in 300:
		var k: int = g._pick_kit()
		_check(g.moves[k].phase <= 2 and not g.moves[k].rage, "fase 2 sorteou %s" % g.moves[k].id)
		seen2 = seen2 or g.moves[k].phase == 2
		g._last = k
	_check(seen2, "fase 2 não liberou golpe novo")
	body.hp = body.max_hp * 0.3
	g._update_bars()
	_check(g.phase == 3, "fase 3")
	g._physics_process(DT)
	_check(g.angry and g._pick_kit() == _ix(g, "zero"), "a fúria abre com o golpe de fúria")
	# Ás da Liga (bars_before 12): fator ×2,12 no dano, cadência para em ×1,35.
	var factor := 1.0 + 0.08 * float(12 + 2)
	_check(is_equal_approx(g.bar_factor, factor), "fator de barras %.3f" % g.bar_factor)
	var want_rest := 2.4 / Gyms.bar_cd_cap * Gyms.rage_cd_k
	_check(is_equal_approx(g._rest_of(g.moves[0]), want_rest), "pausa com teto: %.3f (esperado %.3f)" % [g._rest_of(g.moves[0]), want_rest])
	_check(is_equal_approx(g._kit_dmg(g.moves[0]), 7.0 * 1.0 * Gyms.lvl_dmg[4] * factor), "dano acumula as barras")
	_free(g)

	# 5) Mesma seed, mesma sequência.
	var seqs: Array[PackedInt32Array] = []
	for run in 2:
		(root.get_node("Rng").get("elite") as RandomNumberGenerator).seed = 4242
		g = _brain()
		var seq := PackedInt32Array()
		for f in 40:
			var k: int = g._pick_kit()
			seq.append(k)
			g._last = k
		seqs.append(seq)
		_free(g)
	_check(seqs[0] == seqs[1], "mesma seed deu outra sequência")

	# 6) Combo no tempo (±1 quadro) e depois Exposto: parado e com taken_k.
	g = _brain()
	body = g.body as FakeBody
	_reset_player()
	g._kit_start(_ix(g, "combo3"))
	var at := PackedInt32Array([0])
	var last: int = g.substeps
	_check(last == 1, "primeiro passo no quadro 0")
	for f in range(1, 200):
		_tick(g, 1)
		if g.substeps != last:
			last = g.substeps
			at.append(f)
		if g.op == 5:
			break
	_check(at.size() == 3 and absi(at[1] - 24) <= 1 and absi(at[2] - 48) <= 1, "passos do combo nos quadros %s" % str(at))
	_check(g.op == 5 and g.exposed() and is_equal_approx(body.taken_k, Gyms.exposed_k) and body.hold_t > 0.0, "Exposto depois do combo")
	var still := body.position
	_tick(g, 30)
	_check(body.position == still and g.op == 5, "Exposto deixa parado")
	_tick(g, 40)
	_check(g.op == 0 and is_equal_approx(body.taken_k, 1.0), "Exposto acaba")
	_free(g)

	# 7) Canal: interrompido por break_pct da vida, completo sem dano (cura 8%).
	g = _brain()
	body = g.body as FakeBody
	body.hp = 8000.0
	g._kit_start(_ix(g, "rest"))
	_tick(g, 30)
	body.hp -= body.max_hp * 0.051
	_tick(g, 2)
	_check(g.channels_broken == 1 and g.channels_done == 0 and g.op == 0, "canal não interrompeu")
	var hp0 := body.hp
	_tick(g, 10)
	g._busy_t = 0.0
	g._kit_start(_ix(g, "rest"))
	_tick(g, 160)
	_check(g.channels_done == 1 and is_equal_approx(body.hp, hp0 + body.max_hp * 0.08), "canal completo não curou 8%% (%.0f → %.0f)" % [hp0, body.hp])
	_free(g)

	# 8) Dano fixo: 12 × boss_dmg_mul, 100% real, sem ameaça nem barras.
	var mul := float(cfg.call("boss_dmg_mul"))
	g = _brain(3.3, 6)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "shade"))
	_check(g.hazards.count >= 1 and is_equal_approx(g.hazards.dmg[0], 12.0 * mul) and g.hazards.true_k[0] == 1.0, "dano fixo no perigo")
	_tick(g, 60)
	_check(_pl.hits == 1 and is_equal_approx(_pl.taken, 12.0 * mul) and _pl.last_true == 1.0, "dano fixo no jogador (%.2f, real %.2f)" % [_pl.taken, _pl.last_true])
	_free(g)

	# 9) Efeitos de acerto: lentidão, confusão, Frio (3 → lentidão), Bocejo atrasado, agarrão.
	g = _brain()
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "jab"))
	_tick(g, 40)
	_check(_pl.hits == 1 and _pl.slow_t > 1.0, "onhit slow")
	_reset_player(Vector2(0, -60))
	g.hazards.clear()
	g._kit_start(_ix(g, "kiss"))
	_tick(g, 90)
	_check(_pl.conf_t > 1.5, "onhit confuse")
	g.hazards.clear()
	_reset_player(Vector2(0, -60))
	g._kit_start(_ix(g, "yawn"))
	var slowed_at := -1
	for f in 300:
		_tick(g, 1)
		if slowed_at < 0 and _pl.slow_t > 0.0:
			slowed_at = f
		if _pl.hits > 0 and slowed_at >= 0:
			break
	_check(_pl.hits == 1 and slowed_at > 0, "Bocejo sem lentidão")
	g.hazards.clear()
	_reset_player(Vector2(0, 0))
	for n in 3:
		g.hazards.add_circle(Vector2.ZERO, 40.0, 0.0, 0.1, 0.2, 1.0, Color.WHITE)
		g.hazards.onhit[g.hazards.count - 1] = LegendHazards.ON_FROST
		_tick(g, 1)
		_check(_pl.slow_t == 0.0 or n == 2, "Frio antes do terceiro")
		_tick(g, 20)
	_check(g.frost == 0 and _pl.slow_t > 1.0, "Frio 3 → lentidão (frost %d, slow %.2f)" % [g.frost, _pl.slow_t])
	g.hazards.clear()
	_reset_player(Vector2(200, 0))
	g.body.position = Vector2(0, 0)
	var grab: int = g.hazards.add_circle(Vector2(200, 0), 40.0, 0.0, 0.1, 0.2, 1.0, Color.WHITE)
	g.hazards.onhit[grab] = LegendHazards.ON_GRAB
	g.hazards.onhit_s[grab] = 120.0
	_tick(g, 10)
	_check(_pl.hits == 1 and is_equal_approx(_pl.position.x, 80.0), "agarrão de 120 px (%.1f)" % _pl.position.x)
	_free(g)

	# 10) Casts novos e extraídos: geometria.
	g = _brain()
	_reset_player(Vector2(60, 100))
	g._kit_start(_ix(g, "wall"))
	_check(g.hazards.count == 2, "parede com vão: %d linhas" % g.hazards.count)
	if g.hazards.count == 2:
		var side: Vector2 = g.hazards.dir[0]
		var s_p: float = (_pl.global_position - g._ctx.center).dot(side)
		var e0: float = (g.hazards.pos[0] - g._ctx.center).dot(side) + g.hazards.reach[0]
		var e1: float = (g.hazards.pos[1] - g._ctx.center).dot(side)
		var lo := minf(e0, e1)
		var hi := maxf(e0, e1)
		_check(hi - lo >= 89.0 and (s_p <= lo - 119.0 or s_p >= hi + 119.0), "vão de %.0f px a %.0f/%.0f do jogador" % [hi - lo, lo - s_p, s_p - hi])
		_check(g.hazards.vel[0].length() > 200.0, "a parede anda")
	g.hazards.clear()
	g._kit_start(_ix(g, "coil"))
	var ci := 0
	_check(g.hazards.kind[ci] == LegendHazards.RING and is_equal_approx(g.hazards.spin[ci], 0.9), "coil")
	_tick(g, 60)
	var ga: float = g.hazards.gap_a[0]
	_tick(g, 30)
	_check(absf(angle_difference(ga, g.hazards.gap_a[0]) - 0.45) < 0.02, "abertura do anel gira (%.3f)" % angle_difference(ga, g.hazards.gap_a[0]))
	g.hazards.clear()
	g._kit_start(_ix(g, "cage"))
	_check(g.hazards.kind[0] == LegendHazards.RING and g.hazards.ring0[0] == g.hazards.reach[0] and (g.hazards.flags[0] & LegendHazards.F_ZONE) != 0, "cela")
	g.hazards.clear()
	g._kit_start(_ix(g, "cross"))
	_check(g.hazards.count == 2 and absf(g.hazards.dir[0].dot(g.hazards.dir[1])) < 0.01, "cruz")
	g.hazards.clear()
	var e := _ix(g, "elem")
	g._kit_start(e)
	var fire: int = g.hazards.count
	g.hazards.clear()
	g._kit_start(e)
	var ice: int = g.hazards.onhit[0]
	g.hazards.clear()
	g._kit_start(e)
	_check(fire == 2 and ice == LegendHazards.ON_SLOW and g.hazards.count == 3, "elementos fogo/gelo/trovão (%d, %d, %d)" % [fire, ice, g.hazards.count])
	g.hazards.clear()
	g._kit_start(_ix(g, "orbit"))
	_check(g.hazards.count == 6 and g.hazards.kind[0] == LegendHazards.BOLT and g.hazards.spin[0] != 0.0, "órbita")
	g.hazards.clear()
	g._kit_start(_ix(g, "swarm"))
	_check(g.hazards.count == 6 and is_equal_approx(g.hazards.pos[0].length(), 388.0), "enxame da borda")
	g.hazards.clear()
	g._kit_start(_ix(g, "sweep"))
	_check(g.hazards.count == 1 and absf(g.hazards.spin[0]) == 1.0 and (g.hazards.flags[0] & LegendHazards.F_AIM) != 0, "varredura")
	g.hazards.clear()
	g._kit_start(_ix(g, "hail"))
	var circles: int = g.hazards.count
	_check(circles == 2 * (Gyms.gym_move("ice/hail").n + Gyms.lvl_n_add[4]) and g.hazards.onhit[circles - 1] == LegendHazards.ON_SLOW, "granizo deixa placas de gelo (%d)" % circles)
	for id in ["blizzard", "shards", "twister", "thunder", "ball", "future", "parade", "fault", "zero"]:
		g.hazards.clear()
		g._ctx.tl.clear()
		g._kit_start(_ix(g, id))
		_tick(g, 150)
		_check(g.hazards.spawned > 0, "%s não soltou perigos" % id)
	_free(g)

	# 11) Corpo: salto segue o jogador até travar e cai na sombra; mergulho some; cavar persegue devagar; sumir e
	# reaparecer atrás; guarda com taken_k; espelho repete os 2 golpes seguintes.
	g = _brain()
	body = g.body as FakeBody
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "leap"))
	_check(body.visible and g.op == 1, "salto")
	_pl.position = Vector2(80, 30)
	_tick(g, 20)
	_check(g.hazards.pos[0] == Vector2(80, 30), "a sombra segue o jogador")
	_tick(g, 22)
	_pl.position = Vector2(-200, 0)
	_tick(g, 15)
	_check(g.op == 0 and body.position.distance_to(Vector2(80, 30)) < 1.0, "pouso na sombra travada (%s)" % str(body.position))
	g._busy_t = 0.0
	g.op = 0
	body.taken_k = 1.0
	g.hazards.clear()
	g._kit_start(_ix(g, "dive"))
	_check(not body.visible, "mergulho some")
	_tick(g, 70)
	_check(body.visible, "mergulho volta")
	g._busy_t = 0.0
	g.hazards.clear()
	body.position = Vector2(0, -200)
	_reset_player(Vector2(0, 200))
	g._kit_start(_ix(g, "dig"))
	_tick(g, 60)
	_check(not body.visible and g.hazards.pos[0].distance_to(Vector2(0, -200)) > 150.0 and g.hazards.pos[0].distance_to(Vector2(0, -200)) < 190.0, "cavar persegue a 170 px/s (%.0f)" % g.hazards.pos[0].distance_to(Vector2(0, -200)))
	_tick(g, 100)
	_check(body.visible and g.op == 0, "cavar sai")
	g._busy_t = 0.0
	g.hazards.clear()
	_reset_player(Vector2(0, 0))
	g._ctx.motion = Vector2(120, 0)
	g._prev_p = _pl.position
	_pl.position = Vector2(2, 0)
	g._kit_start(_ix(g, "punch"))
	_tick(g, 16)
	_check(body.visible and body.position.x < -60.0, "Soco Sombrio atrás do jogador (%s)" % str(body.position))
	g._busy_t = 0.0
	g.hazards.clear()
	g._kit_start(_ix(g, "guard"))
	_check(g.op == 3 and is_equal_approx(body.taken_k, 0.4), "guarda")
	var s0: int = g.substeps
	_tick(g, 95)
	_check(g.op == 0 and body.taken_k == 1.0 and g.substeps == s0 + 1, "guarda termina no golpe")
	g._busy_t = 0.0
	g.hazards.clear()
	g._kit_start(_ix(g, "mirror"))
	g._busy_t = 0.0
	g._kit_start(_ix(g, "jab"))
	g._busy_t = 0.0
	g._kit_start(_ix(g, "jab"))
	g._busy_t = 0.0
	g._kit_start(_ix(g, "jab"))
	_check(g.mimic_shots == 4, "espelho repete 2 golpes (%d)" % g.mimic_shots)
	_free(g)

	# 12) Golpe grande espera o evento da câmara.
	g = _brain()
	var arena: Node2D = (load("res://scripts/gym_arena.gd") as GDScript).new()
	var ev := BusyEvent.new()
	arena.mechanic = ev
	g._arena = arena
	ev.on = true
	for f in 200:
		var k: int = g._pick_kit()
		_check(not g.moves[k].big, "golpe grande durante o evento: %s" % g.moves[k].id)
		g._last = k
	ev.on = false
	var big := false
	for f in 200:
		var k: int = g._pick_kit()
		big = big or g.moves[k].big
		g._last = k
	_check(big, "golpe grande nunca sai")
	g._arena = null
	ev.free()
	arena.free()
	_free(g)

	# 13) WildEnemy: taken_k depois do teto de 1% por acerto.
	var w := Node2D.new()
	w.set_script(load("res://scripts/wild_enemy.gd"))
	_holder.add_child(w)
	var meta: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json")) as Dictionary).get("131", {})
	w.call("setup", {"dex": 131, "name": "Lapras", "hp": 10000.0, "idle": meta.get("Idle", {}), "walk": meta.get("Walk", {})})
	w.add_to_group("gym_member")
	var hp_a := float(w.get("hp"))
	w.call("hurt", 5000.0, "check")
	var cap_hit := hp_a - float(w.get("hp"))
	w.set("taken_k", 1.25)
	hp_a = float(w.get("hp"))
	w.call("hurt", 5000.0, "check")
	var exp_hit := hp_a - float(w.get("hp"))
	_check(is_equal_approx(cap_hit, 100.0) and is_equal_approx(exp_hit, 125.0), "teto e Exposto: %.0f e %.0f" % [cap_hit, exp_hit])
	w.queue_free()

	await process_frame
	print("check_elite_four_kits: OK" if not _fail else "check_elite_four_kits: FALHOU")
	quit(1 if _fail else 0)
