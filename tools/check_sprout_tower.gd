extends SceneTree

## Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_sprout_tower.gd [-- --fall]
## Confere, no salão: terreno (todo chão alcançável, peça sólida não fecha rota, prêmio só pela ponte); elenco do tema e das duas
## gerações; o aviso não move ninguém; inclinado, jogador, horda e cristal escorregam e quem está atrás da viga não; o que voa
## não escorrega; peça pesada desliza, esmaga a horda, fere o jogador e volta a ser obstáculo; o rombo engole a horda e devolve o
## jogador ferido; a ponte abre com o piso e espera quem está nela; a virada solta Gastly e gira a queda.
## No final: o salão sai do mapa; a equipe na ordem, com vida e golpes certos; escorrega, menos atrás do poste; o sino fere e
## deixa o Pokémon Exposto; o rasante no poste também; a fúria vai e volta; a vitória grava. `--fall`: a derrota não grava.

const SITE := "sprout_tower"
const Gen := preload("res://scripts/world_gen.gd")
const TEAM: Array[int] = [69, 164, 71]

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _horde: Node
var _battle: Node
var _mech: Node
var _step := 0
var _wait := 0
var _fail := ""
var _fall := false
var _at := Vector2.ZERO
var _foe := Vector2.ZERO
var _gem: Node2D
var _n := 0
var _member := 0
var _seen := {}


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 5200:
		_check(false, "preso neste passo")
	if _fail != "":
		return _finish()
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if _step >= 20:
		return _final()
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("threat", Regions.threat_of(SITE))
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
			_check(not Regions.site(SITE).wip, "o local está aberto")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_next()
		1:
			if _wait < 6:
				return false
			_boot()
			if _fall:
				_time(599.5)
				_step = 20
				_wait = 0
				return false
			_terrain()
			_cast()
			_next()
		2: # aviso: ninguém se mexe
			if _wait == 1:
				_player.global_position = _open_spot()
				_ev.call("start", SproutLayout.EAST)
				_at = _player.global_position
				return false
			if int(_ev.get("phase")) == 1:
				_check(_player.global_position.distance_to(_at) < 1.0, "no aviso o piso ainda está no nível")
				_check(is_zero_approx(float(_ev.get("lean"))), "no aviso não pende")
				return false
			_check(_wait > 120, "aviso curto: %d quadros" % _wait)
			_horde.call("clear")
			_foe = _at + Vector2(-60, 70)
			_horde.call("spawn", _walker(), _foe)
			_horde.call("spawn", _walker(true), _foe + Vector2(0, 30))
			_gem = _drop_gem(_at + Vector2(-180, 20))
			_n = 0
			for l: Node2D in _ev.get("loose"):
				_n += int(not bool(l.get("resting")))
			_check(_n == (_ev.get("loose") as Array).size(), "todas as peças soltas correm")
			_next()
		3: # inclinado
			if _wait < 50:
				return false
			_check(_player.global_position.x > _at.x + 30.0, "o jogador escorrega para leste: %s de %s" % [_player.global_position, _at])
			_check(not bool(_ev.get("firm")), "em campo aberto ninguém se firma")
			_check((_horde.get("pos") as PackedVector2Array)[0].x > _foe.x + 60.0, "a horda escorrega")
			_check(_gem != null, "sem cristal para conferir")
			if _gem != null:
				_check(_gem.global_position.x > _at.x - 140.0, "o cristal escorrega: %s" % _gem.global_position)
			_next()
		4: # atrás da viga
			var beam := _beam()
			if _wait == 1:
				_at = beam + Vector2(-44, -6)
				_player.global_position = _at
				return false
			if _wait < 40:
				return false
			_check(int(_ev.get("phase")) == 2 and bool(_ev.get("firm")), "a viga firma")
			_check(_player.global_position.distance_to(_at) < 6.0, "atrás da viga não escorrega: %s de %s" % [_player.global_position, _at])
			_player.global_position = beam + Vector2(50, -6) # do lado de baixo não vale
			_next()
		5:
			if _wait < 4:
				return false
			_check(not bool(_ev.get("firm")), "do lado de baixo a viga não firma")
			_player.set("hovers", true)
			_at = _player.global_position
			_next()
		6:
			if _wait < 20:
				return false
			_check(_player.global_position.distance_to(_at) < 1.0, "quem voa não escorrega")
			_player.set("hovers", false)
			_next()
		7: # volta ao nível
			if int(_ev.get("phase")) != 0:
				return false
			_check(is_zero_approx(float(_ev.get("lean"))), "nível")
			for l: Node2D in _ev.get("loose"):
				_check(bool(l.get("resting")) and Obstacles.blocks(l.position, 2.0), "a peça parada é obstáculo")
				_check(int(_ev.call("cell", l.position)) == 1, "a peça ficou no chão: %s" % l.position)
			_next()
		8: # horda e cristal escorregam, a peça esmaga
			if _wait == 1:
				_hold_tilt(SproutLayout.WEST)
				_horde.call("clear")
				_foe = _open_spot()
				_player.global_position = _foe + Vector2(0, 240)
				_horde.call("spawn", _walker(), _foe)
				var heavy: Node2D = (_ev.get("loose") as Array)[0]
				heavy.position = _foe + Vector2(110, -20)
				for k in 6:
					_horde.call("spawn", _walker(), _foe + Vector2(20 - k * 12, -20))
				_n = int(_ev.get("crushed"))
				heavy.set("vel", Vector2(-240, 0))
				return false
			if _wait < 70:
				return false
			_check(int(_ev.get("crushed")) > _n, "a peça pesada esmaga a horda")
			_next()
		9: # a peça fere o jogador
			if _wait == 1:
				_hold_tilt(SproutLayout.WEST)
				_player.set("dev_god", false)
				_player.set("max_hp", 1.0e6)
				_player.set("hp", 1.0e6)
				_horde.call("clear")
				_at = _open_spot()
				_n = int(_player.get("hp"))
				((_ev.get("loose") as Array)[0] as Node2D).position = _at + Vector2(90, 8)
			_player.global_position = _at
			_horde.call("clear")
			if float(_player.get("hp")) >= _n and _wait < 120:
				return false
			var lost := float(_n) - float(_player.get("hp"))
			_check(lost > 8.0 and lost < 60.0, "dano da peça pesada: %s" % lost)
			_next()
		10: # rombo: a horda cai, o jogador volta ferido
			if _wait == 1:
				_hold_tilt(SproutLayout.EAST)
				var g := SproutLayout.px(SproutLayout.GAPS[SproutLayout.EAST])
				_n = int(_ev.get("foe_falls"))
				_player.global_position = g.position + Vector2(-300, 60)
				for k in 5:
					_horde.call("spawn", _walker(), g.position + Vector2(-20, 40 + k * 6))
				return false
			if _wait < 60:
				return false
			_check(int(_ev.get("foe_falls")) > _n, "o rombo engole a horda")
			_check(float(_ev.get("bridges")[SproutLayout.EAST].get("down")) > 0.0, "a ponte desce do lado da queda")
			_check(SproutLayout.bridges[SproutLayout.NORTH] == 0 and SproutLayout.bridges[SproutLayout.SOUTH] == 0, "e não as dos lados")
			_n = int(_player.get("hp"))
			_player.global_position = SproutLayout.px(SproutLayout.ISLANDS[SproutLayout.EAST]).get_center()
			_next()
		11: # a ponte espera quem está na ilha
			if _wait == 1:
				_ev.set("_t", 0.0)
			_player.global_position = SproutLayout.px(SproutLayout.ISLANDS[SproutLayout.EAST]).get_center()
			_horde.call("clear")
			if _wait < 420:
				return false
			_check(int(_ev.get("phase")) == 0 and SproutLayout.bridges[SproutLayout.EAST] == 1, "a ponte espera quem está na ilha")
			_check(_reach(SproutLayout.tile_of(_player.global_position)).size() > 1000, "dá para voltar da ilha")
			_player.global_position = _open_spot()
			_next()
		12:
			if _wait < 260:
				return false
			_check(SproutLayout.bridges[SproutLayout.EAST] == 0, "sem ninguém, a ponte recolhe")
			_n = int(_ev.get("player_falls"))
			_at = Vector2(float(_player.get("hp")), 0)
			_player.global_position = SproutLayout.px(SproutLayout.GAPS[SproutLayout.WEST]).position + Vector2(50, 50)
			_next()
		13:
			if _wait < 80:
				return false
			_check(int(_ev.get("player_falls")) == _n + 1, "caiu uma vez")
			_check(_player.visible and int(_ev.call("cell", _player.global_position)) == 1, "volta para o chão")
			_check(float(_player.get("hp")) < _at.x and float(_player.get("hp")) > _at.x * 0.8, "a queda tira um décimo da vida")
			_player.set("dev_god", true)
			_time(301.0)
			_next()
		14: # virada
			if not bool(_ev.get("cracked")):
				_ev.set("_t", 5.0)
				_check(_wait < 60, "o pilar não rachou aos 300 s")
				return false
			_player.global_position = _open_spot()
			_horde.call("clear")
			_ev.call("start", SproutLayout.NORTH)
			_check(int(_ev.get("ghosts_n")) > 0, "os sinos soltam Gastly")
			_ev.set("_t", 0.0)
			_next()
		15:
			_player.global_position = _open_spot()
			if _wait < 240:
				return false
			var turned := absf(Vector2.UP.angle_to(_ev.get("dir")))
			_check(turned > 1.0, "a queda gira: %s" % turned)
			_hold_tilt(SproutLayout.SOUTH) # o final chega com o piso pendendo
			_time(599.5)
			_step = 20
			_wait = 0
	return false


# ---------------------------------------------------------------- final

func _final() -> bool:
	match _step:
		20:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null:
				return false
			if str(_battle.get("phase")) == "intro":
				if _wait % 40 == 0:
					(_battle.call("intro") as Node).call("skip")
				return false
			if str(_battle.get("phase")) != "fight":
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			_swept("no final")
			_check(get_nodes_in_group("chest").filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem baú")
			_next()
		21: # cada membro: vida, golpes e queda
			var body := _body()
			if body == null:
				_wait = 0
				return false
			var kit := Gyms.legend_of(SITE).team[_member]
			if _wait == 1:
				_check(kit.dex == TEAM[_member], "ordem da equipe")
				var want := kit.hp * float(root.get_node("RunConfig").call("boss_hp_mul")) * Regions.threat_of(SITE)
				_check(absf(float(body.get("max_hp")) - want) < 2.0, "vida de %s: %s, esperado %s" % [kit.name, body.get("max_hp"), want])
				if _fall:
					_player.set("dev_god", false)
					_mech.call("_warn", Vector2.RIGHT, 0.1, 3.0)
				if _member == 0:
					_step = 30 if not _fall else 40
					_wait = 0
					return false
				body.set("hp", float(body.get("max_hp")) * 0.45)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 300.0
			var fired: PackedInt32Array = (_battle.get("brain") as Node).get("fired")
			if _wait < 5000 and fired.slice(0, kit.kit.size()).has(0):
				return false
			print("%s: todos os golpes em %.0f s %s" % [kit.name, _wait / 60.0, fired])
			for k in kit.kit.size():
				_check(fired[k] > 0, "%s não usou %s" % [kit.name, kit.kit[k].id])
			_drop_member()
		22:
			if _member < TEAM.size():
				if _body() != null and _body_dex() == TEAM[_member]:
					_step = 21
					_wait = 0
				return false
			if not bool(_run.get("won")):
				_check(_wait < 300, "a queda do ás vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			_check((_mech.get("bell_at") as PackedVector2Array).is_empty() if is_instance_valid(_mech) else true, "nenhum sino em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 2200, "pagamento: %s" % [(_run.get("_payout") as Dictionary).get("site", {})])
			return _finish()
		30: # a regra na arena
			(_battle.get("brain") as Node).set("_rest", 1.0e9)
			var at := _center() + Vector2(-60, 80)
			if _wait == 1:
				_player.global_position = at
				_body().global_position = _center() + Vector2(0, -260)
				_mech.call("_warn", Vector2.RIGHT, 0.4, 1.2)
				_at = at
				return false
			if int(_mech.get("phase")) != 0:
				return false
			_check(_player.global_position.x > _at.x + 50.0, "a arena também escorrega")
			_next()
		31: # atrás do poste e sino no Pokémon
			var post: Vector2 = (_mech.get("post_at") as PackedVector2Array)[1]
			if _wait == 1:
				_player.set("dev_god", true)
				_player.global_position = post + Vector2(-56, 0)
				_mech.call("_warn", Vector2.RIGHT, 0.4, 2.6)
				_at = _player.global_position
			if int(_mech.get("phase")) != 0 or _wait < 5:
				_body().global_position = _center() + Vector2(-400, post.y - _center().y)
				if int(_mech.get("phase")) == 2:
					_check(_player.global_position.distance_to(_at) < 3.0, "atrás do poste não escorrega")
				return false
			_check(int(_mech.get("bell_hits")) == 1, "o sino derruba o Pokémon: %d" % _mech.get("bell_hits"))
			_check(float(_body().get("taken_k")) > 1.0, "e ele fica Exposto")
			_next()
		32: # sino no jogador
			if _wait == 1:
				_player.set("dev_god", false)
				_player.set("hp", float(_player.get("max_hp")))
				_n = int(_player.get("hp"))
				_body().global_position = _center() + Vector2(0, -300)
				_mech.call("_warn", Vector2.RIGHT, 0.4, 2.6)
				_mech.set("_hurt_cd", 0.0)
			_player.global_position = _center() + Vector2(-60, 100)
			if _wait == 2:
				_mech.call("_hang_bells")
			if int(_mech.get("phase")) != 0:
				return false
			_check(float(_player.get("hp")) < _n, "o sino fere o jogador")
			_player.set("dev_god", true)
			_mech.call("set_rage", true)
			_mech.set("_t", 0.0)
			_n = int(_mech.get("tilts"))
			_next()
		33: # fúria: vai e volta
			if int(_mech.get("phase")) != 0 or _wait < 5:
				_check((_mech.get("bell_at") as PackedVector2Array).size() in [0, 3], "três sinos na fúria")
				return false
			_check(int(_mech.get("tilts")) == _n + 2, "na fúria o piso vai e volta: %d" % (int(_mech.get("tilts")) - _n))
			_mech.call("set_rage", false)
			var post: Vector2 = (_mech.get("post_at") as PackedVector2Array)[0]
			_check(float(_mech.call("strike_pillar", post + Vector2(-50, 0), 24.0, false)) > 1.0, "o rasante no poste expõe")
			_check(is_zero_approx(float(_mech.call("strike_pillar", post + Vector2(-50, 0), 24.0, false))), "o poste rachado descansa")
			_drop_member()
		40: # derrota no meio da inclinação
			if _wait == 20:
				_player.call("hurt", 1.0e9, "check")
			if _wait < 160:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			_swept("na derrota")
			return _finish()
	return false


func _drop_member() -> void:
	var body := _body()
	body.set("taken_k", 1.0)
	body.set("hp", 1.0)
	body.call("hurt", 1.0e9, "check")
	_member += 1
	_step = 22
	_wait = 0


func _body() -> Node2D:
	var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
	return b as Node2D if b != null and is_instance_valid(b) and str(_battle.get("phase")) == "fight" else null


func _body_dex() -> int:
	return Gyms.legend_of(SITE).team[int(_battle.get("index"))].dex


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


## O que era do salão saiu do mapa, e o piso dele está no nível.
func _swept(when: String) -> void:
	for kind in ["SproutLoose", "SproutPillar", "SproutBridge0", "SproutMarks"]:
		for n in _scene.find_children(kind + "*", "", true, false):
			_check(n.is_queued_for_deletion(), "%s: sobrou %s" % [when, n.name])
	_check(int(_ev.get("phase")) == 0 and is_zero_approx(float(_ev.get("lean"))), "%s: o salão continua pendendo" % when)
	_check((_ev.get("loose") as Array).is_empty(), "%s: peças soltas" % when)


# ---------------------------------------------------------------- salão

func _boot() -> void:
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var weapons := _player.get_node_or_null("Combat")
	if weapons != null:
		weapons.process_mode = Node.PROCESS_MODE_DISABLED
	_ev = _run.get_node("Event")
	_horde = get_first_node_in_group("horde")
	# Sem a tela de carga, quem sorteia o elenco é a ferramenta.
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	_horde.call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_check(is_equal_approx(float(_run.get("run_s")), 600.0), "10 minutos de horda: %s" % _run.get("run_s"))
	_check((_ev.get("chests") as Array).size() == 4 and (_ev.get("bridges") as Array).size() == 4, "4 prêmios e 4 pontes")
	_time(70.0)
	_ev.set("_t", 1000.0)


## Chão alcançável do meio, contando as peças fixas e as soltas como o jogo conta (raio do jogador).
func _reach(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if seen.has(q) or SproutLayout.tile(q.x, q.y) != Gen.FLOOR:
				continue
			if Obstacles.blocks((Vector2(q) + Vector2(0.5, 0.5)) * 32.0, 12.0):
				continue
			seen[q] = true
			open.append(q)
	return seen


func _terrain() -> void:
	var seen := _reach(SproutLayout.tile_of(_open_spot()))
	var lost := 0
	for y in range(SproutLayout.HALL.position.y, SproutLayout.HALL.end.y):
		for x in range(SproutLayout.HALL.position.x, SproutLayout.HALL.end.x):
			var t := Vector2i(x, y)
			if SproutLayout.tile(x, y) != Gen.FLOOR or seen.has(t) or Obstacles.blocks((Vector2(t) + Vector2(0.5, 0.5)) * 32.0, 12.0):
				continue
			if SproutLayout.gap_at(t) >= 0:
				_seen[SproutLayout.gap_at(t)] = true # ilha: sem ponte, ninguém chega
			else:
				lost += 1
	_check(lost == 0, "chão fechado por peça sólida: %d tiles" % lost)
	_check(_seen.size() == 4, "as quatro ilhas pedem a ponte: %s" % [_seen.keys()])
	for l: Node2D in _ev.get("loose"):
		for d: Vector2 in [Vector2(24, 0), Vector2(-24, 0), Vector2(0, 18), Vector2(0, -24)]:
			_check(int(_ev.call("cell", l.position + d)) == 1, "peça solta fora do chão: %s" % l.position)
		_check(not Obstacles.relief.blocks(l.position, 20.0), "peça solta em cima de outra: %s" % l.position)
	for spot in SproutArt.PLACED:
		var solid: bool = spot.z < SproutArt.Piece.CUSHIONS
		if solid:
			_check(Obstacles.blocks(Vector2(spot.x, spot.y - 6), 4.0), "peça %d sem colisão em %s" % [spot.z, spot])


func _cast() -> void:
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	for s in 6:
		var r := RandomNumberGenerator.new()
		r.seed = 100 + s
		var cast: Object = load("res://scripts/run_cast.gd").call("roll", r, -1, "normal", 1.15, theme)
		var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
		for dex: int in [69, 70, 92, 93, 163]:
			_check(dexes.has(dex), "semente %d sem o destaque %d" % [s, dex])
		_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251 and d != 163 and d != 164), "Johto no elenco")


## Um cristal caído no piso, longe do ímã do jogador.
func _drop_gem(at: Vector2) -> Node2D:
	_horde.call("spawn", _walker(), at)
	var i := int(_horde.get("count")) - 1
	_horde.call("hurt", i, 1.0e9, "check")
	for g in get_nodes_in_group("pickup"):
		var n := g as Node2D
		if n.global_position.distance_to(at) < 40.0:
			n.global_position = at
			return n
	return null


func _walker(hovers := false) -> int:
	var ds: PackedInt32Array = _horde.get("species_dex")
	return maxi(0, ds.find(92 if hovers else 69))


## Chão livre no meio do salão, ao sul do pilar.
func _open_spot() -> Vector2:
	return Vector2(-10, 30)


func _beam() -> Vector2:
	for spot in SproutArt.PLACED:
		if spot.z == SproutArt.Piece.BEAM and absf(spot.x) < 500 and absf(spot.y) < 300:
			return Vector2(spot.x, spot.y)
	return Vector2.ZERO


## Piso já inclinado para `side`, sem esperar o aviso.
func _hold_tilt(side: int) -> void:
	_ev.call("_level")
	_ev.call("start", side)
	_ev.call("_drop")


func _time(t: float) -> void:
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, what: String) -> void:
	if not ok and _fail == "":
		_fail = "passo %d (%d): %s" % [_step, _wait, what]


func _finish() -> bool:
	if _fail != "":
		printerr("check_sprout_tower: FALHOU ", _fail)
		quit(1)
	else:
		print("check_sprout_tower: OK", " --fall" if _fall else "")
		quit(0)
	return true
