extends Node

## Mecânica da arena do Zapdos, final da Usina (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.1; números em
## data/legend_finales.json `arenas.plant`). Regra: a corrente corre pelos cabos do chão e o caminho acende ANTES do choque.
## Os golpes com `cast: "arena"` do kit chegam por `cast_move` (GymMon), com aviso, dano e contagem do próprio kit:
## - circuit: do pilar mais perto do Zapdos, `n` cabos em sequência rumo ao jogador; o pilar do fim fica CARREGADO `life` s;
## - polarity: o piso carrega em faixas alternadas de `width` px; `n` vezes, trocando as faixas a cada `beat` s;
## - blackout: a luz cai até o fim da luta (só cabos, pilares carregados e os olhos do Zapdos se veem);
## - total-discharge: descarga na arena toda; só escapa quem está na sombra de um pilar não queimado, do lado oposto ao
##   Zapdos. O pilar que abrigou (ou o mais perto dele) queima.
## `strike_pillar`: investida ou pouso contra pilar carregado derruba o Zapdos (Exposto) e queima o pilar; o pouso longe de
## pilar carregado energiza o cabo mais perto.
## DESENHO (S1f): o que está em repouso (piso, canaletas, ninho, estado dos pilares, o que se vê no escuro) é do
## PlantArenaArt (scripts/plant_arena_art.gd), filho da arena criado em `setup`; ele só lê o estado daqui. Este script
## não desenha: os GOLPES (S1g) são do PlantMovesArt (scripts/plant_moves_art.gd), que também só lê: cabos, Polaridade,
## Descarga Total, olhos no escuro e seta de borda. `show_cable` e `show_pillar` servem à entrada (scripts/intro_plant.gd),
## que mostra a regra com a árvore parada: o tique não corre, então nada fere.

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const PLAYER_R := 12.0
const HALF := 32.0 ## meio lado do pilar (2 tiles)
const LIVE := Color("ffe45a")
enum { FREE, CHARGED, BURNT }


## Luz da escuridão (grupo site_light) presa a um pilar ou aos olhos do Zapdos.
class Lamp extends Node2D:
	var light_r := 0.0
	var light_tone := 1.0


var arena: GymArena
var pillar_at := PackedVector2Array() ## centro de cada pilar
var pillar_state := PackedInt32Array()
var pillar_left := PackedFloat32Array()
var cable_a := PackedInt32Array()
var cable_b := PackedInt32Array()
var cable_warn := PackedFloat32Array() ## s até o choque (> 0: aviso)
var cable_live := PackedFloat32Array() ## s de choque que faltam
var cable_len := PackedFloat32Array() ## duração do choque marcado
var cable_dmg := PackedFloat32Array()
var dark := false
## Checks.
var circuits := 0
var knocks := 0
var blasts := 0
var sheltered := 0
var player_hits := 0

var _knock_s := 3.5
var _knock_pad := 26.0
var _burn_s := 36.0
var _burn_max := 5
var _dive_live := 3.5
var _dive_near := 420.0
var _dive_dmg := 18.0
var _cable_w := 44.0
var _dark_lit := 0.3
var _dark_out := 0.93
var _energy_cut := 0.06
var _type := -1
var _body: Node2D
var _player: Node2D
var _lamps: Array[Lamp] = []
var _eyes: Lamp
var _on := true
var art: PlantArenaArt
var moves: PlantMovesArt ## desenho dos golpes
# Circuito em curso: pilar que carrega no fim.
var _end_pillar := -1
var _end_wait := 0.0
var _end_life := 0.0
# Polaridade.
var _pol_left := 0 ## descargas que faltam
var _pol_t := 0.0 ## s até a próxima
var _pol_tele := 1.0
var _pol_beat := 1.7
var _pol_w := 230.0
var _pol_dir := Vector2.RIGHT
var _pol_side := 0
var _pol_dmg := 0.0
# Descarga total.
var _blast_t := 0.0
var _blast_tele := 1.0
var _blast_w := 84.0
var _blast_len := 190.0
var _blast_dmg := 0.0
var _dark_t := 0.0


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	_knock_s = float(cfg["knock_s"])
	_knock_pad = float(cfg["knock_pad"])
	_burn_s = float(cfg["burn_s"])
	_burn_max = int(cfg["burn_max"])
	_dive_live = float(cfg["dive_live"])
	_dive_near = float(cfg["dive_near"])
	_dive_dmg = float(cfg["dive_dmg"]) * dmg_k
	_cable_w = float(cfg["cable_w"])
	_dark_lit = float(cfg["dark"])
	_dark_out = float(cfg["dark_out"])
	_energy_cut = float(cfg["energy_cut"])
	_type = (get_node("/root/Journal").get("types") as Array).find("electric")
	var corner := a.center - Vector2(16, 16)
	for p: Array in cfg["pillars"]:
		pillar_at.append(corner + Vector2(float(p[0]) + 1.0, float(p[1]) + 1.0) * 32.0)
	pillar_state.resize(pillar_at.size())
	pillar_left.resize(pillar_at.size())
	for e: Array in cfg["cables"]:
		cable_a.append(int(e[0]))
		cable_b.append(int(e[1]))
	cable_warn.resize(cable_a.size())
	cable_live.resize(cable_a.size())
	cable_len.resize(cable_a.size())
	cable_dmg.resize(cable_a.size())
	for i in pillar_at.size():
		_lamps.append(_lamp(pillar_at[i], 190.0))
	_eyes = _lamp(a.center, 74.0)
	_set_dark(_dark_lit)
	art = PlantArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	moves = PlantMovesArt.new()
	a.add_child(moves)
	moves.setup(self, a)


func _lamp(at: Vector2, r: float) -> Lamp:
	var l := Lamp.new()
	l.light_r = r
	arena.add_child(l)
	l.global_position = at
	return l


func _shine(l: Lamp, on: bool) -> void:
	if on != l.is_in_group("site_light"):
		if on:
			l.add_to_group("site_light")
		else:
			l.remove_from_group("site_light")


## Entrada: o cabo `e` em aviso (`warn` s até o choque) ou em choque (`live` s), só para o desenho. Zeros apagam.
func show_cable(e: int, warn: float, live: float) -> void:
	cable_warn[e] = warn
	cable_live[e] = live
	moves.refresh_cable(e)


## Entrada: o pilar `i` carregado (ou livre de novo), com a luz dele.
func show_pillar(i: int, on: bool) -> void:
	pillar_state[i] = CHARGED if on else FREE
	pillar_left[i] = 0.0
	_shine(_lamps[i], on)


## Fração da vida do Zapdos que sobra depois dos geradores religados.
func hp_factor() -> float:
	var grid := get_tree().get_first_node_in_group("power_grid")
	return 1.0 - _energy_cut * float(int(grid.call("lit_count")) if grid != null else 0)


func set_rage(_on_now: bool) -> void:
	pass


func stop() -> void:
	_on = false
	cable_warn.fill(0.0)
	cable_live.fill(0.0)
	_pol_left = 0
	_blast_t = 0.0
	_end_pillar = -1
	_set_dark(_dark_lit)
	_shine(_eyes, false)
	if moves != null:
		moves.clear()


## Descarga grande em aviso: os golpes grandes do kit esperam (GymMon._league_busy).
func busy() -> bool:
	return _blast_t > 0.0 or _pol_left > 0


# ---------------------------------------------------------------- golpes do kit

func cast_move(mv: Gyms.Move, body: Node2D, tele: float, dmg: float, _ty: int) -> float:
	_body = body
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return -1.0
	match mv.id:
		"circuit":
			return _circuit(mv, tele, dmg)
		"polarity":
			_pol_left = maxi(1, mv.n)
			_pol_t = tele
			_pol_tele = tele
			_pol_beat = mv.beat
			_pol_w = mv.width
			_pol_dir = Vector2.from_angle(float(Rng.elite.randi_range(0, 3)) * PI * 0.25)
			_pol_side = _stripe(_player.global_position) # a primeira carga pega a faixa onde o jogador está
			_pol_dmg = dmg
			return tele + mv.beat * float(_pol_left - 1) + mv.act
		"blackout":
			_dark_t = tele
			moves.blackout_len = tele
			Sfx.ui(Sfx.BREAK)
			return tele
		"total-discharge":
			_blast_t = tele
			_blast_tele = tele
			_blast_w = mv.width
			_blast_len = mv.len
			_blast_dmg = dmg
			Sfx.ui(Sfx.BOSS)
			return tele + mv.act
	push_error("arena_plant: golpe desconhecido %s" % mv.id)
	return -1.0


## Corrente do pilar mais perto do Zapdos, cabo a cabo, sempre para o vizinho mais perto do jogador ainda não visitado.
func _circuit(mv: Gyms.Move, tele: float, dmg: float) -> float:
	var at := _nearest(_body.global_position, false)
	if at < 0:
		return -1.0
	var seen := PackedInt32Array([at])
	var p := _player.global_position
	var used := 0
	for k in mv.n:
		var best := -1
		var best_n := -1
		var best_d := INF
		for e in cable_a.size():
			var o := cable_b[e] if cable_a[e] == at else (cable_a[e] if cable_b[e] == at else -1)
			if o < 0 or seen.has(o):
				continue
			var near := Geometry2D.get_closest_point_to_segment(p, pillar_at[at], pillar_at[o])
			var d := near.distance_squared_to(p) + pillar_at[o].distance_squared_to(p) * 0.25
			if d < best_d:
				best_d = d
				best = e
				best_n = o
		if best < 0:
			break
		_arm(best, tele + mv.beat * float(k), mv.act, dmg, cable_b[best] == at)
		seen.append(best_n)
		at = best_n
		used += 1
	if used == 0:
		return -1.0
	circuits += 1
	_end_pillar = at
	_end_wait = tele + mv.beat * float(used - 1) + mv.act
	_end_life = mv.life
	return tele # o corpo volta a agir enquanto a corrente corre


## `rev`: a corrente corre de cable_b para cable_a (só o desenho usa).
func _arm(e: int, warn: float, live: float, dmg: float, rev: bool) -> void:
	cable_warn[e] = warn
	cable_live[e] = 0.0
	cable_len[e] = live
	cable_dmg[e] = dmg
	moves.arm(e, warn, rev)


# ---------------------------------------------------------------- pilares

## Índice do pilar mais perto de `p` (`whole`: só os não queimados); -1 se nenhum.
func _nearest(p: Vector2, whole: bool) -> int:
	var best := -1
	var best_d := INF
	for i in pillar_at.size():
		if whole and pillar_state[i] == BURNT:
			continue
		var d := pillar_at[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


func charge_pillar(i: int, secs: float) -> void:
	if pillar_state[i] == BURNT:
		return
	pillar_state[i] = CHARGED
	pillar_left[i] = secs


func burn_pillar(i: int) -> void:
	pillar_state[i] = BURNT
	pillar_left[i] = _burn_s
	var n := 0
	var old := -1
	for k in pillar_state.size():
		if pillar_state[k] == BURNT:
			n += 1
			if old < 0 or pillar_left[k] < pillar_left[old]:
				old = k
	if n > _burn_max:
		pillar_state[old] = FREE # sempre sobra abrigo
	Parts.burst(get_tree(), Parts.EMBER, pillar_at[i] - Vector2(0, 40), 14, 150.0, -PI * 0.5, TAU, Color(1.0, 0.7, 0.3), 3.0, 0.7)


## O corpo do Zapdos (centro `at`, raio `r`) bateu num pilar carregado? Devolve os s de Exposto (0 = não).
func strike_pillar(at: Vector2, r: float, landed: bool) -> float:
	for i in pillar_at.size():
		if pillar_state[i] != CHARGED:
			continue
		var d := (at - pillar_at[i]).abs() - Vector2(HALF, HALF)
		if Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() > r + _knock_pad:
			continue
		knocks += 1
		burn_pillar(i)
		moves.knock(at.lerp(pillar_at[i], 0.5))
		Parts.burst(get_tree(), Parts.SPARK, at - Vector2(0, 20), 20, 280.0, -PI * 0.5, TAU, LIVE, 3.0, 0.5)
		Sfx.at(Sfx.BREAK, at)
		return _knock_s
	if landed:
		_ground_cable(at)
	return 0.0


## Pouso do Mergulho: o cabo mais perto fica energizado.
func _ground_cable(at: Vector2) -> void:
	var best := -1
	var best_d := _dive_near * _dive_near
	for e in cable_a.size():
		var d := Geometry2D.get_closest_point_to_segment(at, pillar_at[cable_a[e]], pillar_at[cable_b[e]]).distance_squared_to(at)
		if d < best_d and cable_warn[e] <= 0.0:
			best_d = d
			best = e
	if best >= 0:
		var a := pillar_at[cable_a[best]]
		var b := pillar_at[cable_b[best]]
		_arm(best, 0.7, _dive_live, _dive_dmg, at.distance_squared_to(b) < at.distance_squared_to(a))
		moves.link(at, Geometry2D.get_closest_point_to_segment(at, a, b))


## Faixa (0 ou 1) da Polaridade em `p`.
func _stripe(p: Vector2) -> int:
	return posmod(floori((p - arena.center).dot(_pol_dir) / _pol_w), 2)


## `p` está na sombra de um pilar inteiro, do lado oposto ao Zapdos? Devolve o pilar (-1: não).
func shelter_of(p: Vector2) -> int:
	if _body == null or not is_instance_valid(_body):
		return -1
	for i in pillar_at.size():
		if pillar_state[i] == BURNT:
			continue
		var away := pillar_at[i] - _body.global_position
		if away.length_squared() < 1.0:
			continue
		away = away.normalized()
		var to := p - pillar_at[i]
		var along := to.dot(away)
		if along > 0.0 and along < HALF + _blast_len and absf(to.cross(away)) < _blast_w * 0.5:
			return i
	return -1


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return
	var p := _player.global_position
	if _body == null or not is_instance_valid(_body):
		_body = get_tree().get_first_node_in_group("gym_member") as Node2D
	for i in pillar_state.size():
		if pillar_state[i] != FREE:
			pillar_left[i] -= delta
			if pillar_left[i] <= 0.0:
				pillar_state[i] = FREE
		_shine(_lamps[i], pillar_state[i] == CHARGED)
	for e in cable_a.size():
		if cable_warn[e] > 0.0:
			cable_warn[e] -= delta
			if cable_warn[e] <= 0.0:
				cable_live[e] = cable_len[e]
				Sfx.at(Sfx.shot_id("chain", "electric"), (pillar_at[cable_a[e]] + pillar_at[cable_b[e]]) * 0.5)
		elif cable_live[e] > 0.0:
			cable_live[e] -= delta
			var near := Geometry2D.get_closest_point_to_segment(p, pillar_at[cable_a[e]], pillar_at[cable_b[e]])
			var lim := _cable_w * 0.5 + PLAYER_R
			if near.distance_squared_to(p) < lim * lim:
				_hit(cable_dmg[e])
	if _end_pillar >= 0:
		_end_wait -= delta
		if _end_wait <= 0.0:
			charge_pillar(_end_pillar, _end_life)
			_end_pillar = -1
	if _pol_left > 0:
		_pol_t -= delta
		if _pol_t <= 0.0:
			if _stripe(p) == _pol_side:
				_hit(_pol_dmg)
			moves.pole_hit(_pol_side)
			_pol_side = 1 - _pol_side
			_pol_left -= 1
			_pol_t = _pol_beat
			_pol_tele = _pol_beat
			Cam.kick_in(get_tree(), 1.0)
			Sfx.at(Sfx.shot_id("chain", "electric"), p)
	if _blast_t > 0.0:
		_blast_t -= delta
		if _blast_t <= 0.0:
			_blast(p)
	if _dark_t > 0.0:
		_dark_t -= delta
		if _dark_t <= 0.0:
			dark = true
			_set_dark(_dark_out)
	if _body != null and is_instance_valid(_body):
		_eyes.global_position = _body.global_position - Vector2(0, 30)
		_shine(_eyes, dark and _body.visible)
	moves.step(delta)


func _blast(p: Vector2) -> void:
	blasts += 1
	moves.blast()
	var safe := shelter_of(p)
	if safe >= 0:
		sheltered += 1
	else:
		_hit(_blast_dmg)
	var burnt := safe if safe >= 0 else _nearest(p, true)
	if burnt >= 0:
		burn_pillar(burnt)
	Cam.kick_in(get_tree(), 3.0)
	Sfx.ui(Sfx.BREAK)


func _hit(dmg: float) -> void:
	player_hits += 1
	_player.call("hurt", dmg, "Zapdos", Stats.SPECIAL, _type, -1, Balance.boss_true_frac)


func _set_dark(v: float) -> void:
	var air := get_tree().get_first_node_in_group("atmosphere") if is_inside_tree() else null
	if air != null:
		air.set("dark_goal", v)


func _exit_tree() -> void:
	if get_tree() != null:
		_set_dark(-1.0)
