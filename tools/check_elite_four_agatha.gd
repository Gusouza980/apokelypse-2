extends SceneTree

## Agatha com kit fixo, fatia E3 (plano docs/plans/2026-12-12-elite-quatro-ataques.md §3.5, §4.3, §5.3, §7 E3 e §18), com
## os Pokémon de produção (data/elite_four.json). Confere: regra Engano (as iscas têm LegendHazards.F_FAKE e nunca ferem; o
## verdadeiro tem F_SHADOW: "só a cópia real fere e só ela tem a sombra"); Duplicata (3 linhas cruzam o jogador e só a real
## fere; o corpo some sem dano e reaparece na real; 2 cópias DC_FAKE); Soco Sombrio (some, reaparece atrás pelo rumo do
## jogador; o soco real atrás e a isca na frente; seguir em frente escapa); Sombra Noturna (3 pares real + isca, 12 de dano
## fixo × dificuldade, 100% real, sem barras); Lambida (reaparece a 90 px, cone com lentidão 1,0 s); Hipnose (espiral que
## abre do corpo e confunde 2 s); Olhar Malicioso (a arena fecha até r 200 e fica 5 s: fora fere por tique, dentro não);
## Revoada (6 morcegos com sombra e 3 iscas); Rasante (2 passagens e 8 poças de veneno); Tóxico (3 zonas de 4,5 s); Bote (2
## investidas); Enrolar (abertura girando −1,1 rad/s); Lixo Tóxico (3 marcas e poças); Troca de Pele (a pele fica, é a
## verdadeira e explode aos 1,2 s enquanto ele foge); Bola Sombria (2 salvas, 3 na fase 3); Bomba de Lodo (poças);
## Comedor de Sonhos (só com o jogador confuso no fim da Hipnose; cura 4% no acerto); Pesadelo (escuridão de 5 s depois do
## aviso, 2 Socos Sombrios; acaba se ele cai); Desfile Fantasma (5 clones numerados a 220 px, cada linha cruza o jogador,
## Exposto 1,5 s); golpe que confunde fora com o jogador confuso; kits e ids (§5.3, sem repetição, ≥ 3 golpes por fase),
## aviso ≥ 0,3 s sem ferir, fases e fúria, pior caso ≤ 48 perigos e mesma seed = mesma sequência.
## Uso: tools/run_checks.sh elite_four_agatha (passo fixo)
## O GymMon é carregado em tempo de execução (usa autoloads): `g` fica sem tipo; GymMon.OP_*: 0 parado, 1 salto/cavar,
## 2 sumido (blink), 3 guarda, 4 canal, 5 Exposto; DC_FAKE 1, DC_SHED 2, DC_CLONE 3.

const DT := 1.0 / 60.0
const KITS := {
	0: ["shadow-punch", "confuse-ray", "toxic", "double-team"],
	1: ["supersonic", "swoop", "poison-fang", "zubat-swarm"],
	2: ["night-shade", "lick", "hypnosis", "mean-look"],
	3: ["glare", "strike", "wrap", "gunk-shot", "shed-skin"],
	4: ["shadow-ball", "sludge-bomb", "dream-eater", "nightmare", "phantom-parade"],
}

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
var _agatha: Gyms.Gym
var _freeze := true ## nos testes de golpe isolado, nenhum golpe novo começa depois do que está em curso


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail = true
		push_error("FALHOU: " + msg)


## Cérebro novo do Pokémon `j` da Agatha, parado (`_rest` alto), com o jogador falso e a arena centrada na origem.
func _brain(j: int) -> Node:
	var body := FakeBody.new()
	_holder.add_child(body)
	body.position = Vector2(0, -150)
	var m: Gyms.Member = _agatha.team[j]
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


## Perigos que ainda ferem ou avisam (fora o eco, que é só desenho: §17 e §19).
func _live(g: Node) -> int:
	var n := 0
	for h in g.hazards.count:
		if g.hazards.t[h] < g.hazards.tele[h] + g.hazards.act[h]:
			n += 1
	return n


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


func _idle(g: Node) -> void:
	g.hazards.clear()
	g._ctx.tl.clear()
	g.op = 0
	g._busy_t = 0.0
	g._cur = -1
	g._dash_phase = 0
	g._rest = 1.0e9
	g.decoy_t.fill(0.0)
	g.dark_t = 0.0
	g.dark_wait = 0.0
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


func _fake(hz: LegendHazards, h: int) -> bool:
	return (hz.flags[h] & LegendHazards.F_FAKE) != 0


func _shadow(hz: LegendHazards, h: int) -> bool:
	return (hz.flags[h] & LegendHazards.F_SHADOW) != 0


## Quantos perigos reais (sem F_FAKE) e iscas de um tipo existem agora: Vector2i(reais, iscas).
func _split(g: Node, kind: int) -> Vector2i:
	var out := Vector2i.ZERO
	for h in g.hazards.count:
		if g.hazards.kind[h] != kind:
			continue
		if _fake(g.hazards, h):
			out.y += 1
		else:
			out.x += 1
	return out


## Engano: toda isca tem dano 0, sem sombra e sem efeito; todo real do golpe com iscas tem sombra.
func _deceit_ok(g: Node, who: String) -> void:
	var hz: LegendHazards = g.hazards
	for h in hz.count:
		if _fake(hz, h):
			_check(hz.dmg[h] == 0.0 and not _shadow(hz, h) and hz.onhit[h] == LegendHazards.ON_NONE and (hz.flags[h] & LegendHazards.F_PULL) == 0, "%s: isca com dano, sombra ou efeito" % who)
		else:
			_check(_shadow(hz, h), "%s: o verdadeiro sem sombra" % who)


func _decoys(g: Node, kind: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in g.DECOY_MAX:
		if g.decoy_t[k] > 0.0 and g.decoy_kind[k] == kind:
			out.append(g.decoy_at[k])
	return out


func _run() -> void:
	await process_frame
	var cfg := root.get_node("RunConfig")
	cfg.set("mode", "normal")
	root.get_node("Rng").set("fixed_seed", 7)
	root.get_node("Rng").call("begin_run") # o autoload já sorteou a semente antes deste ponto
	Gyms.ensure()
	_agatha = Gyms.league[2]
	_holder = Node2D.new()
	root.add_child(_holder)
	_pl = FakePlayer.new()
	_pl.add_to_group("player")
	_holder.add_child(_pl)
	_reset_player()
	var fixed_k := float(cfg.call("boss_dmg_mul"))

	# 1) Dados: regra Engano, kits do §5.3, sem sorteio, sem repetição, aviso mínimo, ≥ 3 golpes distintos em cada fase.
	var rule := _agatha.rule
	_check(rule != null and rule.id == "deceit" and rule.name == "Engano" and rule.text != "" and is_equal_approx(rule.fake_alpha, 0.5), "regra Engano")
	_check(Gyms.kit_repeats(_agatha).is_empty(), "ids repetidos na Agatha: %s" % str(Gyms.kit_repeats(_agatha)))
	for j in _agatha.team.size():
		var m: Gyms.Member = _agatha.team[j]
		_check(m.rule == rule and m.slots == 0 and is_equal_approx(m.dmg, 9.0) and is_equal_approx(m.every, 2.2), "%s: regra, dmg 9, every 2,2 e sem slots" % m.name)
		var top := PackedStringArray()
		var p1 := 0
		var later := 0
		var rage := 0
		var per_phase := PackedInt32Array([0, 0, 0])
		for mv in m.kit:
			_check(mv.tele >= 0.3 or mv.cast == Gyms.C_COMBO, "%s/%s aviso curto (%.2f)" % [m.name, mv.id, mv.tele])
			if mv.sub:
				continue
			top.append(mv.id)
			if mv.rage:
				rage += 1
			else:
				for ph in 3:
					per_phase[ph] += 1 if mv.phase <= ph + 1 else 0
				if mv.phase == 1:
					p1 += 1
				else:
					later += 1
		_check(top == PackedStringArray(KITS[j]), "%s: kit %s" % [m.name, str(top)])
		_check(p1 >= 3 and later >= 1, "%s: %d golpes na fase 1 e %d depois" % [m.name, p1, later])
		_check(per_phase[0] >= 3 and per_phase[1] >= 3 and per_phase[2] >= 4, "%s: golpes por fase %s" % [m.name, str(per_phase)])
		_check(rage == (1 if m.ace else 0), "%s: golpe de fúria só no ás" % m.name)
	for m in Gyms.league[3].team: # Lance tem kit desde o E4 (check_elite_four_lance)
		_check(not m.kit.is_empty() and m.slots == 0, "Lance/%s sem kit ou com sorteio" % m.name)

	# 2) A isca nunca fere: um círculo e a cópia-isca dele em cima do jogador; só o original fere.
	var g: Node = _brain(0)
	var body := g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 0))
	var z0: int = g.hazards.add_circle(Vector2.ZERO, 40.0, 0.0, 0.1, 0.3, 5.0, Color.WHITE)
	g.hazards.onhit[z0] = LegendHazards.ON_SLOW
	g.hazards.onhit_s[z0] = 1.0
	var zf: int = g.hazards.copy_fake(z0, 0.5)
	_check(zf >= 0 and _fake(g.hazards, zf) and g.hazards.dmg[zf] == 0.0 and g.hazards.onhit[zf] == 0 and is_equal_approx(g.hazards.tint[zf].a, 0.5), "copy_fake: isca sem dano, sem efeito, meio transparente")
	g.hazards.make_fake(z0, 0.5)
	_tick(g, 30)
	_check(_pl.hits == 0 and _pl.slow_t == 0.0, "a isca não fere nem deixa lento")
	_free(g)

	# 3) Gengar: Duplicata, Soco Sombrio, Tóxico.
	g = _brain(0)
	body = g.body as FakeBody
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 40))
	g._kit_start(_ix(g, "double-team"))
	var lines := _split(g, LegendHazards.LINE)
	_check(lines == Vector2i(1, 2), "Duplicata: 1 linha real e 2 iscas (%s)" % str(lines))
	_deceit_ok(g, "Duplicata")
	var real_from := Vector2.INF
	for h in g.hazards.count:
		if not _fake(g.hazards, h):
			real_from = g.hazards.pos[h]
		_check(absf(g.hazards.pos[h].distance_to(_pl.position) - 170.0) < 1.0, "Duplicata: corpos a 170 px do jogador")
	var copies := _decoys(g, 1)
	_check(copies.size() == 2 and not copies.has(real_from) and g.blink_to == real_from, "Duplicata: 2 cópias-isca e o corpo vai para a real")
	_check(g.op == 2 and not body.visible and body.taken_k == 0.0, "Duplicata: o corpo some sem receber dano")
	_tick(g, 16)
	_check(g.op == 0 and body.visible and body.taken_k == 1.0 and body.position == real_from, "Duplicata: reaparece na verdadeira (%s)" % str(body.position))
	_tick(g, 50)
	_check(_pl.hits == 1, "Duplicata: as 3 linhas cruzam o jogador e só a real fere (%d)" % _pl.hits)
	_check(_decoys(g, 1).is_empty(), "Duplicata: as cópias somem com o golpe")
	# Soco Sombrio: o jogador corre para +x; o corpo reaparece atrás (−x), o soco real atrás dele e a isca na frente.
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._ctx.motion = Vector2(126, 0)
	g._prev_p = _pl.position
	g._kit_start(_ix(g, "shadow-punch"))
	g._ctx.motion = Vector2(126, 0)
	var circ := _split(g, LegendHazards.CIRCLE)
	_check(circ == Vector2i(1, 1), "Soco Sombrio: um soco real e uma isca (%s)" % str(circ))
	_deceit_ok(g, "Soco Sombrio")
	for h in g.hazards.count:
		if _fake(g.hazards, h):
			_check(g.hazards.pos[h].x > 50.0 and absf(g.hazards.pos[h].x - 60.0) < 1.0, "Soco Sombrio: a isca na frente (%s)" % str(g.hazards.pos[h]))
		else:
			_check(absf(g.hazards.pos[h].x + 60.0) < 1.0 and is_equal_approx(g.hazards.rad[h], 58.0), "Soco Sombrio: o real 60 px atrás, r 58 (%s)" % str(g.hazards.pos[h]))
	_check(absf(g.blink_to.x + 110.0) < 1.0 and not body.visible and body.taken_k == 0.0, "Soco Sombrio: some e vai reaparecer 110 px atrás")
	# E3v (§19): skin da Agatha na família elite, eco ligado, e o desenho do punho sai do ponto de chegada (isca espelhada).
	_check(g.E4_DRAWN[2] and is_equal_approx(g.hazards.echo, g.E4_ECHO), "E3v: Agatha desenhada, com eco")
	for h in g.hazards.count:
		var e4: int = g.hazards.skin[h] - LegendHazards.SK_E4_0
		_check(e4 == LegendHazards.E4_PER_STAGE * 2 + int(g.E4_SKINS[2]["shadow-punch"]), "E3v: Soco Sombrio com a skin da Agatha (%d)" % e4)
		var fake: bool = (g.hazards.flags[h] & LegendHazards.F_FAKE) != 0
		_check(absf(g.hazards.dir[h].x - (-1.0 if fake else 1.0)) < 0.01 and absf(g.hazards.reach[h] - 50.0) < 1.0, "E3v: o punho vem do corpo que reaparece (%s, %.0f)" % [str(g.hazards.dir[h]), g.hazards.reach[h]])
	copies = _decoys(g, 1)
	_check(copies.size() == 1 and absf(copies[0].x - 110.0) < 1.0, "Soco Sombrio: a cópia-isca do corpo na frente (%s)" % str(copies))
	_tick(g, 16)
	_check(body.visible and absf(body.position.x + 110.0) < 1.0, "Soco Sombrio: reaparece atrás")
	_tick(g, 30)
	_check(_pl.hits == 1, "Soco Sombrio: parado, leva só o real (%d)" % _pl.hits)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._ctx.motion = Vector2(126, 0)
	g._prev_p = _pl.position
	g._kit_start(_ix(g, "shadow-punch"))
	for f in 40:
		_pl.position += Vector2(126.0 * DT, 0.0) # segue em frente, pela isca
		g._ctx.motion = Vector2(126, 0)
		g._prev_p = _pl.position
		_tick(g, 1)
	_check(_pl.hits == 0, "Soco Sombrio: seguir em frente (pela isca) escapa")
	_idle(g)
	_reset_player(Vector2(0, 60))
	g._kit_start(_ix(g, "toxic"))
	_check(g.hazards.count == 3 and (g.hazards.flags[0] & LegendHazards.F_ZONE) != 0 and is_equal_approx(g.hazards.act[0], 4.5) and is_equal_approx(g.hazards.rad[0], 36.0), "Tóxico: 3 zonas r 36 de 4,5 s")
	_free(g)

	# 4) Golbat: Revoada com iscas, Rasante com poças, Supersônico confunde.
	g = _brain(1)
	body = g.body as FakeBody
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "zubat-swarm"))
	var bats := _split(g, LegendHazards.BOLT)
	_check(bats == Vector2i(6, 3), "Revoada: 6 morcegos e 3 iscas (%s)" % str(bats))
	_deceit_ok(g, "Revoada")
	var h0: int = g.hazards.hits_taken
	_tick(g, 150)
	_check(g.hazards.hits_taken - h0 <= 6 and _pl.hits <= 6, "Revoada: as iscas não ferem (%d acertos)" % _pl.hits)
	_idle(g)
	_reset_player(Vector2(0, 100))
	var dz: int = g.dashes
	g._kit_start(_ix(g, "swoop"))
	var pools := 0
	var exposed := false
	for f in 260:
		_tick(g, 1)
		exposed = exposed or g.op == 5
		var n := 0
		for h in g.hazards.count:
			if (g.hazards.flags[h] & LegendHazards.F_ZONE) != 0 and g.hazards.dmg[h] > 0.0 and is_equal_approx(g.hazards.rad[h], 24.0):
				n += 1
		pools = maxi(pools, n)
	_check(g.dashes == dz + 2 and pools >= 7 and exposed, "Rasante: 2 passagens, poças de veneno (%d) e Exposto" % pools)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "supersonic"))
	_tick(g, 60)
	_check(_pl.hits == 1 and _pl.conf_t > 0.0, "Supersônico confunde")
	# Golpe que confunde fica fora com o jogador confuso (e a Hipnose do Comedor de Sonhos também, ver abaixo).
	_pl.conf_t = 3.0
	for f in 30:
		var k: int = g._pick_kit()
		_check(k >= 0 and g.moves[k].onhit != LegendHazards.ON_CONFUSE, "com o jogador confuso saiu %s" % (g.moves[k].id if k >= 0 else "-"))
		g._last = k
	_free(g)

	# 5) Haunter: Sombra Noturna (dano fixo com isca), Lambida, Hipnose, Olhar Malicioso.
	g = _brain(2)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 0))
	var sp0: int = g.hazards.spawned
	g._kit_start(_ix(g, "night-shade"))
	_check(_split(g, LegendHazards.CIRCLE) == Vector2i(1, 1), "Sombra Noturna: o 1º par real + isca")
	for h in g.hazards.count:
		_check(g.hazards.pos[h].distance_to(_pl.position) < 50.0 + 12.0, "Sombra Noturna: o par cobre o jogador")
	_tick(g, 31)
	_check(_split(g, LegendHazards.CIRCLE) == Vector2i(2, 2), "Sombra Noturna: o 2º par aos 0,5 s")
	_deceit_ok(g, "Sombra Noturna")
	_tick(g, 39)
	_check(g.hazards.spawned - sp0 == 6, "Sombra Noturna: 3 pares (%d perigos)" % (g.hazards.spawned - sp0))
	_tick(g, 60)
	_check(_pl.hits == 3 and is_equal_approx(_pl.last_dmg, 12.0 * fixed_k) and is_equal_approx(_pl.last_tf, 1.0), "Sombra Noturna: 3 acertos de 12 × dificuldade, 100%% real (%d, %.2f)" % [_pl.hits, _pl.last_dmg])
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "night-shade"))
	_tick(g, 60)
	_check(is_equal_approx(_pl.last_dmg, 12.0 * fixed_k), "Sombra Noturna: o dano fixo ignora as barras (%.2f)" % _pl.last_dmg)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "lick"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.CONE and is_equal_approx(g.hazards.rad[0], 0.6) and is_equal_approx(g.hazards.reach[0], 140.0), "Lambida: cone half 0,6 e 140 px")
	_check(absf(g.blink_to.distance_to(_pl.position) - 90.0) < 1.0 and g.blink_to.y < 0.0 and not body.visible, "Lambida: some e reaparece a 90 px, do lado dele (%s)" % str(g.blink_to))
	_tick(g, 45)
	_check(_pl.hits == 1 and _pl.slow_t > 0.0 and body.visible, "Lambida: acerta e deixa lento")
	_idle(g)
	_reset_player(Vector2(0, 0)) # 150 px do corpo
	g._kit_start(_ix(g, "hypnosis"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.RING and g.hazards.pos[0] == body.position and is_equal_approx(g.hazards.ring0[0], 24.0) and is_equal_approx(g.hazards.reach[0], 340.0), "Hipnose: espiral 24 → 340 no corpo")
	g.hazards.gap_a[0] = (body.position - _pl.position).angle() # a abertura longe do jogador
	g.hazards.spin[0] = 0.0
	_tick(g, 140)
	_check(_pl.hits >= 1 and _pl.conf_t > 0.0, "Hipnose: confunde quem fica na espiral")
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(300, 0))
	g._kit_start(_ix(g, "mean-look"))
	_check(g.hazards.count == 2 and g.hazards.kind[0] == LegendHazards.RING and g.hazards.pos[0] == Vector2.ZERO, "Olhar Malicioso: 2 anéis no centro da arena")
	_tick(g, 59)
	_check(_pl.hits == 0, "Olhar Malicioso: nada fere no aviso")
	_tick(g, 90) # fechou (1,0 s) e já fica
	var outside: int = _pl.hits
	_check(outside >= 1, "Olhar Malicioso: fora de r 200 fere")
	_reset_player(Vector2(150, 0))
	_tick(g, 60)
	_check(_pl.hits == 0, "Olhar Malicioso: dentro de r 200 não fere")
	_tick(g, 205) # 4,9 s depois de fechar (quadro 414)
	_check(g.hazards.count == 1, "Olhar Malicioso: a arena fica pequena por 5 s")
	_tick(g, 12)
	_check(_live(g) == 0, "Olhar Malicioso: depois de 5 s ela volta") # o anel que ficou só ecoa (E3v, §19)
	_free(g)

	# 6) Arbok: Bote, Enrolar, Lixo Tóxico, Troca de Pele, Olhar Paralisante.
	g = _brain(3)
	body = g.body as FakeBody
	_to_phase(g, 3)
	_idle(g)
	_reset_player(Vector2(0, 100))
	dz = g.dashes
	g._kit_start(_ix(g, "strike"))
	exposed = false
	for f in 120:
		_tick(g, 1)
		exposed = exposed or g.op == 5
	_check(g.dashes == dz + 2 and exposed, "Bote: 2 investidas e Exposto")
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "wrap"))
	_check(g.hazards.count == 1 and is_equal_approx(g.hazards.ring0[0], 240.0) and is_equal_approx(g.hazards.reach[0], 80.0), "Enrolar: 240 → 80")
	_tick(g, 60)
	var ga: float = g.hazards.gap_a[0]
	_tick(g, 30)
	_check(absf(angle_difference(ga, g.hazards.gap_a[0]) + 0.55) < 0.02, "Enrolar: a abertura gira −1,1 rad/s (%.3f)" % angle_difference(ga, g.hazards.gap_a[0]))
	_idle(g)
	_reset_player(Vector2(0, 60))
	g._kit_start(_ix(g, "gunk-shot"))
	_tick(g, 150)
	pools = 0
	for h in g.hazards.count:
		if (g.hazards.flags[h] & LegendHazards.F_ZONE) != 0 and is_equal_approx(g.hazards.rad[h], 34.0) and is_equal_approx(g.hazards.act[h], 3.5) and g.hazards.dmg[h] > 0.0:
			pools += 1
	_check(pools == 3, "Lixo Tóxico: 3 poças de veneno r 34 de 3,5 s (%d)" % pools)
	_idle(g)
	_reset_player(Vector2(0, -60)) # perto da pele
	var skin_at := body.position
	g._kit_start(_ix(g, "shed-skin"))
	var shed := _decoys(g, 2)
	_check(g.hazards.count == 1 and _shadow(g.hazards, 0) and g.hazards.pos[0] == skin_at and is_equal_approx(g.hazards.rad[0], 90.0) and shed.size() == 1 and shed[0] == skin_at, "Troca de Pele: a pele (com sombra) fica onde ele estava")
	var d_start := body.position.distance_to(_pl.position)
	var hit_f := -1
	for f in range(1, 90):
		_tick(g, 1)
		if hit_f < 0 and _pl.hits > 0:
			hit_f = f
	_check(body.position.distance_to(_pl.position) > d_start + 100.0, "Troca de Pele: ele foge (%.0f → %.0f)" % [d_start, body.position.distance_to(_pl.position)])
	_check(absi(hit_f - 51) <= 1 and _pl.hits == 1, "Troca de Pele: a pele explode aos 0,85 s (quadro %d)" % hit_f)
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "glare"))
	_tick(g, 60)
	_check(_pl.hits == 1 and _pl.slow_t > 1.0, "Olhar Paralisante: lentidão 2 s")
	_free(g)

	# 7) Gengar ás: Bola Sombria, Bomba de Lodo, Comedor de Sonhos, Pesadelo, Desfile Fantasma.
	g = _brain(4)
	body = g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "shadow-ball"))
	_check(g.hazards.count == 9, "Bola Sombria: 2 salvas (5 + 4) na fase 1 (%d)" % g.hazards.count)
	_to_phase(g, 3)
	_idle(g)
	g._kit_start(_ix(g, "shadow-ball"))
	_check(g.hazards.count == 14, "Bola Sombria: 3 salvas na fase 3 (%d)" % g.hazards.count)
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "sludge-bomb"))
	_tick(g, 2)
	pools = 0
	for h in g.hazards.count:
		pools += 1 if (g.hazards.flags[h] & LegendHazards.F_ZONE) != 0 and is_equal_approx(g.hazards.rad[h], 36.0) and is_equal_approx(g.hazards.act[h], 3.0) else 0
	_check(pools == 3, "Bomba de Lodo: 3 poças r 36 de 3 s (%d)" % pools)
	# Comedor de Sonhos: longe da Hipnose = sem mordida; confuso no fim dela = mordida r 80 e cura 4%.
	_idle(g)
	_reset_player(Vector2(0, 420)) # fora do alcance da espiral (340)
	var de := _ix(g, "dream-eater")
	var skips: int = g.cond_skips
	g._kit_start(de)
	_tick(g, 230)
	_check(g.cond_skips == skips + 1 and _pl.hits == 0 and g.heals == 0, "Comedor de Sonhos: sem confusão, sem mordida")
	_idle(g)
	_reset_player(Vector2(0, 0))
	body.hp = body.max_hp * 0.5
	g._kit_start(de)
	for h in g.hazards.count:
		g.hazards.gap_a[h] = (body.position - _pl.position).angle()
		g.hazards.spin[h] = 0.0
	var bite := false
	for f in 240:
		_tick(g, 1)
		for h in g.hazards.count:
			bite = bite or (g.hazards.kind[h] == LegendHazards.CIRCLE and is_equal_approx(g.hazards.rad[h], 80.0))
	_check(bite and g.heals == 1 and is_equal_approx(body.hp, body.max_hp * 0.54), "Comedor de Sonhos: confuso, leva a mordida e ele cura 4%% (%.3f)" % (body.hp / body.max_hp))
	_pl.conf_t = 3.0
	for f in 30:
		var k: int = g._pick_kit()
		_check(k != de, "Comedor de Sonhos sai com o jogador confuso")
		g._last = k
	_pl.conf_t = 0.0
	# Pesadelo: aviso de 0,8 s, depois 5 s de escuro com visão 190; 2 Socos Sombrios no escuro.
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._ctx.motion = Vector2(100, 0)
	var sub0: int = g.substeps
	g._kit_start(_ix(g, "nightmare"))
	_check(is_equal_approx(g.dark_wait, 0.8) and g.dark_t == 0.0 and is_equal_approx(g.dark_r, 190.0), "Pesadelo: aviso da escuridão")
	var dark_f := 0
	var hidden := 0
	var was_vis := true
	for f in 400:
		g._ctx.motion = Vector2(100, 0)
		_tick(g, 1)
		if g.dark_t > 0.0:
			dark_f += 1
		if was_vis and not body.visible:
			hidden += 1
		was_vis = body.visible
	_check(absi(dark_f - 300) <= 1, "Pesadelo: 5 s de escuro (%d quadros)" % dark_f)
	_check(hidden == 2 and g.substeps == sub0 + 3, "Pesadelo: 2 Socos Sombrios (sumiu %d vezes, %d passos)" % [hidden, g.substeps - sub0])
	_idle(g)
	g._kit_start(_ix(g, "nightmare"))
	_tick(g, 60)
	_check(g.dark_t > 0.0, "Pesadelo: escuro")
	body.hp = 0.0
	_tick(g, 1)
	_check(g.dark_t == 0.0 and g.dark_wait == 0.0, "Pesadelo: o escuro acaba quando ele cai")
	body.hp = body.max_hp * 0.3
	# Desfile Fantasma: 5 clones numerados a 220 px do jogador, cada linha cruza o jogador, Exposto 1,5 s.
	_idle(g)
	g.angry = true
	_reset_player(Vector2(30, 60))
	g._kit_start(_ix(g, "phantom-parade"))
	var clones := 0
	var ords := PackedInt32Array()
	for k in g.DECOY_MAX:
		if g.decoy_t[k] > 0.0 and g.decoy_kind[k] == 3:
			clones += 1
			ords.append(g.decoy_ord[k])
			_check(absf(g.decoy_at[k].distance_to(_pl.position) - 220.0) < 1.0, "Desfile: clone a 220 px")
	ords.sort()
	_check(clones == 5 and ords == PackedInt32Array([0, 1, 2, 3, 4]), "Desfile: 5 clones numerados (%s)" % str(ords))
	_check(g.hazards.count == 5, "Desfile: 5 linhas")
	_deceit_ok(g, "Desfile")
	for h in g.hazards.count:
		var to: Vector2 = _pl.position - g.hazards.pos[h]
		var off: float = absf(to.cross(g.hazards.dir[h]))
		_check(off < 1.0 and to.dot(g.hazards.dir[h]) > 0.0, "Desfile: a linha %d cruza o jogador" % h)
	var rec_f := 0
	for f in 300:
		_tick(g, 1)
		if g.op == 5:
			rec_f += 1
	_check(absi(rec_f - 90) <= 2, "Desfile: Exposto de 1,5 s (%d quadros)" % rec_f)
	g.angry = false
	_free(g)

	# 8) Aviso ≥ 0,3 s e nada fere no aviso (cada golpe de topo, na fase 3, o ás em fúria).
	for j in _agatha.team.size():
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
	for j in _agatha.team.size():
		var runs: Array[PackedStringArray] = []
		for run in 2:
			(root.get_node("Rng").get("elite") as RandomNumberGenerator).seed = 9300 + j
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
					body.hp = keep # a cura do Comedor de Sonhos não muda a fase do teste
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
		print("AGATHA %s: %d golpes em 135 s: %s" % [_agatha.team[j].name, runs[0].size(), " ".join(runs[0].slice(0, 12))])
	_check(worst <= 48, "pior caso %d perigos (%s)" % [worst, worst_who])
	print("AGATHA pior caso=", worst, " ", worst_who)

	await process_frame
	print("check_elite_four_agatha: OK" if not _fail else "check_elite_four_agatha: FALHOU")
	quit(1 if _fail else 0)
