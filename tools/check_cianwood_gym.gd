extends SceneTree

## Ginásio de Cianwood, do Chuck (plano docs/plans/2026-12-24-johto.md, J8).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_cianwood_gym.gd [-- --fall]
## Confere no mapa: todo piso alcançável, com os leitos secos e tratando cada leito cheio (um de cada vez e os dois) como parede, pelas
## pontes; nada sólido dentro de leito; alavancas ao alcance. Segurar a alavanca abre; o aviso vem antes; a frente fere e arrasta a
## horda ao mar, poupa a margem e a ponte; leva o jogador, que sai de lado; a carga só desce com duas marcas; cheia demais, transborda;
## a virada alterna os leitos sozinha.
## No final: o que era do mapa sai; piso da arena; equipe, vida e golpes; a frente derruba; descanso da alavanca; a água protege o
## Poliwrath; o mergulho acaba sozinho ou encalha pela alavanca; a vitória grava. `--fall`: a derrota não grava.

const SITE := "cianwood_gym"
const Gen := preload("res://scripts/world_gen.gd")
const TEAM: Array[int] = [57, 237, 214, 62]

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
var _n := 0
var _hp := 0.0
var _member := 0
var _step_t := 0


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
			_cast()
			_solid()
			_next()
		2: # segurar a alavanca abre; o aviso vem antes da água
			if _wait == 1:
				_ev.set("level", 1.0)
				_player.global_position = CianwoodLayout.lever_px(2) + Vector2(30, 6)
				return false
			if _wait == 12:
				_check(_phase(0) == 0 and float(_ev.get("hold")) > 0.1, "abriu sem segurar")
			if _phase(0) == 0:
				_check(_wait < 60, "a alavanca não abre")
				return false
			_check(_phase(0) == 1 and _phase(1) == 0 and float(_ev.get("level")) < 0.1, "só o leito dela avisa, e a represa esvazia")
			_next()
		3: # quem está no leito seco, na margem e na ponte
			if _wait == 1:
				_horde.call("clear")
				_foe(CianwoodLayout.at(0, 26.0))
				_foe(Vector4(-24.0 * 32.0, -11.0 * 32.0, 0, 0))
				_foe(Vector4(-21.5 * 32.0, -15.5 * 32.0, 0, 0))
				_n = _wait
			for i in 3 if int(_ev.get("foe_hits")) == 0 else 0:
				_pin(i, [Vector2(CianwoodLayout.at(0, 26.0).x, CianwoodLayout.at(0, 26.0).y), Vector2(-24.0, -11.0) * 32.0, Vector2(-21.5, -15.5) * 32.0][i])
			if _phase(0) == 1:
				_check(int(_ev.get("foe_hits")) == 0, "ninguém apanha no aviso")
				_at.x = _wait
				return false
			_check(_at.x > 70.0, "aviso curto: %s quadros" % _at.x)
			if int(_ev.get("foe_hits")) == 0:
				_check(_wait < 400, "a frente não acerta a horda")
				return false
			_check(float((_ev.get("front") as PackedFloat32Array)[0]) >= 25.9, "acertou antes de a frente chegar")
			_next()
		4: # arrasta até o mar
			_pin(1, Vector2(-24.0, -11.0) * 32.0)
			_pin(2 if int(_horde.get("count")) > 2 else 0, Vector2(-21.5, -15.5) * 32.0) # a última toma a vaga da que caiu
			if _phase(0) == 2:
				_check(_wait < 900, "a cheia não acaba")
				return false
			_check(int(_ev.get("foe_hits")) == 1, "margem ou ponte apanhou: %d" % int(_ev.get("foe_hits")))
			_horde.call("clear")
			_next()
		5: # quem não morre na pancada chega ao mar
			if _wait == 1:
				_ev.set("level", 1.0)
				_ev.call("open", 1)
				_foe(CianwoodLayout.at(1, 20.0))
				_n = int(_ev.get("foe_drowned"))
			if _phase(1) != 0:
				if int(_horde.get("count")) > 0:
					var hp: PackedFloat64Array = _horde.get("hp")
					hp[0] = 1.0e6
					_horde.set("hp", hp)
					if float((_ev.get("front") as PackedFloat32Array)[1]) < 19.0:
						_pin(0, Vector2(CianwoodLayout.at(1, 20.0).x, CianwoodLayout.at(1, 20.0).y))
				_check(_wait < 900, "a cheia do leste não acaba")
				return false
			_check(int(_ev.get("foe_drowned")) == _n + 1, "a horda não chegou ao mar")
			_horde.call("clear")
			_next()
		6: # leva o jogador, uma ferida só, e ele sai de lado
			var g := CianwoodLayout.at(1, 26.0)
			if _wait == 1:
				_player.set("dev_god", false)
				_player.set("hp", float(_player.get("max_hp")))
				_n = int(_ev.get("hero_hits"))
				_hp = float(_player.get("hp"))
				_ev.set("level", 3.0)
				_ev.call("open", 1)
			if int(_ev.get("hero_hits")) == _n:
				_player.global_position = Vector2(g.x, g.y)
				_at = _player.global_position
				_check(_wait < 400, "a água não leva o jogador")
				_step_t = 0
				return false
			_step_t += 1
			if _step_t == 20:
				_check(_player.global_position.y > _at.y + 40.0, "não arrastou")
			if _step_t > 20 and bool(_ev.call("wet", _player.global_position)):
				_player.global_position.x += 126.0 / 60.0
				_check(_step_t < 90, "presa: não sai de lado")
				return false
			if _step_t < 21:
				return false
			var lost := (_hp - float(_player.get("hp"))) / float(_player.get("max_hp"))
			_check(int(_ev.get("hero_hits")) == _n + 1 and lost > 0.02 and lost < 0.12, "ferida da enxurrada: %.3f" % lost)
			_player.set("dev_god", true)
			_player.global_position = Vector2(0, 60)
			_next()
		7: # carga: uma marca não traz, duas trazem
			if _phase(1) != 0:
				return false
			if _n >= 0:
				_n = -1
				_wait = 1
				_ev.set("cargo", PackedInt32Array([0, 2]))
				_ev.set("riding", PackedFloat32Array([-1, -1]))
				_ev.set("landed", 0)
				_ev.set("level", 1.0)
				_ev.call("open", 1)
				return false
			if _n == -1:
				_check(int(_ev.get("landed")) == 0 and (_ev.get("cargo") as PackedInt32Array)[1] == 2, "uma marca trouxe a carga")
				_ev.set("level", 2.0)
				_ev.call("open", 1)
				_n = -2
				return false
			_check(int(_ev.get("landed")) == 1, "duas marcas trazem a carga")
			_next()
		8: # transborda
			if _wait == 1:
				_n = int(_ev.get("floods"))
				_ev.set("level", 3.0)
				_ev.set("_brim", 15.5)
			if int(_ev.get("floods")) == _n:
				_check(_wait < 300, "não transborda")
				return false
			_time(270.5)
			_next()
		9: # virada: os dois leitos, sozinhos
			if not bool(_ev.get("turned")):
				_check(_wait < 200, "sem virada aos 270 s")
				return false
			_at.x = 0.0 if _wait < 2 else _at.x
			for b in 2:
				if _phase(b) == 1:
					_at.x = float(int(_at.x) | (1 << b))
			if int(_at.x) != 3:
				_check(_wait < 3000, "a virada não alterna os leitos: %s" % _at.x)
				return false
			_time(479.5)
			_step = 20
			_wait = 0
	return false


func _phase(b: int) -> int:
	return (_ev.get("phase") as PackedInt32Array)[b]


func _foe(g: Vector4) -> void:
	_horde.call("spawn", 0, Vector2(g.x, g.y))


func _pin(i: int, at: Vector2) -> void:
	if int(_horde.get("count")) > i:
		var pos: PackedVector2Array = _horde.get("pos")
		pos[i] = at
		_horde.set("pos", pos)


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
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 3200, "pagamento: %s" % [(_run.get("_payout") as Dictionary).get("site", {})])
			return _finish()
		30: # a frente derruba quem está no leito
			var spot := Vector2(float(_mech.call("bed_x", 0)), _center().y)
			if _wait == 1:
				_quiet()
				_mech.call("reset")
				_player.global_position = _posts()[0] + Vector2(40, 60)
			if _wait == 6:
				_check(_bphase(0) == 0, "abriu sem segurar")
			if _wait > 40:
				_player.global_position = _center() + Vector2(0, 60)
			if int(_mech.get("knocks")) == 0:
				_body().global_position = spot
				_check(_wait < 260, "a frente não derruba")
				return false
			_check(int(_mech.get("pulls")) == 1 and _wait > 100, "derrubou sem aviso: %d" % _wait)
			_check(float(_body().get("taken_k")) > 1.0 and int(_brain().get("op")) == GymMonOp.RECOVER, "derrubado fica Exposto")
			_next()
		31: # descanso da alavanca
			if _n != 77 and _bphase(0) != 0:
				_check(_wait < 600, "a água da arena não escoa")
				return false
			if _n != 77:
				_n = 77
				_wait = 1
				_player.global_position = _posts()[0] + Vector2(40, 60)
			if _wait == 60:
				_check(_bphase(0) == 0 and int(_mech.get("pulls")) == 1, "a alavanca não descansa")
				_mech.set("rest", PackedFloat32Array([0, 0]))
			if _wait < 100:
				return false
			_check(_bphase(0) != 0 and int(_mech.get("pulls")) == 2, "a alavanca não volta")
			_next()
		32: # leva o jogador da arena, sem o tirar dela
			if _wait == 1:
				_mech.call("reset")
				_n = int(_mech.get("hero_hits"))
				_mech.call("open", 1)
			if _wait < 170:
				_player.global_position = Vector2(float(_mech.call("bed_x", 1)), _center().y)
				if int(_mech.get("hero_hits")) == _n:
					return false
				_wait = 170
			if _wait < 330:
				return false
			_check(int(_mech.get("hero_hits")) == _n + 1, "uma ferida por cheia")
			_check(_player.global_position.y > _center().y + 100.0 and _player.global_position.distance_to(_center()) < 660.0, "levado para o sul, dentro da arena")
			_mech.call("reset")
			_brain().set("_rest", 0.5)
			_body().set("hp", float(_body().get("max_hp")) * 0.45)
			_step = 21 # agora os golpes do Primeape
			_wait = 1
		33: # a cheia comum protege o Poliwrath
			if _wait == 1:
				_quiet()
				_mech.call("reset")
				_mech.call("set_rage", false)
				_n = int(_mech.get("knocks"))
				_player.global_position = _center() + Vector2(0, 90)
				_mech.call("open", 0)
			_body().global_position = Vector2(float(_mech.call("bed_x", 0)), _center().y)
			if not bool(_mech.get("armored")):
				_check(_wait < 260, "a água não o protege")
				return false
			_check(float(_body().get("taken_k")) < 0.7 and int(_mech.get("knocks")) == _n, "protegido, sem cair")
			_next()
		34: # fora da água, a proteção acaba; depois mergulha
			if _wait == 1:
				_body().global_position = _center() + Vector2(0, -100)
				return false
			if _wait == 6:
				_check(is_equal_approx(float(_body().get("taken_k")), 1.0) and not bool(_mech.get("armored")), "seco, volta ao normal")
				_quiet()
				_mech.call("reset")
				_body().global_position = _center() + Vector2(90, -100)
				_move("waterfall-dive")
			if _wait < 160:
				return false
			_check(int(_mech.get("dive")) == 2 and absf(_body().global_position.x - float(_mech.call("bed_x", 1))) < 40.0, "nada no leito mais perto")
			_check(float(_body().get("taken_k")) < 0.5, "na água, quase não sente")
			_next()
		35: # acaba sozinho, com cansaço
			if int(_mech.get("dive")) != 0:
				_check(_wait < 700, "o mergulho não acaba")
				return false
			if _wait < 760 and int(_brain().get("op")) != GymMonOp.RECOVER:
				return false
			_check(_body().visible and int(_brain().get("op")) == GymMonOp.RECOVER, "salta, volta à vista e fica cansado")
			_check(not ArenaGrid.blocks(_body().global_position, 10.0), "pousou dentro de peça")
			_next()
		36: # a alavanca o encalha
			if _wait == 1:
				_quiet()
				_mech.call("reset")
				_n = int(_mech.get("strands"))
				_body().global_position = _center() + Vector2(90, -60)
				_player.global_position = _center() + Vector2(0, 90)
				_move("waterfall-dive")
				return false
			if _wait < 150:
				return false
			if _wait == 150:
				_check(int(_mech.get("dive")) == 2, "não mergulhou")
				_player.global_position = _posts()[2] + Vector2(-20, 60)
			if int(_mech.get("strands")) == _n:
				_check(_wait < 200, "a comporta não o encalha")
				return false
			_check(_body().visible and float(_body().get("taken_k")) > 1.0 and float(_brain().get("_op_t")) > 3.6, "encalhado, Exposto por mais tempo: %.1f" % float(_brain().get("_op_t")))
			_check(not ArenaGrid.blocks(_body().global_position, 10.0), "encalhou dentro de peça")
			_drop_member()
		40: # derrota com a água a caminho
			if _wait == 10:
				_quiet()
				_move("karate-chop")
				_mech.call("open", 0)
			if _wait == 24:
				_player.call("hurt", 1.0e9, "check")
			if _wait < 160:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			_swept("na derrota")
			return _finish()
	return false


func _posts() -> PackedVector2Array:
	return _mech.get("post_at")


## GymMon.op, sem carregar o GymMon antes dos autoloads.
class GymMonOp:
	const RECOVER := 5


func _brain() -> Node:
	return _battle.get("brain")


## Ninguém golpeia até o passo mandar.
func _quiet() -> void:
	_mech.call("_leave")
	_brain().call("halt")
	_brain().set("op", 0)
	_brain().set("_rest", 1.0e9)
	_body().set("hold_t", 0.0)
	_body().set("taken_k", 1.0)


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


func _bphase(b: int) -> int:
	return (_mech.get("phase") as PackedInt32Array)[b]


## O que era do mapa saiu.
func _swept(when: String) -> void:
	for kind in ["CianwoodSurge", "CianwoodHud"]:
		for n in _scene.find_children(kind + "*", "", true, false):
			_check(n.is_queued_for_deletion(), "%s: sobrou %s" % [when, n.name])
	_check(_ev.get("surge") == null and _ev.get("hud") == null and _phase(0) == 0 and _phase(1) == 0, "%s: sobrou água do mapa" % when)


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
	_scene.find_child("FaseFacil", true, false).process_mode = Node.PROCESS_MODE_DISABLED # sem horda própria: os passos põem a deles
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


## Tiles alcançáveis a pé com as peças sólidas; `wall`: leitos (bits) tratados como parede, menos nas pontes.
func _reach(wall: int) -> Dictionary:
	var from := Vector2i(0, 2)
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if not seen.has(q) and _walk(q, wall):
				seen[q] = true
				open.append(q)
	return seen


func _walk(q: Vector2i, wall: int) -> bool:
	if CianwoodLayout.tile(q.x, q.y) != Gen.FLOOR or Obstacles.blocks((Vector2(q) + Vector2(0.5, 0.5)) * 32.0, 12.0):
		return false
	var b := CianwoodLayout.bed(q)
	return b < 0 or (wall & (1 << b)) == 0 or CianwoodLayout.bridge(q)


## Leitos secos e cheios: nada fecha rota, nem quem não quer molhar os pés.
func _solid() -> void:
	var hall := CianwoodLayout.HALL
	for wall in 4:
		var seen := _reach(wall)
		var lost := 0
		for y in range(hall.position.y, hall.end.y):
			for x in range(hall.position.x, hall.end.x):
				var t := Vector2i(x, y)
				if _walk(t, wall) and not seen.has(t):
					lost += 1
					if lost < 12:
						print("fechado: ", t)
		_check(lost == 0 and seen.size() > 3000, "leitos cheios %d: %d tiles fechados, %d abertos" % [wall, lost, seen.size()])
		for v in CianwoodLayout.LEVERS:
			var foot := Vector2(v.x, v.y) * 32.0 + Vector2(16, 24)
			var ok := false
			for t: Vector2i in seen:
				ok = ok or ((Vector2(t) + Vector2(0.5, 0.5)) * 32.0).distance_to(foot) < 58.0
			_check(ok, "alavanca %s fora de alcance com %d" % [v, wall])
		for t in CianwoodLayout.LANDING:
			_check(seen.has(t), "margem de chegada %s fechada com %d" % [t, wall])
		print("leitos %d: %d tiles, todos alcançáveis" % [wall, seen.size()])
	for y in range(hall.position.y, hall.end.y): # nada sólido no leito
		for x in range(hall.position.x, hall.end.x):
			if CianwoodLayout.bed(Vector2i(x, y)) >= 0 and CianwoodLayout.tile(x, y) == Gen.FLOOR:
				_check(not Obstacles.blocks((Vector2(x, y) + Vector2(0.5, 0.5)) * 32.0, 10.0), "peça no leito em %d,%d" % [x, y])


## O piso da arena é um só, com os pilares.
func _arena_routes() -> void:
	var c := _center()
	var from := Vector2i(0, 4)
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
		var cast: Object = load("res://scripts/run_cast.gd").call("roll", r, -1, "normal", 1.42, theme)
		var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
		_check(dexes.size() >= 3, "semente %d com elenco curto" % s)
		var journal: Node = root.get_node("Journal")
		var own := dexes.filter(func(d: int) -> bool:
			var t: Vector2i = journal.call("dex_types", d)
			return (journal.get("types") as Array).find("fighting") in [t.x, t.y] or (journal.get("types") as Array).find("water") in [t.x, t.y])
		_check(own.size() * 2 >= dexes.size(), "semente %d com pouco Lutador e Água: %s" % [s, dexes])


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
		printerr("check_cianwood_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_cianwood_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
