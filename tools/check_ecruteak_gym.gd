extends SceneTree

## Ginásio de Ecruteak, do Morty (plano docs/plans/2026-12-24-johto.md, J7).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ecruteak_gym.gd [-- --fall]
## Confere, no mapa, para as três arrumações dos biombos, com a colisão do jogo: todo piso firme alcançável sem pisar em chão falso;
## todo chão falso dentro da luz da própria vela, e vela com lugar firme para acender; nenhum biombo sobre chão falso ou castiçal.
## Depois: passar acende; o fantasma sopra e a vela volta; o chão falso racha, derruba, cobra vida e devolve ao piso firme; quem flutua
## sobre o buraco aceso cai; a vela de mão; a virada avisa, troca, apaga as de longe e refaz só o que mudou.
## No final: o que era do mapa sai; piso da arena; equipe, vida e todos os golpes; alçapão; quatro velas deixam Exposto; a sombra do
## Gengar não entra na luz e a vela a arranca; o mergulho acaba sozinho; a vitória grava. `--fall`: a derrota não grava.

const SITE := "ecruteak_gym"
const Gen := preload("res://scripts/world_gen.gd")
const TEAM: Array[int] = [200, 93, 302, 94]

var _scene: Node
var _run: Node
var _words: GDScript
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
			_solid(0)
			_step = 11
			_wait = 0
		11: # as outras duas arrumações e de volta à primeira
			if _wait == 1:
				_n = (_n + 1) % EcruteakLayout.PLANS
				EcruteakLayout.plan = _n
				(get_first_node_in_group("clearing_map") as Node).call("retile", EcruteakLayout.HALL)
			if _wait < 90:
				return false
			_solid(_n)
			_wait = 0
			if _n == 0:
				_step = 2
		2: # acender
			var at := EcruteakLayout.candle_px(0)
			if _wait == 1:
				_check((_ev.get("lives") as PackedInt32Array).count(0) == EcruteakLayout.CANDLES.size(), "o teatro começa apagado")
				_player.global_position = at + Vector2(0, 40)
				return false
			if _wait < 40:
				return false
			_check(_life(0) == 3 and (_ev.get("power") as PackedFloat32Array)[0] > 0.99, "passar pelo castiçal o acende")
			_player.global_position = at + Vector2(0, 40)
			_ghost()
			_next()
		3: # soprar
			_player.global_position = EcruteakLayout.candle_px(0) + Vector2(260, 40)
			_hold_foe(0, EcruteakLayout.candle_px(0) + Vector2(30, 0))
			if _life(0) == 3:
				_check(_wait < 200, "o fantasma não sopra")
				return false
			if _life(0) > 0:
				_check(_wait < 500, "a vela não apaga")
				return false
			_check(_wait > 300, "apagou depressa demais: %d quadros" % _wait)
			_horde.call("clear")
			_player.global_position = EcruteakLayout.candle_px(0) + Vector2(0, 40)
			_next()
		4: # reacende depois da fumaça; recupera a chama
			if _wait == 30:
				_check(_life(0) == 0, "com fumaça não pega")
			if _wait < 120:
				return false
			_check(_life(0) == 3, "reacende")
			_next()
		5: # chão falso: racha, cai, volta
			var r := EcruteakLayout.FALSE[_patch()]
			var mid := (Vector2(r.position) + Vector2(r.size) * 0.5) * 32.0
			if _wait == 1:
				_player.set("dev_god", false)
				_player.global_position = _firm(r)
				return false
			if _wait == 10:
				_at = _player.global_position
				_hp = float(_player.get("hp"))
				_n = int(_marks().get("falls"))
				_player.global_position = mid
			if _wait == 18:
				_check(float(_marks().get("crack")) > 0.05 and int(_marks().get("falls")) == _n, "antes de cair, racha")
				_player.global_position = _at # recuou a tempo
			if _wait == 60:
				_check(int(_marks().get("falls")) == _n and float(_marks().get("crack")) == 0.0, "quem recua não cai")
				_player.global_position = mid
			if _wait > 60 and _wait < 82:
				_player.global_position = mid
			if _wait == 110:
				_check(int(_marks().get("falls")) == _n + 1, "ficar em cima derruba")
			if _wait < 170:
				return false
			var lost := (_hp - float(_player.get("hp"))) / float(_player.get("max_hp"))
			_check(lost > 0.05 and lost < 0.1, "a queda custa 8%% da vida: %.3f" % lost)
			_check(_player.visible and not bool(_ev.call("fake", _player.global_position)), "volta ao piso firme")
			_player.set("dev_god", true)
			_next()
		6: # a horda que flutua cai no buraco aceso
			var i := _patch()
			var r := EcruteakLayout.FALSE[i]
			var mid := (Vector2(r.position) + Vector2(r.size) * 0.5) * 32.0
			if _wait == 1:
				_player.global_position = _firm(r)
				var lives: PackedInt32Array = _ev.get("lives")
				lives[EcruteakLayout.FALSE_CANDLE[i]] = 0
				_ev.set("lives", lives)
				var cool: PackedFloat32Array = _ev.get("_cool")
				cool.fill(3.0)
				_ev.set("_cool", cool)
				_n = int(_ev.get("foe_falls"))
				_ghost()
			_hold_foe(0, mid)
			if _wait == 60:
				_check(int(_ev.get("foe_falls")) == _n, "no escuro ninguém cai")
				_ev.call("light", EcruteakLayout.FALSE_CANDLE[i])
			if int(_ev.get("foe_falls")) == _n:
				_check(_wait < 160, "aceso, quem flutua cai")
				return false
			_horde.call("clear")
			_next()
		7: # vela de mão
			var h := EcruteakLayout.HANDS[0]
			if _wait == 1:
				_player.global_position = Vector2(h) * 32.0 + Vector2(16, 24)
				return false
			if _wait == 6:
				_check(float(_ev.get("hand")) > 20.0 and is_equal_approx(_words.heavy, 0.9), "pega a vela e o passo encurta")
				_player.global_position = EcruteakLayout.candle_px(0) + Vector2(400, 300)
				_ev.set("hand", 0.1)
			if _wait < 30:
				return false
			_check(float(_ev.get("hand")) == 0.0 and _words.heavy == 1.0, "a vela acaba e o passo volta")
			_check((_marks().get("hands") as PackedByteArray)[0] == 0, "o suporte fica vazio por um tempo")
			for i in EcruteakLayout.CANDLES.size():
				_ev.call("light", i)
			_player.global_position = Vector2(0, 60)
			_time(270.5)
			_next()
		8: # virada
			if not bool(_ev.get("turned")):
				_check(_wait < 60, "sem virada aos 270 s")
				return false
			_player.global_position = Vector2(0, 60)
			if int(_ev.get("swaps")) == 0:
				_check(int(_marks().get("next")) == 1 or float(_ev.get("warning")) <= 0.0, "o aviso mostra a próxima")
				_check(_wait < 260, "a troca não veio")
				return false
			_check(_wait > 140, "aviso curto: %d" % _wait)
			_check(EcruteakLayout.plan == 1, "segunda arrumação")
			_check((_ev.get("_queue") as Array).size() < 40, "refaz só o que mudou: %d pedaços" % (_ev.get("_queue") as Array).size())
			_check(int(_ev.get("blown")) > 8 and (_ev.get("lives") as PackedInt32Array).count(0) < EcruteakLayout.CANDLES.size(), "o vento apaga as de longe, não as de perto")
			_next()
		9:
			if not (_ev.get("_queue") as Array).is_empty() or _wait < 90:
				_check(_wait < 200, "o mapa não acabou de se refazer")
				return false
			_solid(1)
			var ok := 0
			for r in EcruteakLayout.FALSE: # ponto de volta que a troca fez falso: acha piso firme
				var at: Vector2 = _marks().call("_firm", (Vector2(r.position) + Vector2(r.size) * 0.5) * 32.0)
				ok += int(not bool(_ev.call("fake", at)) and EcruteakLayout.tile(EcruteakLayout.tile_of(at).x, EcruteakLayout.tile_of(at).y) == Gen.FLOOR)
			_check(ok == EcruteakLayout.FALSE.size(), "volta da queda fora do piso firme: %d de %d" % [ok, EcruteakLayout.FALSE.size()])
			_player.global_position = EcruteakLayout.screen_px(1, 2) + Vector2(20, EcruteakArt.BASE_Y)
			_ev.set("_freed", 0)
			_step = 12
			_wait = 0
		12:
			if _wait < 40:
				return false
			_check(not Obstacles.blocks(_player.global_position, 8.0), "preso no biombo que parou em cima")
			_time(479.5)
			_step = 20
			_wait = 0
	return false


func _marks() -> Node:
	return _ev.get("marks")


func _life(i: int) -> int:
	return (_ev.get("lives") as PackedInt32Array)[i]


## Um fantasma que flutua, na vaga 0.
func _ghost() -> void:
	_horde.call("clear")
	var dexes: PackedInt32Array = _horde.get("species_dex")
	var journal: Node = root.get_node("Journal")
	var ghost := (journal.get("types") as Array).find("ghost")
	for s in dexes.size():
		var t: Vector2i = journal.call("dex_types", dexes[s])
		if t.x == ghost or t.y == ghost:
			_horde.call("spawn", s, _player.global_position + Vector2(300, 0))
			return
	_check(false, "elenco sem fantasma")


func _hold_foe(i: int, at: Vector2) -> void:
	if int(_horde.get("count")) > i:
		var pos: PackedVector2Array = _horde.get("pos")
		pos[i] = at
		_horde.set("pos", pos)
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = 500.0
		_horde.set("hp", hp)


## Um chão falso da primeira arrumação, longe dos cofres.
func _patch() -> int:
	for i in EcruteakLayout.FALSE.size():
		if EcruteakLayout.FALSE_PLANS[i] & 1 == 1 and EcruteakLayout.FALSE[i].size.x >= 4 and EcruteakLayout.FALSE[i].size.y >= 4:
			return i
	return 0


## Piso firme encostado no chão falso `r`.
func _firm(r: Rect2i) -> Vector2:
	for d: Vector2i in [Vector2i(r.position.x + 1, r.end.y + 1), Vector2i(r.position.x - 2, r.position.y + 1), Vector2i(r.end.x + 1, r.position.y + 1)]:
		var p := (Vector2(d) + Vector2(0.5, 0.5)) * 32.0
		if EcruteakLayout.tile(d.x, d.y) == Gen.FLOOR and not Obstacles.blocks(p, 14.0):
			return p
	return Vector2.ZERO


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
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 3000, "pagamento: %s" % [(_run.get("_payout") as Dictionary).get("site", {})])
			return _finish()
		30: # quatro velas
			if _wait == 1:
				_quiet()
				_player.global_position = _center() + Vector2(0, 480)
				for i in 3:
					_mech.call("light", i)
				return false
			if _wait == 20:
				_check(int(_mech.get("binds")) == 0, "três não bastam")
				_player.global_position = _posts()[3] + Vector2(56, 0)
			if int(_mech.get("binds")) == 0:
				_check(_wait < 60, "as quatro não prendem")
				return false
			_check(float(_body().get("taken_k")) > 1.0 and int(_brain().get("op")) == GymMonOp.RECOVER, "ele fica Exposto")
			_check((_mech.get("burn") as PackedFloat32Array).count(0.0) == 4 and float(_mech.get("dark")) > 5.0, "as velas se apagam e descansam")
			_next()
		31: # descanso: não acende; depois, sim; queima e apaga
			if _wait == 1:
				_player.global_position = _posts()[0] + Vector2(56, 0)
			if _wait == 30:
				_check((_mech.get("burn") as PackedFloat32Array)[0] == 0.0, "no descanso não pega")
				_mech.set("dark", 0.0)
			if _wait == 40:
				_check((_mech.get("burn") as PackedFloat32Array)[0] > 14.0, "volta a acender")
				_player.global_position = _center() + Vector2(0, 480)
				var burn: PackedFloat32Array = _mech.get("burn")
				burn[0] = 0.3
				_mech.set("burn", burn)
			if _wait < 70:
				return false
			_check((_mech.get("burn") as PackedFloat32Array)[0] == 0.0, "a vela acaba")
			_next()
		32: # alçapão
			var trap: Vector2 = (_mech.get("trap_at") as PackedVector2Array)[0]
			if _wait == 1:
				_player.set("dev_god", false)
				_player.global_position = trap + Vector2(0, -90)
			if _wait == 20:
				_hp = float(_player.get("hp"))
			if _wait >= 20 and _wait < 44:
				_player.global_position = trap
			if _wait < 130:
				return false
			var lost := (_hp - float(_player.get("hp"))) / float(_player.get("max_hp"))
			_check(lost > 0.05 and lost < 0.1, "cair no alçapão custa 8%%: %.3f" % lost)
			_check(_player.visible and not bool(_mech.call("fake", _player.global_position)), "e devolve ao palco")
			_player.set("dev_god", true)
			_brain().set("_rest", 0.5)
			_body().set("hp", float(_body().get("max_hp")) * 0.45)
			_step = 21 # agora os golpes da Misdreavus
			_wait = 1
		33: # a sombra não entra na luz
			var post := _posts()[2]
			if _wait == 1:
				_quiet()
				_mech.call("reset")
				_body().global_position = post + Vector2(-260, 0)
				_player.global_position = post + Vector2(0, 60)
				_mech.call("light", 2)
				_move("shadow-dive")
				return false
			_player.global_position = post + Vector2(0, 60)
			if _wait < 330:
				if int(_mech.get("dive")) == 2:
					_n = 1
					_check(not _body().visible, "o corpo some")
					_check((_mech.get("shade") as Vector2).distance_to(post) > 130.0, "a sombra entrou na luz")
				return false
			_check(_n == 1, "o mergulho não aconteceu")
			_next()
		34: # acaba sozinho, cansado
			if int(_mech.get("dive")) != 0:
				_check(_wait < 300, "o mergulho não acaba")
				return false
			if _wait < 190 and int(_brain().get("op")) != GymMonOp.RECOVER:
				return false
			_check(_body().visible and int(_brain().get("op")) == GymMonOp.RECOVER, "volta à vista e fica cansado")
			_next()
		35: # acender com a sombra perto a arranca
			var post := _posts()[1]
			if _wait == 1:
				_quiet()
				_mech.call("reset")
				_n = int(_mech.get("yanks"))
				_body().global_position = post + Vector2(-220, 0)
				_player.global_position = post + Vector2(-100, 60)
				_move("shadow-dive")
				return false
			if _wait < 110:
				_player.global_position = post + Vector2(-100, 60)
				return false
			_player.global_position = post + Vector2(-50, 50)
			if int(_mech.get("yanks")) == _n:
				_check(_wait < 130, "a vela não arranca a sombra")
				return false
			_check(_body().visible and float(_body().get("taken_k")) > 1.0, "arrancada, fica Exposta")
			_check(not ArenaGrid.blocks(_body().global_position, 10.0), "de pé fora do castiçal")
			_next()
		36: # as quatro com a sombra no chão: Exposto mais longo
			if _wait == 1:
				_quiet()
				_mech.call("reset")
				_body().global_position = _center()
				_player.global_position = _center() + Vector2(0, 480)
				_move("shadow-dive")
				return false
			if _wait == 80:
				_check(int(_mech.get("dive")) == 2, "mergulhado")
				var burn: PackedFloat32Array = _mech.get("burn")
				burn.fill(9.0)
				_mech.set("burn", burn)
			if _wait < 84:
				return false
			_check(_body().visible and float(_brain().get("_op_t")) > 3.8, "preso no corpo por mais tempo: %.1f" % float(_brain().get("_op_t")))
			_drop_member()
		40: # derrota no meio do mergulho
			if _wait == 10:
				_quiet()
				_mech.call("light", 0)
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
	_mech.call("_surface")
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


## O que era do mapa saiu.
func _swept(when: String) -> void:
	for kind in ["EcruteakMarks", "EcruteakGlow"]:
		for n in _scene.find_children(kind + "*", "", true, false):
			_check(n.is_queued_for_deletion(), "%s: sobrou %s" % [when, n.name])
	_check((_ev.get("chests") as Array).is_empty() and (_ev.get("_glows") as Array).is_empty() and _ev.get("marks") == null and _ev.get("flames") == null, "%s: sobrou coisa do mapa" % when)
	_check(_words.heavy == 1.0 and float(_ev.get("hand")) == 0.0, "%s: passo ainda lento" % when)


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
	_words = load("res://scripts/alph_words.gd")
	_horde = get_first_node_in_group("horde")
	# Sem a tela de carga, quem sorteia o elenco é a ferramenta.
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	_horde.call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "8 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## Tiles alcançáveis a partir de `from` a pé, contando as peças sólidas como o jogo conta (raio do jogador).
func _reach(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := t + d
			if seen.has(q) or EcruteakLayout.tile(q.x, q.y) != Gen.FLOOR:
				continue
			if Obstacles.blocks((Vector2(q) + Vector2(0.5, 0.5)) * 32.0, 12.0):
				continue
			seen[q] = true
			open.append(q)
	return seen


## Uma arrumação com a colisão do jogo, depois de o mapa se refazer nela: nada fecha rota.
func _solid(p: int) -> void:
	var seen := _reach(Vector2i(0, 2))
	var hall := EcruteakLayout.HALL
	var lost := 0
	for y in range(hall.position.y, hall.end.y):
		for x in range(hall.position.x, hall.end.x):
			var t := Vector2i(x, y)
			var at := (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
			var kind := EcruteakLayout.tile(x, y)
			if kind == Gen.FLOOR and not seen.has(t) and not Obstacles.blocks(at, 12.0):
				print("fechado: ", t)
				lost += 1
			elif kind == Gen.LIQUID:
				var c := EcruteakLayout.false_candle(p, t)
				_check(c >= 0 and at.distance_to(EcruteakLayout.candle_px(c)) < EcruteakLayout.light_r(c), "arrumação %d: chão falso %s fora da luz da vela %d" % [p, t, c])
				_check(not Obstacles.blocks(at, 4.0), "arrumação %d: peça sobre chão falso em %s" % [p, t])
	_check(lost == 0 and seen.size() > 4300, "arrumação %d: %d tiles firmes fechados, %d abertos" % [p, lost, seen.size()])
	for i in EcruteakLayout.CANDLES.size():
		var foot := EcruteakLayout.candle_px(i)
		_check(Obstacles.blocks(foot + Vector2(0, EcruteakArt.BASE_Y), 4.0), "castiçal %d sem colisão" % i)
		var ok := false
		for t: Vector2i in seen:
			ok = ok or ((Vector2(t) + Vector2(0.5, 0.5)) * 32.0).distance_to(foot) < 66.0
		_check(ok, "arrumação %d: castiçal %d sem lugar firme para acender" % [p, i])
	for i in EcruteakLayout.SCREENS[p].size():
		var at := EcruteakLayout.screen_px(p, i)
		for dx: float in [-80.0, 0.0, 80.0]:
			_check(Obstacles.blocks(at + Vector2(dx, EcruteakArt.BASE_Y), 4.0), "arrumação %d: biombo %d sem colisão" % [p, i])
	for v in EcruteakLayout.VAULTS:
		# O baú é sólido: vale chegar ao vizinho dele.
		_check(seen.has(EcruteakLayout.world(v, Vector2i(0, 0))) or seen.has(EcruteakLayout.world(v, Vector2i(1, 1))), "arrumação %d: baú sem caminho firme" % p)
	for h in EcruteakLayout.HANDS:
		_check(seen.has(h), "arrumação %d: suporte fora do caminho" % p)
	for spot in EcruteakArt.PLACED:
		_check(EcruteakLayout.inside(Vector2(spot.x, spot.y - 4)), "peça fora do piso: %s" % spot)
		if spot.z < EcruteakArt.LOW:
			_check(Obstacles.blocks(Vector2(spot.x, spot.y + EcruteakArt.BASE_Y), 4.0), "peça %d sem colisão em %s" % [spot.z, spot])
	print("arrumação %d: %d tiles firmes, todos alcançáveis" % [p, seen.size()])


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
		var cast: Object = load("res://scripts/run_cast.gd").call("roll", r, -1, "normal", 1.36, theme)
		var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
		_check(dexes.any(func(d: int) -> bool: return d in [200, 198, 228, 215, 197]), "semente %d sem Johto no elenco" % s)
		_check(dexes.any(func(d: int) -> bool: return d in [92, 93, 200, 353, 355]), "semente %d sem fantasma que sopre" % s)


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
		printerr("check_ecruteak_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_ecruteak_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
