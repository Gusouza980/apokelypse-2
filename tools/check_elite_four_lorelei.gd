extends SceneTree

## Lorelei com kit fixo, fatia E1 (plano docs/plans/2026-12-12-elite-quatro-ataques.md §4.1, §5.1 e §7 E1), com os
## Pokémon de produção (data/elite_four.json). Confere: regra Geada (Frio 1–3, decai em 4 s, o terceiro dá slow_t de
## 1,4 s e zera), placas de gelo sem dano e com lentidão (Granizo, Deslize Glacial, Zero Absoluto), parede do Surfar
## (vão ≥ 90 px a ≥ 120 px do jogador projetado, 2 paredes na fase 3 com o vão do outro lado, a onda arrasta), Ócio
## (cura 8% sem dano, nada com dano), Recolher (guarda × 0,4 e termina no Canhão de Espinhos), Quebra-Concha (uma vez ao
## chegar a fase 3, depois pausa × 0,7 e dano recebido × 1,25), Espelho Gélido (repete os 2 golpes seguintes com k 0,5),
## Dança Gélida (inverte o giro só na fase 3), Bocejo, Hidrobomba (empurra), Chifre de Gelo (duas investidas inteiras),
## Pancada (voa e pousa na sombra travada), Onda Mental, troca do golpe que confunde quando o jogador já está confuso,
## kits e ids (§5.1, sem repetição), aviso ≥ 0,3 s sem ferir, fases e fúria, pior caso ≤ 48 perigos e mesma seed = mesma
## sequência.
## Uso: tools/run_checks.sh elite_four_lorelei (passo fixo)
## O GymMon é carregado em tempo de execução (usa autoloads): `g` fica sem tipo; GymMon.OP_*: 0 parado, 1 salto,
## 3 guarda, 4 canal, 5 Exposto.

const DT := 1.0 / 60.0
const KITS := {
	87: ["aurora-beam", "icy-slide", "hail", "icy-wave", "ice-horn"],
	91: ["spike-cannon", "icicle-spear", "withdraw", "ice-spikes", "shell-smash"],
	80: ["future-sight", "yawn", "hydro-pump", "slack-off", "psychic"],
	124: ["sweet-kiss", "ice-punch", "frost-spin", "mirror-ice"],
	131: ["blizzard", "surf", "confuse-ray", "body-slam", "sheer-cold"],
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
var _lorelei: Gyms.Gym


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail = true
		push_error("FALHOU: " + msg)


## Cérebro novo do Pokémon `j` da Lorelei, parado (`_rest` alto), com o jogador falso e a arena centrada na origem.
func _brain(j: int) -> Node:
	var body := FakeBody.new()
	_holder.add_child(body)
	body.position = Vector2(0, -150)
	var m: Gyms.Member = _lorelei.team[j]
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


func _run() -> void:
	await process_frame
	var cfg := root.get_node("RunConfig")
	cfg.set("mode", "normal")
	root.get_node("Rng").set("fixed_seed", 7)
	root.get_node("Rng").call("begin_run") # o autoload já sorteou a semente antes deste ponto
	Gyms.ensure()
	_lorelei = Gyms.league[0]
	_holder = Node2D.new()
	root.add_child(_holder)
	_pl = FakePlayer.new()
	_pl.add_to_group("player")
	_holder.add_child(_pl)
	_reset_player()

	# 1) Dados: regra Geada, kits do §5.1, sem sorteio, sem repetição, aviso mínimo, canal sem Exposto.
	var rule := _lorelei.rule
	_check(rule != null and rule.id == "frost" and rule.name == "Geada" and rule.frost_max == 3 and is_equal_approx(rule.frost_decay_s, 4.0) and is_equal_approx(rule.frost_slow_s, 1.4) and rule.text != "", "regra Geada")
	_check(Gyms.kit_repeats(_lorelei).is_empty(), "ids repetidos na Lorelei: %s" % str(Gyms.kit_repeats(_lorelei)))
	for j in _lorelei.team.size():
		var m: Gyms.Member = _lorelei.team[j]
		_check(m.rule == rule and m.slots == 0 and is_equal_approx(m.dmg, 7.0) and is_equal_approx(m.every, 2.4), "%s: regra, dmg 7, every 2,4 e sem slots" % m.name)
		var top := PackedStringArray()
		var p1 := 0
		var later := 0
		var rage := 0
		for mv in m.kit:
			_check(maxf(Gyms.league_tele_min, mv.tele) >= 0.3, "%s/%s aviso curto" % [m.name, mv.id])
			_check(mv.cast != Gyms.C_CHANNEL or mv.recover == 0.0, "%s/%s canal com Exposto" % [m.name, mv.id])
			if mv.sub:
				continue
			top.append(mv.id)
			if mv.rage:
				rage += 1
			elif mv.phase == 1 and not mv.opener:
				p1 += 1
			elif mv.phase > 1:
				later += 1
		_check(top == PackedStringArray(KITS[m.dex]), "%s: kit %s" % [m.name, str(top)])
		_check(p1 >= 3 and later >= 1, "%s: %d golpes na fase 1 e %d depois" % [m.name, p1, later])
		_check(rage == (1 if m.ace else 0), "%s: golpe de fúria só no ás" % m.name)
	for li in range(1, Gyms.league.size()): # Bruno (E2), Agatha (E3) e Lance (E4) também têm kit: nenhum sorteio na Liga
		for m in Gyms.league[li].team:
			_check(not m.kit.is_empty() and m.slots == 0, "%s/%s sem kit ou com sorteio" % [Gyms.league[li].leader, m.name])

	# 2) Geada: 3 acertos de gelo → slow_t 1,4 s e zera; decai 4 s depois do último; o Raio Aurora soma.
	var g: Node = _brain(0)
	_reset_player(Vector2(0, 0))
	for n in 2:
		var z: int = g.hazards.add_circle(Vector2.ZERO, 40.0, 0.0, 0.05, 0.1, 1.0, Color.WHITE)
		g.hazards.onhit[z] = LegendHazards.ON_FROST
		_tick(g, 10)
	_check(g.frost == 2 and _pl.slow_t == 0.0, "Frio 2 sem lentidão (%d)" % g.frost)
	_tick(g, 230)
	_check(g.frost == 2, "Frio ainda vale antes de 4 s")
	_tick(g, 20)
	_check(g.frost == 0, "Frio decai em 4 s (%d)" % g.frost)
	for n in 3:
		var z: int = g.hazards.add_circle(Vector2.ZERO, 40.0, 0.0, 0.05, 0.1, 1.0, Color.WHITE)
		g.hazards.onhit[z] = LegendHazards.ON_FROST
		_tick(g, 10)
	_check(g.frost == 0 and _pl.slow_t > 1.2 and _pl.slow_t <= 1.4, "Frio 3 → slow_t 1,4 s (%.2f)" % _pl.slow_t)
	_idle(g)
	_reset_player(Vector2(0, 200))
	g._kit_start(_ix(g, "aurora-beam"))
	_check(g.hazards.count == 1 and g.hazards.onhit[0] == LegendHazards.ON_FROST and absf(g.hazards.spin[0]) == 1.0, "Raio Aurora varre com Frio")
	_tick(g, 90)
	_check(_pl.hits == 1 and g.frost == 1, "Raio Aurora acertou e somou Frio (%d, %d)" % [_pl.hits, g.frost])

	# 3) Placas de gelo: sem dano e com lentidão de 0,6 s (Granizo); o Deslize Glacial deixa 5 pela pista.
	_idle(g)
	_reset_player(Vector2(0, 120))
	g._kit_start(_ix(g, "hail"))
	var circles: int = g.hazards.count
	_check(circles == 16, "Granizo: 8 pedras e 8 placas (%d)" % circles)
	_tick(g, 100)
	var patch := -1
	for h in g.hazards.count:
		if g.hazards.onhit[h] == LegendHazards.ON_SLOW and g.hazards.dmg[h] == 0.0:
			patch = h
	_check(patch >= 0, "placa de gelo viva depois do Granizo")
	if patch >= 0:
		_reset_player(g.hazards.pos[patch])
		_tick(g, 3)
		_check(_pl.hits == 0 and _pl.slow_t > 0.5 and _pl.slow_t <= 0.6, "placa: lentidão sem dano (%d, %.2f)" % [_pl.hits, _pl.slow_t])
	_idle(g)
	_reset_player(Vector2(300, -150))
	g._kit_start(_ix(g, "icy-slide"))
	_tick(g, 65)
	var slide := 0
	for h in g.hazards.count:
		if g.hazards.onhit[h] == LegendHazards.ON_SLOW and g.hazards.dmg[h] == 0.0 and is_equal_approx(g.hazards.rad[h], 26.0):
			slide += 1
	_check(slide == 5 and g.dashes >= 1, "Deslize Glacial deixa 5 placas (%d)" % slide)
	_tick(g, 10)
	_check(g.op == 5 and g.exposed(), "Deslize Glacial termina Exposto")
	_free(g)

	# 4) Chifre de Gelo (fase 3): duas investidas inteiras, a segunda mira de novo; depois Exposto.
	g = _brain(0)
	_to_phase(g, 3)
	_check(g.phase == 3, "Dewgong na fase 3")
	_idle(g)
	_reset_player(Vector2(200, -150))
	var d0: int = g.dashes
	g._kit_start(_ix(g, "ice-horn"))
	var second_at := -1
	var first_end := -1
	var exposed_after := false
	for f in 200:
		var was: int = g._dash_phase
		_tick(g, 1)
		exposed_after = exposed_after or (second_at >= 0 and g.op == 5)
		if was == 2 and g._dash_phase == 0 and first_end < 0:
			first_end = f
		if g.dashes == d0 + 2 and second_at < 0:
			second_at = f
			_reset_player(Vector2(-200, -150))
	_check(g.dashes == d0 + 2 and first_end >= 0 and second_at > first_end, "Chifre de Gelo: 2 investidas (%d, fim %d, segunda %d)" % [g.dashes - d0, first_end, second_at])
	_check(exposed_after, "Chifre de Gelo termina Exposto")
	_free(g)

	# 5) Cloyster: Recolher (guarda × 0,4, termina no Canhão de Espinhos); Quebra-Concha uma vez na fase 3.
	g = _brain(1)
	var body := g.body as FakeBody
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "withdraw"))
	_check(g.op == 3 and is_equal_approx(body.taken_k, 0.4), "Recolher: guarda × 0,4")
	_tick(g, 119)
	_check(g.hazards.count == 0, "nada sai durante a guarda")
	_tick(g, 3)
	_check(g.op == 0 and body.taken_k == 1.0 and g.hazards.count == 20, "Recolher termina no Canhão de Espinhos (%d)" % g.hazards.count)
	_idle(g)
	for f in 50:
		var k: int = g._pick_kit()
		_check(g.moves[k].id != "shell-smash", "Quebra-Concha antes da fase 3")
		g._last = k
	_to_phase(g, 3)
	var smash: int = g._pick_kit()
	_check(smash == _ix(g, "shell-smash"), "Quebra-Concha abre a fase 3")
	var rest0: float = g._rest_of(g.moves[0])
	g._kit_start(smash)
	_check(g.op == 4, "Quebra-Concha é canal")
	body.hp -= body.max_hp * 0.2
	_tick(g, 70)
	_check(g.channels_done == 1 and is_equal_approx(body.taken_k, 1.25) and is_equal_approx(g._rest_of(g.moves[0]), rest0 * 0.7), "Quebra-Concha: × 1,25 e pausa × 0,7 (%.2f, %.3f)" % [body.taken_k, g._rest_of(g.moves[0])])
	for f in 60:
		var k: int = g._pick_kit()
		_check(k != smash, "Quebra-Concha repetiu")
		g._last = k
	_idle(g)
	body.taken_k = 1.25
	g._kit_start(_ix(g, "withdraw"))
	_check(is_equal_approx(body.taken_k, 0.5), "guarda depois do Quebra-Concha (%.2f)" % body.taken_k)
	_free(g)

	# 6) Slowbro: Ócio cura 8% sem dano e nada com dano; Bocejo; Hidrobomba empurra; Onda Mental.
	g = _brain(2)
	body = g.body as FakeBody
	_to_phase(g, 2)
	_idle(g)
	body.hp = body.max_hp * 0.5
	var hp0 := body.hp
	g._kit_start(_ix(g, "slack-off"))
	_check(g.op == 4, "Ócio é canal")
	_tick(g, 160)
	_check(g.channels_done == 1 and is_equal_approx(body.hp, hp0 + body.max_hp * 0.08), "Ócio sem dano cura 8%% (%.0f → %.0f)" % [hp0, body.hp])
	_idle(g)
	hp0 = body.hp
	g._kit_start(_ix(g, "slack-off"))
	_tick(g, 60)
	for n in 5:
		body.hp -= body.max_hp * 0.0101
		_tick(g, 6)
	_check(g.channels_broken == 1 and g.channels_done == 1 and g.op == 0, "Ócio interrompido com 5%% de dano")
	_tick(g, 120)
	_check(body.hp < hp0, "Ócio interrompido não cura")
	_idle(g)
	_reset_player(Vector2(0, -60))
	g._kit_start(_ix(g, "yawn"))
	var hit_f := -1
	var slow_f := -1
	for f in 360:
		_tick(g, 1)
		if hit_f < 0 and _pl.hits > 0:
			hit_f = f
		if slow_f < 0 and _pl.slow_t > 0.0:
			slow_f = f
	_check(hit_f >= 0 and slow_f - hit_f >= 88 and slow_f - hit_f <= 92, "Bocejo: lentidão 1,5 s depois do acerto (%d → %d)" % [hit_f, slow_f])
	_idle(g)
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "hydro-pump"))
	var pushed := false
	for h in g.hazards.count:
		pushed = pushed or ((g.hazards.flags[h] & LegendHazards.F_PULL) != 0 and g.hazards.thick[h] == -160.0)
	_check(pushed and g.hazards.count == 3, "Hidrobomba: 3 explosões que empurram")
	var hz0: Vector2 = g.hazards.pos[0]
	_pl.position = hz0 + Vector2(20, 0)
	_tick(g, 60)
	_check(_pl.position.distance_to(hz0) > 30.0, "Hidrobomba empurrou (%.0f px)" % _pl.position.distance_to(hz0))
	_idle(g)
	_to_phase(g, 3)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "psychic"))
	_check(g.hazards.count == 1 and g.hazards.kind[0] == LegendHazards.RING and is_equal_approx(g.hazards.reach[0], 420.0) and absf(angle_difference(g.hazards.gap_a[0], (_pl.position - g.hazards.pos[0]).angle())) < 0.8, "Onda Mental: anel até 420 com a saída perto do eixo")
	_free(g)

	# 7) Jynx: Espelho Gélido repete os 2 golpes seguintes com k 0,5; Dança Gélida inverte o giro só na fase 3;
	# Beijo Doce não sai com o jogador confuso.
	g = _brain(3)
	_to_phase(g, 2)
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "mirror-ice"))
	var ma: Vector2 = g._mirror_a
	var mb: Vector2 = g._mirror_b
	_check(is_equal_approx(ma.distance_to(_pl.position), 150.0) and is_equal_approx(mb.distance_to(_pl.position), 150.0), "imagens a 150 px do jogador")
	_tick(g, 40)
	_idle(g)
	g._kit_start(_ix(g, "sweet-kiss"))
	_check(g.hazards.count == 9 and g.mimic_shots == 2, "Espelho repete o 1º golpe (%d perigos)" % g.hazards.count)
	var full: float = g.hazards.dmg[0]
	var half: float = g.hazards.dmg[8]
	_check(is_equal_approx(half, full * 0.5) and g.hazards.onhit[8] == LegendHazards.ON_CONFUSE, "imagem com k 0,5 e o mesmo efeito")
	_idle(g)
	g._kit_start(_ix(g, "ice-punch"))
	_tick(g, 130)
	_check(g.mimic_shots == 2 + 6, "Espelho repete os passos do Soco de Gelo (%d)" % g.mimic_shots)
	_idle(g)
	g._kit_start(_ix(g, "frost-spin"))
	_check(g.mimic_shots == 8 and g.hazards.count == 3, "o 3º golpe não se repete")
	var sp0: float = g.hazards.spin[0]
	_tick(g, 110)
	_check(g.hazards.spin[0] == sp0, "Dança Gélida não inverte na fase 2")
	_idle(g)
	_to_phase(g, 3)
	g._kit_start(_ix(g, "frost-spin"))
	var spins := PackedFloat32Array([g.hazards.spin[0], g.hazards.spin[1], g.hazards.spin[2]])
	_tick(g, 88) # inverte aos aviso (0,5 s) + 1,0 s
	_check(g.hazards.spin[0] == spins[0], "não inverte antes de 1,0 s")
	_tick(g, 4)
	_check(g.hazards.spin[0] == -spins[0] and g.hazards.spin[1] == -spins[1] and g.hazards.spin[2] == -spins[2], "Dança Gélida inverte aos 1,0 s na fase 3")
	_idle(g)
	_pl.conf_t = 2.0
	for f in 200:
		var k: int = g._pick_kit()
		_check(g.moves[k].id != "sweet-kiss", "Beijo Doce com o jogador confuso")
		g._last = k
	_pl.conf_t = 0.0
	_free(g)

	# 8) Lapras: Surfar (vão, distância, arrasto, 2 paredes na fase 3), Pancada, fúria com Zero Absoluto e placas.
	g = _brain(4)
	body = g.body as FakeBody
	var spots: Array[Vector2] = [Vector2(60, 100), Vector2(-300, 0), Vector2(300, 40), Vector2(0, 340), Vector2(-120, -40)]
	for at in spots:
		_idle(g)
		_reset_player(at)
		g._kit_start(_ix(g, "surf"))
		_check(g.hazards.count == 2, "Surfar: uma parede com vão (%d linhas)" % g.hazards.count)
		if g.hazards.count == 2:
			var gp := _gap(g, 0, 1, _pl.global_position)
			_check(gp.x >= 89.9 and gp.y >= 119.9, "vão de %.0f px a %.0f px do jogador (em %s)" % [gp.x, gp.y, str(at)])
			_check((g.hazards.flags[0] & LegendHazards.F_PULL) != 0 and is_equal_approx(g.hazards.thick[0], 120.0), "a onda arrasta")
	_idle(g)
	_reset_player(Vector2(0, 100))
	g._kit_start(_ix(g, "surf"))
	var wall_v: Vector2 = g.hazards.vel[0]
	_pl.position = g.hazards.pos[0] + g.hazards.dir[0] * 20.0
	_tick(g, 42) # aviso do Surfar (0,7 s)
	var moved := 0.0
	for f in 120:
		var on := false
		for h in g.hazards.count:
			if g.hazards._overlaps(h, _pl.position) and g.hazards.active(h):
				on = true
		var before := _pl.position
		_tick(g, 1)
		if on:
			moved += (_pl.position - before).dot(wall_v.normalized())
	_check(moved > 10.0, "a parede arrastou %.0f px" % moved)
	_idle(g)
	_to_phase(g, 3)
	_reset_player(Vector2(40, 60))
	g._kit_start(_ix(g, "surf"))
	var gp1 := _gap(g, 0, 1, _pl.global_position)
	var side1 := signf(gp1.z)
	_check(g.hazards.count == 2, "fase 3: a primeira parede sai já")
	_pl.position = Vector2(-60, 60)
	_tick(g, 52)
	_check(g.hazards.count == 2, "a segunda parede espera 0,9 s")
	for f in 4:
		if g.hazards.count < 4:
			_tick(g, 1)
	_check(g.hazards.count == 4, "fase 3: duas paredes (%d linhas)" % g.hazards.count)
	if g.hazards.count == 4:
		var gp2 := _gap(g, 2, 3, _pl.global_position)
		_check(gp2.x >= 89.9 and gp2.y >= 119.9 and signf(gp2.z) == -side1, "segunda parede: vão do outro lado (%.0f px, lado %d/%d)" % [gp2.y, int(side1), int(signf(gp2.z))])
	_idle(g)
	_to_phase(g, 1)
	g.phase = 1
	_reset_player(Vector2(0, 0))
	g._kit_start(_ix(g, "body-slam"))
	_check(g.op == 1 and body.visible, "Pancada: salto visível")
	_pl.position = Vector2(120, 40)
	_tick(g, 24) # a sombra trava aos 0,4 s
	var mid := body.position
	_pl.position = Vector2(-250, 0)
	_tick(g, 40)
	_check(mid.distance_to(Vector2(0, -150)) < 1.0 and g.op == 5 and body.position.distance_to(Vector2(120, 40)) < 1.0, "Pancada pousa na sombra travada (%s) e fica Exposto" % str(body.position))
	_free(g)
	g = _brain(4)
	body = g.body as FakeBody
	_reset_player(Vector2(0, 0))
	body.hp = body.max_hp * 0.45
	g._physics_process(DT)
	_check(g.angry and g._pick_kit() == _ix(g, "sheer-cold"), "a fúria abre com o Zero Absoluto")
	_idle(g)
	g._kit_start(_ix(g, "sheer-cold"))
	_check(g.hazards.count == 4 + 6, "Zero Absoluto: 3 setores, o anel e 6 placas (%d)" % g.hazards.count)
	var plates := 0
	for h in g.hazards.count:
		if g.hazards.onhit[h] == LegendHazards.ON_SLOW and g.hazards.dmg[h] == 0.0:
			plates += 1
	_check(plates == 6, "placas do Zero Absoluto sem dano (%d)" % plates)
	_free(g)
	g = _brain(4)
	_pl.conf_t = 2.0
	_to_phase(g, 2)
	for f in 200:
		var k: int = g._pick_kit()
		_check(g.moves[k].id != "confuse-ray", "Raio Confuso com o jogador confuso")
		g._last = k
	_pl.conf_t = 0.0
	_free(g)

	# 9) Aviso ≥ 0,3 s e nada fere no aviso (cada golpe de topo, em cada fase em que sai).
	for j in _lorelei.team.size():
		g = _brain(j)
		_to_phase(g, 3)
		for i in g.moves.size():
			var mv: Gyms.Move = g.moves[i]
			if mv.sub or mv.cast == Gyms.C_CHANNEL or mv.cast == Gyms.C_GUARD or mv.cast == Gyms.C_MIRROR:
				continue
			_idle(g)
			_reset_player(Vector2(30, 20))
			_check(g._kit_start(i), "%s não saiu" % mv.id)
			for f in mini(26, floori(maxf(Gyms.league_tele_min, mv.tele) * 60.0) - 1): # só dentro do aviso do próprio golpe
				_tick(g, 1)
				_check(_pl.hits == 0, "%s feriu no aviso (quadro %d)" % [mv.id, f])
		_free(g)

	# 10) Fases e fúria pela vida, pior caso ≤ 48 perigos e mesma seed = mesma sequência (luta natural de 45 s por fase).
	var worst := 0
	var worst_who := ""
	for j in _lorelei.team.size():
		var runs: Array[PackedStringArray] = []
		for run in 2:
			(root.get_node("Rng").get("elite") as RandomNumberGenerator).seed = 9100 + j
			_reset_player()
			g = _brain(j)
			body = g.body as FakeBody
			g._rest = 0.5
			var seq := PackedStringArray()
			var counts := PackedInt32Array()
			for ph in 3:
				_to_phase(g, ph + 1)
				if ph == 2 and g.member.ace:
					body.hp = body.max_hp * 0.3
				var seen: PackedInt32Array = g.fired.duplicate()
				for f in 45 * 60:
					var p := Vector2(110.0 * cos(float(f) * 0.013), 90.0 * sin(float(f) * 0.017))
					_pl.position = p
					_pl.hits = 0
					body.hp = maxf(body.hp, 1.0)
					var before: int = g._cur
					_tick(g, 1)
					if g._cur >= 0 and g._cur != before:
						seq.append(g.moves[g._cur].id)
					counts.append(g.hazards.count)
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
		print("LORELEI %s: %d golpes em 135 s: %s" % [_lorelei.team[j].name, runs[0].size(), " ".join(runs[0].slice(0, 12))])
	_check(worst <= 48, "pior caso %d perigos (%s)" % [worst, worst_who])
	print("LORELEI pior caso=", worst, " ", worst_who)

	await process_frame
	print("check_elite_four_lorelei: OK" if not _fail else "check_elite_four_lorelei: FALHOU")
	quit(1 if _fail else 0)


## Vão entre as linhas `a` e `b` de uma parede: x = largura, y = distância até o jogador `p` projetado na parede,
## z = lado do vão (+/−) em relação ao jogador.
func _gap(g: Node, a: int, b: int, p: Vector2) -> Vector3:
	var hz: LegendHazards = g.hazards
	var side: Vector2 = hz.dir[a]
	var center: Vector2 = g._ctx.center
	var o: Vector2 = hz.pos[a] - side * (hz.pos[a] - center).dot(side) # um ponto da parede na linha do centro
	var s_p: float = (p - o).dot(side)
	var ea: float = (hz.pos[a] - o).dot(side)
	var eb: float = (hz.pos[b] - o).dot(side)
	# Cada linha vai de pos a pos + dir × reach; o vão fica entre o fim de uma e o começo da outra.
	var lo := minf(ea + hz.reach[a], eb + hz.reach[b]) if ea < eb else minf(eb + hz.reach[b], ea + hz.reach[a])
	var hi := maxf(ea, eb)
	var mid := (lo + hi) * 0.5
	var dist := minf(absf(s_p - lo), absf(s_p - hi)) if (s_p < lo or s_p > hi) else 0.0
	return Vector3(hi - lo, dist, mid - s_p)
