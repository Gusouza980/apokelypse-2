class_name RunLoader
extends CanvasLayer

## Tela de loading da run (plano 2026-12-02-loading-da-run, T2). Vive na raiz da árvore, por cima da troca de
## cena: carrega a clareira em segundo plano (progresso real), troca de cena, aquece o que o jogo só criaria
## no primeiro uso (T3) e segura a partida parada (árvore pausada, RunDirector em "loading") até terminar.
## O progresso só sobe. O desenho (Pikachu carregando a bateria) fica em LoadingScene
## (plano 2026-12-03-loading-pikachu); aqui fica só a orquestração.

const SCENE := "res://scenes/slice_clearing.tscn"
const FADE_OUT := 0.25
## A tela fica pelo menos isto, para não piscar quando tudo carrega rápido.
const MIN_SHOW := 0.8
## Limite da espera pela bateria completar depois do 100% real (a carga mostrada é suavizada).
const FINISH_WAIT := 0.6
## Fatia do progresso para cada etapa (somam 1).
const LOAD_SHARE := 0.5
const BUILD_SHARE := 0.1
const CAST_SHARE := 0.1
## Aquecimento: efeitos e criaturas nascem fora da tela, longe de tudo, e somem antes de a partida começar.
const WARM_FAR := Vector2(90000, 90000)
const WARM_FRAMES := 8
const WARM_SHADERS: Array[String] = ["res://shaders/fire_aura.gdshader", "res://shaders/leaf_orbit.gdshader",
	"res://shaders/wisp_lure.gdshader"]
const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")

var _scene: LoadingScene
var _shown := 0.0
var _started_ms := 0


## Começa a run: a única porta de entrada (Partir, escolha de Pokémon e "jogar de novo").
static func start(tree: SceneTree) -> void:
	if tree.root.has_node("RunLoader"):
		return
	var loader := RunLoader.new()
	loader.name = "RunLoader"
	tree.root.add_child(loader)
	loader.run()


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_started_ms = Time.get_ticks_msec()
	_scene = LoadingScene.new()
	add_child(_scene)


## O progresso nunca anda para trás.
func _set_progress(value: float, text: String) -> void:
	_shown = maxf(_shown, clampf(value, 0.0, 1.0))
	_scene.set_progress(_shown, text)


func run() -> void:
	var tree := get_tree()
	_set_progress(0.0, "Carregando a clareira")
	await tree.process_frame
	var packed: PackedScene
	if DisplayServer.get_name() == "headless":
		# Sem renderizador (checks), a carga em thread não consegue carregar os shaders: vai direto na síncrona.
		packed = load(SCENE) as PackedScene
	else:
		var progress: Array = []
		ResourceLoader.load_threaded_request(SCENE)
		while ResourceLoader.load_threaded_get_status(SCENE, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_set_progress(float(progress[0]) * LOAD_SHARE, "Carregando a clareira")
			await tree.process_frame
		packed = ResourceLoader.load_threaded_get(SCENE) as PackedScene
	_set_progress(LOAD_SHARE, "Montando o mundo")
	await tree.process_frame
	await tree.process_frame # a tela aparece desenhada antes do quadro pesado da troca
	var old := tree.current_scene
	tree.change_scene_to_packed(packed)
	while tree.current_scene == old or tree.current_scene == null:
		await tree.process_frame
	var director := tree.current_scene.get_node("RunDirector")
	director.set("state", "loading")
	tree.paused = true
	_set_progress(LOAD_SHARE + BUILD_SHARE, "Sorteando a horda")
	await tree.process_frame # a tela aparece antes do quadro do sorteio e do atlas novo
	(tree.current_scene.get_node("Horda") as HordeSystem).set_cast(RunCast.roll(Rng.spawn, -1, RunConfig.mode, RunConfig.threat, SiteTheme.current()))
	_set_progress(LOAD_SHARE + BUILD_SHARE + CAST_SHARE, "Preparando os efeitos")
	await _warm_up(tree)
	_set_progress(1.0, "Pronto")
	var left := MIN_SHOW - float(Time.get_ticks_msec() - _started_ms) / 1000.0
	if left > 0.0:
		await tree.create_timer(left).timeout
	# A bateria mostrada (suavizada) fecha o 100% e solta o clarão antes de a tela sumir.
	var limit := Time.get_ticks_msec() + int(FINISH_WAIT * 1000.0)
	while not _scene.is_finished() and Time.get_ticks_msec() < limit:
		await tree.process_frame
	director.set("time", 0.0)
	director.set("state", "playing")
	tree.paused = false
	var fade := create_tween().set_parallel()
	for child in get_children():
		fade.tween_property(child, "modulate:a", 0.0, FADE_OUT)
	await fade.finished
	queue_free()


## Cria agora o que a partida criaria só no primeiro uso e que engasga o quadro (plano, seção 1, Parte B):
## a camada de efeitos (22 camadas e seus shaders), as partículas em lote e uma criatura de cada espécie
## (primeiro desenho da horda). Com a árvore pausada, os três nós rodam em PROCESS_MODE_ALWAYS só aqui.
func _warm_up(tree: SceneTree) -> void:
	Fx.spawn(tree, Fx.FLARE, WARM_FAR, Vector2(2, 2), 0.1)
	for kind in 8:
		Parts.burst(tree, kind, WARM_FAR, 1, 10.0, 0.0, 0.1, Color.WHITE, 3.0, 0.1)
	var world := tree.get_first_node_in_group("world")
	var nodes: Array[Node] = [world.get_node("FireFx"), world.get_node("FxParticles"), tree.current_scene.get_node("Horda")]
	for node in nodes:
		node.process_mode = Node.PROCESS_MODE_ALWAYS
	var horde := nodes[2]
	var species := int(horde.call("species_count"))
	for sid in species:
		horde.call("spawn", sid, WARM_FAR)
	# Tiros do jogador e dos inimigos e golpes de área: nasciam (e compilavam o shader) no primeiro disparo.
	ShotSystem.of(tree).warm()
	((horde as HordeSystem).shots as EnemyShots).warm()
	AreaSystem.of(tree)
	# Shaders dos quads que só nascem no primeiro uso (visual das evoluções): Nitro, escudo de folhas e puxão do
	# Fogo-fátuo. Um quad minúsculo e transparente perto do jogador (fora da tela o canvas descartaria o desenho).
	var warm_quads: Array[Sprite2D] = []
	var player := tree.get_first_node_in_group("player") as Node2D
	for path in WARM_SHADERS:
		var quad := Sprite2D.new()
		quad.texture = preload("res://scripts/fire_vfx.gd").white()
		quad.scale = Vector2(0.02, 0.02)
		quad.modulate.a = 0.01 # com 0 o canvas pula o desenho (e o shader não compila)
		var mat := ShaderMaterial.new()
		mat.shader = load(path) as Shader
		quad.material = mat
		world.add_child(quad)
		quad.global_position = player.global_position if player else Vector2.ZERO
		warm_quads.append(quad)
	var pad := _warm_boss()
	for i in WARM_FRAMES:
		_set_progress(LOAD_SHARE + BUILD_SHARE + CAST_SHARE + (1.0 - LOAD_SHARE - BUILD_SHARE - CAST_SHARE) * float(i) / float(WARM_FRAMES), "Acordando a horda")
		await tree.process_frame
	_boss_art = null
	if pad != null:
		pad.queue_free()
	horde.call("clear")
	for quad in warm_quads:
		quad.queue_free()
	await tree.process_frame
	for node in nodes:
		node.process_mode = Node.PROCESS_MODE_INHERIT


var _boss_art: LegendHazardArt
static var _boss_sheets: Array[Resource] = [] ## folhas do chefe do local, seguras até a partida seguinte


## O chefe que encerra o local (líder ou lendário): os shaders dos golpes comuns dele e as folhas de animação. Sem isso, o
## quadro em que ele nascia levava ~200 ms.
func _warm_boss() -> Control:
	_boss_sheets.clear()
	var fight := Gyms.fight_of(RunConfig.site)
	if fight == null or fight.team.is_empty():
		return null
	var stage := GymMon.skin_stage(fight)
	var fams := PackedInt32Array()
	for m in fight.team:
		for f in GymMon.kit_families(m, stage):
			if not fams.has(f):
				fams.append(f)
		for anim: String in ["Idle", "Walk", "Attack", "Shoot", "Charge"]:
			var path := "res://assets/pokemon/%d/%s.png" % [m.dex, anim]
			if ResourceLoader.exists(path):
				_boss_sheets.append(load(path))
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(pad)
	_boss_art = LegendHazardArt.new()
	_boss_art.set_elite_stage(maxi(stage, 0))
	_boss_art.prewarm(pad, fams)
	return pad
