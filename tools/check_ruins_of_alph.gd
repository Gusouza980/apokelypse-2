extends SceneTree

## Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ruins_of_alph.gd [-- --fall]
## Confere, nas câmaras: terreno (todo chão alcançável, peça sólida não fecha rota nem encosta em laje, cofre só pela porta);
## elenco; ordem das letras, letra errada e troca de palavra, com os pés e não só pela função; o efeito de cada palavra e a volta
## ao normal; a horda enterra a letra e o jogador varre; o cofre abre; a virada; FIM, DOR e NÃO, e a palavra desfeita.
## No final: as câmaras saem do mapa; uma barra de vida; os sete golpes saem; cada um fere onde se vê e poupa a saída; o obelisco
## para o RAIO e o OLHO; as três palavras do jogador expõem o núcleo; a vitória grava. `--fall`: a derrota não grava.

const SITE := "ruins_of_alph"
const Gen := preload("res://scripts/world_gen.gd")
const EMPTY := Vector2(-300, 40) ## chão da câmara central longe das lajes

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
var _n := 0
var _k := 0
var _hp := 0.0
var _x := 0.0


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 9000:
		_check(false, "preso neste passo")
	if _fail != "":
		return _finish()
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if _step >= 30:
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
				_jump(30)
				return false
			_terrain()
			_cast()
			_player.global_position = EMPTY
			_next()
		2: # peça por peça: a colisão do jogo é a da planta, e a de chão não tem
			if _k >= AlphArt.PLACED.size():
				_k = 0
				_player.global_position = EMPTY
				get_first_node_in_group("clearing_map").call("warp_to", EMPTY)
				_next()
				return false
			var spot := AlphArt.PLACED[_k]
			get_first_node_in_group("clearing_map").call("warp_to", Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_k += 1
		3: # os pés escrevem: L, letra errada (P no meio da palavra não troca depois da 2ª), U, Z
			if _wait == 1:
				_check(int(_ev.get("asked")) == 0 and _letter() == "L", "a primeira pedida é o L de LUZ")
				_walk_on("L")
			elif _wait == 4:
				_check(int(_ev.get("typed")) == 1 and _letter() == "U", "L pisado, pede o U")
				_player.global_position = EMPTY
			elif _wait == 6:
				_walk_on("S") # não começa palavra: nada muda
			elif _wait == 9:
				_check(int(_ev.get("typed")) == 1 and _letter() == "U", "letra errada não apaga nem conta")
				_walk_on("P")
			elif _wait == 12:
				_check(int(_ev.get("asked")) == 1 and int(_ev.get("typed")) == 1 and _letter() == "E", "no começo, o P troca para PESO")
				_walk_on("L")
			elif _wait == 15:
				_check(int(_ev.get("asked")) == 0 and int(_ev.get("typed")) == 1, "e o L volta para LUZ")
				_walk_on("U")
			elif _wait == 18:
				_check(int(_ev.get("typed")) == 2, "U pisado")
				_walk_on("P")
			elif _wait == 21:
				_check(int(_ev.get("asked")) == 0 and int(_ev.get("typed")) == 2, "com duas letras a palavra não troca")
				_foes(6)
				_walk_on("Z")
			elif _wait == 40:
				_check(int(_ev.get("spoken")) == 0 and int(_ev.call("next_slab")) == -1, "LUZ vale e as letras dormem")
				_check(_boon() > 1.1, "LUZ: dano a mais (%s)" % _boon())
				_check(_slowed(), "LUZ: a horda fica lenta")
				_check(float(get_first_node_in_group("atmosphere").get("player_light")) > 500.0, "LUZ: a luz cresce")
				_ev.set("left", 0.01)
			elif _wait == 44:
				_check(int(_ev.get("spoken")) == -1 and float(_ev.get("rest")) > 5.0, "a palavra acaba e as letras descansam")
				_check(is_equal_approx(_boon(), 1.0), "o dano volta")
				_check(int(_ev.get("asked")) == 1, "a próxima pedida é PESO")
				_player.global_position = EMPTY
			elif _wait == 46:
				_walk_on("P")
			elif _wait == 49:
				_check(int(_ev.get("typed")) == 0, "letra dormindo não conta")
				_ev.set("rest", 0.0)
				_player.global_position = EMPTY
				_next()
		4: # PESO
			if _wait == 2:
				_x = float(_player.call("speed_now"))
				_foes(4)
				_hp = _horde.get("shots").get("shot_speed")
			if _wait >= 4 and _wait <= 16 and _wait % 4 == 0:
				_walk_on("PESO"[_wait / 4 - 1])
			if _wait < 30:
				return false
			_check(int(_ev.get("spoken")) == 1, "PESO vale")
			_check(absf(float(_player.call("speed_now")) / _x - 0.85) < 0.02, "PESO: o jogador pesa (%s)" % (float(_player.call("speed_now")) / _x))
			_check(float(_horde.get("shots").get("shot_speed")) < _hp * 0.6, "PESO: os tiros ficam lentos")
			_check(_slowed() and _boon() > 1.4, "PESO: horda lenta e golpes pesados")
			_ev.set("left", 0.01)
			_next()
		5: # volta, e ECO
			if _wait == 4:
				_check(is_equal_approx(_heavy(), 1.0) and is_equal_approx(float(_horde.get("shots").get("shot_speed")), _hp), "PESO acaba: velocidades de volta")
				_ev.set("rest", 0.0)
				_player.global_position = EMPTY
			if _wait >= 8 and _wait <= 16 and _wait % 4 == 0:
				_walk_on("ECO"[_wait / 4 - 2])
			if _wait == 20:
				_check(int(_ev.get("spoken")) == 2, "ECO vale")
				_horde.call("clear")
				_horde.call("spawn", 0, EMPTY + Vector2(0, 60))
				_horde.get("hp")[0] = 1000.0
				_horde.get("max_hp")[0] = 1000.0
				_n = int(_ev.get("echoes"))
				_hp = _horde.get("hp")[0]
				var combat: Node = root.get_node("Combat") # pelo caminho dos golpes de verdade
				combat.call("strike", combat.call("nearest_ref", EMPTY + Vector2(0, 60)), 100.0, "check", -1)
			if _wait == 30:
				_check(int(_ev.get("echoes")) == _n, "o eco demora")
			if _wait < 50:
				return false
			_check(int(_ev.get("echoes")) > _n, "o golpe se repete")
			_ev.set("left", 0.01)
			_horde.call("clear")
			_next()
		6: # a horda enterra; o jogador varre
			if _wait == 4:
				_check(not bool(_ev.get_script().get("echo_on")), "ECO acaba")
				_ev.set("rest", 0.0)
				_ev.set("asked", 0)
				_player.global_position = EMPTY
				_n = int(_ev.get("buried_n"))
				_k = 0
			if _wait <= 4:
				return false
			if _wait < 260 and int(_ev.get("buried_n")) == _n:
				_player.global_position = EMPTY
				_horde.call("clear")
				for i in 5:
					_horde.call("spawn", 0, _slab("L") + Vector2(-16 + i * 8, 0))
				return false
			if int(_ev.get("typed")) == 0 and _wait < 400:
				_check(int(_ev.get("buried_n")) > _n, "a horda enterra a letra")
				_horde.call("clear")
				_k += 1
				if _k == 1:
					_walk_on("L")
				if _k == 6:
					_check(int(_ev.get("typed")) == 0, "letra enterrada não conta na hora")
				return false
			if _wait < 260 and int(_ev.get("typed")) == 0:
				return false
			_check(int(_ev.get("swept")) == 1 and int(_ev.get("typed")) == 1, "parado em cima, varre e a letra conta")
			_check(_k > 30, "varrer leva tempo: %d" % _k)
			_player.global_position = EMPTY
			_ev.set("typed", 0)
			_next()
		7: # cada canto: o dial responde e o cofre abre
			var d := _n if _wait > 1 else 1
			if _wait == 1:
				_n = 1
			if _wait % 24 == 2:
				_ev.set("rest", 0.0)
				_player.global_position = AlphLayout.DIALS[d]
				_check(_reach(_tile(AlphLayout.DIALS[d])).get(_tile(_vault(d - 1)), false) == false, "cofre %d fechado" % d)
				_ev.set("asked", 0)
			for k in 3:
				if _wait % 24 == 6 + k * 4:
					_check(int(_ev.get("dial")) == d, "o dial do canto %d assume" % d)
					_player.global_position = AlphLayout.slab(d, AlphLayout.LETTERS.find("LUZ"[k])) - Vector2(0, 6)
			if _wait % 24 == 20:
				_check(int(_ev.get("spoken")) == 0 and AlphLayout.opened[d - 1] == 1, "a palavra abre o cofre %d" % d)
				_check(_reach(_tile(AlphLayout.DIALS[d])).has(_tile(_vault(d - 1))), "dá para entrar no cofre %d" % d)
				_ev.call("_end_word")
				_n += 1
				if _n > 4:
					_player.global_position = EMPTY
					_next()
		8: # virada
			if _wait == 2:
				_check(not bool(_ev.get("turned")), "antes dos 300 s, nada")
				_time(301.0)
			if _wait < 8:
				return false
			_check(bool(_ev.get("turned")), "os Unown acordam aos 300 s")
			_player.global_position = EMPTY
			if int(_ev.get("curse")) < 0:
				_check(_wait < 500, "nenhuma palavra vermelha em 8 s")
				return false
			_ev.call("_clear_curse")
			var fits := 0 # perto do dial, onde o jogador vive, a palavra quase sempre acha lugar
			for i in 40:
				_player.global_position = Vector2.from_angle(i * 2.4) * (30.0 + i * 8.0)
				fits += int(bool(_ev.call("begin_curse", i % 3)))
				_ev.call("_clear_curse")
			_check(fits >= 34, "a palavra vermelha só coube em %d de 40 lugares" % fits)
			_player.global_position = EMPTY
			_ev.set("_next_curse", 1000.0)
			_next()
		9: # desfazer
			if _wait == 1:
				_player.global_position = EMPTY
				_check(bool(_ev.call("begin_curse", 0)), "há lugar para as letras")
				for at: Vector2 in _ev.get("curse_at"):
					_check(not Obstacles.blocks(at, 20.0) and AlphLayout.inside(at), "letra vermelha em chão livre")
			if int(_ev.get("curse_n")) < 1 and int(_ev.get("undone")) == 0:
				_player.global_position = (_ev.get("curse_at") as PackedVector2Array)[2] - Vector2(0, 6)
				_check(int(_ev.get("undone")) == 0, "letra ainda não escrita não desfaz")
				return false
			if int(_ev.get("undone")) == 0:
				_player.global_position = (_ev.get("curse_at") as PackedVector2Array)[0] - Vector2(0, 6)
				_check(_wait < 400, "não desfez")
				return false
			_check(int(_ev.get("curse")) == -1 and int(_ev.get("cursed")[0]) == 0, "desfeita não vale")
			_next()
		10: # FIM: sombra fere, fora dela não
			if _wait == 1:
				_player.global_position = EMPTY
				_player.set("dev_god", false)
				_player.set("max_hp", 1.0e6)
				_player.set("hp", 1.0e6)
				_ev.call("begin_curse", 0)
				_horde.call("clear")
			_horde.call("clear")
			_ev.set("_next_curse", 1000.0)
			if int(_ev.get("cursed")[0]) == 0:
				_check(_wait < 700, "FIM não veio")
				_player.global_position = EMPTY
				return false
			_player.global_position = EMPTY
			if not (_ev.get("rock_at") as PackedVector2Array).is_empty():
				return false
			var lost := 1.0e6 - float(_player.get("hp"))
			_check(lost > 10.0 and lost < 90.0, "a pedra fere quem fica: %s" % lost)
			_player.set("dev_god", true)
			_next()
		11: # DOR e NÃO
			if _wait == 1:
				_ev.set("curse", 1)
				_ev.call("_fire_curse", _player)
				_check(float(_ev.get("fury")) > 5.0, "DOR enfurece")
				_ev.set("rest", 0.0)
				_ev.call("write", 1)
				_ev.set("curse", 2)
				_ev.call("_fire_curse", _player)
			if _wait < 4:
				return false
			_check(int(_ev.get("spoken")) == -1 and is_equal_approx(_heavy(), 1.0), "NÃO cala a palavra")
			_check(float(_ev.get("hush")) > 5.0 and int(_ev.call("next_slab")) == -1, "e as letras dormem")
			_ev.set("hush", 0.0)
			_ev.call("write", 1) # o final chega com PESO valendo e palavra vermelha no chão
			_ev.call("begin_curse", 1)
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
			_swept("no final")
			_check(get_nodes_in_group("chest").filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem baú")
			var kit := Gyms.legend_of(SITE).team[0]
			_check(Gyms.legend_of(SITE).team.size() == 1 and kit.dex == 201, "uma barra de vida só")
			var want := kit.hp * float(root.get_node("RunConfig").call("boss_hp_mul")) * Regions.threat_of(SITE)
			_check(absf(float(_body().get("max_hp")) - want) < 2.0, "vida: %s, esperado %s" % [_body().get("max_hp"), want])
			_check(_battle.find_children("*", "AlphSwarm", true, false).size() <= 1 and (_mech.get("art") as Node).get_child_count() == 1, "o enxame é um nó só")
			(_battle.get("brain") as Node).set("_rest", 1.0e9)
			if _fall:
				_player.set("dev_god", false)
				_jump(50)
			else:
				_player.set("max_hp", 1.0e6)
				_player.set("hp", 1.0e6)
				_n = 0
				_k = 0
				_next()
		31: # cada golpe: fica onde fere, depois na saída
			var ids: Array[String] = ["raio", "anel", "chuva", "onda", "muro", "olho", "fim"]
			if _n >= ids.size():
				_next()
				return false
			return _probe(ids[_n])
		32: # obelisco para o RAIO e o OLHO
			var post: Vector2 = (_mech.get("post_at") as PackedVector2Array)[1]
			if _wait == 1:
				_player.set("dev_god", false)
				_body().global_position = _center() + Vector2(0, post.y - _center().y)
				_player.global_position = post + Vector2(64, 0)
				_hp = float(_player.get("hp"))
				_cast_move("olho")
				_check(int(_mech.get("word")) != 0, "OLHO saiu")
			_player.global_position = post + Vector2(64, 0)
			if int(_mech.get("word")) != 0:
				_body().global_position = _center() + Vector2(0, post.y - _center().y)
				return false
			_check(float(_player.get("hp")) >= _hp - 0.01, "atrás do obelisco o OLHO não pega")
			_player.set("dev_god", true)
			_n = 0
			_next()
		33: # as palavras do jogador
			if _wait == 1:
				_mech.call("clear_attack")
				_mech.call("_end_word")
				_mech.set("rest", 0.0)
				_mech.set("asked", _n)
				(_battle.get("brain") as Node).call("halt")
				(_battle.get("brain") as Node).set("_rest", 1.0e9)
				_body().set("taken_k", 1.0)
				_x = float(_mech.get("breaks"))
				_player.global_position = _center()
			if _wait == 100:
				_cast_move("anel") # a palavra corta o golpe em curso
			var word: String = ["LUZ", "PESO", "ECO"][_n]
			for k in word.length():
				if _wait == 104 + k * 4:
					_player.global_position = (_mech.call("slab", AlphLayout.LETTERS.find(word[k])) as Vector2) - Vector2(0, 6)
			if _wait < 126:
				return false
			_check(int(_mech.get("breaks")) == int(_x) + 1 and int(_mech.get("spoken")) == _n, "%s escrita na arena" % word)
			_check(int(_mech.get("word")) == 0, "%s corta o golpe" % word)
			_check(bool((_battle.get("brain") as Node).call("exposed")) and float(_body().get("taken_k")) > 1.0, "%s expõe o núcleo" % word)
			if _n == 1:
				_check(float(_mech.call("pace")) < 1.0, "PESO arrasta os golpes")
			if _n == 2:
				_check(bool(_ev.get_script().get("echo_on")), "ECO repete na arena")
			_n += 1
			_wait = 0
			if _n > 2:
				_mech.call("_end_word")
				_next()
		34: # sozinho, o Enxame usa todos os golpes
			var brain: Node = _battle.get("brain")
			if _wait == 1:
				brain.call("halt")
				brain.set("_rest", 1.0)
				_body().set("hp", float(_body().get("max_hp")) * 0.28)
			_mech.set("rest", 5.0)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 300.0
			var fired: PackedInt32Array = brain.get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _wait < 8900 and fired.slice(0, kit.size()).has(0):
				return false
			print("Enxame: todos os golpes em %.0f s %s" % [_wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_mech.call("_write", 2, _battle) # morre com ECO valendo e um golpe no ar
			_body().set("taken_k", 1.0)
			_body().set("hp", 1.0)
			_body().call("hurt", 1.0e9, "check")
			_next()
		35:
			if not bool(_run.get("won")):
				_check(_wait < 400, "a queda do Enxame vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.get("word")) == 0 and int(_mech.get("spoken")) == -1, "nenhum golpe em cena na vitória")
			_check(not bool(_ev.get_script().get("echo_on")), "o ECO não sobra")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 2400, "pagamento: %s" % [(_run.get("_payout") as Dictionary).get("site", {})])
			return _finish()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_mech.call("_write", 2, _battle)
				_cast_move("chuva")
			if _wait == 20:
				_player.call("hurt", 1.0e9, "check")
			if _wait < 160:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			_swept("na derrota")
			var words: Script = _ev.get_script()
			paused = false
			_scene.free() # sair da partida com o ECO valendo não deixa nada ligado para a próxima
			_check(not bool(words.get("echo_on")) and is_equal_approx(float(words.get("heavy")), 1.0), "as palavras não sobram para a próxima partida")
			return _finish()
	return false


## Um golpe duas vezes: na primeira o jogador fica onde o desenho fere, na segunda na saída desenhada.
func _probe(id: String) -> bool:
	var body := _body()
	if _wait == 1:
		_mech.call("clear_attack")
		_mech.set("rest", 1.0e9)
		_player.set("dev_god", false)
		body.global_position = _center() + Vector2(0, -170)
		_player.global_position = _center() + Vector2(40, 90)
		_player.set("hp", 1.0e6)
		_cast_move(id)
		_check(int(_mech.get("word")) != 0, "%s não saiu" % id)
		_check(float(_mech.get("tele")) >= 0.85, "%s: aviso curto" % id)
	body.global_position = _center() + Vector2(0, -170) # parado: aqui só o golpe conta, não o toque
	var early := float(_mech.get("t")) < float(_mech.get("tele")) - 0.05
	if early and int(_mech.get("word")) != 0:
		_check(float(_player.get("hp")) >= 1.0e6 - 0.01, "%s fere no aviso" % id)
	if int(_mech.get("word")) != 0:
		_player.global_position = _stand(id, _k == 1)
		return false
	var lost := 1.0e6 - float(_player.get("hp"))
	if _k == 0:
		_check(lost > 5.0, "%s não fere quem fica: %s" % [id, lost])
	else:
		_check(lost < 0.01, "%s fere na saída: %s (acertos do golpe %d, jogador %s, núcleo %s)" % [id, lost, _mech.get("hits"), _player.global_position - _center(), body.global_position - _center()])
	_k = 1 - _k
	_n += 1 if _k == 0 else 0
	_wait = 0
	return false


func _stand(id: String, safe: bool) -> Vector2:
	var c := _center()
	var from: Vector2 = _mech.get("from")
	var dir: Vector2 = _mech.get("dir")
	var spot: PackedVector2Array = _mech.get("spot")
	match id:
		"raio":
			var to: PackedVector2Array = _mech.get("spot_to")
			if not safe:
				return c + Vector2(40, 90)
			for a in 24: # lugar longe das duas faixas
				var p := c + Vector2.from_angle(a * TAU / 24.0) * 250.0
				var far := INF
				for k in spot.size():
					far = minf(far, Geometry2D.get_closest_point_to_segment(p, spot[k], to[k]).distance_to(p))
				if far > 60.0:
					return p
		"anel":
			return from + Vector2.from_angle(float(_mech.call("gap_now")) + (0.0 if safe else PI)) * 120.0
		"chuva":
			if not safe:
				return spot[0]
			for a in 60:
				var p := c + Vector2.from_angle(a * 2.4) * (40.0 + a * 5.5)
				var far := INF
				for s in spot:
					far = minf(far, p.distance_to(s))
				if far > 72.0:
					return p
		"onda":
			var a := float(_mech.call("wave_gap", 0, 0))
			if not safe:
				return from + Vector2.from_angle(a + PI / 3.0) * 200.0
			for k in 3: # troca de abertura entre um círculo e outro
				var r := float(_mech.call("wave_r", k))
				if r < 230.0:
					return from + Vector2.from_angle(float(_mech.call("wave_gap", k, 0))) * 170.0
			return from + Vector2.from_angle(a) * 170.0
		"muro":
			return c + Vector2(-dir.y, dir.x) * (float(_mech.get("gap_at")) + (0.0 if safe else 160.0 if float(_mech.get("gap_at")) < 0.0 else -160.0))
		"olho":
			return from + (dir * 200.0 if not safe or not bool(_mech.call("locked")) else -dir * 100.0)
		"fim":
			if int(_mech.get("curse")) >= 0:
				if safe and int(_mech.get("curse_n")) > 0: # pisa numa letra: desfaz
					return spot[0] - Vector2(0, 6)
				return c + Vector2(40, 90)
			return spot[0] if spot.size() > 0 else c
	return c


func _cast_move(id: String) -> void:
	var kit := Gyms.legend_of(SITE).team[0].kit
	for k in kit.size():
		if kit[k].id == id:
			_mech.call("cast_move", kit[k], _body(), kit[k].tele, 14.0, -1)


func _body() -> Node2D:
	var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
	return b as Node2D if b != null and is_instance_valid(b) and str(_battle.get("phase")) == "fight" else null


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


## O que era das câmaras saiu do mapa, e as regras delas voltaram ao normal.
func _swept(when: String) -> void:
	for kind in ["AlphMarks", "AlphDoor"]:
		for n in _scene.find_children(kind + "*", "", true, false):
			_check(n.is_queued_for_deletion(), "%s: sobrou %s" % [when, n.name])
	_check(is_equal_approx(_heavy(), 1.0), "%s: o peso ficou" % when)
	_check(int(_ev.get("spoken")) == -1 and int(_ev.get("curse")) == -1, "%s: palavra das câmaras valendo" % when)
	_check((_ev.get("rock_at") as PackedVector2Array).is_empty(), "%s: pedras caindo" % when)
	_check((_ev.get("chests") as Array).is_empty(), "%s: cofres" % when)


# ---------------------------------------------------------------- câmaras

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
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	_horde.call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_check(is_equal_approx(float(_run.get("run_s")), 600.0), "10 minutos de horda: %s" % _run.get("run_s"))
	_check((_ev.get("chests") as Array).size() == 4 and (_ev.get("doors") as Array).size() == 4, "4 cofres e 4 portas")
	_time(70.0)


## Chão alcançável a partir de `from`, contando as peças como o jogo conta, para um corpo de raio `r`.
func _reach(from: Vector2i, r := 12.0) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if seen.has(q) or AlphLayout.tile(q.x, q.y) != Gen.FLOOR or _solid((Vector2(q) + Vector2(0.5, 0.5)) * 32.0, r):
				continue
			seen[q] = true
			open.append(q)
	return seen


## Peça sólida em `p`, pela planta inteira (Obstacles só conhece a janela em volta do jogador; o passo 2 confere as duas).
func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in AlphArt.PLACED:
		if spot.z >= AlphArt.LOW or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in AlphArt.BASES:
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + AlphArt.BASE_Y)) < b.z + r:
				return true
	return false


func _terrain() -> void:
	for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]: # o jogador e o corpo da horda
		var seen := _reach(_tile(EMPTY), r)
		var lost := 0
		var where := ""
		for y in range(AlphLayout.HALL.position.y, AlphLayout.HALL.end.y):
			for x in range(AlphLayout.HALL.position.x, AlphLayout.HALL.end.x):
				var t := Vector2i(x, y)
				if AlphLayout.tile(x, y) == Gen.FLOOR and not AlphLayout.in_vault(t) and not seen.has(t) and not _solid((Vector2(t) + Vector2(0.5, 0.5)) * 32.0, r):
					lost += 1
					where += " %s" % t
		_check(lost == 0, "raio %s: chão fechado por peça sólida: %d tiles%s" % [r, lost, where])
		for v in 4:
			_check(not seen.has(_tile(_vault(v))), "cofre %d aberto antes da hora" % v)
	for d in AlphLayout.DIALS.size():
		for k in AlphLayout.SLABS:
			var at := AlphLayout.slab(d, k)
			_check(AlphLayout.inside(at) and not _solid(at, 34.0), "laje %d do dial %d presa" % [k, d])

func _cast() -> void:
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	for s in 6:
		var r := RandomNumberGenerator.new()
		r.seed = 100 + s
		var cast: Object = load("res://scripts/run_cast.gd").call("roll", r, -1, "normal", 1.22, theme)
		var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
		_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251), "Johto no elenco")


func _letter() -> String:
	var k := int(_ev.call("next_slab"))
	return AlphLayout.LETTERS[k] if k >= 0 else ""


func _slab(letter: String) -> Vector2:
	return AlphLayout.slab(0, AlphLayout.LETTERS.find(letter))


func _walk_on(letter: String) -> void:
	_player.global_position = _slab(letter) - Vector2(0, 6)


func _tile(p: Vector2) -> Vector2i:
	return AlphLayout.tile_of(p)


func _vault(v: int) -> Vector2:
	return Vector2(AlphLayout.VAULTS[v].get_center()) * 32.0 + Vector2(-64, 48)


func _foes(n: int) -> void:
	_horde.call("clear")
	for k in n:
		_horde.call("spawn", 0, EMPTY + Vector2.from_angle(k) * 300.0)


func _slowed() -> bool:
	var slow: PackedFloat64Array = _horde.get("slow")
	return int(_horde.get("count")) > 0 and slow[0] > 0.2


func _boon() -> float:
	return float(load("res://scripts/site_boon.gd").call("mul", "fire"))


func _heavy() -> float:
	return float(_ev.get_script().get("heavy"))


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
		printerr("check_ruins_of_alph: FALHOU ", _fail)
		quit(1)
	else:
		print("check_ruins_of_alph: OK", " --fall" if _fall else "")
		quit(0)
	return true
