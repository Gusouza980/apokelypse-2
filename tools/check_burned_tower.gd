extends SceneTree

## Torre Queimada (plano docs/plans/2026-12-24-johto.md, J6).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_burned_tower.gd [-- --fall]
## Salão: com as quatro vigas no chão e todos os buracos abertos nada se fecha, nem no porão; a colisão é a da planta; o piso cede em
## estágios, com aviso, sob o jogador e sob a horda; quem cai sobe por qualquer rampa; a viga cai pelas teclas, esmaga, fecha e reabre.
## Caçada: acordam aos 210 s; a besta aparece à vista; duas vigas a encurralam, a viga em cima também; quem escapa volta; quem sobra
## é o final; com as três marcadas, a última. Final, com as três bestas: cada golpe fere onde o desenho está e não a quem anda até a
## saída; viga em cima e investida em viga caída expõem; as marcas valem; todos os golpes saem sozinhos; a vitória grava e limpa.
## `--fall`: a derrota não grava.

const SITE := "burned_tower"
const START := Vector2(0, 40)
const ROOM := 5.0 ## folga do pé do jogador contada pela mecânica (PLAYER_R * 0,4)

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## BurnedHunt; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant
var _m: Variant ## constantes de arena_burned.gd
var _battle: Node
var _mech: Variant
var _step := 0
var _wait := 0
var _fail := ""
var _fall := false
var _n := 0
var _k := 0
var _x := 0.0
var _beast := 0 ## besta do final em curso
var _order: Array[int] = []
var _hits := 0
var _safe := Vector2.INF
var _seen_stage := {}
var _tight := 0


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _wait > 12000:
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
	return _final() if _step >= 30 else _hall()


func _hall() -> bool:
	match _step:
		0:
			_check(not Regions.site(SITE).wip, "o local está aberto")
			_open_scene()
			_next()
		1:
			if _wait < 8:
				return false
			_boot()
			if _fall:
				_order = [0]
				_to_final()
				return false
			_routes()
			_next()
		2: # a colisão do jogo é a da planta
			if _k >= BurnedArt.PLACED.size():
				_k = 0
				BurnedLayout.below = false
				_put(START)
				_next()
				return false
			var spot := BurnedArt.PLACED[_k]
			BurnedLayout.below = spot.y > 4000
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_k += 1
		3: # parado em cima: racha, afunda com aviso, cai; e sobe pela rampa andando
			var spot := BurnedLayout.weak_mid(2)
			if _wait == 1:
				_put(spot)
				_seen_stage.clear()
			if not _ev.below and _ev.falls == 0:
				_player.global_position = spot
				_seen_stage[int(BurnedLayout.stage[2])] = int(_seen_stage.get(int(BurnedLayout.stage[2]), 0)) + 1
				return false
			_check(int(_seen_stage.get(1, 0)) >= 30 and int(_seen_stage.get(2, 0)) >= 45, "o piso avisa antes de ceder: %s" % _seen_stage)
			if not _ev.below:
				return false
			_check(BurnedLayout.inside(_player.global_position), "caiu no chão do porão: %s" % _player.global_position)
			_next()
		4:
			var ramp := BurnedLayout.RAMPS[_k]
			if _wait == 1:
				if not _ev.below:
					_ev.call("fall")
				_x = float(_ev.climbs)
			if _wait < 70:
				return false
			if _ev.below and _ev.climbs == int(_x):
				if _wait == 70:
					_put(ramp + Vector2(0, 90 if ramp.y < 6400 else -90))
				_player.global_position = _player.global_position.move_toward(ramp, 3.0)
				_check(_wait < 400, "a rampa %d não sobe" % _k)
				return false
			if _ev.below:
				return false
			_check(_player.global_position.distance_to(BurnedLayout.RAMP_UP[_k]) < 60.0 and _open(_player.global_position, 12.0), "a rampa %d chega em chão livre: %s" % [_k, _player.global_position])
			_k += 1
			_wait = 0
			if _k == 4:
				_k = 0
				_next()
		5: # o peso da horda também abre, e derruba quem está em cima; longe, a cinza tapa
			var spot := BurnedLayout.weak_mid(0)
			if _wait == 1:
				_put(START + Vector2(0, 60))
				_horde.call("clear")
				for i in 14:
					_foe(spot + Vector2.from_angle(i * 2.4) * 34.0)
				_n = _ev.floor_.fallen
			for i: int in _horde.count:
				_horde.pos[i] = spot + Vector2.from_angle(i * 2.4) * 34.0 if BurnedLayout.stage[0] < 3 else _horde.pos[i]
			if BurnedLayout.stage[0] < 3:
				_check(_wait < 900, "a horda não abre o piso")
				return false
			_check(_wait > 200 and _ev.floor_.fallen > _n, "a horda abre o piso e cai: %d em %d quadros" % [_ev.floor_.fallen - _n, _wait])
			_horde.call("clear")
			_put(Vector2(900, 600))
			_ev.floor_.hole_t[0] = 1000.0
			_next()
		6:
			if _wait == 4:
				_check(BurnedLayout.stage[0] == 1, "longe da vista o buraco se tapa, rachado")
				_put(Vector2(50, -575))
				_foe(Vector2(-8, -700))
				_horde.hp[0] = 1.0e6
				_horde.max_hp[0] = 1.0e6
			if _wait > 4 and _wait < 60 and _horde.count > 0:
				_horde.pos[0] = Vector2(-8, -700)
			if _wait == 6:
				_key(KEY_A, true)
			if _wait == 70:
				_key(KEY_A, false)
				_check(BurnedLayout.shut[0] == 1 and _ev.beams.falls_n == 1, "andar contra a viga a derruba")
				_check(BurnedLayout.tile(0, -22) == BurnedLayout.Gen.WALL, "e fecha o portal")
				_check(_ev.beams.crushed == 1, "esmagando quem estava na faixa")
				_check(not BurnedLayout.strip(0).has_point(_player.global_position), "sem prender o jogador")
				_horde.call("clear")
				_ev.beams.left[0] = 0.02
			if _wait == 80:
				_check(BurnedLayout.shut[0] == 0, "a viga vira cinza e o portal reabre")
				_put(START)
				_ev.beams.left[0] = 0.02
			if _wait == 90:
				_check(_ev.beams.state[0] == 0, "e outra é escorada no lugar")
				_check(_ev.phase == 0, "ninguém acordou antes da hora")
				_put(Vector2(-420, -560))
				_time(210.1)
				_next()
		7: # a primeira: duas vigas a encurralam
			if _ev.beast == null or not is_instance_valid(_ev.beast):
				_check(_wait < 700, "a caçada não começa")
				return false
			if _k == 0:
				_k = 1
				_n = _ev.beast.kind
				_check(_ev.beast.position.distance_to(_player.global_position) < 800.0, "a besta aparece à vista: %s" % _ev.beast.position.distance_to(_player.global_position))
				_ev.beams.drop(1)
				_ev.beams.drop(3)
				_wait = 0
				return false
			if _ev.marks_won.is_empty():
				_check(_wait < 1500, "duas vigas não encurralam (%d voltas)" % _ev.beast.bounces)
				return false
			print("encurralada por duas vigas em %.1f s, %d batidas" % [_wait / 60.0, _ev.beast.bounces])
			_check(_ev.marks_won == [_n], "a marca é a dela")
			_check(not _ev.turns.has(_n), "e sai da disputa")
			_ev.beams.restore()
			_k = 0
			_next()
		8: # a segunda: a viga cai em cima dela
			if _ev.beast == null or not is_instance_valid(_ev.beast) or int(_ev.beast.kind) == int(_ev.marks_won[0]):
				_check(_wait < 2400, "a segunda não vem")
				return false
			_player.global_position = Vector2(-300, -560)
			if _k == 0 and int(_ev.beast.state) == 1:
				for g in 4: # cai em 0,42 s: solta quando ela estiver a essa distância
					var gap := fposmod((BurnedLayout.gate_s(g) - _ev.beast.s) * _ev.beast.way, BurnedLayout.ring_len())
					if absf(gap - float(_ev.beast._spd) * 0.44) < 8.0:
						_ev.beams.drop(g)
						_k = 1
						_n = _ev.beast.kind
			if _ev.marks_won.size() < 2:
				_check(_wait < 3000, "a viga em cima não encurrala")
				return false
			_check(_ev.marks_won[1] == _n, "marca da segunda")
			_ev.beams.restore()
			_k = 0
			_next()
		9: # a terceira foge, volta uma vez e sobra
			if _ev.beast == null or not is_instance_valid(_ev.beast) or _ev.marks_won.has(int(_ev.beast.kind)):
				_check(_wait < 2400, "a terceira não vem")
				return false
			if int(_ev.beast.state) == 4:
				return false
			_n = _ev.beast.kind
			_ev.left = 0.01
			_ev.beast.state = 1
			_k += 1
			_wait = 0
			if _k < 2:
				return false
			_next()
		10:
			if _wait < 10:
				return false
			_check(_ev.escaped >= 1 and _ev.marks_won.size() == 2, "quem escapa não dá marca")
			_check(_ev.champion() == _n, "a que sobrou é a do final")
			var won: Array[int] = [_n, (_n + 1) % 3, (_n + 2) % 3]
			var keep: Array[int] = _ev.marks_won.duplicate()
			_ev.marks_won.assign(won)
			_check(_ev.champion() == (_n + 2) % 3, "com as três, a última marcada")
			_ev.marks_won.assign(keep)
			_order = [_n, (_n + 1) % 3, (_n + 2) % 3]
			_ev.call("fall") # o fim chama quem está no porão
			_time(585.0)
			_next()
		11:
			if _wait < 60:
				return false
			if _ev.below:
				_check(_wait < 300, "perto do fim, o porão devolve o jogador")
				return false
			_ev.beams.drop(1) # o final pega uma viga caindo
			_time(599.5)
			_jump(30)
	return false


# ---------------------------------------------------------------- final

func _final() -> bool:
	match _step:
		30:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null:
				return false
			if str(_battle.get("phase")) == "intro":
				if _wait % 40 == 0:
					(_battle.call("intro") as Node).call("skip")
				return false
			if _body() == null:
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			_m = load("res://scripts/arena_burned.gd")
			_beast = _order.pop_front()
			var mon := Gyms.legend_of(SITE).team[0]
			_check(mon.dex == 243 + _beast and _mech.kind == _beast, "luta com a besta %d, veio %d" % [243 + _beast, mon.dex])
			_check(mon.hp >= 95000.0 and mon.hp <= 115000.0 and mon.kit.size() >= 6, "vida e golpes: %s, %d" % [mon.hp, mon.kit.size()])
			_check(float(_body().get("max_hp")) >= mon.hp * 1.3, "vida corrigida pela ameaça: %s" % _body().get("max_hp"))
			_swept("no final")
			for g: String in ["chest", "altar", "trap"]:
				_check(get_nodes_in_group(g).filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem %s" % g)
			_arena_routes()
			_quiet()
			if _fall:
				_player.set("dev_god", false)
				_jump(50)
				return false
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_n = 0
			_k = 0
			_next()
		31:
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _n < kit.size():
				return _probe(kit[_n])
			_n = 0
			_k = 0
			_next()
		32: # a viga, pelas teclas, em cima da besta
			if _wait == 1:
				_ready_mech()
				_player.set("dev_god", true)
				_player.global_position = _mech.beams.foot[0] + Vector2(-46, 0)
			if _wait < 60 and _mech.beams.state[0] < 2:
				_body().global_position = _mech.beams.strip[0].get_center()
			if _wait == 4:
				_cast(Gyms.legend_of(SITE).team[0].kit[1].id) # e corta o golpe dela
				_key(KEY_D, true)
			if _wait < 66:
				return false
			_key(KEY_D, false)
			_check(int(_mech.pins) == 1 and _mech.beams.state[0] == 2, "a viga cai em cima dela: %d" % _mech.pins)
			_check(bool(_brain().call("exposed")) and int(_mech.what) == 0, "golpe cortado, Exposta")
			_check(float(_body().get("hp")) < float(_body().get("max_hp")), "e ferida")
			_check(ArenaGrid.blocks(_mech.beams.strip[0].get_center(), 8.0), "a viga caída barra")
			_check(not ArenaGrid.blocks(_body().global_position, 10.0), "e não prende a besta dentro dela")
			_next()
		33: # investida contra uma viga caída
			var a: Rect2 = _mech.beams.strip[0]
			if _wait < 280:
				return false
			if _wait == 280:
				_mech.beams.left[0] = 9.0
				_ready_mech()
				_body().global_position = a.get_center() + Vector2(0, -190)
				_player.global_position = a.get_center() + Vector2(0, 150)
				_cast(["thunder-fangs", "magma-charge", "north-wind"][_beast])
			_player.global_position = a.get_center() + Vector2(0, 150)
			if int(_mech.what) != 0:
				return false
			_check(int(_mech.crashes) == 1, "investida contra a viga a atordoa")
			_check(bool(_brain().call("exposed")), "Exposta")
			_check(_mech.beams.state[0] == 3, "e a viga se desfaz")
			_next()
		34: # marcas da caçada (na primeira luta são de verdade)
			if _wait == 1:
				_player.set("dev_god", false)
				_player.set("max_hp", 1000.0)
				_player.set("hp", 200.0)
			if _wait < 6:
				return false
			var won: Array = _ev.marks_won
			_check((float(_player.get("hp")) > 400.0) == won.has(2), "fôlego do Suicune: %s com %s" % [_player.get("hp"), won])
			_check((_boon() > 0.1) == won.has(1), "dano do Entei: %s com %s" % [_boon(), won])
			_player.set("dev_god", true)
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_mech.beams.restore()
			_mech.call("clear_attack")
			_brain().call("halt")
			_brain().set("_rest", 1.0)
			_body().set("hp", float(_body().get("max_hp")) * 0.22)
			_next()
		35: # sozinha, usa tudo
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 240.0
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _wait < 12 or (_wait < 11000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("besta %d: todos os golpes em %.0f s %s" % [243 + _beast, _wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_mech.call("clear_attack")
			_cast(kit[1].id) # cai com um golpe no ar
			_body().set("taken_k", 1.0)
			_body().set("hp", 1.0)
			_body().call("hurt", 1.0e9, "check")
			_next()
		36:
			if not bool(_run.get("won")):
				_check(_wait < 600, "a queda da besta vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.what) == 0 and _mech.trail.is_empty(), "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_close_scene()
			if _order.is_empty():
				return _finish()
			_next()
		37:
			if _wait < 4:
				return false
			_open_scene()
			_next()
		38:
			if _wait < 8:
				return false
			_boot()
			_to_final()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_cast("storm-spears")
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
	var spot := _center() + Vector2(50, 50)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	if _wait == 1:
		_ready_mech()
		_player.set("dev_god", false)
		_body().global_position = _center() + Vector2(-150, -120)
		_player.global_position = spot
		_hits = int(_mech.hits)
		_tight = 0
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
				print("  acertou: %s t %.2f/%.2f, saída %s, andar %s, passagens %s" % [mv.id, _mech.t, _mech.tele, _safe - _center(), _player.call("speed_now"), _mech.crest_gap])
		return false
	var got := int(_mech.hits) - _hits
	if _k == 0:
		_check(got > 0, "%s não fere quem fica" % mv.id)
	else:
		_check(got == 0, "%s fere quem anda até a saída (%d vezes, jogador %s, em %d quadros)" % [mv.id, got, _player.global_position - _center(), _wait])
	_k = 1 - _k
	_n += 1 if _k == 0 else 0
	_wait = 0
	return false


func _danger(id: String, spot: Vector2) -> Vector2:
	var c := _center()
	match id:
		"storm-spears", "eruption", "fissure", "ice-spikes", "freeze-beams":
			return _mech.spot[_mech.spot.size() / 2]
		"static-orbs", "whirls":
			return _mech.shot[0] if not _mech.shot.is_empty() else spot
		"thunder-ring", "sacred-fire":
			return _mech.at + Vector2.from_angle(_mech.ring_gap[0] + PI / float(_mech.gaps)) * 220.0
		"beam-chain":
			return (_mech.top(_mech.links[0]) + _mech.top(_mech.links[1])) * 0.5
		"burn-beams":
			return _mech.beams.strip[_mech.picked[0]].get_center() if _mech.beams.state[_mech.picked[0]] < 2 else spot
		"cataclysm":
			return c
		"aurora-crest":
			var side := Vector2(absf(_mech.crest_dir.y), absf(_mech.crest_dir.x))
			return c + side * (_mech.crest_gap[0] + (220.0 if _mech.crest_gap[0] < 0.0 else -220.0))
		"crystal-wheel":
			return _mech.at + Vector2.from_angle(_mech.wheel_a) * 170.0
	return spot


## Um passo de verdade (velocidade do jogador) para o ponto livre mais perto.
func _walk() -> void:
	var p := _player.global_position
	if int(_mech.what) == _m.CATACLYSM:
		_safe = _between_bands(p)
	elif int(_mech.what) == _m.WHEEL: # perto do meio a roda gira devagar: anda com a fatia aberta
		var off := p - (_mech.at as Vector2)
		var slice := TAU / float(_mech.spokes)
		var a: float = _mech.wheel_a + (floorf(fposmod(off.angle() - _mech.wheel_a, TAU) / slice) + 0.5) * slice
		_safe = (_mech.at as Vector2) + Vector2.from_angle(a) * 140.0
	elif _safe == Vector2.INF or _wait <= 2 or _clearance(p) < 14.0 or _clearance(_safe) < 14.0 or what_moves():
		_safe = _exit(p)
	if _safe == Vector2.INF:
		return
	var to := p.move_toward(_safe, float(_player.call("speed_now")) / 60.0)
	_player.global_position = to if not ArenaGrid.blocks(to, 12.0) else ArenaGrid.nearest_free(to, 12.0)


## Cataclismo: a banda seguinte já aparece apagada, então dá para esperar na divisa.
func _between_bands(p: Vector2) -> Vector2:
	var bw: float = _mech.band_w()
	var w := clampi(ceili((float(_mech.t) - float(_mech.tele) - 0.3) / float(_mech.beat)), 0, int(_mech.ring_n) - 1)
	var off := p - (_mech.at as Vector2)
	var best := off.length()
	var cost := INF
	for r: float in [bw - 18.0, bw + 18.0, bw * 2.0 - 18.0, bw * 2.0 + 18.0]:
		var b := int(r / bw)
		if b == int(_mech.band_hot(w)):
			continue
		var c := absf(r - off.length())
		if w + 1 < int(_mech.ring_n) and b == int(_mech.band_hot(w + 1)) and int(_mech.band_hot(w)) != b:
			var other := b + (1 if fposmod(r, bw) > bw * 0.5 else -1)
			c += 40.0 if other != int(_mech.band_hot(w + 1)) else 400.0
		if c < cost:
			cost = c
			best = r
	return (_mech.at as Vector2) + off.normalized() * best


func what_moves() -> bool:
	return int(_mech.what) in [_m.WHEEL, _m.WHIRL, _m.ORBS] and _wait % 3 == 0


func _exit(from: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_c := -INF
	for r in range(0, 420, 12):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) > 690.0 or ArenaGrid.blocks(p, 14.0):
				continue
			var c := _clearance(p)
			if c > 18.0:
				return p
			if c > best_c:
				best_c = c
				best = p
	return best


## Folga até o que o golpe desenha e ainda vai ferir.
func _clearance(p: Vector2) -> float:
	var best := INF
	var t: float = _mech.t
	for i: int in _mech.spot.size():
		if t < _mech.spot_t[i] + 0.2:
			best = minf(best, p.distance_to(_mech.spot[i]) - 46.0 - ROOM)
	for i: int in _mech.shot.size():
		var on: Vector2 = _mech.shot[i] + _mech.shot_v[i] * 0.6
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.shot[i], on).distance_to(p) - 26.0 - ROOM)
	var at: Vector2 = _mech.at
	var off := p - at
	match int(_mech.what):
		_m.FANGS, _m.MAGMA, _m.NORTH, _m.STORM:
			if _mech.dash_left > 0:
				var o: Vector2 = _mech.dash_from
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, o, o + _mech.dash_dir * _mech.dash_free).distance_to(p) - _mech.width * 0.5 - ROOM)
		_m.RING, _m.SACRED:
			for w: int in _mech.ring_n:
				if _mech.ring_r(w) > off.length() + 40.0:
					continue
				var d := INF
				for g: int in _mech.gaps:
					d = minf(d, absf(angle_difference(off.angle(), _mech.ring_gap[w] + TAU * g / float(_mech.gaps))))
				return minf(best, (_mech.gap_half - d) * off.length())
		_m.CHAIN:
			for i: int in _mech.links.size() / 2:
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.top(_mech.links[i * 2]), _mech.top(_mech.links[i * 2 + 1])).distance_to(p) - _mech.width * 0.5 - ROOM)
		_m.TOPPLE:
			for i: int in _mech.picked:
				if _mech.beams.state[i] < 2:
					var a: Rect2 = _mech.beams.strip[i]
					best = minf(best, p.clamp(a.position, a.end).distance_to(p) - 8.0)
		_m.CATACLYSM:
			var bw: float = _mech.band_w()
			var w := maxi(0, ceili((t - _mech.tele - 0.3) / _mech.beat))
			if w < _mech.ring_n:
				var b: int = _mech.band_hot(w)
				var r := off.length()
				best = r - bw * (b + 1) if r > bw * (b + 0.5) and b < 2 else bw * b - r
		_m.CREST:
			var side := Vector2(absf(_mech.crest_dir.y), absf(_mech.crest_dir.x))
			var q := p - _center()
			for w: int in _mech.ring_n:
				if _mech.crest_s(w) < q.dot(_mech.crest_dir) + 34.0:
					return _mech.gap_half - absf(q.dot(side) - _mech.crest_gap[w])
		_m.WHEEL:
			for k: int in _mech.spokes:
				var d := absf(angle_difference(off.angle(), _mech.wheel_a + TAU * k / float(_mech.spokes)))
				if d < PI * 0.5 and off.length() < _m.WHEEL_R + 12.0:
					best = minf(best, off.length() * sin(d) - _mech.width * 0.5 - ROOM)
	return best


func _ready_mech() -> void:
	_mech.clear_attack()
	_mech.trail.clear()
	_mech.trail_t.clear()
	_mech.set("_hit_cd", 0.0)
	_mech.set("_pin_cd", 0.0)
	_mech.beams.restore() if _step != 33 else null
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


## O que era do salão saiu do mapa.
func _swept(when: String) -> void:
	var beams := 0
	for n in get_first_node_in_group("world").get_children():
		if n.is_queued_for_deletion():
			continue
		beams += 1 if str(n.name).begins_with("BurnedBeam") else 0
		_check(not str(n.name).begins_with("BurnedMarks") and not str(n.name).begins_with("BurnedBeast") and not str(n.name).begins_with("BurnedSleeper"), "%s: sobrou %s" % [when, n.name])
	_check(beams <= 8, "%s: vigas do salão em cena (%d)" % [when, beams])
	_check(_ev.beams == null and _ev.marks == null and not _ev.playing(), "%s: a caçada ainda roda" % when)
	_check(BurnedLayout.shut.count(1) == 0 and not BurnedLayout.below, "%s: portal fechado ou porão" % when)


## Na arena, com todas as vigas no chão ao mesmo tempo, nada se fecha.
func _arena_routes() -> void:
	var radius: float = (_battle.get("arena") as Node).get("radius")
	for r: float in [12.0, 30.0]:
		var free := {}
		var n := int(radius / 16.0)
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				var p := _center() + Vector2(x, y) * 16.0
				if p.distance_to(_center()) > radius - 30.0 - r or ArenaGrid.blocks(p, r):
					continue
				var hit := false
				for a: Rect2 in _mech.beams.strip:
					hit = hit or p.clamp(a.position, a.end).distance_to(p) < r
				if not hit:
					free[Vector2i(x, y)] = true
		_check(free.has(Vector2i.ZERO), "o meio da arena está livre")
		_flood(free, Vector2i.ZERO, "arena, raio %s" % r)


# ---------------------------------------------------------------- salão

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
	_check(get_nodes_in_group("burned_hunt").is_empty() and get_nodes_in_group("burned_beast").is_empty(), "nada sobra depois da partida")
	_check(BurnedLayout.shut.count(1) == 0 and not BurnedLayout.below, "nem no terreno")


## Vai ao final com a besta `_order[0]`.
func _to_final() -> void:
	var one: Array[int] = [_order[0]]
	_ev.seen = one
	_ev.phase = 3
	_ev.call("_pick")
	_time(599.5)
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
	_check(_ev != null and _ev.is_in_group("burned_hunt"), "o evento do mapa é a caçada")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	_check(is_equal_approx(float(_run.get("run_s")), 600.0), "10 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## Os dois andares em passos de 16 px, no pior caso: quatro vigas no chão e todos os buracos abertos.
func _routes() -> void:
	for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
		for worst: bool in [false, true]:
			BurnedLayout.shut.fill(1 if worst else 0)
			BurnedLayout.stage.fill(3 if worst else 0)
			for base: bool in [false, true]:
				BurnedLayout.below = base
				var area := BurnedLayout.BASE if base else BurnedLayout.HALL
				var free := {}
				for y in range(area.position.y * 2, area.end.y * 2):
					for x in range(area.position.x * 2, area.end.x * 2):
						if _open((Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0, r):
							free[Vector2i(x, y)] = true
				var from := Vector2i(((BurnedLayout.BASE_MID + Vector2(0, 100) if base else START) / 16.0).floor())
				_check(free.has(from), "a chegada está livre")
				var seen := _flood(free, from, "porão %s, raio %s, tudo caído %s" % [base, r, worst])
				if base:
					for ramp in BurnedLayout.RAMPS:
						_check(seen.keys().any(func(t: Vector2i) -> bool: return ((Vector2(t) + Vector2(0.5, 0.5)) * 16.0).distance_to(ramp) < BurnedLayout.RAMP_R - 8.0), "rampa %s fora de alcance" % ramp)
					for k in BurnedLayout.WEAK.size():
						_check(_open(BurnedLayout.land(BurnedLayout.weak_mid(k)), 12.0), "queda da mancha %d em lugar ruim" % k)
	BurnedLayout.shut.fill(0)
	BurnedLayout.stage.fill(0)
	BurnedLayout.below = false
	var n := int(BurnedLayout.ring_len() / 16.0)
	for i in n: # a rota das bestas nunca passa por parede nem peça
		_check(_open(BurnedLayout.ring_at(i * 16.0), 34.0), "a rota encosta em algo em %s" % BurnedLayout.ring_at(i * 16.0))


func _flood(free: Dictionary, from: Vector2i, what: String) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			if free.has(t + d) and not seen.has(t + d):
				seen[t + d] = true
				open.append(t + d)
	var lost := 0
	var where := ""
	for t: Vector2i in free:
		if not seen.has(t):
			lost += 1
			where += " %s" % (t * 16) if lost < 40 else ""
	_check(lost == 0, "%s: %d lugares fechados%s" % [what, lost, where])
	return seen


func _open(p: Vector2, r: float) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if not BurnedLayout.inside(p + q):
			return false
	if _solid(p, r):
		return false
	if p.y < 4000.0:
		for g in 4:
			if p.distance_to(BurnedLayout.post(g) + Vector2(0, -6)) < 18.0 + r:
				return false
	return true


func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in BurnedArt.PLACED:
		if spot.z >= BurnedArt.LOW or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in BurnedArt.BASES:
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + BurnedArt.BASE_Y)) < b.z + r:
				return true
	return false


func _foe(at: Vector2) -> void:
	_horde.call("spawn", 0, at)


func _put(at: Vector2) -> void:
	_player.global_position = at
	get_first_node_in_group("clearing_map").call("warp_to", at)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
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
		_fail = "besta %d, passo %d (%d): %s" % [243 + _beast, _step, _wait, what]


func _finish() -> bool:
	if _fail != "":
		printerr("check_burned_tower: FALHOU ", _fail)
		quit(1)
	else:
		print("check_burned_tower: OK", " --fall" if _fall else "")
		quit(0)
	return true
