extends SceneTree

## Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_olivine_gym.gd [-- --fall]
## Salão: nenhuma rota se fecha, a colisão é a da planta, nenhuma peça corta um raio da malha; o facho gira de 45 em 45 depois do
## aviso; empurrar um espelho pelas teclas o vira para o lado do empurrão e a luz segue a prévia; a luz concentrada fere a horda e
## nunca o jogador; o Aço no facho se protege, avisa antes de atirar e fica aberto depois; toda janela pode ser acesa; barco servido
## dá prêmio; aos 270 s a lanterna apaga e só as correntes alinhadas ficam; o remédio cura.
## Final: o salão sai do mapa; equipe do regions.json com a vida certa; todo golpe fere onde está desenhado e tem saída; luz dourada
## expõe, facho cru endurece; o Steelix enrolado derrete com três espelhos; ele usa tudo sozinho; vitória grava e limpa. `--fall`:
## a derrota não grava.

const SITE := "olivine_gym"
const START := Vector2(0, 120)
const HP_SUM := 141000.0

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Variant ## OlivineBeacon; sem o tipo, que puxaria os autoloads para a ferramenta
var _horde: Variant ## HordeSystem
var _m: Variant ## constantes de arena_olivine.gd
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
			_rays()
			_next()
		2: # peça por peça: a colisão do jogo é a da planta
			var all := OlivineArt.all()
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
		3: # o facho: para, avisa, gira 45 graus
			_player.global_position = START
			if _wait == 1:
				_ev.set("_next_ship", 1.0e9)
				_ev.lamp.rest()
				_n = _ev.lamp.bearing
				_x = 0.0
			if _ev.lamp.warning():
				_x += 1.0 / 60.0
				_check(_ev.lamp.swing <= 0.0, "aviso só com o facho parado")
			if _wait == 200:
				_check(_ev.light.from.size() >= 2 and _ev.light.power[0] == 0, "dois fachos crus")
			if _ev.lamp.swing > 0.0:
				_check(_ev.light.from.is_empty(), "girando, a luz não acende espelho")
			if _wait < 460:
				return false
			_check(_x > 1.5, "aviso de %s s" % _x)
			_check(_ev.lamp.bearing == (_n + 1) % 8, "girou 45 graus: %d -> %d" % [_n, _ev.lamp.bearing])
			_ev.lamp.hold = true
			_next()
		4: # empurrar um espelho pelas teclas: prévia, meio segundo, e a luz sai para onde ele empurrou
			var at: Vector2 = _ev.light.at[0]
			if _wait == 1:
				_ev.lamp.bearing = 0 # bate no espelho 0 (leste)
				_ev.retrace()
				_put(at + Vector2(0, -80))
				_check(_ev.light.level[0] == 0, "o facho leste bate no espelho leste")
				_check(_ev.light.level[8] == 1, "e dele passa ao seguinte, mais forte")
			if _wait == 5:
				_check(_ev.grip.near == 0 and _ev.grip.near_dir == 2 and _ev.grip.preview.size() >= 2, "a prévia aparece antes de encostar")
				_check(_ev.grip.turns == 0 and _ev.light.dir[0] == 0, "e nada girou")
				_n = _ev.grip.preview.size()
				_key(KEY_S, true)
			if _wait == 60:
				_key(KEY_S, false)
				_check(_ev.grip.turns == 1 and _ev.light.dir[0] == 2, "empurrar para o sul vira a seta para o sul: %d" % _ev.light.dir[0])
				var k := -1
				for q: int in _ev.light.from.size():
					if _ev.light.from[q] == at:
						k = q
				_check(k >= 0 and _ev.light.way[k] == 2 and _ev.light.into[k] == 1, "a luz vai ao espelho do sul")
				_check(_ev.light.to[k].distance_to(_ev.grip.preview[1]) < 1.0, "como a prévia mostrou")
			if _wait == 64:
				_put(at + Vector2(90, 0)) # perto, sem empurrar: não gira
			if _wait == 110:
				_check(_ev.grip.turns == 1, "sem empurrar não gira")
				_next()
		5: # queimar: a luz concentrada fere a horda, o facho cru não; o jogador nunca
			if _wait == 1:
				_put(START)
				_ev.turn_mirror(0, 0)
				_player.set("dev_god", false)
				_x = float(_player.get("hp"))
			var gold := Vector2(670, 0)
			if _wait == 3:
				_player.global_position = gold + Vector2(0, 0)
				_foe(gold + Vector2(60, 0))
				_foe(Vector2(300, 0))
				_foe(gold + Vector2(60, 200))
				for i in 3:
					_horde.max_hp[i] = 1.0e5
					_horde.hp[i] = 1.0e5
			if _wait > 3 and _wait < 60:
				_horde.pos[0] = gold + Vector2(60, 0)
				_horde.pos[1] = Vector2(300, 0)
				_horde.pos[2] = gold + Vector2(60, 200)
				_player.global_position = gold
			if _wait == 60:
				_check(_horde.hp[0] < 0.7e5, "a luz concentrada queima: %s" % _horde.hp[0])
				_check(_horde.hp[1] > 0.99e5 and _horde.hp[2] > 0.99e5, "o facho cru e o escuro não")
				_check(float(_player.get("hp")) >= _x - 0.01, "a luz não fere o jogador")
				_player.set("dev_god", true)
				_horde.call("clear")
				_next()
		6: # Aço no facho cru: guarda, aviso, tiro com rumo travado; depois aberto
			var at := Vector2(300, 0)
			if _wait == 1:
				_put(at + Vector2(0, 200))
				_horde.call("spawn", maxi(0, int(_horde.call("species_index", 81))), at)
				_horde.max_hp[0] = 1.0e6
				_horde.hp[0] = 1.0e6
				_n = _ev.shots_n
			if _wait < 100 and _horde.count > 0:
				_horde.pos[0] = at
			if _wait == 20:
				_check(_ev.charge_h.size() == 1 and _ev.shots_n == _n, "o Aço no facho anuncia antes de atirar: %d" % _ev.charge_h.size())
				_x = _horde.hp[0]
				_horde.hurt(0, 1000.0, "check")
				_check(_x - _horde.hp[0] < 700.0, "e leva menos dano: %s" % (_x - _horde.hp[0]))
			if _wait == 45:
				_safe = _ev.charge_d[0] if not _ev.charge_d.is_empty() else Vector2.ZERO
				_player.global_position += Vector2(200, 0)
			if _wait > 45 and _ev.shots_n == _n and not _ev.charge_d.is_empty():
				_check(_ev.charge_d[0] == _safe, "o rumo do tiro já estava travado")
			if _wait == 70:
				_check(_ev.shots_n == _n + 1, "atirou: %d" % (_ev.shots_n - _n))
				_ev.lamp.bearing = 2
				_ev.retrace()
			if _wait == 100:
				_x = _horde.hp[0]
				_horde.hurt(0, 1000.0, "check")
				_check(_x - _horde.hp[0] > 1200.0, "fora do facho a guarda fica aberta: %s" % (_x - _horde.hp[0]))
				_horde.call("clear")
				_next()
		7: # toda janela pode ser acesa por um espelho que a lanterna alcança; barco servido dá prêmio
			if _k < OlivineLayout.PORTS.size():
				_ev.call_ship(_k)
				_check(not _ev.port_lit() or _wait < 0, "janela %d já acesa" % _k)
				_check(_light_port(_k), "janela %d não se alcança com até dois espelhos" % _k)
				_k += 1
				_ev.ship = 0
				_ev.port = -1
				return false
			if _n >= 0:
				_n = -1
				_wait = 1
				_put(START)
				_x = _boon()
				_ev.call_ship(0)
				_ev.medicine = false
				_light_port(0)
			if _wait < 110:
				return false
			_check(_ev.served_n == 1 and _boon() > _x + 0.1, "o barco servido dá dano a mais")
			_ev.ship = 0
			_ev.port = -1
			_k = 0
			_next()
		8: # virada: apagão, e só a corrente alinhada continua
			_put(START)
			if _wait == 1:
				_check(not _ev.turned, "sem virada antes de 270 s")
				_time(270.1)
			if _wait == 40:
				_check(_ev.turned, "aos 270 s o Ampharos adoece")
				_ev.set("_next_ship", 1.0e9)
				_ev.set("dark", 0.0)
				_ev.set("bright", 0.0)
				_ev.lamp.bearing = 0
				for m in _ev.light.at.size():
					_ev.light.dir[m] = 1
				_ev.light.dir[0] = 2 # leste -> sudeste -> sul: corrente de três
				_ev.light.dir[1] = 4
				_ev.light.dir[2] = 4
				_ev.lamp.hold = false
				_ev.lamp.rest()
				_ev.retrace()
				_ev.set("_lit_left", 1)
				_ev.lamp.dwell = 0.02
			if _wait == 50:
				_check(_ev.dark > 0.0 and _ev.darks_n >= 1, "a lanterna apaga")
				_check(not _ev.light.from.is_empty() and _ev.light.power[0] > 0, "a corrente alinhada continua acesa")
				_check(_ev.light.level[5] < 0, "o resto apaga")
				_horde.call("clear")
			if _wait < 480:
				return false
			_check(_ev.dark <= 0.0 and not _ev.light.from.is_empty(), "e volta sozinha")
			_n = _ev.cured_n
			_ev.call("cure")
			_check(_ev.cured_n == _n + 1 and _ev.bright > 10.0, "o remédio traz a lanterna forte")
			_ev.call("blackout") # apagada e com barco na janela: o final tem de limpar
			_ev.call_ship(1)
			_time(479.5)
			_jump(30)
	return false


## Tenta acender a janela `i`: qualquer rumo da lanterna, um espelho da malha apontado direto ou por outro.
func _light_port(i: int) -> bool:
	var q := OlivineLayout.PORTS[i]
	for m: int in _ev.light.at.size():
		var off: Vector2 = Vector2(q.x, q.y) - _ev.light.at[m]
		if absf(off.cross(OlivineLayout.heading(int(q.z)))) > 4.0 or off.dot(OlivineLayout.heading(int(q.z))) < 0.0:
			continue
		_ev.light.dir[m] = int(q.z)
		for b in 8:
			_ev.lamp.bearing = b
			_ev.retrace()
			if _ev.port_lit():
				return true
			for o: int in _ev.light.at.size(): # por um espelho antes
				if o == m or _ev.light.level[o] != 0:
					continue
				var was: int = _ev.light.dir[o]
				for d in 8:
					_ev.light.dir[o] = d
					_ev.retrace()
					if _ev.port_lit():
						return true
				_ev.light.dir[o] = was
				_ev.retrace()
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
			_m = load("res://scripts/arena_olivine.gd")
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
		32: # facho cru endurece; luz dourada enche o calor e expõe
			var spot := _center() + Vector2(272, 60)
			if _wait == 1:
				_ready_mech()
				_player.global_position = _center() + Vector2(-60, 220)
				_player.set("dev_god", true)
				_face([6, 0, 2, 4], 1)
				_n = int(_mech.get("melts"))
			_body().global_position = spot if _wait >= 60 else _center() + Vector2(150, 150)
			if _wait == 30:
				_check(int(_mech.get("on_lv")) == 0 and float(_body().get("taken_k")) < 0.7, "no facho cru leva menos: %s" % _body().get("taken_k"))
			if _wait == 100:
				_check(int(_mech.get("on_lv")) >= 1 and is_equal_approx(float(_body().get("taken_k")), 1.0) and float(_mech.get("heat")) > 0.1, "a luz dourada esquenta: %s" % _mech.get("heat"))
			if int(_mech.get("melts")) == _n:
				_check(_wait < 400, "a luz dourada não expõe")
				return false
			_check(bool(_brain().call("exposed")) and float(_body().get("taken_k")) > 1.0, "cheio, fica Exposto")
			_next()
		33: # espelho da arena pelas teclas
			if _wait == 1:
				_ready_mech()
				_mech.get("lamp").set("hold", true)
				_player.global_position = _center() + Vector2(272 + 80, 272)
				_n = int(_mech.get("grip").get("turns"))
			_body().global_position = _center() + Vector2(-300, 0)
			if _wait == 8:
				_key(KEY_A, true)
			if _wait == 60:
				_key(KEY_A, false)
				_check(int(_mech.get("grip").get("turns")) == _n + 1 and _mech.get("light").get("dir")[0] == 4, "empurrar para oeste vira o espelho para oeste")
				_mech.get("lamp").set("hold", false)
				_next()
		34: # Enrolar: blindado, a luz presa; três espelhos derretem; dá para sair de perto
			if _wait == 1:
				_ready_mech()
				_face([7 - 2, 7, 1, 3], 1) # todos para a lanterna: o Enrolar os tira do alvo
				_player.global_position = _center() + Vector2(0, 330)
				_cast("coil-lens")
				_check(float(_mech.get("tele")) >= 1.0, "aviso do Enrolar")
			var f := _wait - 80
			if f == 0:
				_check(bool(_mech.call("coiled")) and float(_body().get("taken_k")) < 0.3, "enrolado, blindado: %s" % _body().get("taken_k"))
				_check(int(_mech.get("aimed")) == 0, "os espelhos saltam para fora do alvo")
				_check((_mech.get("light").get("from") as PackedVector2Array).size() >= 4, "os quatro espelhos brilham sozinhos")
				_check(str(_mech.call("tip")) != "", "o painel diz o que fazer")
			if f in [10, 30]:
				_aim(0 if f == 10 else 1)
			if f == 120:
				_check(bool(_mech.call("coiled")) and float(_mech.get("melt")) <= 0.0, "dois não bastam")
				_aim(2)
			if f < 220:
				return false
			_check(int(_mech.get("coils")) == 1 and bool(_brain().call("exposed")) and not bool(_mech.call("coiled")), "três derretem a armadura")
			_check(not bool(_mech.get("lamp").get("hold")), "e a lanterna volta a girar")
			_check(not ArenaGrid.blocks(_body().global_position, 8.0), "ele cai em chão livre")
			_next()
		35:
			if _wait < 180:
				return false
			_check(bool(_brain().call("exposed")), "a janela passa de 3 s")
			_next()
		36: # sozinho, o Steelix usa tudo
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
			print("Steelix: todos os golpes em %.0f s %s" % [_wait / 60.0, fired])
			for k in kit.size():
				_check(fired[k] > 0, "não usou %s" % kit[k].id)
			_cast("dig") # cai com um golpe em curso
			_fell()
			_next()
		37:
			if not bool(_run.get("won")):
				_check(_wait < 500, "a queda do Steelix vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_swept("na vitória")
			if is_instance_valid(_mech):
				_check(int(_mech.get("what")) == 0 and (_mech.get("thorn") as PackedVector2Array).is_empty(), "nenhum golpe em cena na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_scene.free()
			_check(get_nodes_in_group("olivine_beacon").is_empty(), "nada sobra depois da partida")
			return _finish()
		50: # derrota no meio de um golpe
			if _wait == 5:
				_cast("magnet-bomb")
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
			_check(get_nodes_in_group("olivine_beacon").is_empty(), "nada sobra depois da derrota")
			return _finish()
	return false


func _face(dirs: Array, bearing: int) -> void:
	_mech.get("light").set("dir", PackedInt32Array(dirs))
	_mech.get("lamp").set("bearing", bearing)
	_mech.get("lamp").call("rest")
	_mech.call("retrace")


## Aponta o espelho `m` para a lanterna.
func _aim(m: int) -> void:
	var d: PackedInt32Array = _mech.get("light").get("dir")
	d[m] = int(_mech.call("to_core", m))
	_mech.get("light").set("dir", d)
	_mech.call("retrace")


## Um golpe duas vezes: na primeira o jogador fica no desenho, na segunda na saída mais perto. Conta os acertos da mecânica.
func _probe(mv: Gyms.Move) -> bool:
	var body := _body()
	var home := _center() + Vector2(-170, 170) # a lanterna não fica entre os dois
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
		if mv.id == "coil-lens": # o corpo vai para a lanterna: tem passo próprio (34)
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
	var at: Vector2 = _mech.get("at")
	match id:
		"tri-arc":
			return ((_mech.call("corner", 0) as Vector2) + (_mech.call("corner", 1) as Vector2)) * 0.5
		"feather-rain", "shell-plates":
			var marks: PackedVector2Array = _mech.get("spot")
			return marks[marks.size() / 2]
		"electro-ball", "feather-return":
			var shot: PackedVector2Array = _mech.get("shot")
			return shot[shot.size() / 2] + Vector2(0, 14) if not shot.is_empty() else spot
		"spikes":
			var thorn: PackedVector2Array = _mech.get("thorn")
			return thorn[thorn.size() / 2] if not thorn.is_empty() else spot
		"iron-bind":
			return at + Vector2.from_angle(float(_mech.get("spin")) + PI) * float(_mech.get("size"))
	return spot


## Saída a cada instante: quem anda para fora do que está desenhado: o ponto livre mais perto.
func _dodge(_spot: Vector2) -> Vector2:
	if int(_mech.get("what")) == _m.BIND: # pelo vão
		return (_mech.get("at") as Vector2) + Vector2.from_angle(float(_mech.get("spin"))) * float(_mech.get("size"))
	if _clearance(_player.global_position) < 4.0:
		var q := _exit(_player.global_position)
		if q != Vector2.INF:
			_safe = q
	return _safe


## Ponto livre mais perto de `from`.
func _exit(from: Vector2) -> Vector2:
	for r in range(0, 320, 10):
		for a in 24:
			var p := from + Vector2.from_angle(a * TAU / 24.0) * r
			if p.distance_to(_center()) < 540.0 and not ArenaGrid.blocks(p, 12.0) and _clearance(p) > 6.0:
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
	for q in _mech.get("thorn"):
		best = minf(best, p.distance_to(q) - float(_mech.get("thorn_r")) - room)
	var shot: PackedVector2Array = _mech.get("shot")
	var v: PackedVector2Array = _mech.get("shot_v")
	var sr: PackedFloat32Array = _mech.get("shot_r")
	var when: PackedFloat32Array = _mech.get("shot_t")
	var wave := INF # em levas, só conta a que ainda vai passar por ele: entre uma e outra há 0,55 s para o passo ao lado
	for i in shot.size():
		if (p - shot[i]).dot(v[i].normalized()) > -30.0:
			wave = minf(wave, when[i])
	for i in shot.size():
		var foot := shot[i] + Vector2(0, 14)
		if when[i] > wave + 0.1:
			continue
		var d := v[i].normalized() * 640.0
		var a := (_mech.get("at") as Vector2) + Vector2(0, 14) if int(_mech.get("what")) == _m.RETURN else foot
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, a + d).distance_to(p) - sr[i] - room)
	var at: Vector2 = _mech.get("at")
	var what := int(_mech.get("what"))
	if what in [_m.WING, _m.SPIN]:
		var o: Vector2 = _mech.get("dash_from")
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, o, o + (_mech.get("dash_dir") as Vector2) * float(_mech.get("dash_free"))).distance_to(p) - float(_mech.get("width")) * 0.5 - room)
	elif what == _m.TAIL:
		var d: Vector2 = _mech.get("dash_dir")
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, at + d * 40.0, at + d * float(_mech.get("dash_len"))).distance_to(p) - float(_mech.get("width")) * 0.5 - room)
	elif what == _m.TRI: # por dentro ou por fora dos três fios
		for k in 3:
			var a: Vector2 = _mech.call("corner", k)
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, _mech.call("corner", (k + 1) % 3)).distance_to(p) - float(_mech.get("width")) * 0.5 - room)
	elif what == _m.DIG and bool(_mech.get("_hidden")):
		best = minf(best, p.distance_to(at) - float(_mech.get("_r1")) - room)
	elif what == _m.BIND:
		best = minf(best, absf(p.distance_to(at) - float(_mech.get("size"))) - float(_mech.get("width")) * 0.5 - room)
	return best


func _ready_mech() -> void:
	_mech.call("clear_attack")
	_mech.set("heat", 0.0)
	_mech.set("heat_rest", 0.0)
	_mech.set("_hit_cd", 0.0)
	_mech.set("_thorn_cd", 0.0)
	_mech.set("thorn", PackedVector2Array())
	_mech.set("thorn_t", PackedFloat32Array())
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
	var world := get_first_node_in_group("world")
	var mirrors := 0
	for n in world.get_children():
		if n.is_queued_for_deletion():
			continue
		mirrors += 1 if n.get_script() == load("res://scripts/olivine_mirror_view.gd") else 0
		for s in ["olivine_beam_view", "olivine_marks", "olivine_ship"]:
			_check(n.get_script() != load("res://scripts/%s.gd" % s), "%s: sobrou %s" % [when, s])
	_check(mirrors <= 4, "%s: espelhos do salão em cena (%d)" % [when, mirrors])
	_check(_ev.light.from.is_empty() and _ev.ship == 0 and not _ev.playing() and _ev.charge_h.is_empty(), "%s: o farol do salão ainda roda" % when)
	_check(load("res://scripts/olivine_beacon.gd").get("live") == null, "%s: ainda mexe no dano da horda" % when)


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
	_check(_ev != null, "o evento do mapa é o farol")
	_horde = get_first_node_in_group("horde")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	var cast: Object = load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme)
	_horde.call("set_cast", cast)
	var dexes: Array = (cast.get("defs") as Array).map(func(d: Dictionary) -> int: return int(d["dex"]))
	_check(dexes.any(func(d: int) -> bool: return d >= 152 and d <= 251), "Johto no elenco")
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "8 minutos de horda: %s" % _run.get("run_s"))
	_time(70.0)


## Chão do salão em passos de 16 px, contando as peças: tudo é alcançável, e cada espelho se empurra pelos oito lados que importam.
func _routes() -> void:
	for r: float in [12.0, float(root.get_node("Balance").get("horde_radius"))]:
		var free := {}
		for y in range(OlivineLayout.HALL.position.y * 2, OlivineLayout.HALL.end.y * 2):
			for x in range(OlivineLayout.HALL.position.x * 2, OlivineLayout.HALL.end.x * 2):
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * 16.0
				if _open(p, r):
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
	for m in OlivineLayout.MIRRORS:
		for d in 8:
			var p := m + Vector2(0, -6) - OlivineLayout.heading(d) * 46.0
			_check(_open(p, 12.0), "espelho %s: não se empurra para o rumo %d" % [m, d])


## Nenhum maciço corta um raio entre dois espelhos vizinhos da malha, nem da lanterna aos do primeiro anel.
func _rays() -> void:
	var at: Array[Vector2] = [Vector2.ZERO]
	at.append_array(OlivineLayout.MIRRORS)
	for a in at:
		for b in at:
			var off := b - a
			if a == b or maxf(absf(off.x), absf(off.y)) > OlivineLayout.GRID + 1.0:
				continue
			for k in 40:
				_check(OlivineLayout.inside(a.lerp(b, k / 40.0)), "parede entre %s e %s" % [a, b])
	for q in OlivineLayout.PORTS: # a luz chega à janela
		_check(OlivineLayout.inside(Vector2(q.x, q.y) - OlivineLayout.heading(int(q.z)) * 24.0) and not OlivineLayout.inside(Vector2(q.x, q.y) + OlivineLayout.heading(int(q.z)) * 24.0), "janela %s fora da parede" % q)


func _open(p: Vector2, r: float) -> bool:
	for q: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if not OlivineLayout.inside(p + q):
			return false
	return not _solid(p, r)


## Na arena: chega-se aos oito lados de cada espelho e se dá a volta na lanterna.
func _arena_routes() -> void:
	var start := Vector2i(0, 14)
	var seen := {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var p := _center() + Vector2(t + d) * 16.0
			if seen.has(t + d) or ArenaGrid.blocks(p, 12.0) or p.distance_to(_center()) > float((_battle.get("arena") as Node).get("radius")) - 50.0:
				continue
			seen[t + d] = true
			open.append(t + d)
	for at: Vector2 in _mech.get("light").get("at"):
		for d in 8:
			var p := at + OlivineLayout.heading(d) * 74.0 - _center()
			_check(seen.has(Vector2i((p / 16.0).round())), "arena: lado %d do espelho %s fechado" % [d, at - _center()])
		_check(ArenaGrid.blocks(at, 4.0), "o bloco do espelho é sólido")
	_check(ArenaGrid.blocks(_center(), 4.0), "a lanterna é sólida")


## Peça sólida em `p`, pela planta inteira (o passo 2 confere com Obstacles).
func _solid(p: Vector2, r: float) -> bool:
	for spot: Vector3i in OlivineArt.all():
		if spot.z >= OlivineArt.Piece.ROPE or absf(p.x - spot.x) > 130.0 or absf(p.y - spot.y) > 90.0:
			continue
		for b in OlivineArt.bases():
			if int(b.x) == spot.z and p.distance_to(Vector2(spot.x + b.y, spot.y + OlivineArt.BASE_Y)) < b.z + r:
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
		printerr("check_olivine_gym: FALHOU ", _fail)
		quit(1)
	else:
		print("check_olivine_gym: OK", " --fall" if _fall else "")
		quit(0)
	return true
