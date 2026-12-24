extends SceneTree

## Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_lake_of_rage.gd [-- --fall]
## Mapa: em cada nível (baixa, cheia e a cheia da tempestade) o lugar seco é um só, as antenas ficam no seco na baixa e debaixo d'água
## na cheia; a colisão é a da planta; todo aviso tem tempo; quem fica nas listras é levado ao seco por uma fração da vida, nunca
## morre nem fica preso; a horda de terra dá a volta e a de água nada; as três antenas se desligam parado no painel, acalmam a
## horda e enfraquecem o chefe. Entrada: inteira, com as batidas na ordem, e pulada; nada fere, nada sobra. Final: seco inteiro
## nos três níveis; cada golpe fere onde o desenho está e não a quem anda até a saída; encalha quando a água desce e quando cai no
## seco; todos os golpes saem; a vitória grava e limpa. `--fall`: a derrota não grava.

const SITE := "lake_of_rage"
const START := Vector2(0, 40)
const ROOM := 5.0 ## folga do pé do jogador contada pela mecânica (PLAYER_R * 0,4)
const LEVELS: Array[float] = [RageLayout.LOW, RageLayout.HIGH, RageLayout.FLOOD]
const BEATS: Array[String] = ["hush", "flop", "shadow", "flop", "flop", "rise", "roar", "name", "back", "end"]

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## RageTide; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant
var _m: Variant ## constantes de arena_rage.gd
var _battle: Node
var _intro: Node
var _mech: Variant
var _step := 0
var _wait := 0
var _fail := ""
var _fall := false
var _skip := false
var _n := 0
var _k := 0
var _x := 0.0
var _hits := 0
var _safe := Vector2.INF
var _tight := 0
var _at := Vector2.ZERO
var _frames := 0
var _seen := {}


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	_skip = _fall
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
		2: # a colisão do jogo é a da planta; e não muda com a maré
			var spots := RageArt.all()
			if _k >= spots.size():
				_k = 0
				RageLayout.set_level(RageLayout.LOW)
				_put(START)
				_next()
				return false
			var spot: Vector3i = spots[_k]
			_k += 1
			if spot.z >= RageArt.LOW:
				return false
			RageLayout.set_level(LEVELS[_k % 3])
			_put(Vector2(spot.x, spot.y))
			for y in 7:
				for x in 21:
					var p := Vector2(spot.x - 100 + x * 10, spot.y - 36 + y * 10)
					_check(Obstacles.relief.blocks(p, 12.0) == _solid(p, 12.0), "colisão diferente da planta em %s (peça %d)" % [p, spot.z])
			_wait = 0
		3: # um ciclo inteiro: fases na ordem, avisos com tempo, e a onda em quem ficou no banco
			if _wait == 1:
				_ev.set("phase", 0)
				_ev.set("left", 0.2)
				_seen.clear()
				_ev.set("swept", 0)
				_ev.set("carried", false)
				_put(_ev.console(0))
				_ev.set("_dry", _player.global_position)
				_player.set("dev_god", false)
				_player.set("max_hp", 100.0)
				_player.set("hp", 5.0) # quase caindo: a onda não mata
				_run.set("time", 80.0)
				_horde.call("clear")
				_foe_kind(false, RageLayout.ANTENNAS[0] + Vector2(-90, 130))
				_foe_kind(true, RageLayout.ANTENNAS[0] + Vector2(160, 110))
			for i: int in _horde.count: # longe do jogador, parados no mesmo banco
				_horde.stun[i] = 1.0
			var ph := int(_ev.phase)
			_seen[ph] = int(_seen.get(ph, 0)) + 1
			if ph <= 2 and int(_ev.swept) == 0 and _wait > 1:
				_player.global_position = _ev.console(0)
				_player.set("hp", 5.0)
				_ev.set("hold", PackedFloat32Array([0.0, 0.0, 0.0]))
			if ph == 1:
				_check(float(_ev.tell()) > 0.0 and int(_ev.swept) == 0, "o aviso vem antes da água")
			if ph < 3:
				return false
			if int(_ev.swept) == 0 or bool(_ev.carried):
				_check(_wait < 1500, "a onda não o devolve: %s" % [[_ev.swept, _ev.carried, _player.global_position, _ev.get("_to"), _seen, _run.get("state"), ph, _player.get("down")]])
				return false
			_check(int(_seen.get(1, 0)) >= 270 and int(_seen.get(2, 0)) >= 200, "5 s de aviso e 4 s de subida: %s" % _seen)
			_check(int(_ev.swept) == 1, "a onda o leva uma vez: %d" % _ev.swept)
			_check(float(_player.get("hp")) >= 1.0 and not bool(_player.get("down")), "e não mata: %s" % _player.get("hp"))
			_check(RageLayout.depth(_player.global_position, RageLayout.HIGH) <= 0.0 and not Obstacles.blocks(_player.global_position, 10.0), "fica no seco e livre: %s" % _player.global_position)
			_check(int(_ev.drowned) == 1, "a horda de terra apanha da onda, a de água não: %d" % _ev.drowned)
			_check(not _ev.reachable(0) and not _ev.reachable(1) and not _ev.reachable(2), "na cheia as antenas ficam debaixo d'água")
			_horde.call("clear")
			_next()
		4: # andar para o fundo na cheia não afoga nem cobra: a beira segura
			if _wait == 1:
				_put(Vector2(0, 230))
				_ev.set("_dry", _player.global_position)
				_player.set("hp", 100.0)
				_key(KEY_S, true)
				_key(KEY_A, true)
			if _wait < 160:
				_check(RageLayout.depth(_player.global_position) <= 0.03, "entrou no fundo em %s" % _player.global_position)
				return false
			_key(KEY_S, false)
			_key(KEY_A, false)
			_check(int(_ev.swept) == 1 and is_equal_approx(float(_player.get("hp")), 100.0), "encostar no fundo não cobra")
			_player.set("dev_god", true)
			_next()
		5: # a horda de terra chega pelos cais; a de água, nadando
			if _wait == 1:
				_ev.set("phase", 3)
				_ev.set("left", 60.0)
				_put(START)
				_horde.call("clear")
				for i in 6:
					_foe_kind(false, Vector2(-284 + i * 6, 700 + i * 20))
				for i in 6:
					_foe_kind(true, Vector2(-500 + i * 14, 500))
			for i: int in _horde.count:
				var wet := RageLayout.wet(_horde.pos[i])
				if wet and not _swims(i):
					_check(false, "bicho de terra no fundo em %s" % _horde.pos[i])
				_seen["%s%d" % ["n" if _swims(i) else "t", int((_horde.pos[i] as Vector2).distance_to(START) < 200.0)]] = true
			_player.global_position = START
			if _wait < 1500 and not (_seen.has("n1") and _seen.has("t1")):
				return false
			_check(_seen.has("n1"), "quem nada não chega na cheia")
			var left_at := []
			for i: int in _horde.count:
				if not _swims(i):
					left_at.append(_horde.pos[i])
			_check(_seen.has("t1"), "quem é de terra não chega pelos cais na cheia: %s" % [left_at])
			print("horda na cheia: chegam em %.1f s" % (_wait / 60.0))
			_horde.call("clear")
			_ev.set("left", 0.05)
			_next()
		6: # a descida avisa e a areia volta
			if int(_ev.phase) != 0:
				_check(_wait < 900, "a água não desce")
				return false
			_check(is_equal_approx(RageLayout.level, RageLayout.LOW) and _ev.reachable(0) and _ev.reachable(1) and _ev.reachable(2), "na baixa as três antenas ficam no seco")
			_k = 0
			_next()
		7: # as três antenas, parado no painel
			if _wait == 1:
				_ev.set("left", 20.0)
				_put(_ev.console(_k) + Vector2(10, 14))
				_x = float(_ev.get("_haste_px")) * float(_ev.antennas_left())
			_player.global_position = _ev.console(_k) + Vector2(10, 14)
			if int(_ev.antennas_left()) == 3 - _k:
				_check(_wait < 200, "a antena %d não desliga" % _k)
				return false
			_check(_wait > 120, "e leva mais de 2 s: %d" % _wait)
			_check(float(_ev.get("_haste_px")) * float(_ev.antennas_left()) < _x, "a horda se acalma")
			_check(_boon() > 0.05, "a vantagem vale")
			_k += 1
			_wait = 0
			if _k == 3:
				_k = 0
				_next()
		8: # o final pega o lago cheio
			if _wait == 1:
				_ev.set("phase", 3)
				_ev.set("left", 90.0)
				RageLayout.set_level(RageLayout.FLOOD)
				_put(START)
				_time(599.5)
				_jump(30)
	return false


# ---------------------------------------------------------------- final

func _final() -> bool:
	match _step:
		30: # a entrada
			_battle = _run.get_node_or_null("Gym")
			if _battle == null or str(_battle.get("phase")) != "intro":
				_check(_wait < 600, "o final não começa")
				return false
			_intro = _battle.call("intro") as Node
			_mech = (_battle.get("arena") as Node).get("mechanic")
			_m = load("res://scripts/arena_rage.gd")
			_check(_intro.get_script() == load("res://scripts/intro_rage.gd"), "a entrada é a do lago")
			_check(paused, "o jogo para durante a cena")
			_check(not (_mech.get_node("RageHud") as CanvasLayer).visible, "o painel some na cena")
			_x = float(_player.get("hp"))
			_at = _player.global_position
			_frames = 0
			_next()
		31:
			if str(_battle.get("phase")) == "intro":
				_frames += 1
				_check(int(_mech.what) == 0 and is_equal_approx(float(_player.get("hp")), _x), "nada fere durante a cena")
				_check(_player.global_position.distance_to(_at) < 0.5, "o jogador não sai do lugar")
				if _skip and _frames == 60:
					_key(KEY_SPACE, true)
				if _skip and _frames == 62:
					_key(KEY_SPACE, false)
				return false
			var beats: PackedStringArray = _intro.get("beats")
			if _skip:
				_check(_frames >= 60 and _frames < 70, "a tecla pula a cena: %d quadros" % _frames)
				_check(beats[beats.size() - 1] == "end" and beats.size() < BEATS.size(), "o pulo corta as batidas: %s" % beats)
			else:
				_check(absf(float(_frames) / 60.0 - 7.6) < 0.25, "a cena dura o roteiro: %.2f s" % (float(_frames) / 60.0))
				_check(Array(beats) == Array(BEATS), "todas as batidas, na ordem: %s" % beats)
			print("entrada %s: %d quadros" % ["pulada" if _skip else "inteira", _frames])
			_next()
		32:
			if _wait < 4:
				return false
			_check(not paused, "o jogo volta a andar")
			for n in (_battle.get("arena") as Node).get_children():
				_check(not str(n.name).begins_with("Intro") or str(n.name) == "IntroGyarados" or n.is_queued_for_deletion(), "sobrou %s" % n.name)
			var mat: ShaderMaterial = (_battle.get("arena") as Node).call("floor_material")
			_check(is_zero_approx(float(mat.get_shader_parameter("omen"))) and is_equal_approx((_mech.art.rain as Node).get("speed"), 1.0), "o vulto some e a chuva volta")
			var cam := _player.get_node("Camera") as Camera2D
			_check(not cam.top_level and cam.position == Vector2.ZERO and cam.offset == Vector2.ZERO, "a câmera volta ao jogador")
			var shots := _scene.get_node_or_null("ShotSystem") as CanvasItem
			_check(shots == null or shots.visible, "os tiros voltam")
			_next()
		33: # o Gyarados de verdade entra, e o jogador anda antes do primeiro golpe
			if _body() == null:
				_check(_wait < 200, "o Gyarados não entra")
				return false
			if _k == 0:
				_k = _wait
				_at = _player.global_position
				_key(KEY_D, true)
			_check(int(_mech.what) == 0, "golpe antes de o jogador ter o controle")
			if _wait - _k < 24:
				return false
			_key(KEY_D, false)
			_check(_player.global_position.x > _at.x + 20.0, "o jogador anda: %s" % (_player.global_position.x - _at.x))
			_check((_battle.get("arena") as Node).get_node_or_null("IntroGyarados") == null, "o ator sai quando ele nasce")
			_k = 0
			var mon := Gyms.legend_of(SITE).team[0]
			_check(mon.dex == 130 and mon.hp >= 140000.0 and mon.hp <= 160000.0 and mon.kit.size() == 7, "vida e golpes: %s, %d" % [mon.hp, mon.kit.size()])
			var cut := 1.0 if _fall or _skip else 0.79
			var whole := mon.hp * Regions.threat_of(SITE) * float(_battle.call("_cfg_num", "boss_hp_mul", 1.0))
			_check(absf(float(_body().get("max_hp")) / whole - cut) < 0.03, "vida com a dificuldade, a ameaça e as antenas: %s de %s" % [_body().get("max_hp"), whole])
			_check((_body().get_node("Sprite") as Node).get("shiny") == true, "é o vermelho")
			_swept("no final")
			for g: String in ["chest", "altar", "trap"]:
				_check(get_nodes_in_group(g).filter(func(c: Node) -> bool: return (c as Node2D).visible and (c as Node2D).global_position.distance_to(_center()) < 900.0).is_empty(), "arena sem %s" % g)
			_arena_routes()
			_quiet()
			if _fall:
				_player.set("dev_god", false)
				_jump(50)
				return false
			if _skip: # segunda partida: só a entrada pulada
				_close_scene()
				return _finish()
			_n = 0
			_next()
		34:
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _n < kit.size():
				return _probe(kit[_n])
			_n = 0
			_k = 0
			_player.set("dev_god", true)
			_next()
		35: # a cheia leva o jogador; ele nada até o fosso e encalha na descida
			if _wait == 1:
				_ready_mech()
				_tide(1)
				_mech.left = 0.3
				_player.set("dev_god", false)
				_player.set("max_hp", 100.0)
				_player.set("hp", 4.0)
				_mech.swept = 0
				_n = int(_mech.strands)
			if int(_mech.phase) < 3 and int(_mech.swept) == 0:
				_player.global_position = _center() + Vector2(0, 275)
				_player.set("hp", 4.0)
			if int(_mech.swept) > 0 and not bool(_player.get("dev_god")):
				_x = float(_player.get("hp"))
				_player.set("dev_god", true)
			if int(_mech.phase) == 3 and float(_mech.left) > 5.0 and _wait > 400:
				_check(int(_mech.swept) == 1 and _x >= 1.0 and _x < 4.0, "a onda da arena o leva e não mata: %d, %s" % [_mech.swept, _player.get("hp")])
				_check(float(_mech.depth(_player.global_position)) <= 0.0, "e o deixa no seco")
				_mech.left = 0.1
			if int(_mech.phase) == 3 and float(_mech.left) > 5.0:
				_brain().set("_rest", 1.0e9)
				return false
			if int(_mech.phase) != 0:
				_brain().set("_rest", 1.0e9)
				_check(_wait < 2400, "a maré da arena não gira: %s" % [[_mech.phase, _mech.left, _player.get("hp"), _player.get("down"), _mech.swept]])
				return false
			_check(int(_mech.strands) == _n + 1 and bool(_brain().call("exposed")), "encalha e fica Exposto: %d" % (int(_mech.strands) - _n))
			_check(float(_body().get("taken_k")) > 1.1, "recebendo mais dano")
			_check(float(_mech.depth(_body().global_position)) <= 0.0, "na areia, à vista: %s" % (_body().global_position - _center()))
			_next()
		36: # o salto no seco também o encalha
			if _wait == 1:
				_ready_mech()
				_tide(0)
				_player.set("dev_god", true)
				_player.global_position = _center() + Vector2(20, 20)
				_body().global_position = _center() + Vector2(-200, 0)
				_n = int(_mech.strands)
			if _wait == 20:
				_cast("lake-leap")
			if _wait > 20 and bool(_mech.under):
				_seen["under"] = true
				_check(not _body().visible and is_zero_approx(float(_body().get("taken_k"))), "mergulhado, só a sombra")
			if _wait < 22 or int(_mech.what) != 0:
				return false
			_check(_seen.has("under") and int(_mech.strands) == _n + 1 and _body().visible, "cai no seco e encalha")
			_next()
		37: # sozinho, usa tudo
			if _wait == 1:
				_ready_mech()
				_player.set("max_hp", 1.0e6)
				_player.set("hp", 1.0e6)
				_mech.beached = 0.0
				_body().set("hp", float(_body().get("max_hp")) * 0.22)
				_brain().set("_rest", 1.0)
			_player.global_position = _center() + Vector2.from_angle(_wait * 0.012) * 120.0
			var fired: PackedInt32Array = _brain().get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			if _wait < 12 or (_wait < 11000 and fired.slice(0, kit.size()).has(0)):
				return false
			print("todos os golpes em %.0f s %s; encalhou %d vezes, %d marés" % [_wait / 60.0, fired, _mech.strands, _mech.tides])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_check(bool(_mech.fury), "a fúria sobe a água")
			_ready_mech()
			_mech.beached = 0.0
			_cast("dragon-rage") # cai com um golpe no ar
			_body().set("taken_k", 1.0)
			_body().set("hp", 1.0)
			_body().call("hurt", 1.0e9, "check")
			_next()
		38:
			if not bool(_run.get("won")):
				_check(_wait < 600, "a queda dele vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.what) == 0, "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_close_scene()
			_next()
		39: # outra partida, com a entrada pulada
			if _wait < 4:
				return false
			_skip = true
			_open_scene()
			_next()
		40:
			if _wait < 8:
				return false
			_boot()
			_check(int(_ev.antennas_left()) == 3 and is_equal_approx(RageLayout.level, RageLayout.LOW), "partida nova, lago novo")
			_to_final()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_cast("jaws")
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


func _tide(part: int) -> void:
	_mech.phase = part
	_mech.level = RageLayout.HIGH if part >= 3 else RageLayout.LOW
	_mech.next_level = RageLayout.LOW if part >= 3 else RageLayout.HIGH
	_mech.left = 60.0


## Um golpe duas vezes: na primeira o jogador fica no desenho; na segunda anda, na velocidade dele, até a saída mais perto.
func _probe(mv: Gyms.Move) -> bool:
	var spot := _center() + Vector2(60, 40)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	if _wait == 1:
		_ready_mech()
		_tide(3 if mv.id == "whirls" else 0)
		_mech.beached = 0.0
		_player.set("dev_god", false)
		_body().global_position = _center() + Vector2(-210, -120)
		_player.global_position = spot
		_hits = int(_mech.hits)
		_tight = 0
		_safe = Vector2.INF
		_cast(mv.id)
		_check(int(_mech.what) != 0, "%s não saiu" % mv.id)
		_check(float(_mech.tele) >= 0.65, "%s: aviso curto" % mv.id)
	if int(_mech.what) != 0:
		if float(_mech.t) < float(_mech.tele) - 0.05:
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
	match id:
		"whirls":
			return _mech.whirl[0] if not _mech.whirl.is_empty() else spot
		"tail-wave":
			return _mech.wave_o[0] + Vector2.from_angle(_mech.wave_a[1]) * 190.0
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
			if p.distance_to(_center()) > 690.0 or ArenaGrid.blocks(p, 14.0) or float(_mech.depth(p)) > -0.01:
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
	var t: float = _mech.t
	for i: int in _mech.spot.size():
		if t < _mech.spot_t[i] + 0.2:
			best = minf(best, p.distance_to(_mech.spot[i]) - _mech.width - ROOM)
	var d := Vector2.from_angle(_mech.jet_a)
	var off: Vector2 = p - Vector2(0, 14) - _mech.jet_from
	match int(_mech.what):
		_m.JET:
			if _mech.jet_n > 0:
				best = absf(off.dot(Vector2(-d.y, d.x))) - _mech.width * 0.5 - ROOM
		_m.TAIL:
			for i: int in _mech.wave_o.size():
				var q: Vector2 = p - _mech.wave_o[i]
				if t > _mech.wave_t[i] and _mech.wave_r(i) > q.length() + 40.0:
					continue
				if best < INF and _mech.wave_t[i] > _x + 0.1: # um leque de cada vez: o próximo tem o vão em outro lugar
					break
				_x = _mech.wave_t[i]
				var half := minf(0.5, float(_mech.width) / maxf(60.0, q.length()) + 0.10)
				best = minf(best, (absf(angle_difference(q.angle(), _mech.wave_a[i])) - half) * q.length())
		_m.WHIRLS:
			for q: Vector2 in _mech.whirl:
				best = minf(best, p.distance_to(q) - _mech.width - ROOM - 40.0)
		_m.DRAGON:
			for i: int in _mech.head.size():
				var on: Vector2 = _mech.head[i] + Vector2.from_angle(_mech.head_a[i]) * 130.0
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, _mech.head[i], on).distance_to(p) - 60.0)
		_m.LEAP:
			best = p.distance_to(_mech.shade) - _mech.width - 30.0
		_m.HYPER:
			var ahead: float = _mech.speed * maxf(0.0, _mech.tele + _mech.act - maxf(t, _mech.tele))
			var a := fposmod(angle_difference(_mech.jet_a, off.angle()) * _mech.spin, TAU) # quanto o raio ainda gira até ele
			best = minf(a - ahead, TAU - a) * off.length() - _mech.width * 0.5 - ROOM
	return best


func _ready_mech() -> void:
	_mech.beached = 0.0
	_mech.clear_attack()
	_mech.set("_hit_cd", 0.0)
	_mech.set("_carried", false)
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


## O que era do lago saiu do mapa.
func _swept(when: String) -> void:
	for n in get_first_node_in_group("world").get_children():
		if n.is_queued_for_deletion():
			continue
		_check(not str(n.name).begins_with("RageMarks") and not str(n.name).begins_with("RageRain"), "%s: sobrou %s" % [when, n.name])
	_check(_ev.marks == null and not _ev.playing(), "%s: a maré do mapa ainda roda" % when)
	_check(is_equal_approx(RageLayout.level, RageLayout.LOW), "%s: o lago ficou cheio" % when)


## Na arena, o seco é um só em cada nível: do meio se chega a todo ele.
func _arena_routes() -> void:
	var radius: float = (_battle.get("arena") as Node).get("radius")
	for lv in LEVELS:
		for r: float in [12.0, 30.0]:
			var free := {}
			var n := int(radius / 16.0)
			for y in range(-n, n + 1):
				for x in range(-n, n + 1):
					var p := _center() + Vector2(x, y) * 16.0
					if p.distance_to(_center()) < radius - 30.0 - r and not ArenaGrid.blocks(p, r) and float(_mech.depth(p, lv)) <= 0.0:
						free[Vector2i(x, y)] = true
			_check(free.has(Vector2i.ZERO), "o meio da arena está livre")
			_flood(free, Vector2i.ZERO, "arena, nível %s, raio %s" % [lv, r])


# ---------------------------------------------------------------- mapa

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
	_check(get_nodes_in_group("rage_tide").is_empty(), "nada sobra depois da partida")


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
	_check(_ev != null and _ev.is_in_group("rage_tide"), "o evento do mapa é a maré")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	_check(is_equal_approx(float(_run.get("run_s")), 600.0), "10 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## O lago em passos de 16 px, nos três níveis: o seco é um só, com cais, ilhas e margem; na baixa inclui as três antenas e o baú.
func _routes() -> void:
	for lv in LEVELS:
		for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
			var free := {}
			var a := RageLayout.AREA
			for y in range(a.position.y * 2, a.end.y * 2):
				for x in range(a.position.x * 2, a.end.x * 2):
					if _open((Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0, r, lv):
						free[Vector2i(x, y)] = true
			var from := Vector2i((START / 16.0).floor())
			_check(free.has(from), "a chegada está livre")
			var seen := _flood(free, from, "nível %s, raio %s" % [lv, r])
			print("nível %.2f, raio %d: %d lugares, um lugar só" % [lv, r, seen.size()])
			for i in 3:
				var c: Vector2 = _ev.console(i)
				var got := seen.keys().any(func(t: Vector2i) -> bool: return ((Vector2(t) + Vector2(0.5, 0.5)) * 16.0).distance_to(c) < 40.0)
				_check(got == (lv == RageLayout.LOW), "antena %d no nível %s: %s" % [i, lv, got])
			for shore: Vector2 in [Vector2(0, -1150), Vector2(0, 1100), Vector2(1450, 200), Vector2(-1450, -200)]:
				_check(seen.keys().any(func(t: Vector2i) -> bool: return (Vector2(t) * 16.0).distance_to(shore) < 120.0), "margem %s fora de alcance no nível %s" % [shore, lv])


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


func _open(p: Vector2, r: float, lv: float) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var t := RageLayout.tile_of(p + q)
		if RageLayout.tile_at_level(t.x, t.y, lv) != RageLayout.Gen.FLOOR:
			return false
	return not _solid(p, r)


func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in RageArt.all():
		if spot.z >= RageArt.LOW or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in RageArt.BASES:
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + RageArt.BASE_Y)) < b.z + r:
				return true
	return false


func _swims(i: int) -> bool:
	return (int(_horde.flags[i]) & (int(_horde.FLAG_SWIMS) | int(_horde.FLAG_HOVERS) | int(_horde.FLAG_AIRBORNE))) != 0


## Nasce uma espécie do elenco que nada (ou uma de terra).
func _foe_kind(water: bool, at: Vector2) -> void:
	for k in 60:
		var n: int = _horde.count
		_horde.call("spawn", k, at)
		if int(_horde.count) == n:
			break
		if _swims(n) == water:
			return
		_horde.call("clear") if n == 0 else _horde.call("_remove_at", n)
	_check(false, "o elenco não tem bicho %s" % ("de água" if water else "de terra"))


func _put(at: Vector2) -> void:
	_player.global_position = at
	get_first_node_in_group("clearing_map").call("warp_to", at)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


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
		printerr("check_lake_of_rage: FALHOU ", _fail)
		quit(1)
	else:
		print("check_lake_of_rage: OK", " --fall" if _fall else "")
		quit(0)
	return true
