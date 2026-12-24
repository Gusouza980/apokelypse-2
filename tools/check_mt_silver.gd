extends SceneTree

## Monte Prateado e o Red (plano docs/plans/2026-12-24-johto.md, J15).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_mt_silver.gd [-- --fall]
## Subida: cada trecho é um lugar só, da porta do sul à do norte; a colisão é a da planta; o rastro fechado solta a placa, fere quem
## está em cima e nunca o jogador, e a rocha não guarda pegada até a neve voltar; o que cai avisa, fere quem fica e poupa quem sai;
## pinheiro laçado e estalactite chamada só ferem a horda; a rajada apaga o rastro; a avalanche fere na faixa e poupa a rocha à mostra;
## acampamento sem horda, uma oferta só, sem volta; a nevasca leva o atrasado; o cume começa o final.
## Final: entrada inteira (com --fall, pulada); equipe do regions.json; todo golpe fere quem fica e tem saída a pé; a mecânica contra
## cada um; a tempestade cai com duas placas; respiro entre eles; o Pikachu usa tudo sozinho; vitória grava e limpa. `--fall`: derrota.

const SITE := "mt_silver"
const HP_SUM := 264000.0

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## SilverClimb; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant ## HordeSystem
var _battle: Node
var _mech: Variant
var _m: Variant ## constantes de arena_silver.gd
var _step := 0
var _wait := 0
var _fail := ""
var _fall := false
var _n := 0
var _k := 0
var _hits := 0
var _x := 0.0
var _member := 0
var _safe := Vector2.INF
var _beats: PackedStringArray


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _wait > 9000:
		_check(false, "preso neste passo (Pokémon %d, golpe %d, volta %d)" % [_member, _n, _k])
	if _fail != "":
		return _finish()
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if paused and _wait % 10 == 0 and _run != null and is_instance_valid(_run): # quem cai deixa objeto: fica com os que tem
		for ui in root.find_children("*", "", true, false):
			if ui.has_method("bind_held") and ui.has_method("cancel") and bool(ui.call("is_open")):
				ui.call("cancel")
	return _final() if _step >= 30 else _climb()


# ---------------------------------------------------------------- subida

func _climb() -> bool:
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
			if _wait < 8:
				return false
			_boot()
			if _fall:
				_enter_summit()
				_jump(30)
				return false
			if OS.get_cmdline_user_args().has("--tour"): # só o final, listando os acertos de cada golpe
				_enter_summit()
				_jump(30)
				return false
			_routes()
			_next()
		2: # peça por peça: a colisão do jogo é a da planta
			var all := SilverArt.all()
			if _k >= all.size():
				_k = 0
				_next()
				return false
			var spot := all[_k]
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d): jogo %s, vizinhas %s" % [p, spot.z, Obstacles.relief.blocks(p, 12.0), SilverArt.all().filter(func(q: Vector3i) -> bool: return Vector2(q.x, q.y).distance_to(p) < 130.0)])
			_k += 1
		3: # rastro fechado
			var c := Vector2(0, 40)
			if _wait == 1:
				_calm(0)
				_put(c + Vector2(110, 0))
				_player.set("dev_god", false)
				_player.set("max_hp", 1.0e5)
				_player.set("hp", 5.0e4)
				for at: Vector2 in [c, c + Vector2(420, 0)]:
					_foe(at)
				for i in 2:
					_horde.max_hp[i] = 1.0e6
					_horde.hp[i] = 1.0e6
				_n = _ev.slides
			_pin(0, c)
			_pin(1, c + Vector2(420, 0))
			_player.set("_hurt_cd", 9.0)
			if _wait < 160:
				_player.global_position = c + Vector2.from_angle(minf(_wait / 120.0, 1.02) * TAU) * 110.0
			if _wait == 100:
				_check(_ev.field.closed_n == 0 and _ev.field.pts.size() > 20 and _ev.field.goal >= 0, "rastro aberto, com o alvo de fechar à vista")
			if _wait == 160:
				_check(_ev.slides == _n + 1, "fechar solta uma placa: %d" % _ev.slides)
				_check(_horde.hp[0] < 0.5e6 and _horde.hp[1] == 1.0e6, "a placa fere quem está em cima (%s) e só (%s)" % [_horde.hp[0], _horde.hp[1]])
				_check(float(_player.get("hp")) > 5.05e4, "a placa cura um pouco e nunca fere: %s" % _player.get("hp"))
				_check(_ev.field.snow.bare(c) and not _ev.field.snow.bare(c + Vector2(420, 0)), "a rocha aparece só ali")
				_player.global_position = c
				_ev.field.wipe()
			if _wait > 160 and _wait < 260:
				_player.global_position = c + Vector2.from_angle(_wait * 0.1) * 50.0
				_check(_ev.field.pts.is_empty(), "na rocha não há pegada")
			if _wait == 160 + 60 * 18:
				_check(not _ev.field.snow.bare(c), "a neve volta")
				_next()
		4: # o que cai na mata e na gruta: aviso, dano em quem fica, folga em quem sai
			var s := _k / 2
			if _wait == 1:
				_calm(s)
				_put(_spot_in(s))
				_player.set("hp", 1.0e5)
				_ev._drop_cd = 0.0
				_n = _ev.hits
				if s == 0: # perto de um pinheiro
					var pines := SilverArt.pines()
					_put(pines[pines.size() / 2] + Vector2(150, 60))
				_x = 0.0
			_player.set("_hurt_cd", 0.0)
			_player.set("shield_t", 0.0)
			if _wait == 4:
				_check(_ev.drop_at.size() == (1 if s == 0 else 3), "trecho %d: cai alguma coisa (%d)" % [s, _ev.drop_at.size()])
				_check(_ev.drop_t[0] > 0.9, "aviso de pelo menos 0,9 s: %s" % _ev.drop_t[0])
				_ev._drop_cd = 1.0e9
				_safe = _ev.drop_at[0]
			if _wait >= 4:
				if _k % 2 == 0:
					_player.global_position = _safe
				else:
					_player.global_position = _safe + Vector2(0, 1) * minf(130.0, (_wait - 4) * float(_player.call("speed_now")) / 60.0)
			if _wait < 120:
				return false
			_check((_ev.hits > _n) == (_k % 2 == 0), "trecho %d, volta %d: %d acertos" % [s, _k % 2, _ev.hits - _n])
			_k += 1
			_wait = 0
			if _k == 4:
				_k = 0
				_next()
		5: # laçar o pinheiro e chamar a estalactite: só a horda sente
			if _wait == 1:
				_calm(_k)
				var pines := SilverArt.pines()
				_safe = pines[pines.size() / 2] if _k == 0 else _spot_in(1)
				_put(_safe + Vector2(0, 150))
				_player.set("hp", 1.0e5)
				_foe(_safe + Vector2(0, 40))
				_horde.max_hp[0] = 1.0e6
				_horde.hp[0] = 1.0e6
				_n = _ev.hits
				_ev.field.slab = PackedVector2Array([_safe + Vector2(-120, -100), _safe + Vector2(120, -100), _safe + Vector2(120, 110), _safe + Vector2(-120, 110)])
				_ev.field.slab_t = 0.05
			_pin(0, _safe + Vector2(0, 40))
			if _wait == 20:
				_check(_ev.drop_at.size() >= 1 and not _ev.drop_harm.has(1), "a placa derruba o que está em cima, sem ferir o jogador")
			if _wait < 100:
				return false
			_check(_horde.hp[0] < 0.45e6 and _ev.hits == _n, "placa e queda somam na horda: %s" % _horde.hp[0])
			_k += 1
			_wait = 0
			if _k == 2:
				_k = 0
				_next()
		6: # rajada apaga; avalanche: na faixa fere, na rocha não, fora não
			var at := _spot_in(2)
			if _wait == 1:
				_calm(2)
				_put(at)
				_player.set("hp", 1.0e5)
				_ev._gust_cd = 0.0
			if _wait < 100:
				_player.global_position = at + Vector2(_wait * 2.0, 0)
			if _wait == 60:
				_check(_ev.gust_warn > 0.0 and _ev.field.pts.size() > 4, "a rajada avisa antes de apagar")
			if _wait == 180:
				_check(_ev.gusts == 1 and _ev.field.pts.is_empty(), "a rajada apaga o rastro")
				_ev._gust_cd = 1.0e9
				_ev.gust_t = 0.0
			if _wait >= 200:
				var f := (_wait - 200) % 320
				var turn := (_wait - 200) / 320
				_player.set("_hurt_cd", 0.0)
				_player.set("shield_t", 0.0)
				if f == 0:
					_ev.stage_t = 1.0
					_n = _ev.hits
					_horde.clear()
					_foe(at + Vector2(50, 20))
					_horde.max_hp[0] = 1.0e6
					_horde.hp[0] = 1.0e6
					_player.global_position = at
					_ev.call("begin_avalanche", at)
					_check(_ev.lane_warn >= 2.0, "a avalanche avisa por 2 s ou mais")
					if turn == 1:
						_ev.field.snow.open_disc(at, 60.0, 20.0)
				_pin(0, at + Vector2(50 if turn != 1 else 90, 20))
				_player.global_position = at + Vector2(minf(150.0, f * float(_player.call("speed_now")) / 60.0) if turn == 2 else 0.0, 0)
				if f == 300:
					_check(_ev.aval_n == turn + 1 and _ev.lane_y == INF, "a avalanche passa inteira")
					_check((_ev.hits > _n) == (turn == 0), "avalanche, volta %d: %d acertos" % [turn, _ev.hits - _n])
					_check(_horde.count == 0 or _horde.hp[0] < 0.5e6, "a avalanche leva a horda: %s" % (_horde.hp[0] if _horde.count > 0 else 0.0))
					if turn == 1:
						_ev.field.snow.fill()
					if turn == 2:
						_next()
		7: # acampamento: abre na hora, sem horda, uma oferta, sem volta
			if _wait == 1:
				_calm(0)
				_put(Vector2(0, -760))
				_time(250.0)
			if _wait == 20:
				_check(_ev.camp == 0 and not SilverLayout.inside(SilverLayout.door_px(0, false)), "fechado antes da hora")
				_time(263.0)
			if _wait == 40:
				_check(_ev.camp == 1 and SilverLayout.inside(SilverLayout.door_px(0, false)), "a passagem abre")
				_foe(Vector2(100, -700))
				_x = float(_ev.call("deadline"))
				_check(_x > 60.0, "dá tempo de chegar: %s s" % _x)
				_put(SilverLayout.camp_px(0) + Vector2(0, 100))
			if _wait == 50:
				_check(_ev.camp == 2 and _horde.count == 0 and get_nodes_in_group("gym_fight").has(_ev), "dentro não há horda")
				_check(_ev.offers.size() == 3, "três ofertas")
				_check(not SilverLayout.inside(SilverLayout.door_px(0, false)), "a neve fecha atrás")
				_x = float(_player.get("gate_perks")["atk"]) if _player.get("gate_perks") is Dictionary else 0.0
				_player.global_position = _ev.offer_at[1] + Vector2(0, 8)
			if _wait == 130:
				_check(_ev.camp == 3 and _ev.picked == ["claw"], "fica com uma: %s" % [_ev.picked])
				_check(SilverLayout.inside(SilverLayout.door_px(0, true)), "a passagem do norte abre")
				_put(Vector2(0, float(SilverLayout.top(0) - SilverLayout.BAND) * 32.0 - 60.0))
			if _wait < 150:
				return false
			_check(SilverLayout.stage == 1 and _ev.camp == 0 and not get_nodes_in_group("gym_fight").has(_ev), "a gruta começa")
			_check(not SilverLayout.inside(SilverLayout.camp_px(0)) and not SilverLayout.inside(Vector2(0, 40)), "não há volta")
			_check(SilverLayout.inside(_player.global_position), "e o jogador está em chão")
			_next()
		8: # quem se atrasa a nevasca leva
			if _wait == 1:
				_put(_spot_in(1))
				_player.set("dev_god", false)
				_player.set("hp", float(_player.get("max_hp")))
				_player.set("_hurt_cd", 0.0)
				_player.set("shield_t", 0.0)
				_time(600.0)
			if _wait == 10:
				_time(641.0)
			if _wait == 90:
				_player.set("dev_god", true)
				_check(_ev.swept == 1 and SilverLayout.camp_at(_player.global_position) == 1, "a nevasca leva ao acampamento: %s" % _player.global_position)
				_check(float(_player.get("hp")) < float(_player.get("max_hp")), "e custa vida")
			if _wait == 100:
				_ev._camp_t = 100.0 # parado: a primeira oferta vale sozinha, e depois a nevasca empurra
			if _wait == 110:
				_check(_ev.camp == 3 and _ev.picked.size() == 2, "a oferta vale sozinha")
				_ev._camp_t = 100.0
			if _wait < 220:
				return false
			_check(SilverLayout.stage == 2 and SilverLayout.inside(_player.global_position), "a nevasca empurra para a encosta")
			_next()
		9: # cume: silêncio, e andar até o meio chama o Red
			if _wait == 1:
				_enter_summit()
			if _wait == 30:
				_check(_run.get_node_or_null("Gym") == null and _horde.count == 0, "o cume é vazio")
				_put(Vector2(0, -7300))
			if _wait > 30 and _run.get_node_or_null("Gym") != null:
				_jump(30)
			_check(_wait < 200, "o Red não aparece")
	return false


## Já no cume, na boca do sul.
func _enter_summit() -> void:
	_ev.camp = 0
	_time(880.0)
	_ev.call("_climb", 2)
	_put(Vector2(0, -6640))


func _calm(s: int) -> void:
	SilverLayout.buried = SilverLayout.NEVER
	_ev.camp = 0
	_ev.call("_clear_danger")
	_ev.field.wipe()
	_ev.field.slab_t = -9.0
	_ev.field.closed_n = 0
	_ev.field.snow.fill()
	_ev.call("_set_stage", s)
	_ev._drop_cd = 1.0e9
	_ev._gust_cd = 1.0e9
	_ev._aval_cd = 1.0e9
	_horde.clear()
	_time(70.0)


func _pin(i: int, at: Vector2) -> void:
	if _horde.count > i:
		_horde.pos[i] = at


## Chão livre perto do meio do trecho.
func _spot_in(s: int) -> Vector2:
	var c := Vector2(SilverLayout.STAGES[s].get_center()) * 32.0
	for r in range(0, 900, 40):
		for a in 12:
			var p := c + Vector2.from_angle(a * TAU / 12.0) * r
			var ok := true
			for k in 12:
				for d: float in [70.0, 150.0]:
					ok = ok and _open(p + Vector2.from_angle(k * TAU / 12.0) * d, 14.0)
			for q in SilverArt.all():
				ok = ok and (q.z != SilverArt.Piece.BALD or p.distance_to(Vector2(q.x, q.y)) > 260.0)
			if ok:
				return p
	return c


## Cada trecho em passos de 16 px, contando as peças: tudo se alcança a partir da porta do sul, para o jogador e para a horda.
func _routes() -> void:
	SilverLayout.south.fill(1)
	SilverLayout.north.fill(1)
	for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
		var free := {}
		for y in range(-240 * 2, 28 * 2):
			for x in range(-48 * 2, 48 * 2):
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0
				if _open(p, r):
					free[Vector2i(x, y)] = true
		var from := Vector2i(0, 5)
		_check(free.has(from), "a largada está livre")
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
				where += " %s" % (t * 16) if lost < 8 else ""
		print("rotas, raio %.0f: %d casas, %d soltas" % [r, free.size(), lost])
		_check(lost == 0, "raio %s: %d lugares fechados%s" % [r, lost, where])
		_check(seen.has(Vector2i(0, -430)), "do pé ao cume")
	SilverLayout.south.fill(0)
	SilverLayout.north.fill(0)


func _open(p: Vector2, r: float) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if not SilverLayout.inside(p + q):
			return false
	return not _solid(p, r)


func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in SilverArt.all():
		if spot.z >= SilverArt.LOW or absf(p.y - spot.y) > 60.0 or absf(p.x - spot.x) > 130.0:
			continue
		for b in SilverArt.bases():
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + SilverArt.BASE_Y)) < b.z + r:
				return true
	return false


# ---------------------------------------------------------------- final

func _final() -> bool:
	match _step:
		30:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null:
				_put(Vector2(0, -7300))
				return false
			if str(_battle.get("phase")) == "intro":
				var ui := _battle.call("intro") as Node
				_x += 1.0
				if _x == 2.0:
					_n = int(_player.get("hp"))
				if _fall and _x == 60.0:
					ui.call("skip")
				_beats = ui.get("beats")
				_check(_x < 600.0, "a entrada não termina")
				return false
			if _body() == null:
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			_m = load("res://scripts/arena_silver.gd")
			print("entrada: %.1f s %s" % [_x / 60.0, _beats])
			_check(_beats.has("end") and (_fall or Array(_beats) == ["tracks", "hush", "ear", "turn", "dots", "name", "back", "end"]), "entrada: %s" % _beats)
			_check(_x < 480.0 and int(_player.get("hp")) >= _n, "curta e sem ferir")
			var cam := _player.get_node("Camera") as Camera2D
			_check(not cam.top_level and cam.position == Vector2.ZERO, "a câmera volta ao jogador")
			_check(int(_mech.what) == 0 and float(_brain().get("_rest")) > 0.4, "o controle volta antes do primeiro golpe: %s" % _brain().get("_rest"))
			_swept("no final")
			for g in ["chest", "altar", "trap", "spring"]:
				_check(get_nodes_in_group(g).filter(func(c: Node) -> bool: return (c as Node2D).is_visible_in_tree() and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem %s" % g)
			var team := Gyms.legend_of(SITE).team
			var dexes: Array[int] = []
			var sum := 0.0
			for m in team:
				dexes.append(m.dex)
				sum += m.hp
			_check(PackedInt32Array(dexes) == Regions.site(SITE).team, "equipe da luta %s, no mapa %s" % [dexes, Regions.site(SITE).team])
			_check(is_equal_approx(sum, HP_SUM), "vida da equipe: %s" % sum)
			_quiet()
			if _fall:
				_player.set("dev_god", false)
				_jump(50)
				return false
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_n = 0
			_k = 0
			_x = 0.0
			_member = 0
			_next()
		31: # cada golpe duas vezes (fica; sai), e a mecânica contra cada um
			var kit := Gyms.legend_of(SITE).team[_member].kit
			if int(_battle.get("index")) != _member or _body() == null:
				_wait = 0
				_x += 1.0
				_check(_x < 900.0, "o próximo da equipe não entra")
				return false
			if _x > 0.0 and _member > 0:
				_check(_x > 250.0, "respiro entre um e outro: %.1f s" % (_x / 60.0))
				_check(_mech.rests == _member, "a pausa cura")
			_x = 0.0
			if _n < kit.size():
				return _probe(kit[_n])
			if not _against():
				return false
			_n = 0
			_k = 0
			if _member == 5:
				_next()
				return false
			_member += 1
			_fell()
			_wait = 0
		32: # sozinho, o Pikachu usa tudo
			_player.set("dev_god", true)
			if _wait == 5:
				_mech.call("clear_attack")
				_mech.firm = 0.0
				_brain().call("halt")
				_brain().set("_rest", 1.0)
				_body().set("hp", float(_body().get("max_hp")) * 0.2)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 240.0
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[5].kit
			if _wait < 12 or (_wait < 8000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("Pikachu: todos os golpes em %.0f s %s" % [_wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_mech.call("clear_attack")
			_cast("thunder-loop") # cai com um golpe em curso
			_fell()
			_next()
		33:
			if not bool(_run.get("won")):
				_check(_wait < 500, "a queda do Pikachu vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.get("what")) == 0 and _mech.bud.is_empty(), "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_scene.free()
			_check(get_nodes_in_group("silver_climb").is_empty(), "nada sobra depois da partida")
			return _finish()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_cast("body-slam")
			if _wait == 20:
				_player.call("hurt", 1.0e9, "check")
			if _wait < 160:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			_swept("na derrota")
			paused = false
			_scene.free()
			_check(get_nodes_in_group("silver_climb").is_empty(), "nada sobra depois da derrota")
			return _finish()
	return false


## A placa contra o Pokémon da vez. true quando acaba.
func _against() -> bool:
	var body := _body()
	var c := _center() + Vector2(0, 40)
	_player.set("dev_god", true)
	if _wait == 1:
		_ready_mech()
		_mech.roots = 2 if _member == _m.VENUSAUR else 0
		body.set("hp", body.get("max_hp"))
		_hits = _mech.opens
		_x = 0.0
		_cast(["rest", "surf", "solar-beam", "twin-jets", "flame-sweep", "summit-storm"][_member])
	if _member != _m.PIKACHU and _member != _m.CHARIZARD and _wait < 60:
		body.global_position = c
	match _member:
		_m.SNORLAX: # acorda
			if _wait == 100:
				_ring(body)
			if _wait < 110:
				return false
			_check(_mech.wakes == 1 and _mech.what == 0 and bool(_brain().call("exposed")), "a placa acorda o Snorlax e o expõe")
			_check(float(body.get("taken_k")) > 1.2, "exposto: %s" % body.get("taken_k"))
			_ring(body, 0.0)
			_check(_mech.opens == _hits + 1, "firme: outra placa não o expõe de novo")
		_m.LAPRAS:
			if _wait == 30:
				_ring(body)
			if _wait < 40:
				return false
			_check(_mech.opens == _hits + 1 and _mech.what == 0 and _mech.shot.is_empty(), "a placa corta a onda")
		_m.VENUSAUR: # carregando: cai direto; fora disso, raízes primeiro
			if _wait == 40:
				_ring(body)
			if _wait == 50:
				_check(_mech.opens == _hits + 1 and _mech.what == 0, "juntando sol, a placa o derruba")
				_mech.firm = 0.0
				_brain().call("halt")
				_brain().set("_rest", 1.0e9)
				_ring(body)
			if _wait == 60:
				_check(_mech.opens == _hits + 1 and _mech.cuts == 1 and _mech.roots == 1, "a primeira placa arranca raízes")
				_mech.call("clear_attack")
				_mech.bud.append(body.global_position)
				_mech.bud_t.append(9.0)
				_mech.roots = 0
				_brain().call("halt")
				_brain().set("_rest", 1.0e9)
				_ring(body)
			if _wait < 70:
				return false
			_check(_mech.opens == _hits + 2 and _mech.bud.is_empty(), "sem raízes ele cai, e o broto some: %d" % (_mech.opens - _hits))
		_m.BLASTOISE:
			if _wait == 20:
				_check(is_equal_approx(float(body.get("taken_k")), 0.6), "o casco segura o dano: %s" % body.get("taken_k"))
				_ring(body)
			if _wait < 30:
				return false
			_check(_mech.opens == _hits + 1 and float(body.get("taken_k")) > 1.2, "virado de costas, o dano entra: %s" % body.get("taken_k"))
		_m.CHARIZARD: # no ar passa por baixo; depois do mergulho, pega
			if _wait == 20:
				_n = 99
				_x = _mech.missed
				_ring(body)
			if _wait == 30:
				_check(_mech.missed == int(_x) + 1 and _mech.opens == _hits, "no ar a placa passa por baixo")
				_mech.call("clear_attack")
				_brain().call("halt")
				_brain().call("_kit_start", 0)
			if _wait == 30 + 135:
				_check(not _mech.aloft and bool(_brain().call("exposed")), "depois do mergulho ele fica no chão, Exposto")
				_ring(body)
			if _wait < 175:
				return false
			_check(_mech.opens == _hits + 1, "no chão a placa o pega")
		_m.PIKACHU: # tempestade: rocha aterra, duas placas acabam
			if _wait == 100:
				_mech.field.snow.open_disc(_player.global_position, 90.0, 30.0)
				_mech.grounded_n = 0
				_k = _mech.hits
			if _wait >= 100 and _wait < 330:
				_player.set("dev_god", false)
				_mech._hit_cd = 0.0
				_player.global_position = c + Vector2(0, 260)
				if _wait == 101:
					_mech.field.snow.open_disc(_player.global_position, 90.0, 30.0)
			if _wait == 330:
				_check(_mech.grounded_n > 0 and _mech.hits == _k, "na rocha o raio se perde: %d aterrados, %d acertos" % [_mech.grounded_n, _mech.hits - _k])
				_check(body.global_position.distance_to(_center()) < 4.0 and _mech.need == 2, "no meio, faltam 2")
				_ring(body)
			if _wait == 345:
				_check(_mech.need == 1 and _mech.what != 0, "a primeira não basta")
				_ring(body)
			if _wait < 360:
				return false
			_check(_mech.opens == _hits + 1 and _mech.what == 0 and bool(_brain().call("exposed")), "a segunda acaba com a tempestade")
	_quiet()
	return true


## Placa em volta do corpo, a soltar no próximo passo.
func _ring(body: Node2D, half := 90.0) -> void:
	var p := body.global_position
	var h := half if half > 0.0 else 90.0
	_mech.field.slab = PackedVector2Array([p + Vector2(-h, -h), p + Vector2(h, -h), p + Vector2(h, h), p + Vector2(-h, h)])
	_mech.field.slab_t = 0.01
	if half <= 0.0:
		_mech.call("_slab", _battle, body)


func _probe(mv: Gyms.Move) -> bool:
	var body := _body()
	var home := _center() + Vector2(-190, 60)
	var spot := _center() + Vector2(60, 150)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	if _wait == 1:
		_ready_mech()
		_player.set("dev_god", false)
		body.global_position = home
		_player.global_position = spot
		_hits = int(_mech.get("hits"))
		_mech.field.pts.clear()
		_mech.field.born.clear()
		for k in 26: # rastro para o Raio nas Pegadas
			_mech.field.pts.append(spot + Vector2(-15.0 * (25 - k), 0))
			_mech.field.born.append(_mech.field.now)
		_cast(mv.id)
		_check(int(_mech.get("what")) != 0, "%s não saiu" % mv.id)
		_check(float(_mech.get("tele")) >= 0.75, "%s: aviso curto" % mv.id)
		_safe = _exit(spot)
		_check(_safe != Vector2.INF, "%s: sem saída" % mv.id)
	var what := int(_mech.get("what"))
	if what != 0:
		var t := float(_mech.get("t"))
		if t < float(_mech.get("tele")) - 0.05:
			_check(int(_mech.get("hits")) == _hits, "%s fere no aviso" % mv.id)
		_player.global_position = _danger(mv.id, spot) if _k == 0 else _dodge()
		return false
	if mv.id == "leech-seed" and _wait < 260 and _k == 0:
		if not _mech.bud.is_empty():
			_player.global_position = _mech.bud[0]
		return false
	var got := int(_mech.get("hits")) - _hits
	if _k == 0:
		_check(got > 0, "%s não fere quem fica (%s)" % [mv.id, _player.global_position - _center()])
	else:
		print("%s: %d acerto(s) em quem sai" % [mv.id, got])
		if OS.get_cmdline_user_args().has("--tour"):
			got = 0
		_check(got == 0, "%s fere na saída (%s do centro)" % [mv.id, _player.global_position - _center()])
	_k = 1 - _k
	_n += 1 if _k == 0 else 0
	_wait = 0
	_mech.bud.clear()
	_mech.bud_t.clear()
	return false


func _danger(id: String, spot: Vector2) -> Vector2:
	match id:
		"gulp":
			return _mech.spot[0]
		"rest", "lapras-song", "surf":
			return _mech.shot[0] + _mech.shot_v[0] * 0.02 if not _mech.shot.is_empty() else spot
		"twin-jets":
			return _mech.line_a[0].lerp(_mech.line_b[0], 0.3)
		"flame-sweep", "solar-beam":
			return (_mech.at as Vector2) + (_mech.call("beam_dir") as Vector2) * 200.0
		"volt-tackle", "shell-spin":
			return _mech.path[1] if _mech.path.size() > 1 else spot
		"ice-spires", "geysers", "fire-ring", "summit-storm":
			return _mech.spot[0] if not _mech.spot.is_empty() else spot
		"body-slam", "sky-dive", "iron-tail":
			return _mech.spot[-1] if not _mech.spot.is_empty() else spot
	return spot


## Saída a cada instante, no passo de quem anda: rumo ao ponto livre mais perto.
func _dodge() -> Vector2:
	var here := _player.global_position
	if _clearance(here) < 8.0 or _safe.distance_to(here) > 4.0:
		var q := _exit(here)
		if q != Vector2.INF:
			_safe = q
	return here.move_toward(_safe, float(_player.call("speed_now")) / 60.0)


func _exit(from: Vector2) -> Vector2:
	for r in range(0, 420, 10):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) < 540.0 and _clearance(p) > 10.0:
				return p
	return Vector2.INF


## Folga até o que o golpe desenha e ainda vai ferir.
func _clearance(p: Vector2) -> float:
	var room := 12.0 * 0.6
	var best := INF
	var t: float = _mech.t
	var soon := INF
	for i in _mech.spot.size():
		if _mech.spot_done[i] == 0:
			soon = minf(soon, _mech.spot_t[i])
	for i in _mech.spot.size():
		if (_mech.spot_done[i] == 0 and _mech.spot_t[i] < soon + 0.6) or _mech.spot_stay[i] > 0.0:
			if _mech.spot_kind[i] == _m.BOLT and _mech.field.snow.bare(_mech.spot[i]):
				continue
			best = minf(best, p.distance_to(_mech.spot[i]) - _mech.spot_r[i] - room)
	for i in _mech.shot.size():
		var wall: bool = _mech.shot_kind[i] == _m.CREST # a onda se lê de longe
		if _mech.shot_t[i] - t > (1.0 if wall else 0.5):
			continue
		var ahead: float = (1.6 if wall else 0.9) + maxf(0.0, _mech.shot_t[i] - t)
		var a: Vector2 = _mech.shot[i]
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, a + _mech.shot_v[i] * ahead).distance_to(p) - _mech.shot_r[i] - room)
	for i in _mech.line_a.size():
		if t < _mech.line_t[i] + _mech.line_s[i] and _mech.line_t[i] - t < 1.0:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.line_a[i], _mech.line_b[i]).distance_to(p) - _mech.width * 0.5 - room)
	for i in range(int(_mech.path_i), _mech.path.size() - 1):
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.path[i], _mech.path[i + 1]).distance_to(p) - _mech.width * 0.5 - room)
	match int(_mech.what):
		_m.GULP:
			best = minf(best, p.distance_to(_mech.at) - _mech.size)
		_m.LOOP:
			best = minf(best, p.distance_to(_mech.at) - _mech.size - room)
		_m.SOLAR, _m.SWEEP: # o que falta varrer
			var left: float = 0.0 if int(_mech.what) == _m.SOLAR else signf(_mech._turn) * _mech._speed * clampf(1.0 - (t - _mech.tele) / _mech.act, 0.0, 1.0)
			for k in 24:
				var d := Vector2.from_angle(_mech.spin + left * k / 23.0)
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.at + d * 40.0, _mech.at + d * _mech.size).distance_to(p) - _mech.width * 0.5 - room)
	return best


func _ready_mech() -> void:
	_mech.call("clear_attack")
	_mech.bud.clear()
	_mech.bud_t.clear()
	_mech.firm = 0.0
	_mech._hit_cd = 0.0
	_mech.field.wipe()
	_mech.field.slab_t = -9.0
	_mech.field.snow.fill()
	_quiet()


func _quiet() -> void:
	_brain().call("halt")
	_brain().set("_rest", 1.0e9)


func _cast(id: String) -> void:
	for mv in Gyms.legend_of(SITE).team[int(_battle.get("index"))].kit:
		if mv.id == id:
			_mech.call("cast_move", mv, _body(), mv.tele, 14.0, -1)


func _fell() -> void:
	_body().set("taken_k", 1.0)
	_body().set("hp", 1.0)
	_body().call("hurt", 1.0e9, "check")


## O que era da subida saiu do mapa.
func _swept(when: String) -> void:
	for n in get_first_node_in_group("world").get_children():
		if n.is_queued_for_deletion():
			continue
		for s in ["silver_marks", "silver_wind"]:
			_check(n.get_script() != load("res://scripts/%s.gd" % s), "%s: sobrou %s" % [when, s])
	_check(bool(_ev._stopped) and not _ev.playing() and _ev.drop_at.is_empty() and _ev.lane_y == INF, "%s: a subida ainda roda" % when)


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
	_check(_ev != null, "o evento do mapa é a subida")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	_check(is_equal_approx(float(_run.get("run_s")), 900.0), "15 minutos de subida: %s" % _run.get("run_s"))
	_time(70.0)


func _brain() -> Node:
	return _battle.get("brain")


func _body() -> Node2D:
	var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
	return b as Node2D if b != null and is_instance_valid(b) and str(_battle.get("phase")) == "fight" else null


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


func _foe(at: Vector2) -> void:
	_horde.call("spawn", 0, at)


func _put(at: Vector2) -> void:
	_player.global_position = at
	get_first_node_in_group("clearing_map").call("warp_to", at)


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
		printerr("check_mt_silver: FALHOU ", _fail)
		quit(1)
	else:
		print("check_mt_silver: OK", " --fall" if _fall else "")
		quit(0)
	return true
