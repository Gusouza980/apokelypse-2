class_name HiveKing
extends Node

## Cérebro do Beedrill-rei (plano docs/plans/2026-12-09-kanto.md, fatia K2). Filho "Hive" do corpo (WildEnemy): é peça
## única (nó permitido, CLAUDE.md 1.1); as abelhas que ele chama vivem na horda em lote (HordeSystem.spawn, espécie
## `RunCast.swarm_sid`) e os ferrões são tiros inimigos em lote (EnemyShots). Dois usos, mesmo cérebro:
## - Colmeia (evento do local, HiveEvent): o rei é um elite sem afixos e vai embora depois de `secs` s (`timed`).
## - Final da Floresta (RunDirector): o rei grande do grupo "finale", sem limite de tempo, mais bravo abaixo de `rage_at`.
## - Finais dos outros locais especiais (fatia K6: Clefable do Monte Lua, Weezing do Esconderijo Rocket, Gengar da Torre): o
##   mesmo cérebro, com a espécie do séquito e o tipo/cor dos tiros (`sting.type`, `sting.color`) no bloco do final.
## Números de data/site_themes.json (events.hive e finales.hive_king), lidos uma vez em `setup` para variáveis tipadas.

## O rei saiu da árvore: `killed` = derrubado (o corpo caiu com vida 0); senão foi embora no fim do tempo.
signal finished(killed: bool, at: Vector2)

const Parts := preload("res://scripts/fx_particles.gd")

var body: Node2D
var killed := false
var left_area := false
## Quantas abelhas e ferrões saíram (checks).
var swarmed := 0
var stung := 0

var _horde: HordeSystem
var _player: Node2D
var _sid := -1
var _hp_mul := 1.0
var _dmg_mul := 1.0
var _spd_mul := 1.0
var _timed := false
var _left := 0.0
var _swarm_every := 2.6
var _swarm_n := 6
var _swarm_max := 30
var _swarm_ring := 40.0
var _swarm_hp := 0.5
var _swarm_dmg := 0.6
var _swarm_spd := 1.3
var _cap_extra := 24
var _sting_every := 2.4
var _sting_n := 3
var _sting_spread := 0.32
var _sting_dmg := 10.0
## Parte real do dano dos ferrões: Balance.boss_true_frac no final (chefe); 0 no evento da Colmeia (elite).
var _true_frac := 0.0
var _sting_range2 := 340.0 * 340.0
var _sting_color := Color("ffd23f")
var _rage_at := 0.0
var _rage_k := 1.0
var _swarm_t := 1.0
var _sting_t := 1.2
var _shot_type := -1 ## tipo dos tiros (índice em Journal.types; `sting.type`, Inseto na Colmeia)
var _minions := PackedInt32Array()


## `hive`: bloco events.hive; `over`: ajustes do final (finales.hive_king) ou {} na Colmeia. `hp_mul`/`dmg_mul`/`spd_mul`:
## fatores de nascimento das abelhas (os da horda no segundo da run). `sting_dmg`: dano de cada ferrão. `secs` > 0 = o rei
## vai embora nesse tempo (Colmeia); 0 = fica até cair (final). `cd_mul`: recarga dos ferrões (dificuldade do final).
func setup(hive: Dictionary, over: Dictionary, sid: int, hp_mul: float, dmg_mul: float, spd_mul: float, sting_dmg: float, secs: float, cd_mul := 1.0) -> void:
	body = get_parent() as Node2D
	_sid = sid
	_hp_mul = hp_mul
	_dmg_mul = dmg_mul
	_spd_mul = spd_mul
	_timed = secs > 0.0
	_left = secs
	var sw: Dictionary = (hive["swarm"] as Dictionary).duplicate()
	var st: Dictionary = (hive["sting"] as Dictionary).duplicate()
	for k: Variant in (over.get("swarm", {}) as Dictionary).keys():
		sw[k] = over["swarm"][k]
	for k: Variant in (over.get("sting", {}) as Dictionary).keys():
		st[k] = over["sting"][k]
	_swarm_every = float(sw["every"])
	_swarm_n = int(sw["n"])
	_swarm_max = int(sw["max"])
	_swarm_ring = float(sw["ring"])
	_swarm_hp = float(sw["hp"])
	_swarm_dmg = float(sw["dmg"])
	_swarm_spd = float(sw["spd"])
	_cap_extra = int(sw["cap_extra"])
	_sting_every = float(st["every"]) * cd_mul
	_sting_n = int(st["n"])
	_sting_spread = float(st["spread"])
	_sting_dmg = sting_dmg
	_true_frac = 0.0 if over.is_empty() else Balance.boss_true_frac
	_sting_range2 = float(st["range"]) * float(st["range"])
	_sting_color = Color(str(st["color"]))
	_rage_at = float(over.get("rage_at", 0.0))
	_rage_k = float(over.get("rage_k", 1.0))
	_swarm_t = _swarm_every * 0.4
	_sting_t = _sting_every * 0.5
	var journal := get_node_or_null("/root/Journal")
	if journal != null:
		_shot_type = (journal.get("types") as Array).find(str(st.get("type", "bug")))


func _exit_tree() -> void:
	if body == null:
		return
	killed = float(body.get("hp")) <= 0.0
	finished.emit(killed, body.global_position)


func _physics_process(delta: float) -> void:
	if body == null or float(body.get("hp")) <= 0.0 or left_area:
		return
	if _horde == null:
		_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _timed:
		_left -= delta
		if _left <= 0.0:
			leave()
			return
	# Grito de entrada do elite (EliteEntrance): parado, sem chamar enxame.
	if float(body.get("hold_t")) > 0.0:
		return
	var angry := _rage_at > 0.0 and float(body.get("hp")) < float(body.get("max_hp")) * _rage_at
	_swarm_t -= delta
	if _swarm_t <= 0.0:
		_swarm_t = _swarm_every * (_rage_k if angry else 1.0)
		_swarm()
	_sting_t -= delta
	if _sting_t <= 0.0:
		_sting_t = _sting_every
		_sting()


## Segundos até ir embora (Colmeia); -1 no final.
func time_left() -> float:
	return _left if _timed else -1.0


## Chama `_swarm_n` abelhas em volta do rei, até `_swarm_max` vivas dele e sem passar o teto de vivos + `_cap_extra`.
func _swarm() -> void:
	if _horde == null or _sid < 0:
		return
	var n := 0
	for i in range(_minions.size() - 1, -1, -1):
		if Combat.is_alive(_minions[i]):
			n += 1
		else:
			_minions.remove_at(i)
	if Combat.common_alive() > RunConfig.diff.alive_cap + _cap_extra:
		return
	var at0 := body.global_position
	# A colmeia se abre: um sopro de pó dourado no rei (lote de partículas, uma vez por enxame).
	Parts.burst(get_tree(), Parts.MOTE, at0 - Vector2(0, 16.0), 10, 120.0, -PI * 0.5, TAU, _sting_color, 2.0, 0.5)
	for k in _swarm_n:
		if n >= _swarm_max:
			break
		var ang := Rng.elite.randf() * TAU
		var at := at0 + Vector2(cos(ang) * _swarm_ring, sin(ang) * _swarm_ring * 0.75)
		var ref := _horde.spawn(_sid, at, _hp_mul * _swarm_hp, _dmg_mul * _swarm_dmg, _spd_mul * _swarm_spd)
		if ref >= 0:
			_minions.append(ref)
			n += 1
			swarmed += 1


## Ferrões em leque na direção do jogador (Míssil de Agulha), se ele está ao alcance.
func _sting() -> void:
	if _horde == null or _horde.shots == null or _player == null:
		return
	var from := body.global_position - Vector2(0.0, 12.0)
	var aim := _player.global_position - from
	if aim.length_squared() > _sting_range2 or aim.length_squared() < 1.0:
		return
	var base := aim.angle()
	var side := int(body.get("side"))
	if body.has_method("play_attack"):
		body.call("play_attack", "Shoot", 1.3)
	for k in _sting_n:
		var off := (float(k) - float(_sting_n - 1) * 0.5) * _sting_spread
		_horde.shots.add(from, Vector2.from_angle(base + off), _sting_dmg, _sting_color, side, _shot_type, _true_frac)
		stung += 1


## Fim do tempo da Colmeia: o rei some num rodopio de poeira, sem espólio (não morreu).
func leave() -> void:
	left_area = true
	Parts.burst(get_tree(), Parts.MOTE, body.global_position - Vector2(0, 14.0), 14, 160.0, -PI * 0.5, PI, _sting_color, 3.0, 0.6)
	body.queue_free()
