extends Node

## Cena de estresse da horda (docs/plans/2026-11-28-horda-em-lote.md, T1).
## Mantém N inimigos comuns vivos ao redor do jogador parado e mede o tempo de frame.
##
## Uso (sem vsync e com passo fixo, para a simulação ser determinística):
##   __GL_SYNC_TO_VBLANK=0 godot --path . --disable-vsync --fixed-fps 60 \
##     res://scenes/stress_horde.tscn -- --count=300 --fire=1
## Argumentos: --count=N --fire=0|1 --floaters=0|1 --seed=N --duration=S --warmup=S
## --cast=1 troca o elenco fixo pelo sorteado da run (RunCast). --horde=1 usa o HordeSystem (T5) em vez de um nó wild_enemy por inimigo; --horde_draw=0 desliga o
## HordeRender (T6) para medir só a simulação. Até a T7 os golpes não acertam a horda.
## --lab=1 monta a arena do Mewtwo (lab_arena.gd) já assentada em volta do jogador, para medir a luta final
## (plano 2026-11-29-mewtwo-surgimento-epico).
## --garden=1 monta o Jardim das Pegadas do Mew (mew_garden.gd) já assentado em volta do jogador; --garden=2 a
## arena genérica da fenda (rift_arena.gd), para comparar (plano 2026-12-04-mew-jogo-da-imitacao).
## --garden=3 monta o Estádio das Cinzas do Moltres (moltres_stadium.gd) já na luta (plano
## 2026-12-04-moltres-ultima-volta-da-chama).
## --garden=4 monta a Câmara Funda das Ilhas Espuma do Articuno (articuno_grotto.gd) já na luta (plano
## 2026-12-11-articuno-pixel-art).
## --garden=5 monta a Usina da Ilha do Trovão do Zapdos (zapdos_stadium.gd) já na luta (plano
## 2026-12-11-correcoes-2, item 4).
## --size=LxA (ou --size=full) escolhe a janela; sem ele, 1280×720. Os ajustes de janela de quem joga não valem aqui.
## --specials=0|1|2: 0 sem altares, fontes e armadilhas; 1 completo (padrão); 2 só os altares, apagados (obstáculos sem efeito).
## --radar=N liga o radar do Mapa do tesouro com alcance N px (medir o custo dele).
## --walk=VX,VY anda com o jogador a (VX, VY) px/s sem colisão (mede a geração do mapa infinito em movimento; plano
## 2026-12-08-mapa-infinito); --at=X,Y começa nesse ponto. A linha STRESS ganha stream_max (pior quadro do fluxo do
## mapa, ms) e chunks (pedaços de terreno gerados).
## --map_fx=0 desliga as mecânicas do chão do local (MapFx; a água volta a só frear a horda, como antes).
## --site=ID usa o tema do local (data/site_themes.json; ex.: viridian_forest) no mapa e no ar (e no elenco com --cast=1).
## --style=classic|hd2d escolhe o estilo visual (plano 2026-12-09-hd2d-nivel-1, T5), sem gravar o ajuste de quem joga.
## Diagnóstico: --strip=No1,No2 (remove nós da clareira) e --shot=arquivo.png (salva um quadro).
## Resultado: uma linha "STRESS ..." no stdout e anexada em user://stress_results.txt.

const CLEARING := preload("res://scenes/slice_clearing.tscn")
const ENEMY := preload("res://scripts/wild_enemy.gd")
const RING_MIN := 400.0
const RING_MAX := 760.0

@export var count := 300
@export var duration := 20.0
@export var warmup := 3.0
@export var rng_seed := 1
@export var player_fires := true
@export var floaters := true
@export var quit_when_done := true
@export var use_horde := false
## --cast=1: elenco sorteado da run (RunCast, ~57 espécies) em vez do elenco fixo de 5 (plano horda-variada, T1).
@export var run_cast := false
## --allies=N (0 a 2): companheiros com o time e os golpes sorteados, para medir o custo deles (plano companheiros).
@export var allies := 0
## Segundo da run que vale para a sacola do --cast=1: todos os tramos abertos, com os pesos reais (apoio incluso).
const CAST_BAG_AT := 600.0
var _bag: RunCast
@export var horde_draw := true
@export var with_lab := false
@export var garden := 0
## --shiny=1: um inimigo brilhante (nó WildEnemy, plano shinies S7) vivo perto do jogador, com vida sem fim, para medir o custo do halo,
## das estrelinhas e do brilho.
@export var shiny_alive := false
## --size: tamanho da janela da medição; zero é tela cheia.
var _window := Vector2i(1280, 720)

var _rng := RandomNumberGenerator.new()
var _cast: Array = []
var _world: Node2D
var _player: Node2D
var _map: Node
var _alive := 0
var _clock := 0.0
var _last_usec := 0
var _frame_ms := PackedFloat32Array()
var _proc_ms := 0.0
var _phys_ms := 0.0
var _nodes := 0.0
var _draws := 0.0
var _samples := 0
var _done := false
var _strip: Array[String] = []
var _shot := ""
## --radar=N: liga o radar do Mapa do tesouro com alcance N px (plano 2026-12-08-baus-e-mapa-do-tesouro, B5), para medir
## o custo dele com a horda cheia; 0 (padrão) deixa como a run decidir (sem a melhoria, sem radar).
var _radar := 0.0
var _walk := Vector2.ZERO
var _start := Vector2.INF
var _horde: Node2D
## Golpes do jogador com --fire=1 (diagnóstico: --moves=flamethrower).
var _moves: Array[String] = ["flamethrower", "fire-spin"]
var _aim_auto := false
## --evo=1: os golpes de --moves entram já evoluídos; --evo=2: evoluídos só nos números, sem as regras especiais
## (balance.json evo), para medir o custo delas.
var _evo := 0
## --crit=0.3: chance de golpe crítico do jogador (plano golpes-voador, T1), para medir o custo dele.
var _crit := -1.0


## Antes dos filhos (o jogador lê o parceiro no _ready dele): a medição não pode depender do
## progresso salvo de quem joga (plano persistencia, T1). Começa do save padrão, só na memória.
func _enter_tree() -> void:
	var save := get_node_or_null("/root/SaveGame")
	if save:
		save.call("use_memory_defaults")
	# --dex=N joga com outro Pokémon (plano golpes-agua-planta). Lido aqui, antes do jogador.
	# --site=ID mede no cenário de um local do mapa regional (SiteTheme: árvores, mato, chão, neblina, esporos; plano
	# kanto K2). Lido aqui, antes do mapa e da atmosfera. Sem ele, o mapa de sempre (a run avulsa).
	for arg in OS.get_cmdline_user_args():
		# --map_fx=0 desliga as mecânicas do chão do local (plano 2026-12-11-mapas-interativos), para medir com e sem.
		if arg == "--map_fx=0":
			MapFx.force_off = true
		if arg.begins_with("--site="):
			var site_cfg := get_node_or_null("/root/RunConfig")
			if site_cfg:
				site_cfg.site = arg.trim_prefix("--site=")
		if arg.begins_with("--dex="):
			var cfg := get_node_or_null("/root/RunConfig")
			if cfg:
				var dex := int(arg.trim_prefix("--dex="))
				cfg.owned = [dex] as Array[int]
				cfg.dex = dex


func _ready() -> void:
	_read_args()
	Sfx.on = Sfx.on and sfx_on
	_apply_window()
	_rng.seed = rng_seed
	# Streams de gameplay (spawn, loot) e o randf() global que ainda resta noutros scripts.
	Rng.fixed_seed = rng_seed
	seed(rng_seed)
	DamageNumbers.enabled = floaters
	if visual_style != "":
		var settings := get_node_or_null("/root/GameSettings")
		if settings != null:
			settings.set("path", "user://stress_settings.cfg") # não grava no arquivo de quem joga
			settings.call("set_visual_style", visual_style)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	if parsed is Array:
		_cast = parsed
	_world = CLEARING.instantiate() as Node2D
	add_child(_world)
	# A fase fácil fica fora: quem controla a população é esta cena.
	# Sem --horde=1, a horda em lote da clareira sai e a população é de nós wild_enemy (como antes da T8).
	var extra: Array[String] = []
	if not use_horde:
		extra.append("Horda")
	for name_ in ["FaseFacil"] + extra + _strip:
		var node := _world.get_node_or_null(name_)
		if node:
			node.queue_free()
	var run := _world.get_node_or_null("RunDirector")
	# Estado fora de "playing": sem marcos, sem fenda, sem pausa de level-up.
	if run:
		run.set("state", "stress")
	_player = _world.get_node("Charmander") as Node2D
	if _start != Vector2.INF:
		_player.global_position = _start
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	_map = _world.get_node("ClearingMap")
	if use_horde:
		_horde = _world.get_node("Horda") as Node2D
		if run_cast:
			_bag = RunCast.roll(Rng.spawn, -1, "normal", 1.0, SiteTheme.current())
			_horde.call("set_cast", _bag)
		if not horde_draw:
			var view: Node = _horde.get("renderer")
			view.queue_free()
	_arm_player.call_deferred()
	if allies > 0:
		_adopt_allies.call_deferred()
	if with_lab:
		var lab := Node2D.new()
		lab.name = "LabArena"
		lab.set_script(load("res://scripts/lab_arena.gd"))
		lab.set("cave", SiteTheme.current().mewtwo_arena == "cave") # --site=cerulean_cave: o santuário de cristal (K7)
		_world.add_child(lab)
		lab.call("arm", _player.global_position)
		lab.call("settle")
	if garden > 0:
		var arena := Node2D.new()
		arena.name = "RiftArena"
		var arena_script := "res://scripts/mew_garden.gd" if garden == 1 else "res://scripts/rift_arena.gd"
		if garden == 3:
			arena_script = "res://scripts/moltres_stadium.gd"
		elif garden == 4:
			arena_script = "res://scripts/articuno_grotto.gd"
		elif garden == 5:
			arena_script = "res://scripts/zapdos_stadium.gd"
		arena.set_script(load(arena_script))
		_world.add_child(arena)
		arena.global_position = _player.global_position
		if garden == 1 or garden == 3 or garden == 4 or garden == 5:
			arena.call("mount")
			arena.call("set_time", 99.0, 98.0)
	if shiny_alive:
		_spawn_shiny.call_deferred()
	for i in count:
		_spawn_one()
	_frame_ms.resize(0)


func _spawn_shiny() -> void:
	var info: Dictionary = ShinyWild.def_of(null, 19, -1).duplicate(true)
	info["hp"] = 1.0e12
	info["shiny"] = true
	var body := Node2D.new()
	body.set_script(load("res://scripts/wild_enemy.gd"))
	_world.add_child(body)
	body.global_position = _player.global_position + Vector2(70, 0)
	body.call("setup", info)
	body.add_to_group("shiny")
	# Fora do combate: os tiros não o miram nem acertam, para as mortes da horda baterem com o `ref` (só o custo do desenho muda).
	Combat.unregister(body)
	body.remove_from_group("enemy")


## Companheiros do estresse: espécies fixas (uma de projéteis, uma de área) com vínculo Inusual, seed da run.
func _adopt_allies() -> void:
	var team := AllyTeam.of(get_tree())
	var picks: Array[int] = [25, 7]
	for k in allies:
		team.adopt(picks[k], Ivs.neutral(), 1, AllyRoll.roll_traits(Rng.ally, 2, ["electric"], ["fire"]), -1)


func _arm_player() -> void:
	var bag: Node = _player.get_node("MoveBag")
	if _aim_auto:
		_player.set("aim_mouse", false)
	if player_fires:
		# Todos os golpes da lista entram, além do limite de 2 da bolsa (como a ferramenta de
		# captura): o pior caso de desempenho. Antes, try_add parava no limite e só o 1º golpe da
		# lista entrava ao lado do inicial (plano visual-agua-planta-fogo, T1).
		var defs: Dictionary = bag.get("_defs")
		var owned: Array = bag.get("moves")
		for id in _moves:
			if bool(bag.call("has", id)) or not defs.has(id):
				continue
			var move: Dictionary = (defs[id] as Dictionary).duplicate(true)
			move["lvl"] = 1
			move["evolved"] = _evo > 0
			if _evo > 0:
				var mods: Dictionary = (move.get("evo_mods", {}) as Dictionary).duplicate()
				if _evo == 2:
					for key in ["star", "haze", "lure", "loopBurst", "torchThrow", "giant", "combustAll", "combust", "both", "leech", "arcVines", "hop", "unbalance", "leafShield", "shock", "extreme", "giga", "uproar", "pair", "boomStun", "prism", "roll", "bite2", "triSplit", "ambush", "counter", "carry", "chain",
							"split", "bounceDesv", "spiral", "focus", "backTrail", "pullBack", "mistCollapse", "loop", "forceDesv", "twinEcho", "zonePull",
							"beatEvery", "orbBurst", "fling", "feathers", "redash", "windWall", "crossCut", "drift", "critSplit", "killReset", "sludgeBomb", "venomPierce", "gasCloud", "spikeJump", "acidBurst", "venomBurst", "moat", "crossFly", "fan", "twin"]:
						mods.erase(key)
				bag.get_script().call("apply_mods", move, mods)
			owned.append(move)
	else:
		(bag.get("moves") as Array).clear()
	if weather_kind != "":
		Weather.start(weather_kind, 1.0e7, true)
		WeatherMap.snap_next = true # neve, seca e areia já assentadas no mapa (plano 2026-12-08-clima-no-mapa)
	if not wx_map and _map.get("weather_map") != null:
		(_map.get("weather_map") as Node).queue_free()
	if held_ids != "":
		# --held=a,b,c equipa objetos (plano itens B6): mede o custo dos ganchos de combate.
		Upgrades.run_held_slots = 4
		var held := _player.get_node("HeldBag") as HeldBag
		for id in held_ids.split(","):
			held.offer(HeldItems.index_of(id))


func _process(delta: float) -> void:
	if _radar > 0.0:
		Upgrades.run_map_range = _radar
	if _done:
		return
	var now := Time.get_ticks_usec()
	_clock += delta
	if _walk != Vector2.ZERO:
		# Sem colisão: se o passo cai em muro, lago ou tronco, segue em linha reta até o próximo chão livre (o jogador
		# empurraria o corpo de volta e ficaria preso no muro).
		var next := _player.global_position + _walk * delta
		var step := _walk.normalized() * 16.0
		for k in 200:
			var out: Vector2 = _map.call("push_out", next, 16.0)
			if out.distance_squared_to(next) < 0.01:
				break
			next += step
		_player.global_position = next
	if _crit >= 0.0:
		_player.set("crit_chance", _crit)
	if _horde:
		_alive = int(_horde.call("alive_count"))
	while _alive < count:
		_spawn_one()
	if _clock >= warmup and _last_usec > 0:
		if _samples == 0 and is_instance_valid(_map):
			_map.set("stream_usec_max", 0) # o pior quadro do fluxo conta só depois do aquecimento
		_frame_ms.append(float(now - _last_usec) / 1000.0)
		_proc_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		_phys_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_nodes += Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_samples += 1
	_last_usec = now
	if _shot != "" and _clock >= warmup:
		# Diagnóstico visual: --shot=caminho.png salva um quadro ao fim do aquecimento.
		get_viewport().get_texture().get_image().save_png(_shot)
		_shot = ""
	if _clock >= warmup + duration:
		_finish()


func _spawn_one() -> void:
	var sid := _bag.pick(CAST_BAG_AT, _rng) if _bag != null else _rng.randi() % (int(_horde.call("species_count")) if _horde else _cast.size())
	if _horde:
		_horde.call("spawn", sid, _free_ring_point())
		_alive += 1
		return
	var info: Dictionary = _cast[sid]
	var body := Node2D.new()
	body.set_script(ENEMY)
	_world.add_child(body)
	body.global_position = _free_ring_point()
	body.call("setup", info)
	body.tree_exited.connect(_on_enemy_gone)
	_alive += 1


func _on_enemy_gone() -> void:
	_alive -= 1


func _free_ring_point() -> Vector2:
	var origin := _player.global_position
	var at := origin
	for i in 12:
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(RING_MIN, RING_MAX)
		at = origin + Vector2.from_angle(ang) * dist
		if not bool(_map.call("solid", at)):
			return at
	return at


func _finish() -> void:
	_done = true
	var sorted := _frame_ms.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	for v in sorted:
		total += v
	var avg := total / maxf(1.0, float(n))
	var s := maxf(1.0, float(_samples))
	var line := "STRESS lab=%d horde=%d count=%d fire=%d floaters=%d seed=%d frames=%d avg=%.2f p95=%.2f p99=%.2f max=%.2f proc=%.2f phys=%.2f nodes=%d draws=%d alive=%d kills=%d level=%d window=%dx%d gpu=\"%s\" garden=%d stream_max=%.2f chunks=%d at=%d,%d" % [
		int(with_lab), int(use_horde), count, int(player_fires), int(floaters), rng_seed, n, avg,
		_pct(sorted, 0.95), _pct(sorted, 0.99), sorted[n - 1] if n > 0 else 0.0,
		_proc_ms / s, _phys_ms / s, int(_nodes / s), int(_draws / s), _alive, _kills(), _level(),
		get_window().size.x, get_window().size.y,
		RenderingServer.get_video_adapter_name(), garden,
		float(_map.get("stream_usec_max")) / 1000.0 if is_instance_valid(_map) else 0.0, WorldGen.chunks_made,
		int(_player.global_position.x), int(_player.global_position.y),
	]
	if visual_style != "":
		line += " style=%s" % visual_style
	var mech := _map.get_node_or_null("MapMechanics") if is_instance_valid(_map) else null
	if mech != null:
		# Mecânicas do chão (plano 2026-12-11-mapas-interativos): µs médios do _physics_process delas e selvagens atingidos.
		line += " mapfx_us=%.1f mapfx_foes=%d" % [float(mech.get("usec_total")) / maxf(1.0, float(mech.get("ticks_timed"))), int(mech.get("foe_poisoned")) + int(mech.get("foe_burned")) + int(mech.get("foe_confused")) + int(mech.get("foe_rooted")) + int(mech.get("foe_slowed"))]
	if sfx_on:
		var bank := get_node_or_null("/root/AudioDirector/Sfx")
		line += " sfx_queued=%d sfx_culled=%d sfx_plays=%d" % [Sfx.queued, Sfx.culled, int(bank.get("plays")) if bank else -1]
	print(line)
	var file := FileAccess.open("user://stress_results.txt", FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open("user://stress_results.txt", FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_line("%s %s" % [Time.get_datetime_string_from_system(), line])
		file.close()
	if quit_when_done:
		get_tree().quit()


func _level() -> int:
	var run := _world.get_node_or_null("RunDirector")
	return int(run.get("level")) if run else -1


func _kills() -> int:
	var run := _world.get_node_or_null("RunDirector")
	return int(run.get("kills")) if run else -1


func _pct(sorted: PackedFloat32Array, q: float) -> float:
	if sorted.is_empty():
		return 0.0
	var idx := clampi(int(ceil(q * float(sorted.size()))) - 1, 0, sorted.size() - 1)
	return sorted[idx]


## Janela fixa, para a medição não depender dos ajustes de quem joga. Do tamanho do monitor vai em tela cheia.
func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if _window == Vector2i.ZERO or _window == DisplayServer.screen_get_size():
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	window.size = _window


var held_ids := ""
var weather_kind := "" ## --weather=sun|rain|sand|snow|fog: clima forçado no máximo (plano 2026-12-08-clima, W4)
## --wxmap=0: sem o clima no mapa (WeatherMap sai; chão, árvores e horda sem marca), para medir o custo dele
## (plano 2026-12-08-clima-no-mapa).
var wx_map := true
## --sfx=1: os efeitos de som rodam o caminho inteiro (fila, agregação, pool de vozes) — com --audio-driver Dummy, mudos.
## Sem a flag ficam desligados, para a linha de base não mudar (plano 2026-12-08-som, sons de combate).
var sfx_on := false
## --style=classic|hd2d: estilo visual da medição; vazio deixa o ajuste como está.
var visual_style := ""


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		if parts.size() != 2:
			continue
		var key := parts[0]
		var value := parts[1]
		match key:
			"held":
				held_ids = value
			"style":
				visual_style = value
			"weather":
				weather_kind = value
			"wxmap":
				wx_map = value != "0"
			"sfx":
				sfx_on = value != "0"
			"count":
				count = int(value)
			"crit":
				_crit = float(value)
			"lab":
				with_lab = value != "0"
			"garden":
				garden = int(value)
			"fire":
				player_fires = value != "0"
			"floaters":
				floaters = value != "0"
			"seed":
				rng_seed = int(value)
			"duration":
				duration = float(value)
			"warmup":
				warmup = float(value)
			"horde":
				use_horde = value != "0"
			"horde_draw":
				horde_draw = value != "0"
			"cast":
				run_cast = value != "0"
			"shiny":
				shiny_alive = value != "0"
			"allies":
				allies = clampi(int(value), 0, 2)
			"size":
				var wh := value.split("x")
				_window = Vector2i(int(wh[0]), int(wh[1])) if wh.size() == 2 else Vector2i.ZERO
			"shot":
				_shot = value
			"radar":
				_radar = float(value)
			"walk":
				var v := value.split(",")
				_walk = Vector2(float(v[0]), float(v[1])) if v.size() == 2 else Vector2.ZERO
			"at":
				var p := value.split(",")
				_start = Vector2(float(p[0]), float(p[1])) if p.size() == 2 else Vector2.INF
			"specials":
				SpecialField.mode = clampi(int(value), 0, 2)
			"evo":
				_evo = int(value)
			"moves":
				_moves.assign(Array(value.split(",")))
			"aim":
				# auto: mira no inimigo (tecla Q). Sem isto, a mira segue o mouse parado e golpes
				# de mira única (Chicote, Folha Navalha) vão sempre para o mesmo lado.
				_aim_auto = value == "auto"
			"strip":
				# Diagnóstico: remove nós da clareira pelo nome (ex.: --strip=HUD,Atmosphere).
				_strip.assign(Array(value.split(",")))
