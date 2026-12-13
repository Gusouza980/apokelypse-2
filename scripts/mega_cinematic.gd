extends CanvasLayer

## Cinemática da megaevolução (plano 2026-12-08-megaevolucao, M3; ritmo de js/systems/mega-cine.js, desenho próprio).
##
## Escuta `MegaRun.cine_requested`: pausa a árvore (RunDirector, estado "mega"), toca ~10,7 s e, no clarão (ou ao
## pular), chama `MegaRun.become_mega()` uma única vez; no fim devolve câmera, sprite, HUD e a partida.
##
## Pixel art de verdade: tudo é desenhado numa SubViewport em que 1 px = 1 px de arte do mundo (PmdSprite.ART × zoom
## da câmera; ~565 × 309 em 1280 × 720, em vez dos 480 × 270 sugeridos, para o Pokémon da cena ter exatamente o
## pixel do mundo) e ampliado sem filtro. Brilhos, raios, escuro e casulo passam por shaders de pontilhado ordenado
## (shaders/mega_dither*.gdshader): degradê vira faixa de paleta. Partículas são quadrados de 1 a 3 px num pool fixo
## (arrays paralelos, troca com o último). O zoom é o da câmera do jogo, aplicado igual ao mundo e à SubViewport.
##
## Roteiro (s): 0 o chamado (escuro, letterbox, pulso) · 0,6 o elo (megapedra e pedra-chave, feixe, faíscas
## convergindo, zoom ×1,32) · 2,0 a ressonância (a pedra entra no peito, dupla hélice arco-íris, símbolo Mega girando,
## leque de raios) · 3,8 o casulo · 5,2 a tensão (rachaduras, pulso cada vez mais rápido, até 2,5 Hz) · 7,0 o respiro
## (silêncio, o casulo encolhe) · 7,4 a explosão (clarão de 80%, congela 80 ms, estilhaços, coluna de luz, troca de
## forma) · 8,1 a revelação (pose, rugido em anéis, nome letra a letra, brasas) · 9,9 saída · 10,7 fim.
## Fotossensibilidade: clarão de tela cheia nunca passa de FLASH_MAX e nunca mais de FLASH_PER_SEC por segundo.

signal finished

const GROUP := "mega_cine"
const CineKit := preload("res://scripts/cine_kit.gd")
const MegaAura := preload("res://scripts/mega_aura.gd")

# ---------------------------------------------------------------- roteiro (s)
const LINK := 0.6
const RESONANCE := 2.0
const MERGE := 2.45 ## a megapedra entra no peito
const COCOON := 3.8
const CRACK := 5.2
const HUSH := 7.0
const BURST := 7.4
const TITLE := 8.1
const OUT := 9.9
const END := 10.7
const ZOOM := 1.32 ## mega-cine.js ZOOM (no fim do elo)
## Desvio do web (crescendo): a câmera continua avançando até o clarão e recua um pouco na revelação.
const CREEP := 0.2
const PUSH := 0.3
const REVEAL_ZOOM := 1.45
const SKIP_AFTER := 0.4 ## mega-cine.js: pula depois de 0,4 s
const SKIP_WINDOW := 1.6 ## o segundo toque precisa vir neste prazo
const HIT_STOP := 0.08
const FLASH_MAX := 0.8
const FLASH_PER_SEC := 3
const FLASH_HOLD := 0.05 ## ~3 quadros cheios
const MARGIN := 8 ## px de arte de sobra em volta da tela (tremor)
const POOL := 520
const RINGS := 24
const SHARDS := 20
const CRACKS := 8
const LETTER_EVERY := 0.055

const RAINBOW: Array[Color] = [Color("ff4570"), Color("ff9438"), Color("ffe34d"), Color("6deb73"), Color("4dd6ff"), Color("737aff"), Color("db6bff")]
const SPARKS: Array[Color] = [Color("ffffff"), Color("ffd6f5"), Color("ff8ae8"), Color("a8e8ff"), Color("fff3a0")]
const MAGENTA := Color("ff4fd8")
const PINK := Color("ffb3ec")
const GOLD := Color("ffd75e")
const BAR := Color("05030c")

## Sons que o port já tem (nenhum arquivo novo): tempo, arquivo, volume (dB), tom.
const SOUNDS: Array[Array] = [
	[0.05, "moltres/erupt_pulse", -6.0, 0.8],
	[LINK, "moltres/suck", -4.0, 1.0],
	[LINK + 0.7, "moltres/suck", -6.0, 1.25],
	[RESONANCE, "articuno/crystal_rise", -3.0, 1.0],
	[MERGE, "articuno/ribbon_snap", -4.0, 1.3],
	[COCOON, "moltres/relight", -2.0, 0.85],
	[COCOON + 0.5, "articuno/freeze", -10.0, 1.2],
	[CRACK + 0.05, "moltres/erupt_pulse", -4.0, 1.0],
	[BURST, "moltres/eruption", 0.0, 1.0],
	[BURST + 0.02, "moltres/wing_burst", -3.0, 1.1],
	[TITLE - 0.05, "mew/reveal", -2.0, 1.0],
]
const AUDIO := "res://assets/audio/%s.wav"

# ---------------------------------------------------------------- estado (lido pelos checks)
var t := 0.0
var swaps := 0 ## quantas vezes chamou become_mega (sempre 1 por cinemática)
var flash_times := PackedFloat32Array() ## instantes em que um clarão começou
var flash_peak := 0.0 ## maior opacidade de clarão aplicada

var _on := false
var _mega_run: Node
var _bind_t := 0.0
var _player: Node2D
var _body: PmdSprite
var _cam: Camera2D
var _cam_zoom0 := Vector2.ONE
var _cam_offset0 := Vector2.ZERO
var _base := 2.0 ## px de tela lógica por px de arte (zoom 1)
var _view := Vector2(1280, 720)
var _vp_size := Vector2i(640, 360)
var _zc := 1.0
var _hit := 0.0
var _skip_arm := 0.0
var _flash_a := 0.0
var _flash_hold := 0.0
var _shake_amp := 0.0
var _shake_off := Vector2.ZERO
var _shake_tick := 0
var _pulse_phase := 0.0
var _pulse_peaks := 0
var _glow := 0.0
var _spawn_acc := 0.0
var _rng := RandomNumberGenerator.new()

# Pokémon: forma normal e mega
var _stone_dex := 0
var _shiny := false
var _skin := "" ## skin do jogador (Skins.sheet_path: a forma normal e, se a skin tem, a mega)
var _base_dex := 0
var _base_book: Dictionary = {}
var _mega_book: Dictionary = {}
var _tex: Dictionary = {}
var _foot := Vector2.ZERO ## pés do Pokémon em px da SubViewport
var _heart := Vector2.ZERO ## centro do corpo
var _radius := 32.0 ## raio do casulo
var _name := ""
var _types: Array[String] = []
var _accent := Color("ffd23f")
var _sym: ImageTexture
var _stone_icon: ImageTexture

# Partículas (struct-of-arrays, swap-remove): 0 converge, 1 solta (explosão/vazamento), 2 brasa que sobe
var _n := 0
var _p_pos := PackedVector2Array()
var _p_vel := PackedVector2Array()
var _p_age := PackedFloat32Array()
var _p_life := PackedFloat32Array()
var _p_size := PackedInt32Array()
var _p_kind := PackedInt32Array()
var _p_col := PackedColorArray()
# Anéis de pulso
var _ring_t0 := PackedFloat32Array()
var _ring_at := PackedVector2Array()
var _ring_r0 := PackedFloat32Array()
var _ring_grow := PackedFloat32Array()
var _ring_life := PackedFloat32Array()
var _ring_w := PackedFloat32Array()
var _ring_col := PackedColorArray()
var _ring_n := 0
# Estilhaços da casca
var _sh_pos := PackedVector2Array()
var _sh_vel := PackedVector2Array()
var _sh_rot := PackedFloat32Array()
var _sh_spin := PackedFloat32Array()
var _sh_size := PackedFloat32Array()
var _sh_col := PackedColorArray()
# Rachaduras (pontos em unidades do raio, a partir do centro)
var _cracks: Array[PackedVector2Array] = []
var _crack_at := PackedFloat32Array()
var _tri := PackedVector2Array() ## buffer de triângulo reaproveitado
var _line := PackedVector2Array() ## buffer de polilinha reaproveitado

# Nós
var _vp: SubViewport
var _screen: TextureRect
var _dim: ColorRect
var _back_add: Node2D
var _back_mix: Node2D
var _mon: Node2D
var _cocoon: ColorRect
var _front_mix: Node2D
var _front_add: Node2D
var _flash: ColorRect
var _overlay: Control
var _dim_mat: ShaderMaterial
var _white_mat: ShaderMaterial
var _cocoon_mat: ShaderMaterial
var _players: Array[AudioStreamPlayer] = []
var _sound_i := 0
var _streams: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	layer = 46
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_alloc()
	visible = false


# ---------------------------------------------------------------- montagem

func _build() -> void:
	_vp = SubViewport.new()
	_vp.name = "Pixels"
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.snap_2d_transforms_to_pixel = true
	_vp.snap_2d_vertices_to_pixel = true
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_dim_mat = _mat("res://shaders/mega_dim.gdshader")
	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.material = _dim_mat
	_vp.add_child(_dim)
	_back_add = _layer("BackAdd", "res://shaders/mega_dither_add.gdshader", _paint_back_add)
	_back_mix = _layer("BackMix", "res://shaders/mega_dither.gdshader", _paint_back_mix)
	_white_mat = _mat("res://shaders/mega_white.gdshader")
	_mon = Node2D.new()
	_mon.name = "Mon"
	_mon.material = _white_mat
	_mon.draw.connect(_paint_mon)
	_vp.add_child(_mon)
	_cocoon_mat = _mat("res://shaders/mega_cocoon.gdshader")
	_cocoon = ColorRect.new()
	_cocoon.name = "Cocoon"
	_cocoon.material = _cocoon_mat
	_cocoon.visible = false
	_vp.add_child(_cocoon)
	_front_mix = _layer("FrontMix", "res://shaders/mega_dither.gdshader", _paint_front_mix)
	_front_add = _layer("FrontAdd", "res://shaders/mega_dither_add.gdshader", _paint_front_add)
	_screen = TextureRect.new()
	_screen.name = "Screen"
	_screen.texture = _vp.get_texture()
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_paint_overlay)
	add_child(_overlay)


func _layer(node_name: String, shader: String, painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.material = _mat(shader)
	n.draw.connect(painter)
	_vp.add_child(n)
	return n


func _mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path) as Shader
	return m


func _alloc() -> void:
	_p_pos.resize(POOL)
	_p_vel.resize(POOL)
	_p_age.resize(POOL)
	_p_life.resize(POOL)
	_p_size.resize(POOL)
	_p_kind.resize(POOL)
	_p_col.resize(POOL)
	_ring_t0.resize(RINGS)
	_ring_at.resize(RINGS)
	_ring_r0.resize(RINGS)
	_ring_grow.resize(RINGS)
	_ring_life.resize(RINGS)
	_ring_w.resize(RINGS)
	_ring_col.resize(RINGS)
	_sh_pos.resize(SHARDS)
	_sh_vel.resize(SHARDS)
	_sh_rot.resize(SHARDS)
	_sh_spin.resize(SHARDS)
	_sh_size.resize(SHARDS)
	_sh_col.resize(SHARDS)
	_tri.resize(3)
	_line.resize(16)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = &"Sfx"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)


# ---------------------------------------------------------------- ligação com a MegaRun

func _process(delta: float) -> void:
	if not _on:
		_bind_t -= delta
		if _bind_t <= 0.0:
			_bind_t = 0.5
			_bind()
		return
	_tick(minf(delta, 1.0 / 20.0))


func _bind() -> void:
	if _mega_run != null and is_instance_valid(_mega_run):
		return
	_mega_run = get_tree().get_first_node_in_group("mega_run")
	if _mega_run != null and not _mega_run.is_connected("cine_requested", _on_requested):
		_mega_run.connect("cine_requested", _on_requested)


func _on_requested() -> void:
	play(_mega_run)


func running() -> bool:
	return _on


func clock() -> float:
	return t


# ---------------------------------------------------------------- início

func play(mega_run: Node) -> void:
	if _on or mega_run == null:
		return
	_mega_run = mega_run
	_player = mega_run.get_parent() as Node2D
	_body = _player.get("body_sprite") as PmdSprite if _player else null
	var stone: Dictionary = mega_run.get("stone")
	if _player == null or _body == null or stone.is_empty():
		_mega_run.call("become_mega")
		return
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("begin_mega"):
		if not bool(run.call("begin_mega")):
			return
	else:
		get_tree().paused = true
	_stone_dex = int(stone["dex"])
	_shiny = _body.shiny
	_skin = _body.skin
	_base_dex = _body.dex
	_base_book = _body.sheet_book()
	_mega_book = MegaSprites.book(_stone_dex)
	_tex.clear()
	_name = MegaEvo.form_name(_stone_dex).to_upper()
	_types.clear()
	var tl: Array = MegaEvo.types_for(_stone_dex)
	if tl.is_empty():
		tl = Stats.mon_of(_stone_dex).get("types", [])
	for ty: Variant in tl:
		_types.append(str(ty))
	_accent = UiIcons.type_color(MegaAura.accent_type(_stone_dex))
	if _sym == null:
		_sym = _pixelize(load("res://assets/ui/mega-symbol.png") as Texture2D, 50, 108)
	var slug := str(MegaEvo.stones.get(_stone_dex, ""))
	var icon_path := "res://assets/items/mega/%s.png" % slug
	_stone_icon = _pixelize(load(icon_path) as Texture2D, 14, 14) if ResourceLoader.exists(icon_path) else null
	t = 0.0
	swaps = 0
	flash_times.resize(0)
	flash_peak = 0.0
	_hit = 0.0
	_skip_arm = 0.0
	_flash_a = 0.0
	_flash_hold = 0.0
	_shake_amp = 0.0
	_shake_off = Vector2.ZERO
	_pulse_phase = 0.0
	_pulse_peaks = 0
	_glow = 0.0
	_spawn_acc = 0.0
	_n = 0
	_ring_n = 0
	_rng.seed = 1337
	_layout()
	_make_cracks()
	for cue in SOUNDS: ## carrega os sons agora: nada de load() no meio da cena
		_stream(str(cue[1]))
	_stream("articuno/ice_creak")
	_body.visible = false
	CineKit.hide_hud(get_tree(), true)
	_on = true
	visible = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tick(0.0)


## Tamanho da SubViewport, posição do Pokémon e zoom de partida.
func _layout() -> void:
	_view = get_viewport().get_visible_rect().size
	_cam = get_viewport().get_camera_2d()
	_cam_zoom0 = _cam.zoom if _cam else Vector2.ONE
	_cam_offset0 = _cam.offset if _cam else Vector2.ZERO
	_base = PmdSprite.ART * _cam_zoom0.x
	_vp_size = Vector2i(ceili(_view.x / _base) + MARGIN * 2, ceili(_view.y / _base) + MARGIN * 2)
	_vp.size = _vp_size
	_dim.position = Vector2.ZERO
	_dim.size = Vector2(_vp_size)
	_screen.position = -Vector2(MARGIN, MARGIN) * _base
	_screen.size = Vector2(_vp_size) * _base
	_screen.pivot_offset = _view * 0.5 - _screen.position
	var spec: Dictionary = _base_book.get("Idle", {"w": 32, "h": 40, "ax": 16.0, "ay": 24.0})
	var foot_canvas := _body.get_global_transform_with_canvas() * Vector2(float(spec["ax"]), float(spec["ay"]))
	_foot = (foot_canvas / _base + Vector2(MARGIN, MARGIN)).floor()
	var ay := float(spec["ay"])
	_heart = _foot - Vector2(0, roundf(ay * 0.62))
	_radius = clampf(roundf(ay * 1.15), 26.0, 60.0)
	_dim_mat.set_shader_parameter("view", Vector2(_vp_size))
	_dim_mat.set_shader_parameter("focus", _heart)
	var box := ceilf(_radius * 2.0 + 6.0)
	_cocoon.size = Vector2(box, box)
	_cocoon.position = (_heart - Vector2(box, box) * 0.5).floor()
	_cocoon_mat.set_shader_parameter("box", Vector2(box, box))


## Rachaduras ramificadas como as do web (mega-cine.js reset): 8 raios com desvio e um galho cada.
func _make_cracks() -> void:
	_cracks.clear()
	_crack_at.resize(CRACKS)
	for i in CRACKS:
		var a := float(i) / float(CRACKS) * TAU + (_rng.randf() - 0.5) * 0.5
		var dir := Vector2.from_angle(a)
		var side := dir.orthogonal()
		var pts := PackedVector2Array()
		var f := 0.08
		pts.append(dir * f)
		var branch_at := 2 + _rng.randi() % 3
		var branch := PackedVector2Array()
		for k in 6:
			f += 0.1 + _rng.randf() * 0.08
			var p := dir * minf(1.0, f) + side * ((_rng.randf() - 0.5) * 0.18)
			pts.append(p)
			if k == branch_at:
				var ba := a + (1.0 if _rng.randf() < 0.5 else -1.0) * (0.5 + _rng.randf() * 0.5)
				branch.append(p)
				branch.append(p + Vector2.from_angle(ba) * (0.18 + _rng.randf() * 0.12))
				branch.append(p + Vector2.from_angle(ba + 0.3) * (0.3 + _rng.randf() * 0.12))
		_cracks.append(pts)
		_cracks.append(branch)
		_crack_at[i] = CRACK + 0.1 + float(i) * 0.2


# ---------------------------------------------------------------- tempo

func _tick(delta: float) -> void:
	_skip_arm = maxf(0.0, _skip_arm - delta)
	if _flash_hold > 0.0:
		_flash_hold -= delta
	else:
		_flash_a = maxf(0.0, _flash_a - delta * 1.8)
	if _hit > 0.0:
		_hit -= delta
		_apply_view()
		_redraw()
		return
	var prev := t
	t += delta
	_cues(prev, t)
	var sim := delta * (0.15 if t >= HUSH and t < BURST else 1.0)
	_spawn(sim)
	_step_particles(sim)
	_step_shards(sim)
	_step_pulse(delta)
	_shake_amp = _shake_for(t)
	_apply_view()
	_redraw()
	if t >= END:
		_finish()


func _cues(prev: float, now: float) -> void:
	for cue in SOUNDS:
		if _crossed(prev, now, float(cue[0])):
			_sound(str(cue[1]), float(cue[2]), float(cue[3]))
	for i in CRACKS:
		if _crossed(prev, now, _crack_at[i]):
			_sound("articuno/ice_creak", -6.0 + float(i) * 0.5, 0.9 + float(i) * 0.06)
			_spill(i)
	if _crossed(prev, now, 0.08):
		_ring(_heart, 4.0, 150.0, 0.7, 1.0, PINK)
	if _crossed(prev, now, 0.34):
		_ring(_heart, 4.0, 190.0, 0.8, 1.0, MAGENTA)
	if _crossed(prev, now, MERGE):
		_flash_to(0.4)
		_ring(_heart, 2.0, 160.0, 0.6, 2.0, Color.WHITE)
		_ring(_heart, 2.0, 110.0, 0.8, 1.0, RAINBOW[4])
		for k in 24:
			var a := float(k) / 24.0 * TAU
			_add(1, _heart, Vector2.from_angle(a) * (70.0 + _rng.randf() * 60.0), 0.5 + _rng.randf() * 0.3, 1 + _rng.randi() % 2, SPARKS[k % SPARKS.size()])
	if _crossed(prev, now, COCOON):
		_ring(_heart, _radius, 90.0, 0.6, 2.0, Color.WHITE)
	if _crossed(prev, now, HUSH):
		for p in _players:
			p.stop()
	if _crossed(prev, now, BURST):
		_burst()
	for k in 3:
		if _crossed(prev, now, TITLE + 0.12 + float(k) * 0.25):
			_ring(_heart, 10.0, 230.0, 0.75, 2.0, _accent.lightened(0.25 * float(k)))


func _crossed(prev: float, now: float, at: float) -> bool:
	return prev < at and now >= at


## A explosão: clarão, congela, troca de forma, estilhaços, anéis e faíscas.
func _burst() -> void:
	_swap()
	_flash_to(FLASH_MAX)
	_hit = HIT_STOP
	_ring(_heart, _radius, 340.0, 0.7, 2.0, Color.WHITE)
	_ring(_heart, _radius * 0.6, 240.0, 0.9, 1.0, PINK)
	_ring(_foot, 6.0, 160.0, 1.0, 1.0, GOLD)
	for i in SHARDS:
		var a := float(i) / float(SHARDS) * TAU + _rng.randf() * 0.3
		var dir := Vector2.from_angle(a)
		_sh_pos[i] = _heart + dir * _radius * (0.55 + _rng.randf() * 0.4)
		_sh_vel[i] = dir * (130.0 + _rng.randf() * 170.0) + Vector2(0, -40)
		_sh_rot[i] = _rng.randf() * TAU
		_sh_spin[i] = (_rng.randf() - 0.5) * 18.0
		_sh_size[i] = 3.0 + _rng.randf() * 4.0
		_sh_col[i] = RAINBOW[i % RAINBOW.size()]
	for k in 110:
		var a := _rng.randf() * TAU
		_add(1, _heart + Vector2.from_angle(a) * _radius * 0.5, Vector2.from_angle(a) * (90.0 + _rng.randf() * 260.0), 0.6 + _rng.randf() * 0.9, 1 + _rng.randi() % 3, SPARKS[k % SPARKS.size()] if k % 3 != 0 else RAINBOW[k % RAINBOW.size()])


## Troca para a forma mega (uma vez só, pelo clarão ou pelo pulo).
func _swap() -> void:
	if swaps > 0:
		return
	swaps += 1
	if _mega_run != null and is_instance_valid(_mega_run):
		_mega_run.call("become_mega")
	_aura_visible(false)


## Clarão de tela cheia: no máximo FLASH_MAX de opacidade e FLASH_PER_SEC começos por segundo.
func _flash_to(alpha: float) -> void:
	var recent := 0
	for at in flash_times:
		if t - at < 1.0:
			recent += 1
	if recent >= FLASH_PER_SEC:
		return
	flash_times.append(t)
	_flash_a = minf(alpha, FLASH_MAX)
	_flash_hold = FLASH_HOLD
	flash_peak = maxf(flash_peak, _flash_a)


func _step_pulse(delta: float) -> void:
	if t < CRACK or t >= BURST:
		_glow = 0.15 if t >= COCOON and t < CRACK else 0.0
		return
	if t >= HUSH:
		# o respiro: o casulo apaga e encolhe, sem pulso
		_glow = lerpf(_glow, 0.05, minf(1.0, delta * 10.0))
		return
	var u := (t - CRACK) / (HUSH - CRACK)
	var hz := 0.9 + 1.6 * u ## até 2,5 Hz: abaixo do limite de 3 piscadas por segundo
	_pulse_phase += delta * hz * TAU
	var peaks := int(_pulse_phase / TAU)
	if peaks > _pulse_peaks:
		_pulse_peaks = peaks
		_ring(_heart, _radius, 60.0 + 50.0 * u, 0.55, 1.0, Color(PINK, 0.9))
	var beat := 0.5 + 0.5 * cos(_pulse_phase)
	_glow = 0.2 + 0.25 * u + 0.45 * beat * beat * beat


# ---------------------------------------------------------------- partículas

func _spawn(dt: float) -> void:
	var rate := 0.0
	var kind := 0
	if t >= LINK and t < RESONANCE:
		rate = 90.0
	elif t >= RESONANCE and t < COCOON:
		rate = 150.0
	elif t >= COCOON and t < HUSH:
		rate = 60.0
	elif t >= TITLE and t < OUT + 0.4:
		rate = 34.0
		kind = 2
	_spawn_acc += rate * dt
	while _spawn_acc >= 1.0:
		_spawn_acc -= 1.0
		var col := SPARKS[_rng.randi() % SPARKS.size()]
		if kind == 2:
			var x := (_rng.randf() - 0.5) * 70.0
			col = GOLD if _rng.randf() < 0.6 else _accent.lightened(0.3)
			_add(2, _foot + Vector2(x, -_rng.randf() * 10.0), Vector2((_rng.randf() - 0.5) * 8.0, -20.0 - _rng.randf() * 30.0), 1.2 + _rng.randf() * 0.8, 1 + _rng.randi() % 2, col)
			continue
		var a := _rng.randf() * TAU
		var r := 110.0 + _rng.randf() * 110.0
		if t >= RESONANCE and _rng.randf() < 0.45:
			col = RAINBOW[_rng.randi() % RAINBOW.size()]
		_add(0, _heart + Vector2(cos(a) * r, sin(a) * r * 0.8), Vector2.from_angle(a + PI * 0.5) * (30.0 if t >= RESONANCE else 0.0), 2.2, 1 + _rng.randi() % 3, col)


func _add(kind: int, pos: Vector2, vel: Vector2, life: float, size: int, col: Color) -> void:
	if _n >= POOL:
		return
	_p_kind[_n] = kind
	_p_pos[_n] = pos
	_p_vel[_n] = vel
	_p_age[_n] = 0.0
	_p_life[_n] = life
	_p_size[_n] = size
	_p_col[_n] = col
	_n += 1


func _step_particles(dt: float) -> void:
	var i := _n - 1
	while i >= 0:
		var age := _p_age[i] + dt
		var pos := _p_pos[i]
		var vel := _p_vel[i]
		var dead := age >= _p_life[i]
		match _p_kind[i]:
			0:
				var to := _heart - pos
				var d2 := to.length_squared()
				if d2 < 25.0:
					dead = true
				else:
					vel += to / sqrt(d2) * 520.0 * dt
					vel *= pow(0.985, dt * 60.0)
			1:
				vel *= pow(0.94, dt * 60.0)
				vel.y += 60.0 * dt
			2:
				vel.y -= 6.0 * dt
				pos.x += sin(age * 6.0 + float(i)) * 6.0 * dt
		if dead:
			_n -= 1
			_p_kind[i] = _p_kind[_n]
			_p_pos[i] = _p_pos[_n]
			_p_vel[i] = _p_vel[_n]
			_p_age[i] = _p_age[_n]
			_p_life[i] = _p_life[_n]
			_p_size[i] = _p_size[_n]
			_p_col[i] = _p_col[_n]
		else:
			_p_age[i] = age
			_p_pos[i] = pos + vel * dt
			_p_vel[i] = vel
		i -= 1


func _step_shards(dt: float) -> void:
	if t < BURST or t > BURST + 1.6:
		return
	for i in SHARDS:
		_sh_vel[i] = _sh_vel[i] * pow(0.97, dt * 60.0) + Vector2(0, 160.0 * dt)
		_sh_pos[i] += _sh_vel[i] * dt
		_sh_rot[i] += _sh_spin[i] * dt


## Fiapos de luz vazando de uma rachadura nova.
func _spill(i: int) -> void:
	var pts := _cracks[i * 2]
	var tip := _heart + pts[pts.size() - 1] * _radius
	var dir := pts[pts.size() - 1].normalized()
	for k in 10:
		_add(1, tip, (dir.rotated((_rng.randf() - 0.5) * 0.8)) * (60.0 + _rng.randf() * 90.0), 0.4 + _rng.randf() * 0.3, 1, Color.WHITE if k % 2 == 0 else PINK)


func _ring(at: Vector2, r0: float, grow: float, life: float, width: float, col: Color) -> void:
	var slot := _ring_n % RINGS
	_ring_n += 1
	_ring_t0[slot] = t
	_ring_at[slot] = at
	_ring_r0[slot] = r0
	_ring_grow[slot] = grow
	_ring_life[slot] = life
	_ring_w[slot] = width
	_ring_col[slot] = col


# ---------------------------------------------------------------- câmera

func _zoom_for(at: float) -> float:
	if at < LINK:
		return 1.0 + 0.02 * CineKit.smooth(at / LINK)
	if at < RESONANCE:
		return lerpf(1.02, ZOOM, CineKit.smooth((at - LINK) / (RESONANCE - LINK)))
	if at < HUSH:
		return ZOOM + CREEP * (at - RESONANCE) / (HUSH - RESONANCE)
	if at < BURST:
		return lerpf(ZOOM + CREEP, ZOOM + PUSH, CineKit.ease_out((at - HUSH) / (BURST - HUSH)))
	if at < TITLE:
		return lerpf(ZOOM + PUSH, REVEAL_ZOOM, CineKit.back_out((at - BURST) / (TITLE - BURST)))
	if at < OUT:
		return REVEAL_ZOOM
	return lerpf(REVEAL_ZOOM, 1.0, CineKit.smooth((at - OUT) / (END - OUT)))


## Tremor em px de arte (inteiros): leve na ressonância, cresce com as rachaduras, zero no respiro.
func _shake_for(at: float) -> float:
	if at >= RESONANCE and at < COCOON:
		return 0.6
	if at >= COCOON and at < CRACK:
		return 0.8
	if at >= CRACK and at < HUSH:
		return 1.0 + 2.0 * (at - CRACK) / (HUSH - CRACK)
	if at >= BURST and at < BURST + 0.7:
		return 4.0 * (1.0 - (at - BURST) / 0.7)
	if at >= TITLE + 0.12 and at < TITLE + 0.6:
		return 2.0 * (1.0 - (at - TITLE - 0.12) / 0.48)
	return 0.0


func _apply_view() -> void:
	_zc = _zoom_for(t)
	_shake_tick += 1
	if _shake_tick % 2 == 0:
		var a := _shake_amp
		_shake_off = Vector2(roundf(_rng.randf_range(-a, a)), roundf(_rng.randf_range(-a, a))) if a > 0.0 else Vector2.ZERO
	var shift := _shake_off * _base * _zc
	_screen.scale = Vector2(_zc, _zc)
	_screen.position = -Vector2(MARGIN, MARGIN) * _base + shift
	if _cam:
		_cam.zoom = _cam_zoom0 * _zc
		_cam.offset = _cam_offset0 - shift / (_cam_zoom0.x * _zc)
		_cam.force_update_scroll() ## a câmera está pausada: sem isto o zoom só valeria ao despausar
	_flash.color = Color(1, 1, 1, minf(_flash_a, FLASH_MAX))
	# escuro e foco
	var dim := CineKit.smooth(t / LINK) if t < LINK else 1.0
	if t >= OUT:
		dim = 1.0 - CineKit.smooth((t - OUT) / (END - OUT))
	_dim_mat.set_shader_parameter("dim", dim)
	var spot := clampf((t - LINK) / 1.0, 0.0, 1.0) * 0.8
	if t >= BURST:
		spot = 1.0 - 0.4 * clampf((t - BURST) / 1.5, 0.0, 1.0)
	_dim_mat.set_shader_parameter("spot", spot)
	# casulo
	var r := 0.0
	if t >= COCOON - 0.1 and t < BURST:
		r = _radius * CineKit.back_out((t - COCOON + 0.1) / 0.55)
		if t >= HUSH:
			r = _radius * lerpf(1.0, 0.86, CineKit.ease_out((t - HUSH) / (BURST - HUSH)))
		elif t >= CRACK:
			r *= 1.0 + 0.04 * _glow
	_cocoon.visible = r >= 1.0
	_cocoon_mat.set_shader_parameter("radius", floorf(r))
	_cocoon_mat.set_shader_parameter("time", t)
	_cocoon_mat.set_shader_parameter("glow", _glow)
	# silhueta
	var white := 0.0
	if t >= RESONANCE and t < COCOON:
		white = lerpf(0.0, 0.45, (t - RESONANCE) / (COCOON - 0.4 - RESONANCE))
		if t >= COCOON - 0.4:
			white = lerpf(0.45, 1.0, (t - COCOON + 0.4) / 0.4)
	elif t >= COCOON and t < TITLE - 0.3:
		white = 1.0
	elif t >= TITLE - 0.3:
		white = clampf(1.0 - (t - TITLE + 0.3) / 0.7, 0.0, 1.0)
	_white_mat.set_shader_parameter("white", white)


func _redraw() -> void:
	_back_add.queue_redraw()
	_back_mix.queue_redraw()
	_mon.queue_redraw()
	_front_mix.queue_redraw()
	_front_add.queue_redraw()
	_overlay.queue_redraw()


# ---------------------------------------------------------------- pulo

func _input(event: InputEvent) -> void:
	if not _on:
		return
	var pressed := false
	var key := event as InputEventKey
	if key != null:
		pressed = key.pressed and not key.echo
	var mouse := event as InputEventMouseButton
	if mouse != null:
		pressed = mouse.pressed
	var pad := event as InputEventJoypadButton
	if pad != null:
		pressed = pad.pressed
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if t < SKIP_AFTER:
		return
	if _skip_arm > 0.0:
		skip()
	else:
		_skip_arm = SKIP_WINDOW


## Pula a cena: a forma troca (se ainda não trocou) e o jogo volta.
func skip() -> void:
	if _on:
		_finish()


func _finish() -> void:
	if not _on:
		return
	_swap()
	_on = false
	visible = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for p in _players:
		p.stop()
	if _cam and is_instance_valid(_cam):
		_cam.zoom = _cam_zoom0
		_cam.offset = _cam_offset0
		_cam.force_update_scroll()
	if _body and is_instance_valid(_body):
		_body.visible = true
	_aura_visible(true)
	CineKit.hide_hud(get_tree(), false)
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("end_mega"):
		run.call("end_mega")
	else:
		get_tree().paused = false
	finished.emit()


## A aura do jogador nasce no become_mega, mas parada sob o escuro: some até a cena acabar.
func _aura_visible(on: bool) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var aura := _player.get_node_or_null(MegaAura.NAME) as CanvasItem
	if aura:
		aura.visible = on


# ---------------------------------------------------------------- som

func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		var full := AUDIO % path
		_streams[path] = load(full) if ResourceLoader.exists(full) else null
	return _streams[path]


func _sound(path: String, db: float, pitch: float) -> void:
	var s := _stream(path)
	if s == null:
		return
	var p := _players[_sound_i % _players.size()]
	_sound_i += 1
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# ---------------------------------------------------------------- desenho (SubViewport, px de arte)

func _paint_back_add() -> void:
	if not _on:
		return
	var n := _back_add
	# halo em volta do corpo (faixas que se somam)
	# (antes da explosão o foco claro é o do escuro, mega_dim.gdshader). Alfas em oitavos: faixa lisa, sem pontilhado solto.
	if t >= BURST and t < BURST + 1.8:
		var rings := ceili(4.0 * (1.0 - (t - BURST) / 1.8))
		var grow := 1.0 + (t - BURST) * 0.9
		for k in rings:
			var rk := _radius * (2.7 - float(k) * 0.5) * grow
			n.draw_circle(_heart, rk, Color(MAGENTA if k < 2 else PINK, 0.125), true)
	# leque de raios arco-íris
	var fan := 0.0
	if t >= RESONANCE and t < HUSH:
		fan = roundf(clampf((t - RESONANCE) / 0.5, 0.0, 1.0) * 2.0) / 2.0
		if t >= CRACK and _glow > 0.5:
			fan = 1.5
	if fan > 0.0:
		for i in 16:
			var a := float(i) / 16.0 * TAU + t * (0.22 if i % 2 == 0 else -0.16)
			var hw := 0.045 + 0.03 * float(i % 3)
			var length := 150.0 + 70.0 * float((i * 7) % 5) / 4.0
			_wedge(n, _heart, a, hw, length, Color(RAINBOW[i % RAINBOW.size()], 0.25 * fan))
	# raios brancos da explosão
	if t >= BURST and t < BURST + 1.3:
		var u := (t - BURST) / 1.3
		for i in 20:
			var a := float(i) / 20.0 * TAU + 0.1
			_wedge(n, _heart, a, 0.07 * (1.0 - u) + 0.02, 120.0 + 320.0 * CineKit.ease_out(u), Color(1, 1, 1, 0.55 * (1.0 - u)))
	# brilho das pedras no elo
	if t >= LINK and t < MERGE:
		var stone := _stone_pos()
		var g := clampf((t - LINK) / 0.3, 0.0, 1.0)
		n.draw_circle(stone, 12.0 + sin(t * 9.0) * 2.0, Color(RAINBOW[int(t * 10.0) % RAINBOW.size()], 0.375 * roundf(g)), true)
		n.draw_circle(_chest(), 7.0 + sin(t * 11.0) * 1.5, Color(PINK, 0.5 * roundf(g)), true)
		if t >= LINK + 0.25:
			_beam(n, stone, _chest(), 3.0, Color(MAGENTA, 0.5))
	# cratera de luz no chão
	if t >= BURST and t < BURST + 1.8:
		var u := (t - BURST) / 1.8
		var fade := 1.0 - u
		_ellipse(n, _foot, 20.0 + 34.0 * CineKit.ease_out(u), 5.0 + 7.0 * CineKit.ease_out(u), Color(GOLD, 0.45 * fade))
		_ellipse(n, _foot, 10.0 + 18.0 * CineKit.ease_out(u), 3.0 + 4.0 * CineKit.ease_out(u), Color(1, 1, 1, 0.5 * fade))


func _paint_back_mix() -> void:
	if not _on:
		return
	var n := _back_mix
	_paint_symbol(n)
	_paint_helix(n, false)
	_paint_orbits(n, false)


func _paint_mon() -> void:
	if not _on:
		return
	var mega := swaps > 0
	var dex := _stone_dex if mega else _base_dex
	var book := _mega_book if mega else _base_book
	var anim := "Idle"
	var at := 0.0
	var loop := true
	if mega:
		at = t - BURST
		if t >= TITLE - 0.1 and book.has("Shoot") and t < TITLE - 0.1 + _anim_len(book["Shoot"]):
			anim = "Shoot"
			at = t - (TITLE - 0.1)
			loop = false
	else:
		at = minf(t, LINK) + maxf(0.0, t - LINK) * 0.5 ## respira devagar enquanto o mundo congela
	var spec: Dictionary = book.get(anim, book.get("Idle", {}))
	if spec.is_empty():
		return
	var tex := _sheet(dex, anim, mega)
	if tex == null:
		return
	var w := int(spec["w"])
	var h := int(spec["h"])
	var frame := _frame_of(spec, at, loop)
	var lift := 0.0
	if t >= COCOON and t < TITLE:
		lift = roundf(5.0 * CineKit.smooth((t - COCOON) / 0.8))
	elif t >= TITLE and t < TITLE + 0.4:
		lift = roundf(5.0 * (1.0 - CineKit.smooth((t - TITLE) / 0.4)))
	var jx := 0.0
	if t >= RESONANCE and t < COCOON and int(t * 24.0) % 3 == 0:
		jx = 1.0
	var pos := (_foot + Vector2(jx, -lift) - Vector2(float(spec["ax"]), float(spec["ay"]))).floor()
	_mon.draw_texture_rect_region(tex, Rect2(pos, Vector2(w, h)), Rect2(frame * w, 0, w, h))


func _paint_front_mix() -> void:
	if not _on:
		return
	var n := _front_mix
	_paint_helix(n, true)
	_paint_orbits(n, true)
	# megapedra e pedra-chave
	if t >= LINK and t < MERGE:
		var stone := _stone_pos()
		var chest := _chest()
		var pop := clampf((t - LINK) / 0.2, 0.0, 1.0)
		if _stone_icon:
			var side := 18.0 if pop >= 1.0 else 10.0
			if t >= RESONANCE:
				side = 18.0 if (MERGE - t) > 0.25 else (12.0 if (MERGE - t) > 0.12 else 6.0)
			n.draw_texture_rect(_stone_icon, Rect2((stone - Vector2(side, side) * 0.5).floor(), Vector2(side, side)), false)
		_sparkle(n, stone + Vector2(6, -7), 2.0 + 3.0 * absf(sin(t * 7.0)), Color.WHITE)
		_diamond(n, chest, RAINBOW[int(t * 12.0) % RAINBOW.size()])
		_sparkle(n, chest, 2.0 + 4.0 * absf(sin(t * 9.0 + 1.0)), Color.WHITE)
		if t >= LINK + 0.25:
			_beam(n, stone, chest, 1.0, Color.WHITE)
	elif t >= MERGE and t < COCOON:
		_diamond(n, _chest(), RAINBOW[int(t * 12.0) % RAINBOW.size()])
	# rachaduras do casulo
	if t >= CRACK and t < BURST:
		var r := _cocoon_radius()
		for i in CRACKS:
			_crack(n, i, r, 1.0, Color.WHITE)
	# estilhaços da casca
	if t >= BURST and t < BURST + 1.6:
		var fade := 1.0 - (t - BURST) / 1.6
		for i in SHARDS:
			var s := _sh_size[i]
			var c := _sh_col[i]
			_tri[0] = _sh_pos[i] + Vector2.from_angle(_sh_rot[i]) * s
			_tri[1] = _sh_pos[i] + Vector2.from_angle(_sh_rot[i] + 2.3) * s * 0.7
			_tri[2] = _sh_pos[i] + Vector2.from_angle(_sh_rot[i] + 4.1) * s * 0.8
			n.draw_colored_polygon(_tri, Color(c, fade))
			n.draw_line(_tri[0], _tri[1], Color(1, 1, 1, fade), 1.0)
	# partículas
	for i in _n:
		var life := _p_life[i]
		var a := 1.0 - _p_age[i] / life
		if _p_kind[i] == 0:
			a = minf(1.0, _p_age[i] * 4.0)
		var c := _p_col[i]
		c.a = a
		var s := float(_p_size[i])
		n.draw_rect(Rect2(_p_pos[i].floor(), Vector2(s, s)), c)
	# anéis
	for k in mini(_ring_n, RINGS):
		var age := t - _ring_t0[k]
		var life := _ring_life[k]
		if age < 0.0 or age >= life:
			continue
		var u := age / life
		var c := _ring_col[k]
		c.a *= 1.0 - u
		var r := floorf(_ring_r0[k] + _ring_grow[k] * CineKit.ease_out(u))
		n.draw_arc(_ring_at[k], r, 0.0, TAU, clampi(int(r * 0.8), 16, 96), c, _ring_w[k] if _ring_w[k] > 1.0 else -1.0)


func _paint_front_add() -> void:
	if not _on:
		return
	var n := _front_add
	# brilho das rachaduras e luz vazando
	if t >= CRACK and t < BURST:
		var r := _cocoon_radius()
		for i in CRACKS:
			_crack(n, i, r, 3.0, Color(PINK, 0.5 + 0.25 * roundf(_glow)))
			var grown := clampf((t - _crack_at[i]) / 0.3, 0.0, 1.0)
			if grown >= 1.0 and t < HUSH:
				var pts := _cracks[i * 2]
				var tip := pts[pts.size() - 1]
				var leak := 10.0 + 30.0 * absf(sin(t * 5.0 + float(i)))
				_wedge(n, _heart + tip * r, tip.angle(), 0.12, leak, Color(1, 1, 1, 0.375))
	# coluna de luz até o céu
	if t >= BURST and t < BURST + 1.1:
		var u := (t - BURST) / 1.1
		var w := maxf(2.0, roundf(34.0 * (1.0 - CineKit.ease_out(u))))
		var top := 0.0
		n.draw_rect(Rect2(_heart.x - w, top, w * 2.0, _foot.y - top), Color(PINK, 0.45 * (1.0 - u)))
		n.draw_rect(Rect2(_heart.x - floorf(w * 0.5), top, maxf(2.0, w), _foot.y - top), Color(1, 1, 1, 0.8 * (1.0 - u)))
	# miolo da explosão
	if t >= BURST and t < BURST + 0.6:
		var u := (t - BURST) / 0.6
		n.draw_circle(_heart, _radius * (0.8 + 2.2 * CineKit.ease_out(u)), Color(1, 1, 1, 0.6 * (1.0 - u)), true)


# ---------------------------------------------------------------- peças

func _stone_pos() -> Vector2:
	var home := _heart + Vector2(-58, -36) + Vector2(0, roundf(sin(t * 3.0) * 2.0))
	if t < RESONANCE:
		return home.floor()
	var u := CineKit.smooth((t - RESONANCE) / (MERGE - RESONANCE))
	var mid := (home + _chest()) * 0.5 + Vector2(-14, -26)
	var a := home.lerp(mid, u)
	var b := mid.lerp(_chest(), u)
	return a.lerp(b, u).floor()


func _chest() -> Vector2:
	return _heart + Vector2(0, 3)


func _cocoon_radius() -> float:
	return float(_cocoon_mat.get_shader_parameter("radius"))


## Símbolo Mega enorme atrás, girando de lado (escala X pelo cosseno, como mega-cine.js); na revelação sobe e some.
func _paint_symbol(n: Node2D) -> void:
	if _sym == null:
		return
	var alpha := 0.0
	var center := _heart - Vector2(0, 10)
	var spin := (t - RESONANCE) * TAU * 0.55
	var sy := 1.0
	if t >= RESONANCE and t < CRACK + 0.5:
		var pop := clampf((t - RESONANCE) / 0.3, 0.0, 1.0)
		sy = 0.5 + 0.5 * CineKit.back_out(pop)
		alpha = pop
		if t >= COCOON + 0.4:
			alpha = lerpf(1.0, 0.0, clampf((t - COCOON - 0.4) / (CRACK + 0.5 - COCOON - 0.4), 0.0, 1.0))
	elif t >= TITLE - 0.1 and t < TITLE + 1.6:
		var u := (t - TITLE + 0.1) / 1.7
		center = _heart - Vector2(0, roundf(30.0 + 70.0 * CineKit.ease_out(u)))
		spin = (t - TITLE) * TAU * 1.1
		sy = 0.6
		alpha = 1.0 - u
	if alpha <= 0.0:
		return
	var c := cos(spin)
	var w := roundf(float(_sym.get_width()) * absf(c) * sy / 2.0) * 2.0
	if w < 2.0:
		w = 2.0
	var h := roundf(float(_sym.get_height()) * sy)
	var tint := Color(1, 1, 1, alpha) if c >= 0.0 else Color(0.6, 0.52, 0.78, alpha)
	# o verso da moeda: espelhado e mais escuro
	n.draw_set_transform(center.floor(), 0.0, Vector2(1.0 if c >= 0.0 else -1.0, 1.0))
	n.draw_texture_rect(_sym, Rect2((-Vector2(w, h) * 0.5).floor(), Vector2(w, h)), false, tint)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Dupla hélice arco-íris: duas fitas de quadradinhos girando em volta do corpo e subindo. `front`: só a metade da frente.
func _paint_helix(n: Node2D, front: bool) -> void:
	if t < RESONANCE or t >= COCOON + 0.5:
		return
	var open := CineKit.back_out((t - RESONANCE) / 0.45)
	var rad := (_radius + 10.0) * open
	var fade := 1.0
	if t >= COCOON - 0.2:
		var u := clampf((t - COCOON + 0.2) / 0.7, 0.0, 1.0)
		rad = lerpf(_radius + 10.0, _radius * 0.6, u)
		fade = 1.0 - u
	var height := 84.0
	var phase := t * 5.5
	var scroll := int(t * 16.0)
	for strand in 2:
		for k in 42:
			var s := float(k) / 42.0
			var ang := phase + s * TAU * 1.7 + float(strand) * PI
			var depth := sin(ang)
			if (depth >= 0.0) != front:
				continue
			var x := _heart.x + cos(ang) * rad * (1.0 - s * 0.3)
			var y := _foot.y + 8.0 - s * height
			var c := RAINBOW[(k + scroll + strand * 3) % RAINBOW.size()]
			if not front:
				c = c.darkened(0.35)
			c.a = fade * (1.0 if s < 0.85 else (1.0 - s) / 0.15)
			var size := 2.0 if depth > -0.3 else 1.0
			n.draw_rect(Rect2(Vector2(x, y).floor(), Vector2(size, size)), c)


## Dois anéis inclinados de pontos orbitando o casulo.
func _paint_orbits(n: Node2D, front: bool) -> void:
	if t < COCOON + 0.2 or t >= BURST:
		return
	var r := _cocoon_radius() + 9.0
	for ring in 2:
		var tilt := 0.45 if ring == 0 else -0.6
		var spin := t * (2.2 if ring == 0 else -1.7)
		for k in 18:
			var a := float(k) / 18.0 * TAU + spin
			var depth := sin(a)
			if (depth >= 0.0) != front:
				continue
			var p := Vector2(cos(a) * r, sin(a) * r * 0.32).rotated(tilt)
			var c := RAINBOW[(k + ring * 2) % RAINBOW.size()]
			if not front:
				c = c.darkened(0.4)
			n.draw_rect(Rect2((_heart + p).floor(), Vector2(2, 2)), c)


## Uma rachadura (e o galho dela) crescendo a partir do instante em que abre.
func _crack(n: Node2D, i: int, r: float, width: float, col: Color) -> void:
	var grown := clampf((t - _crack_at[i]) / 0.3, 0.0, 1.0)
	if grown <= 0.0:
		return
	var pts := _cracks[i * 2]
	var shown := maxi(2, int(ceilf(grown * float(pts.size()))))
	_line.resize(shown)
	for k in shown:
		_line[k] = (_heart + pts[k] * r).floor()
	n.draw_polyline(_line, col, width if width > 1.0 else -1.0)
	var br := _cracks[i * 2 + 1]
	if grown >= 0.7 and br.size() >= 3:
		_line.resize(3)
		for k in 3:
			_line[k] = (_heart + br[k] * r).floor()
		n.draw_polyline(_line, col, width if width > 1.0 else -1.0)
	_line.resize(16)


func _beam(n: Node2D, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var grow := clampf((t - LINK - 0.25) / 0.25, 0.0, 1.0)
	var end := a.lerp(b, grow)
	var side := (end - a).orthogonal().normalized()
	_line.resize(15)
	for k in 15:
		var s := float(k) / 14.0
		var amp := 2.0 * sin(s * PI)
		_line[k] = (a.lerp(end, s) + side * roundf(sin(s * 11.0 + t * 26.0) * amp)).floor()
	var c := col
	if width <= 1.0:
		c = RAINBOW[int(t * 14.0) % RAINBOW.size()].lerp(Color.WHITE, 0.55)
	n.draw_polyline(_line, c, width if width > 1.0 else -1.0)
	_line.resize(16)


func _wedge(n: Node2D, from: Vector2, a: float, hw: float, length: float, col: Color) -> void:
	_tri[0] = from
	_tri[1] = from + Vector2.from_angle(a - hw) * length
	_tri[2] = from + Vector2.from_angle(a + hw) * length
	n.draw_colored_polygon(_tri, col)


func _ellipse(n: Node2D, c: Vector2, rx: float, ry: float, col: Color) -> void:
	n.draw_set_transform(c, 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
	n.draw_circle(Vector2.ZERO, rx, col, true)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _sparkle(n: Node2D, at: Vector2, length: float, col: Color) -> void:
	var p := at.floor()
	var l := roundf(length)
	n.draw_rect(Rect2(p.x - l, p.y, l * 2.0 + 1.0, 1.0), col)
	n.draw_rect(Rect2(p.x, p.y - l, 1.0, l * 2.0 + 1.0), col)


func _diamond(n: Node2D, at: Vector2, col: Color) -> void:
	var p := at.floor()
	n.draw_rect(Rect2(p.x - 1.0, p.y - 2.0, 3.0, 5.0), col)
	n.draw_rect(Rect2(p.x - 2.0, p.y - 1.0, 5.0, 3.0), col)
	n.draw_rect(Rect2(p.x, p.y - 1.0, 1.0, 1.0), Color.WHITE)


# ---------------------------------------------------------------- letterbox, título e dica (tela lógica)

func _paint_overlay() -> void:
	if not _on:
		return
	var o := _overlay
	var size := _view
	var bar_h := roundf(size.y * 0.085 / 4.0) * 4.0
	var k := CineKit.ease_out(t / 0.45)
	if t >= OUT:
		k = 1.0 - CineKit.smooth((t - OUT) / 0.45)
	var h := roundf(bar_h * k / 4.0) * 4.0
	if h > 0.0:
		o.draw_rect(Rect2(0, 0, size.x, h), BAR)
		o.draw_rect(Rect2(0, size.y - h, size.x, h), BAR)
		# borda pontilhada: um degrau de blocos de 4 px alternados
		var x := 0.0
		var i := 0
		while x < size.x:
			if i % 2 == 0:
				o.draw_rect(Rect2(x, h, 4, 4), BAR)
				o.draw_rect(Rect2(x, size.y - h - 4.0, 4, 4), BAR)
			x += 4.0
			i += 1
		o.draw_rect(Rect2(0, h - 2.0, size.x, 2), Color(MAGENTA, 0.5))
		o.draw_rect(Rect2(0, size.y - h, size.x, 2), Color(MAGENTA, 0.5))
	_paint_title(o, size, bar_h)
	if t >= SKIP_AFTER and t < OUT:
		var hint := "APERTE DE NOVO PARA PULAR" if _skip_arm > 0.0 else "APERTE 2 VEZES PARA PULAR"
		var col := Color.WHITE if _skip_arm > 0.0 else Color(0.75, 0.7, 0.9, 0.7)
		HudKit.text(o, UiStyle.bold, Vector2(size.x - 16.0, size.y - roundf(bar_h * 0.5) + 4.0), hint, 8 if _skip_arm <= 0.0 else 10, col, 2, 2, BAR)


func _paint_title(o: Control, size: Vector2, bar_h: float) -> void:
	if t < TITLE:
		return
	var font := UiStyle.bold
	var fs := 40
	var count := _name.length()
	var shown := clampi(int((t - TITLE) / LETTER_EVERY) + 1, 0, count)
	var gone := 0
	if t >= OUT:
		gone = clampi(int((t - OUT) / 0.025) + 1, 0, count)
	var total := HudKit.text_width(font, _name, fs)
	var base_y := roundf(size.y - bar_h - 56.0)
	var x := roundf(size.x * 0.5 - total * 0.5)
	var edge := _accent.darkened(0.75)
	if t < OUT + 0.3:
		HudKit.text(o, font, Vector2(size.x * 0.5, base_y - 48.0), "MEGAEVOLUÇÃO!", 16, GOLD, 1, 4, BAR)
	for i in count:
		var ch := _name.substr(i, 1)
		var cw := HudKit.text_width(font, ch, fs)
		if i < shown and i >= gone:
			var age := t - TITLE - float(i) * LETTER_EVERY
			var drop := 0.0
			if age < 0.12:
				drop = -roundf(24.0 * (1.0 - age / 0.12) / 4.0) * 4.0
			var ink := Color.WHITE if age < 0.06 else _accent.lightened(0.35)
			var at := Vector2(x, base_y + drop)
			o.draw_string_outline(font, at + Vector2(0, 4), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.6))
			o.draw_string_outline(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, edge)
			o.draw_string(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		x += cw
	# chips dos tipos depois do nome completo
	var chips_at := TITLE + float(count) * LETTER_EVERY + 0.2
	if t >= chips_at and t < OUT + 0.2 and not _types.is_empty():
		var widths := 0.0
		for ty in _types:
			widths += HudKit.text_width(font, MoveText.type_name(ty).to_upper(), 16) + HudKit.PX * 6.0 + 8.0
		var cx := roundf(size.x * 0.5 - (widths - 8.0) * 0.5)
		for ty in _types:
			var label := MoveText.type_name(ty).to_upper()
			cx += HudKit.chip(o, Vector2(cx, base_y + 18.0), label, 16, UiIcons.type_color(ty).darkened(0.15), Color.WHITE, 28.0) + 8.0


# ---------------------------------------------------------------- folhas

func _sheet(dex: int, anim: String, mega: bool) -> Texture2D:
	var key := "%d:%s:%s" % [dex, anim, mega]
	if _tex.has(key):
		return _tex[key]
	var path := Skins.sheet_path(dex, _skin, anim, _shiny, mega)
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_tex[key] = tex
	return tex


## Quadro da animação no instante `at` (d das folhas em 1/60 s).
func _frame_of(spec: Dictionary, at: float, loop: bool) -> int:
	var durs: Array = spec.get("d", [])
	if durs.is_empty():
		return 0
	var total := 0.0
	for d: Variant in durs:
		total += float(d)
	var ticks := at * 60.0
	if loop:
		ticks = fmod(ticks, total)
	else:
		ticks = minf(ticks, total - 0.01)
	var acc := 0.0
	for i in durs.size():
		acc += float(durs[i])
		if ticks < acc:
			return mini(i, int(spec.get("n", durs.size())) - 1)
	return durs.size() - 1


func _anim_len(spec: Dictionary) -> float:
	var total := 0.0
	for d: Variant in spec.get("d", []):
		total += float(d)
	return total / 60.0


## Reduz uma imagem para pixel art: recorta a margem vazia, reduz e põe o alfa em degrau (sem borda translúcida).
static func _pixelize(src: Texture2D, w: int, h: int) -> ImageTexture:
	if src == null:
		return null
	var img := src.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var used := img.get_used_rect() ## só o que tem pixel (os ícones das pedras têm margem larga)
	if used.size.x > 0 and used.size.y > 0:
		img = img.get_region(used)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0) if c.a >= 0.5 else Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)
