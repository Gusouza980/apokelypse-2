extends SceneTree

## Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_blackthorn_gym.gd [-- --fall]
## Salão: a rocha firme é uma só e de toda bacia se sai antes do choque, com qualquer elemento e em plena troca; a colisão é a da
## planta; o shader e a planta fazem a mesma conta de bacia; a troca avisa, choca uma vez e passa por casca sem perigo; lava fere o
## jogador e a horda, água segura; a laje cospe o elemento da bacia e nunca fere o jogador; dragão banhado avisa antes de atirar e
## estoura com o outro elemento; o ovo quer os dois; aos 270 s as bacias trocam uma por vez e o bando salta.
## Final: o salão sai do mapa; equipe do regions.json com a vida certa; todo golpe fere onde está desenhado e tem saída; jato certo
## racha e expõe, igual endurece, troca dentro da bacia expõe; os dois dragões caem com três jatos; o Kingdra usa tudo sozinho;
## vitória grava e limpa. `--fall`: a derrota não grava.

const SITE := "blackthorn_gym"
const START := Vector2(0, 130)
const HP_SUM := 158000.0

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## BlackthornTide; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant ## HordeSystem
var _m: Variant ## constantes de arena_blackthorn.gd
var _battle: Node
var _mech: Variant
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
			_shape()
			_next()
		2: # peça por peça: a colisão do jogo é a da planta
			var all := BlackthornArt.all()
			if _k >= all.size():
				_k = 0
				_next()
				return false
			var spot := all[_k]
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_k += 1
		3: # a troca: aviso com o elemento ainda valendo, choque, casca sem perigo, elemento novo
			var at := Vector2(272, 250) # bacia 0, lava
			if _wait == 1:
				_calm()
				_put(at)
				_player.set("dev_god", false)
				_player.set("max_hp", 1.0e5)
				_player.set("hp", 1.0e5)
				_foe(at + Vector2(20, 30))
				_horde.max_hp[0] = 1.0e6
				_horde.hp[0] = 1.0e6
				_ev.pools.left.fill(1.0)
				_n = _ev.player_shocks
			if _horde.count > 0:
				_horde.pos[0] = at + Vector2(20, 30)
			_player.global_position = at
			_player.set("shield_t", 0.0)
			_player.set("_hurt_cd", 0.0)
			if _wait == 40:
				_check(_ev.pools.el[0] == 0 and float(_player.get("hp")) < 0.985e5, "a lava queima quem fica: %s" % _player.get("hp"))
				_check(_ev.player_shocks == _n, "sem choque fora da troca")
			if _wait == 70:
				_check(_ev.pools.phase[0] == 1 and _ev.pools.state[0].y > 0.0, "aviso antes da troca")
			if _wait > 70 and _ev.pools.phase[0] == 1:
				_x = _wait
			if _ev.pools.phase[0] == 2 and _k == 0:
				_check(_x - 60.0 >= 170.0, "três segundos de aviso: %s passos" % (_x - 60.0))
				_check(_ev.player_shocks == _n + 1, "um choque em quem ficou dentro: %d" % (_ev.player_shocks - _n))
				_check(_ev.pools.el[0] == 1, "o elemento trocou")
				_k = 1
				_wait = 1000
			if _wait == 1030:
				_check(_horde.hp[0] < 0.55e6, "o choque fere a horda na bacia: %s" % _horde.hp[0])
				_x = float(_player.get("hp"))
				_ev.set("burning", 0.0)
			if _wait == 1070:
				_check(_ev.pools.phase[0] == 2 and is_equal_approx(float(_player.get("hp")), _x), "a casca é firme e não fere")
			if _wait == 1130:
				_check(_ev.pools.phase[0] == 0 and _ev.pools.el[0] == 1, "encheu de água")
				_check(float(_player.get("wade_t")) > 0.0 and float(_player.get("hp")) >= _x - 0.01, "a água segura e não fere")
				_check(_ev.player_shocks == _n + 1, "o choque é um só")
				_player.set("dev_god", true)
				_k = 0
				_next()
		4: # de qualquer ponto das bacias se sai andando, na água, dentro do aviso; pela tecla, no ponto mais fundo
			if _wait == 1:
				_calm()
				_ev.pools.el.fill(1)
				var deep := Vector2.ZERO
				var worst := 0.0
				for y in range(-840, 841, 20):
					for x in range(-1240, 1241, 20):
						var p := Vector2(x, y)
						var d := BlackthornLayout.depth(p)
						if d > worst:
							worst = d
							deep = p
				var pace := float(_player.call("speed_now")) * float(_ev.get("_c")["water"]["player_k"])
				_check(worst / pace < _ev.pools.warn - 0.6, "ponto mais fundo a %s px, passo de %s px/s" % [worst, pace])
				_safe = deep
				_put(deep)
				_ev.pools.left.fill(0.01)
				_n = _ev.player_shocks
			if _wait == 4:
				var g := Vector2(BlackthornLayout.depth(_safe + Vector2(24, 0)) - BlackthornLayout.depth(_safe - Vector2(24, 0)), BlackthornLayout.depth(_safe + Vector2(0, 24)) - BlackthornLayout.depth(_safe - Vector2(0, 24)))
				var best := INF
				for k: Array in [[KEY_D, Vector2.RIGHT], [KEY_A, Vector2.LEFT], [KEY_S, Vector2.DOWN], [KEY_W, Vector2.UP]]:
					for r in range(0, 400, 4):
						if BlackthornLayout.pool(_safe + (k[1] as Vector2) * r) < 0:
							if r < best:
								best = r
								_n = int(k[0])
							break
				_check(best < 230.0 and g != Vector2.INF, "saída reta a %s px" % best)
				_key(_n as Key, true)
			if _wait < 215:
				return false
			_key(_n as Key, false)
			_check(_ev.pools.phase[0] == 2 and BlackthornLayout.pool(_player.global_position) < 0, "saiu da bacia antes do choque: %s" % _player.global_position)
			_next()
		5: # a laje: a estátua cospe o elemento da bacia; fere a horda na faixa, nunca o jogador; descansa
			var foes: Array[Vector2] = [Vector2(620, 6), Vector2(620, 130), Vector2(120, 6)]
			if _wait == 1:
				_calm()
				_ev.pools.el[0] = 1
				for q in foes:
					_foe(q)
				_put(Vector2(860, 200))
			for i in mini(3, _horde.count):
				if _wait < 6:
					_horde.max_hp[i] = 1.0e6
					_horde.hp[i] = 1.0e6
				_horde.pos[i] = foes[i]
			if _wait == 6:
				_check(_ev.statues.spat == 0, "longe da laje nada sai")
				_player.global_position = _ev.statues.plate[2]
				_player.set("dev_god", false)
				_player.set("max_hp", 1.0e5)
				_player.set("hp", 1.0e5)
				_x = 1.0e5
			if _wait == 8:
				_check(_ev.statues.spat == 1 and _ev.statues.on == 2 and _ev.statues.jet[2] == 1, "a laje leste cospe água")
				_check(_ev.statues.span(2).y <= 0.0, "primeiro puxa o ar")
				_player.global_position = Vector2(500, 0) # dentro da faixa
			if _wait == 70:
				_check(_horde.hp[0] < 0.9e6, "o jato fere quem está na faixa: %s" % _horde.hp[0])
				_check(_horde.hp[1] >= 1.0e6 and _horde.hp[2] >= 1.0e6, "e só na faixa e no alcance")
				_check(float(_player.get("hp")) >= _x - 0.01, "o jato não fere o jogador")
				_player.global_position = _ev.statues.plate[2]
			if _wait == 150:
				_check(_ev.statues.spat == 1, "descansa antes de cuspir de novo")
				_player.set("dev_god", true)
				_next()
		6: # dragão banhado: selo, tiro avisado, estouro com o outro elemento
			var at := Vector2(272, 250)
			if _wait == 1:
				_calm()
				_put(at + Vector2(-20, -250))
				_ev.pools.el[0] = 0
				var sid := int(_horde.call("species_index", 147))
				_check(sid >= 0, "Dratini no elenco")
				_horde.call("spawn", sid, at)
				_foe(at + Vector2(50, 0))
				for i in 2:
					_horde.max_hp[i] = 1.0e6
					_horde.hp[i] = 1.0e6
				_n = _ev.shots_n
			if _horde.count == 2:
				_horde.pos[0] = at
				_horde.pos[1] = at + Vector2(50, 0)
			if _wait == 45:
				_check(_ev.bathed(_horde, 0) == 0, "o dragão na lava fica de fogo")
				_check(_horde.hp[0] >= 1.0e6, "e a lava não o fere")
				_check(_ev.charge_h.size() == 1 or _ev.shots_n > _n, "anuncia o tiro")
				_ev.pools.el[0] = 1
				_ev.get("_dragon")
			if _wait == 100:
				_check(_ev.shots_n > _n, "atira depois do aviso")
				var slot: int = _horde.handle[0] & 0xffff if _ev.own.size() > 0xffff else _horde.handle[0] & (_ev.own.size() - 1)
				_ev.bath_el[slot] = 0
				_ev.bath_t[slot] = _ev.now + 5.0
				_x = _horde.hp[1]
				_n = _ev.burst_n
				_ev.call("_douse", _horde, 0, slot, 1)
				_check(_ev.burst_n == _n + 1 and _horde.hp[1] < _x - 3.0e5, "o outro elemento estoura e fere o vizinho")
				_next()
		7: # ovo: chama e gota, uma de cada; prêmio
			if _wait == 1:
				_calm()
				_put(BlackthornLayout.NESTS[0] + Vector2(-200, 0))
				_x = _boon()
				_ev.call("wake", 0)
				_ev.pools.el[4] = 0
				_player.global_position = _ev.statues.plate[4]
			if _wait == 60:
				_check(_ev.got[0] and not _ev.got[1] and _ev.hatched_n == 0, "a estátua do ninho deu a chama")
				_ev.pools.el[4] = 1
				_ev.statues.t[4] = -1.0
				_ev.statues.cool[4] = 0.0
			if _wait < 110:
				return false
			_check(_ev.hatched_n == 1 and _boon() > _x + 0.1, "com a gota ele nasce e dá dano a mais")
			_next()
		8: # virada
			_player.global_position = START
			if _wait == 1:
				_calm()
				_check(not _ev.turned, "sem virada antes de 270 s")
				_time(270.1)
				_ev.pools.stop = false
			if _wait == 30:
				_check(_ev.turned, "aos 270 s a maré corre em volta")
				_n = _ev.pools.swaps
				_k = 0
			if _wait > 30:
				var together := 0
				for i in 8:
					together += 1 if _ev.pools.phase[i] == 2 else 0
				_k = maxi(_k, together)
			if _wait < 1260:
				return false
			_check(_ev.pools.swaps - _n >= 8 and _k <= 1, "trocaram uma por vez: %d trocas, até %d juntas" % [_ev.pools.swaps - _n, _k])
			_check(_ev.leapt_n > 0, "o bando salta da bacia")
			_ev.call("wake", 1) # com um ovo acordado: o final tem de limpar
			_time(479.5)
			_k = 0
			_jump(30)
	return false


## Tudo parado: bacias em repouso, sem horda, sem ovo.
func _calm() -> void:
	_horde.call("clear")
	_ev.pools.phase.fill(0)
	_ev.pools.left.fill(1.0e6)
	_ev.statues.cool.fill(0.0)
	_ev.statues.t.fill(-1.0)
	_ev.set("burning", 0.0)
	_ev.set("_next_nest", 1.0e9)
	_ev.set("nest", -1)
	_ev.set("nest_state", 0)
	_ev.charge_h.clear()
	_ev.charge_t.clear()
	_ev.charge_d.clear()
	_ev.charge_e.clear()


## A conta da bacia bate com a da beira, vizinhas não começam iguais e cada estátua bebe de uma bacia que existe.
func _shape() -> void:
	var seen := {}
	for y in range(-900, 901, 12):
		for x in range(-1300, 1301, 12):
			var p := Vector2(x + 0.5, y + 0.5)
			var i := BlackthornLayout.pool(p)
			_check((i >= 0) == (BlackthornLayout.depth(p) > 0.0), "beira e bacia discordam em %s" % p)
			if i >= 0:
				seen[i] = true
				_check(_open(p, 12.0), "peça dentro da bacia em %s" % p)
	_check(seen.size() == 8, "oito bacias")
	var hot := 0
	for i in 8:
		hot += 1 if BlackthornLayout.START[i] == 0 else 0
	_check(hot == 4, "metade lava, metade água")
	for s in BlackthornLayout.STATUES:
		var plate: Vector2 = (s["at"] as Vector2) + (s["plate"] as Vector2)
		_check(_open(plate, 12.0) and BlackthornLayout.depth(plate) < -14.0, "laje em %s fora do chão firme" % plate)
	for q in BlackthornLayout.NESTS:
		_check(BlackthornLayout.pool(q + Vector2(0, 30)) < 0, "o ninho fica em rocha firme")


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
			_m = load("res://scripts/arena_blackthorn.gd")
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
		32: # jato certo corta, o segundo expõe; o igual endurece
			_body().global_position = _center() + Vector2(0, 300)
			if _wait == 1:
				_ready_mech()
				_mech.pools.el[0] = 0
				_mech.pools.el[1] = 1
				_mech.aura = 1
				_mech.aura_t = 1.0e6
				_player.global_position = _mech.statues.plate[0] # sudeste, lava
				_cast("scale-cut")
			if _wait == 3:
				_check(_mech.statues.t[0] >= 0.0 and _mech.statues.jet[0] == 0, "a laje sudeste cospe lava")
			if _wait == 70:
				_check(_mech.cracks == 1 and _mech.opens == 0 and _mech.what == 0, "o jato certo corta o golpe e racha: %d" % _mech.cracks)
				_mech.statues.t[0] = -1.0
				_mech.statues.cool[0] = 0.0
			if _wait == 100:
				_brain().call("halt")
				_brain().set("_rest", 1.0e9)
			if _wait == 150:
				_check(_mech.opens == 1 and bool(_brain().call("exposed")) and float(_body().get("taken_k")) > 1.0, "o segundo o deixa Exposto")
				_ready_mech()
				_mech.aura = 1
				_mech.aura_t = 1.0e6
				_player.global_position = _mech.statues.plate[1] # sudoeste, água
			if _wait == 215:
				_check(_mech.soaks == 1 and is_equal_approx(float(_body().get("taken_k")), 0.6), "o igual ele bebe: %s" % _body().get("taken_k"))
				_next()
		33: # na bacia na hora da troca: Exposto; o jogador também leva
			if _wait == 1:
				_ready_mech()
				_mech.drunk = 0.0
				_mech.pools.phase.fill(1)
				_mech.pools.left.fill(0.5)
				_n = _mech.bangs
				_player.global_position = _center() + Vector2(0, 250)
			_body().global_position = _center() + Vector2(290, 0)
			if _wait == 20:
				_check(_mech.bangs == _n, "só na hora da troca")
			if _wait < 45:
				return false
			_check(_mech.bangs == _n + 1 and bool(_brain().call("exposed")), "trocar com ele dentro o expõe")
			_next()
		34: # Dois Dragões: blindado, bacias presas, três jatos certos derrubam
			if _wait == 1:
				_ready_mech()
				_player.global_position = _center() + Vector2(0, 540)
				_cast("twin-dragons")
			if _wait == 100:
				_check(bool(_mech.call("twins")) and float(_body().get("taken_k")) < 0.3, "blindado: %s" % _body().get("taken_k"))
				_check(_body().global_position.distance_to(_center()) < 4.0 and _mech.pools.stop, "no meio, com as bacias presas")
				_check(_mech.pools.el[0] != _mech.pools.el[1], "os dois elementos à mão")
				_check(str(_mech.call("tip")).contains("3"), "o painel diz quantos faltam")
			if _wait >= 100 and _wait < 100 + 3 * 80 and (_wait - 100) % 80 == 0:
				_check(_mech.need == 3 - (_wait - 100) / 80, "faltam %d" % _mech.need)
				_mech.statues.t.fill(-1.0)
				_mech.statues.cool.fill(0.0)
				for s in 2:
					if bool(_mech.call("wants", s)):
						_player.global_position = _mech.statues.plate[s]
				_mech.aura_t = 5.0
			if _wait < 330:
				return false
			_check(_mech.falls == 1 and bool(_brain().call("exposed")) and not bool(_mech.call("twins")), "três jatos o derrubam: faltam %s" % _mech.need)
			_next()
		35:
			if _wait < 180:
				return false
			_check(bool(_brain().call("exposed")), "a janela passa de 3 s")
			_next()
		36: # sozinho, o Kingdra usa tudo
			_player.set("dev_god", true) # a volta passa pela lava
			if _wait == 10:
				_mech.call("clear_attack")
				_brain().call("halt")
				_brain().set("_rest", 1.0)
				_body().set("hp", float(_body().get("max_hp")) * 0.2)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 240.0
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[3].kit
			if _wait < 12 or (_wait < 7000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("Kingdra: todos os golpes em %.0f s %s" % [_wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_cast("twister") # cai com um golpe em curso
			_fell()
			_next()
		37:
			if not bool(_run.get("won")):
				_check(_wait < 500, "a queda do Kingdra vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.get("what")) == 0, "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_scene.free()
			_check(get_nodes_in_group("blackthorn_tide").is_empty(), "nada sobra depois da partida")
			return _finish()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_cast("crunch")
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
			_check(get_nodes_in_group("blackthorn_tide").is_empty(), "nada sobra depois da derrota")
			return _finish()
	return false


## Um golpe duas vezes: na primeira o jogador fica no desenho, na segunda na saída mais perto. Conta os acertos da mecânica.
func _probe(mv: Gyms.Move) -> bool:
	var body := _body()
	var home := _center() + Vector2(-170, 170)
	var spot := _center() + Vector2(60, 190)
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
		if mv.id == "twin-dragons": # tem passo próprio (34)
			_mech.call("clear_attack")
			_n += 1
			_wait = 0
			return false
		_safe = _exit(spot)
		var walk := float(_player.call("speed_now")) * float(_mech.get("tele"))
		_check(_safe != Vector2.INF and _safe.distance_to(spot) < walk + 90.0, "%s: saída a %s px, dá para andar %s" % [mv.id, _safe.distance_to(spot), walk])
	var what := int(_mech.get("what"))
	if what != 0:
		var t := float(_mech.get("t"))
		if t < float(_mech.get("tele")) - 0.05:
			_check(int(_mech.get("hits")) == _hits, "%s fere no aviso" % mv.id)
		if _k == 0:
			_player.global_position = _danger(mv.id, spot)
		else:
			_player.global_position = _dodge(spot)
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
	match id:
		"fin-wave", "dragon-rage", "scale-cut", "twister":
			var shot: PackedVector2Array = _mech.get("shot")
			return shot[shot.size() / 2] + (_m.foot_of(_mech.shot_kind[shot.size() / 2]) as Vector2) if not shot.is_empty() else spot
		"dragon-pearls":
			var marks: PackedVector2Array = _mech.get("spot")
			return marks[marks.size() / 2]
		"sky-claws":
			return _mech.cut[1]
		"serpent-wrap":
			return _mech.call("wrap_at", 0.1)
		"tide-cannon":
			return (_mech.at as Vector2) + (_mech.call("beam_dir") as Vector2) * 200.0
	return spot


## Saída a cada instante, no passo de quem anda: rumo ao ponto livre mais perto.
func _dodge(_spot: Vector2) -> Vector2:
	var here := _player.global_position
	if _clearance(here) < 8.0 or _safe.distance_to(here) > 4.0:
		var q := _exit(here)
		if q != Vector2.INF:
			_safe = q
	return here.move_toward(_safe, float(_player.call("speed_now")) / 60.0)


func _exit(from: Vector2) -> Vector2:
	for r in range(0, 320, 10):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) < 540.0 and not ArenaGrid.blocks(p, 12.0) and _clearance(p) > 10.0:
				return p
	return Vector2.INF


## Folga até o que o golpe desenha e ainda vai ferir.
func _clearance(p: Vector2) -> float:
	var room := 12.0 * 0.6
	var best := INF
	var t: float = _mech.t
	var soon := INF # pontos em sequência: conta a leva que vem agora
	for i in _mech.spot.size():
		if _mech.spot_done[i] == 0:
			soon = minf(soon, _mech.spot_t[i])
	for i in _mech.spot.size():
		if _mech.spot_done[i] == 0 and _mech.spot_t[i] < soon + 0.5:
			best = minf(best, p.distance_to(_mech.spot[i]) - _mech.spot_r[i] - room)
	for i in _mech.shot.size():
		var ahead: float = 0.9 + maxf(0.0, _mech.shot_t[i] - t)
		if _mech.shot_kind[i] == _m.CYCLONE:
			for k in 10:
				var u: float = maxf(0.0, t - _mech.shot_t[i]) + 0.05 * k
				best = minf(best, (_mech.call("cyclone", i, u) as Vector2).distance_to(p) - _mech.shot_r[i] - room)
			continue
		if _mech.shot_t[i] - t > 0.5:
			continue
		var a: Vector2 = _mech.shot[i] + _m.foot_of(_mech.shot_kind[i])
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, a + _mech.shot_v[i] * ahead).distance_to(p) - _mech.shot_r[i] - room)
	var first := INF
	for i in _mech.cut.size():
		if _mech.cut_done[i] == 0:
			first = minf(first, _mech.cut_t[i])
	for i in _mech.cut.size():
		if _mech.cut_done[i] == 0 and _mech.cut_t[i] < first + 0.1:
			var h: Vector2 = _mech.cut_d[i] * _mech.cut_len * 0.5
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.cut[i] - h, _mech.cut[i] + h).distance_to(p) - _mech.width * 0.5 - room)
	match int(_mech.what):
		_m.FLARE:
			var o: Vector2 = _mech.dash_from
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, o, o + _mech.dash_dir * _mech.dash_free).distance_to(p) - _mech.width * 0.5 - room)
		_m.WRAP:
			for k in 60:
				best = minf(best, (_mech.call("wrap_at", k / 60.0) as Vector2).distance_to(p) - _mech.width * 0.5 - room)
		_m.CANNON: # o leque inteiro que ainda falta varrer
			var left: float = signf(_mech._turn) * _mech.size * 1.1 * clampf(1.0 - (t - _mech.tele) / _mech.act, 0.0, 1.0)
			for k in 24:
				var d := Vector2.from_angle(_mech.spin + left * k / 23.0)
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.at + d * 40.0, _mech.at + d * _mech.dash_len).distance_to(p) - _mech.width * 0.5 - room)
	return best


func _ready_mech() -> void:
	_mech.call("clear_attack")
	_mech.pools.phase.fill(0)
	_mech.pools.left.fill(1.0e6)
	_mech.pools.el[0] = 0
	_mech.pools.el[1] = 1
	_mech.statues.cool.fill(0.0)
	_mech.statues.t.fill(-1.0)
	_mech.cracks = 0
	_mech.drunk = 0.0
	_mech._hit_cd = 0.0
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


## O que era do salão saiu do mapa.
func _swept(when: String) -> void:
	for n in get_first_node_in_group("world").get_children():
		if n.is_queued_for_deletion():
			continue
		for s in ["blackthorn_marks", "blackthorn_egg", "blackthorn_pearl"]:
			_check(n.get_script() != load("res://scripts/%s.gd" % s), "%s: sobrou %s" % [when, s])
	_check(_ev.pools.stop and _ev.nest == -1 and not _ev.playing() and _ev.charge_h.is_empty(), "%s: a maré do salão ainda roda" % when)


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
	for n in _scene.find_children("*", "", true, false): # quem solta a horda: aqui só a do check
		if n.get_script() == load("res://scripts/easy_phase.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_ev = _run.get_node("Event")
	_check(_ev != null, "o evento do mapa é a maré")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
	_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251), "Johto no elenco")
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "8 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## Chão do salão em passos de 16 px, contando as peças: tudo se alcança, e sem pisar em bacia nenhuma a rocha firme é uma só.
func _routes() -> void:
	for firm: bool in [false, true]: # firme: a pior troca, com todas as bacias fechadas ao mesmo tempo
		var r := 12.0 if firm else float(root.get_node("Balance").get("horde_radius"))
		var free := {}
		for y in range(BlackthornLayout.HALL.position.y * 2, BlackthornLayout.HALL.end.y * 2):
			for x in range(BlackthornLayout.HALL.position.x * 2, BlackthornLayout.HALL.end.x * 2):
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0
				if _open(p, r) and (not firm or BlackthornLayout.pool(p) < 0):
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
		_check(lost == 0, "firme %s: %d lugares fechados%s" % [firm, lost, where])


func _open(p: Vector2, r: float) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if not BlackthornLayout.inside(p + q):
			return false
	return not _solid(p, r)


## Na arena, só por rocha firme: chega-se às quatro lajes e à ilha do meio.
func _arena_routes() -> void:
	var start := Vector2i(0, 14)
	var seen := {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var p := _center() + Vector2(t + d) * 16.0
			if seen.has(t + d) or ArenaGrid.blocks(p, 12.0) or int(_mech.call("at_pool", p)) >= 0 or p.distance_to(_center()) > float((_battle.get("arena") as Node).get("radius")) - 50.0:
				continue
			seen[t + d] = true
			open.append(t + d)
	_check(seen.has(Vector2i.ZERO), "a ilha do meio se alcança")
	for s in 4:
		var q: Vector2 = _mech.statues.plate[s] - _center()
		_check(seen.has(Vector2i((q / 16.0).round())), "a laje %d se alcança" % s)
		_check(ArenaGrid.blocks(_mech.statues.at[s], 4.0), "a estátua %d é sólida" % s)


## Peça sólida em `p`, pela planta inteira (o passo 2 confere com Obstacles).
func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in BlackthornArt.all():
		if spot.z >= BlackthornArt.LOW or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in BlackthornArt.bases():
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + BlackthornArt.BASE_Y)) < b.z + r:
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
		printerr("check_blackthorn_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_blackthorn_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
