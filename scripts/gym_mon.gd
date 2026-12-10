class_name GymMon
extends Node

## Cérebro de um Pokémon do líder do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3). Filho "Gym" do corpo
## (WildEnemy, peça única: nó permitido, CLAUDE.md 1.1). Ataques dos dados (data/gyms.json, Gyms.Attack):
## - "fan": leque de tiros mirados no jogador (EnemyShots, em lote);
## - "ring": anel de tiros em volta do corpo (EnemyShots);
## - "dash": para, avisa a linha no chão por `windup` s e investe `time` s a `speed` px/s; fere o jogador uma vez.
## Um ataque com `rage_only` só sai com o ás em fúria (fatia K5).
## O ás (último da equipe) entra em fúria abaixo de Gyms.rage_at da vida: recarga × cd_k, velocidade × spd_k, leque com
## +extra tiros, o corpo brilha em vermelho e a arena acelera (sinal `enraged`).
## Fatia K5d: o sinal `attacked` avisa cada ataque que saiu (a arena de Veneno faz os clones de fumaça repetirem os leques) e
## `mimic` repete um leque de outro ponto, com o dano × fator e outra cor (sem contar em `shots`).
## Fatia K5g: `ring_at` solta um anel de outro ponto (o Dugtrio saindo do buraco) e `dashing` diz se a investida corre.

signal enraged
signal attacked(a: Gyms.Attack)

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const PLAYER_R := 12.0
const RAGE_TINT := Color(1.0, 0.55, 0.5)
const RETRY := 0.4 ## s até tentar de novo um ataque que estava fora de alcance

var body: Node2D
var member: Gyms.Member
var angry := false
## Quantos tiros e investidas saíram (checks).
var shots := 0
var dashes := 0
## Vezes que cada ataque saiu, na ordem dos dados (checks).
var fired := PackedInt32Array()
## Tiros repetidos por `mimic` (checks).
var mimic_shots := 0

var _dmg_k := 1.0
var _cd_k := 1.0
var _color := Color.WHITE
var _puff := Color(0.8, 0.74, 0.6) ## poeira/borrifo do anel: a cor do tiro puxada para o claro
var _type := -1
var _timers := PackedFloat32Array()
var _player: Node2D
var _horde: HordeSystem
var _base_speed := 0.0
# Investida: 0 parado, 1 aviso, 2 correndo.
var _dash_phase := 0
var _dash_left := 0.0
var _dash_dir := Vector2.ZERO
var _dash_hit := false
var _dash_attack: Gyms.Attack
var _lane: Node2D
var _pulse := 0.0


## `dmg_k`: dificuldade × ameaça; `cd_k`: recarga da dificuldade. `color`/`type_ix`: cor dos tiros e tipo (defesa).
func setup(m: Gyms.Member, dmg_k: float, cd_k: float, color: Color, type_ix: int) -> void:
	body = get_parent() as Node2D
	member = m
	_dmg_k = dmg_k
	_cd_k = cd_k
	_color = color
	_puff = color.lerp(Color(0.92, 0.9, 0.84), 0.55)
	_type = type_ix
	_base_speed = float(body.get("speed"))
	_timers.resize(m.attacks.size())
	fired.resize(m.attacks.size())
	for i in m.attacks.size():
		# Primeiro ataque um pouco depois de entrar, desencontrados.
		_timers[i] = m.attacks[i].every * cd_k * (0.6 + 0.25 * float(i))
	_lane = Node2D.new()
	_lane.name = "DashLane"
	_lane.z_as_relative = false
	_lane.z_index = -2
	_lane.draw.connect(_draw_lane)
	body.add_child(_lane)


func _physics_process(delta: float) -> void:
	if body == null or float(body.get("hp")) <= 0.0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _horde == null:
		_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	if _player == null:
		return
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
	for i in member.attacks.size():
		_timers[i] -= delta
		if _timers[i] > 0.0:
			continue
		var a := member.attacks[i]
		if a.rage_only and not angry:
			_timers[i] = RETRY
			continue
		# Fora de alcance: tenta de novo logo (não perde a vez inteira).
		if _attack(a):
			_timers[i] = a.every * _cd_k * (Gyms.rage_cd_k if angry else 1.0)
			fired[i] += 1
			attacked.emit(a)
		else:
			_timers[i] = RETRY
		if _dash_phase != 0:
			return


func _attack(a: Gyms.Attack) -> bool:
	var from := body.global_position - Vector2(0.0, 14.0)
	var aim := _player.global_position - from
	if aim.length_squared() > a.range_px * a.range_px or aim.length_squared() < 1.0:
		return false
	match a.kind:
		"fan":
			if body.has_method("play_attack"):
				body.call("play_attack", "Shoot", 1.3)
			_fan(from, aim.angle(), a, 1.0, _color)
		"ring":
			if body.has_method("play_attack"):
				body.call("play_attack", "Shoot", 1.3)
			var turn := Rng.elite.randf() * TAU
			for k in a.n:
				_shot(from, Vector2.from_angle(turn + TAU * float(k) / float(a.n)), a.dmg, _color)
			Parts.burst(get_tree(), Parts.DUST, body.global_position, 3, 70.0, -PI * 0.5, TAU, _puff, 12.0, 0.5)
		"dash":
			if body.has_method("play_attack"):
				body.call("play_attack", "Charge", 1.15)
			_dash_attack = a
			_dash_phase = 1
			_dash_left = a.windup
			_dash_dir = aim.normalized()
			_dash_hit = false
			body.set("hold_t", a.windup + a.time + 0.1)
			_lane.queue_redraw()
	return true


func _fan(from: Vector2, base: float, a: Gyms.Attack, k: float, color: Color) -> int:
	var n := a.n + (Gyms.rage_extra if angry else 0)
	for j in n:
		var off := (float(j) - float(n - 1) * 0.5) * a.spread
		_shot(from, Vector2.from_angle(base + off), a.dmg * k, color)
	return n


func _shot(from: Vector2, dir: Vector2, dmg: float, color: Color) -> void:
	if _horde == null or _horde.shots == null:
		return
	_horde.shots.add(from, dir, dmg * _dmg_k, color, int(body.get("side")), _type)
	shots += 1


## Repete o leque `a` saindo de `from` (mirado no jogador), com o dano × `k` e a cor `color` (os clones de fumaça da arena de
## Veneno). Só leques; os tiros não contam em `shots`.
func mimic(from: Vector2, a: Gyms.Attack, k: float, color: Color) -> void:
	if a.kind != "fan" or _player == null or _horde == null or _horde.shots == null:
		return
	var aim := _player.global_position - from
	if aim.length_squared() < 1.0:
		return
	var before := shots
	mimic_shots += _fan(from, aim.angle(), a, k, color)
	shots = before


## Anel de `n` tiros saindo de `from`, com o dano dos dados × `_dmg_k` (fatia K5g: o Dugtrio saindo do buraco). Conta em
## `shots`.
func ring_at(from: Vector2, n: int, dmg: float) -> void:
	if _horde == null:
		_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	var turn := Rng.elite.randf() * TAU
	for k in n:
		_shot(from, Vector2.from_angle(turn + TAU * float(k) / float(maxi(1, n))), dmg, _color)


## Em investida agora (o aviso ou a corrida)? A arena não interrompe (fatia K5g: o Dugtrio só cava parado).
func dashing() -> bool:
	return _dash_phase != 0


func _dash_tick(delta: float) -> void:
	_dash_left -= delta
	if _dash_phase == 1:
		# Aviso: a linha no chão acompanha o jogador até o último terço.
		if _dash_left > _dash_attack.windup * 0.35:
			var aim := _player.global_position - body.global_position
			if aim.length_squared() > 1.0:
				_dash_dir = aim.normalized()
		_lane.queue_redraw()
		if _dash_left <= 0.0:
			_dash_phase = 2
			_dash_left = _dash_attack.time
			dashes += 1
			Parts.burst(get_tree(), Parts.DUST, body.global_position, 3, 90.0, _dash_dir.angle() + PI, 1.2, Color(0.8, 0.74, 0.6), 12.0, 0.45)
		return
	var spd := _dash_attack.speed * (Gyms.rage_spd_k if angry else 1.0)
	var step := Wild.free_step(body.global_position, _dash_dir, spd, false, delta) # respeita a arena (ArenaGrid)
	if step == Vector2.ZERO:
		_dash_left = 0.0
	body.global_position += step
	if not _dash_hit and not bool(_player.get("down")):
		var reach := float(body.get("radius")) + PLAYER_R
		if body.global_position.distance_squared_to(_player.global_position) < reach * reach:
			_dash_hit = true
			_player.call("hurt", _dash_attack.dmg * _dmg_k, member.name, int(body.get("side")), _type)
			Cam.kick_in(get_tree(), 1.2)
	if _dash_left <= 0.0:
		_dash_phase = 0
		body.set("hold_t", 0.0)
		_lane.queue_redraw()


func _enrage() -> void:
	angry = true
	body.set("speed", _base_speed * Gyms.rage_spd_k)
	Parts.burst(get_tree(), Parts.EMBER, body.global_position - Vector2(0, 20), 16, 140.0, -PI * 0.5, TAU, Color(1.0, 0.45, 0.25), 3.0, 0.8)
	Cam.kick_in(get_tree(), 1.6)
	enraged.emit()


func _draw_lane() -> void:
	if _dash_phase != 1 or _dash_attack == null:
		return
	var len := _dash_attack.speed * _dash_attack.time * (Gyms.rage_spd_k if angry else 1.0)
	var u := clampf(1.0 - _dash_left / maxf(0.01, _dash_attack.windup), 0.0, 1.0)
	var to := _dash_dir * len
	var w := float(body.get("radius")) * 2.0
	_lane.draw_line(Vector2.ZERO, to, Color(1.0, 0.4, 0.3, 0.16 + 0.2 * u), w)
	_lane.draw_line(Vector2.ZERO, to * u, Color(1.0, 0.5, 0.35, 0.35 + 0.3 * u), 4.0)
