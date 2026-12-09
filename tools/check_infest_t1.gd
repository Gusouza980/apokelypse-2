extends SceneTree

## Infestação (plano 2026-12-05-golpes-inseto, T1; web: enemy.js applyInfest/infestSpread/hurt): grupo, raio,
## 60% do que o atingido perdeu, escudo, golpe que mata, danos contínuos, sem repetição, chefes e duração.
## Uso: godot --headless --path . --script res://tools/check_infest_t1.gd

const BIG := 100000.0

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _infest: RefCounted
var _moves: Dictionary
var _bite := -1
var _plain := -1
var _h: Array[int] = []
var _boss: Node2D


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	return _done


func _physics_process(_delta: float) -> bool:
	if _scene == null or _done:
		return false
	_tick += 1
	if _tick < 5:
		return false
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_infest = _combat.get("infest")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		# Sem categoria, para a Defesa da espécie não mudar os números do teste.
		var bite: Dictionary = (_moves["bug-bite"] as Dictionary).duplicate()
		bite.merge({"id": "infest-test-bite", "cat": ""}, true)
		_bite = int(_combat.call("profile", bite))
		_plain = int(_combat.call("profile", {"id": "infest-test-plain", "type": "normal", "kind": "melee"}))
		_group()
		_neighbor()
		_shield()
		_kill_blow()
		_other_damage()
		_boss_joins()
		_burn_start()
		return false
	_player.global_position = Vector2.ZERO
	if _tick == 20:
		_burn_end()
		_poison_start()
	if _tick == 80:
		_poison_end()
		# Duração: 5 s, renovada para o grupo inteiro a cada acerto.
		_clear()
		_h = [_put(Vector2(400, 0)), _put(Vector2(430, 0))]
		_combat.call("strike", _h[0], 10.0, "teste", _bite)
	if _tick == 80 + 240:
		_check(_g(_h[0]) > 0 and _g(_h[1]) == _g(_h[0]), "o grupo caiu antes de 5 s")
		_combat.call("strike", _h[1], 10.0, "teste", _bite)
	if _tick == 80 + 480:
		_check(_g(_h[0]) > 0, "o acerto não renovou o grupo inteiro")
	if _tick == 80 + 550:
		_check(_g(_h[0]) == 0 and _g(_h[1]) == 0 and int(_infest.call("group_count")) == 0, "depois de 5 s sem acerto o grupo some")
		var before := _lost(_h[1])
		_combat.call("hurt", _h[0], 100.0, "teste")
		_check(_lost(_h[1]) == before, "grupo vencido ainda reparte")
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("INFEST_T1_OK")
			quit()
		_done = true
		return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


## Três no grupo (o atingido e os dois mais próximos), 60% para cada um, sem a cópia voltar.
func _group() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var far := _put(Vector2(400, 120))
	var b := _put(Vector2(430, 0))
	var c := _put(Vector2(400, -60))
	var out := _put(Vector2(600, 0))
	_combat.call("strike", a, 100.0, "teste", _bite)
	_check(_g(a) > 0 and _g(b) == _g(a) and _g(c) == _g(a), "o grupo não pegou os dois mais próximos")
	_check(_g(far) == 0 and _g(out) == 0, "o grupo passou de 3 ou do raio de 150")
	_check(int(_infest.call("size_of", _g(a))) == 3, "tamanho do grupo")
	_check(_lost(a) == 100.0, "o primeiro acerto no atingido: %s" % _lost(a))
	_check(_lost(b) == 60.0 and _lost(c) == 60.0, "60%% no primeiro acerto: %s e %s" % [_lost(b), _lost(c)])
	_check(_lost(far) == 0.0, "quem está fora não leva nada")
	_combat.call("strike", b, 50.0, "teste", _bite)
	_check(_lost(a) == 130.0 and _lost(b) == 110.0 and _lost(c) == 90.0, "reparte a partir de qualquer membro, sem eco: %s %s %s" % [_lost(a), _lost(b), _lost(c)])
	# O grupo está cheio: quem é atingido por fora abre outro.
	_combat.call("strike", far, 10.0, "teste", _bite)
	_check(_g(far) > 0 and _g(far) != _g(a), "grupo cheio deveria abrir outro")
	# Golpe de outro tipo não liga ninguém.
	_clear()
	a = _put(Vector2(400, 0))
	b = _put(Vector2(430, 0))
	_combat.call("strike", a, 100.0, "teste", _plain)
	_check(_g(a) == 0 and _lost(b) == 0.0, "golpe sem infest ligou o alvo")


## Sozinho abre um grupo com vaga; o próximo atingido ao lado entra nele.
func _neighbor() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	_combat.call("strike", a, 10.0, "teste", _bite)
	var g := _g(a)
	_check(g > 0 and int(_infest.call("size_of", g)) == 1, "alvo sozinho fica num grupo de 1")
	var b := _put(Vector2(500, 0))
	_combat.call("strike", b, 10.0, "teste", _bite)
	_check(_g(b) == g and int(_infest.call("size_of", g)) == 2 and _lost(a) == 16.0, "o novo entra no grupo vizinho: %s" % _lost(a))
	var c := _put(Vector2(900, 0))
	_combat.call("strike", c, 10.0, "teste", _bite)
	_check(_g(c) > 0 and _g(c) != g, "longe demais abre outro grupo")


## O que o escudo absorve não se reparte; o escudo de quem recebe absorve a cópia.
func _shield() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(430, 0))
	var c := _put(Vector2(400, -40))
	_set_shield(a, 40.0)
	_set_shield(c, 1000.0)
	_combat.call("strike", a, 100.0, "teste", _bite)
	_check(_lost(a) == 60.0 and _lost(b) == 36.0, "só reparte o que chega à vida: %s e %s" % [_lost(a), _lost(b)])
	_check(_lost(c) == 0.0, "o escudo de quem recebe não absorveu")
	_set_shield(a, 1000.0)
	_combat.call("strike", a, 100.0, "teste", _bite)
	_check(_lost(b) == 36.0, "golpe todo no escudo não reparte")


## O golpe que mata ainda se reparte, só com a vida que restava; quem morre sai do grupo.
func _kill_blow() -> void:
	_clear()
	var extra := _put(Vector2(-900, 0))
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(430, 0))
	var c := _put(Vector2(400, -40))
	_set_hp(a, 50.0)
	_combat.call("strike", a, 500.0, "teste", _bite)
	var g := _g(b)
	_check(not bool(_combat.call("is_alive", a)), "deveria morrer")
	_check(_lost(b) == 30.0 and _lost(c) == 30.0, "o golpe que mata reparte a vida que restava: %s" % _lost(b))
	_check(g > 0 and int(_infest.call("size_of", g)) == 2, "quem morre sai do grupo")
	# Compactação (swap-remove): a marca acompanha o alvo.
	_horde.call("hurt", _i(extra), 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_check(_g(b) == g and _g(c) == g, "a marca não acompanhou o swap-remove")
	_combat.call("hurt", b, 10.0, "teste")
	_check(_lost(c) == 36.0, "reparte depois da compactação: %s" % _lost(c))
	_horde.call("clear")
	_check(int(_infest.call("group_count")) == 0, "clear() deixou grupo")


## Qualquer fonte de dano reparte: aqui, dano direto sem perfil.
func _other_damage() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(430, 0))
	_combat.call("strike", a, 1.0, "teste", _bite)
	var before := _lost(b)
	_combat.call("hurt", a, 200.0, "Bomba")
	_check(_lost(b) - before == 120.0, "dano sem golpe reparte: %s" % (_lost(b) - before))


## Chefes (nós) entram no grupo e repartem nos dois sentidos.
func _boss_joins() -> void:
	_clear()
	_boss = Node2D.new()
	_boss.set_script(load("res://scripts/wild_enemy.gd"))
	_scene.add_child(_boss)
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info: Dictionary
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	_boss.call("setup", info)
	_boss.global_position = Vector2(400, 40)
	_boss.set_process(false)
	var a := _put(Vector2(400, 0))
	var ref := int(_combat.call("ref_of", _boss))
	_combat.call("strike", a, 100.0, "teste", _bite)
	_check(int(_boss.get("infest")) == _g(a) and _g(a) > 0, "o chefe não entrou no grupo")
	_check(is_equal_approx(BIG - float(_boss.get("hp")), 60.0), "o chefe leva 60%%: %s" % (BIG - float(_boss.get("hp"))))
	_combat.call("hurt", ref, 50.0, "teste")
	_check(_lost(a) == 130.0, "o dano no chefe reparte na horda: %s" % _lost(a))
	var g := _g(a)
	_boss.call("hurt", 1.0e12, "teste")
	_check(int(_infest.call("size_of", g)) == 1, "chefe morto ficou no grupo")
	_boss.queue_free()


func _burn_start() -> void:
	_clear()
	_h = [_put(Vector2(400, 0)), _put(Vector2(430, 0))]
	_combat.call("strike", _h[0], 1.0, "teste", _bite)
	_combat.call("ignite", _h[0], 5)


## Um tique de queimadura (5 × `burn_damage_per_stack`) repartido a 60%. Soma-se ao 1 do acerto (que reparte 1).
## (Antes do plano 2026-12-06-balanceamento-fogo-fantasma o tique valia 10 e o resultado era 11 e 7.)
func _burn_end() -> void:
	var tick: float = 5.0 * float(root.get_node("Balance").get("burn_damage_per_stack"))
	_check(is_equal_approx(_lost(_h[0]), tick + 1.0) and is_equal_approx(_lost(_h[1]), tick * 0.6 + 1.0), "queimadura reparte: %s e %s" % [_lost(_h[0]), _lost(_h[1])])


func _poison_start() -> void:
	_clear()
	_h = [_put(Vector2(400, 0)), _put(Vector2(430, 0))]
	_combat.call("strike", _h[0], 1.0, "teste", _bite)
	_combat.call("poison", _h[0], 8)


func _poison_end() -> void:
	var own := _lost(_h[0]) - 1.0
	var other := _lost(_h[1]) - 1.0
	_check(own > 0.0 and other > 0.0 and absf(other - own * 0.6) <= 2.0, "veneno reparte: %s e %s" % [own, other])


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_infest.call("reset")


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	_set_hp(h, BIG)
	_horde.call("stun_for", _i(h), 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _set_hp(h: int, value: float) -> void:
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = value
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)


func _set_shield(h: int, value: float) -> void:
	var shields: PackedFloat64Array = _horde.get("shield")
	var times: PackedFloat64Array = _horde.get("shield_t")
	shields[_i(h)] = value
	times[_i(h)] = 600.0
	_horde.set("shield", shields)
	_horde.set("shield_t", times)


func _g(h: int) -> int:
	return int(_infest.call("group_of", h))


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
