extends SceneTree

## Quadros dos ataques dos lendários (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual): abre a fenda do
## lendário, espera a luta, deixa o jogador invulnerável (dev_god), desliga o sorteio do cérebro e dispara cada ataque com
## brain.start(); salva o meio do aviso e o meio do golpe (e alguns quadros extras) em
## docs/legend-attacks/<lendário>-<ataque>-<quadro>.png. Precisa de janela (não roda headless).
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_legend_attacks.gd [-- --dex=144] [--out=pasta] [--only=shards]
##         [--bench=1] [--hitch=1]
## --dex: 144 Articuno, 145 Zapdos, 146 Moltres, 151 Mew (a cena de entrada é pulada como em check_legend_fight);
## 150 Mewtwo: run da Caverna Cerúlea com horda, fenda e elite desligadas, o RunDirector chama _spawn_mewtwo(false) e o
## Mewtwo fica parado acima do jogador entre os ataques (o centro dos ataques dele é o jogador no start()).
## --bench=1: não salva; repete cada ataque e o pior caso do lendário (BENCH) e imprime o custo do _draw dos perigos
## (CPU, µs) e o tempo de quadro com e sem os perigos visíveis (rodar com __GL_SYNC_TO_VBLANK=0 --disable-vsync).
## --hitch=1: não salva; mede o pior quadro desde o começo da luta (aquecimento do shader) e no 1º desenho de cada
## ataque da sessão (o engasgo da compilação do shader aparece aqui).

const NAMES := {144: "articuno", 145: "zapdos", 146: "moltres", 151: "mew", 150: "mewtwo"}
const MEWTWO_AT := Vector2(-200.0, -60.0) ## onde o Mewtwo fica parado em relação ao jogador (captura do 150; a tela é larga)

## Por ataque: [rótulo, instante] em s desde o start(). "tele" e "act" são trocados pelo aviso real do ataque.
const SHOTS := {
	# Zapdos
	"shock": [["aviso", "tele*0.6"], ["golpe", "tele+0.12"]],
	"drill": [["aviso", "tele*0.5"], ["golpe", "tele+0.12"]],
	"thunder": [["aviso", "tele*0.6"], ["golpe", "tele*0.85+0.08"], ["golpe2", "2.3"]],
	"orbs": [["aviso", "tele*0.6"], ["golpe", "tele+0.5"], ["golpe2", "tele+1.2"]],
	"rods": [["aviso", "tele*0.6"], ["golpe", "tele+0.4"]],
	"volt": [["aviso", "tele*0.6"], ["golpe", "tele+0.3"], ["golpe2", "tele*2+1.1+0.3"]],
	# Moltres
	"flare": [["aviso", "tele*0.6"], ["golpe", "tele+0.15"]],
	"twister": [["aviso", "tele*0.6"], ["golpe", "tele+1.5"]],
	"fissure": [["aviso", "tele*0.6"], ["golpe", "tele+0.8"]],
	"feather": [["aviso", "tele*0.6"], ["golpe", "tele+1.3"]],
	"blaze": [["aviso", "tele*0.6"], ["golpe", "tele+0.4"], ["golpe2", "tele*1.8+0.5+0.4"]],
	"embers": [["aviso", "tele*0.7"], ["golpe", "tele+0.7"], ["golpe2", "tele+2.0"]],
	# Mew
	"fan": [["aviso", "tele*0.6"], ["golpe", "tele+0.1"]],
	"twins": [["aviso", "tele*0.4"], ["golpe", "tele+0.25"]],
	"cshards": [["aviso", "tele*0.5"], ["golpe", "tele+0.12"]],
	"decoys": [["aviso", "tele*0.6"], ["golpe", "tele+0.15"]],
	"rings": [["aviso", "tele*0.5"], ["golpe", "tele*0.9+0.6"], ["golpe2", "tele*0.9+1.1+1.0"]],
	"rupture": [["aviso", "tele*0.6"], ["golpe", "tele+0.5"], ["golpe2", "tele+1.0"]],
	# Articuno
	"blizzard": [["aviso", "tele*0.5"], ["trava", "tele-0.12"], ["golpe", "tele+0.7"]],
	"shards": [["aviso", "tele*0.6"], ["golpe", "tele+0.35"], ["golpe2", "tele+0.9"]],
	"twisters": [["aviso", "tele*0.6"], ["golpe", "tele+1.2"]],
	"spikes": [["aviso", "tele*0.5"], ["aviso2", "tele*0.9"], ["golpe", "tele+0.12"]],
	"polar": [["aviso", "tele*0.35"], ["trava", "tele-0.15"], ["golpe", "tele+0.2"]],
	"freeze": [["aviso", "tele*0.5"], ["anel-aviso", "tele*1.5+0.5"], ["golpe", "tele*2+0.5+0.6"], ["golpe2", "tele*2+0.5+1.3"]],
	# Mewtwo (legend_brain._cast_*: Psíquico 4 círculos a cada 0,35 s; Tempestade 18 a cada 0,17 s, aviso tele*0.85)
	"shadow_ball": [["aviso", "tele*0.6"], ["golpe", "tele+0.55"]],
	"psychic": [["aviso", "0.5"], ["golpe", "tele*0.9+0.08"], ["golpe2", "1.05+tele*0.9+0.1"]],
	"barrier": [["aviso", "tele*0.5"], ["golpe", "tele+0.15"]],
	"mind_wave": [["aviso", "tele*0.5"], ["golpe", "tele+0.5"]],
	"confuse": [["aviso", "tele*0.6"], ["golpe", "tele+0.6"]],
	"siege": [["aviso", "tele*0.6"], ["golpe", "tele+0.12"]],
	"clones": [["aviso", "tele*0.6"], ["golpe", "tele+0.1"]],
	"pulse": [["aviso", "tele*0.5"], ["golpe", "tele+0.6"], ["golpe2", "0.9+tele*0.9+0.6"]],
	"shatter": [["aviso", "tele*0.6"], ["golpe", "tele+0.12"], ["golpe2", "tele*2+0.5+0.12"]],
	"storm": [["aviso", "0.9"], ["golpe", "1.7"], ["golpe2", "2.8"]],
}

var _dex := 144
var _out := "res://docs/legend-attacks"
var _only := ""
var _bench := false
var _no_hz := false ## --nohz=1: esconde os perigos (diagnóstico: o que é do resto da cena)
var _hitch := false
var _scene: Node
var _started := false
var _done := false
var _player: Node2D
var _brain: Node
var _hz: LegendHazards
var _body: Node2D
var _hold := Vector2.ZERO
var _body_hold := Vector2.ZERO ## Mewtwo: onde o corpo fica parado durante a captura
var _home := Vector2.ZERO ## Mewtwo: onde o jogador começou


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dex="):
			_dex = int(a.substr(6))
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--nohz="):
			_no_hz = a.substr(7) != "0"
		elif a.begins_with("--hitch="):
			_hitch = a.substr(8) != "0"
		elif a.begins_with("--bench="):
			_bench = a.substr(8) != "0"
	root.get_node("SaveGame").set("enabled", false)
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	root.get_node("Rng").set("fixed_seed", 3)
	seed(3)
	root.get_node("RunConfig").mode = "easy"


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	if _brain != null:
		# o cérebro fica ligado (os passos com tempo — investida, raios da Trovoada, 2ª onda — dependem do _process
		# dele), mas sem sortear ataque nem tiro de preenchimento
		_brain.set("_rest", 1.0e9)
		_brain.set("_cd_shot", 1.0e9)
	if _player != null and _hold != Vector2.ZERO:
		_player.global_position = _hold
		_player.set("velocity", Vector2.ZERO)
	if _body != null and is_instance_valid(_body) and _body_hold != Vector2.ZERO:
		_body.global_position = _body_hold
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _secs(s: float) -> void:
	await _frames(maxi(1, int(round(s * 60.0))))


func _until(cond: Callable, ms := 40000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > ms:
			return false
		await process_frame
	return true


func _run() -> void:
	var cfg := root.get_node("RunConfig")
	cfg.owned = [4] as Array[int]
	cfg.dex = 4
	if _dex == 150:
		cfg.set("site", "cerulean_cave")
		cfg.set("threat", Regions.threat_of("cerulean_cave"))
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(4)
	if _dex == 150:
		await _run_mewtwo()
		return
	var rift := _scene.get_node("RunDirector/Rift")
	rift.call("debug_force", _dex)
	# Cena de entrada (Zapdos, Moltres, Mew, Articuno): pula pelo skip() dela (devolve câmera e HUD como no jogo).
	await _until(func() -> bool: return str(rift.call("phase")) == "intro" or str(rift.call("phase")) == "fight", 8000)
	await _frames(2)
	if str(rift.call("phase")) == "intro" and rift.get("_intro") != null:
		(rift.get("_intro") as Node).call("skip")
	var t_fight := Time.get_ticks_usec()
	if not await _until(func() -> bool: return str(rift.call("phase")) == "fight"):
		push_error("a luta não começou")
		return _end()
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	await _frames(3)
	for b in get_nodes_in_group("legend"):
		_body = b as Node2D
	_brain = _body.get_node_or_null("Brain") if _body != null else null
	if _brain == null:
		push_error("sem cérebro")
		return _end()
	_hz = _brain.get("hazards")
	# LegendHazards.set_arena faz `center = center` (o parâmetro sombreia o campo), então o centro fica em (0, 0) e a
	# bola que sai de world_r em volta da origem do mundo some no 1º passo. Só para a captura: o centro certo.
	if _hz.center == Vector2.ZERO:
		_hz.center = _brain.get("_center")
	_body.set("hp", float(_body.get("max_hp")))
	await _attack_all(t_fight)


## Mewtwo: sem fenda. A horda, a fenda e a elite param; o RunDirector cria o Mewtwo como no fim da run.
func _run_mewtwo() -> void:
	var run := _scene.get_node("RunDirector")
	for path in ["Horda", "RunDirector/Rift", "RunDirector/Elite"]:
		var n := _scene.get_node_or_null(path)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_home = _player.global_position
	_hold = _home
	await _frames(2)
	run.call("_spawn_mewtwo", false)
	var t_fight := Time.get_ticks_usec()
	await _frames(3)
	_body = get_first_node_in_group("finale") as Node2D
	if _body == null:
		push_error("o Mewtwo não apareceu")
		return _end()
	for c in _body.get_children():
		if c.get("hazards") is LegendHazards:
			_brain = c
	if _brain == null:
		push_error("sem cérebro")
		return _end()
	_hz = _brain.get("hazards")
	await _attack_all(t_fight)


## Parte comum: espera a tela limpar e captura, mede o custo ou o engasgo de cada ataque.
func _attack_all(t_fight := 0) -> void:
	if _hitch:
		_hz.visible = not _no_hz
		await _run_hitch(t_fight if t_fight > 0 else Time.get_ticks_usec())
		return _end()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	await _frames(30 if _bench else 240) # o aviso "uma fenda se abriu" some da tela
	if _bench:
		await _run_bench()
		return _end()
	for a in _brain.get("attacks"):
		var id := str(a["id"])
		if _only != "" and id != _only:
			continue
		await _capture(a)
	_end()


## Onde o jogador fica em cada ataque (a câmera o segue): perto do centro, ou atrás de um poste no Sopro Polar.
func _place(id: String) -> Vector2:
	if _dex == 150:
		# Mewtwo parado à esquerda do jogador; na Barreira mais longe, para o feixe parar nos cristais antes dele
		_body_hold = _home + (Vector2(-300.0, 0.0) if id == "barrier" else MEWTWO_AT)
		_body.global_position = _body_hold
		return _home
	var c: Vector2 = _brain.get("_center")
	var o := _body.global_position
	match id:
		"blizzard":
			return c + Vector2(-40, 110)
		"polar":
			var best := Vector3.ZERO
			var best_d := 1e9
			for b in _hz.blockers:
				var d := Vector2(b.x, b.y).distance_to(o)
				if b.z > 0.0 and d > 120.0 and d < best_d:
					best_d = d
					best = b
			if best.z > 0.0:
				var bp := Vector2(best.x, best.y)
				return bp + (bp - o).normalized() * 70.0
			return c + Vector2(0, 120)
		"spikes", "freeze":
			return c + Vector2(30, 60)
		"volt", "fissure", "rings", "rupture":
			return c + Vector2(40, 200)
		"blaze":
			return c + Vector2(-60, 170)
		"feather", "flare", "shock", "fan":
			# longe do lendário, na frente dele (os tiros não somem logo no jogador)
			var away := (c - o).normalized() if o.distance_to(c) > 40.0 else Vector2.DOWN
			return o + away * 230.0
	return c + Vector2(0, 150)


## Depois do start(): nas Estacas o jogador vai para o setor seguro e no Cierre fica na frente da brecha (a câmera mostra
## a saída).
func _after_start(id: String, at: Vector2) -> Vector2:
	var c: Vector2 = _brain.get("_center")
	if id == "twister":
		for i in _hz.count:
			if _hz.skin[i] == LegendHazards.SK_FIRE_TWISTER:
				return _hz.pos[i] + (c - _hz.pos[i]).normalized() * 150.0
	if id == "rods":
		# o jogador ao lado do 1º arco, do lado de dentro (a câmera mostra o arco e as duas hastes)
		for i in _hz.count:
			if _hz.skin[i] == LegendHazards.SK_ARC and _hz.t[i] >= 0.0:
				var mid: Vector2 = _hz.pos[i] + _hz.dir[i] * _hz.reach[i] * 0.5
				return mid + (c - mid).normalized() * 70.0
	if id == "spikes" or id == "freeze":
		var safe := int((_brain.get("_ctx") as RefCounted).get("safe")) # HazardCasts.sectors_close
		var mid := -PI + (PI / 2.0) * (float(safe) + 0.5)
		return c + Vector2.from_angle(mid) * 150.0
	return at


func _at(expr: String, tele: float) -> float:
	var e := Expression.new()
	e.parse(expr, ["tele"])
	return float(e.execute([tele]))


func _capture(a: Dictionary) -> void:
	var id := str(a["id"])
	_hz.clear()
	_hold = _place(id)
	await _frames(20)
	var ph := clampi(int(_brain.call("phase")), 1, 3)
	var tele := float(a.get("tele", 1.0)) * float((_brain.get("phases") as Array)[ph - 1].get("tele_k", 1.0))
	_brain.call("start", a)
	_hz.visible = not _no_hz
	_hold = _after_start(id, _hold)
	var clock := 0.0
	for shot in SHOTS.get(id, [["aviso", "tele*0.5"], ["golpe", "tele+0.2"]]):
		var when := _at(str(shot[1]), tele)
		await _secs(when - clock)
		clock = when
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := "%s/%s-%s-%s.png" % [_out, NAMES.get(_dex, str(_dex)), id, shot[0]]
		img.save_png(path)
		print("LEGENDCAP %s t=%.2f perigos=%d art=%dus" % [path, when, _hz.count, _hz.art.draw_usec if _hz.art else -1])
	await _until(func() -> bool: return _hz.busy() == 0, 8000)
	_body.set("hp", float(_body.get("max_hp")))


## Engasgo do 1º desenho: o pior quadro desde que a luta começou (o aquecimento roda aqui) e, para cada ataque, o pior
## quadro entre o start() e o fim dos perigos. Só o 1º ataque da sessão pagaria a compilação do shader.
func _run_hitch(t_fight: int) -> void:
	print("LEGENDHITCH começo da luta até agora: %.1f ms de setup (%d quadros esperados)" % [
		float(Time.get_ticks_usec() - t_fight) / 1000.0, 33])
	var worst := 0.0
	var last := Time.get_ticks_usec()
	var worst_f := 0
	var why := ""
	var hp0 := float(_body.get("hp"))
	var hit_f := -1
	for f in 180:
		await process_frame
		if hit_f < 0 and float(_body.get("hp")) < hp0:
			hit_f = f
		var now := Time.get_ticks_usec()
		if float(now - last) / 1000.0 > worst:
			worst = float(now - last) / 1000.0
			worst_f = f
			why = "process %.1f ms, física %.1f ms, objetos %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.OBJECT_COUNT)]
		last = now
	print("LEGENDHITCH ocioso (180 quadros, sem ataque): pior %.1f ms no quadro %d (1º dano no lendário: quadro %d; %s)" % [worst, worst_f, hit_f, why])
	for a in _brain.get("attacks"):
		var id := str(a["id"])
		if _only != "" and id != _only:
			continue
		_hz.clear()
		_hold = _place(id)
		await _frames(10)
		_brain.call("start", a)
		_hold = _after_start(id, _hold)
		worst = 0.0
		var at_f := 0
		var f := 0
		last = Time.get_ticks_usec()
		while (_hz.busy() > 0 or bool(_brain.get("_busy"))) and f < 900:
			await process_frame
			var now := Time.get_ticks_usec()
			var ms := float(now - last) / 1000.0
			if ms > worst:
				worst = ms
				at_f = f
			last = now
			f += 1
		print("LEGENDHITCH %-10s pior quadro %.1f ms (quadro %d de %d)" % [id, worst, at_f, f])
		_body.set("hp", float(_body.get("max_hp")))


## Custo do desenho: cada ataque sozinho e o pior caso (Estilhaços 36 bolas + Tornados + Estacas ao mesmo tempo), com os
## perigos visíveis e escondidos (a diferença é o custo do desenho: CPU do _draw + GPU do shader). Imprime o tempo de
## quadro (vsync desligado) e o _draw em µs.
const BENCH := {
	144: [["blizzard"], ["shards"], ["twisters"], ["spikes"], ["polar"], ["freeze"], ["shards", "twisters", "spikes"]],
	145: [["shock"], ["drill"], ["thunder"], ["orbs"], ["rods"], ["volt"], ["volt", "orbs"]],
	146: [["flare"], ["twister"], ["fissure"], ["feather"], ["blaze"], ["embers"], ["embers", "feather"]],
	151: [["fan"], ["twins"], ["cshards"], ["decoys"], ["rings"], ["rupture"], ["rings", "twins"]],
	150: [["shadow_ball"], ["psychic"], ["barrier"], ["mind_wave"], ["confuse"], ["siege"], ["clones"], ["pulse"],
		["shatter"], ["storm"], ["shatter", "storm"]],
}


func _run_bench() -> void:
	var by := {}
	for a in _brain.get("attacks"):
		by[str(a["id"])] = a
	for ids in BENCH.get(_dex, []):
		var on_ms := PackedFloat32Array()
		var off_ms := PackedFloat32Array()
		var art_us := PackedFloat32Array()
		var most := 0
		_hold = _place(str(ids[0]))
		for r in 2:
			for vis in [true, false]:
				_hz.clear()
				_hz.visible = vis
				await _frames(20)
				for id in ids:
					_brain.call("start", by[id])
				var last := Time.get_ticks_usec()
				var f := 0
				while (_hz.busy() > 0 or bool(_brain.get("_busy"))) and f < 3000:
					await process_frame
					var now := Time.get_ticks_usec()
					if f > 3:
						(on_ms if vis else off_ms).append(float(now - last) / 1000.0)
						if vis and _hz.art != null:
							art_us.append(float(_hz.art.draw_usec))
							most = maxi(most, _hz.art.drawn)
					last = now
					f += 1
				_body.set("hp", float(_body.get("max_hp")))
		_hz.visible = true
		print("LEGENDBENCH %-24s visíveis %s | escondidos %s | Δmédio %+.2f ms | _draw médio %.0f µs máx %.0f µs | perigos máx %d" % [
			"+".join(ids), _stats(on_ms), _stats(off_ms), _avg(on_ms) - _avg(off_ms), _avg(art_us), _max(art_us), most])
	print("LEGENDBENCH janela %dx%d gpu=\"%s\"" % [root.size.x, root.size.y, RenderingServer.get_video_adapter_name()])


func _stats(v: PackedFloat32Array) -> String:
	if v.is_empty():
		return "-"
	var s := v.duplicate()
	s.sort()
	return "avg=%.2f p95=%.2f max=%.2f ms (n=%d)" % [_avg(v), s[int(s.size() * 0.95)], s[s.size() - 1], s.size()]


func _avg(v: PackedFloat32Array) -> float:
	var t := 0.0
	for x in v:
		t += x
	return t / maxf(1.0, float(v.size()))


func _max(v: PackedFloat32Array) -> float:
	var m := 0.0
	for x in v:
		m = maxf(m, x)
	return m


func _imax(v: PackedInt32Array) -> int:
	var m := 0
	for x in v:
		m = maxi(m, x)
	return m


func _end() -> void:
	print("LEGEND_CAPTURE_DONE")
	_done = true
	quit()
