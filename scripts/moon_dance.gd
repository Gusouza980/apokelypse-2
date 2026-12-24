class_name MoonDance
extends SiteEvent

## Dança da Lua, o evento do Monte Lua (plano docs/plans/2026-12-09-kanto.md, fatia K6; números em data/site_themes.json
## events.moon_dance; calendário comum em SiteEvent). Num ponto livre perto do jogador, `n` Clefairy dançam em roda num
## círculo de luar por `secs` s. São peças únicas (MoonCircle, um nó com os sprites; fora do Combat: os golpes do jogador
## não os acertam). Quem da horda (ou nó inimigo) encosta neles fere, na regra do Pokémon perdido do web
## (js/systems/events.js lostTick: 4 + dano × 0,12 por inimigo, teto 30 a cada 0,5 s); a 0 de vida o Clefairy foge. Para a
## roda ter perigo, a cada `intrude_every` s entram `intrude_n` inimigos da horda em lote do lado oposto ao jogador. Terminou
## com pelo menos `need` Clefairy: bênção da lua (SiteBoon) de +30% no dano de Fada e +10% nos outros por 30 s. Menos que
## `need` no meio, ou o final chegando: acaba sem nada.

const FairyVfx := preload("res://scripts/fairy_fx.gd")
const GROUP := "moon_dance"
const MoonCircleScript := preload("res://scripts/moon_circle.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const SCRATCH := 64

## Danças que deram a bênção e que falharam (checks).
var blessed_n := 0
var failed_n := 0
## Dano total que os Clefairy levaram (checks).
var hurt_total := 0.0
## Inimigos que entraram pela roda (checks).
var intruded := 0
var circle: Node2D
var center := Vector2.ZERO
## Vida de cada Clefairy (0 = fugiu) e o relógio da dança.
var dancer_hp := PackedFloat32Array()
var clock := 0.0
var left := 0.0

var _dex := 35
var _n := 5
var _ring := 46.0
var _dist := Vector2(200, 280)
var _hp := 60.0
var _hit_every := 0.5
var _hit_base := 4.0
var _hit_per := 0.12
var _touch_ref := 12.0
var _hit_cap := 30.0
var _intrude_every := 3.0
var _intrude_n := 3
var _intrude_r := 170.0
var _intrude_hp := 1.0
var _need := 3
var _boon_type := "fairy"
var _boon_type_k := 0.3
var _boon_all_k := 0.1
var _boon_s := 30.0
var light_r := 175.0
var _hit_t := 0.0
var _intrude_t := 0.0
var _t0 := 0.0
var _scratch := PackedInt32Array()


func _setup(c: Dictionary) -> void:
	_dex = int(c["dex"])
	_n = int(c["n"])
	_ring = float(c["ring"])
	_dist = Vector2(float(c["dist"][0]), float(c["dist"][1]))
	_hp = float(c["hp"])
	_hit_every = float(c["hit_every"])
	_hit_base = float(c["hit_base"])
	_hit_per = float(c["hit_per"])
	_touch_ref = float(c["touch_ref"])
	_hit_cap = float(c["hit_cap"])
	_intrude_every = float(c["intrude_every"])
	_intrude_n = int(c["intrude_n"])
	_intrude_r = float(c["intrude_r"])
	_intrude_hp = float(c["intrude_hp"])
	_need = int(c["need"])
	_boon_type = str(c["boon_type"])
	_boon_type_k = float(c["boon_type_k"])
	_boon_all_k = float(c["boon_all_k"])
	_boon_s = float(c["boon_s"])
	light_r = float(c["light_r"])
	_scratch.resize(SCRATCH)
	dancer_hp.resize(_n)


func active() -> bool:
	return circle != null and is_instance_valid(circle) and left > 0.0


## Começa a dança agora. Devolve o círculo, ou null se não achou onde pô-lo.
func begin(t: float) -> Node2D:
	var player := _player()
	var host := get_tree().get_first_node_in_group("world")
	if player == null or host == null:
		return null
	var at := free_spot(player.global_position, _dist.x, _dist.y, _ring + 16.0)
	if is_nan(at.x):
		return null
	center = at
	clock = 0.0
	left = _secs
	_t0 = t
	_hit_t = _hit_every
	_intrude_t = _intrude_every * 0.5
	dancer_hp.fill(_hp)
	circle = MoonCircleScript.new()
	circle.name = "MoonCircle"
	host.add_child(circle)
	circle.global_position = at
	circle.call("setup", self, _dex, _n)
	_scheduled(t)
	_announce("Dança da Lua! Proteja os Clefairy", 3.0, "shiny")
	Sfx.ui(Sfx.SHINY)
	return circle


## Onde está o Clefairy `i` agora (a roda gira e cada um pula no seu tempo).
func dancer_pos(i: int) -> Vector2:
	var ang := float(i) / float(_n) * TAU + clock * 0.7
	return center + Vector2(cos(ang) * _ring, sin(ang) * _ring * 0.62)


func dancers_left() -> int:
	var n := 0
	for i in _n:
		if dancer_hp[i] > 0.0:
			n += 1
	return n


func _tick_active(delta: float) -> void:
	clock += delta
	left -= delta
	if Combat.boss_alive(&"finale"):
		_finish(false, "")
		return
	_hit_t -= delta
	if _hit_t <= 0.0:
		_hit_t = _hit_every
		_bites()
	if dancers_left() < _need:
		_finish(false, "Os Clefairy fugiram assustados")
		return
	_intrude_t -= delta
	if _intrude_t <= 0.0:
		_intrude_t = _intrude_every
		_intrude()
	if left <= 0.0:
		_finish(true, "")


## Quem encosta nos Clefairy fere (regra do Pokémon perdido do web, com o dano da horda no segundo da run).
func _bites() -> void:
	var horde := _horde()
	var t := float(_run.get("time"))
	var bite := _hit_base + _hit_per * _touch_ref * (horde.run_cast.dmg_mul(t) if horde != null and horde.run_cast != null else 1.0)
	for i in _n:
		if dancer_hp[i] <= 0.0:
			continue
		var at := dancer_pos(i)
		var found := Combat.each_in_circle(at, 10.0, _scratch, false)
		if found <= 0:
			continue
		var hit := minf(_hit_cap, bite * float(found))
		dancer_hp[i] = maxf(0.0, dancer_hp[i] - hit)
		hurt_total += hit
		circle.call("flash", i)
		if dancer_hp[i] <= 0.0:
			circle.call("flee", i)


## Inimigos da horda entram do lado oposto ao jogador, a `intrude_r` px do círculo, para cruzar a roda.
func _intrude() -> void:
	var horde := _horde()
	var player := _player()
	if horde == null or horde.run_cast == null or player == null:
		return
	if Combat.common_alive() > RunConfig.diff.alive_cap + 24:
		return
	var t := float(_run.get("time"))
	var cast := horde.run_cast
	var away := (center - player.global_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	var map := get_tree().get_first_node_in_group("clearing_map")
	for k in _intrude_n:
		var side := (float(k) - float(_intrude_n - 1) * 0.5) * 0.45
		var at := center + away.rotated(side) * _intrude_r
		if map != null and bool(map.call("solid", at)):
			continue
		var sid := cast.pick(t, Rng.elite)
		if sid < 0:
			continue
		if horde.spawn(sid, at, cast.hp_mul(t) * _intrude_hp, cast.dmg_mul(t), cast.spd_mul(t)) >= 0:
			intruded += 1


func _finish(ok: bool, why: String) -> void:
	left = 0.0
	if ok:
		blessed_n += 1
		SiteBoon.grant(_boon_type, _boon_type_k, _boon_all_k, _boon_s, "Bênção da Lua")
		var player := _player()
		if player != null:
			FairyVfx.heal(get_tree(), player.global_position, 1.0, true)
		_announce("Bênção da Lua: Fada +%d%% e o resto +%d%% por %d s" % [roundi(_boon_type_k * 100.0), roundi(_boon_all_k * 100.0), roundi(_boon_s)], 3.2, "shiny")
		Sfx.ui(Sfx.LEGEND)
		KeyItems.find(get_tree(), "seal_moon") # Estrada Vitória
	else:
		failed_n += 1
		if why != "":
			_announce(why, 2.4, "tide")
	if circle != null and is_instance_valid(circle):
		circle.call("outro", ok)
	circle = null
