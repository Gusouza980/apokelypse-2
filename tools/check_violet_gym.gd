extends SceneTree

## Ginásio de Violet, do Falkner (plano docs/plans/2026-12-24-johto.md, J2).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_violet_gym.gd [-- --fall]
## Confere, no mapa: rotas (todo terraço alcançável só pelas passarelas, peça sólida fora de corrente e de passarela, todo ninho numa
## corrente que chega a um terraço); elenco do tema; o aviso não move ninguém; na rajada o jogador atravessa o vão nos dois rumos e a
## horda que anda cai, a que voa não; sem vento o vão derruba, fere e devolve ao piso; quem já voa não cai; cristal no céu volta ao
## jogador; a virada inverte as correntes e traz o bando.
## No final: o vento do mapa pára e o que era dele sai; a arena tem piso livre em volta dos vãos; a equipe na ordem, com vida e
## golpes certos; o voo derruba o Pokémon; a fúria sopra nos dois eixos; o Voo Alto sobe, sente menos dano e cai com o voo ou
## mergulha; a vitória grava. `--fall`: a derrota não grava.

const SITE := "violet_gym"
const Gen := preload("res://scripts/world_gen.gd")
const TEAM: Array[int] = [164, 22, 227, 18]
const DEAD := 4 ## HordeSystem.FLAG_DEAD
const AIR := 1 | 262144 ## FLAG_HOVERS e FLAG_AIRBORNE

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
var _gem: Node2D
var _n := 0
var _hp := 0.0
var _member := 0


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 6000:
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
				_time(479.5)
				_step = 20
				_wait = 0
				return false
			_routes()
			_cast()
			_next()
		2: # aviso: ninguém se mexe
			if _wait == 1:
				_at = _mouth(VioletLayout.H, 1.0)
				_player.global_position = _at
				_ev.call("start", VioletLayout.H)
				return false
			if int(_ev.get("phase")) == 1:
				_check(_player.global_position.distance_to(_at) < 1.0, "o aviso não move o jogador")
				_check(is_zero_approx(float(_ev.call("gust", VioletLayout.H))), "no aviso não venta")
				return false
			_check(_wait > 90, "aviso curto: %d quadros" % _wait)
			_next()
		3: # travessia para o leste: basta estar na corrente
			if _wait == 10:
				_n = int(_ride().get("falls"))
				_player.global_position = _at + Vector2(24, 0) # já sobre o vão
				return false
			if _wait == 14:
				_check(int(_ride().get("riding")) >= 0, "embarca na pena")
				_ev.set("_t", 0.0) # o vento acaba no meio: quem embarcou chega
			if int(_ride().get("riding")) >= 0 or _wait < 16:
				return false
			_check(_player.global_position.x > _at.x + 60.0, "atravessou o vão: %s de %s" % [_player.global_position, _at])
			_check(int(_ev.call("cell", _player.global_position)) == 1, "e pousou no piso")
			_check(int(_ride().get("falls")) == _n, "sem cair")
			_next()
		4: # corrente em pé e horda
			if _wait == 1:
				_calm()
				_horde.call("clear")
				_at = _mouth(VioletLayout.V, float((_ev.get("_sign") as Array)[1]))
				_player.global_position = Vector2(-40, 90)
				var d := Vector2(0, float((_ev.get("_sign") as Array)[1]))
				for k in 4:
					_horde.call("spawn", _species(false), _at - d * 30.0 + Vector2(k * 12 - 18, 0))
				_horde.call("spawn", _species(true), _at - d * 30.0)
				_n = int(_ev.get("foe_falls"))
				_ev.call("start", VioletLayout.V)
				_ev.set("_t", 0.0)
				return false
			if _wait < 100:
				return false
			_check(int(_ev.get("foe_falls")) >= _n + 3, "a horda que anda cai: %d" % (int(_ev.get("foe_falls")) - _n))
			var flags: PackedInt32Array = _horde.get("flags")
			var alive := 0
			for i in int(_horde.get("count")):
				alive += int((flags[i] & DEAD) == 0 and (flags[i] & AIR) != 0)
			_check(alive >= 1, "quem voa não cai")
			_next()
		5: # sem vento o vão derruba
			if _wait == 1:
				_calm()
				_horde.call("clear")
				_player.set("dev_god", false)
				_player.global_position = Vector2(-40, 90)
				return false
			if _wait == 20:
				_n = int(_ride().get("falls"))
				_hp = float(_player.get("hp"))
				_player.global_position = _mouth(VioletLayout.H, 1.0) + Vector2(60, 0)
			if _wait < 110:
				return false
			_check(int(_ride().get("falls")) == _n + 1, "caiu uma vez: %d" % (int(_ride().get("falls")) - _n))
			_check(_player.visible and int(_ev.call("cell", _player.global_position)) == 1, "volta para o piso")
			var lost := (_hp - float(_player.get("hp"))) / float(_player.get("max_hp"))
			_check(lost > 0.03 and lost < 0.15, "a queda tira pouca vida: %.3f" % lost)
			_player.set("dev_god", true)
			_player.set("hovers", true)
			_player.global_position = _mouth(VioletLayout.H, 1.0) + Vector2(60, 0)
			_next()
		6: # quem voa fica no ar
			if _wait < 30:
				return false
			_check(int(_ride().get("falls")) == _n + 1 and int(_ev.call("cell", _player.global_position)) == 2, "quem voa não cai")
			_player.set("hovers", false)
			_player.global_position = Vector2(-40, 90)
			_gem = _drop_gem(_mouth(VioletLayout.H, 1.0) + Vector2(70, 0))
			_check(_gem != null, "sem cristal para conferir")
			_next()
		7: # o cristal sai do céu
			if _gem != null and is_instance_valid(_gem) and int(_ev.call("cell", _gem.global_position)) == 2:
				_check(_wait < 300, "o cristal ficou no céu: %s" % _gem.global_position)
				return false
			_time(271.0)
			_next()
		8: # virada
			if not bool(_ev.get("turned")):
				_check(_wait < 60, "o vento não virou aos 270 s")
				return false
			_check((_ev.get("_sign") as Array) == [-1.0, 1.0], "as correntes inverteram: %s" % [_ev.get("_sign")])
			_horde.call("clear")
			_at = _mouth(VioletLayout.H, -1.0) # a mesma corrente, agora do outro lado
			_player.global_position = _at + Vector2(-24, 0)
			_ev.call("start", VioletLayout.H)
			_ev.set("_t", 0.0)
			_player.global_position = _at
			_next()
		9:
			if _wait == 20:
				_player.global_position = _at + Vector2(-24, 0)
				return false
			if _wait < 24 or int(_ride().get("riding")) >= 0:
				return false
			_check(_player.global_position.x < _at.x - 60.0, "depois da virada, leva para o oeste: %s de %s" % [_player.global_position, _at])
			_check(int(_ev.get("flock_n")) > 0, "o bando entra com a rajada")
			_time(479.5)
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
			_arena_routes()
			_next()
		21: # cada membro: vida, golpes e queda
			var body := _body()
			if body == null:
				_wait = 0
				return false
			var kit := Gyms.legend_of(SITE).team[_member]
			if _wait == 1:
				_check(kit.dex == TEAM[_member], "ordem da equipe")
				_check(_data_team() == TEAM, "equipe diferente da de regions.json: %s" % [_data_team()])
				var want := kit.hp * float(root.get_node("RunConfig").call("boss_hp_mul")) * Regions.threat_of(SITE)
				_check(absf(float(body.get("max_hp")) - want) < 2.0, "vida de %s: %s, esperado %s" % [kit.name, body.get("max_hp"), want])
				if _fall:
					_player.set("dev_god", false)
					_mech.call("start", 0, true, 0.1, 6.0)
				if _member == 0:
					_step = 30 if not _fall else 40
					_wait = 0
					return false
				body.set("hp", float(body.get("max_hp")) * 0.45)
			_player.global_position = _center() + Vector2.from_angle(PI * 0.25 + 0.5 * sin(_wait * 0.012)) * 260.0
			var fired: PackedInt32Array = (_battle.get("brain") as Node).get("fired")
			if _wait < 5000 and fired.slice(0, kit.kit.size()).has(0):
				return false
			print("%s: todos os golpes em %.0f s %s" % [kit.name, _wait / 60.0, fired])
			for k in kit.kit.size():
				_check(fired[k] > 0, "%s não usou %s" % [kit.name, kit.kit[k].id])
			if _member == 3:
				_step = 33
				_wait = 0
				return false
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
			if is_instance_valid(_mech):
				_check(int(_mech.get("phase")) == 0 and int(_mech.get("high")) == 0, "vento e Voo Alto parados na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 2400, "pagamento: %s" % [(_run.get("_payout") as Dictionary).get("site", {})])
			return _finish()
		30: # o voo derruba o Pokémon
			var foe := _center() + Vector2(330, 0)
			if _wait == 1:
				(_battle.get("brain") as Node).set("_rest", 1.0e9)
				_mech.set("_sign", [1.0, -1.0] as Array[float])
				_mech.call("start", 0, false, 0.3, 3.0)
				_mech.set("_boss_cd", 0.0)
			if int(_mech.get("knocks")) == 0:
				_body().global_position = foe
				if _wait < 50:
					_player.global_position = _center() + Vector2(212, 0) if _wait > 45 else _center() + Vector2(190, 0)
				_check(_wait < 160, "o voo não derrubou o Pokémon")
				return false
			_check(float(_body().get("taken_k")) > 1.0, "ele fica Exposto")
			_next()
		31: # a mesma corrente não o derruba de novo; e o vão sem vento derruba o jogador
			if int(_mech.get("phase")) != 0:
				return false
			_check(int(_mech.get("knocks")) == 1, "uma queda por vez: %d" % _mech.get("knocks"))
			_check(int(_mech.call("cell", _player.global_position)) == 1, "o jogador pousou: %s" % (_player.global_position - _center()))
			_mech.set("_t", 1.0e9)
			_n = int((_mech.get("ride") as Node).get("falls"))
			_player.global_position = _center() + Vector2(300, 0)
			_next()
		32: # fúria: as duas juntas
			if _wait < 90:
				return false
			_check(int((_mech.get("ride") as Node).get("falls")) == _n + 1, "o vão da arena derruba")
			_check(int(_mech.call("cell", _player.global_position)) == 1, "e devolve ao piso")
			_mech.call("set_rage", true)
			if int(_mech.get("phase")) == 0:
				_mech.set("_t", 0.0)
				_player.global_position = _center() + Vector2(160, 224)
				return false
			if int(_mech.get("phase")) == 1:
				return false
			if float(_mech.get("level")) < 0.9:
				return false
			_check(absf(float(_mech.call("gust", 0))) > 0.8 and absf(float(_mech.call("gust", 1))) > 0.8, "na fúria sopram as duas")
			_mech.call("set_rage", false)
			_mech.call("_rest")
			(_battle.get("brain") as Node).set("_rest", 0.5)
			_body().set("hp", float(_body().get("max_hp")) * 0.45)
			_step = 21 # agora os golpes do Noctowl
			_wait = 1
		33: # Voo Alto derrubado pelo voo
			var brain := _battle.get("brain") as Node
			if _wait == 1:
				brain.call("halt")
				brain.set("_rest", 1.0e9)
				_mech.call("_rest")
				_mech.call("_high_off")
				_mech.set("_boss_cd", 0.0)
				_player.global_position = _center() + Vector2(180, 0)
				_n = int(_mech.get("knocks"))
				_high()
			if int(_mech.get("knocks")) == _n:
				if int(_mech.get("high")) == 2:
					_check(float(_body().get("taken_k")) < 0.6, "no alto ele quase não sente: %s" % _body().get("taken_k"))
					_check(float(brain.get("art_lift")) > 40.0, "e está no alto")
				if float(_mech.get("level")) < 0.9 and not int((_mech.get("ride") as Node).get("riding")) >= 0:
					_player.global_position = _center() + Vector2(190, 0)
				elif int((_mech.get("ride") as Node).get("riding")) < 0:
					_player.global_position = _center() + Vector2(214, 0)
				_check(_wait < 400, "o voo não o alcançou no alto")
				return false
			_check(int(_mech.get("high")) == 0 and is_zero_approx(float(brain.get("art_lift"))), "derrubado, ele desce")
			_check(float(_body().get("taken_k")) > 1.0, "e fica Exposto")
			_next()
		34: # Voo Alto até o mergulho
			var brain := _battle.get("brain") as Node
			if _wait == 1:
				brain.call("halt")
				brain.set("_rest", 1.0e9)
				_mech.call("_rest")
				_player.global_position = _center() + Vector2(150, 150)
				_high()
				return false
			if int(_mech.get("high")) != 0:
				_player.global_position = _center() + Vector2(150, 150)
				_check(_wait < 500, "o Voo Alto não acaba")
				return false
			_check(_body().visible and _body().global_position.distance_to(_center() + Vector2(150, 150)) < 90.0, "mergulhou no jogador e está à vista")
			_drop_member()
		40: # derrota no meio da rajada, sobre o vão
			if _wait == 20:
				_player.global_position = _center() + Vector2(300, 0)
			if _wait == 24:
				_player.call("hurt", 1.0e9, "check")
			if _wait < 160:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			_check(paused or int(_mech.get("phase")) == 0, "a derrota congela a luta") # o cartão de fim pausa a cena
			_swept("na derrota")
			return _finish()
	return false


func _data_team() -> Array[int]:
	var out: Array[int] = []
	for r: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/regions.json")) as Dictionary)["regions"]:
		for st: Dictionary in r["sites"]:
			if str(st["id"]) == SITE:
				for d: float in st["gym"]["team"]:
					out.append(int(d))
	return out


## O Pidgeot usa o Voo Alto agora.
func _high() -> void:
	var kit := Gyms.legend_of(SITE).team[3].kit
	for k in kit.size():
		if kit[k].id == "high-flight":
			(_battle.get("brain") as Node).call("_kit_start", k)
	_check(int(_mech.get("high")) == 1, "o Voo Alto começa")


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


## O que era do mapa saiu, e o vento dele parou.
func _swept(when: String) -> void:
	for kind in ["VioletFlags"]:
		for n in _scene.find_children(kind + "*", "", true, false):
			_check(n.is_queued_for_deletion(), "%s: sobrou %s" % [when, n.name])
	_check(_ev.get("ride") == null and _ev.get("flags") == null, "%s: sobrou a corrente do mapa" % when)
	_check(int(_ev.get("phase")) == 0 and is_zero_approx(float(_ev.call("gust", 0))) and is_zero_approx(float(_ev.call("gust", 1))), "%s: o mapa continua ventando" % when)
	_check((_ev.get("chests") as Array).is_empty(), "%s: baús do mapa" % when)


# ---------------------------------------------------------------- mapa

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
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "8 minutos de horda: %s" % _run.get("run_s"))
	_check((_ev.get("chests") as Array).size() == 4, "um baú por ninho")
	_time(70.0)
	_ev.set("_t", 1000.0)


func _ride() -> Node:
	return _ev.get("ride")


func _calm() -> void:
	_ev.call("_rest")
	_ev.set("_t", 1000.0)


## Último ponto de piso da primeira corrente do eixo `axis` antes do vão, no rumo `sgn`, no meio da largura dela.
func _mouth(axis: int, sgn: float) -> Vector2:
	var r: Rect2 = (_ev.get("rects") as Array[Rect2])[VioletLayout.AXIS.find(axis)]
	var d := Vector2(sgn, 0) if axis == VioletLayout.H else Vector2(0, sgn)
	var p := r.get_center() - d * ((r.size.x if axis == VioletLayout.H else r.size.y) * 0.5 - 6.0)
	while int(_ev.call("cell", p + d * 2.0)) == 1 and r.has_point(p + d * 2.0):
		p += d * 2.0
	return p


## Tiles alcançáveis a partir de `from` a pé, sem vento, contando as peças sólidas como o jogo conta (raio do jogador).
func _reach(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if seen.has(q) or VioletLayout.tile(q.x, q.y) != Gen.FLOOR:
				continue
			if Obstacles.blocks((Vector2(q) + Vector2(0.5, 0.5)) * 32.0, 12.0):
				continue
			seen[q] = true
			open.append(q)
	return seen


func _routes() -> void:
	var seen := _reach(VioletLayout.tile_of(Vector2(0, 60)))
	var lost := 0
	var hall := VioletLayout.HALL
	for y in range(hall.position.y, hall.end.y):
		for x in range(hall.position.x, hall.end.x):
			var t := Vector2i(x, y)
			if VioletLayout.tile(x, y) != Gen.FLOOR or VioletLayout.island_at(t) >= 0 or seen.has(t):
				continue
			if not Obstacles.blocks((Vector2(t) + Vector2(0.5, 0.5)) * 32.0, 12.0):
				print("fechado: ", t)
				lost += 1
	_check(lost == 0, "piso fechado por peça ou vão: %d tiles" % lost)
	for t in VioletLayout.TERRACES:
		_check(seen.has(t.position + t.size / 2) or seen.has(t.position + t.size / 2 + Vector2i(2, 2)), "terraço sem rota a pé: %s" % t)
	for isle in VioletLayout.ISLANDS:
		var fed := false
		for l in VioletLayout.LANES:
			if not l.intersects(isle):
				continue
			# A corrente que passa pelo ninho tem piso firme nas duas pontas: dá para ir e para sair, antes e depois da virada.
			var ends := 0
			for y in range(l.position.y, l.end.y):
				for x in range(l.position.x, l.end.x):
					ends += int(seen.has(Vector2i(x, y)))
			fed = fed or ends > 0
		_check(fed, "ninho fora das correntes: %s" % isle)
	for l in VioletLayout.LANES.size():
		var r := VioletLayout.px(VioletLayout.LANES[l])
		var h := VioletLayout.AXIS[l] == VioletLayout.H
		for s: float in [-1.0, 1.0]:
			var end := r.get_center() + (Vector2(s * (r.size.x * 0.5 - 20.0), 0) if h else Vector2(0, s * (r.size.y * 0.5 - 20.0)))
			_check(int(_ev.call("cell", end)) == 1, "a ponta da corrente %d não é piso: %s" % [l, end])
	for spot in VioletArt.PLACED:
		var foot := Vector2(spot.x, spot.y)
		var home := false
		for t in VioletLayout.TERRACES:
			home = home or VioletLayout.px(t).has_point(foot + Vector2(0, -4))
		for t in VioletLayout.WALKS:
			home = home or VioletLayout.px(t).has_point(foot + Vector2(0, -4))
		_check(home, "peça fora do piso: %s" % spot)
		if spot.z < VioletArt.LOW:
			_check(Obstacles.blocks(foot + Vector2(0, VioletArt.BASE_Y), 4.0), "peça %d sem colisão em %s" % [spot.z, spot])
	for b in VioletArt.BASES:
		for spot in VioletArt.PLACED:
			if spot.z != int(b.x):
				continue
			var c := Vector2(spot.x + b.y, spot.y + VioletArt.BASE_Y)
			for r: Rect2 in _ev.get("rects"):
				_check(not r.grow(b.z - 4.0).has_point(c), "peça sólida na corrente: %s" % spot)
			for w in VioletLayout.WALKS:
				_check(not VioletLayout.px(w).grow(b.z - 4.0).has_point(c), "peça sólida na passarela: %s" % spot)


## Em volta dos vãos da arena o piso é um só: dá para ir de qualquer lugar a qualquer lugar sem vento.
func _arena_routes() -> void:
	var c := _center()
	var from := Vector2i(5, 7)
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if not seen.has(q) and int(_mech.call("cell", c + Vector2(q) * 32.0)) == 1 and not ArenaGrid.blocks(c + Vector2(q) * 32.0, 12.0):
				seen[q] = true
				open.append(q)
	var all := 0
	for y in range(-20, 21):
		for x in range(-20, 21):
			var p := c + Vector2(x, y) * 32.0
			all += int(int(_mech.call("cell", p)) == 1 and not ArenaGrid.blocks(p, 12.0))
	_check(seen.size() == all and all > 900, "piso da arena partido: %d de %d" % [seen.size(), all])


func _cast() -> void:
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	for s in 6:
		var r := RandomNumberGenerator.new()
		r.seed = 100 + s
		var cast: Object = load("res://scripts/run_cast.gd").call("roll", r, -1, "normal", 1.18, theme)
		var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
		_check(dexes.any(func(d: int) -> bool: return d in [16, 21, 163, 17]), "semente %d sem ave para o bando" % s)
		_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251), "Johto no elenco")


## Um cristal caído no piso, longe do ímã do jogador.
func _drop_gem(at: Vector2) -> Node2D:
	_horde.call("spawn", _species(false), at)
	var i := int(_horde.get("count")) - 1
	_horde.call("hurt", i, 1.0e9, "check")
	for g in get_nodes_in_group("pickup"):
		var n := g as Node2D
		if n.global_position.distance_to(at) < 40.0:
			n.global_position = at
			return n
	return null


## Uma espécie do elenco que anda (ou que voa).
func _species(flying: bool) -> int:
	var before := int(_horde.get("count"))
	for sid in (_horde.get("species_dex") as PackedInt32Array).size():
		_horde.call("spawn", sid, Vector2(4000, 4000))
		if int(_horde.get("count")) <= before:
			continue
		var f := (_horde.get("flags") as PackedInt32Array)[before]
		_horde.call("hurt", before, 1.0e9, "check")
		if ((f & AIR) != 0) == flying:
			_horde.call("clear") if before == 0 else null
			return sid
		_horde.call("clear") if before == 0 else null
	return 0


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
		printerr("check_violet_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_violet_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
