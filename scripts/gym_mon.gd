class_name GymMon
extends Node

## Cérebro de um Pokémon do líder do ginásio (planos 2026-12-09-kanto, K3, e 2026-12-10-ataques-dos-lideres). Filho "Gym" do
## corpo (WildEnemy, peça única: nó permitido, CLAUDE.md 1.1). Ao entrar, sorteia `slots` golpes entre os dos TIPOS do Pokémon
## (data/gym_moves.json; Normal só para quem tem o tipo Normal) e, a cada lançamento, o nível do golpe (1 a 5). Um golpe por vez,
## sem repetir o último, com pausa `every` entre eles. TODO golpe avisa antes: o padrão vira perigos do LegendHazards (linha,
## cone, círculo, anel...) que só ferem depois do aviso, ou a investida `dash` (o corpo para e marca a pista no chão).
## O ás (último da equipe) entra em fúria abaixo de Gyms.rage_at da vida: pausa × rage_cd_k, +rage_extra na quantidade, libera
## o golpe `rage_only`, o corpo brilha em vermelho e a arena acelera (sinal `enraged`).
## O sinal `attacked` avisa cada golpe lançado (a arena de Veneno faz os clones repetirem: `mimic`); `ring_at` solta um anel
## de outro ponto (o Dugtrio saindo do buraco) e `dashing` diz se a investida corre.

signal enraged
signal attacked(mv: Gyms.Move)

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const PLAYER_R := 12.0
const RAGE_TINT := Color(1.0, 0.55, 0.5)
const RETRY := 0.4 ## s até tentar de novo um golpe que estava fora de alcance
const RANGE_PX := 540.0 ## golpes que saem do corpo só quando o jogador está a este alcance
const MUZZLE := 14.0 ## de onde saem os golpes (acima dos pés)
const ACT := 0.25 ## duração do golpe de área
const DASH_SPEED := 420.0
const DASH_TIME := 0.5

var body: Node2D
var member: Gyms.Member
var angry := false
## Golpes lançados e investidas feitas (checks).
var shots := 0
var dashes := 0
## Vezes que cada golpe do repertório saiu, na ordem do repertório (checks).
var fired := PackedInt32Array()
## Golpes repetidos por `mimic` (checks).
var mimic_shots := 0
## Repertório sorteado ao entrar e nível do último lançamento (checks).
var moves: Array[Gyms.Move] = []
var last_level := 0
var hazards: LegendHazards

var _dmg_k := 1.0
var _cd_k := 1.0
var bars_lost := 0
var bar_factor := 1.0
var _color := Color.WHITE
var _puff := Color(0.8, 0.74, 0.6) ## poeira da investida: a cor do tiro puxada para o claro
var _type := -1
var _rest := 1.0
var _last := -1
var _fury_next := false ## o primeiro golpe depois de enfurecer é o `rage_only`
var _player: Node2D
var _base_speed := 0.0
# Investida: 0 parado, 1 aviso, 2 correndo.
var _dash_phase := 0
var _dash_left := 0.0
var _dash_dir := Vector2.ZERO
var _dash_hit := false
var _dash_mv: Gyms.Move
var _dash_dmg := 0.0
var _dash_time := DASH_TIME
var _dash_windup := 0.6
var _lane: Node2D
var _pulse := 0.0


## `dmg_k`: dificuldade × ameaça; `cd_k`: recarga da dificuldade. `color`/`type_ix`: cor dos golpes e tipo (defesa).
func setup(m: Gyms.Member, dmg_k: float, cd_k: float, color: Color, type_ix: int) -> void:
	body = get_parent() as Node2D
	member = m
	_dmg_k = dmg_k
	_cd_k = cd_k
	_color = color
	_puff = color.lerp(Color(0.92, 0.9, 0.84), 0.55)
	_type = type_ix
	_base_speed = float(body.get("speed"))
	_roll_moves()
	fired.resize(moves.size())
	_rest = m.every * cd_k * 0.8 # primeiro golpe logo depois de entrar
	if m.bars > 1:
		_update_bars()
	_lane = Node2D.new()
	_lane.name = "DashLane"
	_lane.z_as_relative = false
	_lane.z_index = -2
	_lane.draw.connect(_draw_lane)
	body.add_child(_lane)
	hazards = LegendHazards.new()
	hazards.name = "GymHazards"
	hazards.src = m.name
	hazards.type_a = type_ix
	var host: Node = body.get_parent()
	if host != null:
		host.add_child(hazards)


func _exit_tree() -> void:
	if hazards != null and is_instance_valid(hazards):
		hazards.queue_free()


## Sorteia o repertório entre os golpes dos tipos do Pokémon, sem repetir golpe. Com 4 ou mais, o último do ás é `rage_only`.
func _roll_moves() -> void:
	var pool := Gyms.pool_of(member)
	var n := mini(member.slots, pool.size())
	for j in n:
		var k := Rng.elite.randi_range(j, pool.size() - 1)
		var tmp := pool[j]
		pool[j] = pool[k]
		pool[k] = tmp
		var mv := Gyms.Move.new()
		mv.copy_from(pool[j])
		moves.append(mv)
	if member.ace and moves.size() >= 4:
		moves[moves.size() - 1].rage_only = true


func _physics_process(delta: float) -> void:
	if body == null or float(body.get("hp")) <= 0.0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return
	if member.bars > 1:
		_update_bars()
	if member.ace and not angry and float(body.get("hp")) < float(body.get("max_hp")) * Gyms.rage_at:
		_enrage()
	if angry:
		_pulse += delta
		var sprite := body.get_node_or_null("Sprite") as CanvasItem
		if sprite != null:
			sprite.self_modulate = Color.WHITE.lerp(RAGE_TINT, 0.5 + 0.5 * sin(_pulse * 7.0))
	if _dash_phase != 0:
		_dash_tick(delta)
		return
	_rest -= delta
	if _rest > 0.0 or moves.is_empty():
		return
	var i := _pick()
	if i < 0:
		_rest = RETRY
		return
	var mv := moves[i]
	var lvl := _roll_level()
	if _cast(mv, lvl):
		_last = i
		fired[i] += 1
		attacked.emit(mv)
		_rest += member.every * _cd_k * (Gyms.rage_cd_k if angry else 1.0)
	else:
		_rest = RETRY


## Próximo golpe: sorteio sem repetir o último (e sem o `rage_only` antes da fúria).
func _pick() -> int:
	if _fury_next:
		_fury_next = false
		for i in moves.size():
			if moves[i].rage_only:
				return i
	var ok := 0
	for i in moves.size():
		if _usable(i):
			ok += 1
	if ok == 0:
		return -1
	var skip := _last if ok > 1 else -1
	var r := Rng.elite.randi_range(0, ok - (2 if skip >= 0 and _usable(skip) else 1))
	for i in moves.size():
		if not _usable(i) or i == skip:
			continue
		if r == 0:
			return i
		r -= 1
	return -1


func _usable(i: int) -> bool:
	return angry or not moves[i].rage_only


## A cada barra perdida (inclusive dos Pokémon anteriores), cresce a frequência dos golpes.
## A recarga em andamento preserva a fração já cumprida. O tempo de aviso continua intacto.
func _update_bars() -> void:
	var left := ceili(float(body.get("hp")) * float(member.bars) / float(body.get("max_hp")))
	var lost := member.bars_before + member.bars - left
	if lost <= bars_lost:
		return
	bars_lost = lost
	var factor := 1.0 + float(lost) * member.bar_bonus
	var ratio := factor / bar_factor
	_dmg_k *= ratio
	_cd_k /= ratio
	_rest /= ratio
	bar_factor = factor


func _roll_level() -> int:
	if member.bars > 1:
		return Gyms.lvl_dmg.size()
	var r := Gyms.lvl_ace if member.ace else Gyms.lvl_first
	return Rng.elite.randi_range(r.x, r.y)


## Lança `mv` no nível `lvl`. False: fora de alcance (tenta de novo logo).
func _cast(mv: Gyms.Move, lvl: int) -> bool:
	var from := body.global_position - Vector2(0.0, MUZZLE)
	var aim := _player.global_position - from
	if mv.pattern != "dash" and mv.pattern != "burst" and mv.pattern != "rain" and mv.pattern != "mines" and mv.pattern != "vortex" and mv.pattern != "homing" and aim.length_squared() > RANGE_PX * RANGE_PX:
		return false
	if aim.length_squared() < 1.0:
		return false
	last_level = lvl
	if mv.pattern == "dash":
		if body.has_method("play_attack"):
			body.call("play_attack", "Charge", 1.15)
		_dash_mv = mv
		_dash_phase = 1
		_dash_windup = _tele_of(mv, lvl)
		_dash_left = _dash_windup
		_dash_time = DASH_TIME * Gyms.lvl_size[lvl - 1]
		_dash_dmg = member.dmg * mv.k * Gyms.lvl_dmg[lvl - 1] * _dmg_k
		_dash_dir = aim.normalized()
		_dash_hit = false
		body.set("hold_t", _dash_windup + _dash_time + 0.1)
		_lane.queue_redraw()
		dashes += 1
		shots += 1
		return true
	if body.has_method("play_attack"):
		body.call("play_attack", "Shoot", 1.3)
	var tele := _tele_of(mv, lvl)
	body.set("hold_t", tele + 0.35) # parado enquanto avisa: o aviso é a deixa do jogador
	_spawn(mv, lvl, from, 1.0, _color)
	shots += 1
	return true


func _tele_of(mv: Gyms.Move, lvl: int) -> float:
	return maxf(Gyms.tele_min, mv.tele * Gyms.lvl_tele[lvl - 1])


## Perigos do padrão de `mv` saindo de `from` e mirados no jogador. `k`: dano × k (clones); `color`: a cor do golpe.
func _spawn(mv: Gyms.Move, lvl: int, from: Vector2, k: float, color: Color) -> void:
	var h := hazards
	h.type_a = _type_index(mv.type) # a defesa por tipo e o visual seguem o tipo do golpe, não o do líder
	var p := _player.global_position
	var aim := p - from
	var d := aim.normalized() if aim.length_squared() > 1.0 else Vector2.RIGHT
	var ang := d.angle()
	var tele := _tele_of(mv, lvl)
	var sz := Gyms.lvl_size[lvl - 1]
	var n := mv.n + Gyms.lvl_n_add[lvl - 1] + (Gyms.rage_extra if angry else 0)
	var dmg := member.dmg * mv.k * Gyms.lvl_dmg[lvl - 1] * _dmg_k * k
	match mv.pattern:
		"fan":
			for j in n:
				var off := (float(j) - float(n - 1) * 0.5) * mv.spread
				_mark(h.add_line(from, Vector2.from_angle(ang + off), mv.len, mv.w * sz, 0.0, tele, ACT, dmg, color), h.type_a)
		"beam":
			var i := h.add_line(from, d, 560.0, 34.0 * sz, 0.0, tele, 0.35, dmg, color, LegendHazards.F_AIM)
			if i >= 0:
				h.ring0[i] = 0.3 # a mira trava 0,3 s antes
			_mark(i, h.type_a)
		"cone":
			var i := h.add_cone(from, d, 0.4 * sz, 300.0 * sz, 0.0, tele, 0.3, dmg, color, LegendHazards.F_AIM)
			if i >= 0:
				h.ring0[i] = 0.25
			_mark(i, h.type_a)
		"burst":
			for j in n:
				var at := p if j == 0 else p + Vector2.from_angle(Rng.elite.randf() * TAU) * Rng.elite.randf_range(70.0, 120.0)
				_mark(h.add_circle(at, mv.r * sz, float(j) * 0.14, tele, ACT, dmg, color), h.type_a)
		"rain":
			for j in n:
				var at := p + Vector2.from_angle(Rng.elite.randf() * TAU) * sqrt(Rng.elite.randf()) * 170.0
				_mark(h.add_circle(at, 44.0 * sz, float(j) * 0.09, tele, ACT, dmg, color), h.type_a)
		"nova":
			_mark(h.add_ring(from, 24.0, 300.0, 28.0 * sz, Rng.elite.randf() * TAU, 0.5, 0.0, tele, 0.55, dmg, color), h.type_a)
		"pulse":
			_mark(h.add_circle(from + Vector2(0.0, MUZZLE), mv.r * sz, 0.0, tele, 0.3, dmg, color), h.type_a)
		"mines":
			for j in n:
				var at := p + Vector2.from_angle(Rng.elite.randf() * TAU) * sqrt(Rng.elite.randf()) * 130.0
				_mark(h.add_circle(at, mv.r * sz, float(j) * 0.08, tele, mv.life, dmg * 0.5, color, LegendHazards.F_ZONE), h.type_a)
		"vortex":
			var i := h.add_circle(p, 70.0 * sz, 0.0, tele, 1.8, dmg * 0.4, color, LegendHazards.F_ZONE | LegendHazards.F_PULL)
			if i >= 0:
				h.thick[i] = 110.0
			_mark(i, h.type_a)
		"quake":
			var dist := aim.length()
			for j in n:
				var at := from + d * minf(62.0 * float(j + 1), maxf(dist, 62.0))
				_mark(h.add_circle(at, 34.0 * sz, float(j) * 0.1, tele, 0.2, dmg, color), h.type_a)
		"spin":
			for j in n:
				var i := h.add_line(from, Vector2.from_angle(ang + TAU * float(j) / float(n)), 210.0, 24.0 * sz, 0.0, tele, 1.5, dmg * 0.6, color, LegendHazards.F_ZONE)
				if i >= 0:
					h.spin[i] = 1.5
				_mark(i, h.type_a)
		"homing":
			for j in n:
				var off := (float(j) - float(n - 1) * 0.5) * 0.5
				_mark(h.add_bolt(from, Vector2.from_angle(ang + off) * 140.0, 12.0 * sz, float(j) * 0.2, tele, 2.6, dmg, color, LegendHazards.F_HOME), h.type_a)


## Índice do tipo `t` em Journal.types (o mesmo que o GymBattle usa para o tipo do líder); `_type` se o diário não existir.
func _type_index(t: String) -> int:
	var journal := get_node_or_null("/root/Journal")
	if journal == null:
		return _type
	return (journal.get("types") as Array).find(t)


## Marca o visual do perigo `i`: o estilo do tipo `ty` (índice em Journal.types; -1 = o tipo do Pokémon) em
## shaders/gym_hazard.gdshader. Sem tipo conhecido, o básico.
func _mark(i: int, ty := -1) -> void:
	if i < 0:
		return
	var t := ty if ty >= 0 else _type
	hazards.skin[i] = LegendHazards.SK_GYM0 + t if t >= 0 and t < LegendHazards.GYM_TYPES else LegendHazards.SK_BASIC


## Repete o golpe `mv` (no nível do último lançamento) saindo de `from`, com o dano × `k` e a cor `color` (os clones de
## fumaça da arena de Veneno). A investida não se repete.
func mimic(from: Vector2, mv: Gyms.Move, k: float, color: Color) -> void:
	if mv.pattern == "dash" or _player == null or hazards == null or last_level < 1:
		return
	_spawn(mv, last_level, from, k, color)
	mimic_shots += 1


## Anel avisado de `n` ... saindo de `from`, com o dano `dmg` dos dados × `_dmg_k` (o Dugtrio saindo do buraco). Conta em `shots`.
func ring_at(from: Vector2, _n: int, dmg: float) -> void:
	if hazards == null:
		return
	_mark(hazards.add_ring(from, 24.0, 300.0, 30.0, Rng.elite.randf() * TAU, 0.5, 0.0, 0.5, 0.55, dmg * _dmg_k, _color))
	shots += 1


## Em investida agora (o aviso ou a corrida)? A arena não interrompe (o Dugtrio só cava parado).
func dashing() -> bool:
	return _dash_phase != 0


func _dash_tick(delta: float) -> void:
	_dash_left -= delta
	if _dash_phase == 1:
		# Aviso: a linha no chão acompanha o jogador até o último terço.
		if _dash_left > _dash_windup * 0.35:
			var aim := _player.global_position - body.global_position
			if aim.length_squared() > 1.0:
				_dash_dir = aim.normalized()
		_lane.queue_redraw()
		if _dash_left <= 0.0:
			_dash_phase = 2
			_dash_left = _dash_time
			Parts.burst(get_tree(), Parts.DUST, body.global_position, 3, 90.0, _dash_dir.angle() + PI, 1.2, Color(0.8, 0.74, 0.6), 12.0, 0.45)
		return
	var spd := DASH_SPEED * (Gyms.rage_spd_k if angry else 1.0)
	var step := Wild.free_step(body.global_position, _dash_dir, spd, false, delta) # respeita a arena (ArenaGrid)
	if step == Vector2.ZERO:
		_dash_left = 0.0
	body.global_position += step
	if not _dash_hit and not bool(_player.get("down")):
		var reach := float(body.get("radius")) + PLAYER_R
		if body.global_position.distance_squared_to(_player.global_position) < reach * reach:
			_dash_hit = true
			_player.call("hurt", _dash_dmg, member.name, int(body.get("side")), _type, -1, Balance.boss_true_frac)
			Cam.kick_in(get_tree(), 1.2)
	if _dash_left <= 0.0:
		_dash_phase = 0
		body.set("hold_t", 0.0)
		_lane.queue_redraw()


func _enrage() -> void:
	angry = true
	_fury_next = true
	body.set("speed", _base_speed * Gyms.rage_spd_k)
	Parts.burst(get_tree(), Parts.EMBER, body.global_position - Vector2(0, 20), 16, 140.0, -PI * 0.5, TAU, Color(1.0, 0.45, 0.25), 3.0, 0.8)
	Cam.kick_in(get_tree(), 1.6)
	enraged.emit()


func _draw_lane() -> void:
	if _dash_phase != 1 or _dash_mv == null:
		return
	var len := DASH_SPEED * _dash_time * (Gyms.rage_spd_k if angry else 1.0)
	var u := clampf(1.0 - _dash_left / maxf(0.01, _dash_windup), 0.0, 1.0)
	var to := _dash_dir * len
	var w := float(body.get("radius")) * 2.0
	_lane.draw_line(Vector2.ZERO, to, Color(1.0, 0.4, 0.3, 0.16 + 0.2 * u), w)
	_lane.draw_line(Vector2.ZERO, to * u, Color(1.0, 0.5, 0.35, 0.35 + 0.3 * u), 4.0)
