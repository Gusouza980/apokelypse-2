extends SceneTree

## Ginásio de Mahogany (plano docs/plans/2026-12-24-johto.md, J11).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_mahogany_gym.gd [-- --fall]
## Casa: nenhuma rota se fecha, a colisão é a da planta; quem anda nunca gela; quem para passa pelos estágios no tempo certo e congela;
## andar com a casca feita, pelas teclas, a estoura e congela a horda no alcance, não fora dele; o calor derrete, cura e gasta a lenha; a
## poça congela com quem está nela e o fogo volta; a casca cheia parte os blocos com carga; aos 270 s os geradores estouram, a rajada
## avisa, apaga parte dos fogos e faz a casca crescer andando, sem congelar quem anda.
## Final: a casa sai do mapa; a equipe é a do regions.json, com a vida certa; cada golpe fere onde o desenho está e não na saída; o
## estouro expõe os três primeiros; o Mamoswine o ignora em piso seco, afunda no gelo fino e fica preso; todos os golpes saem sozinhos; a
## vitória grava e limpa. `--fall`: a derrota não grava.

const SITE := "mahogany_gym"
const START := Vector2(0, 40)
const HP_LO := 144000.0
const HP_HI := 152000.0

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## MahoganyCold; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant ## HordeSystem
var _m: Variant ## constantes de arena_mahogany.gd
var _battle: Node
var _mech: Node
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
var _x_at := Vector2.ZERO
var _all: Array[Vector3i] = []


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
	return _final() if _step >= 30 else _hall()


func _hall() -> bool:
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
				_time(479.5)
				_jump(30)
				return false
			_all = _pieces()
			_routes()
			_next()
		2: # peça por peça: a colisão do jogo é a da planta
			if _k >= _all.size():
				_k = 0
				_put(START)
				_next()
				return false
			var spot := _all[_k]
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_k += 1
		3: # quem anda, mesmo mudando de rumo, nunca gela
			var keys: Array[Key] = [KEY_D, KEY_S, KEY_A, KEY_W]
			if _wait <= 3: # vem do passo 2 parado
				_put(START)
				_ev.shell.call("drop")
				_ev.shell.rest = 0.0
			if _wait % 45 == 2:
				for k in keys:
					_key(k, false)
				_key(keys[(_wait / 45) % 4], true)
			if _wait > 4:
				_check(_ev.shell.stage == 0 and _ev.shell.cold < 0.3, "andando não se gela: %s" % _ev.shell.cold)
			if _wait == 400:
				for k in keys:
					_key(k, false)
				_ev.shell.call("drop")
				_ev.shell.rest = 0.0
				_put(START)
				_next()
		4: # parado: um estágio por vez, no tempo do JSON, e o congelamento
			if _wait == 1:
				_x = 0.0
				_check(_ev.shell.tough, "Fogo aguenta mais o frio")
				_ev.shell.tough = false # daqui em diante, os tempos de quem não é Fogo nem Gelo
				_player.set("dev_god", false)
				_player.set("max_hp", 1000.0)
				_player.set("hp", 1000.0)
			var s: int = _ev.shell.stage
			if s == _k + 1 and s < 4:
				_k = s
				var want := 1.05 * s
				_check(absf(_wait / 60.0 - want) < 0.12, "estágio %d aos %.2f s (esperado %.2f)" % [s, _wait / 60.0, want])
				_check(float(_player.get("hp")) >= 999.0, "gelar sem congelar não fere")
			if _wait == 305:
				_check(s == 4 and _ev.shell.freezes == 1, "congela depois de ~5 s parado: %d" % s)
				_check(absf(float(_player.get("hp")) - 920.0) < 25.0, "custa 8%% da vida: %s" % _player.get("hp"))
				_check(float(_player.get("daze_t")) > 0.5, "congelado não anda")
			if _wait == 395:
				_check(_ev.shell.stage == 0 and _ev.shell.rest > 1.5, "solta, com folga antes de gelar de novo")
				_player.set("dev_god", true)
				_k = 0
				_next()
		5: # a casca estoura ao andar: congela a horda no alcance e não a de fora
			if _wait == 1:
				_x_at = _far_spot()
				_put(_x_at)
				_ev.shell.call("drop")
				_ev.shell.rest = 0.0
			if _wait < 200:
				return false
			if _wait == 200:
				_check(_ev.shell.stage == 3, "casca cheia: %d" % _ev.shell.stage)
				for k in 6:
					_foe(_x_at + Vector2.from_angle(k) * 120.0)
				_foe(_x_at + Vector2(260, 0))
				_x = _horde.hp[6]
				_key(KEY_D, true)
			if _wait == 212:
				_key(KEY_D, false)
				_check(_ev.shell.sheds == 1 and _ev.shell.stage == 0, "andar estoura a casca")
				_check(_ev.frozen_n == 6, "congela só quem está no alcance: %d" % _ev.frozen_n)
				var held := 0
				for i: int in _horde.count:
					held += 1 if _horde.stun[i] > 1.5 else 0
				_check(held == 6, "bloco de gelo segura: %d de %d" % [held, _horde.count])
			if _wait == 380:
				_check(_ev.frost.iced == 0, "os blocos se partem sozinhos")
				_check(_ev.broken_n >= 6 or _horde.count <= 2, "e ferem ao partir: %d" % _ev.broken_n)
				_check(_horde.count >= 1, "quem estava longe segue vivo")
				_horde.call("clear")
				_next()
		6: # calor: derrete, cura, gasta a lenha; apagado, volta com o jogador perto
			var at := MahoganyLayout.hearth_px(9)
			if _wait == 1:
				_put(at + Vector2(0, 50))
				_ev.shell.cold = 2.9
				_ev.shell.stage = 2
				_player.set("dev_god", false)
				_player.set("hp", 500.0)
				_x = float(_player.get("hp"))
			_player.global_position = at + Vector2(0, 50)
			if _wait == 90:
				_check(_ev.shell.stage == 0, "o calor derrete a casca")
				_check(float(_player.get("hp")) > _x + 10.0, "e cura: %s" % _player.get("hp"))
			if _wait == 560:
				_check(_ev.out[9] <= 0.0 and _ev.fuel[9] < 1.5, "a lenha ainda dura")
			if _wait == 615:
				_check(_ev.out[9] > 0.0, "e acaba")
			if _wait == 680:
				_check(_ev.out[9] <= 0.0, "de perto o fogo volta")
				_player.set("dev_god", true)
				_next()
		7: # a poça congela com quem está nela, à custa do fogo
			var at := MahoganyLayout.hearth_px(0)
			if _wait == 1:
				_put(at + Vector2(0, 200))
				_n = _ev.frozen_n
				for k in 4:
					_foe(at + Vector2.from_angle(PI + 0.8 * k) * 80.0)
				_ev.call("shatter", _player.global_position, 3)
				_check(_ev.pools == 1 and _ev.out[0] > 0.0 and _ev.ice[0] > 0.9, "a poça ao alcance congela e o fogo apaga")
				_check(_ev.frozen_n == _n + 4, "com todos que estavam nela: %d" % (_ev.frozen_n - _n))
				_ev.call("shatter", _player.global_position, 3)
				_check(_ev.pools == 1, "poça apagada não vale de novo")
				_horde.call("clear")
				_n = 0
				_next()
		8: # blocos com carga: a casca do estágio 2 não parte, a cheia parte e abre o caminho
			var i := _k
			if i >= MahoganyLayout.LOOT.size():
				_k = 0
				_next()
				return false
			var at := MahoganyLayout.loot_px(i)
			var beside := at + Vector2(-signf(at.x) * 110.0, 20)
			if _wait == 1:
				_put(beside)
				_check(Obstacles.blocks(at + Vector2(0, -6), 10.0), "bloco %d é sólido" % i)
				_ev.call("shatter", beside, 2)
				_check((MahoganyLayout.opened >> i) & 1 == 0, "casca pela metade não parte o bloco")
				_ev.call("shatter", beside, 3)
				_check((MahoganyLayout.opened >> i) & 1 == 1, "a cheia parte o bloco %d" % i)
			if _wait == 30:
				if MahoganyLayout.LOOT[i].z == MahoganyLayout.CHEST:
					_check(not _ev.chests.is_empty(), "do bloco sai o baú")
				else:
					_check(not Obstacles.relief.blocks(at + Vector2(0, -6), 10.0), "o lugar do bloco %d fica livre" % i)
				_k += 1
				_wait = 0
		9: # virada: geradores, aviso, rajada
			if _wait == 1:
				_put(START)
				_check(not _ev.turned, "sem virada antes de 270 s")
				_time(270.1)
				_ev.shell.call("drop")
				for k in 10:
					_ev.call("light", k)
			if _wait == 5:
				_check(_ev.turned and MahoganyLayout.burst, "os geradores estouram")
			if _ev.gust == 1 and _k == 0:
				_k = _wait
				_check(_ev.frost.wind_k < 1.0, "primeiro o aviso")
			if _ev.gust == 2 and _n == 0:
				_n = _wait
				_check(_n - _k > 95, "aviso de %d quadros" % (_n - _k))
				var dark := 0
				for k in 10:
					dark += 1 if _ev.out[k] > 0.0 else 0
				_check(dark >= 3 and dark <= 5, "o vento apaga parte dos fogos: %d" % dark)
				_ev.shell.call("drop")
				_ev.shell.rest = 0.0
				_hits = _ev.shell.sheds
				_x = float(_ev.shell.freezes)
				_key(KEY_D, true)
			if _n > 0 and (_wait - _n) % 60 == 30: # vai e vem: nunca parado
				var right := (_wait - _n) / 60 % 2 == 1
				_key(KEY_A, not right)
				_key(KEY_D, right)
			if _n > 0 and _wait == _n + 290:
				_check(_ev.shell.sheds > _hits, "no vento a casca cresce andando e estoura sozinha")
				_check(_ev.shell.freezes == int(_x), "e nunca congela quem anda")
			if _n > 0 and _wait == _n + 320:
				_key(KEY_A, false)
				_key(KEY_D, false)
				_check(_ev.gust == 0, "a rajada passa")
				_ev.shell.cold = 2.5 # o final tem de limpar casca, rajada e blocos
				_ev.shell.stage = 2
				_ev.set("gust_t", 0.0)
				_foe(START + Vector2(60, 0))
				_ev.call("freeze_in", START, 200.0, 0.0)
				_n = 0
				_k = 0
				_time(479.5)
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
			_m = load("res://scripts/arena_mahogany.gd")
			_swept("no final")
			for g in ["chest", "altar"]:
				_check(get_nodes_in_group(g).filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem %s" % g)
			var dexes: Array[int] = []
			var sum := 0.0
			for m in Gyms.legend_of(SITE).team:
				dexes.append(m.dex)
				sum += m.hp
			_check(PackedInt32Array(dexes) == Regions.site(SITE).team, "equipe da luta %s, no mapa %s" % [dexes, Regions.site(SITE).team])
			_check(sum >= HP_LO and sum <= HP_HI, "vida da equipe: %s" % sum)
			_arena_routes()
			_quiet()
			if _fall:
				_player.set("dev_god", false)
				_jump(50)
				return false
			_n = 0
			_k = 0
			_member = 0
			_next()
		31: # cada golpe: fica onde fere, depois na saída
			var kit := Gyms.legend_of(SITE).team[_member].kit
			if int(_battle.get("index")) != _member or _body() == null:
				_wait = 0
				_x += 1.0
				_check(_x < 900.0, "o próximo da equipe não entra")
				return false
			_x = 0.0
			if _n < kit.size():
				return _probe(kit[_n])
			if _n == kit.size(): # o estouro da casca perto dele
				return _shed_at_boss()
			_n = 0
			_k = 0
			if _member == 3:
				_next()
				return false
			_member += 1
			_fell()
			_wait = 0
		32: # a investida dele cruza o gelo fino de um braseiro aceso: afunda; o estouro ali o prende
			var pit: Vector2 = (_mech.get("pit") as PackedVector2Array)[1]
			if _wait == 1:
				_n = int(_mech.get("sinks")) # a Investida do Piloswine já pode ter afundado antes
				_ready_mech()
				_player.set("dev_god", true)
				_body().global_position = pit + Vector2(-330, 40)
				_player.global_position = pit + Vector2(120, 62)
				_cast("mammoth-charge")
			_mech.get("shell").set("rest", 1.0)
			if _wait < 110:
				return false
			_check(int(_mech.get("sinks")) == _n + 1, "a investida afunda no gelo fino: %d" % _mech.get("sinks"))
			_check(bool(_brain().call("exposed")) and float(_mech.get("sunk")) > 0.5, "e ele fica Exposto")
			_check((_mech.get("out") as PackedFloat32Array)[1] > 0.0, "o braseiro apaga")
			_mech.call("shatter", _body().global_position + Vector2(90, 60), 3, _body(), _battle)
			_check(int(_mech.get("locks")) == 1 and float(_mech.get("sunk")) > 4.0, "o estouro o prende no gelo")
			_next()
		33:
			if _wait < 200:
				return false
			if _wait == 200:
				_check(bool(_brain().call("exposed")), "a janela presa passa de 3 s")
			if _wait < 330:
				return false
			_check(float(_mech.get("sunk")) <= 0.0 and not bool(_brain().call("exposed")), "e depois ele sai")
			_ready_mech()
			var pit: Vector2 = (_mech.get("pit") as PackedVector2Array)[1]
			_mech.call("put_out", 1)
			_body().global_position = pit + Vector2(-330, 40)
			_player.global_position = pit + Vector2(120, 62)
			_cast("mammoth-charge")
			_next()
		34: # em braseiro apagado o gelo aguenta
			_mech.get("shell").set("rest", 1.0)
			if _wait < 170:
				return false
			_check(int(_mech.get("sinks")) == _n + 1, "gelo grosso não cede")
			_quiet()
			_brain().set("_rest", 1.0)
			_body().set("hp", float(_body().get("max_hp")) * 0.3) # a coroa é da fúria
			_next()
		35: # o Mamoswine usa tudo sozinho
			_mech.get("shell").set("rest", 1.0)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 210.0
			_body().set("hp", float(_body().get("max_hp")) * 0.3)
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[3].kit
			if _wait < 12 or (_wait < 6000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("Mamoswine: todos os golpes em %.0f s %s" % [_wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_quiet()
			_mech.call("clear_attack")
			_mech.set("sunk", 0.0)
			_cast("avalanche") # cai com um golpe no ar
			_fell()
			_next()
		36:
			if not bool(_run.get("won")):
				_check(_wait < 500, "a queda do Mamoswine vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.get("what")) == 0 and _mech.get("shell").get("stage") == 0, "nenhum golpe nem casca em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_scene.free()
			_check(get_nodes_in_group("mahogany_cold").is_empty(), "nada sobra depois da partida")
			return _finish()
		50: # derrota no meio de um golpe, com a casca feita
			if _wait == 5:
				_cast("icicle-rain")
				_mech.get("shell").set("cold", 2.5)
				_mech.get("shell").set("stage", 2)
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
			_check(get_nodes_in_group("mahogany_cold").is_empty(), "nada sobra depois da derrota")
			return _finish()
	return false


## Um golpe duas vezes: na primeira o jogador fica no desenho, na segunda na saída mais perto. Conta os acertos da mecânica.
func _probe(mv: Gyms.Move) -> bool:
	var body := _body()
	var home := _center() + Vector2(-150, -120)
	var spot := _center() + Vector2(50, 50)
	_player.set("max_hp", 1.0e6) # a conta de vida se refaz sozinha entre um golpe e outro
	_player.set("hp", 1.0e6)
	_mech.get("shell").set("rest", 1.0)
	if _wait == 1:
		_ready_mech()
		_player.set("dev_god", false)
		body.global_position = home
		_player.global_position = spot
		_hits = int(_mech.get("hits"))
		_cast(mv.id)
		_check(int(_mech.get("what")) != 0, "%s não saiu" % mv.id)
		_check(float(_mech.get("tele")) >= 0.65, "%s: aviso curto" % mv.id)
		_check(mv.recover >= 0.9, "%s: sem janela de punição" % mv.id)
		if mv.id == "avalanche": # os vãos são sorteados: a coluna que desce perto do jogador é o lugar de quem fica
			var shot: PackedVector2Array = _mech.get("shot")
			var near := 0
			for i in shot.size():
				near = i if absf(shot[i].x - spot.x) < absf(shot[near].x - spot.x) else near
			_x = shot[near].x
			spot.x = _x
		_safe = _exit(spot)
		var walk := float(_player.call("speed_now")) * float(_mech.get("tele"))
		_check(_safe != Vector2.INF and _safe.distance_to(spot) < walk + 90.0, "%s: saída a %s px, dá para andar %s" % [mv.id, _safe.distance_to(spot), walk])
	if int(_mech.get("what")) != 0:
		if float(_mech.get("t")) < float(_mech.get("tele")) - 0.05:
			_check(int(_mech.get("hits")) == _hits, "%s fere no aviso" % mv.id)
		if _k == 0:
			_player.global_position = _danger(mv.id, spot)
		else:
			if _clearance(_player.global_position) < 4.0:
				var q := _exit(_player.global_position)
				_safe = q if q != Vector2.INF else _safe
			_player.global_position = _safe
		return false
	var got := int(_mech.get("hits")) - _hits
	if _k == 0:
		_check(got > 0, "%s não fere quem fica: jogador %s" % [mv.id, _player.global_position - _center()])
	else:
		_check(got == 0, "%s fere na saída (%s do centro)" % [mv.id, _player.global_position - _center()])
	_k = 1 - _k
	_n += 1 if _k == 0 else 0
	_wait = 0
	return false


func _danger(id: String, spot: Vector2) -> Vector2:
	match id:
		"giant-flake":
			return (_mech.get("at") as Vector2) + Vector2(110, 0)
		"ground-tusks", "stalagmite-crown":
			var all: PackedVector2Array = _mech.get("spot")
			return all[all.size() / 2]
		"avalanche":
			return Vector2(_x, spot.y)
		"fur-shake":
			var shot: PackedVector2Array = _mech.get("shot")
			return shot[0] if not shot.is_empty() and float(_mech.get("t")) > float(_mech.get("tele")) else spot
	return spot


## Ponto livre mais perto de `from`.
func _exit(from: Vector2) -> Vector2:
	for r in range(0, 300, 10):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) < 460.0 and _clearance(p) > 6.0:
				return p
	return Vector2.INF


## Folga até o que o golpe desenha.
func _clearance(p: Vector2) -> float:
	var room := 12.0 * 0.6
	var best := INF
	var spot: PackedVector2Array = _mech.get("spot")
	var r: PackedFloat32Array = _mech.get("spot_r")
	var done: PackedByteArray = _mech.get("spot_done")
	for i in spot.size():
		if done[i] == 0:
			best = minf(best, p.distance_to(spot[i]) - r[i] - room)
	var shot: PackedVector2Array = _mech.get("shot")
	var v: PackedVector2Array = _mech.get("shot_v")
	var run: PackedFloat32Array = _mech.get("shot_run")
	var sr: PackedFloat32Array = _mech.get("shot_r")
	var kind: PackedByteArray = _mech.get("shot_kind")
	for i in shot.size():
		var wide := sr[i] + room
		if kind[i] == _m.MOUND:
			wide = _m.MOUND_HALF.x + 6.0
		elif kind[i] == _m.BALL:
			wide = (_mech.get("ball_r") as Vector2).y + room
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, shot[i], shot[i] + v[i].normalized() * run[i]).distance_to(p) - wide)
	var what := int(_mech.get("what"))
	if what in [_m.HORN, _m.CHARGE, _m.MAMMOTH]:
		var o: Vector2 = _mech.get("dash_from")
		var to: Vector2 = o + (_mech.get("dash_dir") as Vector2) * float(_mech.get("dash_free"))
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, o, to).distance_to(p) - float(_mech.get("width")) * 0.5 - room)
	elif what == _m.FLAKE: # o giro que está avisado ou formado
		var k := int(_mech.call("flake_at"))
		if float(_mech.get("t")) >= float(_mech.get("tele")) and not bool(_mech.call("flake_on")):
			k += 1
		for a in 9:
			if bool(_mech.call("on_flake", p + (Vector2.from_angle(a * TAU / 8.0) * 7.0 if a < 8 else Vector2.ZERO), PI / 6.0 * float(k % 2))):
				return -1.0
	return best


## A casca estoura ao lado do Pokémon: os três primeiros ficam Expostos; o Mamoswine, em piso seco, não.
func _shed_at_boss() -> bool:
	var c := _center() + Vector2(0, 40)
	if _wait == 1:
		_ready_mech()
		_player.set("dev_god", true)
	if _wait < 210:
		_body().global_position = c + Vector2(-110, 0)
		if _wait == 5:
			_player.global_position = c + Vector2(40, 0)
			_mech.get("shell").call("drop")
			_mech.get("shell").set("rest", 0.0)
	if _wait == 200:
		_check(int(_mech.get("shell").get("stage")) == 3, "parado na arena também gela: %d" % _mech.get("shell").get("stage"))
		_key(KEY_D, true)
	if _wait == 212:
		_key(KEY_D, false)
		if _member < 3:
			_check(int(_mech.get("stuns")) == _member + 1 and bool(_brain().call("exposed")), "o estouro expõe o Pokémon %d" % _member)
			_check(float(_body().get("taken_k")) > 1.0, "e ele apanha mais")
		else:
			_check(int(_mech.get("shrugs")) == 1 and not bool(_brain().call("exposed")), "o pelo do Mamoswine aguenta")
			_check(str(_mech.call("tip")) != "", "e o painel diz o que fazer")
		_n += 1
		_wait = 0
	return false


func _ready_mech() -> void:
	_mech.call("clear_attack")
	_mech.set("again", 0.0)
	_mech.set("sunk", 0.0)
	_mech.set("_hit_cd", 0.0)
	_mech.get("shell").call("drop")
	for i in 4:
		_mech.call("light", i)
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


func _brain() -> Node:
	return _battle.get("brain")


func _body() -> Node2D:
	var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
	return b as Node2D if b != null and is_instance_valid(b) and str(_battle.get("phase")) == "fight" else null


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


## O que era da casa saiu do mapa.
func _swept(when: String) -> void:
	var fires := 0
	for n in get_first_node_in_group("world").get_children():
		if n.is_queued_for_deletion():
			continue
		fires += 1 if n.get_script() == load("res://scripts/mahogany_fire.gd") else 0
		_check(not str(n.name).begins_with("MahoganyFrost"), "%s: sobrou %s" % [when, n.name])
	_check(fires <= 4, "%s: fogareiros da casa em cena (%d)" % [when, fires])
	_check(_ev.frost == null and not _ev.playing() and _ev.gust == 0 and _ev.shell.stage == 0 and not _ev.hud.visible, "%s: a casa ainda roda" % when)


# ---------------------------------------------------------------- casa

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
	_check(_ev != null and _ev.is_in_group("mahogany_cold"), "o evento do mapa é o frio")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
	_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251), "Johto no elenco")
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "8 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## Todas as peças da planta, com fogareiros, blocos e geradores.
func _pieces() -> Array[Vector3i]:
	var out: Array[Vector3i] = MahoganyArt.PLACED.duplicate()
	for i in MahoganyLayout.HEARTHS.size():
		out.append(Vector3i(Vector2i(MahoganyLayout.hearth_px(i)).x, Vector2i(MahoganyLayout.hearth_px(i)).y, MahoganyArt.Piece.HEARTH))
	for i in MahoganyLayout.LOOT.size():
		var at := MahoganyLayout.loot_px(i)
		out.append(Vector3i(int(at.x), int(at.y), MahoganyArt.Piece.LOOT_CHEST + MahoganyLayout.LOOT[i].z))
	for g in MahoganyLayout.GENERATORS:
		var at := MahoganyLayout.px(g)
		out.append(Vector3i(int(at.x), int(at.y), MahoganyArt.Piece.GENERATOR))
	return out


## Chão da casa em passos de 16 px, com as peças e os blocos ainda fechados: tudo é alcançável, com o jogador e com a horda; e cada
## fogareiro e bloco tem lugar ao lado.
func _routes() -> void:
	for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
		var free := {}
		for y in range(MahoganyLayout.HALL.position.y * 2, MahoganyLayout.HALL.end.y * 2):
			for x in range(MahoganyLayout.HALL.position.x * 2, MahoganyLayout.HALL.end.x * 2):
				if _open((Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0, r):
					free[Vector2i(x, y)] = true
		var from := Vector2i((START / 16.0).floor())
		_check(free.has(from), "a chegada está livre")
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
		_check(lost == 0, "raio %s: %d lugares fechados%s" % [r, lost, where])
	for i in MahoganyLayout.HEARTHS.size():
		var room := 0
		for a in 8:
			room += 1 if _open(MahoganyLayout.hearth_px(i) + Vector2.from_angle(a * TAU / 8.0) * 86.0, 12.0) else 0
		_check(room >= 7, "fogareiro %d apertado: %d lados" % [i, room])


func _open(p: Vector2, r: float) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if not MahoganyLayout.inside(p + q):
			return false
	return not _solid(p, r)


## Na arena: contorna-se cada braseiro por todos os lados.
func _arena_routes() -> void:
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var p := _center() + Vector2(t + d) * 16.0
			if seen.has(t + d) or ArenaGrid.blocks(p, 12.0) or p.distance_to(_center()) > float((_battle.get("arena") as Node).get("radius")) - 30.0:
				continue
			seen[t + d] = true
			open.append(t + d)
	for p: Vector2 in _mech.get("pit"):
		for a in 8:
			_check(seen.has(Vector2i(((p + Vector2.from_angle(a * TAU / 8.0) * 90.0 - _center()) / 16.0).round())), "arena: braseiro em %s fechado" % (p - _center()))


## Peça sólida em `p`, pela planta inteira (Obstacles só conhece a janela em volta do jogador; o passo 2 confere as duas).
func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in _all:
		if spot.z >= MahoganyArt.LOW or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in MahoganyArt.bases():
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + MahoganyArt.BASE_Y)) < b.z + r:
				return true
	return false


## Chão livre longe de todo fogareiro, para medir só o estouro.
func _far_spot() -> Vector2:
	for y in range(-900, 900, 40):
		for x in range(-1200, 1100, 40):
			var p := Vector2(x, y)
			var ok := true
			for i in MahoganyLayout.HEARTHS.size():
				ok = ok and p.distance_to(MahoganyLayout.hearth_px(i)) > 330.0
			for a in 8:
				ok = ok and _open(p + Vector2.from_angle(a * TAU / 8.0) * 130.0, 16.0)
			if ok and _open(p, 16.0) and _open(p + Vector2(260, 0), 16.0) and _open(p + Vector2(60, 0), 16.0):
				return p
	_check(false, "sem chão livre longe do fogo")
	return START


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
		printerr("check_mahogany_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_mahogany_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
