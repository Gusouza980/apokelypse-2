extends Node2D

const Vfx := preload("res://scripts/fire_vfx.gd")

## Ar da clareira (plano 2026-11-29-visual-cenario, 2.4): pólen e fachos de sol presos à câmera;
## folhas caindo das copas, névoa sobre os lagos e vaga-lumes emitidos de pontos fixos do mapa
## (um emissor por efeito, sem nó por peça). Não altera o controle. Mapa infinito (plano 2026-12-08-mapa-infinito):
## os pontos de emissão são os da janela do ClearingMap (que tem a mesma área do mapa antigo, então a densidade
## fica igual) e são trocados quando ela anda (`atmo_version`).

const PX := 2
const CameraFollow := preload("res://scripts/camera_follow.gd")
## Folga do pólen além da vista e da área visível das partículas além da emissão, px de mundo.
const POLLEN_PAD := Vector2(75, 62)
const POLLEN_BLEED := Vector2(60, 80)
## Fachos de sol em relação ao centro da tela.
const SHAFTS: Array[Vector2] = [Vector2(-330, -250), Vector2(-60, -290), Vector2(250, -240)]

var _pollen: GPUParticles2D
var _shafts: Node2D
var _leaf_fx: GPUParticles2D
var _mist_fx: GPUParticles2D
var _fly_fx: Array[GPUParticles2D] = []
var _map: Node
var _seen := -1
## Tema do local (plano kanto K2): pólen, fachos, neblina e esporos (SiteTheme `air`).
var _theme: SiteTheme
var _fog: Polygon2D
var _fog_mat: ShaderMaterial
var _spores: Array[GPUParticles2D] = []
var _player: Node2D
const FOG_SHADER := preload("res://shaders/forest_air.gdshader")
## Fatia K6: escuridão da caverna (Monte Lua), luzes de alerta (Esconderijo Rocket) e névoa de cemitério com fogos-fátuos
## (Torre Pokémon). Cada uma é UM quad do tamanho da vista com o shader dela (só mistura alfa) e liga pelo `air` do tema.
const DARK_SHADER := preload("res://shaders/cave_dark.gdshader")
const ALARM_SHADER := preload("res://shaders/hideout_air.gdshader")
const MIST_SHADER := preload("res://shaders/tower_air.gdshader")
## Fatia K7: ar da Caverna Cerúlea (penumbra, reflexo dos rios e a aura psíquica que cresce até o final) e as partículas
## psíquicas que sobem (mais delas conforme a aura cresce).
const PSY_SHADER := preload("res://shaders/cerulean_air.gdshader")
const DARK_MAX := 32 ## luzes no shader da escuridão (cave_dark.gdshader MAX_LIGHTS)
const DARK_EVERY := 0.1 ## s entre as escolhas das luzes da escuridão
const DARK_PAD := 40.0 ## folga além da vista para uma luz ainda contar (px de mundo)
const PLAYER_LIFT := Vector2(0.0, -14.0) ## do pé ao meio do corpo
var _dark: Polygon2D
var _dark_mat: ShaderMaterial
var _dark_buf := PackedVector4Array()
var _dark_t := 0.0
var _deco: Node
var _alarm: Polygon2D
var _alarm_mat: ShaderMaterial
var _grave_mist: Polygon2D
var _grave_mat: ShaderMaterial
## Luzes da escuridão escolhidas no último passo (checks).
var dark_lights := 0
## Escuridão pedida por quem muda a luz na run (apagão da Usina; −1 = a do tema) e raio da luz do jogador (0 = o do tema).
var dark_goal := -1.0
var player_light := 0.0
var _dark_now := 0.0
const DARK_RATE := 1.4 ## por s, até a escuridão pedida
var _psy: Polygon2D
var _psy_mat: ShaderMaterial
var _motes: Array[GPUParticles2D] = []
var _run: Node
## Aura psíquica da Caverna Cerúlea (0 no começo da run, 1 no fim do tempo; checks).
var aura_k := 0.0


func _ready() -> void:
	z_index = 4
	add_to_group("atmosphere")
	_theme = SiteTheme.current()
	_pollen = _make_pollen()
	_pollen.amount = maxi(1, _theme.pollen)
	_pollen.emitting = _theme.pollen > 0
	_pollen.visible = _theme.pollen > 0
	_leaves()
	_mist()
	_fireflies()
	_make_shafts()
	# A escuridão antes dos esporos: o pó que brilha fica por cima do escuro.
	if _theme.dark > 0.0:
		_make_dark()
	if _theme.spores > 0:
		_make_spores()
	if _theme.fog > 0.0:
		_make_fog()
	if _theme.mist > 0.0:
		_make_grave_mist()
	if _theme.wisps > 0:
		_make_wisps()
	if _theme.alarm > 0.0:
		_make_alarm()
	if _theme.psy > 0.0:
		_make_psy()
	_fit_pollen()
	get_viewport().size_changed.connect(_fit_pollen)
	# O mapa (irmão anterior) já montou a janela inicial: os pontos entram antes do primeiro quadro, com o preprocess.
	_map = get_tree().get_first_node_in_group("clearing_map")
	if _map != null:
		_seen = int(_map.get("atmo_version"))
		_refill()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var focus := cam.get_screen_center_position()
	_pollen.global_position = focus
	_shafts.global_position = focus
	for p in _spores:
		p.global_position = focus
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var at := _player.global_position if _player != null else focus
	if _fog != null:
		_fog.global_position = focus
		_fog_mat.set_shader_parameter("player", at)
	if _grave_mist != null:
		_grave_mist.global_position = focus
		_grave_mat.set_shader_parameter("player", at)
	if _alarm != null:
		_alarm.global_position = focus
		_alarm_mat.set_shader_parameter("focus", focus)
		_alarm_mat.set_shader_parameter("alarm_k", 1.0 if get_tree().get_first_node_in_group("rocket_alert") != null else 0.0)
	if _psy != null:
		_psy.global_position = focus
		_psy_mat.set_shader_parameter("focus", focus)
		_psy_mat.set_shader_parameter("player", at)
		_update_aura()
	if _dark != null:
		_dark.global_position = focus
		var want := dark_goal if dark_goal >= 0.0 else _theme.dark
		if _dark_now != want:
			_dark_now = move_toward(_dark_now, want, DARK_RATE * delta)
			_dark_mat.set_shader_parameter("dark_alpha", _dark_now)
		_dark_t -= delta
		if _dark_t <= 0.0:
			_dark_t = DARK_EVERY
			_pick_lights(at + PLAYER_LIFT, focus, cam)
	if not is_instance_valid(_map):
		_map = get_tree().get_first_node_in_group("clearing_map")
	if _map != null and int(_map.get("atmo_version")) != _seen:
		_seen = int(_map.get("atmo_version"))
		_refill()


## Troca os pontos de emissão pelos da janela atual do mapa.
func _refill() -> void:
	var area: Rect2 = _map.call("window_rect")
	_set_spots(_leaf_fx, _map.call("atmo_spots", "leaf"), area)
	_set_spots(_mist_fx, _map.call("atmo_spots", "mist"), area)
	var fly: PackedVector2Array = _map.call("atmo_spots", "fly")
	for p in _fly_fx:
		_set_spots(p, fly, area)


func _set_spots(particles: GPUParticles2D, spots: PackedVector2Array, area: Rect2) -> void:
	var material := particles.process_material as ParticleProcessMaterial
	particles.visibility_rect = area
	particles.emitting = not spots.is_empty()
	if spots.is_empty():
		return
	material.emission_point_texture = _points(spots)
	material.emission_point_count = spots.size()


## A caixa do pólen acompanha o mundo à vista (muda com a proporção da janela).
func _fit_pollen() -> void:
	var view := get_viewport().get_visible_rect().size
	var ext := view / CameraFollow.zoom_for(view) * 0.5 + POLLEN_PAD
	(_pollen.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(ext.x, ext.y, 1.0)
	var seen := ext + POLLEN_BLEED
	_pollen.visibility_rect = Rect2(-seen, seen * 2.0)
	for p in _spores:
		(p.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(ext.x, ext.y, 1.0)
		p.visibility_rect = Rect2(-seen, seen * 2.0)
	var half := view / CameraFollow.zoom_for(view) * 0.5 + POLLEN_PAD
	var quad := PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	for layer: Polygon2D in [_fog, _dark, _alarm, _grave_mist, _psy]:
		if layer != null:
			layer.polygon = quad
	if _alarm_mat != null:
		_alarm_mat.set_shader_parameter("half_view", half)
	if _psy_mat != null:
		_psy_mat.set_shader_parameter("half_view", half)
	for p in _motes:
		(p.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(ext.x, ext.y, 1.0)
		p.visibility_rect = Rect2(-seen, seen * 2.0)


## Quadradinho branco de 1 px de arte (2×2 px de mundo), para partículas nítidas.
func _dot() -> ImageTexture:
	var image := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func _fade(peak: float) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, peak), Color(1, 1, 1, peak), Color(1, 1, 1, 0)])
	var tex := GradientTexture1D.new()
	tex.gradient = gradient
	return tex


## Textura de pontos de emissão (posições relativas ao emissor, que fica na origem do mundo). RGF = 2 floats de 32
## bits por texel, o mesmo formato de um PackedVector2Array: os bytes vão direto, sem laço.
func _points(spots: PackedVector2Array) -> ImageTexture:
	var image := Image.create_from_data(spots.size(), 1, false, Image.FORMAT_RGF, spots.to_byte_array())
	return ImageTexture.create_from_image(image)


## Emissor por pontos, ainda sem pontos (vêm do mapa em _refill).
func _world_emitter() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	return material


func _make_pollen() -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = "Pollen"
	particles.amount = 90
	particles.lifetime = 8.0
	particles.preprocess = 6.0
	particles.local_coords = false
	particles.texture = _dot()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.direction = Vector3(0.6, -0.4, 0)
	material.spread = 60.0
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 14.0
	material.gravity = Vector3(5, -1, 0)
	material.color = Color(1.0, 0.95, 0.74)
	material.alpha_curve = _fade(0.55)
	particles.process_material = material
	add_child(particles)
	return particles


## Folha virando no ar: 4 quadros de 5×5 px de arte, em tons de cinza (a cor vem da rampa).
func _leaf_strip() -> ImageTexture:
	var image := Image.create(20, 5, false, Image.FORMAT_RGBA8)
	var hi := Color(1, 1, 1)
	var lo := Color(0.62, 0.62, 0.62)
	var frames := [
		[Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 3)],
		[Vector2i(1, 3), Vector2i(2, 2), Vector2i(3, 1), Vector2i(2, 3), Vector2i(3, 2)],
		[Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)],
		[Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(1, 2), Vector2i(2, 3)],
	]
	for f in frames.size():
		var pts: Array = frames[f]
		for i in pts.size():
			var p: Vector2i = pts[i]
			image.set_pixel(f * 5 + p.x, p.y, hi if i < 3 else lo)
	return ImageTexture.create_from_image(image)


## Pontos (clearing_map._stamp): 4 por árvore em volta da copa, por hash do tile.
func _leaves() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Leaves"
	particles.amount = 160
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.emitting = false
	particles.texture = _leaf_strip()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var canvas := CanvasItemMaterial.new()
	canvas.particles_animation = true
	canvas.particles_anim_h_frames = 4
	canvas.particles_anim_v_frames = 1
	canvas.particles_anim_loop = true
	particles.material = canvas
	var material := _world_emitter()
	material.direction = Vector3(1, 0.4, 0)
	material.spread = 40.0
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 12.0
	material.gravity = Vector3(6, 13, 0)
	material.scale_min = float(PX)
	material.scale_max = float(PX)
	material.anim_speed_min = 4.0
	material.anim_speed_max = 9.0
	var tones := Gradient.new()
	tones.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
	tones.colors = PackedColorArray([Color("#3f8a3a"), Color("#64b252"), Color("#c9b347"), Color("#d27a3a")])
	var ramp := GradientTexture1D.new()
	ramp.gradient = tones
	material.color_initial_ramp = ramp
	material.alpha_curve = _fade(1.0)
	particles.process_material = material
	add_child(particles)
	_leaf_fx = particles


## Pontos: o centro de cada tile de lago.
func _mist() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Mist"
	particles.z_as_relative = false
	particles.z_index = -2
	particles.amount = 120
	particles.lifetime = 7.0
	particles.preprocess = 7.0
	particles.emitting = false
	particles.texture = Vfx.tex("res://assets/vfx/smoke.png")
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var material := _world_emitter()
	material.direction = Vector3(1, -0.3, 0)
	material.spread = 50.0
	material.initial_velocity_min = 3.0
	material.initial_velocity_max = 9.0
	material.gravity = Vector3(2, -3, 0)
	material.scale_min = 0.8
	material.scale_max = 1.5
	material.color = Color(0.82, 0.9, 0.95)
	material.alpha_curve = _fade(0.09)
	particles.process_material = material
	add_child(particles)
	_mist_fx = particles


## Pontos: 2 por árvore e por chão com lago logo acima (margem).
func _fireflies() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Fireflies"
	particles.amount = 110
	particles.lifetime = 7.0
	particles.preprocess = 7.0
	particles.emitting = false
	particles.texture = _dot()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.material = Vfx.add_blend()
	particles.light_mask = Vfx.LIGHT_MASK_ADDITIVE
	var material := _world_emitter()
	material.direction = Vector3(0, -1, 0)
	material.spread = 180.0
	material.initial_velocity_min = 3.0
	material.initial_velocity_max = 10.0
	material.gravity = Vector3(0, -1.5, 0)
	material.turbulence_enabled = true
	material.turbulence_noise_strength = 6.0
	material.turbulence_noise_scale = 3.0
	material.turbulence_influence_min = 0.05
	material.turbulence_influence_max = 0.12
	material.color = Color(1.0, 0.95, 0.45)
	# Pisca: acende e apaga duas vezes na vida.
	var blink := Gradient.new()
	blink.offsets = PackedFloat32Array([0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 1.0])
	blink.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.15), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var curve := GradientTexture1D.new()
	curve.gradient = blink
	material.alpha_curve = curve
	particles.process_material = material
	# Semente fixa: o halo (cópia abaixo) nasce nos mesmos lugares que o ponto.
	particles.use_fixed_seed = true
	particles.seed = 4242
	add_child(particles)
	# Halo suave em volta de cada vaga-lume: o mesmo emissor com textura de brilho.
	var glow := particles.duplicate() as GPUParticles2D
	glow.name = "FireflyGlow"
	glow.texture = Vfx.tex("res://assets/vfx/glow.png")
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var glow_mat := material.duplicate() as ParticleProcessMaterial
	glow_mat.scale_min = 0.16
	glow_mat.scale_max = 0.16
	glow_mat.color = Color(0.85, 1.0, 0.35, 0.35)
	glow.process_material = glow_mat
	add_child(glow)
	_fly_fx = [particles, glow]


func _make_shafts() -> void:
	_shafts = Node2D.new()
	_shafts.name = "Shafts"
	add_child(_shafts)
	var texture := Vfx.tex("res://assets/vfx/shaft.png")
	for i in SHAFTS.size():
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.material = Vfx.add_blend()
		sprite.light_mask = Vfx.LIGHT_MASK_ADDITIVE
		sprite.position = SHAFTS[i]
		sprite.rotation = -0.35 + float(i) * 0.18
		sprite.scale = Vector2(1.6, 2.2)
		sprite.modulate = Color(1, 0.95, 0.8, _theme.shafts)
		sprite.name = "Shaft%d" % i
		_shafts.add_child(sprite)


# ---------------- mata (Floresta de Viridian, plano kanto K2)

## Neblina: um quad do tamanho da vista com forest_air.gdshader, por cima do mundo e embaixo da HUD.
func _make_fog() -> void:
	_fog = Polygon2D.new()
	_fog.name = "ForestFog"
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = FOG_SHADER
	_fog_mat.set_shader_parameter("fog_color", _theme.fog_color)
	_fog_mat.set_shader_parameter("fog_alpha", _theme.fog)
	_fog_mat.set_shader_parameter("clear_r", _theme.fog_clear)
	_fog.material = _fog_mat
	add_child(_fog)


## Esporos: pontinhos que brilham e sobem devagar, presos à vista como o pólen, com um halo suave (o mesmo emissor
## com a textura de brilho, como os vaga-lumes).
func _make_spores() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Spores"
	particles.amount = _theme.spores
	particles.lifetime = 9.0
	particles.preprocess = 8.0
	particles.local_coords = false
	particles.texture = _dot()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.material = Vfx.add_blend()
	particles.light_mask = Vfx.LIGHT_MASK_ADDITIVE
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.direction = Vector3(0.3, -1.0, 0)
	material.spread = 50.0
	material.initial_velocity_min = 3.0
	material.initial_velocity_max = 9.0
	material.gravity = Vector3(2.0, -2.5, 0)
	material.turbulence_enabled = true
	material.turbulence_noise_strength = 4.0
	material.turbulence_noise_scale = 4.0
	material.turbulence_influence_min = 0.04
	material.turbulence_influence_max = 0.1
	material.color = _theme.spore_color
	material.alpha_curve = _fade(0.85)
	particles.process_material = material
	particles.use_fixed_seed = true
	particles.seed = 5151
	add_child(particles)
	var glow := particles.duplicate() as GPUParticles2D
	glow.name = "SporeGlow"
	glow.texture = Vfx.tex("res://assets/vfx/glow.png")
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var glow_mat := material.duplicate() as ParticleProcessMaterial
	glow_mat.scale_min = 0.12
	glow_mat.scale_max = 0.12
	glow_mat.color = Color(_theme.spore_color, 0.3)
	glow.process_material = glow_mat
	add_child(glow)
	_spores = [particles, glow]


# ---------------- Monte Lua, Esconderijo Rocket e Torre Pokémon (plano kanto, K6)

func _view_quad(shader: Shader, label: String) -> Array:
	var poly := Polygon2D.new()
	poly.name = label
	var mat := ShaderMaterial.new()
	mat.shader = shader
	poly.material = mat
	add_child(poly)
	return [poly, mat]


## Cor da escuridão (a nevasca do Articuno é branca); transparente = a do tema.
func dark_tint(c: Color) -> void:
	if _dark_mat != null:
		_dark_mat.set_shader_parameter("dark_color", c if c.a > 0.0 else _theme.dark_color)


## Escuridão da caverna: um quad do tamanho da vista com cave_dark.gdshader; as luzes são escolhidas em _pick_lights.
func _make_dark() -> void:
	var made := _view_quad(DARK_SHADER, "CaveDark")
	_dark = made[0]
	_dark_mat = made[1]
	_dark_mat.set_shader_parameter("dark_color", _theme.dark_color)
	_dark_mat.set_shader_parameter("dark_alpha", _theme.dark)
	_dark_now = _theme.dark
	_dark_buf.resize(DARK_MAX)


## Luzes da escuridão: o jogador primeiro, depois os nós do grupo site_light (o círculo da Dança da Lua; propriedades
## `light_r` e `light_tone`) e as peças do mato que brilham (SceneryDeco.lights) à vista, até DARK_MAX. A cada DARK_EVERY s;
## o buffer é fixo (sem alocação por passo).
func _pick_lights(player: Vector2, focus: Vector2, cam: Camera2D) -> void:
	var n := 0
	_dark_buf[n] = Vector4(player.x, player.y, player_light if player_light > 0.0 else _theme.light_r, 1.0)
	n += 1
	for node in (get_tree().get_nodes_in_group("site_light") if get_tree().has_group("site_light") else []):
		var n2 := node as Node2D
		if n2 == null or n >= DARK_MAX:
			continue
		_dark_buf[n] = Vector4(n2.global_position.x, n2.global_position.y, float(n2.get("light_r")), float(n2.get("light_tone")))
		n += 1
	if _deco == null or not is_instance_valid(_deco):
		_deco = get_tree().get_first_node_in_group("clearing_map").get_node_or_null("Deco") if get_tree().get_first_node_in_group("clearing_map") != null else null
	if _deco != null:
		var view := get_viewport().get_visible_rect().size / cam.zoom * 0.5 + Vector2(DARK_PAD, DARK_PAD)
		var src: PackedVector4Array = _deco.get("lights")
		for k in src.size():
			if n >= DARK_MAX:
				break
			var l := src[k]
			if absf(l.x - focus.x) < view.x + l.z and absf(l.y - focus.y) < view.y + l.z:
				_dark_buf[n] = l
				n += 1
	dark_lights = n
	_dark_mat.set_shader_parameter("lights", _dark_buf)
	_dark_mat.set_shader_parameter("light_n", n)


## Luzes de alerta do Esconderijo Rocket (giroflexes que varrem o chão e o pulso de alarme no alerta).
func _make_alarm() -> void:
	var made := _view_quad(ALARM_SHADER, "HideoutAlarm")
	_alarm = made[0]
	_alarm_mat = made[1]
	_alarm_mat.set_shader_parameter("strength", _theme.alarm)


## Névoa de cemitério da Torre Pokémon.
func _make_grave_mist() -> void:
	var made := _view_quad(MIST_SHADER, "TowerMist")
	_grave_mist = made[0]
	_grave_mat = made[1]
	_grave_mat.set_shader_parameter("mist_color", _theme.mist_color)
	_grave_mat.set_shader_parameter("mist_alpha", _theme.mist)
	_grave_mat.set_shader_parameter("clear_r", _theme.fog_clear)


## Fogos-fátuos da Torre: chamas frias que vagam devagar, sobem e somem, presas à vista como os esporos (um emissor GPU
## com o halo por cima, o mesmo jeito dos vaga-lumes).
func _make_wisps() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Wisps"
	particles.amount = _theme.wisps
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.local_coords = false
	particles.texture = Vfx.tex("res://assets/vfx/glow.png")
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	particles.material = Vfx.add_blend()
	particles.light_mask = Vfx.LIGHT_MASK_ADDITIVE
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.direction = Vector3(0.0, -1.0, 0)
	material.spread = 35.0
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 12.0
	material.gravity = Vector3(0.0, -3.0, 0)
	material.turbulence_enabled = true
	material.turbulence_noise_strength = 9.0
	material.turbulence_noise_scale = 2.5
	material.turbulence_influence_min = 0.08
	material.turbulence_influence_max = 0.18
	material.scale_min = 0.08
	material.scale_max = 0.16
	var tones := Gradient.new()
	tones.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	tones.colors = PackedColorArray([Color("#b49bff"), Color("#7fd8ff"), Color("#d9b6ff")])
	var ramp := GradientTexture1D.new()
	ramp.gradient = tones
	material.color_initial_ramp = ramp
	# Acende devagar, tremula duas vezes e apaga.
	var blink := Gradient.new()
	blink.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.5, 0.65, 0.85, 1.0])
	blink.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	var curve := GradientTexture1D.new()
	curve.gradient = blink
	material.alpha_curve = curve
	particles.process_material = material
	particles.use_fixed_seed = true
	particles.seed = 6161
	add_child(particles)
	var core := particles.duplicate() as GPUParticles2D
	core.name = "WispCore"
	core.texture = _dot()
	core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var core_mat := material.duplicate() as ParticleProcessMaterial
	core_mat.scale_min = 1.0
	core_mat.scale_max = 1.0
	core_mat.color = Color(1, 1, 1, 0.7)
	core.process_material = core_mat
	add_child(core)
	_spores.append_array([particles, core])


# ---------------- Caverna Cerúlea (plano kanto, K7)

## Ar da caverna: o quad com cerulean_air.gdshader e as partículas psíquicas (violeta e ciano) que sobem, presas à vista.
func _make_psy() -> void:
	var made := _view_quad(PSY_SHADER, "CeruleanAir")
	_psy = made[0]
	_psy_mat = made[1]
	_psy_mat.set_shader_parameter("strength", _theme.psy)
	_psy_mat.set_shader_parameter("psy_color", _theme.psy_color)
	_psy_mat.set_shader_parameter("glint", _theme.psy_glint)
	if _theme.motes <= 0:
		return
	var particles := GPUParticles2D.new()
	particles.name = "PsyMotes"
	particles.amount = _theme.motes
	particles.lifetime = 7.0
	particles.preprocess = 6.0
	particles.local_coords = false
	particles.texture = _dot()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.material = Vfx.add_blend()
	particles.light_mask = Vfx.LIGHT_MASK_ADDITIVE
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.direction = Vector3(0.0, -1.0, 0)
	material.spread = 20.0
	material.initial_velocity_min = 6.0
	material.initial_velocity_max = 16.0
	material.gravity = Vector3(0.0, -4.0, 0)
	material.turbulence_enabled = true
	material.turbulence_noise_strength = 5.0
	material.turbulence_noise_scale = 3.0
	material.turbulence_influence_min = 0.05
	material.turbulence_influence_max = 0.12
	var tones := Gradient.new()
	tones.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	tones.colors = PackedColorArray([_theme.psy_glint, _theme.psy_color, Color(_theme.psy_color.lightened(0.4))])
	var ramp := GradientTexture1D.new()
	ramp.gradient = tones
	material.color_initial_ramp = ramp
	material.alpha_curve = _fade(0.9)
	particles.process_material = material
	particles.use_fixed_seed = true
	particles.seed = 7171
	add_child(particles)
	var glow := particles.duplicate() as GPUParticles2D
	glow.name = "PsyMoteGlow"
	glow.texture = Vfx.tex("res://assets/vfx/glow.png")
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var glow_mat := material.duplicate() as ParticleProcessMaterial
	glow_mat.scale_min = 0.1
	glow_mat.scale_max = 0.14
	glow_mat.color = Color(1, 1, 1, 0.3)
	glow.process_material = glow_mat
	add_child(glow)
	_motes = [particles, glow]


## A aura cresce com o relógio da run (time / run_s do RunDirector) e leva junto a fração das partículas acesas (35% no
## começo, todas no fim). Um get por quadro, sem alocação.
func _update_aura() -> void:
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")
	var k := 0.0
	if _run != null:
		k = clampf(float(_run.get("time")) / maxf(1.0, float(_run.get("run_s"))), 0.0, 1.0)
	aura_k = k
	_psy_mat.set_shader_parameter("aura_k", k)
	for p in _motes:
		p.amount_ratio = 0.35 + 0.65 * k
