class_name MarowakEvent
extends SiteEvent

## Marowak fantasma, o evento da Torre Pokémon (plano docs/plans/2026-12-09-kanto.md, fatia K6; números em
## data/site_themes.json events.marowak; calendário comum em SiteEvent). A mãe Marowak assombra o jogador por `secs` s: um
## vulto (marowak_ghost.gd, peça única fora do Combat: não toma dano, como nos jogos sem o Silph Scope) que flutua até ele
## atravessando tudo, some e reaparece perto (com aviso), atira leques de ossos e anéis de lamentos (tiros inimigos em lote,
## EnemyShots). Cada vez que encosta conta um toque; com `strikes` toques ela não se acalma e vai embora sem nada. Sobreviveu
## ao tempo: ela encontra a paz, cura uma parte da vida e deixa a bênção (SiteBoon) de +15% no dano de todos os golpes.

const FairyVfx := preload("res://scripts/fairy_fx.gd")
const GhostScript := preload("res://scripts/marowak_ghost.gd")

## Assombrações que acabaram em paz e em raiva; toques do vulto e tiros (checks).
var peace_n := 0
var rage_n := 0
var touches := 0
var bones := 0
var wails := 0
var blinks := 0
var ghost: Node2D
var left := 0.0

var _dex := 105
var _dist := Vector2(240, 300)
var _spd := 88.0
var _touch_r2 := 900.0
var _touch := 14.0
var _touch_cd := 1.2
var _strikes := 3
var _blink_every := 7.0
var _blink_warn := 0.6
var _blink_r := 170.0
var _bone_every := 2.4
var _bone_n := 3
var _bone_spread := 0.3
var _bone_dmg := 0.75
var _bone_color := Color.WHITE
var _wail_every := 6.0
var _wail_n := 10
var _wail_dmg := 0.6
var _wail_color := Color.WHITE
var _heal := 0.35
var _boon_all_k := 0.15
var _boon_s := 45.0
var _cd := 0.0
var _blink_t := 0.0
var _bone_t := 0.0
var _wail_t := 0.0
var _dmg := 1.0
var _ground := -1
var _ghost_type := -1


func _setup(c: Dictionary) -> void:
	_dex = int(c["dex"])
	_dist = Vector2(float(c["dist"][0]), float(c["dist"][1]))
	_spd = float(c["spd"])
	_touch_r2 = float(c["touch_r"]) * float(c["touch_r"])
	_touch = float(c["touch"])
	_touch_cd = float(c["touch_cd"])
	_strikes = int(c["strikes"])
	_blink_every = float(c["blink_every"])
	_blink_warn = float(c["blink_warn"])
	_blink_r = float(c["blink_r"])
	_bone_every = float(c["bone_every"])
	_bone_n = int(c["bone_n"])
	_bone_spread = float(c["bone_spread"])
	_bone_dmg = float(c["bone_dmg"])
	_bone_color = Color(str(c["bone_color"]))
	_wail_every = float(c["wail_every"])
	_wail_n = int(c["wail_n"])
	_wail_dmg = float(c["wail_dmg"])
	_wail_color = Color(str(c["wail_color"]))
	_heal = float(c["heal"])
	_boon_all_k = float(c["boon_all_k"])
	_boon_s = float(c["boon_s"])
	var journal := get_node_or_null("/root/Journal")
	if journal != null:
		_ground = (journal.get("types") as Array).find("ground")
		_ghost_type = (journal.get("types") as Array).find("ghost")


func active() -> bool:
	return ghost != null and is_instance_valid(ghost) and left > 0.0


func begin(t: float) -> Node2D:
	var player := _player()
	var host := get_tree().get_first_node_in_group("world")
	if player == null or host == null:
		return null
	var at := free_spot(player.global_position, _dist.x, _dist.y)
	if is_nan(at.x):
		return null
	var horde := _horde()
	_dmg = horde.run_cast.dmg_mul(t) if horde != null and horde.run_cast != null else 1.0
	ghost = GhostScript.new()
	ghost.name = "MarowakGhost"
	host.add_child(ghost)
	ghost.global_position = at
	ghost.call("setup", _dex, _strikes)
	left = _secs
	_cd = 0.0
	_blink_t = _blink_every
	_bone_t = _bone_every
	_wail_t = _wail_every
	_scheduled(t)
	_announce("O Marowak fantasma! Sobreviva %d s sem %d toques" % [roundi(_secs), _strikes], 3.2, "boss")
	Sfx.ui(Sfx.BOSS)
	return ghost


func _tick_active(delta: float) -> void:
	left -= delta
	var player := _player()
	if player == null or Combat.boss_alive(&"finale"):
		_finish(false, "")
		return
	if left <= 0.0:
		_finish(true, "")
		return
	_cd -= delta
	var g := ghost
	if bool(g.call("blinking")):
		return
	g.call("drift", player.global_position, _spd, delta)
	# Toque: fere e conta (o toque conta mesmo com o jogador piscando de dano: ela encostou).
	if _cd <= 0.0 and g.global_position.distance_squared_to(player.global_position) < _touch_r2:
		_cd = _touch_cd
		touches += 1
		if player.has_method("hurt"):
			player.call("hurt", _touch * _dmg, "Marowak", Stats.PHYSICAL, _ghost_type)
		var left_n := int(g.get("strikes_left")) - 1
		g.set("strikes_left", left_n)
		if left_n <= 0:
			_finish(false, "O Marowak não se acalmou")
			return
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink_t = _blink_every
		var to := free_spot(player.global_position, _blink_r * 0.85, _blink_r * 1.15)
		if not is_nan(to.x):
			g.call("blink_to", to, _blink_warn)
			blinks += 1
		return
	_bone_t -= delta
	if _bone_t <= 0.0:
		_bone_t = _bone_every
		_bones(g.global_position - Vector2(0, 20), player.global_position)
	_wail_t -= delta
	if _wail_t <= 0.0:
		_wail_t = _wail_every
		_wail(g.global_position - Vector2(0, 20))


## Leque de ossos (Bonemerang) na direção do jogador.
func _bones(from: Vector2, to: Vector2) -> void:
	var horde := _horde()
	if horde == null or horde.shots == null:
		return
	var base := (to - from).angle()
	for k in _bone_n:
		var off := (float(k) - float(_bone_n - 1) * 0.5) * _bone_spread
		horde.shots.add(from, Vector2.from_angle(base + off), _touch * _bone_dmg * _dmg, _bone_color, Stats.PHYSICAL, _ground)
		bones += 1


## Anel de lamentos em volta dela.
func _wail(from: Vector2) -> void:
	var horde := _horde()
	if horde == null or horde.shots == null:
		return
	for k in _wail_n:
		var ang := float(k) / float(_wail_n) * TAU
		horde.shots.add(from, Vector2.from_angle(ang), _touch * _wail_dmg * _dmg, _wail_color, Stats.SPECIAL, _ghost_type)
		wails += 1


func _finish(peace: bool, why: String) -> void:
	left = 0.0
	if ghost != null and is_instance_valid(ghost):
		ghost.call("vanish", peace)
	ghost = null
	if peace:
		peace_n += 1
		var player := _player()
		if player != null:
			player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * _heal))
			FairyVfx.heal(get_tree(), player.global_position, 1.0, true)
		SiteBoon.grant("", 0.0, _boon_all_k, _boon_s, "Paz do Marowak")
		_announce("O Marowak encontrou a paz: +%d%% de dano por %d s" % [roundi(_boon_all_k * 100.0), roundi(_boon_s)], 3.2, "shiny")
		Sfx.ui(Sfx.LEGEND)
		KeyItems.find(get_tree(), "seal_ghost") # Estrada Vitória
	else:
		rage_n += 1
		if why != "":
			_announce(why, 2.4, "tide")
