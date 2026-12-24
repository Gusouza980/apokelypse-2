extends SceneTree

## Ginásio de Goldenrod, da Whitney (plano docs/plans/2026-12-24-johto.md, J5).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_goldenrod_gym.gd [-- --fall]
## Confere, no mapa: rotas (toda a galeria alcançável, com as vitrines inteiras; peça sólida e com colisão igual à da bola); a conta
## do ricochete (300 partidas: nunca atravessa nada, o ângulo é exato); elenco do tema; a mira não anda e o caminho travado é o que
## acontece; a bola fere o jogador e atropela a horda; batida direta trinca a vitrine e de tabela quebra e solta o baú; a virada traz
## a segunda Miltank e as duas, batendo, soltam leite que cura.
## No final: o que era do mapa sai; o piso da arena é um só; a equipe na ordem, com vida e todos os golpes; a bola de corda deixa
## Exposto, mais tempo de tabela, e interrompe o leite; o leite completo cura e o dano o quebra; o Rolamento bate no pilar e
## derruba a Miltank; a vitória grava. `--fall`: a derrota não grava.

const SITE := "goldenrod_gym"
const Gen := preload("res://scripts/world_gen.gd")
const TEAM: Array[int] = [36, 210, 203, 241]
const REST := 0
const AIM := 1
const ROLL := 2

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
var _want := PackedVector2Array()
var _n := 0
var _m := 0
var _hp := 0.0
var _member := 0
var _direct := 0.0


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
			_paths()
			_cast()
			_next()
		2: # a mira não anda; travada, o caminho desenhado é o que acontece
			var b := _ball(0)
			if _wait == 1:
				b.position = Vector2(300, 60)
				_player.global_position = Vector2(160, 420)
				_ev.call("start", _player.global_position)
				_at = b.position
				_want.clear()
				return false
			if int(b.get("state")) == AIM:
				_check(b.position.distance_to(_at) < 0.1, "na mira ela não sai do lugar")
				if bool(b.get("locked")):
					_player.global_position = Vector2(0, 860) # sair depois da trava não muda a pista
					_want = _path(b).points.duplicate()
				return false
			_check(_wait > 110, "aviso curto: %d quadros" % _wait)
			_check(_want.size() == 4, "três trechos desenhados: %d" % (_want.size() - 1))
			_m = 0
			_next()
		3:
			var b := _ball(0)
			if int(b.get("level")) > _m and _m < 3:
				_m += 1
				_check(_near_any(b.position, _want[_m], 14.0), "batida %d em %s, o aviso dizia %s" % [_m, b.position, _want[_m]])
			if int(b.get("state")) == ROLL:
				_check(_path(b).fits(b.position.move_toward(Vector2.ZERO, 1.0)) or _path(b).rects.all(func(r: Rect2) -> bool: return not r.grow(-2.0).has_point(b.position)), "dentro de parede em %s" % b.position)
				_check(_wait < 800, "o rolamento não acaba")
				return false
			_check(_m == 3 and int(_ev.get("bounces")) >= 3, "três batidas no lugar marcado")
			_check(float(b.get("dizzy")) > 0.0, "no fim ela senta tonta")
			_next()
		4: # fere o jogador e atropela a horda
			var b := _ball(0)
			if _wait == 1:
				_player.set("dev_god", false)
				_player.global_position = Vector2(-40, 60)
				_hp = float(_player.get("hp"))
				b.position = Vector2(300, 60)
				b.call("aim", _player.global_position)
				for k in 5:
					_horde.call("spawn", k, Vector2(100 + k * 14, 60))
				_n = int(_ev.get("crushed"))
				_ev.set("_roll_t", 0.0)
				b.call("launch")
				return false
			_player.global_position = Vector2(-40, 60)
			if b.position.x > -200.0 and _wait < 200:
				return false
			var lost := (_hp - float(_player.get("hp"))) / float(_player.get("max_hp"))
			_check(lost > 0.05 and lost < 0.45, "dano da bola: %.3f" % lost)
			_check(int(_ev.get("crushed")) >= _n + 3, "a horda na pista apanha: %d" % (int(_ev.get("crushed")) - _n))
			_player.set("dev_god", true)
			_horde.call("clear")
			b.call("rest", 0.0, 1000.0)
			_next()
		5: # vitrine: direta trinca
			if _wait == 1:
				_shoot_case(0)
				return false
			if GoldenrodLayout.broken[0] == GoldenrodLayout.WHOLE:
				_check(_wait < 200, "não bateu na vitrine")
				return false
			_check(GoldenrodLayout.broken[0] == GoldenrodLayout.CRACKED and (_ev.get("chests") as Array).is_empty(), "direta, só trinca")
			_shoot_case(1)
			_ball(0).set("level", 1)
			_next()
		6: # de tabela quebra
			if GoldenrodLayout.broken[1] == GoldenrodLayout.WHOLE:
				_check(_wait < 200, "não bateu na segunda vitrine")
				return false
			_check(GoldenrodLayout.broken[1] == GoldenrodLayout.OPEN, "de tabela, quebra")
			_check((_ev.get("chests") as Array).size() == 1, "e o prêmio fica no lugar")
			var t := GoldenrodLayout.CASES[1].position + Vector2i(1, 1)
			_check(GoldenrodLayout.tile(t.x, t.y) == Gen.FLOOR and _reach(Vector2i(0, 2)).has(t), "dá para pegar o prêmio")
			_check(_path(_ball(0)).on[int(_ev.get("_first_case")) + 1] == 0, "e a bola passa por ali")
			_ball(0).call("rest", 0.0, 1000.0)
			_player.global_position = Vector2(0, 60)
			_time(271.0)
			_next()
		7: # virada
			if not bool(_ev.get("turned")):
				_check(_wait < 60, "sem virada aos 270 s")
				return false
			_check((_ev.get("balls") as Array).size() == 2, "duas Miltank")
			_horde.call("clear")
			_ball(0).position = Vector2(-220, 200)
			_ball(1).position = Vector2(220, 200)
			for k in 2:
				_ball(k).call("aim", Vector2(0, 200))
				_ball(k).call("launch")
			_player.global_position = Vector2(0, 480)
			_next()
		8:
			if int(_ev.get("crashes")) == 0:
				_check(_wait < 90, "as duas não se bateram")
				return false
			_check(int(_ball(0).get("state")) == REST and int(_ball(1).get("state")) == REST, "as duas param tontas")
			_check((_ev.get("bottles") as Array).size() == 3, "três garrafas")
			_player.set("hp", float(_player.get("max_hp")) * 0.5)
			_next()
		9:
			if _wait < 40:
				return false
			var bottles := _ev.get("bottles") as Array
			if bottles.size() == 3:
				_hp = float(_player.get("hp"))
				_player.global_position = (bottles[0] as Node2D).position
				_check(_wait < 100, "a garrafa não foi bebida")
				return false
			_check(float(_player.get("hp")) > _hp + float(_player.get("max_hp")) * 0.03, "o leite cura")
			_time(479.5)
			_step = 20
			_wait = 0
	return false


func _ball(k: int) -> Node2D:
	return (_ev.get("balls") as Array)[k]


func _path(b: Node) -> GoldenrodPath:
	return b.get("path")


## Perto de `at`: a bola já pode ter andado um passo depois da batida.
func _near_any(p: Vector2, at: Vector2, lim: float) -> bool:
	return p.distance_squared_to(at) < lim * lim


func _shoot_case(c: int) -> void:
	var r := GoldenrodLayout.px(GoldenrodLayout.CASES[c])
	var b := _ball(0)
	_player.global_position = Vector2(0, 700)
	b.position = r.get_center() + Vector2(0, 200)
	b.call("aim", r.get_center())
	b.call("launch")
	_ev.set("_roll_t", 0.0)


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
			_arena_paths()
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
				if _member == 0:
					_step = 30 if not _fall else 40
					_wait = 0
					return false
				body.set("hp", float(body.get("max_hp")) * 0.45)
			_player.global_position = _center() + Vector2.from_angle(PI * 0.25 + 0.5 * sin(_wait * 0.012)) * 380.0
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
				_check(_all_away(), "nenhuma bola em campo na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 2800, "pagamento: %s" % [(_run.get("_payout") as Dictionary).get("site", {})])
			return _finish()
		30: # bola de corda, direta
			if _wait == 1:
				_quiet()
				_n = int(_mech.get("toy_hits"))
				_throw_at(Vector2(-380, 0), Vector2(0, 0), 0)
				return false
			if int(_mech.get("toy_hits")) == _n:
				_body().global_position = _center()
				_check(_wait < 200, "a bola não pegou o Pokémon")
				return false
			_check(float(_body().get("taken_k")) > 1.0 and int(_brain().get("op")) == GymMonOp.RECOVER, "ele fica Exposto")
			_direct = float(_brain().get("_op_t"))
			_check(_all_away(), "a bola acaba no acerto")
			_next()
		31: # de tabela: mais tempo
			if _wait == 1:
				_quiet()
				_n = int(_mech.get("bank_hits"))
				_throw_at(Vector2(-380, 0), Vector2(0, 0), 1)
				return false
			if int(_mech.get("bank_hits")) == _n:
				_body().global_position = _center()
				_check(_wait < 200, "de tabela a bola não pegou")
				return false
			_check(float(_brain().get("_op_t")) > _direct + 0.8, "de tabela dura mais: %.1f e %.1f s" % [_brain().get("_op_t"), _direct])
			_next()
		32: # a bola fere o jogador; na fúria são duas
			if _wait == 1:
				_quiet()
				_body().global_position = _center() + Vector2(0, -400)
				_player.set("dev_god", false)
				_hp = float(_player.get("hp"))
				_player.global_position = _center() + Vector2(0, 60)
				_throw_at(Vector2(-300, 60), Vector2(0, 60), 0)
				return false
			_body().global_position = _center() + Vector2(0, -400)
			if _wait < 80:
				_player.global_position = _center() + Vector2(0, 60)
				return false
			_check(float(_player.get("hp")) < _hp, "a bola de corda fere o jogador")
			_player.set("dev_god", true)
			_mech.call("_clear")
			_mech.call("set_rage", true)
			_mech.call("_throw", _player.global_position)
			var up := 0
			for b in _mech.get("toys") as Array:
				up += int(int(b.get("state")) == AIM)
			_check(up == 2, "fúria: duas bolas, vieram %d" % up)
			_mech.call("set_rage", false)
			_mech.call("_clear")
			_brain().set("_rest", 0.5)
			_body().set("hp", float(_body().get("max_hp")) * 0.45)
			_step = 21 # agora os golpes da Clefable
			_wait = 1
		33: # leite interrompido pela bola
			if _wait == 1:
				_quiet()
				_body().set("hp", float(_body().get("max_hp")) * 0.4)
				_body().global_position = _center() # longe dos pilares
				_player.global_position = _center() + Vector2(0, 480)
				_move("milk-drink")
				return false
			if _wait == 50:
				_check(int(_brain().get("op")) == GymMonOp.CHANNEL, "bebendo")
				_n = int(_mech.get("milks"))
				_mech.set("_boss_cd", 0.0)
				_throw_at(_off() + Vector2(-120, 0), _off(), 0)
			if _wait > 50 and int(_mech.get("milks")) > _n:
				_check(float(_body().get("hp")) < float(_body().get("max_hp")) * 0.42, "sem cura")
				_next()
				return false
			_check(_wait < 160, "a bola não interrompeu o leite")
		34: # leite quebrado pelo dano, e depois inteiro
			if _wait == 1:
				_quiet()
				_m = int(_brain().get("channels_broken"))
				_move("milk-drink")
			if _wait >= 50 and _wait < 58: # cada golpe tem teto (1% da vida)
				_body().call("hurt", float(_body().get("max_hp")) * 0.06, "check")
			if _wait < 70:
				return false
			_check(int(_brain().get("channels_broken")) == _m + 1, "o dano quebra a garrafa")
			_quiet()
			_hp = float(_body().get("hp"))
			_move("milk-drink")
			_next()
		35:
			if _wait < 240:
				return false
			_check(float(_body().get("hp")) > _hp + float(_body().get("max_hp")) * 0.05, "o leite inteiro cura")
			_next()
		36: # Rolamento contra o pilar
			var post: Vector2 = (_mech.get("post_at") as PackedVector2Array)[2]
			if _wait == 1:
				_quiet()
				_body().global_position = post + Vector2(-260, 0)
				_player.global_position = post + Vector2(120, 0)
				_n = int(_mech.get("knocks"))
				_move("rollout")
				_check(not _body().visible and int((_mech.get("cow") as Node).get("state")) == AIM, "ela se enrola")
				return false
			if int(_mech.get("knocks")) == _n:
				_player.global_position = post + Vector2(120, 0)
				_check(_wait < 300, "não bateu no pilar")
				return false
			_check(_body().visible and float(_body().get("taken_k")) > 1.0, "o pilar a deixa Exposta")
			_check((_mech.get("post_rest") as PackedFloat32Array)[2] > 10.0, "e racha")
			_check(not ArenaGrid.blocks(_body().global_position, 10.0), "de pé fora do pilar")
			_next()
		37: # Rolamento sem pilar aceso: acaba sozinho
			if _wait == 1:
				_quiet()
				_mech.set("post_rest", PackedFloat32Array([90.0, 90.0, 90.0, 90.0]))
				_body().global_position = _center() + Vector2(-100, 0)
				_player.global_position = _center() + Vector2(100, 40)
				_move("rollout")
				return false
			if int((_mech.get("cow") as Node).get("state")) != REST:
				_check(_wait < 600, "o Rolamento não acaba")
				return false
			_check(_body().visible and _body().global_position.distance_to(_center()) < 640.0, "volta à vista, dentro da arena")
			_drop_member()
		40: # derrota no meio do ricochete
			if _wait == 10:
				_quiet()
				_throw_at(Vector2(-380, 0), Vector2(0, 300), 0)
			if _wait == 24:
				_player.call("hurt", 1.0e9, "check")
			if _wait < 160:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			_check(paused or _all_away(), "a derrota congela a luta") # o cartão de fim pausa a cena
			_swept("na derrota")
			return _finish()
	return false


## GymMon.op, sem carregar o GymMon antes dos autoloads.
class GymMonOp:
	const CHANNEL := 4
	const RECOVER := 5


func _brain() -> Node:
	return _battle.get("brain")


func _off() -> Vector2:
	return _body().global_position - _center()


## Ninguém golpeia nem joga bola até o passo mandar.
func _quiet() -> void:
	_mech.call("_clear")
	_mech.set("_t", 1.0e9)
	_mech.set("_boss_cd", 0.0)
	_mech.set("post_rest", PackedFloat32Array([0, 0, 0, 0]))
	_brain().call("halt")
	_brain().set("op", 0)
	_brain().set("_rest", 1.0e9)
	_body().set("hold_t", 0.0)
	_body().set("taken_k", 1.0)


## Uma bola de corda já rolando de `from` para `to` (em relação ao centro), com o Pokémon em `to` e `level` batidas.
func _throw_at(from: Vector2, to: Vector2, level: int) -> void:
	var b: Node2D = (_mech.get("toys") as Array)[0]
	b.set("gone", false)
	b.position = _center() + from
	b.call("aim", _center() + to)
	b.call("launch")
	b.set("level", level)
	if _step < 32:
		_body().global_position = _center() + to
		_player.global_position = _center() + Vector2(0, 480)


func _all_away() -> bool:
	for b in _mech.get("toys") as Array:
		if int(b.get("state")) != REST:
			return false
	return int((_mech.get("cow") as Node).get("state")) == REST


func _move(id: String) -> void:
	var kit := Gyms.legend_of(SITE).team[_member].kit
	for k in kit.size():
		if kit[k].id == id:
			_brain().call("_kit_start", k)


func _data_team() -> Array[int]:
	var out: Array[int] = []
	for r: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/regions.json")) as Dictionary)["regions"]:
		for st: Dictionary in r["sites"]:
			if str(st["id"]) == SITE:
				for d: float in st["gym"]["team"]:
					out.append(int(d))
	return out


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


## O que era do mapa saiu.
func _swept(when: String) -> void:
	for kind in ["GoldenrodMilk", "Chest"]:
		for n in _scene.find_children(kind + "*", "", true, false):
			_check(n.is_queued_for_deletion() or not (n as Node2D).visible or kind == "Chest", "%s: sobrou %s" % [when, n.name])
	_check((_ev.get("balls") as Array).is_empty() and (_ev.get("chests") as Array).is_empty() and (_ev.get("bottles") as Array).is_empty(), "%s: sobrou coisa do mapa" % when)
	_check(_ev.get("marks") == null and int(_ev.get("phase")) == 0, "%s: a pista do mapa continua" % when)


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
	_time(70.0)
	(_ev.get("balls") as Array)[0].call("rest", 0.0, 1000.0)


## Tiles alcançáveis a partir de `from` a pé, contando as peças sólidas como o jogo conta (raio do jogador).
func _reach(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if seen.has(q) or GoldenrodLayout.tile(q.x, q.y) != Gen.FLOOR:
				continue
			if Obstacles.blocks((Vector2(q) + Vector2(0.5, 0.5)) * 32.0, 12.0):
				continue
			seen[q] = true
			open.append(q)
	return seen


func _routes() -> void:
	var seen := _reach(Vector2i(0, 2))
	var hall := GoldenrodLayout.HALL
	var lost := 0
	for y in range(hall.position.y, hall.end.y):
		for x in range(hall.position.x, hall.end.x):
			var t := Vector2i(x, y)
			if GoldenrodLayout.tile(x, y) == Gen.FLOOR and not seen.has(t) and not Obstacles.blocks((Vector2(t) + Vector2(0.5, 0.5)) * 32.0, 12.0):
				print("fechado: ", t)
				lost += 1
	_check(lost == 0 and seen.size() > 4500, "piso fechado por peça: %d tiles, %d abertos" % [lost, seen.size()])
	# Corredor de 3 tiles em volta de tudo que é ilha: a horda e o jogador passam juntos.
	for group: Array[Rect2i] in [GoldenrodLayout.KIOSKS, GoldenrodLayout.CASES]:
		for r in group:
			for y in range(r.position.y - 2, r.end.y + 2):
				for x in range(r.position.x - 2, r.end.x + 2):
					if not r.has_point(Vector2i(x, y)):
						_check(seen.has(Vector2i(x, y)) or Obstacles.blocks((Vector2(x, y) + Vector2(0.5, 0.5)) * 32.0, 12.0), "ilha encostada em parede: %s" % r)
	for spot in GoldenrodArt.PLACED:
		var foot := Vector2(spot.x, spot.y)
		_check(GoldenrodLayout.inside(foot + Vector2(0, -4)), "peça fora do piso: %s" % spot)
		if spot.z < GoldenrodArt.LOW:
			_check(Obstacles.blocks(foot + Vector2(0, GoldenrodArt.BASE_Y), 4.0), "peça %d sem colisão em %s" % [spot.z, spot])


## A conta do ricochete, com a lista de peças do mapa: nunca entra em nada, reflete no eixo e sempre bate em algo.
func _paths() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var path := GoldenrodPath.new()
	path.ball = 30.0
	_ev.call("fill", path)
	for k in 300:
		var from := Vector2(r.randf_range(-1300, 1300), r.randf_range(-940, 940))
		if not path.fits(from):
			continue
		path.solve(from, Vector2.from_angle(r.randf() * TAU), 12)
		_walk(path, k)


func _arena_paths() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 6
	var path: GoldenrodPath = (_mech.get("cow") as Node).get("path")
	for k in 200:
		var from := _center() + Vector2.from_angle(r.randf() * TAU) * r.randf() * 560.0
		if path.fits(from):
			path.solve(from, Vector2.from_angle(r.randf() * TAU), 12)
			_walk(path, k)
	path.points.clear()
	path.hits.clear()


func _walk(path: GoldenrodPath, k: int) -> void:
	for i in path.hits.size():
		var a := path.points[i]
		var b := path.points[i + 1]
		_check(path.hits[i] != GoldenrodPath.NONE and b.is_finite(), "partida %d: trecho %d sem batida" % [k, i])
		var d := (b - a).normalized()
		var out := path.dirs[i]
		if path.hits[i] >= 0 or path.round_r <= 0.0:
			_check(a.distance_to(b) < 1.0 or absf(absf(out.x) - absf(d.x)) < 0.01 and absf(absf(out.y) - absf(d.y)) < 0.01, "partida %d: ângulo errado na batida %d" % [k, i])
		var n := int(a.distance_to(b) / 6.0)
		for q in n:
			var p := a.lerp(b, (q + 0.5) / n)
			for j in path.rects.size():
				_check(path.on[j] == 0 or not path.rects[j].grow(-0.5).has_point(p), "partida %d: atravessa a peça %d em %s" % [k, j, p])
			if path.round_r > 0.0:
				_check(p.distance_to(path.mid) < path.round_r - path.ball + 0.5, "partida %d: fora da arena" % k)
			else:
				_check(path.room.grow(-path.ball + 0.5).has_point(p), "partida %d: fora da galeria" % k)


## O piso da arena é um só, com os pilares.
func _arena_routes() -> void:
	var c := _center()
	var from := Vector2i(5, 7)
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if not seen.has(q) and (Vector2(q) * 32.0).length() < 600.0 and not ArenaGrid.blocks(c + Vector2(q) * 32.0, 12.0):
				seen[q] = true
				open.append(q)
	var all := 0
	for y in range(-20, 21):
		for x in range(-20, 21):
			var p := c + Vector2(x, y) * 32.0
			all += int(p.distance_to(c) < 600.0 and not ArenaGrid.blocks(p, 12.0))
	_check(seen.size() == all and all > 900, "piso da arena partido: %d de %d" % [seen.size(), all])


func _cast() -> void:
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	for s in 6:
		var r := RandomNumberGenerator.new()
		r.seed = 100 + s
		var cast: Object = load("res://scripts/run_cast.gd").call("roll", r, -1, "normal", 1.29, theme)
		var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
		_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251), "semente %d sem Johto no elenco" % s)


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
		printerr("check_goldenrod_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_goldenrod_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
