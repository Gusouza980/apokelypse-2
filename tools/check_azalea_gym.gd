extends SceneTree

## Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_azalea_gym.gd [-- --fall]
## Estufa: nenhuma rota se fecha, nem contando as teias como parede; a colisão é a da planta; a teia prende a horda e o estalo a
## fere; o estilingue inteiro pelas teclas (puxar, mirar, soltar) fere quem está no caminho; pouca força não dispara; o casulo
## solto rola e estoura; aos 240 s um casulo amadurece: rompido dá a bênção, esquecido devora os presos e solta a ninhada.
## Final: a estufa sai do mapa; a equipe é a do regions.json, com a vida certa; cada golpe fere onde o desenho está e não na saída;
## arremesso expõe e lança o Pokémon, investida contra teia o prende, o Scizor corta teias mas nunca a última, e dela ele vai ao
## tronco; todos os golpes saem sozinhos; a vitória grava e limpa. `--fall`: a derrota não grava.

const SITE := "azalea_gym"
const Gen := preload("res://scripts/world_gen.gd")
const START := Vector2(0, -60)
const HP_SUM := 125000.0

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## AzaleaWebs; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant ## HordeSystem
var _m: Variant ## constantes de arena_azalea.gd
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
var _hp_sum := 0.0
var _safe := Vector2.INF


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _wait > 9000:
		_check(false, "preso neste passo (Pokémon %d, golpe %d, volta %d, what %s, t %s de %s + %s)" % [_member, _n, _k, _mech.get("what") if _mech != null else 0, _mech.get("t") if _mech != null else 0, _mech.get("tele") if _mech != null else 0, _mech.get("act") if _mech != null else 0])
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
			_routes()
			_next()
		2: # peça por peça: a colisão do jogo é a da planta
			var all := AzaleaArt.all()
			if _k >= all.size():
				_k = 0
				_put(START)
				_next()
				return false
			var spot := all[_k]
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_k += 1
		3: # a teia prende a horda; quem voa passa; o estalo fere
			_player.global_position = START
			if _wait == 2:
				for k in 6:
					_foe(AzaleaLayout.post(0, 0).lerp(AzaleaLayout.post(0, 1), 0.25 + 0.1 * k) + Vector2(0, -5))
				_foe(START + Vector2(200, 0))
			if _wait == 8:
				_check(_ev.caught_n == 6, "a teia prende quem encosta: %d" % _ev.caught_n)
				var stuck: PackedInt32Array = []
				for i: int in _horde.count:
					if _horde.stun[i] > 3.0:
						stuck.append(i)
				_check(stuck.size() == 6, "preso fica parado, longe não: %s" % _horde.stun.slice(0, 7))
				var own: int = _ev.prey[0]
				_x = _horde.hp[_horde.index_of(own)]
				_ev.call("_snap", 0)
				_check(_horde.index_of(own) < 0 or _horde.hp[_horde.index_of(own)] < _x - 1.0, "o estalo fere o preso")
				_check(_horde.count > 0 and (_ev.prey_t[0] < 0.0), "e solta, imune por um tempo")
			if _wait == 12:
				_horde.call("clear")
				_ev.prey.fill(-1)
				_foe(AzaleaLayout.post(0, 0).lerp(AzaleaLayout.post(0, 1), 0.5) + Vector2(0, -5))
				_ev.sling.rest[0] = 3.0
			if _wait == 18:
				_check(_ev.caught_n == 6, "teia frouxa não prende")
				_horde.call("clear")
				_ev.sling.rest.fill(0.0)
				_next()
		4: # puxar e desistir cedo: não dispara, e o jogador passa para o outro lado
			var mid: Vector2 = _ev.sling.mid[0]
			if _wait == 1:
				_player.global_position = mid + Vector2(-60, -34)
			if _wait == 4:
				_key(KEY_S, true)
			if _ev.sling.held >= 0 and _ev.sling.stretch * 90.0 > 6.0 and _k == 0:
				_k = 1
				_key(KEY_S, false)
			if _wait == 60:
				_check(_k == 1 and _ev.sling.launches == 0, "pouca força não dispara")
				_check(_ev.sling.held < 0 and _player.global_position.y > mid.y, "e a teia deixa passar")
				_k = 0
				_next()
		5: # puxar, mirar andando de lado, soltar: voa, fere quem está no caminho, sem apanhar
			var mid: Vector2 = _ev.sling.mid[0]
			if _wait == 1:
				_player.global_position = mid + Vector2(0, -34)
				_player.set("dev_god", false)
			if _wait == 4:
				_key(KEY_S, true)
			if _wait == 65:
				_check(_ev.sling.held == 0 and _ev.sling.ready_ and _ev.sling.stretch > 0.5, "andar contra a teia a estica: %s" % _ev.sling.stretch)
				_x = _ev.sling.aim.x
				_key(KEY_D, true)
			if _wait == 90:
				_check(_ev.sling.aim.x < _x - 0.05, "andar de lado gira a mira: %s -> %s" % [_x, _ev.sling.aim.x])
				for k in 3:
					_foe(_player.global_position + _ev.sling.aim * (110.0 + 40.0 * k))
				_foe(_player.global_position + Vector2(0, 260))
				_n = _ev.hits_n
				_x = float(_player.get("hp"))
				_key(KEY_D, false)
				_key(KEY_S, false)
			if _wait == 94:
				_check(_ev.sling.flying and _ev.sling.launches == 1, "soltar dispara")
			if _wait == 135:
				_check(not _ev.sling.flying and _player.global_position.y < mid.y - 150.0, "voou para o norte: %s" % _player.global_position)
				_check(_ev.hits_n >= _n + 3, "o voo fere quem está no caminho: %d" % (_ev.hits_n - _n))
				_check(float(_player.get("hp")) >= _x - 0.01, "voando ninguém o fere")
				_check(_ev.sling.rest[0] > 0.0, "a teia fica frouxa")
				_player.set("dev_god", true)
				_horde.call("clear")
				_next()
		6: # casulo solto: a mira trava nele, ele rola, fere e estoura, e depois volta
			var mid: Vector2 = _ev.sling.mid[0]
			if _wait == 1:
				_ev.sling.rest.fill(0.0)
				_player.global_position = mid + Vector2(6, -34)
				_n = _ev.bowled
				_ev.get("_loose_t").fill(0.02) # o voo anterior pode ter levado um
			if _wait == 6:
				_key(KEY_S, true)
			if _wait == 60:
				_check(_ev.sling.locked, "a mira trava no casulo solto (teia %s, esticada %s, mira %s, alvo %s)" % [_ev.sling.held, _ev.sling.stretch, _ev.sling.aim, _ev.sling.lure])
				_foe(AzaleaLayout.LOOSE[0] + _ev.sling.aim * 120.0)
				_x = _horde.hp[0]
				_key(KEY_S, false)
			if _wait == 120:
				_check(_ev.bowled == _n + 1 and _ev.loose_state[0] == 2, "o casulo rola e estoura")
				_check(_horde.count == 0 or _horde.hp[0] < _x, "e fere a horda")
				_check(not Obstacles.blocks(AzaleaLayout.LOOSE[0] + Vector2(0, -6), 8.0), "o lugar dele fica livre")
				_horde.call("clear")
				_put(START)
				_ev.get("_loose_t").fill(0.05)
			if _wait == 130:
				_check(_ev.loose_state[0] == 0 and Obstacles.blocks(AzaleaLayout.LOOSE[0] + Vector2(0, -6), 8.0), "outro casulo no lugar")
				_next()
		7: # a virada: na hora certa um casulo amadurece, perto do jogador
			_put(START)
			if _wait == 1:
				_check(not _ev.turned, "sem virada antes de 240 s")
				_time(240.1)
			if _wait == 160:
				_check(_ev.turned and _ev.ripe < 0, "vira, com folga antes do primeiro casulo")
			if _wait < 330:
				return false
			_check(_ev.ripe >= 0 and _ev.ripe_t > 3.0, "um casulo amadurece")
			_check(AzaleaLayout.COCOONS[_ev.ripe].distance_to(START) < 640.0, "ao alcance")
			_ev.call("_end_ripe")
			_ev.set("_next_ripe", 1.0e9)
			_next()
		8: # todo casulo grande tem uma teia de onde se chega nele em linha reta
			var map: Node = get_first_node_in_group("clearing_map")
			if _k >= AzaleaLayout.COCOONS.size():
				_k = 0
				_next()
				return false
			var goal := AzaleaLayout.COCOONS[_k]
			_put(goal + Vector2(0, 60))
			if _wait < 2:
				return false
			var ways := 0
			for w in AzaleaLayout.WEBS.size():
				for s: float in [-1.0, 1.0]:
					var from: Vector2 = _ev.sling.mid[w] + _ev.sling.normal(w) * s * 60.0
					var d := (goal - from).normalized()
					if from.distance_to(goal) < 620.0 and absf((-_ev.sling.normal(w) * s).angle_to(d)) < 0.9 \
							and float(_ev.sling.call("_clear", from, d, from.distance_to(goal), map)) > from.distance_to(goal) - 80.0:
						ways += 1
			_check(ways > 0, "casulo %d sem teia que aponte para ele" % _k)
			_k += 1
			_wait = 0
		9: # rompido pelo arremesso a partir de uma teia de verdade
			var w := 1 # ao sul do casulo 0
			var mid: Vector2 = _ev.sling.mid[w]
			var nn: Vector2 = _ev.sling.normal(w)
			if nn.dot(AzaleaLayout.COCOONS[0] - mid) < 0.0:
				nn = -nn
			if _wait == 1:
				_ev.sling.rest.fill(0.0)
				_ev.call("begin_ripe", 0)
				_put(mid + nn * 34.0)
				_x = _boon()
			if _wait == 4:
				_key(KEY_S, true)
			if _wait == 50:
				_check(_ev.sling.held == w and _ev.sling.locked, "a mira trava no casulo que brilha")
				_foe(AzaleaLayout.COCOONS[0] + Vector2(90, 60))
				_foe(AzaleaLayout.COCOONS[0] + Vector2(-90, 60))
				_key(KEY_S, false)
			if _wait == 100:
				_check(_ev.burst_n == 1 and _ev.ripe < 0 and _ev.state[0] == 2, "o arremesso rompe o casulo")
				_check(_boon() > _x + 0.1, "bênção de dano")
				_check(_horde.count == 0, "o estouro limpa a horda em volta: %d" % _horde.count)
				_horde.call("clear")
				_next()
		10: # esquecido: devora os presos por perto, cresce, e derruba quem estica teia ali
			if _wait == 1:
				_ev.sling.rest.fill(0.0)
				_put(START)
				_ev.prey.fill(-1)
				for k in 3:
					_foe(AzaleaLayout.post(1, 0).lerp(AzaleaLayout.post(1, 1), 0.35 + 0.15 * k) + Vector2(0, -5))
			if _wait == 10:
				_check(_ev.prey_t[14] > 0.0, "a horda está presa na teia 1")
				_ev.call("_set_cocoon", 0, 0)
				_ev.call("begin_ripe", 0)
				_ev.set("ripe_t", 0.05)
			if _wait == 20:
				_check(_ev.hatched == 1 and _ev.devoured == 3, "a ninhada come os presos: %d" % _ev.devoured)
				_check(_horde.count == 4 + 3, "e sai maior: %d" % _horde.count)
				_horde.call("clear")
				_ev.call("_set_cocoon", 1, 0)
				_ev.call("begin_ripe", 1) # fica maduro: o final tem de apagar
				_ev.set("ripe_len", 1.0e6)
				_ev.set("ripe_t", 1.0e6)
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
			_m = load("res://scripts/arena_azalea.gd")
			_swept("no final")
			_check(get_nodes_in_group("chest").filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem baú")
			_check(get_nodes_in_group("altar").filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem altar")
			var team := Gyms.legend_of(SITE).team
			var dexes: Array[int] = []
			for m in team:
				dexes.append(m.dex)
				_hp_sum += m.hp
			_check(PackedInt32Array(dexes) == Regions.site(SITE).team, "equipe da luta %s, no mapa %s" % [dexes, Regions.site(SITE).team])
			_check(is_equal_approx(_hp_sum, HP_SUM), "vida da equipe: %s" % _hp_sum)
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
			_n = 0
			_k = 0
			if _member == 3:
				_next()
				return false
			_member += 1
			_fell()
			_wait = 0
		32: # arremesso no Scizor com todas as teias: Exposto e lançado, não vai ao tronco
			if not _sling_at_boss(2, 36.0):
				return false
			_check(int(_mech.get("smashes")) == 1 and int(_mech.get("trunk_hits")) == 0, "trombada: %s" % _mech.get("smashes"))
			_check(bool(_brain().call("exposed")) and float(_body().get("taken_k")) > 1.0, "fica Exposto")
			_next()
		33: # investida dele contra uma teia: corta; sozinha, prende
			if _wait == 1:
				_ready_mech()
				_player.global_position = _center() + Vector2(-330, 260)
				_body().global_position = _center()
				for w in 3: # nunca corta a última
					_mech.call("cut_web", w)
				_mech.call("cut_web", 3)
				_check(int(_mech.call("whole")) == 1 and str(_mech.call("tip")) != "", "a última teia não se corta, e o painel avisa")
				var last: int = _last()
				_body().global_position = _sl().mid[last] - (_sl().mid[last] - _center()).normalized() * 90.0
				_player.global_position = _sl().mid[last] + (_sl().mid[last] - _center()).normalized() * 70.0
				_cast("bullet-punch")
			if _wait < 100:
				return false
			_check(int(_mech.get("tangles")) == 1, "quem investe contra a última teia fica preso: %s" % _mech.get("tangles"))
			_next()
		34: # da última teia ao tronco: Exposto longo, e as teias voltam
			if _wait == 1:
				_check(int(_mech.call("whole")) == 1, "segue uma teia só")
			if not _sling_at_boss(_last(), -36.0):
				return false
			_check(int(_mech.get("trunk_hits")) == 1, "o Scizor vai ao tronco")
			_check(int(_mech.call("whole")) == 4, "e as teias voltam")
			_next()
		35:
			if _wait == 40:
				var trunk := _mech.get("trunk") as Node2D
				_check(_body().global_position.distance_to(trunk.position + Vector2(0, 26)) < 60.0, "ele está no tronco: %s" % (_body().global_position - trunk.position))
				_check(bool(_brain().call("exposed")), "Exposto no tronco")
				_check(_player.global_position.distance_to(_body().global_position) < 130.0, "o jogador chega junto")
			if _wait < 200:
				return false
			_check(bool(_brain().call("exposed")), "a janela do tronco passa de 3 s")
			_mech.call("cut_web", 0)
			_mech.set("_regrow", 0.05)
			_next()
		36: # sem corte novo, as teias se refazem; e o Scizor usa tudo sozinho
			if _wait == 10:
				_check(int(_mech.call("whole")) == 4, "teia cortada se refaz com o tempo")
				_mech.call("clear_attack")
				_brain().call("halt")
				_brain().set("_rest", 1.0)
				_body().set("hp", float(_body().get("max_hp")) * 0.4) # a dança é da segunda fase
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 240.0
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[3].kit
			if _wait < 12 or (_wait < 5000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("Scizor: todos os golpes em %.0f s %s" % [_wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_cast("blade-dance") # cai com um golpe no ar
			_fell()
			_next()
		37:
			if not bool(_run.get("won")):
				_check(_wait < 500, "a queda do Scizor vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.get("what")) == 0 and _sl().held < 0 and not _sl().flying, "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_scene.free()
			_check(get_nodes_in_group("azalea_webs").is_empty(), "nada sobra depois da partida")
			return _finish()
		50: # derrota no meio de um golpe, com uma teia esticada
			if _wait == 5:
				_cast("comet-fists")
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
			_check(get_nodes_in_group("azalea_webs").is_empty(), "nada sobra depois da derrota")
			return _finish()
	return false


## Um golpe duas vezes: na primeira o jogador fica no desenho, na segunda na saída mais perto. Conta os acertos da mecânica.
func _probe(mv: Gyms.Move) -> bool:
	var body := _body()
	var home := _center() + Vector2(-150, -120)
	var spot := _center() + Vector2(50, 50)
	_player.set("max_hp", 1.0e6) # a conta de vida se refaz sozinha entre um golpe e outro
	_player.set("hp", 1.0e6)
	if _wait == 1:
		_ready_mech()
		_player.set("dev_god", false)
		body.global_position = home
		_player.global_position = spot
		_hits = int(_mech.get("hits"))
		_cast(mv.id)
		_check(int(_mech.get("what")) != 0, "%s não saiu" % mv.id)
		_check(float(_mech.get("tele")) >= 0.65, "%s: aviso curto" % mv.id)
		_safe = _exit(spot)
		var walk := float(_player.call("speed_now")) * float(_mech.get("tele"))
		_check(_safe != Vector2.INF and _safe.distance_to(spot) < walk + 90.0, "%s: saída a %s px, dá para andar %s" % [mv.id, _safe.distance_to(spot), walk])
	var what := int(_mech.get("what"))
	if what != 0:
		_sl().rest.fill(1.0)
		var t := float(_mech.get("t"))
		if t < float(_mech.get("tele")) - 0.05:
			_check(int(_mech.get("hits")) == _hits, "%s fere no aviso" % mv.id)
		if _k == 0:
			_player.global_position = _danger(mv.id, spot)
		else:
			_player.global_position = _dodge(mv.id, spot)
		return false
	var got := int(_mech.get("hits")) - _hits
	if _k == 0:
		_check(got > 0, "%s não fere quem fica: jogador %s, meio %s, t %s/%s" % [mv.id, _player.global_position, _mech.get("at"), _wait, _mech.get("tele")])
	else:
		_check(got == 0, "%s fere na saída (%s do centro)" % [mv.id, _player.global_position - _center()])
	_k = 1 - _k
	_n += 1 if _k == 0 else 0
	_wait = 0
	return false


func _danger(id: String, spot: Vector2) -> Vector2:
	var at: Vector2 = _mech.get("at")
	match id:
		"stingers":
			return (_mech.get("spot") as PackedVector2Array)[_middle_sting()]
		"orb-web":
			return at + Vector2(80, 0)
		"web-cut":
			var shot: PackedVector2Array = _mech.get("shot")
			return shot[0] if not shot.is_empty() else spot
		"blade-dance":
			return _mech.call("blade_at", 0)
		"log-throw":
			return spot
	return spot


func _middle_sting() -> int:
	return (_mech.get("spot") as PackedVector2Array).size() / 2


## Saída a cada instante: os golpes que miram de novo pedem outro passo; a dança tem passagem entre as lâminas.
func _dodge(id: String, _spot: Vector2) -> Vector2:
	if id == "blade-dance":
		var n := int(_mech.get("blades"))
		return (_mech.get("at") as Vector2) + Vector2.from_angle(float(_mech.get("blade_a")) + PI / n) * maxf(float(_mech.get("blade_r")), 100.0)
	if _clearance(_player.global_position) < 4.0:
		var q := _exit(_player.global_position)
		if q != Vector2.INF:
			_safe = q
	return _safe


## Ponto livre mais perto de `from`.
func _exit(from: Vector2) -> Vector2:
	for r in range(0, 300, 10):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) < 420.0 and _clearance(p) > 6.0:
				return p
	return Vector2.INF


## Folga até o que o golpe desenha.
func _clearance(p: Vector2) -> float:
	var room := 12.0 * 0.6
	var best := INF
	var spot: PackedVector2Array = _mech.get("spot")
	var r: PackedFloat32Array = _mech.get("spot_r")
	for i in spot.size():
		best = minf(best, p.distance_to(spot[i]) - r[i] - room)
	var shot: PackedVector2Array = _mech.get("shot")
	var v: PackedVector2Array = _mech.get("shot_v")
	var run: PackedFloat32Array = _mech.get("shot_run")
	var sr: PackedFloat32Array = _mech.get("shot_r")
	for i in shot.size():
		var d := Geometry2D.get_closest_point_to_segment(p, shot[i], shot[i] + v[i].normalized() * run[i]).distance_to(p)
		best = minf(best, d - (46.0 if int(_mech.get("what")) == _m.LOGS else sr[i] + room))
	var at: Vector2 = _mech.get("at")
	var what := int(_mech.get("what"))
	if what in [_m.SWOOP, _m.CHARGE, _m.PUNCH]:
		var o: Vector2 = _mech.get("dash_from")
		var to: Vector2 = o + (_mech.get("dash_dir") as Vector2) * float(_mech.get("dash_free"))
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, o, to).distance_to(p) - float(_mech.get("width")) * 0.5 - room)
	elif what == _m.JAW:
		var half: Vector2 = _m.JAW_HALF
		best = minf(best, (((p - at) / (half + Vector2(6, 6))).length() - 1.0) * 60.0)
	elif what == _m.ORB:
		for a in 8:
			if bool(_mech.call("on_thread", p + Vector2.from_angle(a * TAU / 8.0) * 7.0)):
				return -1.0
	elif what == _m.CROSS:
		var off := (p - at).abs()
		if maxf(off.x, off.y) < float(_m.CROSS_HALF) + 8.0:
			best = minf(best, absf(off.x - off.y) * 0.7071 - float(_m.CROSS_W) * 0.5 - room)
	return best


## O estilingue da arena pelas teclas, a `off` px do meio da teia (perto do poste), com o corpo parado no caminho. Verdadeiro quando o arremesso acabou.
func _sling_at_boss(w: int, off := 0.0) -> bool:
	var s := _sl()
	var nn := s.normal(w)
	if nn.dot(_center() - s.mid[w]) < 0.0:
		nn = -nn
	if _wait == 1:
		_ready_mech()
		_player.set("dev_god", true)
		_player.global_position = s.mid[w] + nn * 34.0 + s.along[w] * off
		_x = float(_mech.get("smashes"))
	if _wait < 80:
		_body().global_position = s.mid[w] + nn * 230.0
	if _wait == 4:
		_key(KEY_S if nn.y < -0.3 else KEY_W, true)
	if _wait == 76:
		_check(s.held == w and s.locked, "a mira trava no Pokémon (teia %d, %d)" % [w, s.held])
		_key(KEY_S, false)
		_key(KEY_W, false)
	if _wait < 100:
		return false
	_check(int(_mech.get("smashes")) == int(_x) + 1, "o arremesso acerta o Pokémon")
	return true


func _ready_mech() -> void:
	_mech.call("clear_attack")
	_mech.set("again", 0.0)
	_mech.set("toss", 0.0)
	_mech.set("_hit_cd", 0.0)
	_sl().drop()
	_sl().rest.fill(0.0)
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


func _sl() -> AzaleaSling:
	return _mech.get("sling")


func _last() -> int:
	for w in _sl().size():
		if _sl().cut[w] == 0:
			return w
	return -1


func _brain() -> Node:
	return _battle.get("brain")


func _body() -> Node2D:
	var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
	return b as Node2D if b != null and is_instance_valid(b) and str(_battle.get("phase")) == "fight" else null


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


## O que era da estufa saiu do mapa.
func _swept(when: String) -> void:
	var world := get_first_node_in_group("world")
	var arena_n := 0
	for n in world.get_children():
		if n.is_queued_for_deletion():
			continue
		arena_n += 1 if n.get_script() == load("res://scripts/azalea_web_view.gd") else 0
		_check(not str(n.name).begins_with("AzaleaMarks") and not str(n.name).begins_with("AzaleaLoose") and not str(n.name).begins_with("AzaleaHusk"), "%s: sobrou %s" % [when, n.name])
	_check(arena_n <= 4, "%s: teias da estufa em cena (%d)" % [when, arena_n])
	_check(_ev.ripe < 0 and _ev.marks == null and not _ev.playing(), "%s: a estufa ainda roda" % when)
	for i in AzaleaLayout.LOOSE.size():
		_check(int((_ev.get("_loose_ob") as PackedInt32Array)[i]) == -1, "%s: colisão do casulo %d" % [when, i])


# ---------------------------------------------------------------- estufa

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
	_check(_ev != null, "o evento do mapa são as teias")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
	_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251), "Johto no elenco")
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "8 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## Chão da estufa em passos de 16 px, contando peças e casulos e, no pior caso, as teias como parede: tudo é alcançável.
func _routes() -> void:
	for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
		for webs: bool in [false, true]:
			var free := {}
			for y in range(AzaleaLayout.HALL.position.y * 2, AzaleaLayout.HALL.end.y * 2):
				for x in range(AzaleaLayout.HALL.position.x * 2, AzaleaLayout.HALL.end.x * 2):
					var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0
					if _open(p, r, webs):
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
			_check(lost == 0, "raio %s, teias %s: %d lugares fechados%s" % [r, webs, lost, where])
	for w in AzaleaLayout.WEBS.size(): # os dois lados de cada teia têm onde esticar e de onde vir
		for s: float in [-1.0, 1.0]:
			for k: float in [34.0, 70.0]:
				_check(_open(_ev.sling.mid[w] + _ev.sling.normal(w) * s * k, 12.0, false), "teia %d sem espaço para esticar (%s, %s)" % [w, s, k])


func _open(p: Vector2, r: float, webs: bool) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if not AzaleaLayout.inside(p + q):
			return false
	if _solid(p, r):
		return false
	for l in AzaleaLayout.LOOSE:
		if p.distance_to(l + Vector2(0, -6)) < 16.0 + r:
			return false
	if webs:
		for w in _ev.sling.size():
			var a: Vector2 = _ev.sling.along[w] * _ev.sling.half[w]
			if absf(p.x - _ev.sling.mid[w].x) < 160.0 and Geometry2D.get_closest_point_to_segment(p, _ev.sling.mid[w] - a, _ev.sling.mid[w] + a).distance_to(p) < r + 4.0:
				return false
	return true


## Na rotunda: contorna-se cada teia pelos dois lados, com postes, tronco e teias fechados.
func _arena_routes() -> void:
	var s := _sl()
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var p := _center() + Vector2(t + d) * 16.0
			if seen.has(t + d) or ArenaGrid.blocks(p, 12.0) or p.distance_to(_center()) > float((_battle.get("arena") as Node).get("radius")) - 30.0:
				continue
			var shut := false
			for w in s.size():
				var a := s.along[w] * s.half[w]
				shut = shut or Geometry2D.get_closest_point_to_segment(p, s.mid[w] - a, s.mid[w] + a).distance_to(p) < 16.0
			if not shut:
				seen[t + d] = true
				open.append(t + d)
	for w in s.size():
		for k: float in [-60.0, 60.0]:
			var p := s.mid[w] + s.normal(w) * k - _center()
			_check(seen.has(Vector2i((p / 16.0).round())), "arena: lado %s da teia %d fechado" % [k, w])


## Peça sólida em `p`, pela planta inteira (Obstacles só conhece a janela em volta do jogador; o passo 2 confere as duas).
func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in AzaleaArt.all():
		if spot.z >= AzaleaArt.LOW or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in AzaleaArt.BASES:
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + AzaleaArt.BASE_Y)) < b.z + r:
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
	return float(load("res://scripts/site_boon.gd").call("mul", "fire"))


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
		printerr("check_azalea_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_azalea_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
