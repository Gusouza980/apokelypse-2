extends SceneTree

## Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_whirl_islands.gd [-- --fall]
## Trava: as três penas das aves de Kanto e Cianwood. Mapa: seco e com cada metade dos raios alagada, o chão é um só e chega às sete
## grutas; a colisão é a da planta; cada redemoinho leva à gruta do símbolo, sem dano, e quem anda para longe vence o puxão; parado,
## não leva; troca com aviso; as penas se apanham viajando; a tempestade alaga por turnos, com aviso, e a corrente larga em chão
## livre. Final: o disco é um lugar só; cada golpe fere onde o desenho está e não a quem anda até a saída; o Aeroblasto volta nele, o
## redemoinho pega o Mergulho, as três penas funcionam; todos os golpes saem; a vitória grava e limpa. `--fall`: a derrota não grava.

const SITE := "whirl_islands"
const KEYS: Array[String] = ["feather_storm", "feather_frost", "feather_flame"]
const START := Vector2(0, 60)
enum { RUN, FADE, STILL } ## partes do WhirlTide
const ROOM := 5.0 ## folga do pé do jogador contada pela mecânica (PLAYER_R * 0,4)

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## WhirlTide; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant
var _battle: Node
var _mech: Variant
var _step := 0
var _wait := 0
var _fail := ""
var _fall := false
var _n := 0
var _k := 0
var _x := 0.0
var _hits := 0
var _safe := Vector2.INF
var _tight := 0


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _wait > 14000:
		_check(false, "preso neste passo")
	if _fail != "":
		return _finish()
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if paused and _wait % 10 == 0 and _run != null and is_instance_valid(_run):
		for ui in root.find_children("*", "", true, false):
			if ui.has_method("bind_held") and ui.has_method("cancel") and bool(ui.call("is_open")):
				ui.call("cancel")
	return _final() if _step >= 30 else _map()


## Sem as três penas ninguém sabe como chegar; com elas, só falta vencer Cianwood.
func _lock() -> void:
	_check(not Regions.site(SITE).wip, "o local está pronto")
	var j: String = Regions.site(SITE).region
	var save := {"regions": {"kanto": {"sites": {Regions.regions[0].final_site: {"wins": 1, "best": 1, "at": 1}}, "badges": {}}, j: {"sites": {}, "badges": {}}}, "key_items": {}}
	for k in 3:
		_check(not Regions.is_open(save, SITE), "abre com %d penas" % k)
		_check(Regions.knowledge(save, SITE) != Regions.REVEALED, "aparece no mapa com %d penas" % k)
		save.key_items[KEYS[k]] = {"at": 1}
	_check(Regions.knowledge(save, SITE) == Regions.REVEALED, "com as três penas o local aparece")
	_check(Regions.lock_reason(save, SITE).contains(Regions.site("cianwood_gym").name), "e falta Cianwood: %s" % Regions.lock_reason(save, SITE))
	save.regions[j].sites["cianwood_gym"] = {"wins": 1, "best": 1, "at": 1}
	_check(Regions.is_open(save, SITE), "com Cianwood, abre: %s" % Regions.lock_reason(save, SITE))
	for k in 3:
		_check(KeyItems.of(KEYS[k]) != null, "a pena %s existe" % KEYS[k])


func _map() -> bool:
	match _step:
		0:
			_lock()
			_open_scene()
			_next()
		1:
			if _wait < 8:
				return false
			_boot()
			if _fall:
				_to_final()
				return false
			_routes()
			_next()
		2: # a colisão do jogo é a da planta
			var spots := WhirlArt.all()
			if _k >= spots.size():
				_k = 0
				_put(START)
				_next()
				return false
			var spot: Vector3i = spots[_k]
			_k += 1
			if spot.z >= WhirlArt.LOW:
				return false
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_wait = 0
		3: # os sete redemoinhos: cada um leva à gruta do símbolo, sem ferir
			if _wait == 1:
				_calm()
				_player.set("dev_god", false)
				_player.set("max_hp", 100.0)
				_player.set("hp", 60.0)
				_n = int(_ev.rides)
				_put(WhirlLayout.WHIRLS[_k] + Vector2(20, 6))
				_horde.call("clear")
			if int(_ev.rides) == _n or int(_ev.riding) >= 0:
				_check(_wait < 200, "o redemoinho %d não leva" % _k)
				return false
			var goal: int = _ev.to[_k]
			var at := _player.global_position
			_check(_wait < 60, "a viagem dura menos de 1 s: %d" % _wait)
			_check(WhirlLayout.room(at) == goal and WhirlLayout.inside(at) and not Obstacles.blocks(at, 12.0), "o redemoinho %d larga em %s, e o símbolo é %d" % [_k, at, goal])
			_check(is_equal_approx(float(_player.get("hp")), 60.0), "viajar não fere: %s" % _player.get("hp"))
			for w in WhirlLayout.WHIRLS:
				_check(at.distance_to(w) > float(_ev._w["pull_r"]), "sai fora do puxão")
			_k += 1
			_wait = 0
			if _k == 7:
				_k = 0
				_horde.call("clear")
				for i in 6: # quem espera na saída é afastado pela onda da chegada
					_horde.call("spawn", i, WhirlLayout.exit_of(int(_ev.to[0])) + Vector2(30 + i * 8, 0))
				_ev.call("_arrive", 0, int(_ev.to[0]))
				_check(int(_horde.count) == 6 and range(6).all(func(i: int) -> bool: return _horde.stun[i] > 0.0), "a onda da chegada segura a horda")
				_horde.call("clear")
				_next()
		4: # quem anda para longe vence o puxão, em qualquer lado; parado, o redemoinho não leva
			if _wait == 1:
				_calm()
				_player.set("dev_god", true)
				_put(WhirlLayout.WHIRLS[1] + Vector2(0, 50))
				_n = int(_ev.rides)
				_key(KEY_S, true)
			if _player.global_position.distance_to(WhirlLayout.WHIRLS[1]) < 140.0:
				_check(_wait < 120 and int(_ev.rides) == _n, "o puxão vence quem anda")
				return false
			_key(KEY_S, false)
			print("sai do puxão em %.1f s" % (_wait / 60.0))
			_ev.part = STILL
			_ev.left = 1.0
			_next()
		5:
			if int(_ev.part) == STILL and _wait < 40:
				_player.global_position = WhirlLayout.WHIRLS[1]
				_check(int(_ev.rides) == _n, "parado, não leva")
				return false
			_put(START)
			_ev.part = RUN
			_ev.left = 0.1
			_n = int(_ev.swaps)
			_x = 0.0
			_k = _ev.to[2]
			_next()
		6: # a troca avisa antes
			if int(_ev.swaps) == _n:
				_x += 1.0 if int(_ev.part) != RUN else 0.0
				_check(_wait < 600, "a troca não vem")
				return false
			_check(_x > 280.0, "5 s de aviso antes da troca: %d quadros" % _x)
			_check(int(_ev.to[2]) != _k, "o destino muda")
			_k = 0
			_next()
		7: # as três penas, uma por vez, viajando
			if _wait == 1:
				_calm()
				_ev.set("_feather_t", 0.05)
			if int(_ev.feather) < 0 and int(_ev.feathers.size()) == _k:
				_check(_wait < 60, "a pena não aparece")
				return false
			if int(_ev.feather) >= 0:
				_check(int(_ev.to[6]) == int(_ev.feather_at), "a Boca leva até a pena")
				if int(_ev.riding) < 0:
					_put(WhirlLayout.WHIRLS[_ev.feather_at])
				_check(_wait < 300, "a pena não se apanha")
				return false
			_check(_boon() > 0.05, "a pena dá vantagem")
			_k += 1
			_wait = 0
			if _k == 3:
				_check(Array(_ev.feathers) == [0, 1, 2], "as três ficam para a luta: %s" % [_ev.feathers])
				_k = 0
				_next()
		8: # a virada: tempestade, aviso, metade dos raios
			if _wait == 1:
				_put(WhirlLayout.middle(0) * 0.5) # no meio de um raio par: o primeiro a alagar
				_time(300.0)
				_x = 0.0
				_k = 0
				_player.set("dev_god", false)
				_player.set("max_hp", 100.0)
				_player.set("hp", 5.0)
			if int(_ev.floods) == 0:
				_x += 1.0 if float(_ev.flood_warn) > 0.0 else 0.0
				if _wait > 1:
					_player.global_position = WhirlLayout.middle(0) * 0.5
				_check(_wait < 1200, "a galeria não alaga")
				return false
			if _k == 0:
				_check(_x >= 300.0, "aviso de alagar: %d quadros" % _x)
				_check(Array(_ev.to).slice(0, 6) == [1, 2, 3, 4, 5, 0], "os redemoinhos fazem a volta: %s" % [_ev.to])
				_k = 1
				_wait = 2
			if int(_ev.washes) == 0 or bool(_ev.pushed):
				_check(_wait < 400, "a corrente não o larga")
				return false
			var at := _player.global_position
			_check(is_equal_approx(float(_player.get("hp")), 5.0), "a corrente não fere: %s" % _player.get("hp"))
			_check(not WhirlLayout.is_flooded(at) and WhirlLayout.room(at) == 0 and not Obstacles.blocks(at, 12.0), "larga na gruta de fora: %s" % at)
			print("a corrente o leva em %.1f s" % (_wait / 60.0))
			_player.set("dev_god", true)
			_n = int(_ev.dry_mask)
			_ev.flood_left = 6.0
			_next()
		9: # e a água muda de lado
			if int(_ev.floods) < 2:
				_check(_wait < 600, "a água não muda")
				return false
			_check(int(_ev.dry_mask) & _n == 0 and int(_ev.dry_mask) != 0, "a outra metade alaga: %s" % _ev.dry_mask)
			_put(WhirlLayout.WHIRLS[4])
			_time(599.5)
			_k = 0
			_jump(30)
	return false


# ---------------------------------------------------------------- final

func _final() -> bool:
	match _step:
		30: # entrada: cartão comum, ou a cena própria quando existir; aqui só o contrato
			_battle = _run.get_node_or_null("Gym")
			if _battle == null or str(_battle.get("phase")) != "intro":
				_check(_wait < 600, "o final não começa")
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			_check(int(_mech.what) == 0 and not bool(_mech.playing()), "nada fere durante a entrada")
			if _wait > 70:
				(_battle.call("intro") as Node).call("skip")
				_next()
		31:
			if _body() == null:
				_check(_wait < 400, "o Lugia não entra")
				return false
			var mon := Gyms.legend_of(SITE).team[0]
			_check(mon.dex == 249 and mon.hp == 175000.0 and mon.kit.size() == 7, "vida e golpes: %s, %d" % [mon.hp, mon.kit.size()])
			var whole := mon.hp * Regions.threat_of(SITE) * float(_battle.call("_cfg_num", "boss_hp_mul", 1.0))
			_check(absf(float(_body().get("max_hp")) / whole - (1.0 if _fall else 0.85)) < 0.01, "vida com a dificuldade, a ameaça e as penas: %s de %s" % [_body().get("max_hp"), whole])
			print("vida do Lugia no Normal: %d" % int(whole))
			_check(float((_battle.get("arena") as Node).get("radius")) > 700.0, "arena maior que a de ginásio")
			_swept("no final")
			for g: String in ["chest", "altar", "trap"]:
				_check(get_nodes_in_group(g).filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem %s" % g)
			_arena_routes()
			_quiet()
			if _fall:
				_player.set("dev_god", false)
				_jump(50)
				return false
			_k = 0
			_next()
		32: # viajar na arena: mesmo símbolo, sem dano
			if _wait == 1:
				_ready_mech()
				_player.set("dev_god", true)
				_n = int(_mech.rides)
				_player.global_position = _mech.at(_k)
			if int(_mech.rides) == _n or int(_mech.riding) >= 0:
				_check(_wait < 120, "o redemoinho %d da arena não leva" % _k)
				return false
			var j: int = _mech.pair(_k)
			_check(j != _k and int(_mech.pair(j)) == _k and int(_mech.symbol(j)) == int(_mech.symbol(_k)), "o par é de ida e volta, com o mesmo símbolo")
			_check(_player.global_position.distance_to(_mech.exit_of(j)) < 40.0 and not ArenaGrid.blocks(_player.global_position, 12.0), "sai no par: %s" % (_player.global_position - _center()))
			_k += 1
			_wait = 0
			if _k == 4:
				_k = 0
				_n = 0
				_next()
		33:
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _n < kit.size():
				return _probe(kit[_n])
			_n = 0
			_k = 0
			_player.set("dev_god", true)
			_next()
		34: # o Aeroblasto entra no redemoinho e volta nele
			if _wait == 1:
				_ready_mech()
				_mech.returns = 0
				_mech.catches = 0
				_body().global_position = _center() + Vector2(0, -20)
				_player.global_position = _center() + Vector2(270, 166)
				_cast("aeroblast")
			if int(_mech.returns) == 0:
				if _wait == 60:
					_check(int(_mech.gulp) == 2 and _mech.from.size() == 2 and bool(_mech.back_hits), "o aviso mostra a volta: %s" % [[_mech.gulp, _mech.from]])
				_check(_wait < 300, "o Aeroblasto não volta")
				return false
			_check(bool(_brain().call("exposed")) and float(_body().get("taken_k")) > 1.1, "e o deixa Exposto")
			_check(not bool(_mech.open(2)) and not bool(_mech.open(int(_mech.pair(2)))), "o par engasga")
			_next()
		35: # o redemoinho pega o Mergulho
			if _wait == 1:
				_ready_mech()
				_mech.returns = 0
				_mech.catches = 0
				_body().global_position = _center() + Vector2(0, -20)
				_cast("abyss-dive")
			if int(_mech.catches) == 0:
				_player.global_position = _center() + Vector2(300, 196)
				if bool(_mech.under):
					_check(not _body().visible and is_zero_approx(float(_body().get("taken_k"))), "mergulhado, só o vulto")
				_check(_wait < 500, "o redemoinho não o pega: %s" % (_mech.shade - _center()))
				return false
			_check(_body().visible and bool(_brain().call("exposed")), "sai tonto no par")
			_check(_body().global_position.distance_to(_mech.at(_mech.pair(2))) < 260.0, "no outro redemoinho")
			_k = 0
			_next()
		36: # as três penas na luta
			if _wait == 1:
				_ready_mech()
				_mech.set("feather_t", PackedFloat32Array([0.0 if _k == 0 else 99.0, 0.0 if _k == 1 else 99.0, 0.0 if _k == 2 else 99.0]))
				_player.global_position = _center()
				_n = int(_mech.used)
				_x = float(_body().get("hp"))
				_brain().call("halt")
			if _wait == 5:
				_check(int(_mech.feather) == _k, "a pena %d cai na água: %s" % [_k, _mech.feather])
			if _wait >= 6 and int(_mech.used) == _n:
				if int(_mech.riding) < 0:
					_player.global_position = _mech.at(_mech.feather_at)
				_check(_wait < 200, "a pena %d não se solta" % _k)
				return false
			if int(_mech.used) == _n:
				return false
			if _k == 2 and float(_body().get("hp")) > _x - float(_body().get("max_hp")) * 0.035:
				_check(_wait < 400, "a chama queima: %s" % (_x - float(_body().get("hp"))))
				return false
			match _k:
				0:
					_check(bool(_brain().call("exposed")), "o choque o deixa Exposto")
				1:
					_check(float(_body().get("hold_t")) > 1.5, "o gelo o prende")
			_k += 1
			_wait = 0
			if _k == 3:
				_next()
		37: # a troca de pares da arena
			if _wait == 1:
				_ready_mech()
				_mech.left = 0.1
				_n = int(_mech.swaps)
				_k = _mech.pair(0)
				_x = 0.0
			if int(_mech.swaps) == _n:
				_x += 1.0 if int(_mech.part) != 0 else 0.0
				_check(_wait < 600, "os pares não trocam")
				return false
			_check(_x > 180.0 and int(_mech.pair(0)) != _k, "troca com aviso: %d quadros" % _x)
			_next()
		38: # sozinho, usa tudo
			if _wait == 1:
				_ready_mech()
				_player.set("max_hp", 1.0e6)
				_player.set("hp", 1.0e6)
				_body().set("hp", float(_body().get("max_hp")) * 0.22)
				_brain().set("_rest", 1.0)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 120.0
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _wait < 12 or (_wait < 13000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("todos os golpes em %.0f s %s" % [_wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_check(bool(_mech.fury), "a fúria começa")
			_ready_mech()
			_cast("waterspouts") # cai com um golpe no ar
			_body().set("taken_k", 1.0)
			_body().set("hp", 1.0)
			_body().call("hurt", 1.0e9, "check")
			_next()
		39:
			if not bool(_run.get("won")):
				_check(_wait < 600, "a queda dele vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.what) == 0, "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_close_scene()
			_next()
		40: # outra partida: tudo de volta ao começo
			if _wait < 4:
				return false
			_open_scene()
			_next()
		41:
			if _wait < 8:
				return false
			_boot()
			_check(_ev.feathers.is_empty() and WhirlLayout.flooded == 0 and not bool(_ev.storm), "partida nova, ilhas novas")
			_close_scene()
			return _finish()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_cast("silver-feathers")
			if _wait == 20:
				_player.call("hurt", 1.0e9, "check")
			if _wait < 160:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			_swept("na derrota")
			_close_scene()
			return _finish()
	return false


## Um golpe duas vezes: na primeira o jogador fica no desenho; na segunda anda, na velocidade dele, até a saída mais perto.
func _probe(mv: Gyms.Move) -> bool:
	var spot := _center() + Vector2(90, 40)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	if _wait == 1:
		_ready_mech()
		_player.set("dev_god", false)
		_body().global_position = _center() + Vector2(-210, -120)
		_player.global_position = spot
		_hits = int(_mech.hits)
		_tight = 0
		_safe = Vector2.INF
		_cast(mv.id)
		_check(int(_mech.what) != 0, "%s não saiu" % mv.id)
		_check(float(_mech.tele) >= 0.65, "%s: aviso curto" % mv.id)
	if int(_mech.what) != 0:
		if float(_mech.t) < float(_mech.tele) - 0.05:
			_check(int(_mech.hits) == _hits, "%s fere no aviso" % mv.id)
		if _k == 0:
			_player.global_position = _danger(mv.id, spot)
		else:
			_walk()
			if int(_mech.hits) > _hits and _tight == 0:
				_tight = 1
				print("  acertou: %s t %.2f/%.2f, saída %s, jogador %s, andar %s" % [mv.id, _mech.t, _mech.tele, _safe - _center(), _player.global_position - _center(), _player.call("speed_now")])
		return false
	var got := int(_mech.hits) - _hits
	if _k == 0:
		_check(got > 0, "%s não fere quem fica" % mv.id)
	else:
		_check(got == 0, "%s fere quem anda até a saída (%d vezes, em %d quadros)" % [mv.id, got, _wait])
		print("%s: fere quem fica, erra quem sai" % mv.id) if got == 0 else null
	_k = 1 - _k
	_n += 1 if _k == 0 else 0
	_wait = 0
	return false


func _danger(id: String, spot: Vector2) -> Vector2:
	if id == "waterspouts" and not _mech.spout_a.is_empty():
		return _mech.spout_at(0, _mech.t)
	return spot


## Um passo de verdade (velocidade do jogador) para o ponto livre mais perto.
func _walk() -> void:
	var p := _player.global_position
	if _safe == Vector2.INF or _clearance(p) < 14.0 or _clearance(_safe) < 14.0:
		_safe = _exit(p)
	if _safe == Vector2.INF:
		return
	var to := p.move_toward(_safe, float(_player.call("speed_now")) / 60.0)
	_player.global_position = to if not ArenaGrid.blocks(to, 12.0) else ArenaGrid.nearest_free(to, 12.0)


func _exit(from: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_c := -INF
	for r in range(0, 460, 12):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) > 740.0 or ArenaGrid.blocks(p, 14.0) or _near_whirl(p):
				continue
			var c := _clearance(p)
			if c > 20.0:
				return p
			if c > best_c:
				best_c = c
				best = p
	return best


func _near_whirl(p: Vector2) -> bool:
	for k in 4:
		if p.distance_to(_mech.at(k)) < 132.0:
			return true
	return false


## Folga até o que o golpe desenha e ainda vai ferir.
func _clearance(p: Vector2) -> float:
	var best := INF
	var t: float = _mech.t
	match int(_mech.what):
		1:
			for i: int in _mech.from.size():
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.from[i], _mech.goal[i]).distance_to(p) - _mech.width * 0.5 - ROOM)
		2: # um leque de cada vez: o próximo tem o vão em outro lugar
			var wave := INF
			var off: Vector2 = p - _mech.blade_o
			for i: int in _mech.blade_a.size():
				if (t - _mech.blade_t[i]) * _mech.speed > off.length() or _mech.blade_t[i] > wave + 0.1:
					continue
				wave = _mech.blade_t[i]
				var d := Vector2.from_angle(_mech.blade_a[i])
				if off.dot(d) > 0.0:
					best = minf(best, absf(off.dot(Vector2(-d.y, d.x))) - _mech.width * 0.5 - ROOM)
			if best > 14.0 and best < INF:
				best += 7.0 # o vão é estreito de propósito: 14 px de folga já serve
		3:
			best = p.distance_to(_mech.shade) - _mech.width - ROOM if t < _mech.land_t + 0.05 else INF
		4:
			for i: int in _mech.wall_a.size():
				var d := Vector2.from_angle(_mech.wall_a[i])
				var off: Vector2 = p - _center()
				if off.dot(d) < _mech.wall_front(i) - 26.0:
					continue
				best = _mech.width * 0.5 - absf(off.dot(Vector2(-d.y, d.x)) - _mech.wall_g[i]) - ROOM
				break
		5:
			for i: int in _mech.ring_t.size():
				var off: Vector2 = p - _mech.song_o
				if t > _mech.ring_t[i] and _mech.ring_r(i) > off.length() + 22.0:
					continue
				best = (_mech.width - _mech.ring_gap(i, off.angle())) * off.length()
				break
		6:
			for i: int in _mech.spout_a.size():
				for q in 5:
					best = minf(best, p.distance_to(_mech.spout_at(i, maxf(t, _mech.tele) + 0.15 * q)) - _mech.width * 0.5 - ROOM)
		7:
			best = -INF
			for e: Vector2 in _mech.eye:
				best = maxf(best, _mech.width - p.distance_to(e) - ROOM)
	return best


func _ready_mech() -> void:
	_mech.clear_attack()
	_mech.set("_hit_cd", 0.0)
	_mech.set("_cool", 0.0)
	_mech.dizzy = 0.0
	_mech.part = 0
	_mech.left = 90.0
	_mech.feather = -1
	_mech.feather_at = -1
	_mech.set("choke", PackedFloat32Array([0.0, 0.0, 0.0, 0.0]))
	_mech.set("feather_t", PackedFloat32Array([999.0, 999.0, 999.0]))
	_quiet()


func _quiet() -> void:
	_brain().call("halt")
	_brain().set("_rest", 1.0e9)


func _cast(id: String) -> void:
	for mv in Gyms.legend_of(SITE).team[0].kit:
		if mv.id == id:
			_mech.cast_move(mv, _body(), mv.tele, 14.0, -1)


func _brain() -> Node:
	return _battle.get("brain")


func _body() -> Node2D:
	var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
	return b as Node2D if b != null and is_instance_valid(b) and str(_battle.get("phase")) == "fight" else null


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


## O que era das ilhas saiu do mapa.
func _swept(when: String) -> void:
	for n in get_first_node_in_group("world").get_children():
		if not n.is_queued_for_deletion():
			_check(not str(n.name).begins_with("WhirlMarks"), "%s: sobrou %s" % [when, n.name])
	_check(_ev.marks == null and not _ev.playing(), "%s: a maré do mapa ainda roda" % when)
	_check(WhirlLayout.flooded == 0, "%s: galeria alagada" % when)


## Na arena o chão é um só, para o jogador e para corpos largos.
func _arena_routes() -> void:
	var radius: float = (_battle.get("arena") as Node).get("radius")
	for r: float in [12.0, 30.0]:
		var free := {}
		var n := int(radius / 16.0)
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				var p := _center() + Vector2(x, y) * 16.0
				if p.distance_to(_center()) < radius - 30.0 - r and not ArenaGrid.blocks(p, r):
					free[Vector2i(x, y)] = true
		_check(free.has(Vector2i.ZERO), "o meio da arena está livre")
		_flood(free, Vector2i.ZERO, "arena, raio %s" % r)
	for k in 4:
		_check(not ArenaGrid.blocks(_mech.at(k), 60.0) and not ArenaGrid.blocks(_mech.exit_of(k), 14.0), "redemoinho %d da arena livre de colunas" % k)


# ---------------------------------------------------------------- mapa

func _open_scene() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(SITE))
	cfg.set("dex", 4)
	root.get_node("SaveGame").call("use_memory_defaults")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _close_scene() -> void:
	paused = false
	_run = null
	_scene.free()
	_check(get_nodes_in_group("whirl_tide").is_empty(), "nada sobra depois da partida")


func _to_final() -> void:
	_time(599.5)
	_k = 0
	_jump(30)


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
	for n in _scene.find_children("*", "", true, false): # quem solta a horda: aqui só a do check
		if n.get_script() == load("res://scripts/easy_phase.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_ev = _run.get_node("Event")
	_check(_ev != null and _ev.is_in_group("whirl_tide"), "o evento do mapa são os redemoinhos")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	_check(is_equal_approx(float(_run.get("run_s")), 600.0), "10 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## Redemoinhos parados no relógio e galerias secas, para um passo do check.
func _calm() -> void:
	_ev.part = RUN
	_ev.left = 60.0
	_ev.set("_cool", 0.0)
	_ev.set("_feather_t", 1.0e9)


## As ilhas em passos de 16 px, secas e com cada metade dos raios alagada: um lugar só, com as sete grutas, o baú, a chegada de cada
## redemoinho e o fim de cada raio.
func _routes() -> void:
	for mask: int in [0, 0b010101, 0b101010]:
		WhirlLayout.set_flooded(mask)
		for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
			var free := {}
			var a := WhirlLayout.AREA
			for y in range(a.position.y * 2, a.end.y * 2):
				for x in range(a.position.x * 2, a.end.x * 2):
					if _open((Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0, r):
						free[Vector2i(x, y)] = true
			var from := Vector2i((START / 16.0).floor())
			_check(free.has(from), "a chegada está livre")
			var seen := _flood(free, from, "raios %d, raio %s" % [mask, r])
			print("alagados %s, raio %d: %d lugares, um lugar só" % [String.num_int64(mask, 2), r, seen.size()])
			var goals: Array[Vector2] = [WhirlLayout.CHEST + Vector2(0, 40)]
			for k in 7:
				goals.append(WhirlLayout.WHIRLS[k])
				goals.append(WhirlLayout.exit_of(k))
				if k < 6:
					goals.append(WhirlLayout.bed_end(k))
			for g in goals:
				_check(seen.keys().any(func(t: Vector2i) -> bool: return ((Vector2(t) + Vector2(0.5, 0.5)) * 16.0).distance_to(g) < 28.0), "raios %d: %s fora de alcance" % [mask, g])
	WhirlLayout.set_flooded(0)


func _flood(free: Dictionary, from: Vector2i, what: String) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			if free.has(t + d) and not seen.has(t + d):
				seen[t + d] = true
				open.append(t + d)
	var lost := 0 # um ponto solto (sem vizinho livre) é fresta entre duas peças vista na malha de 16 px: ninguém cabe dentro
	var where := ""
	for t: Vector2i in free:
		if not seen.has(t) and (free.has(t + Vector2i.RIGHT) or free.has(t + Vector2i.LEFT) or free.has(t + Vector2i.UP) or free.has(t + Vector2i.DOWN)):
			lost += 1
			where += " %s" % (t * 16) if lost < 40 else ""
	_check(lost == 0, "%s: %d lugares fechados%s" % [what, lost, where])
	return seen


func _open(p: Vector2, r: float) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var t := WhirlLayout.tile_of(p + q)
		if WhirlLayout.tile(t.x, t.y) != WhirlLayout.Gen.FLOOR:
			return false
	return not _solid(p, r)


func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in WhirlArt.all():
		if spot.z >= WhirlArt.LOW or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in WhirlArt.BASES:
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + WhirlArt.BASE_Y)) < b.z + r:
				return true
	return false


func _put(at: Vector2) -> void:
	_player.global_position = at
	get_first_node_in_group("clearing_map").call("warp_to", at)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _boon() -> float:
	return float(load("res://scripts/site_boon.gd").call("mul", "fire")) - 1.0


func _time(t: float) -> void:
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _next() -> void:
	_jump(_step + 1)


func _jump(step: int) -> void:
	_step = step
	_wait = 0


func _check(ok: bool, what: String) -> void:
	if not ok and _fail == "":
		_fail = "passo %d (%d): %s" % [_step, _wait, what]


func _finish() -> bool:
	if _fail != "":
		printerr("check_whirl_islands: FALHOU ", _fail)
		quit(1)
	else:
		print("check_whirl_islands: OK", " --fall" if _fall else "")
		quit(0)
	return true
