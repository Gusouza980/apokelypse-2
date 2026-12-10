extends Node2D

## O Passo das Fitas: a arena do Articuno na fenda (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md).
## Substitui o rift_arena.gd só para o dex 144 (mesmo nome de nó "RiftArena": a limpeza do
## rift_system._finish vale igual). Mesmo raio de movimento da arena genérica (rift_system._keep); nada
## aqui tem colisão.
##
## Um mirante circular no alto de uma serra (arte de tools/gen_articuno_art.py, seed 144): terra marrom,
## cascalho ocre e lajes escuras; a trilha entra pelo sul, some no meio e reaparece ao norte junto à
## encosta; o paredão a oeste; o precipício a leste, de onde se veem os dois picos. Estacas de madeira
## com fitinhas vermelhas curtas, desbotadas, presas por um nó, marcam a trilha.
##
## Camadas (o nó fica em z −1, como as outras arenas; o que precisa ficar acima do jogador usa z
## absoluto — nada disso fica ao alcance do jogador, que para em 9,6 tiles do centro):
## - Sky: céu, mar de nuvens e os dois picos com paralaxe (shaders/articuno_sky.gdshader), por cima do
##   mapa e só onde o mirante é transparente;
## - Floor (shaders/articuno_floor.gdshader): o chão com a neve, as faixas atrás das estacas, a
##   varredura das asas e a placa de gelo; Drifts: os montes de neve da borda;
## - GroundFx: sombra do Articuno; as sombras dos cristais;
## - Posts: as 12 estacas são objetos em pé (peças únicas do mapa, não massa): um nó cada, num
##   contêiner com ordenação por Y no mundo (o parceiro passa na frente ou atrás delas), cada uma com a
##   sua fita vermelha (articuno_flag.gdshader) e base sólida (`push_out`, usado pelo rift_system._keep);
## - Crystals (o rastro de cristais de gelo, articuno_crystals.gd), ArticunoActor, Shards (lascas);
## - Storm: a cortina da nevasca em volta da câmera (articuno_storm.gdshader); partículas GPU de neve.
## Tudo o que se mexe na cena é função do tempo `t` (articuno_cue.gd): pular cai no estado certo.
## Também é dona da música do Articuno (bus Music) e, na luta, do vento e do tac… tac… da fita do sul.

const Cue := preload("res://scripts/articuno_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const ActorScript := preload("res://scripts/articuno_actor.gd")
const CrystalsScript := preload("res://scripts/articuno_crystals.gd")
const SKY_SHADER := preload("res://shaders/articuno_sky.gdshader")
const FLOOR_SHADER := preload("res://shaders/articuno_floor.gdshader")
const STORM_SHADER := preload("res://shaders/articuno_storm.gdshader")
const FLAG_SHADER := preload("res://shaders/articuno_flag.gdshader")
const ART_DIR := "res://assets/arena/articuno/%s.png"
const GLOW_TEX := preload("res://assets/vfx/glow.png")
const AUDIO := "res://assets/audio/articuno/%s.wav"
const THEME_PATH := "res://assets/audio/articuno/articuno_theme.wav"
const THEME_META := "res://assets/audio/articuno/articuno_theme.json"

## 1 px de arte = 2 px de mundo (PmdSprite.ART, PX do web).
const ART := PmdSprite.ART
const TILE := 32.0
const HALF := 760.0 ## mirante.png cobre [−HALF, HALF] (1 texel = 2 px)
## Geometria (px de mundo, local à arena; "tela" = y − altura). Igual a tools/gen_articuno_art.py.
const PLATEAU_R := 404.0
const WALL_P0 := Vector2(-480.0, 90.0)
const WALL_P1 := Vector2(-110.0, -420.0)
const EAST_X := 420.0 ## além daqui é o precipício (a neve densa da luta fica lá)
## As estacas (pé, local à arena): 0 é a da entrada sul (tac… tac…); 3 é a mais próxima de onde o
## parceiro para (a fita azul parece amarrada nela); 4 é "a próxima" que some na nevasca; 8–10 vão da
## borda leste até o centro.
const STAKES: Array[Vector2] = [
	Vector2(44, 352), Vector2(-56, 304), Vector2(-104, 168), Vector2(-152, 112), Vector2(-150, -40),
	Vector2(-128, -150), Vector2(-100, -270), Vector2(-80, -372), Vector2(340, 40), Vector2(252, 18),
	Vector2(164, 4), Vector2(-88, 240),
]
const KNOT := Vector2(-10.0, -49.0) ## onde a fita sai do nó (relativo ao pé da estaca)
const POST_R := 8.0 ## raio sólido do pé da estaca (madeira + pedras)
const ENTRY_STAKE := 0
const BLUE_STAKE := 3
const NEXT_STAKE := 4
## O parceiro: entra pelo sul, para (perdido) e se abriga junto ao paredão.
const PARTNER_FROM := Vector2(26, 470)
const PARTNER_STOP := Vector2(-128, 96)
const SHELTER_AT := Vector2(-215, 22)
const PARTNER_END := Vector2(-196, 12) ## um passo para fora do abrigo
## O Articuno: desce na metade norte, paira de asas abertas e pousa na borda norte.
const DESCENT_FEET := Vector2(60, -262)
## paira a nordeste, sobre a borda do precipício: atrás dele só o céu e os dois picos
const HOVER_FEET := Vector2(220, -240)
const HOVER_LIFT := 150.0
const LAND_FEET := Vector2(76, -262)
## Posição de batalha: avança um pouco do pouso para o centro (com a câmera no parceiro ele fica
## abaixo da barra do chefe e da HUD do topo). O chefe nasce aqui.
const BATTLE_FEET := Vector2(34, -104)
const SEED := 144
## Picos: canto superior esquerdo da imagem com a câmera de abertura (articuno_intro.SH_OPEN).
const PEAKS_REF := Vector2(155, 100)
const PEAKS_AT := Vector2(400, -160)
const PEAKS_SIZE := Vector2(430, 238)
## Depois que somem na nevasca, os picos voltam atrás do Articuno no plano geral (articuno_intro.SH_WIDE):
## licença de cena (a câmera olha para nordeste), trocada enquanto estão escondidos.
const PEAKS_TAB_REF := Vector2(180, -290)
const PEAKS_TAB_AT := Vector2(70, -548)

var t := -1.0
var _cine := false
var _wind_t := 0.0 ## vento acumulado (unidade dos shaders)
var _wind_tab := PackedFloat32Array()

var _sky_mat: ShaderMaterial
var _floor_mat: ShaderMaterial
var _drifts: Node2D
var _ground: Node2D
var _posts: Node2D ## as estacas em pé, no mundo (ordenadas por Y com o parceiro)
var _flag_mats: Array[ShaderMaterial] = []
var _crystals: Node2D
var _actor: Node2D
var _shards: Node2D
var _storm: Node2D
var _storm_mat: ShaderMaterial
var _music: AudioStreamPlayer
var _wind_loop: AudioStreamPlayer
var _tac: AudioStreamPlayer2D
var _tac_next := 0.0
var _shadow_tex: Texture2D
var _bank := Kit.Bank.new(AUDIO)
var _atmosphere: CanvasItem

# estado por quadro (função de t)
var _stretch := PackedFloat32Array()
var _flag_alpha := PackedFloat32Array()
var _hide_a := 0.0
var _hide_b := 0.0
var _density := 0.0
var _snow := 0.0
var _drift := 0.0
var _sweep := -1.0
var _ice := 0.0
var _shelter := 0.0
var _east := 0.0

## Preenchido pelo diretor antes de set_time: o centro do corpo do Articuno (tela), INF antes de ele existir.
var bird_at := Vector2.INF
## Para o véu: onde o parceiro está (a nevasca não o apaga) e onde o Articuno aparece.
var partner_at := Vector2.ZERO
var gap_at := Vector2.ZERO
var actor_shadow := Vector3.ZERO ## (x, y) no chão e altura
var actor_shadow_a := 0.0

# lascas de gelo das penas (struct-of-arrays, seed): partida, origem, tipo (0 ricocheteia, 1 se finca),
# primeiro ponto no chão, tempo até ele, segundo ponto (ricochete), giro e tamanho
const N_SHARDS := 26
var _sh_t0 := PackedFloat32Array()
var _sh_from := PackedVector2Array()
var _sh_kind := PackedInt32Array()
var _sh_p1 := PackedVector2Array()
var _sh_t1 := PackedFloat32Array()
var _sh_p2 := PackedVector2Array()
var _sh_arc := PackedFloat32Array()
var _sh_spin := PackedFloat32Array()
var _sh_size := PackedFloat32Array()

# partículas
var _fine: GPUParticles2D
var _big: GPUParticles2D
var _fall: GPUParticles2D
var _front_l: GPUParticles2D
var _front_r: GPUParticles2D
var _puff: GPUParticles2D
var _frost: GPUParticles2D


func _ready() -> void:
	z_index = -1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shadow_tex = _dot_tex(64, 1.4)
	_build_wind()
	_build_shards()
	_stretch.resize(STAKES.size())
	_flag_alpha.resize(STAKES.size())
	# o que se vê além do precipício
	var sky := _layer("Sky", func() -> void: get_node("Sky").draw_rect(Rect2(-3000, -3000, 6000, 6000), Color.WHITE))
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter("mask", _art("mirante"))
	_sky_mat.set_shader_parameter("mask_half", HALF)
	_sky_mat.set_shader_parameter("peaks", _art("peaks"))
	_sky_mat.set_shader_parameter("peaks_at", PEAKS_AT)
	_sky_mat.set_shader_parameter("peaks_size", PEAKS_SIZE)
	_sky_mat.set_shader_parameter("ref", PEAKS_REF)
	sky.material = _sky_mat
	_abs_z(sky, 1)
	# o chão com neve e gelo
	var floor_node := _layer("Floor", func() -> void: get_node("Floor").draw_texture_rect(_art("mirante"), Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), false))
	floor_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = FLOOR_SHADER
	_floor_mat.set_shader_parameter("mask", _art("mirante_mask"))
	_floor_mat.set_shader_parameter("half_size", HALF)
	var pts := PackedVector2Array()
	for s in STAKES:
		pts.append(s)
	_floor_mat.set_shader_parameter("stakes", pts)
	_floor_mat.set_shader_parameter("wall_p0", WALL_P0)
	_floor_mat.set_shader_parameter("wall_n", Vector2(WALL_P1.y - WALL_P0.y, WALL_P0.x - WALL_P1.x).normalized() * -1.0)
	floor_node.material = _floor_mat
	var drifts := Sprite2D.new()
	drifts.name = "Drifts"
	drifts.texture = _art("drifts")
	drifts.scale = Vector2(2.0, 2.0)
	drifts.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(drifts)
	_drifts = drifts
	_ground = _layer("GroundFx", _draw_ground)
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# o rastro de cristais (as sombras ficam no chão, abaixo do parceiro)
	_crystals = Node2D.new()
	_crystals.name = "Crystals"
	_crystals.set_script(CrystalsScript)
	add_child(_crystals)
	_crystals.set("knot", STAKES[BLUE_STAKE] + KNOT)
	var cshadow: Node2D = _crystals.get("shadow")
	add_child(cshadow)
	move_child(cshadow, _ground.get_index() + 1)
	_abs_z(_crystals, 6)
	_build_posts()
	_actor = Node2D.new()
	_actor.name = "ArticunoActor"
	_actor.set_script(ActorScript)
	add_child(_actor)
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_abs_z(_actor, 6) # acima da cortina da nevasca: a silhueta aparece no vão entre as cortinas
	_shards = _layer("Shards", _draw_shards)
	_shards.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_abs_z(_shards, 6)
	# a cortina da nevasca (um quad do tamanho da vista, que segue a câmera)
	_storm = Node2D.new()
	_storm.name = "Storm"
	_storm_mat = ShaderMaterial.new()
	_storm_mat.shader = STORM_SHADER
	_storm_mat.set_shader_parameter("shelter_at", SHELTER_AT)
	_storm_mat.set_shader_parameter("east_x", EAST_X)
	_storm.material = _storm_mat
	_storm.draw.connect(_draw_storm)
	add_child(_storm)
	_abs_z(_storm, 5)
	_make_fx()
	set_time(0.0, 0.0)


## Peças que dependem do mundo (música, vento da luta, a fita do sul). Chamar depois de o nó estar no mundo.
func mount() -> void:
	if _music != null:
		return
	_music = AudioStreamPlayer.new()
	_music.name = "ArticunoMusic"
	_music.bus = &"Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_wind_loop = AudioStreamPlayer.new()
	_wind_loop.name = "ArticunoWind"
	_wind_loop.bus = &"Sfx"
	_wind_loop.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_wind_loop)
	_tac = AudioStreamPlayer2D.new()
	_tac.name = "ArticunoTac"
	_tac.bus = &"Sfx"
	_tac.process_mode = Node.PROCESS_MODE_ALWAYS
	_tac.position = STAKES[ENTRY_STAKE] + KNOT
	_tac.max_distance = 1500.0
	_tac.attenuation = 1.3
	add_child(_tac)
	# as estacas ficam no mundo, ordenadas por Y junto com o parceiro (saem com a arena)
	var host := get_parent()
	if host and _posts.get_parent() == null:
		host.add_child(_posts)
		_posts.global_position = global_position
	# o mirante fica no alto da serra: o pólen, as folhas e os fachos de sol da clareira não pertencem a ele
	var world := get_parent()
	_atmosphere = world.get_node_or_null("Atmosphere") as CanvasItem if world else null
	if _atmosphere:
		_atmosphere.visible = false


func _exit_tree() -> void:
	if _posts and is_instance_valid(_posts):
		_posts.queue_free()
	if _atmosphere and is_instance_valid(_atmosphere):
		_atmosphere.visible = true
	for p in [_music, _wind_loop]:
		if p:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null
	if _tac:
		_tac.stop()
		_tac.stream = null


func actor() -> Node2D:
	return _actor


func crystals() -> Node2D:
	return _crystals


func posts() -> Node2D:
	return _posts


## Empurra um corpo de raio `r` (mundo) para fora do pé das estacas.
## Bloqueadores dos ataques do Articuno (plano ataques-dos-lendarios, L1): as estacas de gelo dentro da arena, em mundo.
## O Sopro Polar pára nelas e as racha; duas rajadas quebram uma.
func hazard_blockers() -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in STAKES:
		if s.length() < 11.0 * 32.0 - 24.0:
			out.append(Vector3(global_position.x + s.x, global_position.y + s.y, POST_R + 10.0))
	return out


func push_out(at: Vector2, r: float) -> Vector2:
	var e := at
	for s in STAKES:
		var base := global_position + s
		var d := e - base
		var lim := r + POST_R
		var d2 := d.length_squared()
		if d2 < lim * lim:
			e = base + (d / sqrt(d2) if d2 > 1e-6 else Vector2.DOWN) * lim
	return e


func begin_cine() -> void:
	_cine = true
	t = 0.0


func end_cine() -> void:
	_cine = false
	set_time(maxf(t, Cue.END), Cue.END)


func stake_knot(i: int) -> Vector2:
	return STAKES[i] + KNOT


func flag_stretch(i: int) -> float:
	return _stretch[i]


func flag_alpha(i: int) -> float:
	return _flag_alpha[i]


func peaks_hidden() -> Vector2:
	return Vector2(_hide_a, _hide_b)


func storm_density() -> float:
	return _density


func snow_cover() -> float:
	return _snow


func ice_amount() -> float:
	return _ice


func sweep_radius() -> float:
	return _sweep


func shelter_amount() -> float:
	return _shelter


func east_only() -> float:
	return _east


func wind_clock() -> float:
	return _wind_t


func music_playing() -> bool:
	return _music != null and _music.playing


## Lascas: (instante do primeiro toque, tipo 0 ricochete / 1 fincada) para os sons do diretor.
func shard_hits() -> Array:
	var out: Array = []
	for i in N_SHARDS:
		out.append(Vector2(_sh_t0[i] + _sh_t1[i], float(_sh_kind[i])))
	return out


# ---------------------------------------------------------------- tempo

func _process(delta: float) -> void:
	Kit.tick_music(_music, get_tree(), delta)
	var cam := get_viewport().get_camera_2d()
	if cam and not _cine:
		sync_camera(cam.get_screen_center_position() - global_position, cam.zoom.x)
	if _cine or get_tree().paused:
		return
	# a luta: o vento continua, a neve densa fica além do precipício, a fita do sul bate frouxa
	var prev := t
	t += delta
	set_time(t, prev)
	_tick_fight_audio()


## O que acompanha a câmera (fundo com paralaxe, cortina da nevasca, emissores de neve). Na cena o
## diretor chama logo depois de mover a câmera (senão a cortina fica um quadro atrasada e mostra a
## lateral reta nos movimentos rápidos).
func sync_camera(c: Vector2, zoom: float) -> void:
	_sky_mat.set_shader_parameter("cam", c)
	var view := get_viewport().get_visible_rect().size / maxf(zoom, 0.001)
	# o nó fica na origem da arena (o shader trabalha em coordenadas da arena); só o retângulo segue a vista
	_storm.set_meta("center", c)
	_storm.set_meta("view", view)
	_storm.queue_redraw()
	# a neve fina entra pela direita da vista; os flocos grandes cruzam a vista inteira
	_fine.position = c + Vector2(view.x * 0.5 + 60.0, 0)
	(_fine.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(40, view.y * 0.62, 0)
	_big.position = c + Vector2(view.x * 0.5 + 80.0, 0)
	(_big.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(40, view.y * 0.55, 0)


## Põe tudo no instante `now` do roteiro. `prev` dispara o que nasce num marco (só quando o passo é
## pequeno: pular a cena não solta partícula).
func set_time(now: float, prev: float) -> void:
	t = now
	var stepped := now - prev < 0.25 and now > prev
	_wind_t = _wind_at(now)
	_update_flags(now)
	_update_weather(now)
	_crystals.set("bird_at", bird_at)
	_crystals.call("set_time", now)
	_update_fx(now, prev, stepped)
	_floor_mat.set_shader_parameter("wind_t", _wind_t)
	_floor_mat.set_shader_parameter("drift", _drift)
	_floor_mat.set_shader_parameter("snow", _snow)
	_floor_mat.set_shader_parameter("sweep", _sweep)
	_floor_mat.set_shader_parameter("sweep_at", HOVER_FEET + Vector2(0, 20))
	_floor_mat.set_shader_parameter("ice", _ice)
	_floor_mat.set_shader_parameter("shelter", _shelter + 0.6 * Kit.smooth((now - Cue.STORM0) / 2.0) * (1.0 - Kit.smooth((now - Cue.WINGS) / 0.5)))
	_floor_mat.set_shader_parameter("matte", Kit.smooth((now - Cue.BATTLE) / 1.5))
	var wake := Kit.smooth((now - Cue.WAKE) / 0.3) * (1.0 - 0.8 * Kit.smooth((now - Cue.WAKE_FILL) / 0.9))
	_floor_mat.set_shader_parameter("wake", wake if now < Cue.WINGS else 0.0)
	var tab := now >= Cue.PEAK_B + 0.6
	_sky_mat.set_shader_parameter("ref", PEAKS_TAB_REF if tab else PEAKS_REF)
	_sky_mat.set_shader_parameter("peaks_at", PEAKS_TAB_AT if tab else PEAKS_AT)
	_sky_mat.set_shader_parameter("hide_a", _hide_a)
	_sky_mat.set_shader_parameter("hide_b", _hide_b)
	_sky_mat.set_shader_parameter("storm", clampf(_density * 1.05 + 0.6 * _east, 0.0, 0.95))
	_sky_mat.set_shader_parameter("wind_t", _wind_t)
	_storm_mat.set_shader_parameter("density", _density)
	_storm_mat.set_shader_parameter("wind_t", _wind_t)
	_storm_mat.set_shader_parameter("shelter_k", _shelter)
	_storm_mat.set_shader_parameter("east_only", _east)
	_storm_mat.set_shader_parameter("keep_at", partner_at)
	_storm_mat.set_shader_parameter("gap_at", gap_at)
	_storm_mat.set_shader_parameter("gap_k", Kit.smooth((now - Cue.SIL0 + 0.35) / 0.5) * (1.0 - Kit.smooth((now - Cue.WINGS) / 0.3)))
	_drifts.modulate.a = clampf(Kit.smooth((now - Cue.STORM0) / 4.0), 0.0, 1.0)
	_actor.set("wind_t", _wind_t)
	_ground.queue_redraw()
	_shards.queue_redraw()


## Velocidade do vento (unidades dos shaders por segundo) no roteiro: brisa, a rajada que estica as
## fitas, a nevasca, o golpe das asas que limpa o ar, a luta.
func _wind_speed(now: float) -> float:
	var w := 0.22
	w = lerpf(w, 1.1, Kit.smooth((now - Cue.SNAP) / 0.4))
	w = lerpf(w, 4.2, Kit.smooth((now - Cue.STORM0) / (Cue.STORM1 - Cue.STORM0)))
	w = lerpf(w, 1.3, Kit.smooth((now - Cue.WINGS) / 0.5))
	w = lerpf(w, 1.6, Kit.smooth((now - Cue.BATTLE) / 1.5))
	return w


func _build_wind() -> void:
	# vento acumulado tabelado (1/60 s), para as posições das estrias saírem de t
	var n := int(30.0 * 60.0) + 1
	_wind_tab.resize(n)
	_wind_tab[0] = 0.0
	for i in range(1, n):
		_wind_tab[i] = _wind_tab[i - 1] + _wind_speed((float(i) - 0.5) / 60.0) / 60.0
	t = -1.0


func _wind_at(now: float) -> float:
	var f := clampf(now, 0.0, 30.0) * 60.0
	var i := mini(int(f), _wind_tab.size() - 2)
	var w := lerpf(_wind_tab[i], _wind_tab[i + 1], f - float(i))
	if now > 30.0:
		w += (now - 30.0) * _wind_speed(30.0)
	return w


func _update_flags(now: float) -> void:
	var storm := Kit.smooth((now - Cue.STORM0) / 1.5) * (1.0 - 0.6 * Kit.smooth((now - Cue.WINGS) / 0.5))
	for i in STAKES.size():
		var s := 0.0
		if i == ENTRY_STAKE:
			# frouxa, batendo na madeira (tac… tac…), até esticar de uma vez
			for k in Cue.TAC:
				if now >= k - 0.15 and now < k + 0.3:
					s = maxf(s, 0.32 * sin(PI * clampf((now - k + 0.15) / 0.45, 0.0, 1.0)))
			s = maxf(s, Kit.back_out((now - Cue.SNAP) / 0.14) if now >= Cue.SNAP else 0.0)
		else:
			# da borda leste até o centro (e além, a trilha toda)
			var order := clampf((360.0 - STAKES[i].x) / 520.0, 0.0, 1.0) * 1.3
			var at := Cue.SNAP + 0.12 + Cue.SNAP_WAVE * order
			s = Kit.back_out((now - at) / 0.16) if now >= at else 0.0
		s = clampf(s, 0.0, 1.08)
		var a := 1.0
		if i == NEXT_STAKE:
			# some por um instante, reaparece mais fraca e desaparece de vez (volta com o ar limpo)
			a = 1.0 - Kit.smooth((now - Cue.NEXT_OUT) / 0.12)
			a = lerpf(a, 0.45, Kit.smooth((now - Cue.NEXT_BACK) / 0.12))
			a = lerpf(a, 0.0, Kit.smooth((now - Cue.NEXT_GONE) / 0.25))
			a = lerpf(a, 1.0, Kit.smooth((now - Cue.CLEAR) / 0.6))
		if now >= Cue.END:
			# na luta, só a fita da entrada volta a bater frouxa; as outras seguem o vento
			if i == ENTRY_STAKE:
				var since := fmod(now - Cue.END, 3.4)
				s = 0.12 + 0.3 * sin(PI * clampf((since - 2.95) / 0.45, 0.0, 1.0))
			else:
				s = 0.72
		_stretch[i] = s
		_flag_alpha[i] = a
		var fm := _flag_mats[i]
		fm.set_shader_parameter("stretch", minf(s, 1.0))
		fm.set_shader_parameter("shiver", storm)
		fm.set_shader_parameter("vis", a)


func _update_weather(now: float) -> void:
	_hide_a = Kit.smooth((now - Cue.PEAK_A) / 0.45)
	_hide_b = Kit.smooth((now - Cue.PEAK_B) / 0.45)
	var clear := Kit.smooth((now - Cue.CLEAR) / 0.2)
	# na luta a neve volta a tomar o que fica além do precipício
	var back := Kit.smooth((now - Cue.LAND) / 2.5)
	_hide_a = lerpf(_hide_a * (1.0 - clear), 0.55, back)
	_hide_b = lerpf(_hide_b * (1.0 - clear), 0.75, back)
	var d := 0.12 * Kit.smooth((now - Cue.GRAINS) / 0.4)
	d = lerpf(d, 0.68, Kit.smooth((now - Cue.STORM0) / (Cue.STORM1 - Cue.STORM0)))
	d = lerpf(d, 0.8, Kit.smooth((now - Cue.RISE0) / 1.0))
	d *= 1.0 - 0.9 * Kit.smooth((now - Cue.WINGS) / 0.35)
	_east = Kit.smooth((now - Cue.LAND) / 2.0)
	_density = lerpf(d, 0.85, _east)
	_shelter = Kit.smooth((now - Cue.SHELTER + 0.35) / 0.5) * (1.0 - Kit.smooth((now - Cue.WINGS) / 0.4))
	_drift = 0.35 * Kit.smooth((now - Cue.GRAINS) / 0.3)
	_drift = lerpf(_drift, 1.0, Kit.smooth((now - Cue.STORM0) / 1.2))
	_drift = lerpf(_drift, 0.12, Kit.smooth((now - Cue.WINGS) / 0.5))
	_snow = 0.75 * Kit.smooth((now - Cue.STORM0) / (Cue.STORM1 - Cue.STORM0 + 1.0))
	_snow = lerpf(_snow, 0.85, Kit.smooth((now - Cue.STORM1) / 4.0))
	_sweep = (now - Cue.WINGS) * 950.0 if now >= Cue.WINGS else -1.0
	_ice = Kit.smooth((now - Cue.ICE0) / (Cue.ICE1 - Cue.ICE0))


# ---------------------------------------------------------------- música e sons da luta

func start_music() -> void:
	if _music == null or _music.playing:
		return
	var stream := Kit.load_theme(THEME_PATH, THEME_META)
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = -3.0
	_music.play()
	# o vento da luta (baixo) e a fita do sul
	if _wind_loop and not _wind_loop.playing:
		_wind_loop.stream = _bank.looped("wind_storm")
		_wind_loop.volume_db = -22.0
		_wind_loop.play()
	_tac_next = t + 1.2


func _tick_fight_audio() -> void:
	if _wind_loop and _wind_loop.playing:
		Kit.tick_music(_wind_loop, get_tree(), get_process_delta_time())
	if _tac == null or t < _tac_next:
		return
	var rift := get_tree().get_first_node_in_group("rift")
	if rift and rift.has_method("phase") and str(rift.call("phase")) != "fight":
		return
	_tac_next = t + 3.4
	_tac.stream = _bank.get_stream("ribbon_tac")
	_tac.volume_db = -9.0
	_tac.play()


# ---------------------------------------------------------------- desenho

func _layer(layer_name: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = layer_name
	node.draw.connect(painter)
	add_child(node)
	return node


func _abs_z(node: CanvasItem, z: int) -> void:
	node.z_as_relative = false
	node.z_index = z


func _art(art_name: String) -> Texture2D:
	return load(ART_DIR % art_name) as Texture2D


func _draw_ground() -> void:
	_draw_rest_shards()
	# sombra do Articuno (mais fraca e larga quanto mais alto)
	if actor_shadow_a > 0.01:
		var w := 60.0 + actor_shadow.z * 0.3
		var a := actor_shadow_a * clampf(1.0 - actor_shadow.z / 320.0, 0.2, 1.0)
		var at := Vector2(actor_shadow.x, actor_shadow.y)
		_ground.draw_texture_rect(_shadow_tex, Rect2(at - Vector2(w, w * 0.32), Vector2(w * 2.0, w * 0.64)), false, Color(0.1, 0.14, 0.28, 0.45 * a))
	# o frio do gelo recém-formado: brilho azul suave no centro
	if _ice > 0.01 and t < Cue.END + 1.0:
		var k := _ice * (1.0 - Kit.smooth((t - Cue.ICE1) / 1.5))
		_ground.draw_texture_rect(GLOW_TEX, Rect2(Vector2(-300, -260), Vector2(640, 460)), false, Color(0.6, 0.85, 1.0, 0.18 * k))


func _draw_storm() -> void:
	var view: Vector2 = _storm.get_meta("view", Vector2(1400, 800))
	var center: Vector2 = _storm.get_meta("center", Vector2.ZERO)
	_storm.draw_texture_rect(FireVfx.white(), Rect2(center - view * 0.5 - Vector2(40, 40), view + Vector2(80, 80)), false)


## As estacas em pé: um nó por estaca (12 peças únicas do mapa) num contêiner com ordenação por Y; a
## origem de cada uma é o pé, então o parceiro passa na frente quando está abaixo do pé e atrás quando
## está acima. A fita vermelha é filha da estaca (mesma ordem) com o seu material.
func _build_posts() -> void:
	_posts = Node2D.new()
	_posts.name = "ArticunoPosts"
	_posts.y_sort_enabled = true
	var tex := _art("stake")
	var flag_tex := _art("flag")
	var mesh := _flag_mesh()
	for i in STAKES.size():
		var post := Node2D.new()
		post.name = "Post%d" % i
		post.position = STAKES[i]
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.scale = Vector2(2.0, 2.0)
		spr.position = Vector2(-20, -72) # o pé da arte (texel 10, 36) fica na origem
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		post.add_child(spr)
		var flag := MeshInstance2D.new()
		flag.mesh = mesh
		flag.texture = flag_tex
		flag.position = KNOT
		flag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var mat := ShaderMaterial.new()
		mat.shader = FLAG_SHADER
		mat.set_shader_parameter("phase", float(i) * 1.37)
		flag.material = mat
		post.add_child(flag)
		_flag_mats.append(mat)
		_posts.add_child(post)


## Faixa subdividida (fitas vermelhas): o shader a dobra; u ao longo, y de −5 a 5 px.
func _flag_mesh() -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var n := 10
	var half := 5.0
	for i in n:
		var u0 := float(i) / float(n)
		var u1 := float(i + 1) / float(n)
		var x0 := -u0 * 46.0
		var x1 := -u1 * 46.0
		verts.append_array(PackedVector2Array([Vector2(x0, -half), Vector2(x1, -half), Vector2(x1, half), Vector2(x0, -half), Vector2(x1, half), Vector2(x0, half)]))
		uvs.append_array(PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 0), Vector2(u1, 1), Vector2(u0, 1)]))
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ---------------------------------------------------------------- lascas de gelo

func _build_shards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 3
	var body := HOVER_FEET - Vector2(0, HOVER_LIFT + 40.0)
	for i in N_SHARDS:
		var side := -1.0 if i % 2 == 0 else 1.0
		_sh_t0.append(Cue.WINGS + rng.randf_range(0.0, 0.14))
		_sh_from.append(body + Vector2(side * rng.randf_range(30.0, 95.0), rng.randf_range(-40.0, 10.0)))
		# para os lados (as frentes) e um pouco para todos os lados
		var a := (0.0 if side > 0.0 else PI) + rng.randf_range(-1.1, 1.1)
		var dir := Vector2(cos(a), sin(a) * 0.8 + 0.25).normalized()
		var kind := 1 if rng.randf() < 0.55 else 0
		_sh_kind.append(kind)
		if kind == 1:
			# se finca num monte de neve da borda
			var land := HOVER_FEET
			for _k in 60:
				land += dir * 8.0
				if land.length() > PLATEAU_R - 34.0:
					break
			_sh_p1.append(land)
			_sh_t1.append(rng.randf_range(0.45, 0.8))
			_sh_p2.append(land)
		else:
			# ricocheteia numa laje e quica mais um pouco
			# (sempre dentro do mirante: elas ricocheteiam nas lajes, não no vazio)
			var p1 := (HOVER_FEET + dir * rng.randf_range(110.0, 240.0)).limit_length(300.0)
			_sh_p1.append(p1)
			_sh_t1.append(rng.randf_range(0.3, 0.5))
			_sh_p2.append((p1 + dir.rotated(rng.randf_range(-0.6, 0.6)) * rng.randf_range(50.0, 120.0)).limit_length(340.0))
		# nunca no pé nem por cima de uma estaca: quem cai perto é afastado dela
		_sh_p1[i] = _clear_of_posts(_sh_p1[i])
		_sh_p2[i] = _clear_of_posts(_sh_p2[i])
		_sh_arc.append(rng.randf_range(40.0, 120.0))
		_sh_spin.append(rng.randf_range(10.0, 22.0) * (-1.0 if rng.randf() < 0.5 else 1.0))
		_sh_size.append(rng.randf_range(1.2, 2.1))


func _clear_of_posts(at: Vector2) -> Vector2:
	var e := at
	for p in STAKES:
		var d := e - p
		if d.length() < 46.0:
			e = p + (d.normalized() if d.length() > 0.01 else Vector2.RIGHT) * 46.0
			d = e - p
		# logo atrás (ao norte) de uma estaca a lasca ficaria encostada no poste na tela: vai para o lado
		if absf(d.x) < 36.0 and d.y > -100.0 and d.y < 40.0:
			e.x = p.x + (36.0 if d.x >= 0.0 else -36.0)
	return e


## (posição na tela, ângulo, fincada?) da lasca i em `now`; x = INF se ainda não saiu.
func _shard_at(i: int, now: float) -> Array:
	var age := now - _sh_t0[i]
	if age < 0.0:
		return [Vector2.INF, 0.0, false]
	var t1 := _sh_t1[i]
	var from := _sh_from[i]
	if age < t1:
		var u := age / t1
		var ground := (from + Vector2(0, HOVER_LIFT)).lerp(_sh_p1[i], u)
		var h := lerpf(HOVER_LIFT, 0.0, u) + _sh_arc[i] * 4.0 * u * (1.0 - u)
		return [ground - Vector2(0, h), age * _sh_spin[i], false]
	if _sh_kind[i] == 1:
		var d := (_sh_p1[i] - HOVER_FEET).normalized()
		return [_sh_p1[i] - Vector2(0, 6), atan2(d.y, d.x) + 0.6, true]
	var t2 := 0.32
	var u2 := clampf((age - t1) / t2, 0.0, 1.0)
	var g2 := _sh_p1[i].lerp(_sh_p2[i], Kit.ease_out(u2))
	var h2 := _sh_arc[i] * 0.3 * 4.0 * u2 * (1.0 - u2)
	return [g2 - Vector2(0, h2 + 2.0), t1 * _sh_spin[i] + (age - t1) * _sh_spin[i] * 0.4 * (1.0 - u2), u2 >= 1.0]


func _draw_shards() -> void:
	if t < Cue.WINGS:
		return
	# o anel de pressão das asas: no ar em volta do corpo e no chão, achatado
	var age := t - Cue.WINGS
	if age < 0.8:
		var body := HOVER_FEET - Vector2(0, HOVER_LIFT)
		for j in 3:
			var kk := clampf(Kit.ease_out(age / 0.8) - 0.12 * float(j), 0.0, 1.0)
			if kk <= 0.0:
				continue
			var c := Color(0.9, 0.96, 1.0, 0.6 * (1.0 - kk))
			_shards.draw_set_transform(body, 0.0, Vector2(1.0, 0.62))
			_shards.draw_arc(Vector2.ZERO, lerpf(50.0, 560.0, kk), 0.0, TAU, 80, c, 16.0 * (1.0 - kk) + 2.0, true)
			_shards.draw_set_transform(HOVER_FEET, 0.0, Vector2(1.0, 0.36))
			_shards.draw_arc(Vector2.ZERO, lerpf(30.0, 640.0, kk), 0.0, TAU, 80, Color(1, 1, 1, 0.45 * (1.0 - kk)), 22.0 * (1.0 - kk) + 2.0, true)
		_shards.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in N_SHARDS:
		var st := _shard_at(i, t)
		var p: Vector2 = st[0]
		if p == Vector2.INF:
			continue
		var ang := float(st[1])
		var rest := bool(st[2])
		var s := _sh_size[i]
		# as que pararam ficam na camada do chão (_draw_rest_shards), abaixo das estacas e do parceiro
		var since := t - _sh_t0[i] - _sh_t1[i]
		if since >= 0.0 and since < 0.3:
			var f := 1.0 - since / 0.3
			if _sh_kind[i] == 0:
				# faísca fria no ricochete
				_shards.draw_texture_rect(GLOW_TEX, Rect2(_sh_p1[i] - Vector2(26, 26), Vector2(52, 52)), false, Color(0.85, 0.97, 1.0, 0.9 * f))
				for k in 6:
					var a := float(k) * TAU / 6.0 + float(i)
					var r0 := 6.0 + 22.0 * (1.0 - f)
					_shards.draw_line(_sh_p1[i] + Vector2(cos(a), sin(a) * 0.6) * r0, _sh_p1[i] + Vector2(cos(a), sin(a) * 0.6) * (r0 + 8.0), Color(0.9, 0.98, 1.0, f), 1.5, true)
			else:
				# respingo de neve (ou de lasquinhas, no gelo) onde se finca
				for k in 7:
					var a := -PI * (0.15 + 0.7 * float(k) / 6.0)
					var r0 := (4.0 + 18.0 * (1.0 - f)) * (0.7 + 0.3 * float((i + k) % 3))
					var q := _sh_p1[i] + Vector2(cos(a) * r0, sin(a) * r0 * 0.7 + 10.0 * (1.0 - f) * (1.0 - f))
					_shards.draw_circle(q, 1.6 * f + 0.6, Color(0.95, 0.98, 1.0, f))
		if rest:
			continue
		var len := 15.0 * s
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x) * 3.2 * s
		var tip := p + dir * len
		var tail := p - dir * len * 0.55
		var quad := PackedVector2Array([tail, p + side, tip, p - side])
		_shards.draw_colored_polygon(quad, Color(0.62, 0.84, 1.0, 0.92))
		_shards.draw_colored_polygon(PackedVector2Array([tail, p + side, tip]), Color(0.9, 0.97, 1.0, 0.95))
		_shards.draw_polyline(PackedVector2Array([tail, p + side, tip, p - side, tail]), Color(0.3, 0.5, 0.85, 0.9), 1.0, true)
		_shards.draw_texture_rect(GLOW_TEX, Rect2(tip - Vector2(10, 10), Vector2(20, 20)), false, Color(0.8, 0.95, 1.0, 0.55))


## As lascas paradas, na camada do chão: a fincada mostra só o que sai do solo (cortada na linha do
## chão), com sombra de contato curta e direcional (a luz vem de sudeste) e, conforme o chão, um ninho
## de neve baixo e irregular (borda do mirante) ou trincas e lasquinhas (gelo e terra); as que
## ricochetearam ficam deitadas no gelo e se desfazem. Nenhuma fica perto do pé de uma estaca
## (_build_shards), então a camada do chão basta para a ordem com estacas e parceiro.
func _draw_rest_shards() -> void:
	if t < Cue.WINGS:
		return
	for i in N_SHARDS:
		var st := _shard_at(i, t)
		if st[0] == Vector2.INF or not bool(st[2]):
			continue
		var s := _sh_size[i]
		var since := t - _sh_t0[i] - _sh_t1[i]
		if _sh_kind[i] == 0:
			var fade := 1.0 - Kit.smooth((since - 0.32) / 1.2)
			if fade <= 0.0:
				continue
			var q: Vector2 = st[0]
			var a := float(st[1])
			var d := Vector2(cos(a), sin(a) * 0.45) * 9.0 * s
			var w := Vector2(-d.y, d.x).normalized() * 2.2 * s
			_ground.draw_set_transform(q + Vector2(-3, -1), 0.0, Vector2(1.0, 0.5))
			_ground.draw_texture_rect(_shadow_tex, Rect2(Vector2(-9, -5) * s, Vector2(18, 10) * s), false, Color(0.08, 0.14, 0.3, 0.3 * fade))
			_ground.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_ground.draw_colored_polygon(PackedVector2Array([q - d, q + w, q + d, q - w]), Color(0.7, 0.88, 1.0, 0.85 * fade))
			_ground.draw_colored_polygon(PackedVector2Array([q - d, q + w, q + d]), Color(0.93, 0.98, 1.0, 0.9 * fade))
			continue
		var base := _sh_p1[i]
		var out := (base - HOVER_FEET).normalized()
		var dir := Vector2(out.x * 0.5, -0.85).normalized()
		var side := Vector2(-dir.y, dir.x) * 2.8 * s
		var L := 12.0 * s * (0.85 + 0.3 * float(i % 3) / 2.0)
		var grow := Kit.ease_out(since / 0.2)
		var on_snow := base.length() > 330.0
		var hsh := float(i) * 12.9898
		if not on_snow:
			# trincas no gelo saindo do ponto onde entrou, e lasquinhas soltas
			for k in 5:
				var a := hsh + float(k) * 1.31
				var r1 := (5.0 + 5.0 * fmod(hsh * (k + 1), 1.0)) * s * grow
				var dv := Vector2(cos(a), sin(a) * 0.5)
				var mid := base + dv * r1 * 0.55 + Vector2(-dv.y, dv.x) * 2.0
				_ground.draw_polyline(PackedVector2Array([base, mid, base + dv * r1]), Color(0.9, 0.97, 1.0, 0.75), 1.0, true)
			for k in 3:
				var a := hsh * 2.0 + float(k) * 2.1
				var c := base + Vector2(cos(a), sin(a) * 0.5) * (6.0 + 3.0 * float(k)) * s * 0.6
				_ground.draw_colored_polygon(PackedVector2Array([c + Vector2(-1.8, 0), c + Vector2(0, -1.2), c + Vector2(1.8, 0), c + Vector2(0, 1.0)]), Color(0.85, 0.95, 1.0, 0.9))
		# sombra de contato: curta, macia, para noroeste (oposta à luz)
		_ground.draw_set_transform(base, atan2(-0.35, -1.0), Vector2(1.0, 1.0))
		_ground.draw_texture_rect(_shadow_tex, Rect2(Vector2(-2.0, -2.4 * s * 0.5), Vector2(L * 0.95, 2.4 * s)), false, Color(0.07, 0.13, 0.3, 0.38))
		_ground.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# a lasca: só a parte acima do chão (o pé cortado na linha do solo)
		var tip := base + dir * L * grow
		var mid := base + dir * L * 0.45 * grow
		var dark := Color(0.4, 0.62, 0.92, 0.95)
		var lit := Color(0.9, 0.97, 1.0, 0.97)
		_ground.draw_colored_polygon(PackedVector2Array([base - side * 0.8, base, tip, mid - side]), dark)
		_ground.draw_colored_polygon(PackedVector2Array([base, base + side * 0.8, mid + side, tip]), lit)
		_ground.draw_polyline(PackedVector2Array([base - side * 0.8, mid - side, tip, mid + side, base + side * 0.8]), Color(0.22, 0.4, 0.78, 0.9), 1.0, true)
		if on_snow:
			# ninho de neve baixo e irregular por cima do pé (só a metade da frente: o resto fica atrás)
			for k in 6:
				var ox := (float(k) - 2.5) * 2.2 * s + sin(hsh + float(k) * 2.3) * 2.0
				var oy := 1.5 + absf(sin(hsh * 0.7 + float(k))) * 2.5
				var r := (2.2 + 1.8 * absf(cos(hsh + float(k) * 1.7))) * s * (1.0 - absf(float(k) - 2.5) / 5.0) * grow
				_ground.draw_set_transform(base + Vector2(ox, oy), 0.0, Vector2(1.0, 0.5))
				_ground.draw_texture_rect(_shadow_tex, Rect2(Vector2(-r, -r), Vector2(r, r) * 2.0), false, Color(0.96, 0.98, 1.0, 0.95))
				_ground.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# brilho de vez em quando
		var glint := maxf(0.0, sin(t * 2.3 + float(i) * 1.7) - 0.86) * 7.0
		if glint > 0.01:
			_ground.draw_texture_rect(GLOW_TEX, Rect2(tip - Vector2(9, 9), Vector2(18, 18)), false, Color(0.8, 0.95, 1.0, 0.5 * glint))


# ---------------------------------------------------------------- partículas

func _update_fx(now: float, prev: float, stepped: bool) -> void:
	var storm := _density / 0.9
	_fine.emitting = stepped and now >= Cue.GRAINS
	_fine.amount_ratio = clampf(0.08 + 0.92 * storm * (1.0 - 0.75 * _east), 0.05, 1.0)
	(_fine.process_material as ParticleProcessMaterial).initial_velocity_min = 300.0 + 120.0 * _wind_speed(now)
	(_fine.process_material as ParticleProcessMaterial).initial_velocity_max = 420.0 + 170.0 * _wind_speed(now)
	_big.emitting = stepped and now >= Cue.STORM0 + 0.3 and now < Cue.WINGS
	_big.amount_ratio = clampf(storm, 0.2, 1.0)
	_fall.emitting = stepped and _shelter > 0.2
	_fall.position = SHELTER_AT + Vector2(10, -150)
	_frost.emitting = stepped and _ice > 0.05 and now < Cue.ICE1 + 0.6
	if stepped and prev < Cue.WINGS and now >= Cue.WINGS:
		for f in [_front_l, _front_r]:
			(f as GPUParticles2D).position = HOVER_FEET + Vector2(0, 10)
			(f as GPUParticles2D).restart()
	if stepped and prev < Cue.LAND and now >= Cue.LAND:
		_puff.position = LAND_FEET
		_puff.restart()


func _make_fx() -> void:
	var dot := _dot_tex(16, 1.6)
	var streak := _streak_tex()
	# neve fina atravessando o mirante (alinhada à velocidade: risca)
	_fine = _emitter(900, 2.2, streak, _ramp(Color(1, 1, 1, 0.9), Color(0.92, 0.95, 1.0, 0.75)))
	var fm := _fine.process_material as ParticleProcessMaterial
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.direction = Vector3(-1, 0.16, 0)
	fm.spread = 5.0
	fm.particle_flag_align_y = true
	fm.scale_min = 0.25
	fm.scale_max = 0.6
	fm.gravity = Vector3(0, 30, 0)
	_abs_z(_fine, 5)
	# flocos grandes passando depressa diante da câmera
	_big = _emitter(46, 1.0, dot, _ramp(Color(1, 1, 1, 0.75), Color(0.95, 0.97, 1.0, 0.5)))
	var bm := _big.process_material as ParticleProcessMaterial
	bm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	bm.direction = Vector3(-1, 0.25, 0)
	bm.spread = 8.0
	bm.initial_velocity_min = 1500.0
	bm.initial_velocity_max = 2100.0
	bm.scale_min = 1.6
	bm.scale_max = 3.4
	_abs_z(_big, 7)
	# no abrigo: neve que cai quase na vertical
	_fall = _emitter(280, 3.0, dot, _ramp(Color(1, 1, 1, 0.95), Color(0.92, 0.95, 1.0, 0.8)))
	var lm := _fall.process_material as ParticleProcessMaterial
	lm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lm.emission_box_extents = Vector3(150, 30, 0)
	lm.direction = Vector3(-0.08, 1, 0)
	lm.spread = 6.0
	lm.initial_velocity_min = 45.0
	lm.initial_velocity_max = 75.0
	lm.scale_min = 0.45
	lm.scale_max = 0.95
	_abs_z(_fall, 5)
	# as duas frentes largas de neve que as asas empurram
	for side in [-1.0, 1.0]:
		var f := _emitter(320, 1.2, _dot_tex(32, 1.2), _ramp(Color(0.97, 0.99, 1.0, 0.55), Color(0.88, 0.93, 1.0, 0.25)))
		f.one_shot = true
		f.explosiveness = 0.9
		var m := f.process_material as ParticleProcessMaterial
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(30, 70, 0)
		m.direction = Vector3(side, 0.05, 0)
		m.spread = 22.0
		m.initial_velocity_min = 500.0
		m.initial_velocity_max = 1300.0
		m.damping_min = 700.0
		m.damping_max = 1100.0
		m.scale_min = 0.8
		m.scale_max = 2.2
		_abs_z(f, 4)
		if side < 0.0:
			_front_l = f
		else:
			_front_r = f
	# o pouso: um anel baixo de neve
	_puff = _emitter(70, 0.8, _dot_tex(32, 1.2), _ramp(Color(0.96, 0.98, 1.0, 0.7), Color(0.88, 0.92, 1.0, 0.35)))
	_puff.one_shot = true
	_puff.explosiveness = 0.95
	var pm := _puff.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(40, 6, 0)
	pm.direction = Vector3(0, -0.2, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 80.0
	pm.initial_velocity_max = 220.0
	pm.damping_min = 200.0
	pm.damping_max = 320.0
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	_abs_z(_puff, 4)
	# o gelo se formando: cintilas frias no centro
	_frost = _emitter(60, 0.9, _dot_tex(8, 2.5), _ramp(Color(0.8, 0.95, 1.0, 1.0), Color(0.6, 0.85, 1.0, 0.6)))
	_frost.material = FireVfx.add_blend()
	var xm := _frost.process_material as ParticleProcessMaterial
	xm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	xm.emission_box_extents = Vector3(230, 150, 0)
	xm.direction = Vector3(0, -1, 0)
	xm.spread = 30.0
	xm.initial_velocity_min = 4.0
	xm.initial_velocity_max = 18.0
	xm.scale_min = 0.4
	xm.scale_max = 1.0
	_frost.position = Vector2(20, -30)
	_abs_z(_frost, 3)


func _emitter(amount: int, life: float, tex: Texture2D, ramp: GradientTexture1D) -> GPUParticles2D:
	var e := GPUParticles2D.new()
	e.amount = amount
	e.lifetime = life
	e.texture = tex
	e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	e.local_coords = false
	e.emitting = false
	e.visibility_rect = Rect2(-2400, -2400, 4800, 4800)
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.gravity = Vector3.ZERO
	m.color_ramp = ramp
	e.process_material = m
	add_child(e)
	return e


func _ramp(a: Color, b: Color) -> GradientTexture1D:
	var c0 := a
	c0.a = 0.0
	var c3 := b
	c3.a = 0.0
	return FireVfx.ramp(PackedColorArray([c0, a, b, c3]), PackedFloat32Array([0.0, 0.1, 0.75, 1.0]))


## Ponto macio de neve (gerado uma vez).
func _dot_tex(size: int, sharp: float) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), sharp)))
	return ImageTexture.create_from_image(img)


## Risco de neve (4 × 24), alinhado à velocidade.
func _streak_tex() -> Texture2D:
	var img := Image.create(4, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 4:
			var ax := 1.0 - absf(float(x) + 0.5 - 2.0) / 2.0
			var ay := sin(PI * (float(y) + 0.5) / 24.0)
			img.set_pixel(x, y, Color(1, 1, 1, ax * ay))
	return ImageTexture.create_from_image(img)
