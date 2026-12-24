extends SceneTree

## Torre Sino (plano docs/plans/2026-12-24-johto.md, J13).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_bell_tower.gd [-- --fall]
## Mapa: com as portas fechadas cada andar é um lugar só e não se passa; abertas, a torre inteira é um lugar só, com todos os sinos
## ao alcance do corpo; a colisão é a da planta; andar contra um sino o toca; a corrente corre na ordem da prévia e acorda o Grande
## Sino, que abre a escada; fraca ou empurrada com o corpo, não; cada tipo faz o que promete, só onde a onda passou; a sombra põe o
## fogo; as portas abrem sozinhas no tempo; a horda sobe a escada. Final: cada golpe fere onde o desenho está e não a quem anda até a
## saída; duas ondas não derrubam, a terceira derruba; a onda apaga o fogo e espalha a cinza; todos os golpes saem; a vitória grava e
## limpa. `--fall`: a derrota não grava.

const SITE := "bell_tower"
const START := Vector2(0, 40)
const ROOM := 5.0 ## folga do pé do jogador contada pela mecânica (PLAYER_R * 0,4)

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## BellSong; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant
var _m: Variant ## constantes de arena_bell.gd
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
var _seen := {}
var _rang: Array[Vector2i] = []
var _plan: PackedInt32Array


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
	return _final() if _step >= 30 else _map()


func _map() -> bool:
	var ch: Variant = _ev.chime if _ev != null and is_instance_valid(_ev) else null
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
				_to_final()
				return false
			_routes()
			_next()
		2: # a colisão do jogo é a da planta
			var spots: Array[Vector3i] = []
			for q in BellArt.PLACED:
				if q.z < BellArt.LOW:
					spots.append(q)
			for b in BellLayout.BELLS:
				spots.append(Vector3i(b.x, b.y, BellArt.bell_piece(b.z)))
			if _k >= spots.size():
				_k = 0
				_put(START)
				_next()
				return false
			var spot: Vector3i = spots[_k]
			_k += 1
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_wait = 0
		3: # andar contra o sino 1 o toca; a corrente corre como a prévia mostrou e abre a escada
			if _wait == 1:
				ch.rang.connect(func(i: int, step: int, _f: bool) -> void: _rang.append(Vector2i(i, step)))
				_put(BellLayout.foot(1) + Vector2(0, 60))
				_key(KEY_W, true)
			if _wait == 5:
				_check(int(ch.near) == 1, "a prévia é a do sino de perto")
				_plan = (ch.order as PackedInt32Array).duplicate()
				_check(_plan[21] == 5 or _plan[21] == 4, "a prévia mostra que a corrente chega ao Grande Sino: %s" % _plan.slice(0, 22))
			if _rang.is_empty():
				_check(_wait < 90, "andar contra o sino não o toca: %s" % [[_player.global_position, ch.push]])
				return false
			_key(KEY_W, false)
			if int(_ev.awake[0]) == 0:
				_check(_wait < 500, "a corrente não acorda o Grande Sino: %s" % [_rang])
				return false
			for r in _rang:
				_check(_plan[r.x] == r.y, "o sino %d tocou no passo %d, a prévia dizia %d" % [r.x, r.y, _plan[r.x]])
			_check(BellLayout.open[0] == 1 and BellLayout.open[1] == 0, "abre a escada deste andar, e só ela")
			_check(_woken() == 1 and _boon() > 0.12, "e vale o dano a mais: %s" % _boon())
			print("corrente do pátio em %.1f s: %s" % [_wait / 60.0, _rang])
			_next()
		4: # sozinho, o sino vizinho não acorda o Grande; com o corpo também não
			if _wait == 1:
				ch.ready_all()
				ch.quiet()
				_rang.clear()
				_seen.clear()
				ch.dull.connect(func(i: int, step: int) -> void: _seen[Vector2i(i, step)] = true)
				_put(BellLayout.foot(22) + Vector2(0, 260))
				for i in range(7, 14):
					if i != 10:
						ch.mute(i, 60.0)
				ch.ring(10)
			if _wait == 120:
				_check(_seen.has(Vector2i(22, 1)) and int(_ev.awake[1]) == 0, "um sino só não acorda o Grande: %s" % _seen)
				_put(BellLayout.foot(22) + Vector2(0, 52))
				ch.set("_dull_cd", 0.0)
				_key(KEY_W, true)
			if _wait < 170:
				return false
			_key(KEY_W, false)
			_check(_seen.has(Vector2i(22, 0)) and int(_ev.awake[1]) == 0, "empurrar o Grande só avisa: %s" % _seen)
			_check(BellLayout.open[1] == 0, "a porta do salão segue fechada")
			_next()
		5: # cada tipo: ouro fere, vidro atordoa, guizos curam e dão dano, só onde a onda passou
			var kinds: Array[int] = [4, 6, 5]
			var b := kinds[_k]
			if _wait == 1:
				ch.ready_all()
				ch.quiet()
				for i in 21:
					if i != b:
						ch.mute(i, 60.0)
				load("res://scripts/site_boon.gd").call("reset")
				_put(BellLayout.foot(b) + Vector2(220, 170))
				_horde.call("clear")
				_horde.call("spawn", 0, BellLayout.foot(b) + Vector2(-150, 40))
				_horde.call("spawn", 0, BellLayout.foot(b) + Vector2(-470, 60))
				_player.set("hp", float(_player.get("max_hp")) * 0.5)
				ch.ring(b)
			if _wait == 12:
				_check(is_equal_approx(_horde.hp[0], _horde.max_hp[0]) and _horde.stun[0] <= 0.0, "age antes de a onda chegar")
			if _wait < 80:
				return false
			var near_hp: float = _horde.hp[0] / _horde.max_hp[0]
			_check(is_equal_approx(_horde.hp[1], _horde.max_hp[1]) and _horde.stun[1] <= 0.0, "fora da onda nada acontece")
			_check((near_hp < 0.75) == (_k == 0), "só o de ouro fere: %s no tipo %d; %s" % [near_hp, _k, [_horde.count, _ev.struck, _ev.ticks, _horde.pos[0], ch.rings, _horde.hp[0], _horde.max_hp[0]]])
			_check((_horde.stun[0] > 0.0) == (_k == 1), "só o de vidro atordoa: %s" % _horde.stun[0])
			_check((_boon() > 0.05) == (_k == 2) and (float(_player.get("hp")) > float(_player.get("max_hp")) * 0.52) == (_k == 2), "só os guizos curam e dão dano")
			_k += 1
			_wait = 0
			if _k == 3:
				_k = 0
				_horde.call("clear")
				_next()
		6: # a sombra do Ho-Oh acende um sino; quem o toca cura
			if _wait == 1:
				ch.ready_all()
				_put(START)
				_ev.set("_shade_next", 0.0)
			if ch.state.count(3) == 0:
				_check(_wait < 200, "a sombra não acende nada")
				return false
			_player.set("hp", float(_player.get("max_hp")) * 0.5)
			_rang.clear()
			ch.ring(ch.state.find(3))
			_check(_rang[0].y == 2 and float(_player.get("hp")) > float(_player.get("max_hp")) * 0.55, "fogo sagrado: um passo a mais e cura")
			_ev.set("_shade_next", 1.0e9)
			_next()
		7: # a horda nasce no andar do jogador e sobe a escada atrás dele
			if _wait == 1:
				ch.quiet()
				_put(Vector2(704, -1040))
				_horde.call("clear")
				for i in 5:
					_horde.call("spawn", 0, Vector2(704 + i * 8, -560))
				return false
			_player.global_position = Vector2(704, -1040)
			if _wait == 3:
				var rng := RandomNumberGenerator.new()
				rng.seed = 4
				for i in 60:
					var at := BellLayout.spawn_point(_player.global_position, 500.0, rng)
					_check(BellLayout.floor_at(at.y) == 1 and BellLayout.inside(at), "nasce em outro andar: %s" % at)
			for i: int in _horde.count:
				if (_horde.pos[i] as Vector2).distance_to(_player.global_position) < 90.0:
					print("a horda sobe a escada em %.1f s" % (_wait / 60.0))
					_horde.call("clear")
					_next()
					return false
			_check(_wait < 1500, "a horda não sobe a escada: %s" % [_horde.pos[0] if _horde.count > 0 else null])
		8: # as portas abrem sozinhas
			if _wait == 1:
				_time(401.0)
			if _wait < 4:
				return false
			_check(BellLayout.open[1] == 1 and _woken() == 1, "no tempo a porta abre, sem contar o Grande Sino")
			ch.ring(3)
			_time(599.5)
			_jump(30)
	return false


func _final() -> bool:
	match _step:
		30:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null or _body() == null:
				_check(_wait < 1500, "o final não começa")
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			_m = load("res://scripts/arena_bell.gd")
			_check(not paused, "o jogo anda")
			var mon := Gyms.legend_of(SITE).team[0]
			_check(mon.dex == 250 and mon.hp >= 160000.0 and mon.hp <= 170000.0 and mon.kit.size() == 7, "vida e golpes: %s, %d" % [mon.hp, mon.kit.size()])
			var whole := mon.hp * Regions.threat_of(SITE) * float(_battle.call("_cfg_num", "boss_hp_mul", 1.0))
			_check(absf(float(_body().get("max_hp")) / whole - 1.0) < 0.03, "vida com a dificuldade e a ameaça: %s de %s" % [_body().get("max_hp"), whole])
			print("Ho-Oh com %.0f de vida" % float(_body().get("max_hp")))
			_swept("no final")
			for g: String in ["chest", "altar", "trap"]:
				_check(get_nodes_in_group(g).filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem %s" % g)
			_arena_routes()
			_quiet()
			_wait = 0
			if _fall:
				_player.set("dev_god", false)
				_jump(50)
				return false
			_check(is_equal_approx(float(_mech.chime.rest_k), 0.88), "o Grande Sino do mapa encurta o descanso: %s" % _mech.chime.rest_k)
			_n = 0
			_next()
		31:
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _n < kit.size():
				return _probe(kit[_n])
			_n = 0
			_k = 0
			_player.set("dev_god", true)
			_next()
		32: # tocar perto dele: as ondas 1 e 2 só beliscam; longe: a terceira derruba
			var ch: Variant = _mech.chime
			if _wait == 1:
				_ready_mech()
				ch.ready_all()
				ch.quiet()
				_mech.falls = 0
				_mech.nibbles = 0
				_seen["top"] = 0 if ch.foot[0].y < _center().y else 5
				_player.global_position = ch.foot[0] + Vector2(0, 90)
				_body().global_position = ch.foot[0] + (Vector2(-120, -90) if _k == 0 else (_center() - ch.foot[0]) * 1.7)
				ch.ring(0)
			_body().set("hold_t", 0.2)
			if _wait < 240 and int(_mech.falls) == 0:
				return false
			if _k == 0:
				_check(int(_mech.falls) == 0 and int(_mech.nibbles) >= 1, "perto, as ondas fracas só beliscam: %d, %d" % [_mech.falls, _mech.nibbles])
				_k = 1
				_wait = 0
				return false
			_check(int(_mech.falls) == 1 and bool(_brain().call("exposed")) and float(_body().get("taken_k")) > 1.1, "longe, a terceira onda o derruba e expõe: %d em %d" % [_mech.falls, _wait])
			print("derrubado %.1f s depois do primeiro toque" % (_wait / 60.0))
			_k = 0
			_next()
		33: # a onda apaga o fogo sagrado, espalha a cinza e corta o golpe
			var ch: Variant = _mech.chime
			if _wait == 1:
				_ready_mech()
				ch.ready_all()
				ch.quiet()
				_mech.lo_at.clear()
				_mech.lo_t.clear()
				_mech.lo_left.clear()
				_body().global_position = _center() + Vector2(0, 560)
				_player.global_position = _center()
				_mech.rose = 0
				_cast("sacred-ash")
				_mech.call("_lotus", _center() + Vector2(60, -100), 0.0, 9.0)
				_check(_mech.lo_at.size() == 1 and _mech.as_at.size() == 3, "fogo e cinza no lugar")
			if _wait == 20:
				ch.ring(0)
				ch.ring(5) if ch.can(5) else null
			if _wait < 170:
				return false
			_check(_mech.lo_at.is_empty(), "a onda apaga o fogo")
			_check(_mech.as_st.count(0) == 0 or _mech.as_at.is_empty(), "e espalha a cinza: %s" % _mech.as_st)
			_check(int(_mech.rose) == 0, "nenhuma besta se levanta")
			_next()
		34: # pela metade da vida o fogo cala dois sinos
			if _wait == 1:
				_ready_mech()
				_mech.chime.ready_all()
				_mech.chime.quiet()
				_mech.muted = 0
				_body().set("hp", float(_body().get("max_hp")) * 0.5)
				_cast("sacred-fire")
				_check(int(_mech.muted) == 2 and _mech.chime.state.count(2) == 2, "dois sinos calam: %d" % _mech.muted)
				_next()
		35: # sozinho, usa tudo
			if _wait == 1:
				_ready_mech()
				_player.set("max_hp", 1.0e6)
				_player.set("hp", 1.0e6)
				_body().set("hp", float(_body().get("max_hp")) * 0.22)
				_brain().set("_rest", 1.0)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 200.0
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _wait < 12 or (_wait < 11000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("todos os golpes em %.0f s %s; derrubado %d vezes" % [_wait / 60.0, fired, _mech.falls])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_check(bool(_mech.fury), "a fúria começa")
			_ready_mech()
			_cast("rainbow-road") # cai com um golpe no ar
			_mech.chime.ring(0) if _mech.chime.can(0) else null
			_body().set("taken_k", 1.0)
			_body().set("hp", 1.0)
			_body().call("hurt", 1.0e9, "check")
			_next()
		36:
			if not bool(_run.get("won")):
				_check(_wait < 600, "a queda dele vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.what) == 0 and _mech.lo_at.is_empty() and _mech.chime.w_at.is_empty(), "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_close_scene()
			_next()
		37: # outra partida
			if _wait < 4:
				return false
			_open_scene()
			_next()
		38:
			if _wait < 8:
				return false
			_boot()
			_check(_woken() == 0 and BellLayout.open == PackedByteArray([0, 0]), "partida nova, torre nova")
			_close_scene()
			return _finish()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_cast("sky-star")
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
	var spot := _center() + (Vector2(230, 50) if mv.id == "rainbow-road" else Vector2(70, 60))
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	if _wait == 1:
		_ready_mech()
		_mech.lo_at.clear()
		_mech.lo_t.clear()
		_mech.lo_left.clear()
		_mech.chime.ready_all()
		_player.set("dev_god", false)
		_body().global_position = _center() + Vector2(-210, -140)
		_player.global_position = spot
		_hits = int(_mech.hits)
		_tight = 0
		_safe = Vector2.INF
		_cast(mv.id)
		_check(int(_mech.what) != 0, "%s não saiu" % mv.id)
		_check(float(_mech.tele) >= 0.65, "%s: aviso curto" % mv.id)
		_check(mv.recover >= 1.0, "%s: sem janela de punição" % mv.id)
	if int(_mech.what) != 0 or not _mech.lo_at.is_empty():
		if float(_mech.t) < float(_mech.tele) - 0.05 and int(_mech.what) != 0:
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
	if id == "carillon" and not _mech.to_at.is_empty():
		return _mech.to_at[0] + Vector2(0, 150)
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
	for r in range(0, 420, 12):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) > 690.0 or ArenaGrid.blocks(p, 14.0):
				continue
			var c := _clearance(p)
			if c > 20.0:
				return p
			if c > best_c:
				best_c = c
				best = p
	return best


## Folga até o que o golpe desenha e ainda vai ferir.
func _clearance(p: Vector2) -> float:
	var best := INF
	var half: float = _mech.width * 0.5 + ROOM
	for i: int in _mech.lo_at.size():
		best = minf(best, p.distance_to(_mech.lo_at[i]) - 44.0 - ROOM)
	match int(_mech.what):
		_m.FEATHERS:
			for i: int in _mech.fe_a.size():
				if _mech.fe_st[i] == 3:
					continue
				var a: Vector2 = _mech.fe_at[i]
				var b: Vector2 = _body().global_position if _mech.fe_st[i] == 2 else _mech.fe_o + Vector2.from_angle(_mech.fe_a[i]) * (_mech.fe_len[i] + 30.0)
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.fe_o if _mech.fe_st[i] < 2 else a, b).distance_to(p) - half)
		_m.PASS, _m.STAR:
			for i: int in _mech.ln_a.size():
				var whole: float = _mech.ln_a[i].distance_to(_mech.ln_b[i])
				var q := maxf(0.0, _mech.flight_at(i))
				if q < whole:
					best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.ln_a[i].lerp(_mech.ln_b[i], q / whole), _mech.ln_b[i]).distance_to(p) - half)
		_m.TOLL:
			for c: Vector2 in _mech.to_at:
				best = minf(best, p.distance_to(c) - _mech.reach - half)
		_m.ASHES:
			for i: int in _mech.be_at.size():
				if _mech.as_st[i] != 2 or not _mech.beasts[i].visible:
					continue
				var on: Vector2 = _mech.be_at[i] + Vector2.from_angle(_mech.be_a[i]) * 800.0
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.be_at[i], on).distance_to(p) - half)
		_m.ROAD:
			var off := p - _center()
			best = minf(_mech.width - absf(off.dot(Vector2.from_angle(_mech.road_a + PI * 0.5))), off.length() - 130.0) - 2.0
	return best


func _ready_mech() -> void:
	_mech.dazed = 0.0
	_mech.clear_attack()
	_mech.set("_hit_cd", 0.0)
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


## O que era da torre saiu do mapa.
func _swept(when: String) -> void:
	for n in get_first_node_in_group("world").get_children():
		if n.is_queued_for_deletion():
			continue
		_check(not str(n.name).begins_with("BellMarks"), "%s: sobrou %s" % [when, n.name])
	_check(_ev.marks == null and not _ev.playing() and _ev.chime.w_at.is_empty(), "%s: os sinos do mapa ainda tocam" % when)


## O chão da arena é um só, dá a volta em cada sino e o corpo alcança todos.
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
	var ch: Variant = _mech.chime
	_check(int(ch.size()) == 6, "seis sinos: %d" % ch.size())
	for i: int in ch.size():
		_check(ArenaGrid.blocks(ch.foot[i], 4.0), "o sino %d é sólido" % i)
		for d: Vector2 in [Vector2(0, 46), Vector2(0, -58), Vector2(64, -6), Vector2(-64, -6)]:
			_check(not ArenaGrid.blocks(ch.foot[i] + d, 12.0), "o sino %d não se alcança por %s" % [i, d])
		var links := 0
		for k: int in ch.size():
			links += 1 if k != i and ch.foot[i].distance_to(ch.foot[k]) <= ch.reach else 0
		_check(links == 2, "o sino %d acorda os dois vizinhos: %d" % [i, links])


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
	_check(get_nodes_in_group("bell_song").is_empty(), "nada sobra depois da partida")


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
	_check(_ev != null and _ev.is_in_group("bell_song"), "o evento do mapa são os sinos")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	_check(is_equal_approx(float(_run.get("run_s")), 600.0), "10 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## A torre em passos de 16 px: fechada, cada andar é um lugar só e não se passa; aberta, tudo é um lugar só. Todo sino (e baú) tem um
## lugar livre ao lado, de onde o corpo o alcança.
func _routes() -> void:
	for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
		for part in 4: # 0 a 2: o andar com as portas fechadas; 3: a torre inteira aberta
			BellLayout.open = PackedByteArray([1, 1]) if part == 3 else PackedByteArray([0, 0])
			var free := {}
			var a := BellLayout.AREA if part == 3 else BellLayout.FLOORS[part]
			for y in range(a.position.y * 2, a.end.y * 2):
				for x in range(a.position.x * 2, a.end.x * 2):
					if _open((Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0, r):
						free[Vector2i(x, y)] = true
			var from := Vector2i(((START if part in [0, 3] else BellLayout.foot([0, 13, 18][part]) + Vector2(0, 90)) / 16.0).floor())
			_check(free.has(from), "a chegada da parte %d está livre" % part)
			var seen := _flood(free, from, "parte %d, raio %s" % [part, r])
			print("parte %d, raio %d: %d lugares, um lugar só" % [part, r, seen.size()])
			for i in BellLayout.BELLS.size():
				if part < 3 and BellLayout.floor_at(BellLayout.foot(i).y) != part:
					continue
				for side: Vector2 in [Vector2(0, 40), Vector2(0, -44)]:
					_check(seen.has(Vector2i(((BellLayout.foot(i) + side) / 16.0).floor())), "sino %d sem lugar em %s" % [i, side])
			for c in BellLayout.CHEST:
				if part == 3:
					_check(seen.keys().any(func(t: Vector2i) -> bool: return ((Vector2(t) + Vector2(0.5, 0.5)) * 16.0).distance_to(c) < 40.0), "baú %s fora de alcance" % c)
	BellLayout.open = PackedByteArray([0, 0])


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
		var t := BellLayout.tile_of(p + q)
		if BellLayout.tile(t.x, t.y) != BellLayout.Gen.FLOOR:
			return false
	return not _solid(p, r)


func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in BellArt.PLACED:
		if spot.z < BellArt.LOW and _on(p, r, Vector2(spot.x, spot.y), spot.z):
			return true
	for b in BellLayout.BELLS:
		if _on(p, r, Vector2(b.x, b.y), BellArt.bell_piece(b.z)):
			return true
	return false


func _on(p: Vector2, r: float, at: Vector2, piece: int) -> bool:
	if absf(p.x - at.x) > 130.0 or absf(p.y - at.y) > 90.0:
		return false
	for b in BellArt.BASES:
		if int(b.x) == piece and p.distance_to(at + Vector2(b.y, BellArt.BASE_Y)) < b.z + r:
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


func _woken() -> int:
	return int(load("res://scripts/bell_song.gd").get("woken"))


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
		printerr("check_bell_tower: FALHOU ", _fail)
		quit(1)
	else:
		print("check_bell_tower: OK", " --fall" if _fall else "")
		quit(0)
	return true
