extends SceneTree

## Usina (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S1): a run inteira com o final do Zapdos.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_power_plant.gd
## Confere: dados do final (arena de 26 tiles, 10 pilares, cabos ligados); geradores em chão livre; o anel enche, esvazia
## e chama Elétricos; o ligado dá choque e pesa a sacola; apagão com 5 bolas e 5 Voltorb, a falsa explode e a verdadeira
## paga; a luta começa aos 10:00 com −6% de vida por gerador; os golpes da arena (circuito fere no cabo e carrega o pilar,
## polaridade fere só na faixa, a descarga poupa quem está atrás do pilar e o queima, pilar carregado derruba o Zapdos);
## o cenário (PlantLayout) não tampa altar nem baú, não fecha gerador nem o anel dele e não cria canto em que o jogador entra
## e a horda não alcança;
## a entrada (S1f, scripts/intro_plant.gd) começa no lugar do cartão, não pula antes de 0,8 s, mostra a regra sem ferir,
## termina sozinha aos 9,4 s e devolve câmera, HUD, escuridão, cabos e pilares; tocada de novo, pula com a tecla;
## as três fases soltam os golpes de cada uma; vencer paga o local. Com `-- --fall`, a derrota não grava nada.

const SITE := "power_plant"
const OUT := 2 ## PowerGrid.OUT
const DONE := 3 ## PowerGrid.DONE
const LIMIT := 12000 ## quadros: um erro de script no meio não prende o check

var _scene: Node
var _run: Node
var _horde: Node2D
var _player: Node2D
var _grid: Node ## PowerGrid (sem tipo: a classe usa autoloads que ainda não existem quando o check compila)
var _battle: Node
var _mech: Node
var _step := 0
var _wait := 0
var _ticks := 0
var _fail := ""
var _fall := false
var _hp0 := 0.0
var _ball: Node2D
var _seen: Dictionary = {}


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _data() -> void:
	Gyms.ensure()
	var g := Gyms.legend_of(SITE)
	_check(g != null and Gyms.of(SITE) == null and g.tiles == 26 and g.layout.size() == 53 and g.team.size() == 1, "dados do final")
	var a: Dictionary = g.arena_cfg
	_check((a["pillars"] as Array).size() == 10, "10 pilares")
	var deg := PackedInt32Array()
	deg.resize(10)
	for e: Array in a["cables"]:
		deg[int(e[0])] += 1
		deg[int(e[1])] += 1
	for i in 10:
		_check(deg[i] >= 2, "pilar %d com menos de dois cabos" % i)
	var kit := g.team[0].kit
	for m in kit:
		_check(m.tele >= 0.6, "%s: aviso curto (%.2f)" % [m.id, m.tele])


## Alcance com as peças do cenário, sem rodar a cena: grade de 16 px em ±88 tiles (os quatro setores e regiões distantes).
func _layout() -> void:
	const Gen := preload("res://scripts/world_gen.gd")
	const HALF := 88
	const N := HALF * 4
	const HORDE_R := 16.0 # corpo comum da horda; o do jogador é 12 (charmander.gd BODY_R)
	PlantLayout.ensure()
	var pieces: Array[Vector3] = []
	for t in PlantLayout.SECTORS:
		var foot := PlantLayout.gens[t.x] + Vector2(t.y, t.z)
		pieces.append(Vector3(foot.x, foot.y, t.w))
		if t.w >= PlantLayout.LOW:
			continue
		for ty in range(floori((foot.y - 96.0) / 32.0), floori((foot.y + 8.0) / 32.0) + 1):
			for tx in range(floori((foot.x + PlantLayout._reach[t.w].x) / 32.0), floori((foot.x + PlantLayout._reach[t.w].y) / 32.0) + 1):
				_check(Gen.special_at(tx, ty) < 0 and Gen.chest_at(tx, ty, 4.0) < 0, "setor %d: a peça %d tampa altar ou baú em %d,%d" % [t.x, t.w, tx, ty])
	for cy in range(-4, 4):
		for cx in range(-4, 4):
			for p in PlantLayout.region(cx, cy):
				pieces.append(Vector3(p.x, p.y, p.z))
	var bases: Array[Vector3] = []
	for p in pieces:
		var span := PlantLayout.bases_of(int(p.z))
		for k in range(span.x, span.y):
			bases.append(Vector3(p.x + PlantLayout.BASES[k].y, p.y + PlantLayout.BASE_Y, PlantLayout.BASES[k].z))
	for g in PlantLayout.gens: # o corpo do próprio gerador
		bases.append(Vector3(g.x, g.y, 22.0))
	var bare := _flood(_free_cells(HORDE_R, HALF, []), N)
	var horde := _flood(_free_cells(HORDE_R, HALF, bases), N)
	var player := _flood(_free_cells(12.0, HALF, bases), N)
	for i in 4:
		var hit := 0
		for k in 24:
			var at := PlantLayout.gens[i] + Vector2.from_angle(TAU * k / 24.0) * 58.0
			var c := floori(at.y / 16.0 + N * 0.5) * N + floori(at.x / 16.0 + N * 0.5)
			hit += int(horde[c] == 2 and player[c] == 2)
		_check(hit == 24, "gerador %d: só %d de 24 pontos do anel alcançáveis" % [i, hit])
	# Tiles que o campo de caminho da horda ainda usa: chão sem o centro de uma base.
	var closed: Dictionary = {}
	for b in bases:
		closed[Vector2i(floori(b.x / 32.0), floori(b.y / 32.0))] = true
	var lost := 0
	var where := Vector2.ZERO
	var walk := 0
	for y in range(2, N - 2):
		for x in range(2, N - 2):
			var c := y * N + x
			if player[c] != 2:
				continue
			walk += 1
			var near := false
			var was := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					near = near or horde[c + dy * N + dx] == 2
					was = was or bare[c + dy * N + dx] == 2
			var tile := Vector2i(floori(x / 2.0) - HALF, floori(y / 2.0) - HALF)
			var open := 0
			for d: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				open += int(Gen.terrain(tile.x + d.x, tile.y + d.y) == Gen.FLOOR and not closed.has(tile + d))
			if was and (not near or open == 0):
				lost += 1
				where = Vector2(tile)
	_check(lost == 0, "%d células em que o jogador fica a salvo da horda, a última no tile %s" % [lost, where])
	print("cenário: %d peças, %d bases, %d células andáveis, %d sem a horda" % [pieces.size(), bases.size(), walk, lost])


## 1 = cabe um corpo de raio `r` no centro da célula de 16 px.
func _free_cells(r: float, half: int, bases: Array[Vector3]) -> PackedByteArray:
	const Gen := preload("res://scripts/world_gen.gd")
	var n := half * 4
	var out := PackedByteArray()
	out.resize(n * n)
	out.fill(1)
	for ty in range(-half, half):
		for tx in range(-half, half):
			if Gen.terrain(tx, ty) != Gen.FLOOR:
				# O muro empurra o corpo inteiro: alcança as células vizinhas cujo centro está a menos de r da caixa.
				var x0 := (tx + half) * 2
				var y0 := (ty + half) * 2
				for y in range(maxi(0, y0 - 1), mini(n, y0 + 3)):
					for x in range(maxi(0, x0 - 1), mini(n, x0 + 3)):
						var gap := Vector2(maxf(0.0, maxf(x0 - x - 0.5, x + 0.5 - x0 - 2)), maxf(0.0, maxf(y0 - y - 0.5, y + 0.5 - y0 - 2))) * 16.0
						if gap.length_squared() < r * r:
							out[y * n + x] = 0
	for b in bases:
		var c := Vector2(b.x, b.y) / 16.0 + Vector2(half, half) * 2.0
		var reach := (b.z + r) / 16.0
		for y in range(maxi(0, floori(c.y - reach)), mini(n, ceili(c.y + reach) + 1)):
			for x in range(maxi(0, floori(c.x - reach)), mini(n, ceili(c.x + reach) + 1)):
				if Vector2(x + 0.5, y + 0.5).distance_squared_to(c) < reach * reach:
					out[y * n + x] = 0
	return out


## Marca com 2 o que se alcança da chegada (o centro do mapa).
func _flood(cells: PackedByteArray, n: int) -> PackedByteArray:
	var queue := PackedInt32Array([(n / 2) * n + n / 2])
	cells[queue[0]] = 2
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: int in [1, -1, n, -n]:
			var k := c + d
			if k >= 0 and k < cells.size() and cells[k] == 1 and absi(k % n - c % n) <= 1:
				cells[k] = 2
				queue.append(k)
	return cells


func _process(_delta: float) -> bool:
	_wait += 1
	_ticks += 1
	if _ticks > LIMIT or _wait > 2500:
		_check(false, "preso neste passo")
		return _finish()
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("threat", Regions.threat_of(SITE))
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
			_data()
			_layout()
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_next()
		1:
			if _wait < 5:
				return false
			_run = _scene.get_node("RunDirector")
			_horde = _scene.get_node("Horda") as Node2D
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), SiteTheme.current()))
			_run.set("state", "playing")
			_run.set("xp_next", 1000000000)
			for other in ["Elite", "Rift"]:
				var n := _run.get_node_or_null(other)
				if n != null:
					n.process_mode = Node.PROCESS_MODE_DISABLED
			_at(120.0)
			_grid = _run.get_node("Event")
			_check(_grid != null and (_grid.get("generators") as Array).size() == 4, "4 geradores")
			var map := _scene.get_node("ClearingMap")
			for g in (_grid.get("generators") as Array):
				_check(g.global_position.length() > 850.0 and g.global_position.length() < 1450.0, "distância do gerador")
				for k in 8:
					_check(not bool(map.call("solid", g.global_position + Vector2.from_angle(TAU * k / 8.0) * 60.0)), "anel com parede")
			_player.global_position = _gen(0).global_position + Vector2(0, 46)
			_next()
		2:
			if _wait == 240:
				_check(absf(float(_gen(0).get("charge")) - 0.5) < 0.03, "enche em 8 s: %.2f" % float(_gen(0).get("charge")))
				_player.global_position = _gen(0).global_position + Vector2(0, 200)
			if _wait == 300:
				var c := float(_gen(0).get("charge"))
				_check(c < 0.49 and c > 0.4, "esvazia devagar: %.2f" % c)
				_check(int(_grid.get("rushed")) > 0, "investida de Elétricos")
				_player.global_position = _gen(0).global_position + Vector2(0, 46)
			if _wait < 900 and not bool(_gen(0).get("lit")):
				return false
			_check(int(_grid.call("lit_count")) == 1, "gerador ligado")
			var w := (_horde.get("run_cast") as RunCast).species_weight
			var e: PackedInt32Array = _grid.get("_elec")
			_check(not e.is_empty() and is_equal_approx(w[e[0]], (_grid.get("_base_w") as PackedFloat32Array)[0] * 1.08), "peso dos Elétricos")
			_next()
		3:
			if _wait % 40 == 1:
				_horde.call("spawn", (_horde.get("run_cast") as RunCast).pick(120.0, root.get_node("Rng").get("spawn")), _gen(0).global_position + Vector2(90, 60), 1.0, 1.0, 0.0)
			if _wait < 200:
				return false
			_check(int(_grid.get("shocks")) > 0, "o gerador dá choque")
			_grid.call("_light", _gen(1))
			_at(396.9)
			_next()
		4:
			if int(_grid.get("phase")) != OUT and _wait < 400:
				return false
			var balls := get_nodes_in_group("plant_ball")
			var fakes := 0
			for b in balls:
				fakes += 1 if bool(b.get("fake")) else 0
			_check(bool(_grid.call("blackout")) and balls.size() >= 8 and fakes >= 3, "apagão: %d bolas, %d falsas" % [balls.size(), fakes])
			_check(is_equal_approx(float(_air().get("dark_goal")), 0.95), "escuro do apagão")
			for b in balls:
				if bool(b.get("fake")):
					_ball = b
			_horde.call("clear")
			_player.set("dev_god", false)
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_player.set("_hurt_cd", 0.0)
			_player.global_position = _ball.global_position
			_next()
		5:
			if _wait < 60:
				return false
			_check(not is_instance_valid(_ball) and float(_player.get("hp")) < 1.0e6 - 1.0, "o Voltorb explode no jogador")
			_player.set("dev_god", true)
			_player.set("magnet", 0.0)
			for b in get_nodes_in_group("plant_ball"):
				if not bool(b.get("fake")):
					_ball = b
			var before := get_nodes_in_group("pickup").size()
			_player.global_position = _ball.global_position
			_seen["pick"] = before
			_next()
		6:
			if _wait < 4:
				return false
			_check(not is_instance_valid(_ball), "a Pokébola de verdade abre")
			_at(599.5)
			_next()
		7:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null and _wait < 120:
				return false
			_check(_battle != null, "a luta começa aos 10:00")
			if _battle == null:
				return _finish()
			return _intro_checks()
		70:
			return _skip_checks()
		8:
			if str(_battle.get("phase")) != "fight":
				if _wait > 300:
					_check(false, "o Zapdos não entrou: %s" % _battle.get("phase"))
					return _finish()
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			var b := _battle.get("body") as Node2D
			_check((_battle.get("arena") as Node).get_node_or_null("IntroZapdos") == null or (_battle.get("arena") as Node).get_node("IntroZapdos").is_queued_for_deletion(), "o Zapdos da entrada sai quando o de verdade nasce")
			var want := 90000.0 * float(root.get_node("RunConfig").call("boss_hp_mul")) * Regions.threat_of(SITE) * 0.88
			_check(b != null and int(b.get("dex")) == 145 and absf(float(b.get("max_hp")) - want) < 2.0, "vida com 2 geradores: %s, esperado %s" % [b.get("max_hp"), want])
			_check(is_equal_approx(float((_battle.get("arena") as Node).get("radius")), 832.0), "arena de 832 px")
			if _fall:
				_player.set("dev_god", false)
				_player.call("hurt", 1.0e9, "check")
				_step = 40
				_wait = 0
				return false
			_quiet(true)
			_arena_checks()
			_next()
		9:
			# Circuito forçado: o jogador em cima do cabo do começo leva o choque e o pilar do fim carrega.
			_stay()
			if _wait < 200:
				return false
			_check(int(_mech.get("player_hits")) > int(_seen["hits"]) and float(_player.get("hp")) < _hp0, "o cabo fere")
			_check((_mech.get("pillar_state") as PackedInt32Array).has(1), "o pilar do fim carrega")
			_quiet(false)
			_player.set("dev_god", true)
			_knock_check()
			_next()
		10:
			var gm: Node = _battle.get("brain")
			if int(gm.get("knocks")) == 0 and _wait < 200:
				return false
			_check(int(gm.get("knocks")) == 1, "a investida no pilar carregado derruba")
			_seen["t"] = 0
			_next()
		11:
			if not bool(_battle.get("brain").call("exposed")) and _wait < 60:
				return false
			_check(bool(_battle.get("brain").call("exposed")), "derrubado fica Exposto")
			_next()
		12, 13, 14:
			# As três fases correm sozinhas, o jogador andando em volta sem morrer.
			var body := _battle.get("body") as Node2D
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * [0.9, 0.6, 0.2][_step - 12])
			var c: Vector2 = (_battle.get("arena") as Node2D).get("center")
			_player.global_position = c + Vector2.from_angle(float(_wait) * 0.006) * 340.0
			if _wait < 1900:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			for k in kit.size():
				var want: bool = kit[k].phase <= _step - 11
				_check((fired[k] > 0) == want, "fase %d, %s: %d vezes" % [_step - 11, kit[k].id, fired[k]])
			_next()
		15:
			_check(bool(_mech.get("dark")) and int(_mech.get("blasts")) > 0, "fase 3: apagão e descarga total")
			for _k in 160:
				var b: Variant = _battle.get("body")
				if b == null or not is_instance_valid(b) or float(b.get("hp")) <= 0.0:
					break
				b.call("hurt", 1.0e9, "check")
			_next()
		16:
			if _wait < 6:
				return false
			_check(bool(_run.get("won")), "vencer o Zapdos vence o local")
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			var save: Dictionary = root.get_node("SaveGame").call("data")
			_check(Regions.site_won(save, SITE) and int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 1200, "pagamento: %s" % [(_run.get("_payout") as Dictionary).get("site", {})])
			_check(float(_air().get("dark_goal")) < 0.5, "a luz volta")
			return _finish()
		40:
			if _wait < 120:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			return _finish()
	return false


## A entrada do começo ao fim, sem pular (passo 7). O jogador fica mortal: nada pode feri-lo.
func _intro_checks() -> bool:
	var intro: Node = _battle.call("intro")
	_mech = (_battle.get("arena") as Node).get("mechanic")
	var cam := _player.get_node("Camera") as Camera2D
	if not _seen.has("i0"):
		_seen["i0"] = _wait - 1
	var w := _wait - int(_seen["i0"])
	if w == 2:
		_check(intro != null and (intro.get_script() as Script).resource_path.ends_with("intro_plant.gd"), "a entrada do final não é a do cartão")
		_check(bool(intro.call("playing")) and paused and cam.top_level, "a entrada começa com o jogo parado e a câmera dela")
		_check((_mech.get("art") as Node).call("lit_count") == 2, "a entrada conta os geradores da run")
		_player.set("dev_god", false)
		_player.set("_hurt_cd", 0.0)
		_hp0 = float(_player.get("hp"))
	if w == 20:
		_press()
	if w == 30:
		_check(bool(intro.call("playing")), "a entrada não pula antes de 0,8 s")
	if w == 160:
		_check(int(_grid.get("phase")) == DONE and get_nodes_in_group("plant_ball").is_empty() and not _gen(0).visible, "a rede sai do mapa")
		_check(is_equal_approx(float(_air().get("dark_goal")), 0.9), "as luzes caem na entrada")
		_check(cam.global_position.distance_to(_player.global_position) > 100.0, "a câmera vai ao ninho")
	if w == 450: # 7,5 s: a regra, com o cabo em choque ao lado do jogador
		var live := 0
		for v in (_mech.get("cable_live") as PackedFloat32Array):
			live += int(v > 0.0)
		_check(live == 1, "a entrada mostra o choque de um cabo: %d" % live)
	if w == 480:
		_check((_mech.get("pillar_state") as PackedInt32Array).count(1) == 1, "a entrada mostra o pilar carregado")
	if bool(intro.call("playing")):
		return false
	_check(w >= 556 and w <= 574, "a entrada termina sozinha aos 9,4 s: quadro %d" % w)
	_intro_over("no fim")
	_check(not paused and str(_run.get("state")) == "playing" and (_scene.get_node("HUD") as CanvasLayer).visible, "o controle e a HUD voltam")
	# De novo, para pular: o jogo parado como a GymBattle o deixa.
	paused = true
	var again: Node = (intro.get_script() as GDScript).new()
	intro.get_parent().add_child(again)
	again.call("play", Gyms.legend_of(SITE))
	_seen["again"] = again
	_step = 70
	_wait = 0
	return false


## A mesma entrada, pulada com a tecla depois de 0,8 s (passo 70).
func _skip_checks() -> bool:
	var again: Node = _seen["again"]
	if _wait == 60:
		_check(bool(again.call("playing")) and float(again.get("_t")) > 0.8, "a segunda entrada corre")
		_press()
		return false
	if _wait < 64:
		return false
	_check(not bool(again.call("playing")), "a tecla pula a entrada depois de 0,8 s")
	_intro_over("ao pular")
	again.queue_free()
	paused = false
	_player.set("dev_god", true)
	_step = 8
	_wait = 0
	return false


## Nada ferido e nada sobrando da cena.
func _intro_over(tag: String) -> void:
	var cam := _player.get_node("Camera") as Camera2D
	_check(not cam.top_level and cam.position == Vector2.ZERO and cam.offset == Vector2.ZERO, "a câmera volta ao jogador %s" % tag)
	_check(is_equal_approx(float(_air().get("dark_goal")), 0.3), "a luz da luta volta %s" % tag)
	var quiet := (_mech.get("pillar_state") as PackedInt32Array).count(0) == 10
	for v in (_mech.get("cable_live") as PackedFloat32Array) + (_mech.get("cable_warn") as PackedFloat32Array):
		quiet = quiet and v == 0.0
	_check(quiet, "sobra cabo ou pilar da entrada %s" % tag)
	_check(int(_mech.get("player_hits")) == 0 and is_equal_approx(float(_player.get("hp")), _hp0), "a entrada feriu o jogador %s" % tag)


func _press() -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "ui_accept"
		ev.pressed = down
		Input.parse_input_event(ev)


## Golpes da arena com lugares e tempos marcados (sem esperar o sorteio do kit).
func _arena_checks() -> void:
	var c: Vector2 = (_battle.get("arena") as Node2D).get("center")
	var body := _battle.get("body") as Node2D
	var at: PackedVector2Array = _mech.get("pillar_at")
	var kit := Gyms.legend_of(SITE).team[0].kit
	_check(at[0].distance_to(c) < at[4].distance_to(c), "anel de dentro e de fora")
	for p in at:
		_check(ArenaGrid.tile_solid(floori((p.x + 1.0) / 32.0), floori((p.y + 1.0) / 32.0)), "o centro do pilar é sólido")
	# Sombra do pilar: atrás dele sim, na frente não, queimado não.
	body.global_position = c
	_mech.set("_body", body)
	var away := (at[2] - c).normalized()
	_check(int(_mech.call("shelter_of", at[2] + away * 90.0)) == 2 and int(_mech.call("shelter_of", at[2] - away * 90.0)) == -1, "abrigo atrás do pilar")
	_mech.call("burn_pillar", 2)
	_check(int(_mech.call("shelter_of", at[2] + away * 90.0)) == -1, "pilar queimado não abriga")
	for i in 7:
		_mech.call("burn_pillar", i)
	_check((_mech.get("pillar_state") as PackedInt32Array).count(2) <= 5, "sempre sobra abrigo")
	(_mech.get("pillar_state") as PackedInt32Array).fill(0)
	var st: PackedInt32Array = _mech.get("pillar_state")
	st.fill(0)
	_mech.set("pillar_state", st)
	# Descarga: atrás do pilar não fere.
	_player.set("dev_god", false)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	_player.set("_hurt_cd", 0.0)
	_mech.set("_blast_dmg", 50.0)
	_mech.call("_blast", at[2] + away * 90.0)
	_check(is_equal_approx(float(_player.get("hp")), 1.0e6) and int(_mech.get("sheltered")) == 1 and (_mech.get("pillar_state") as PackedInt32Array)[2] == 2, "a descarga poupa quem se abriga e queima o pilar")
	_mech.call("_blast", c + Vector2(0, 200))
	_check(float(_player.get("hp")) < 1.0e6, "a descarga fere no aberto")
	st.fill(0)
	_mech.set("pillar_state", st)
	# Circuito: o jogador no meio do cabo 0–1.
	_player.set("hp", 1.0e6)
	_player.set("_hurt_cd", 0.0)
	_hp0 = 1.0e6
	_seen["spot"] = (at[0] + at[1]) * 0.5
	_seen["boss"] = at[0] + Vector2(0, -90)
	_stay()
	_seen["hits"] = int(_mech.get("player_hits"))
	_mech.call("cast_move", kit[0], body, kit[0].tele, 30.0, 0)


func _stay() -> void:
	_player.global_position = _seen["spot"]
	(_battle.get("body") as Node2D).global_position = _seen["boss"]


func _knock_check() -> void:
	var at: PackedVector2Array = _mech.get("pillar_at")
	var c: Vector2 = (_battle.get("arena") as Node2D).get("center")
	var gm: Node = _battle.get("brain")
	(gm.get("hazards") as LegendHazards).clear()
	for i in at.size():
		_mech.call("charge_pillar", i, 60.0)
	(_battle.get("body") as Node2D).global_position = c
	_player.global_position = at[2] + (at[2] - c).normalized() * 120.0 # o pilar entre os dois
	var kit := Gyms.legend_of(SITE).team[0].kit
	for k in kit.size():
		if kit[k].id == "drill-peck":
			gm.call("_kit_start", k)


## Cala (ou solta) o sorteio do kit.
func _quiet(on: bool) -> void:
	_battle.get("brain").set("_rest", 1.0e9 if on else 0.5)


func _gen(i: int) -> Node2D:
	return (_grid.get("generators") as Array)[i]


func _air() -> Node:
	return get_first_node_in_group("atmosphere")


func _at(t: float) -> void:
	for m in [240, 360, 480]:
		if t > float(m) - 1.0 or t < 200.0:
			(_run.get("_mark_done") as Dictionary)[m] = true
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[passo %d] %s" % [_step, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_power_plant: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true
